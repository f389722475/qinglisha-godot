extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Drive real native-layout controls against a fixed military-8 opening, then verify the committed command and cue.
const Fei := preload("res://rules/pc_native_zhi_counsel.gd")
const ZhiNang := preload("res://presentation/original_pc/table/zhinang_dialog.gd")
const Audio := preload("res://presentation/battle/battle_audio.gd")
const Prefs091 := preload("res://application/client_preferences.gd")
const DRAW := "NativeOption_shengxi_draw"
const OPEN := "NativeOption_shengxi_open"
const PASS := "NativeOption_shengxi_pass"
var gold := ""
var audio: ObservedAudio


class ObservedAudio extends Audio:
	var lines: Array[String] = []
	var pair_lines: Array[String] = []
	var played := true

	func _play(player: AudioStreamPlayer, stream: AudioStream) -> void:
		super._play(player, stream)
		if player != voice or stream == null: return
		if stream.resource_path.contains("/SKILL_2118_550_"):
			played = played and stream is AudioStreamMP3 and voice.playing and stream.get_length() > 0.0
			lines.append(stream.resource_path)
		elif stream.resource_path.contains("/SKILL_12056_550_"):
			played = played and stream is AudioStreamMP3 and voice.playing and stream.get_length() > 0.0
			pair_lines.append(stream.resource_path)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--forms30="): gold = arg.trim_prefix("--forms30=")
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and gold.is_absolute_path() and capture.is_absolute_path()
			and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750),
			"isolated 1334x750 Windows viewport"):
		quit(2)
		return
	Prefs091.live().set_audio_enabled("voice", true)
	Prefs091.live().choose_audio_level("voice", 100)
	Prefs091.live().link_skin_voices(false)
	var ok := await prepare_reply(true)
	if is_instance_valid(host): await stop_case()
	if ok: ok = await prepare_reply(false)
	if is_instance_valid(host): await stop_case()
	if ok: ok = await name_reply(false)
	if is_instance_valid(host): await stop_case()
	if ok: ok = await name_reply(true)
	if is_instance_valid(host): await stop_case()
	if ok: ok = await end_quick_reply(true)
	if is_instance_valid(host): await stop_case()
	if ok: ok = await end_quick_reply(false)
	if is_instance_valid(host): await stop_case()
	if ok: ok = await chooser_timeout()
	if is_instance_valid(host): await stop_case()
	if ok: ok = await jianyu_pair()
	if is_instance_valid(host): await stop_case()
	print("PC_FEI_YI_091_WINDOW_", "PASS" if ok and failures == 0 else "FAIL")
	quit(int(not ok or failures > 0))


func record_into_current(file: String) -> bool:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(gold.path_join(file + ".json")))
	if not check(raw is Dictionary and raw.get("form_rules") == K.NATIVE_090_CAST_RULES, "old receipt " + file):
		return false
	# Exercise the same legal command prefix, never apply the old final snapshot.
	raw.form_rules = K.NATIVE_091_CAST_RULES
	k = REPLAY.start_record(raw, true)
	if not check(k != null, "real local Military-8 boots with current rules"): return false
	for comm: Dictionary in raw.commands:
		if not check(k.submit(comm.actor, comm.request_id, comm.revision, comm.option).ok,
				"legal setup prefix " + String(comm.option)): return false
	return true


func begin_case() -> void:
	await begin_table()
	audio = ObservedAudio.new()
	audio.voice = AudioStreamPlayer.new()
	audio.music = AudioStreamPlayer.new()
	audio.add_child(audio.voice)
	audio.add_child(audio.music)
	host.add_child(audio)
	host.presentation_events.connect(func(events: Array[Dictionary], view: Dictionary) -> void:
		audio.present(events, view, "", true))


func stop_case() -> void:
	audio.stop_battle()
	audio.voice.stream = null
	await end_table()
	audio = null


func dialogs() -> ZhiNang:
	return table.find_child("ShengxiCounsel", true, false) as ZhiNang


func closed() -> bool:
	var dlg := dialogs()
	return dlg == null or not dlg.is_visible_in_tree()


func count_hand() -> int:
	return k.view_for(0).hand.size()


func deadline_ms() -> int:
	return int(host.current_view().get("decision_clock", {}).get("deadline_ms", -1))


func next_command(label: String) -> bool:
	return check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
		"strict live receipt and physical cards: " + label)


func sound_count(n: int) -> bool:
	return check(audio.played and audio.lines.size() == n and audio.lines.all(func(path: String) -> bool:
		return path.ends_with("/SKILL_2118_550_1.mp3") or path.ends_with("/SKILL_2118_550_2.mp3")),
		"original 985 AudioStreamMP3 plays exactly %d time(s): " % n + str(audio.lines))


