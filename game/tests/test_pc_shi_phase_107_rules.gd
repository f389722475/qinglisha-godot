extends "res://tests/test_pc_shi_phase_106_rules.gd"
## Natural B5 military-8: use a genuine extra phase for each native skill.
const Attack107 := preload("res://rules/pc_native_shi_attack_rules.gd")
const YU107 := preload("res://rules/pc_native_shi_yuji_rules.gd")
const DQ107 := preload("res://rules/pc_native_mougong_daqiao_rules.gd")
const FORMS42 := "native-military-forms-42"


func setup_han() -> bool:
	match_ = K.new()
	var heroes := [817, 4, 5, 7, 8, 9, 667, 3].map(func(id: int) -> String: return H.key(id))
	var roles := M.roles(M.EIGHT)
	roles[7] = "zhu"
	roles[0] = "nei"
	var deck: Array = []
	for id in 120:
		deck.append(["heart", id % 13 + 1, "sha" if id == 0 else "shan"])
	if not (check(match_.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"roles": roles, "heroes": heroes, "deck": deck}, H.REVISION_B5_V1), "actual military-8 with 谋大乔 and 势太史慈")
		and check(view().get("actor") == 7 and view().get("kind") == "play", "lord's initial real play phase")
		and choose("use", {"card": 0, "target": 6})
		and check(view().get("actor") == 6 and view().get("kind") == "liuli", "real Sha triggers 谋大乔's redirection offer")
		and choose("redirect", {"target": 5, "skill": DQ107.LIU})
		and check(view().get("actor") == 6 and view().get("kind") == DQ107.ASK, "red heart payment offers one granted play phase")
		and choose("choose_peer", {"target": 0})):
		return false
	if view().get("kind") != "play" and not choose("pass"):
		return false
	if not (check(view().get("actor") == 7 and view().get("kind") == "play", "back to the lord after the redirected Sha") and choose("end")):
		return false
	while view().get("actor") == 7 and not get_offer("discard").is_empty():
		if not choose("discard"):
			return false
	return (reach_play() and check(events_for("skill_extra_phase", DQ107.LIU).size() == 1,
		"势太史慈 entered the real 流离 play phase before preparation"))


func cast_han() -> bool:
	var target := 2
	var hp := int(match_.view_for(0).players[target].hp)
	var count := events_for("skill", Attack107.HAN).size()
	if not (choose(Attack107.PLAY, {"skill": Attack107.HAN, "target": target}) and reach_play()):
		return false
	var uses: Array = match_.view_for(0).events.filter(func(event: Dictionary) -> bool:
		return event.kind == "use" and event.get("skill_form") == Attack107.HAN)
	return (check(events_for("skill", Attack107.HAN).size() == count + 1 and uses.size() == count + 1
		and uses.back().get("virtual") and uses.back().get("materials") == [] and uses.back().get("card") == "juedou"
		and int(match_.view_for(0).players[target].hp) == hp - 1, "one real material-free Duel resolved from 酣战")
		and check(get_offer(Attack107.PLAY, {"skill": Attack107.HAN}).is_empty(), "酣战 offers no second use within this phase"))


func han_cycle(legacy: bool) -> bool:
	if not setup_han():
		return false
	var turn := int(match_.view_for(0).turn)
	if not (cast_han() and choose("end") and reach_play()):
		return false
	var phases: Array = match_.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == "phase" and e.actor == 0 and e.phase in ["play", "prepare"])
	var names: Array = phases.map(func(e: Dictionary) -> String: return String(e.phase))
	if not check(int(match_.view_for(0).turn) == turn and names.slice(-3) == ["play","prepare","play"] and names.count("play") == 2,
		"extra preparation-front play and ordinary play share the same turn: %s" % [names]):
		return false
	if legacy:
		return (check(get_offer(Attack107.PLAY, {"skill": Attack107.HAN}).is_empty(), "forms41 lost 酣战 in the ordinary play phase")
			and choose("end") and strict(FORMS41))
	return (check(not get_offer(Attack107.PLAY, {"skill": Attack107.HAN}).is_empty(), "forms42 reoffers 酣战 after preparation")
		and cast_han() and strict(FORMS42))


