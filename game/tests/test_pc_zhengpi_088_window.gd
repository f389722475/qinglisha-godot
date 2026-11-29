extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Windows viewport clicks through actual military-8. No view replacement.
## Without a capture directory, only the shared widgets/helpers are checked.
const Bi := preload("res://rules/pc_native_batch04_round_campaign.gd")
const Draft := preload("res://content/pc_target_draft.gd")
const Zone := preload("res://content/pc_skill_zone.gd")
const Amount := preload("res://presentation/original_pc/table/charge_amount_controls.gd")
var _wires: Array[String] = []


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not "--isolated-prefs" in OS.get_cmdline_user_args():
		quit(2)
		return
	if capture.is_empty():
		_widget_contracts()
		print("PC_ZHENGPI_088_WIDGETS_", "PASS" if failures == 0 else "FAIL")
		quit(int(failures != 0))
		return
	if not check(capture.is_absolute_path() and DisplayServer.get_name() == "Windows"
		and root.size == Vector2i(1334, 750), "actual isolated Windows viewport 1334x750"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(capture)
	var ok := await _short_number()
	if is_instance_valid(host): await end_table()
	if ok: ok = await _mixed_transfer()
	if is_instance_valid(host): await end_table()
	print("PC_ZHENGPI_088_WINDOW_", "PASS" if ok and failures == 0 else "FAIL")
	quit(int(not ok or failures != 0))


func _widget_contracts() -> void:
	var chooser := Amount.new()
	root.add_child(chooser)
	chooser.submitted.connect(func(wire: String, req: int, rev: int) -> void: _wires.append("%s/%d/%d" % [wire, req, rev]))
	var short := {"request_id": 9, "revision": 8, "pc_charge_amount": {"offers": ["one", "", ""],
		"cancel": "", "quantity_name": "张牌"}}
	chooser.bind(short)
	chooser.arrange(Vector2(1334, 750), true)
	check(chooser.amount == 1 and not chooser._confirm.disabled and not chooser._cancel.visible
		and chooser._stepper._minus.accessibility_name == "减少张牌", "numeric style at 1, no synthetic cancel")
	chooser._stepper.nudge.emit(1)
	check(chooser.amount == 2 and chooser._confirm.disabled and not chooser._stepper._plus.disabled,
		"selector walks configured range; unavailable amount has no receipt")
	chooser._stepper.nudge.emit(1)
	chooser.confirm()
	check(chooser.amount == 3 and chooser._stepper._plus.disabled and _wires.is_empty(),
		"3 remains displayed but cannot be confirmed")
	chooser._stepper.nudge.emit(-1)
	chooser._stepper.nudge.emit(-1)
	chooser.confirm()
	chooser.confirm()
	check(_wires == ["one/9/8"], "return to one emits one original receipt")
	var stock := {"request_id": 10, "revision": 9, "pc_charge_amount": {"offers": ["tun_one", "tun_two"], "cancel": "tun_cancel"}}
	chooser.bind(stock)
	chooser.arrange(Vector2(1334, 750), true)
	check(chooser.amount == 1 and chooser._cancel.visible and chooser._stepper._plus.accessibility_name == "增加蓄力点",
		"previous charge stepper keeps default behavior and cancel")
	chooser.free()

	var raw := {"kind": Bi.ASK, "actor": 0, "target": 1, "stage": "bi_take", "effect": Bi.BI, "options": [
		{"action": "hidden", "id": "hidden", "target": 1, "card": -1},
		{"action": "remove_weapon", "id": "weapon", "target": 1, "card": 0},
		{"action": "remove_judgment", "id": "judge", "target": 1, "card": 2},
	]}
	var spec := Zone.exact_group(raw, 3, 1627, Zone.HAND | Zone.EQUIP | Zone.JUDGE, 3)
	check(not spec.is_empty() and spec.min == 3 and spec.max == 3
		and spec.offered.size() == 5 and spec.offered.h0.card == -1 and spec.offered.c0.card == 0,
		"three-region exact selection includes anonymous slots and card id zero")
	check(Zone.checked_group(spec, "pc_zone_group:h0,c0,c2").get("zone_choices", []).size() == 3
		and Zone.checked_group(spec, "pc_zone_group:h0,c0").is_empty()
		and Zone.checked_group(spec, "pc_zone_group:h0,h0,c0").is_empty()
		and Zone.checked_group(spec, "pc_zone_group:h0,c1,c2").is_empty(),
		"confirm exact canonical set, reject incomplete, repeated and unseen physical IDs")
	check(Zone.exact_group(raw, 3, 1627, Zone.HAND | Zone.EQUIP, 3).is_empty()
		and Zone.exact_group(raw, 0, 1627, Zone.HAND | Zone.EQUIP | Zone.JUDGE, 3).is_empty(),
		"reject zone outside authorized scope and insufficient count")
	var optional := raw.duplicate(true)
	optional.options.append({"action": "pass", "id": "pass", "target": -1, "card": -1})
	check(Zone.exact_group(optional, 3, 1627, 7, 3).is_empty(), "exact no-close group cannot inherit optional pass")


func _boot(short: bool) -> bool:
	var ids := [3, 906, 9, 10, 14, 19, 25, 28] if short else [906, 3, 9, 10, 14, 19, 25, 28]
	var roster: Array = ids.map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	var kinds := {0:"qinggang", 1:"zhuge", 2:"qinggang", 3:"zhuge", 32:"qinggang", 33:"zhuge"} if short else {
		1:"qinggang", 2:"shandian"}
	for id in range(136):
		deck.append(["heart" if id % 2 == 0 else "club", id % 13 + 1, kinds.get(id, "shan")])
	var roles := M.roles(M.EIGHT)
	if not short:
		var role: String = roles[0]
		roles[0] = roles[1]
		roles[1] = role
	k = K.new()
	var target := 0 if short else 1
	if not (check(k.start_military_hero_batch(81, roster[0], M.EIGHT,
		{"roles": roles, "heroes": roster, "deck": deck}, H.REVISION_B5_V1), "actual military game begins")
		and reach(target, "play")):
		return false
	for id: int in kinds:
		if not play("use", id): return false
	return play("end") and reach(1 - target, Bi.ASK, "bi_peers")


func _begin_live() -> void:
	await begin_table()
	_wires.clear()
	table.choice_requested.connect(func(_r: int, _v: int, wire: String) -> void: _wires.append(wire))


func _short_number() -> bool:
	if not (_boot(true) and check(submit(Draft.option_id([0])).ok, "other real caster selects this seat")
		and reach(0, Bi.ASK, "bi_number")): return false
	var d := decision()
	var numeric: Dictionary = d.get("pc_charge_amount", {})
	if not check(not numeric.is_empty() and numeric.offers.size() == 3 and not String(numeric.offers[0]).is_empty()
		and numeric.offers[1] == "" and numeric.offers[2] == "" and k._players[0].hand.is_empty(),
		"real target has only public weapon, configured 1..3 is greater than available receipts"):
		return false
	await _begin_live()
	var chooser: Control = table._charge_amount
	var original := k.fingerprint()
	if not check(chooser != null and chooser.visible and chooser.amount == 1 and not chooser._cancel.visible
		and not chooser._confirm.disabled and table._self_timebar.visible, "original on-table number stepper and one timer"):
		return false
	var deadline: int = table._self_timebar.deadline_ms
	var increase := chooser.find_child("IncreaseAmount", true, false) as Control
	var decrease := chooser.find_child("DecreaseAmount", true, false) as Control
	if not (await click(increase) and await click(increase)): return false
	if not check(chooser.amount == 3 and chooser._confirm.disabled and table._self_timebar.deadline_ms == deadline
		and _unchanged(d, original, 0), "number 3 visible but infeasible, no send and no clock reset"):
		return false
	await take_photo("01-zhengpi-three-with-only-one-card")
	if not (await click(decrease) and await click(decrease)): return false
	if not check(chooser.amount == 1 and not chooser._confirm.disabled and _unchanged(d, original, 0),
		"restoring feasible amount enables standard confirm"): return false
	if not await click(chooser._confirm): return false
	return check(sends == 1 and accepted and _wires == [numeric.offers[0]] and not chooser.visible
		and decision().stage == "bi_take" and int(decision().actor) == 1,
		"one ordinary number receipt, returns to different real actor") and _strict()


func _mixed_transfer() -> bool:
	if not _boot(false): return false
	await _begin_live()
	var d := decision()
	var original := k.fingerprint()
	if not check(button("ConfirmAction").disabled and button("TargetDraftCancel") != null and table._layout_seats[0].disabled,
		"initial draft excludes self, normal confirm and cancel"): return false
	if not (await click(table._layout_seats[1].face_hit) and _unchanged(d, original, 0)): return false
	await take_photo("02-zhengpi-native-avatar-draft")
	if not await click(button("ConfirmAction")): return false
	if not check(sends == 1 and accepted and _wires == [Draft.option_id([1])]
		and decision().stage == "bi_number" and int(decision().actor) == 1,
		"confirmed target changes authority once to that player"): return false
	var num: Dictionary = decision().pc_charge_amount
	if not check(submit(num.offers[2]).ok and reach(0, Bi.ASK, "bi_take"), "other player really permits exactly three"): return false
	await publish()
	d = decision()
	original = k.fingerprint()
	var modal: Control = table._zone_picker
	var confirm := button("SourceZoneConfirm")
	if not check(modal != null and modal.visible and modal._groups.size() == 3 and modal._title.texture != null
		and modal._yin_clock.visible and not table._self_timebar.visible and confirm != null and confirm.disabled
		and button("SourceZoneCancel") == null, "stock three-region modal owns one clock and requires exactly three"):
		return false
	var weapon := button("ZoneFace_1") as Tile
	var judge := button("ZoneFace_2") as Tile
	var back := button("ZoneBack_0") as Tile
	var previous_hand: int = k._players[1].hand.size()
	if not check(weapon != null and judge != null and back != null and back._back
		and k.view_for(1).decision.is_empty(), "real visible weapon/judgment and no leaked remote hand IDs"):
		return false
	if not (await click(weapon) and await click(judge)): return false
	if not check(confirm.disabled and _unchanged(d, original, 1), "two field clicks do not gain anything early"): return false
	if not (await click(back) and _unchanged(d, original, 1) and not confirm.disabled): return false
	await take_photo("03-zhengpi-three-zones-exact-selection")
	if not await click(confirm): return false
	if not check(sends == 2 and accepted and _wires.back() == "pc_zone_group:h0,c1,c2"
		and not modal.visible and decision().stage == "bi_give" and 1 in k._players[0].hand and 2 in k._players[0].hand
		and int(k._players[1].weapon) == -1 and k._players[1].judgment.is_empty() and k._players[1].hand.size() == previous_hand - 1,
		"one mixed selection receives one opaque physical card plus two actual public entities"): return false
	d = decision()
	original = k.fingerprint()
	if not check(button("ConfirmAction").disabled and button("SkillCancel") == null
		and hand(28) != null and hand(29) != null and hand(30) != null, "equal return uses own hand material, no cancel"): return false
	if not (await click(hand(28)) and await click(hand(29)) and await click(hand(30))
		and _unchanged(d, original, 2) and not button("ConfirmAction").disabled): return false
	await take_photo("04-zhengpi-exact-return-own-cards")
	if not await click(button("ConfirmAction")): return false
	return check(sends == 3 and accepted and [28, 29, 30].all(func(id: int) -> bool: return id in k._players[1].hand)
		and decision().get("stage") != "bi_give", "own cards move only on final confirm, one actual return") and _strict()


func _unchanged(d: Dictionary, original: String, count: int) -> bool:
	var now := decision()
	return (k.fingerprint() == original and int(d.request_id) == int(now.request_id)
		and int(d.revision) == int(now.revision) and sends == count and _wires.size() == count)


func _strict() -> bool:
	return check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
		"strict independent replay and physical card conservation")
