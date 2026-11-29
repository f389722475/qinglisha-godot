extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Real local military-8 table: no replacing snapshots or stub targets.
const Qing := preload("res://rules/pc_native_shi_guoyuan_rules.gd")
const Tide := preload("res://rules/pc_native_divine_tempest_rules.gd")
const Draft := preload("res://presentation/original_pc/table/qingdao_draft.gd")


func boot(hero: int, kinds: Dictionary) -> bool:
	var roster := [hero, 3, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 136:
		deck.append(["heart" if id % 2 == 0 else "club", id % 13 + 1, kinds.get(id, "shan")])
	k = K.new()
	return check(k.start_military_hero_batch(81, roster[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": roster, "deck": deck}, H.REVISION_B5_V1)
		and k.replay_record().form_rules == "native-military-forms-26", "real military-8 forms26") and reach(0, "play")


func local_control(key: String) -> Control:
	return table.find_child(key, true, false) as Control


func local_untouched(hash_before: String, stamp: Vector2i, submitted: int) -> bool:
	return check(k.fingerprint() == hash_before and Draft.stamp_for(decision()) == stamp and sends == submitted,
		"on-screen draft does not submit, change the authority, or restart the request")


func strict() -> bool:
	return check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
		"strict independent replay and physical card conservation")


func open_qing() -> bool:
	return boot(843, {1: "qinggang", 2: "shandian", 4: "sha", 5: "zhuge", 6: "shandian"}) \
		and play("use", 1) and play("use", 2) and play("end") \
		and reach(1, "play") and play("use", 5) and play("use", 6) and play("use", 4, 0) \
		and reach(0, "dodge") and play("pass") and reach(0, Qing.ASK, "qing_choice")


func choose_qing(seat: int) -> bool:
	return await click(button("NativeOption_QingDaoStrip")) \
		and await click(table._layout_seats[seat].face_hit) and await click(button("QingDaoConfirmPortrait"))


func qing_other() -> bool:
	if not open_qing(): return false
	await begin_table()
	var hash_before := k.fingerprint()
	var d := decision()
	var stamp := Draft.stamp_for(d)
	var count_before: int = k.view_for(1).hand.size()
	if not (await choose_qing(1) and local_untouched(hash_before, stamp, 0)): return false
	var picker: Control = table._zone_picker
	if not check(picker != null and picker.visible and picker._groups.size() == 3 and picker._yin_clock.visible
		and local_control("ZoneFace_5") != null and local_control("ZoneFace_6") != null and local_control("ZoneBack_0") != null,
		"other-seat route has anonymous backs, real equipment and public judgment in three native regions"):
		return false
	var deadline: int = picker._yin_clock.deadline_ms
	await take_photo("01-qingdao-three-regions")
	if not await click(button("SourceZoneCancel")): return false
	if not (check(not picker.visible and button("NativeOption_QingDaoStrip").visible, "closing restores SelectedAct, not a pass")
		and local_untouched(hash_before, stamp, 0) and await choose_qing(1)):
		return false
	if not check(picker.visible and picker._yin_clock.deadline_ms == deadline,
		"same authority deadline survives closing and reopening"):
		return false
	if not await click(local_control("ZoneFace_5")): return false
	return check(sends == 1 and accepted and 5 in k._discard and int(k._players[1].weapon) == -1
		and k.view_for(1).hand.size() == count_before and not picker.visible,
		"single actual field-card click commits exactly one discard, no other hand movement") \
		and strict()


func qing_self() -> bool:
	if not open_qing(): return false
	await begin_table()
	var hash_before := k.fingerprint()
	var stamp := Draft.stamp_for(decision())
	if not (await choose_qing(0) and local_untouched(hash_before, stamp, 0)): return false
	var gear := hand(1)
	var judge := hand(2)
	var confirm := button("QingDaoConfirmOwn")
	if not check(gear != null and gear._equipment and not gear.disabled and judge != null and judge._judge_material
		and not judge.disabled and hand(0) != null and not hand(0).disabled and confirm != null and confirm.disabled
		and not table._zone_picker_visible(), "self route uses actual hand plus equipped/judgment tile proxies without modal"):
		return false
	await take_photo("02-qingdao-self-proxies")
	if not (await click(judge) and local_untouched(hash_before, stamp, 0)): return false
	confirm = button("QingDaoConfirmOwn")
	if not check(judge.selected and not confirm.disabled, "selecting real delayed trick only raises the draft card"): return false
	await take_photo("03-qingdao-self-judgment-raised")
	if not await click(confirm): return false
	return check(sends == 1 and accepted and 2 in k._discard and k._players[0].judgment.is_empty()
		and int(k._players[0].weapon) == 1 and hand(2) == null and hand(1) == null,
		"final confirm removes only the actual selected judgment and clears both proxies") and strict()


func tide_window() -> bool:
	if not (boot(870, {}) and play("end") and reach(0, Tide.ASK, "wave_zone") and play("wave_hand")
		and reach(0, Tide.ASK, "wave_peers")):
		return false
	await begin_table()
	var stamp := Draft.stamp_for(decision())
	var hash_before := k.fingerprint()
	if not check(button("ConfirmAction").disabled and button("TargetDraftCancel") == null,
		"native target list needs at least one and cannot be cancelled"):
		return false
	if not (await click(table._layout_seats[2].face_hit) and await click(table._layout_seats[1].face_hit)
		and local_untouched(hash_before, stamp, 0)): return false
	await take_photo("04-tiantao-two-targets-draft")
	if not await click(button("ConfirmAction")): return false
	var p: Control = table._zone_picker
	if not check(accepted and sends == 1 and p != null and p.visible and p._groups.size() == 1
		and p._skill_cancel == null and p._multi_confirm == null and p._groups[0].label.text == "手\n牌",
		"target list submits once into a mandatory native hand-only row"):
		return false
	await take_photo("05-tiantao-native-single-hand-row")
	var first: int = int(decision().target)
	var count_before: int = k.view_for(first).hand.size()
	if not await click(local_control("ZoneBack_0")): return false
	if not check(sends == 2 and accepted and k.view_for(first).hand.size() == count_before - 1
		and int(decision().target) != first and p.visible and p._groups.size() == 1,
		"one click consumes one hidden card and advances directly to the next frozen target"):
		return false
	if not await click(local_control("ZoneBack_0")): return false
	return check(sends == 3 and accepted and not p.visible and decision().get("stage", "") != "wave_peers"
		and decision().get("stage", "") != "wave_card", "second target resolves once, no return to iterative target selection") and strict()


func tide_public_window(zone: String) -> bool:
	var kind := "zhuge" if zone == "equip" else "shandian"
	if not (boot(870, {4: kind}) and play("end") and reach(0, Tide.ASK, "wave_zone")
		and play("wave_equip") and reach(1, "play") and play("use", 4) and play("end")
		and reach(0, "play") and play("end") and reach(0, Tide.ASK, "wave_zone")
		and play("wave_" + zone) and reach(0, Tide.ASK, "wave_peers")):
		return false
	await begin_table()
	if not (await click(table._layout_seats[1].face_hit) and await click(button("ConfirmAction"))): return false
	var p: Control = table._zone_picker
	var expected := "装\n备\n牌" if zone == "equip" else "判\n定\n牌"
	if not check(accepted and sends == 1 and p != null and p.visible and p._groups.size() == 1
		and p._groups[0].label.text == expected and p._groups[0].tiles.size() == 1
		and p._skill_cancel == null and local_control("ZoneBack_0") == null,
		"same-zone only, a public physical face in one labeled row: " + zone):
		return false
	await take_photo("06-tiantao-native-single-equipment-row" if zone == "equip" else "07-tiantao-native-single-judgment-row")
	var before_events: Array = k.view_for(0).events
	var seq := int(before_events.back().seq) if not before_events.is_empty() else -1
	if not await click(local_control("ZoneFace_4")): return false
	# The same receipt can advance to the next player's normal draw. Check
	# this skill's actual removal, not that later legal draws stay frozen.
	var moves: Array = k.view_for(0).events.filter(func(ev: Dictionary) -> bool:
		return int(ev.seq) > seq and ev.kind == "discard" and int(ev.actor) == 1 and String(ev.reason).begins_with(Tide.TAO))
	return check(sends == 2 and accepted and moves.size() == 1 and int(moves[0].shown.id) == 4
		and not p.visible, "one physical public card removed without touching the hand: " + zone) and strict()


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in OS.get_cmdline_user_args() and capture.is_absolute_path()
		and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750),
		"isolated real Windows renderer at 1334x750"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(capture)
	var ok := await qing_other()
	if is_instance_valid(host): await end_table()
	if ok: ok = await qing_self()
	if is_instance_valid(host): await end_table()
	if ok: ok = await tide_window()
	if is_instance_valid(host): await end_table()
	if ok: ok = await tide_public_window("equip")
	if is_instance_valid(host): await end_table()
	if ok: ok = await tide_public_window("judge")
	if is_instance_valid(host): await end_table()
	print("PC_086_ZONE_WINDOW_" + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))
