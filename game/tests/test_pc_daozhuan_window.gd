extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Native room surface with real physical cards, action request and mouse input.
const Dao := preload("res://presentation/original_pc/table/daozhuan_draft.gd")
const Yu := preload("res://rules/pc_native_shi_yuji_rules.gd")


func boot() -> bool:
	var roster := [825, 3, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 140:
		var kind: String = {4: "sha", 5: "qinggang", 2: "sha"}.get(id, "shan")
		deck.append(["heart" if id % 2 == 0 else "club", id % 13 + 1, kind])
	k = K.new()
	return check(k.start_military_hero_batch(81, roster[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": roster, "deck": deck}, H.REVISION_B5_V1)
		and reach(0, "play"), "natural new military-8 forms replay")


func skill() -> Control:
	var rail: Array = host.current_view().players[0].native_skill_buttons
	for i in rail.size():
		if rail[i].key == Dao.SKILL: return table._standard_skills[i]
	return null


func ui(node_name: String) -> Control:
	return table.find_child(node_name, true, false) as Control


func draft_unchanged(fingerprint: String, stamp: Vector2i, hint: String) -> bool:
	return check(k.fingerprint() == fingerprint and sends == 0 and Dao.stamp_for(decision()) == stamp, hint)


func last(kind: String) -> Dictionary:
	var events: Array = k.view_for(0).events.filter(func(event: Dictionary) -> bool: return event.kind == kind)
	return {} if events.is_empty() else events.back()


func ledger() -> bool:
	return check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
		"true zone accounting and strict independent forms replay")


func own_turn() -> bool:
	if not boot(): return false
	await begin_table()
	var stamp := Dao.stamp_for(decision())
	var before := k.fingerprint()
	var duplicates: Array = table._flow.get_children().filter(func(node: Node) -> bool:
		return String(node.name).begins_with("Action_pc_native_daozhuan"))
	if not check(duplicates.is_empty() and skill() != null, "only the original HUD skill entry, not per-target action spam"):
		return false
	if not await click(skill()): return false
	if not check(table._dao.phase == Dao.Phase.MATERIAL and not table._dao_modal_open()
		and button("DaoZhuanMaterialConfirm").disabled and hand(0) != null and not hand(0).disabled,
		"own turn starts on real hand/gear, no name picker and no enabled confirm"):
		return false
	await take_photo("01-own-real-material-draft")
	if not await click(hand(0)) or not await click(button("DaoZhuanMaterialConfirm")): return false
	if not draft_unchanged(before, stamp, "material confirm only stages a cost on the same deadline"): return false
	if not check(table._magic_basic.visible and hand(0) != null and k._players[0].hand.has(0),
		"existing basic-only declaration appears without paying"):
		return false
	await take_photo("02-own-basic-declaration")
	if not await click(ui("MagicCancel")): return false
	if not draft_unchanged(before, stamp, "cancel from declaration changes no card or skill flag"): return false
	if not await click(skill()) or not await click(hand(0)) or not await click(button("DaoZhuanMaterialConfirm")):
		return false
	if not await click(ui("Magic_1_6")): return false
	if not check(not table._magic_basic.visible and hand(Dao.VIRTUAL_CARD_ID) != null
		and hand(Dao.VIRTUAL_CARD_ID).selected and button("DaoZhuanCommit").disabled,
		"declaration creates only the selected marked virtual Fire Sha; aim still required"):
		return false
	if not await click(table._layout_seats[1].face_hit): return false
	if not draft_unchanged(before, stamp, "selecting actual portrait still emits no command"): return false
	await take_photo("03-own-virtual-aim")
	if not await click(button("DaoZhuanCommit")): return false
	var use := last("use")
	var cost := last("card_put_discard")
	return check(sends == 1 and accepted and cost.get("shown", {}).get("id") == 0 and 0 in k._discard
		and use.get("skill_form") == Yu.DAOSKILL and use.get("nature") == "fire" and use.get("virtual", false)
		and use.get("materials") == [] and not table._dao.active() and hand(Dao.VIRTUAL_CARD_ID) == null,
		"one final receipt discards real card and uses independent virtual Fire Sha, resetting the draft") and ledger()


func off_turn() -> bool:
	if not (boot() and reach(1, "play") and play("use", 5) and play("use", 4, 0) and reach(0, "dodge")): return false
	await begin_table()
	var stamp := Dao.stamp_for(decision())
	var before := k.fingerprint()
	var prior: Array = k._players[1].hand.duplicate()
	if not await click(skill()): return false
	if not check(table._dao_material != null and table._dao_material.visible and ui("DaoCurrentRow") != null
		and ui("DaoOwnRow") != null and ui("DaoFace_1_5") != null and ui("DaoFace_0_0") != null
		and ui("DaoHidden_0") != null and ui("DaoHidden_%d" % prior.size()) == null
		and prior.all(func(id: int) -> bool: return ui("DaoFace_1_%d" % id) == null),
		"real two-row dialog: local faces and public weapon, each private opponent card only a back"):
		return false
	await take_photo("04-offturn-two-source-rows")
	if not await click(ui("DaoHidden_0")) or not check(not button("DaoPaymentConfirm").disabled, "first back arms local confirmation"):
		return false
	if not await click(ui("DaoHidden_0")) or not check(button("DaoPaymentConfirm").disabled, "second tap unselects only the local back"):
		return false
	if not await click(ui("DaoPaymentCancel")) or not draft_unchanged(before, stamp, "material cancel retains original response"):
		return false
	if not await click(skill()) or not await click(ui("DaoHidden_0")) or not await click(button("DaoPaymentConfirm")):
		return false
	if not check(table._magic_basic.visible and ui("Magic_1_0").disabled and not ui("Magic_2_0").disabled,
		"actual dodge request enables only Shan, no inactive basic form"):
		return false
	await take_photo("05-offturn-shan-only")
	if not await click(ui("Magic_2_0")) or not draft_unchanged(before, stamp, "Shan declaration still does not discard an opponent back"):
		return false
	await take_photo("06-offturn-virtual-shan")
	if not await click(button("DaoZhuanCommit")): return false
	var rsp := last("respond")
	var cost := last("card_put_discard")
	return check(sends == 1 and accepted and int(cost.get("target", -1)) == 1 and cost.get("shown", {}).get("id") in prior
		and k._players[1].hand.size() == prior.size() - 1 and k._players[1].weapon == 5
		and rsp.get("skill_form") == Yu.DAOSKILL and rsp.get("card") == "shan" and rsp.get("materials") == []
		and not table._dao.active(), "one final Shan receipt discards exactly one previously hidden card and preserves equipment") and ledger()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and capture.is_absolute_path() and DisplayServer.get_name() == "Windows"
		and root.size == Vector2i(1334, 750), "real isolated Windows viewport at 1334x750"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(capture)
	var ok := await own_turn()
	if is_instance_valid(host): await end_table()
	if ok: ok = await off_turn()
	if is_instance_valid(host): await end_table()
	print("PC_084_DAOZHUAN_WINDOW_" + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures != 0))
