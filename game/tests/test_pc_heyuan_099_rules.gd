extends "res://tests/test_pc_zhenwei_095.gd"
## Only native military-8 live decisions; all costs and wounds are earned by play.
const Ai := preload("res://rules/identity_ai.gd")


func _run() -> void:
	var archives := {}
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--legacy-paid="): archives[2] = arg.trim_prefix("--legacy-paid=")
		if arg.begins_with("--legacy-zero="): archives[0] = arg.trim_prefix("--legacy-zero=")
	if archives.size() != 2 or "--isolated-prefs" not in args:
		quit(2)
		return
	var ok := old_receipts(archives) and joint_receipt() and zero_and_cancel() and ai_self_choice()
	print("PC_HEYUAN_099_RULES_" + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))


func old_receipts(archives: Dictionary) -> bool:
	for cost: int in [2, 0]:
		var path: String = archives[cost]
		var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if path.is_absolute_path() else null
		if not check(row is Dictionary and row.get("form_rules") == K.NATIVE_097_CAST_RULES
				and REPLAY.validate_replay(row, true).ok,
				"forms34 still replays historical peer/pay/commit with original cost %d" % cost):
			return false
	return true


func begin_heyuan(cost: int, equipment := false, wounded_self := false) -> bool:
	var heroes := [880, 3, 9, 10, 14, 19, 25, 26].map(func(id: int) -> String: return H.key(id))
	var setup_cards := {0: "qinggang", 1: "shandian"} if equipment else ({0: "juedou", 1: "sha", 4: "sha"} if wounded_self else {})
	var deck: Array = []
	for id in 120:
		deck.append(["heart" if id % 2 == 0 else "spade", id % 13 + 1, setup_cards.get(id, "shan")])
	k = K.new()
	if not (k.start_military_hero_batch(981, heroes[0], M.EIGHT,
			{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1) and reach(0, "play")):
		return false
	if equipment and not (play("use", 0, 0) and play("use", 1, 0) and reach(0, "play")):
		return false
	if wounded_self and not (play("use", 0, 1) and reach(1, "duel") and play("respond", 4)
			and reach(0, "duel") and play("pass") and reach(0, "play")):
		return false
	if not check(submit(Draft.option_id([1])).ok, "legal 武将牌 target for 1540"):
		return false
	if not (seal([2, 3]) if cost > 0 else play("pass")) or not play("pass"):
		return false
	return check(submit(effect([1, 2])).ok and k._players[0].get("b35_zw_paid") == cost
		and k._players[0].get("b35_zw_last") == "draw" and k._can_recover(1),
		"last 镇围 effect comes from the actual damage-then-draw resolution") \
		and reach(0, Bonds.ASK, Bonds.HY_JOINT)


func modern_trace() -> bool:
	return check(k._native_099_skill_cast_rules(), "current authority uses the atomic Heyuan contract") and strict()


func joint_receipt() -> bool:
	if not begin_heyuan(2, true): return false
	var d := decision()
	var spec: Dictionary = d.pc_material_edit
	var own_hand: Array = k._players[0].hand.duplicate()
	var held := int(own_hand[0])
	var foreign := int(k._players[1].hand[0])
	var n := seq()
	var prior := k._discard.duplicate()
	if not check(d.get("pc_heyuan_edit", false) and d.get("pc_reply_clock", false)
			and d.hint.contains("弃2张") and spec.min == 2 and spec.max == 2 and spec.targets == [1]
			and 0 in spec.cards and held in spec.cards and 1 not in spec.cards and foreign not in spec.cards
			and d.options.size() == 1 and d.options[0].action == "pass" and k.view_for(1).decision.is_empty(),
			"private exact-cost hand/equipment projection; judgment/rival/healthy seats never offered"):
		return false
	for wire: String in ["choose_peer:-1:1:mou_heyuan:mou_heyuan", Draft.option_id([1]), EDIT.option_id([held], 1),
			EDIT.option_id([held, held], 1), EDIT.option_id([held, foreign], 1), EDIT.option_id([held, 1], 1),
			EDIT.option_id([0, held], 2), EDIT.option_id([0, held, int(own_hand[1])], 1)]:
		if not check(not submit(wire).ok and seq() == n and decision().request_id == d.request_id
				and k._discard == prior and k._players[0].weapon == 0,
				"invalid receipt cannot split or partially pay: " + wire):
			return false
	var id := EDIT.option_id([held, 0], 1)
	if not check(not k.submit(1, d.request_id, d.revision, id).ok
			and not k.submit(0, d.request_id, int(d.revision) - 1, id).ok and seq() == n,
			"wrong actor and stale revision cannot activate"):
		return false
	var events_start := k._event_serial
	if not check(submit(id).ok and seq() == n + 1 and k.replay_record().commands.back().option == id
			and [held, 0].all(func(card: int) -> bool: return card in k._discard)
			and k._players[0].weapon == -1 and k._events.any(func(e: Dictionary) -> bool:
				return e.seq > events_start and e.kind == "draw" and e.actor == 1 and e.amount == 3)
			and k._events.filter(func(e: Dictionary) -> bool:
				return e.seq > events_start and e.kind == "skill_mark" and e.get("skill") == Bonds.HY).size() == 1
			and k._players[0].b35_helpers == [1] and not decision().get("pc_heyuan_edit", false),
			"one receipt pays both real IDs, repeats draw for the selected target and registers the helper"):
		return false
	return modern_trace() and later_help_paths()


func later_help_paths() -> bool:
	if not (reach(0, "play") and submit(Draft.option_id([1])).ok and play("pass") and play("pass")):
		return false
	if not check(decision().stage == "zw_effects" and k.waiting_seat() == 0,
			"the helper is excluded from the support slot when they are the actual opponent"):
		return false
	if not (submit(effect([2])).ok and play("end") and reach(0, "play") and submit(Draft.option_id([2])).ok
			and play("pass") and play("pass")):
		return false
	if not check(decision().stage == "zw_seal" and k.waiting_seat() == 1,
			"that same helper can respond when the next 镇围 is against a third role"):
		return false
	if not (play("pass") and submit(effect([2])).ok and end_without_reoffer()):
		return false
	return check(k._players[0].b35_helpers == [1] and k._can_recover(1) and not decision().get("pc_heyuan_edit", false),
		"already-registered wounded recipient never reopens the offer across turns") and modern_trace()


func end_without_reoffer() -> bool:
	for _i in 100:
		var d := decision()
		if int(d.get("actor", -1)) == 1 and d.get("kind") == "play": return true
		if d.get("effect") == Bonds.HY:
			return check(false, "no new 合援 prompt when only the recorded target is wounded")
		var next := offer("end")
		if next.is_empty(): next = offer("discard")
		if next.is_empty(): next = offer("pass")
		if next.is_empty() or not submit(next.id).ok: break
	return check(false, "advance normally through discard and end after the third 镇围")


func zero_and_cancel() -> bool:
	if not begin_heyuan(0): return false
	var d := decision()
	var spec: Dictionary = d.pc_material_edit
	var before_cards: Array = k._players[0].hand.duplicate()
	var n := seq()
	if not check(spec.min == 0 and spec.max == 0 and spec.cards.is_empty() and spec.allow_empty
			and spec.targets == [1] and not d.hint.contains("弃")
			and not submit(EDIT.option_id([], -1)).ok and not submit(EDIT.option_id([int(before_cards.front())], 1)).ok
			and not submit(Draft.option_id([1])).ok and seq() == n and decision().request_id == d.request_id,
			"zero cost has no pickable card but requires an explicit target and atomic confirmation"):
		return false
	if not check(submit(EDIT.option_id([], 1)).ok and seq() == n + 1 and k._players[0].hand == before_cards
			and k._players[0].b35_helpers == [1], "zero cost receipt commits exactly one legal target") or not modern_trace():
		return false
	if not begin_heyuan(2): return false
	var cards: Array = k._players[0].hand.duplicate()
	var discards := k._discard.duplicate()
	return check(play("pass") and k._players[0].hand == cards and k._discard == discards
		and k._players[0].get("b35_helpers", []).is_empty() and not decision().get("pc_heyuan_edit", false),
		"declining pays nothing, registers no helper and exits the offer") and modern_trace()


func ai_self_choice() -> bool:
	if not begin_heyuan(2, false, true): return false
	var spec: Dictionary = decision().pc_material_edit
	var choice := Ai.pick(k.view_for(0))
	var checked := EDIT.checked_choice(spec, String(choice.get("id", "")))
	return check(0 in spec.targets and not checked.is_empty() and checked.target == 0 and submit(choice.id).ok
		and k._players[0].b35_helpers == [0], "AI confirms through the same authority using a legal wounded self") and modern_trace()
