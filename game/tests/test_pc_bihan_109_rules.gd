extends "res://tests/test_pc_shi_phase_106_rules.gd"
## Real military-8 damage events and public decisions; no test-only rule state.
const CP109 := preload("res://rules/pc_native_shi_chengpu_rules.gd")
const FORMS43 := "native-military-forms-43"
const FORMS44 := "native-military-forms-44"
const VICTIM := 7


func setups(owner: int, victim_hero: int, extra_cards: bool) -> bool:
	match_ = K.new()
	var heroes := [3 if owner != 0 else 904, 904 if owner == 1 else 3, 4, 5, 7, 8, 9, victim_hero].map(func(id: int) -> String:
		return H.key(id))
	var deck: Array = []
	for id in 120:
		deck.append(["heart", id % 13 + 1, "sha" if id == 0 else "wuzhong" if extra_cards and id == 1 else "tao"])
	if not (check(match_.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1), "actual military-8 with 势程普 at %d" % owner)
		and reach_play()):
		return false
	return not extra_cards or (choose("use", {"card": 1}) and reach_play())


func hp_at(seat: int) -> int:
	return int(match_.view_for(0).players[seat].hp)


func is_bi_prompt(owner: int) -> bool:
	var d := view()
	return d.get("actor") == owner and d.get("kind") == CP109.ASK and d.get("stage") == "bi_peer"


func prevent_once(hp_before: int) -> bool:
	var events: Array = match_.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == "damage_prevented" and e.get("skill") == CP109.BI and e.get("target") == VICTIM)
	return check(hp_at(VICTIM) == hp_before and events.size() == 1, "one damage prevention of the same original Sha")


func historical_bi(path: String) -> bool:
	if not setups(1, 10, false):
		return false
	var before := hand_at(VICTIM)
	var hp := hp_at(VICTIM)
	return (check(hand_at(1).size() == hp_at(1) and before.size() == hp, "both hands equal their positive current HP")
		and choose("use", {"card": 0, "target": VICTIM}) and check(is_bi_prompt(1), "forms43 gives an invalid zero-cost offer")
		and choose("choose_peer", {"target": VICTIM}) and reach_play()
		and check(hand_at(VICTIM) == before, "forms43 spent no card at all")
		and prevent_once(hp) and strict(FORMS43) and save_tape(path))


func no_valid_payer() -> bool:
	if not setups(1, 10, false):
		return false
	var hp := hp_at(VICTIM)
	return (choose("use", {"card": 0, "target": VICTIM}) and check(not is_bi_prompt(1) and view().get("kind") == "play",
		"不高于体力的两人都不能付牌，不弹出免费减伤")
		and check(hp_at(VICTIM) == hp - 1 and events_for("skill", CP109.BI).is_empty(), "ordinary Sha damage resolves and 蔽扞 did not trigger")
		and strict(FORMS44))


func only_one_payer(owner: int, victim_hero: int, extra_cards: bool, expected_payer: int) -> bool:
	if not setups(owner, victim_hero, extra_cards):
		return false
	var hp := hp_at(VICTIM)
	var before := hand_at(expected_payer).size()
	if not (choose("use", {"card": 0, "target": VICTIM}) and check(is_bi_prompt(owner), "legal owner is asked about a positive payment")):
		return false
	var peers: Array = view().options.filter(func(op: Dictionary) -> bool: return op.action == "choose_peer").map(func(op: Dictionary) -> int:
		return int(op.target))
	if not (check(peers == [expected_payer], "only the participant with more hand cards than HP is selectable")
		and choose("choose_peer", {"target": expected_payer})
		and check(view().get("kind") == CP109.ASK and view().get("stage") == "bi_pay" and view().get("actor") == expected_payer
			and view().get("amount") == 1, "the actual payer gets an exact one-card discard decision")):
		return false
	var cost := get_offer("select")
	return (check(not cost.is_empty() and hand_at(expected_payer).has(cost.card), "the cost is a real payer-owned hand card")
		and choose("select", {"card": cost.card}) and reach_play()
		and check(hand_at(expected_payer).size() == hp_at(expected_payer) and not hand_at(expected_payer).has(cost.card)
			and hand_at(expected_payer).size() < before, "exact physical cost paid before reduction")
		and prevent_once(hp) and strict(FORMS44))


func _run() -> void:
	var prior := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="):
			var old := historical_bi(arg.trim_prefix("--record-legacy="))
			print("PC_BIHAN_109_LEGACY_", "PASS" if old else "FAIL")
			quit(int(not old))
			return
		if arg.begins_with("--verify-legacy="):
			prior = arg.trim_prefix("--verify-legacy=")
	var ok := no_valid_payer() and only_one_payer(1, 12, false, VICTIM) and only_one_payer(0, 10, true, 0)
	if not prior.is_empty():
		var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(prior))
		ok = check(tape is Dictionary and tape.get("form_rules") == FORMS43 and Replay.validate_replay(tape, true).ok,
			"unmodified forms43 tape with zero payment remains strictly accepted") and ok
	print("PC_BIHAN_109_RULES_", "PASS" if ok else "FAIL")
	quit(int(not ok))
