extends "res://tests/test_native_miaolue_090.gd"
## Real input through production controls. Only the peer's incoming card is scripted.
const ZhiNang := preload("res://presentation/original_pc/table/zhinang_dialog.gd")
const DRAW := "NativeOption_miaolue_draw"
const OPEN := "NativeOption_miaolue_open"
const PASS := "NativeOption_miaolue_pass"


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in OS.get_cmdline_user_args() and capture.is_absolute_path()
		and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750),
		"isolated real 1334x750 Windows viewport"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(capture)
	var ok := await chooser_retry()
	if is_instance_valid(host):
		await end_table()
	if ok:
		ok = await draw_or_pass(true)
	if is_instance_valid(host):
		await end_table()
	if ok:
		ok = await draw_or_pass(false)
	if is_instance_valid(host):
		await end_table()
	if ok:
		ok = await expire_open_chooser()
	if is_instance_valid(host):
		await end_table()
	print("PC_MIAOLUE_090_WINDOW_", "PASS" if ok and failures == 0 else "FAIL")
	quit(int(not ok or failures > 0))


func chooser() -> ZhiNang:
	return table.find_child("MiaolueCounsel", true, false) as ZhiNang


func choice_deadline() -> int:
	return int(host.current_view().get("decision_clock", {}).get("deadline_ms", -1))


func chooser_retry() -> bool:
	if not open_miaolue():
		return false
	await begin_table()
	var stamp := int(decision().request_id)
	var starting_cards := hand_ids()
	var before_casts := miao_casts()
	var deadline := choice_deadline()
	var open := button(OPEN)
	var draw := button(DRAW)
	var pass_button := button(PASS)
	if not check(open != null and draw != null and pass_button != null and deadline > Time.get_ticks_msec()
		and draw.text == "摸2张牌" and open.text == "获得智囊" and pass_button.text == "取消"
		and draw.position.x < open.position.x and open.position.x < pass_button.position.x,
		"native ordered buttons and one live reply clock"):
		return false
	await take_photo("01-miaolue-offer")
	if not await click(open):
		return false
	var dlg := chooser()
	if not check(dlg != null and dlg.is_visible_in_tree() and sends == 0 and decision().request_id == stamp
		and choice_deadline() == deadline, "opening counselor chooser is local only"):
		return false
	var first: Control = dlg.find_child("ZhiNangCard_7_0", true, false) as Control
	var second: Control = dlg.find_child("ZhiNangCard_5_0", true, false) as Control
	var third: Control = dlg.find_child("ZhiNangCard_13_0", true, false) as Control
	if not check(first != null and second != null and third != null and dlg._cards.size() == 3
		and first.position.x < second.position.x and second.position.x < third.position.x
		and dlg._title.texture.resource_path.ends_with("/game_skill_tittle_1359.png"),
		"original title and aligned QiCe card faces, including the empty stock name"):
		return false
	var presentation := "hint=%s/%s clock=%s (%d vs %d; scale %.6f) y=(cancel %.1f/bar %.1f/hint %.1f) table=(%s/%s)" % [
		dlg._hint.visible, dlg._hint.text, dlg._clock.visible, dlg._clock.deadline_ms, deadline, dlg._clock.scale.x,
		dlg._cancel.position.y, dlg._clock.position.y, dlg._hint.position.y, table._prompt.visible, table._self_timebar.visible]
	if not check(dlg._hint.visible and dlg._hint.text == "请选择获得的智囊" and dlg._clock.visible
		and dlg._clock.deadline_ms == deadline and is_equal_approx(dlg._clock.scale.x, 0.8),
		"chooser owns native tip and remaining clock: " + presentation):
		return false
	if not check(dlg._clock.position.y > dlg._cancel.position.y and dlg._hint.position.y > dlg._clock.position.y
		and not table._self_timebar.visible and not table._prompt.visible,
		"dialog clock/tip below row, without duplicates from the table: " + presentation):
		return false
	await take_photo("02-miaolue-choose")
	if not (await click(dlg.find_child("ZhiNangCancel", true, false) as Control)
		and check(not dlg.is_visible_in_tree() and button(OPEN) != null and button(OPEN).is_visible_in_tree()
			and decision().request_id == stamp and sends == 0 and hand_ids() == starting_cards
			and choice_deadline() == deadline and table._self_timebar.visible and table._prompt.visible,
			"back restores original live three-way offer and its timer without a submit")):
		return false
	await take_photo("03-miaolue-back")
	if not (await click(button(OPEN)) and dlg.is_visible_in_tree()
		and await click(dlg.find_child("ZhiNangCard_13_0", true, false) as Control)):
		return false
	var retried := decision()
	var warning := table.find_child("PCPortraitTip", true, false) as Label
	if not check(sends == 1 and accepted and dlg.is_visible_in_tree()
		and retried.request_id != stamp and choice_deadline() == deadline
		and retried.get("pc_miaolue", {}).get("feedback") == "指定智囊牌数量不足"
		and warning != null and warning.visible and warning.text == "指定智囊牌数量不足"
		and miao_casts() == before_casts and hand_ids() == starting_cards,
		"empty clicked name reopens the same opportunity and does not renew time"):
		return false
	await take_photo("04-miaolue-empty-feedback")
	if not (await click(dlg.find_child("ZhiNangCancel", true, false) as Control)
		and check(not dlg.visible and sends == 1 and decision().request_id == retried.request_id
			and choice_deadline() == deadline, "same-stamp publication cannot reopen after choosing back")
		and await click(button(OPEN)) and dlg.visible
		and await click(dlg.find_child("ZhiNangCard_7_0", true, false) as Control)
		and check(sends == 2 and accepted and not dlg.is_visible_in_tree()
			and 120 in hand_ids() and hand_ids().size() == starting_cards.size() + 1
			and miao_casts() == before_casts + 1, "actual selected full-size card transfers one card and removes the chooser")):
		return false
	await take_photo("05-miaolue-stock-success")
	return verify_replay("visible card click after retry")


