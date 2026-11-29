extends "res://tests/test_pc_shi_phase_106_rules.gd"
## Real B5 military-8 with printed star Fazheng, native draw, legal suit choices and borrowing.
const Fa110 := preload("res://rules/pc_native_star_fazheng.gd")
const DR110 := preload("res://rules/pc_native_divine_raiders_rules.gd")
const FORMS44 := "native-military-forms-44"
const FORMS45 := "native-military-forms-45"
const CLEAR := "b11_fa_clear_"


func start_yue(stolen := false) -> bool:
	match_ = K.new()
	var heroes := [872, 4, 5, 7, 8, 9, 10, 468 if stolen else 3].map(func(id: int) -> String: return H.key(id))
	var roles := M.roles(M.EIGHT)
	if stolen:
		roles[7] = "zhu"
		roles[0] = "nei"
	var deck: Array = []
	for id in 120:
		var suit := "heart" if id < 32 else "spade" if id == 32 else "club" if id == 33 else "diamond"
		deck.append([suit, id % 13 + 1, "sha" if stolen and id == 0 else "tao"])
	return check(match_.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"roles": roles, "heroes": heroes, "deck": deck}, H.REVISION_B5_V1), "real military-8 with 星法正 872")


func colors() -> Array:
	return match_.view_for(0).players[0].get("cangjia", [])


func offers() -> Array:
	return view().get("options", []).filter(func(o: Dictionary) -> bool:
		return String(o.action).begins_with(CLEAR)).map(func(o: Dictionary) -> String:
			return String(o.action).trim_prefix(CLEAR))


func choose_yue() -> bool:
	return choose(Fa110.PLAY) and check(view().get("actor") == 0 and view().get("kind") == Fa110.ASK
		and view().get("stage") == "erase", "actual native YUE recorded-suit choice")


func cold_marked() -> bool:
	return (start_yue() and reach_play()
		and check(colors() == ["heart", "spade", "club"], "opening and ordinary draws legitimately recorded exactly three suits"))


func old_normal(path: String) -> bool:
	if not cold_marked():
		return false
	var held := hand_at(0).size()
	return (choose_yue() and check(hand_at(0).size() == held+3 and events_for("skill", Fa110.YUE).size() == 1 and colors().size() == 3,
		"forms44 eagerly draws and consumes usage without a suit reply")
		and check(get_offer("pass").is_empty(), "forms44 erase is mandatory")
		and choose(CLEAR+"heart") and reach_play() and strict(FORMS44) and save_tape(path))


func new_normal() -> bool:
	if not cold_marked():
		return false
	var hand := hand_at(0)
	var recorded := colors().duplicate()
	if not (choose_yue() and check(offers() == recorded and not get_offer("pass").is_empty(), "draft offers recorded suits only and can cancel")
		and check(hand_at(0) == hand and colors() == recorded and events_for("skill", Fa110.YUE).is_empty(), "opening alone does not draw, spend, emit a skill, or remove a record")):
		return false
	var d := view()
	var option := get_offer(CLEAR+"heart")
	var forged := String(option.id).replace("heart", "diamond")
	var commands: int = match_.replay_record().commands.size()
	if not (check(forged != option.id and not match_.submit(0,d.request_id,d.revision,forged).ok
		and not match_.submit(1,d.request_id,d.revision,option.id).ok and match_.replay_record().commands.size() == commands,
		"illegal unrecorded suit and wrong seat cannot send a cast")
		and check(match_.view_for(1).decision.is_empty(), "choice remains private to its caster")
		and choose("pass") and reach_play()
		and check(hand_at(0) == hand and colors() == recorded and events_for("skill", Fa110.YUE).is_empty(), "cancel changes no hand/record/skill state")
		and choose_yue()):
		return false
	var retry := view()
	if not (check(not match_.submit(0,d.request_id,d.revision,option.id).ok and view().request_id == retry.request_id,
		"stale pre-cancel receipt cannot cast in reopened draft")
		and choose(CLEAR+"heart") and reach_play()):
		return false
	var next_hand := hand_at(0)
	var next_colors := colors()
	return (check(next_hand.size() == hand.size()+3 and next_hand.has(34) and next_hand.has(35) and next_hand.has(36),
		"one accepted suit drew exactly the three physical cards from current record count")
		and check(next_colors == ["spade", "club"] and get_offer(Fa110.PLAY).is_empty() and events_for("skill", Fa110.YUE).size() == 1,
			"only picked suit is cleared, newly drawn diamond is not recorded, same-phase reuse forbidden")
		and strict(FORMS45))


func reach_actor(seat: int) -> bool:
	for _i in 80:
		var d := view()
		if d.get("actor") == seat and d.get("kind") == "play": return true
		var op := get_offer("pass")
		if op.is_empty(): op = get_offer("discard")
		if op.is_empty() or not match_.submit(d.actor,d.request_id,d.revision,op.id).ok:
			return check(false,"could not reach player %d, decision=%s" % [seat,d])
	return false


func no_live_cang(legacy: bool, path := "") -> bool:
	if not (start_yue(true) and reach_actor(7) and choose("use", {"card": 0,"target": 0})
		and check(view().get("actor") == 7 and view().get("kind") == DR110.ASK and view().get("stage") == "duorui_slot",
			"real Sha damage offers 神张辽's 夺锐")
		and choose("raider_slot", {"effective": "weapon"}) and choose("duo_skill", {"effective": Fa110.CANG}) and reach_actor(7)
		and choose("end") and reach_actor(0)):
		return false
	var loans := events_for("skill_borrowed", DR110.DUO)
	if not check(loans.size() == 1 and loans[0].get("disabled") == Fa110.CANG and not colors().is_empty()
		and not match_._has_skill(0,Fa110.CANG) and match_._has_skill(0,Fa110.YUE),
		"仍有实体记录与跃渊，但真实夺锐已让藏铗失效"):
		return false
	if not legacy:
		return check(get_offer(Fa110.PLAY).is_empty(), "forms45 hides 跃渊 while 藏铗 is inactive") and strict(FORMS45)
	return (check(not get_offer(Fa110.PLAY).is_empty(), "forms44 still offers the invalid cast") and choose_yue()
		and choose(CLEAR+"heart") and reach_play() and strict(FORMS44) and save_tape(path))


func verify_old_yue(path: String) -> bool:
	var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return check(tape is Dictionary and tape.get("form_rules") == FORMS44 and Replay.validate_replay(tape, true).ok,
		"historical forms44 still strictly replayed: %s" % path.get_file())


func _run() -> void:
	var prior := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-dir="):
			var dir := arg.trim_prefix("--record-dir=")
			var old := old_normal(dir.path_join("yueyuan-forms44.json")) and no_live_cang(true,dir.path_join("yueyuan-borrowed-forms44.json"))
			print("PC_YUEYUAN_110_LEGACY_", "PASS" if old else "FAIL")
			quit(int(not old))
			return
		if arg.begins_with("--verify-dir="):
			prior = arg.trim_prefix("--verify-dir=")
	var ok := new_normal() and no_live_cang(false)
	if not prior.is_empty():
		ok = verify_old_yue(prior.path_join("yueyuan-forms44.json")) and verify_old_yue(prior.path_join("yueyuan-borrowed-forms44.json")) and ok
	print("PC_YUEYUAN_110_RULES_", "PASS" if ok else "FAIL")
	quit(int(not ok))