func actual_fuji(recipients: Array[int]) -> Array[int]:
	var ids := hand_at(0).slice(0, recipients.size())
	if not (cancel_cast(YU107.GIFT, "fu_pick") and choose(YU107.GIFT)):
		return []
	for id: int in ids:
		if not choose("select", {"card": id}):
			return []
	if not (choose("commit") and check(view().get("stage") == "fu_assign", "confirmed gift packet enters native recipient assignment")):
		return []
	for i in recipients.size():
		if not choose("fu_recipient", {"card": ids[i], "target": recipients[i]}):
			return []
	return ids


func all_gifts_retained(ids: Array[int], recipients: Array[int]) -> bool:
	if ids.size() != recipients.size():
		return false
	for i in recipients.size():
		var peer := recipients[i]
		if not hand_at(peer).has(ids[i]) or not match_.view_for(peer).players[peer].get("fuji_cards", []).has(ids[i]):
			return false
	return true


func fuji_bonus_held() -> bool:
	return match_.view_for(0).players[0].get("fuji_next") == ["sha", "shan"]


func fuji_cycle(legacy: bool) -> bool:
	if not setup_shi(825):
		return false
	var first: Array[int] = [2,3,4]
	var packet := actual_fuji(first)
	if not (check(all_gifts_retained(packet, first) and fuji_bonus_held(), "physical Fuji gifts and first own Sha/Shan effect attached")
		and check(get_offer(YU107.GIFT).is_empty(), "符济 cannot start for a second time within this phase")
		and extra_play() and check(all_gifts_retained(packet, first) and fuji_bonus_held(), "观微 transition does not reset existing tagged material or own buff")):
		return false
	if legacy:
		return (check(get_offer(YU107.GIFT).is_empty(), "forms41 lost 符济 in the GuanWei play phase")
			and choose("end") and strict(FORMS41))
	if not check(not get_offer(YU107.GIFT).is_empty(), "forms42 reoffers 符济 in the GuanWei play phase"):
		return false
	var second: Array[int] = [2]
	var fresh := actual_fuji(second)
	return (check(all_gifts_retained(fresh, second) and all_gifts_retained(packet, first) and fuji_bonus_held(),
		"a second packet can give to an old recipient without erasing first-phase effects")
		and check(get_offer(YU107.GIFT).is_empty() and events_for("cards_revealed", YU107.FUJI).size() == 2,
			"both phases settled one packet and still cap the same-phase offer") and strict(FORMS42))


func historical_107(path: String) -> bool:
	var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return check(tape is Dictionary and tape.get("form_rules") == FORMS41 and Replay.validate_replay(tape, true).ok,
		"unmodified forms41 tape strictly replayed: %s" % path.get_file())


func _run() -> void:
	var prior := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-dir="):
			var dir := arg.trim_prefix("--record-dir=")
			var old_result := han_cycle(true) and save_tape(dir.path_join("hanzhan-forms41.json")) \
				and fuji_cycle(true) and save_tape(dir.path_join("fuji-forms41.json"))
			print("PC_SHI_PHASE_107_LEGACY_", "PASS" if old_result else "FAIL")
			quit(int(not old_result))
			return
		if arg.begins_with("--verify-dir="):
			prior = arg.trim_prefix("--verify-dir=")
	var ok := han_cycle(false) and fuji_cycle(false)
	if not prior.is_empty():
		ok = historical_107(prior.path_join("hanzhan-forms41.json")) \
			and historical_107(prior.path_join("fuji-forms41.json")) and ok
	print("PC_SHI_PHASE_107_RULES_", "PASS" if ok else "FAIL")
	quit(int(not ok))
