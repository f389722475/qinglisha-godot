extends "res://tests/test_pc_shi_phase_106_rules.gd"
## Public military-8 decisions only; no injected phase or hand, including the historical recording.
const Shi108 := preload("res://rules/pc_native_shi_rules.gd")
const KX108 := "shi_kuangxiang"
const XU108 := "shi_xuye"
const FORMS42 := "native-military-forms-42"
const FORMS43 := "native-military-forms-43"
const FIRST_PEER := 2
const SECOND_PEER := 4
const LAST_OLD := 11
const LAST_NEW := 19


func setup_kuang(forms: String) -> bool:
	match_ = K.new()
	match_._military_form_revision = forms
	var heroes := [832, 407, 4, 5, 7, 8, 9, 3].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	var types := {0:"sha", 1:"wuzhong", 8:"qinggang", 9:"bagua", 10:"chitu", LAST_OLD:"wuzhong",
		16:"zhuge", 17:"renwang", 18:"dilu", LAST_NEW:"wuzhong"}
	for id in 120:
		deck.append(["heart", id % 13 + 1, types.get(id, "shan")])
	return (check(match_.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1), "actual military-8 with 势庞羲 and 潘濬")
		and reach_play() and choose("use", {"card": 0, "target": 7}) and reach_play()
		and choose("use", {"card": 1}) and reach_play())


func do_swap(peer: int) -> bool:
	var a := hand_at(0)
	var b := hand_at(peer)
	var old := events_for("hand_swap", KX108).size()
	return (choose(Shi108.PLAY, {"skill": KX108, "target": peer}) and reach_play()
		and check(events_for("hand_swap", KX108).size() == old + 1 and hand_at(0) == b and hand_at(peer) == a,
			"actual swap uses exactly the two players' original physical hands")
		and check(b.all(func(id: int) -> bool: return Shi108.kuangxiang_marked(match_, 0, id))
			and a.all(func(id: int) -> bool: return Shi108.kuangxiang_marked(match_, peer, id)), "both separate physical packets were marked")
		and check(get_offer(Shi108.PLAY, {"skill": KX108}).is_empty(), "same-phase second swap remains illegal"))


func make_extra_phase(forms: String) -> bool:
	return (setup_kuang(forms) and do_swap(FIRST_PEER)
		and choose("use", {"card": 8}) and reach_play() and choose("use", {"card": 9}) and reach_play()
		and choose("use", {"card": 10}) and reach_play()
		and check(hand_at(0) == [LAST_OLD] and Shi108.kuangxiang_marked(match_, 0, LAST_OLD),
			"old packet down to one mark, but has not yet qualified") and extra_play())


func xu_offer_live() -> bool:
	var d := view()
	return d.get("actor") == 0 and d.get("kind") == Shi108.ASK and d.get("stage") == "xu_offer"


func legacy_kuang(path: String) -> bool:
	return (make_extra_phase(FORMS42)
		and check(Shi108.kuangxiang_marked(match_, 0, LAST_OLD)
			and hand_at(FIRST_PEER).all(func(id: int) -> bool: return Shi108.kuangxiang_marked(match_, FIRST_PEER, id)),
			"forms42: both completed-stage packets remain incorrectly marked")
		and check(get_offer(Shi108.PLAY, {"skill": KX108}).is_empty(), "forms42: phase-two swap does not appear")
		and choose("use", {"card": LAST_OLD}) and check(xu_offer_live(), "forms42: expired card loss incorrectly offers 蓄业")
		and choose("pass") and reach_play() and choose("end") and strict(FORMS42) and save_tape(path))


func fixed_kuang() -> bool:
	if not (make_extra_phase(FORMS43)
		and check(hand_at(0).has(LAST_OLD) and not Shi108.kuangxiang_marked(match_, 0, LAST_OLD)
			and not hand_at(FIRST_PEER).is_empty()
			and hand_at(FIRST_PEER).all(func(id: int) -> bool: return not Shi108.kuangxiang_marked(match_, FIRST_PEER, id)),
			"phase entry clears both old labels but leaves actual cards untouched")
		and choose("use", {"card": LAST_OLD})
		and check(not xu_offer_live() and view().get("kind") == "play", "losing the last old physical card cannot trigger a stale 蓄业")
		and do_swap(SECOND_PEER)):
		return false
	for id in [16,17,18]:
		if not choose("use", {"card": id}) or not reach_play():
			return false
	return (check(not xu_offer_live() and Shi108.kuangxiang_marked(match_, 0, LAST_NEW), "new outstanding packet remains live")
		and choose("use", {"card": LAST_NEW}) and check(xu_offer_live(), "consuming a truly current packet opens 蓄业")
		and choose("invoke") and reach_play()
		and check(events_for("skill", XU108).size() == 1 and events_for("hand_swap", KX108).size() == 2,
			"new exchange triggered its own 蓄业 once, without duplicating the removed packet") and strict(FORMS43))


func _run() -> void:
	var prior := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="):
			var old := legacy_kuang(arg.trim_prefix("--record-legacy="))
			print("PC_KUANGXIANG_108_LEGACY_", "PASS" if old else "FAIL")
			quit(int(not old))
			return
		if arg.begins_with("--verify-legacy="):
			prior = arg.trim_prefix("--verify-legacy=")
	var ok := fixed_kuang()
	if not prior.is_empty():
		var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(prior))
		ok = check(tape is Dictionary and tape.get("form_rules") == FORMS42 and Replay.validate_replay(tape, true).ok,
			"unmodified forms42 baseline with stale offer remains strictly valid") and ok
	print("PC_KUANGXIANG_108_RULES_", "PASS" if ok else "FAIL")
	quit(int(not ok))