func draw_or_pass(draw: bool) -> bool:
	if not open_miaolue():
		return false
	await begin_table()
	var requests := sends
	var occupied := hand_ids().size()
	var used := miao_casts()
	var before := decision()
	if not await click(button(DRAW if draw else PASS)):
		return false
	var use := int(draw)
	return check(sends == requests + 1 and accepted and decision().get("request_id") != before.request_id
		and hand_ids().size() == occupied + 2 * use and miao_casts() == used + use
		and not chooser().is_visible_in_tree(), "first-tier %s never opens the chooser" % ("draw" if draw else "cancel")) \
		and verify_replay("visible " + ("draw" if draw else "cancel"))


func expire_open_chooser() -> bool:
	if not open_miaolue():
		return false
	await begin_table()
	# Fresh isolated fixture: use 3 seconds rather than the other UI tests' 60.
	host.local_pc_play_seconds = 3
	host._clock_kernel = null
	await publish()
	var before := decision()
	var expected: int = k.replay_record().commands.size()
	var sends_before := sends
	var held := hand_ids()
	var casts := miao_casts()
	host._schedule()
	if not await click(button(OPEN)):
		return false
	var dlg := chooser()
	var deadline := choice_deadline()
	if not check(dlg != null and dlg.visible and dlg._clock.deadline_ms == deadline
		and dlg._clock.duration_ms == 3000 and deadline > Time.get_ticks_msec(),
		"short real host clock starts and stays with the open chooser"):
		return false
	while decision().get("request_id") == before.request_id and Time.get_ticks_msec() < deadline + 900:
		await process_frame
	host._timer.stop()
	var commands: Array = k.replay_record().commands
	if not check(commands.size() > expected and commands[expected].option == before.pc_miaolue.pass
		and commands[expected].request_id == before.request_id and before.request_id != decision().get("request_id")
		and not dlg.visible and sends == sends_before and hand_ids() == held and miao_casts() == casts,
		"real timeout closes the chooser and submits only pass from the host, not a local UI click"):
		return false
	await take_photo("06-miaolue-timeout")
	return verify_replay("ordinary host timeout while chooser was open")
