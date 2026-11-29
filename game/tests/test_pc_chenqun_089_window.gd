extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Native-size mouse paths using ordinary use/dodge/end receipts, not staged views.
const Chen := preload("res://rules/pc_native_shi_chenqun_rules.gd")
var _sent: Array[String] = []


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in OS.get_cmdline_user_args() and capture.is_absolute_path()
			and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750),
			"isolated real 1334x750 Windows viewport"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(capture)
	var good := await _fa_empty_other()
	if is_instance_valid(host): await end_table()
	if good: good = await _fa_pay()
	if is_instance_valid(host): await end_table()
	if good: good = await _ding_self()
	if is_instance_valid(host): await end_table()
	print("PC_CHENQUN_089_WINDOW_", "PASS" if good and failures == 0 else "FAIL")
	quit(int(not good or failures > 0))


func _boot(seat_0: int, seat_1: int, cards: Dictionary) -> bool:
	var heroes := [seat_0, seat_1, 9, 10, 14, 19, 25, 26].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 136: deck.append(cards.get(id, ["heart", id % 13 + 1, "shan"]))
	k = K.new()
	return check(k.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1)
		and k._native_089_skill_cast_rules(), "real military-eight fixture on current form rules")


func _open() -> void:
	sends = 0
	accepted = false
	_sent.clear()
	await begin_table()
	table.choice_requested.connect(func(_request: int, _rev: int, wire: String) -> void: _sent.append(wire))


func _strict() -> bool:
	return check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
		"physical zones conserved and independent strict replay")


func _fa_empty_other() -> bool:
	if not (_boot(921, 3, {0: ["spade", 7, "sha"], 1: ["club", 2, "guohe"],
			2: ["club", 3, "guohe"], 3: ["club", 4, "guohe"], 32: ["diamond", 1, "qinggang"]})
		and reach(0, "play")): return false
	for id in [1, 2, 3]:
		if not (play("use", id, 1) and reach(0, "dismantle") and play("hidden") and reach(0, "play")): return false
	var other_hand: Array = k._players[1].hand
	if not check(other_hand.size() == 1, "only one physical dodge remains after legal dismantles"): return false
	var last := int(other_hand.front())
	if not (play("use", 0, 1) and reach(1, "dodge") and play("respond", last) and reach(0, Chen.ASK, "fa_choice")): return false
	var d := decision()
	if not check(d.target == 1 and other_hand.is_empty() and offer("discard_next").is_empty()
		and k.submit(0, d.request_id, d.revision, k._opt("discard_next", -1, 1, Chen.FA, Chen.FA).id).get("reason") == "not_offered",
		"empty target cannot take the discard branch at the authority"): return false
	await _open()
	var draw := button("NativeOption_draw")
	var drop := button("NativeOption_discard_next")
	var pass_button := button("NativeOption_pass")
	if not check(draw != null and drop != null and pass_button != null and drop.disabled
		and draw.text.ends_with("摸1张牌") and drop.text.ends_with("弃1张牌") and pass_button.text == "取消"
		and draw.position.x < drop.position.x and drop.position.x < pass_button.position.x,
		"named source option row retains the disabled middle button"): return false
	await take_photo("01-faen-empty-discard-disabled")
	if not (await click(drop) and check(sends == 0, "disabled art submits nothing")
		and await click(draw) and check(sends == 1 and accepted and other_hand.size() == 1,
		"draw option clicks once and applies immediately, without a confirm dialog")): return false
	var area: Control = table._layout_seats[0].divine_marks
	if not check(k.view_for(1).players[0].get("faen_pending") == "discard" and "法恩 弃牌" in area._values
		and k.view_for(0).hand.all(func(row: Dictionary) -> bool: return not row.get("native_red_tags", []).has(1658)),
		"pending alternative labels the general, not a card"): return false
	await take_photo("04-faen-pending-portrait-mark")
	if not (reach(0, "play") and play("use", 32) and reach(0, Chen.ASK, "fa_pay")): return false
	await publish()
	if not check(not k.view_for(1).players[0].has("faen_pending") and "法恩 弃牌" not in area._values,
		"next real use clears the queued status before its other effect"): return false
	return _strict()


func _fa_pay() -> bool:
	if not (_boot(3, 921, {0: ["spade", 5, "qinggang"], 4: ["club", 6, "sha"]})
		and reach(0, "play") and play("use", 0) and play("end")
		and reach(1, "play") and play("use", 4, 0) and reach(0, "dodge")
		and play("respond", 1) and reach(1, Chen.ASK, "fa_choice")
		and check(decision().target == 0 and k.view_for(0).decision.is_empty(), "only owner sees the empowered option row")
		and play("discard_next", -1, 0) and reach(0, Chen.ASK, "fa_pay")): return false
	var d := decision()
	var receipt := offer("discard", 0)
	if not check(k.view_for(1).decision.is_empty() and not receipt.is_empty() and d.pc_material_edit.cards.has(0)
		and offer("pass").is_empty(), "separate payer owns the mandatory equipment/hand receipt"): return false
	await _open()
	var gear := table._layout_seats[0].equipment.get_node_or_null("Weapon") as Button
	var frozen := k.fingerprint()
	if not check(gear != null and not gear.disabled and hand(0) == null
		and button("ConfirmAction").disabled and button("SkillCancel") == null,
		"native mandatory pick uses actual slot, no duplicate tile and no cancel button"): return false
	if not (await click(hand(2)) and check(hand(2).selected, "physical hand card can be drafted")
		and await click(hand(2)) and check(button("ConfirmAction").disabled, "same click undoes the local draft")
		and await click(gear) and check(sends == 0 and frozen == k.fingerprint() and not button("ConfirmAction").disabled,
		"equipment draft does not move a card before confirmation")): return false
	await take_photo("02-faen-target-pays-own-gear")
	if not (await click(button("ConfirmAction")) and check(sends == 1 and accepted and _sent == [receipt.id]
		and int(k._players[0].weapon) == -1 and 0 in k._discard,
		"ordinary confirm sends the same authorized one-card receipt once")): return false
	return _strict()


func _ding_self() -> bool:
	if not (_boot(921, 3, {0: ["spade", 5, "qinggang"]}) and reach(0, "play")
		and play("use", 0) and play("end") and reach(0, Chen.ASK, "ding_peer")): return false
	var opt := offer("choose_peer", -1, 0)
	if not check(not opt.is_empty() and offer("choose_peer", -1, 1).is_empty(), "actual turn ledger makes only self eligible"):
		return false
	var initial: int = k.view_for(0).hand.size()
	await _open()
	if not check(button("ConfirmAction").disabled and table._layout_seats[0]._targetable
		and not table._layout_seats[1]._targetable and "摸2张牌" in table._prompt.text,
		"sole self remains a selectable portrait, not an implicit choice"): return false
	var frozen := k.fingerprint()
	if not (await click(table._layout_seats[1].face_hit) and check(table._face_tip != null
			and table._face_tip.visible and table._face_tip.text == "失去牌不足" and not table._pc_modal_open(),
		"ineligible other portrait explains why without opening inspection")
		and await click(table._layout_seats[0].face_hit) and check(sends == 0 and k.fingerprint() == frozen
			and not button("ConfirmAction").disabled, "self click is a real portrait draft")): return false
	await take_photo("03-dingpin-self-and-max-loss-reason")
	return (await click(button("ConfirmAction")) and check(sends == 1 and accepted and _sent == [opt.id]
		and k.view_for(0).hand.size() == initial + 2 and int(k._players[0].b8_ding_round) >= 1,
		"confirm once applies exactly two draws and records the round limit") and _strict())
