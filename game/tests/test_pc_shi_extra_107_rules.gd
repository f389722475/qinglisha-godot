extends "res://tests/test_pc_shi_phase_106_rules.gd"
## Real public military-8: Gongmou grants QiCe for its whole turn, but each play phase gets its own single use.
const HJ := preload("res://rules/pc_native_shi_huanjie_rules.gd")
const FORMS42 := "native-military-forms-42"


func setup_qice() -> bool:
	match_ = K.new()
	var heroes := [859, 407, 4, 5, 7, 8, 9, 3].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 120:
		deck.append(["heart", id % 13 + 1, "sha" if id == 8 else "shan"])
	return (check(match_.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1), "actual military-8 with 势桓阶 and 潘濬")
		and check(view().get("actor") == 0 and view().get("kind") == HJ.ASK and view().get("stage") == "gong_peer",
			"prepare phase naturally offers 公谋")
		and choose("choose_peer", {"target": 2})
		and reach_play() and check(hand_at(0).has(8) and not hand_at(2).has(8), "公谋 exchanged actual cards")
		and choose("use", {"card": 8, "target": 7}) and reach_play())


func cast_qice() -> bool:
	var ids := hand_at(0)
	var count := qice_uses().size()
	if not (check(not ids.is_empty(), "real hand material ready before QiCe")
		and choose(HJ.PLAY, {"skill": HJ.QICE}) and check(view().get("stage") == "qice_cast", "real 奇策 trick-choice window")
		and choose("pass") and check(not get_offer(HJ.PLAY, {"skill": HJ.QICE}).is_empty(), "cancelled choice preserves phase usage")
		and choose(HJ.PLAY, {"skill": HJ.QICE}) and choose("cast_trick", {"effective": "wuzhong"}) and reach_play()):
		return false
	var uses := qice_uses()
	if not check(uses.size() == count + 1 and uses.back().get("virtual") and uses.back().get("card") == "wuzhong",
		"accepted 奇策 actually used a virtual 无中生有"):
		return false
	var spent: Array[int] = []
	for face: Dictionary in uses.back().materials:
		spent.append(int(face.id))
	spent.sort()
	var new_hand := hand_at(0)
	return (check(spent == ids and new_hand.size() == 2 and new_hand.all(func(id: int) -> bool: return not spent.has(id)),
		"all original hand cards paid; two new physical cards drawn")
		and check(get_offer(HJ.PLAY, {"skill": HJ.QICE}).is_empty(), "奇策 offers no second use during this phase"))


func qice_uses() -> Array:
	return match_.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == "use" and e.get("skill_form") == HJ.QICE)


func grant_events(kind: String) -> Array:
	return match_.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == kind and e.get("actor") == 0 and e.get("reason") == HJ.GONG and e.get("skills", []).has(HJ.QICE))


func finish_qice_turn() -> bool:
	var turn := int(match_.view_for(0).turn)
	if not choose("end"):
		return false
	while int(match_.view_for(0).turn) == turn and view().get("actor") == 0:
		var action := "discard" if not get_offer("discard").is_empty() else "pass"
		if not choose(action):
			return false
	return check(int(match_.view_for(0).turn) > turn and grant_events("skill_lost").size() == 1, "temporary grant ends once when the turn actually ends")


func qice_cycle(legacy: bool) -> bool:
	if not (setup_qice() and cast_qice() and extra_play()
		and check(grant_events("skill_gained").size() == 1 and grant_events("skill_lost").is_empty(),
			"公谋's grant stays active across 观微; it is neither removed nor granted again")):
		return false
	if legacy:
		return (check(get_offer(HJ.PLAY, {"skill": HJ.QICE}).is_empty(), "forms41: retained 奇策 skill cannot be used in extra play")
			and finish_qice_turn() and strict(FORMS41))
	return (check(not get_offer(HJ.PLAY, {"skill": HJ.QICE}).is_empty(), "forms42 offers the same granted 奇策 in extra play")
		and cast_qice() and check(qice_uses().size() == 2, "one settled QiCe cast per play phase")
		and finish_qice_turn() and strict(FORMS42))


func _run() -> void:
	var old_path := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="):
			var was_ok := qice_cycle(true) and save_tape(arg.trim_prefix("--record-legacy="))
			print("PC_SHI_EXTRA_107_LEGACY_", "PASS" if was_ok else "FAIL")
			quit(int(not was_ok))
			return
		if arg.begins_with("--verify-legacy="):
			old_path = arg.trim_prefix("--verify-legacy=")
	var ok := qice_cycle(false)
	if not old_path.is_empty():
		var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(old_path))
		ok = check(tape is Dictionary and tape.get("form_rules") == FORMS41 and Replay.validate_replay(tape, true).ok,
			"unmodified forms41 Qice replay is still strictly accepted") and ok
	print("PC_SHI_EXTRA_107_RULES_", "PASS" if ok else "FAIL")
	quit(int(not ok))