func prepare_reply(take: bool) -> bool:
	if not record_into_current("01-prepare-private"): return false
	await begin_case()
	var before := count_hand()
	var setup: Dictionary = decision().get("pc_counsel_offer", {})
	if not check(setup.get("stage") == "prepare" and setup.get("spell") == 985 and closed()
			and table._prompt.text.contains("调剂盐梅") and deadline_ms() > Time.get_ticks_msec()
			and button("ConfirmAction") != null and button("ShengxiPrepareCancel") != null,
			"prepare uses normal confirm/cancel and original prompt, no QiCe window"): return false
	if take: await take_photo("01-shengxi-prepare")
	if not await click(button("ConfirmAction" if take else "ShengxiPrepareCancel")): return false
	var hand_now: Array = k.view_for(0).hand
	return check(sends == 1 and accepted and closed() and count_hand() == before + int(take) + 2
		and hand_now.any(func(card: Dictionary) -> bool: return card.type == Fei.Stock.SALT) == take,
		"prepare resolves only the selected branch and draws the ordinary two afterwards") \
		and sound_count(int(take)) and next_command("prepare")


func end_setup() -> bool:
	return record_into_current("03-end-after-used-sha-dodged-private") and check(
		decision().get("pc_counsel_offer", {}).get("stage") == "end"
		and k.view_for(1).decision.is_empty(), "legally used Sha was dodged: private ending reply")


func name_reply(empty_stock: bool) -> bool:
	if not end_setup(): return false
	await begin_case()
	var before := count_hand()
	var d := decision()
	var original_deadline := deadline_ms()
	var draw := button(DRAW)
	var open := button(OPEN)
	var cancel := button(PASS)
	if not check(not (draw == null or open == null or cancel == null) and closed()
			and draw.text == "摸1张牌" and open.text == "获得1张智囊" and cancel.text == "取消"
			and draw.position.x < open.position.x and open.position.x < cancel.position.x
			and table._prompt.text.contains("选择一项发动"), "ending draws original ordered three options before opening cards"): return false
	if not empty_stock: await take_photo("02-shengxi-ending-offer")
	if not await click(open): return false
	var dlg := dialogs()
	if not check(dlg != null and dlg.visible and dlg._title.texture.resource_path.ends_with("/game_skill_tittle_985.png")
			and dlg._clock.visible and dlg._clock.deadline_ms == original_deadline and not table._self_timebar.visible
			and not table._prompt.visible and dlg._hint.text.contains("获得1张指定的智囊牌")
			and dlg._cards.size() == 3 and sends == 0 and decision().request_id == d.request_id
			and count_hand() == before and sound_count(0), "real card-name chooser owns the same clock; opening never sends or sounds"): return false
	if not empty_stock:
		await take_photo("03-shengxi-original-card-chooser")
		if not await click(dlg.find_child("ZhiNangCancel", true, false) as Control): return false
		if not check(closed() and button(OPEN).visible and table._self_timebar.visible and original_deadline == deadline_ms()
				and sends == 0 and sound_count(0) and decision().request_id == d.request_id,
				"closing goes back one level without a receipt, card or voice"): return false
		await take_photo("04-shengxi-return-one-level")
		if not await click(button(OPEN)): return false
	var card := dlg.find_child("ZhiNangCard_13_0" if empty_stock else "ZhiNangCard_7_0", true, false) as Control
	if not await click(card): return false
	if not check(sends == 1 and accepted and closed() and count_hand() == before + int(not empty_stock)
			and not decision().has("pc_counsel_offer"), "one name closes the receipt, no fabricated low-stock reopen"): return false
	if not empty_stock:
		if not check(hand(42) != null and hand(42).visible, "one real 无中生有 enters the visible hand"):
			return false
		await take_photo("05-shengxi-named-card-committed")
	return sound_count(int(not empty_stock)) and next_command("name" if not empty_stock else "physical name absent")


func end_quick_reply(take: bool) -> bool:
	if not end_setup(): return false
	await begin_case()
	var before := count_hand()
	if not await click(button(DRAW if take else PASS)): return false
	return check(sends == 1 and accepted and closed() and count_hand() == before + int(take),
		"draw/pass bypasses card chooser and changes held cards only for draw") \
		and sound_count(int(take)) and next_command("draw" if take else "pass")


