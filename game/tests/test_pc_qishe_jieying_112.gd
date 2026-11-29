extends "res://tests/test_pc_shidi_112.gd"
## Evidence-only checks for the existing skills; no mutations of live match state.
const QI := "star_qishe"
const CAMP := "shen_jieying_liu"


func limit_minus_hp(seat: int) -> int:
	var state: Dictionary = k.view_for(seat).players[seat]
	return int(state.hand_limit) - int(state.hp)


func wine() -> bool:
	if not (start([610, 3, 9, 10, 14, 19, 25, 26],
			{0: ["club", "zhangba"], 1: ["spade", "renwang"], 2: ["diamond", "sha"]})
		and reach(0, "play") and check(limit_minus_hp(0) == 0, "骑射 does not count equipment cards in hand")
		and choose("use", {"card": 0, "effective": "zhangba"})
		and choose("use", {"card": 1, "effective": "renwang"})
		and check(limit_minus_hp(0) == 2, "two equipped cards add exactly two to hand limit")):
		return false
	var hp: int = k._players[1].hp
	return (choose("use", {"card": 0, "skill": QI, "effective": "jiu"})
		and check(k._players[0].wine_ready and k._players[0].weapon == -1 and k._players[0].armor == 1
			and limit_minus_hp(0) == 1 and k._discard.count(0) == 1,
			"normal equipment-to-Wine spends that equipment and immediately lowers the hand limit")
		and choose("use", {"card": 2, "target": 1}) and reach(0, "play")
		and check(k._players[1].hp == hp - 2 and not k._players[0].wine_ready,
			"next completed Sha deals the ordinary +1 from Wine exactly once") and strict(CURRENT))


func dying(own: bool) -> bool:
	var ids := [3, 610, 9, 10, 14, 19, 25, 26]
	var rows := {0: ["club", "jiu"], 1: ["spade", "sha"], 2: ["club", "sha"], 3: ["spade", "sha"],
		4: ["spade", "renwang"]}
	var target := 1
	if not own:
		ids = [3, 9, 610, 10, 14, 19, 25, 26]
		rows[8] = ["spade", "renwang"]
		rows[9] = ["heart", "tao"]
	if not (start(ids, rows) and reach(0, "play") and choose("use", {"card": 0, "effective": "jiu"})):
		return false
	for id: int in [1, 2, 3]:
		if not (reach(0, "play") and choose("use", {"card": id, "target": target})):
			return false
	if own:
		return (reach(1, "rescue") and check(k._players[1].hp == 0, "military-eight damage really reaches dying")
			and choose("respond", {"card": 4, "skill": QI, "effective": "jiu"})
			and check(k._players[1].alive and k._players[1].hp == 1 and not k._players[1].wine_ready
				and k._discard.count(4) == 1, "骑射 self-rescue heals exactly one without a Wine attack boost")
			and strict(CURRENT))
	return (reach(2, "rescue") and check(not offer("respond", {"card": 9, "effective": "tao"}).is_empty()
		and offer("respond", {"skill": QI}).is_empty() and int(k._players[target].hp) == 0,
		"骑射 is not offered for another dying seat even when a normal Peach is legal")
		and choose("respond", {"card": 9, "effective": "tao"}) and strict(CURRENT))


func linked(seat: int) -> bool:
	return bool(k.view_for(0).players[seat].get("linked", false))


func camp() -> bool:
	if not (start([439, 3, 9, 10, 14, 19, 25, 26],
			{0: ["club", "tiesuo"], 4: ["club", "sha", "thunder"]})
		and reach(0, "play")
		and check(linked(0) and not linked(2) and limit_minus_hp(0) == 2 and limit_minus_hp(2) == 0,
			"结营 starts with God Liu Bei chained and only the chained seat has +2")
		and choose("use", {"card": 0, "target": 3})
		and reach(0, "play") and check(linked(3), "ordinary Iron Chain already chained seat 3")
		and choose("end")):
		return false
	var d := decision()
	var recipients: Array = d.get("options", []).map(func(op: Dictionary) -> int: return int(op.target))
	recipients.sort()
	if not (check(d.get("effect") == CAMP and d.get("stage") == "liu_camp_peer" and d.get("actor") == 0
			and offer("pass").is_empty() and recipients == [1, 2, 4, 5, 6, 7],
			"end phase requires exactly one other living unchained seat") and choose("choose_peer", {"target": 2})
		and reach(1, "play")
		and check(linked(0) and linked(2) and limit_minus_hp(0) == 2 and limit_minus_hp(2) == 2,
			"both owner and recipient receive +2 hand limit")):
		return false
	var hp: Array = k._players.map(func(p: Dictionary) -> int: return int(p.hp))
	if not (choose("use", {"card": 4, "target": 2}) and reach(1, "play")):
		return false
	var hits := events("damage").filter(func(e: Dictionary) -> bool: return e.get("nature") == "thunder")
	return (check(hits.size() == 3 and k._players[0].hp == hp[0] - 1
		and k._players[2].hp == hp[2] - 1 and k._players[3].hp == hp[3] - 1 and k._players[1].hp == hp[1],
		"real thunder damage propagates exactly once to each of the three linked seats")
		and check(linked(0) and not linked(2) and not linked(3) and limit_minus_hp(0) == 2
			and limit_minus_hp(2) == 0 and limit_minus_hp(3) == 0,
			"only owner remains chained; the other recipients lose the link and +2 bonus")
		and strict(CURRENT))


func _run() -> void:
	var qishe := wine()
	qishe = dying(true) and qishe
	qishe = dying(false) and qishe
	var jieying := camp()
	print("PC_QISHE_112_RULES_", "PASS" if qishe else "FAIL")
	print("PC_JIEYING_112_RULES_", "PASS" if jieying else "FAIL")
	quit(int(not qishe or not jieying or failures > 0))
