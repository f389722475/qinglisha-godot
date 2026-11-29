extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Real military room; damage, targeting and both material choices are legal.
const Bri := preload("res://rules/pc_native_shi_xinxianying_rules.gd")
const Stamp := preload("res://presentation/original_pc/table/qingdao_draft.gd")


func start_qing() -> bool:
	var roster := [856, 3, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var roles := M.roles(M.EIGHT)
	roles[1] = "fan"
	roles[3] = "zhong"
	var deck: Array = []
	for id in 136:
		deck.append(["heart" if id % 2 == 0 else "club", id % 13 + 1,
			{1: "qinggang", 4: "sha", 5: "zhuge", 6: "shandian"}.get(id, "shan")])
	k = K.new()
	return check(k.start_military_hero_batch(81, roster[0], M.EIGHT, {"roles": roles, "heroes": roster,
			"deck": deck}, H.REVISION_B5_V1), "real fresh military-8 for QingShi") \
		and reach(0, "play") and play("use", 1) and play("end") and reach(1, "play") \
		and play("use", 5) and play("use", 6) and play("use", 4, 0) and reach(0, "dodge") \
		and play("pass") and reach(0, Bri.ASK, "qing_peer")


func find_surface(key: String) -> Control:
	return table.find_child(key, true, false) as Control


func captured_target(seat: int) -> bool:
	var fp := k.fingerprint()
	var stamp := Stamp.stamp_for(decision())
	if not check(table._layout_seats[0].face_hit.visible and table._layout_seats[0]._targetable
		and button("ConfirmAction").disabled, "only native eligible portraits, including self; confirmation needs a click"):
		return false
	if not await click(table._layout_seats[seat].face_hit): return false
	if not check(sends == 0 and fp == k.fingerprint() and stamp == Stamp.stamp_for(decision())
		and not button("ConfirmAction").disabled, "pointing at a portrait is a draft, not a skill receipt"):
		return false
	return await click(button("ConfirmAction")) and check(sends == 1 and accepted, "one original authority target receipt")


func check_replay() -> bool:
	return check(REPLAY.validate_replay(k.replay_record(), true).ok and k.audit_zones().is_empty(),
		"strict independent replay and physical zones")


func opposing() -> bool:
	if not start_qing(): return false
	await begin_table()
	await take_photo("01-qingshi-native-target")
	if not await captured_target(1): return false
	var own := hand(1)
	if not check(decision().get("stage") == "qing_self" and own != null and own._equipment and not own.disabled
		and int(k._players[0].weapon) == 1 and not table._zone_picker_visible()
		and button("QingShiConfirmOwn").disabled, "different factions first uses actual own hand/equip without an opponent dialog"):
		return false
	await take_photo("02-qingshi-pay-own-equipment")
	var fp := k.fingerprint()
	if not await click(own): return false
	if not check(sends == 1 and k.fingerprint() == fp and own.selected and not button("QingShiConfirmOwn").disabled,
		"select real own equipment as cost without submitting early"):
		return false
	if not await click(button("QingShiConfirmOwn")): return false
	var p: Control = table._zone_picker
	if not check(sends == 2 and accepted and int(k._players[0].weapon) == -1 and p != null and p.visible
		and p._groups.size() == 2 and find_surface("ZoneBack_0") != null and find_surface("ZoneFace_5") != null
		and find_surface("ZoneFace_6") == null and int(k._players[1].judgment[0].id) == 6
		and p._skill_cancel == null and p._multi_confirm == null,
		"QingShi stock only hand/gear, existing public Lightning is not offered; no duplicate confirmation"):
		return false
	await take_photo("03-qingshi-hand-equipment-only")
	if not await click(find_surface("ZoneFace_5")): return false
	return check(sends == 3 and accepted and not p.visible and 1 in k._discard and 5 in k._discard
		and int(k._players[1].judgment[0].id) == 6 and int(k._players[1].weapon) == -1,
		"single native face click discards only offered equipment, not the public judgment") and check_replay()


func self_branch() -> bool:
	if not start_qing(): return false
	await begin_table()
	var old_hand: int = k.view_for(0).hand.size()
	if not await captured_target(0): return false
	return check(k.view_for(0).hand.size() == old_hand + 2 and int(k._players[0].weapon) == 1
		and not table._zone_picker_visible() and button("QingShiConfirmOwn") == null,
		"self is a genuine legal target, same-side rewards and no fabricated discard stage") and check_replay()


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in OS.get_cmdline_user_args() and capture.is_absolute_path()
		and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750),
		"isolated real native-size windows renderer"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(capture)
	var ok := await opposing()
	if is_instance_valid(host): await end_table()
	if ok: ok = await self_branch()
	if is_instance_valid(host): await end_table()
	print("PC_087_QINGSHI_WINDOW_" + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))