func chooser_timeout() -> bool:
	if not end_setup(): return false
	await begin_case()
	host.local_pc_play_seconds = 3
	host._clock_kernel = null
	await publish()
	var before := decision()
	var count := count_hand()
	var commands: int = k.replay_record().commands.size()
	host._schedule()
	if not await click(button(OPEN)): return false
	var dlg := dialogs()
	var cutoff := deadline_ms()
	if not check(dlg != null and dlg.visible and cutoff > Time.get_ticks_msec() and dlg._clock.deadline_ms == cutoff,
			"live shortened countdown belongs to the new chooser"): return false
	while decision().get("request_id") == before.request_id and Time.get_ticks_msec() < cutoff + 900:
		await process_frame
	host._timer.stop()
	var history: Array = k.replay_record().commands
	return check(closed() and history.size() > commands and sends == 0
		and history[commands].option == before.pc_counsel_offer.pass and count_hand() == count,
		"host applies exactly the ordinary pass at deadline; no UI wire or voice") \
		and sound_count(0) and next_command("timeout")


func native_skill(spell: int) -> Button:
	var skills: Array = k.view_for(0).players[0].get("native_skill_buttons", [])
	for i in skills.size():
		if int(skills[i].spell) == spell:
			return table._standard_skills[i]
	return null


func signed(index: int) -> bool:
	var mark = table._layout_seats[index].divine_marks
	return mark.visible and "谏喻" in mark._values


func jianyu_pair() -> bool:
	if not record_into_current("01-prepare-private"): return false
	await begin_case()
	if not await click(button("ShengxiPrepareCancel")): return false
	var d := decision()
	var commands: int = k.replay_record().commands.size()
	var picks: Array = table._layout_seats
	if not await click(native_skill(12056)): return false
	if not check(sends == 1 and table._prompt.text.contains("你可选择2名角色")
			and button("ConfirmAction").disabled and table._flow.get_node_or_null("Action_end") == null
			and not signed(0) and not signed(1),
			"JianYu opens a local two-seat draft, no provisional status"): return false
	if not await click(picks[1].face_hit): return false
	if not check(button("ConfirmAction").disabled and decision().request_id == d.request_id,
			"one portrait is insufficient; request stays in the same play phase"): return false
	if not await click(button("TargetDraftCancel")): return false
	if not check(sends == 1 and k.replay_record().commands.size() == commands and decision().request_id == d.request_id
			and button("Action_end") != null and button("Action_end").visible
			and audio.pair_lines.is_empty() and not signed(0) and not signed(1),
			"local target cancel changes no replay command, buff or voice"): return false
	if not (await click(native_skill(12056)) and await click(picks[1].face_hit) and await click(picks[0].face_hit)):
		return false
	if not check(not button("ConfirmAction").disabled, "can pick an opponent and oneself in one draft"):
		return false
	if not await click(picks[0].face_hit): return false
	if not check(button("ConfirmAction").disabled, "retapping a selected portrait removes it from the pair"):
		return false
	if not await click(picks[0].face_hit): return false
	if not await click(picks[2].face_hit): return false
	if not check(not button("ConfirmAction").disabled and table._flow.get_node_or_null("Action_end") == null
			and sends == 1 and audio.pair_lines.is_empty(),
			"a third portrait cannot displace the ready pair or emit a voice"): return false
	await take_photo("06-jianyu-two-portraits-local-draft")
	if not await click(button("ConfirmAction")): return false
	var log_rows: Array = k.replay_record().commands
	var public_view := k.view_for(2)
	if not check(sends == 2 and accepted and log_rows.size() == commands + 1
			and k.view_for(0).players[0].jianyu == [1, 0]
			and public_view.players[0].get("pc_jianyu_sources") == [0]
			and public_view.players[1].get("pc_jianyu_sources") == [0]
			and signed(0) and signed(1) and not signed(2),
			"single atomic ordered pair; the mark is on both recipients, not unrelated seats"): return false
	if not check(audio.played and audio.pair_lines.size() == 1 and audio.pair_lines[0].contains("/SKILL_12056_550_"),
			"the confirmed pair plays one original 12056 AudioStreamMP3"): return false
	await take_photo("07-jianyu-committed-two-marks")
	var peer_cards: int = k.view_for(1).hand.size()
	if not (play("use", 0, 1) and reach(1, "dodge")): return false
	await publish()
	if not check(k.view_for(1).hand.size() == peer_cards + 1 and signed(0) and signed(1),
			"actual Sha designation draws on the paired recipient before Dodge and keeps the buff"): return false
	if not (play("respond", 4) and reach(0, "play") and play("end") and reach(0, Fei.ASK, "prepare")):
		return false
	await publish()
	if not check(not signed(0) and not signed(1) and not k.view_for(0).players[1].has("pc_jianyu_sources"),
			"next actual start clears both signs of this caster"): return false
	await take_photo("08-jianyu-cleared-next-start")
	return next_command("JianYu")
