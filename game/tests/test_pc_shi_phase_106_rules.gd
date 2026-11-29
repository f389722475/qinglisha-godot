extends "res://tests/test_pc_runwei_105_rules.gd"
## Actual military-8 | 潘濬【观微】 grants a second play phase without starting a new turn.
const LuSu := preload("res://rules/pc_native_shi_lusu_rules.gd")
const YangHong := preload("res://rules/pc_native_shi_yanghong_rules.gd")
const FORMS40 := "native-military-forms-40"
const FORMS41 := "native-military-forms-41"


func setup_shi(hero_id: int) -> bool:
	match_ = K.new()
	var heroes := [hero_id, 407, 4, 5, 7, 8, 9, 3].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 120:
		deck.append(["heart", id % 13 + 1, {0:"sha", 1:"wuzhong"}.get(id, "shan")])
	return (check(match_.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1), "actual military-8 for %d" % hero_id)
		and reach_play() and choose("use", {"card": 0, "target": 7}) and reach_play()
		and choose("use", {"card": 1}) and reach_play())


func cancel_cast(action: String, stage: String) -> bool:
	return (choose(action) and check(view().get("stage") == stage, "opened the native casting window before cancelling")
		and choose("pass") and check(not get_offer(action).is_empty(), "cancelled draft does not consume its phase's use"))


func events_for(kind: String, key: String) -> Array:
	return match_.view_for(0).events.filter(func(event: Dictionary) -> bool:
		return event.kind == kind and event.get("skill") == key)


func hand_at(seat: int) -> Array[int]:
	var cards: Array[int] = []
	for face: Dictionary in match_.view_for(seat).hand:
		cards.append(int(face.id))
	cards.sort()
	return cards


func exchange() -> bool:
	var hand2: Array[int] = hand_at(2)
	var hand3: Array[int] = hand_at(3)
	return (choose(LuSu.PLAY) and choose("pair", {"targets": [2,3]})
		and check(view().get("stage") == "di_choice", "live native post-exchange benefit window")
		and choose("draw") and reach_play()
		and check(hand_at(2) == hand3 and hand_at(3) == hand2, "exact physical hands swapped by 缔盟")
		and check(get_offer(LuSu.PLAY).is_empty(), "缔盟 cannot be used twice in this same phase"))


func compare(id: int) -> bool:
	var count := events_for("pindian", YangHong.JIAN).size()
	if not (choose(YangHong.PLAY) and choose("select", {"card": id})
			and choose("select_peer", {"target": 2}) and choose("select_peer", {"target": 3})
			and check(view().actor == 2 and view().get("stage") == "jian_lock", "first peer privately receives real comparison decision")
			and choose("lock_secret") and check(view().actor == 3, "second peer receives separate private comparison decision")
			and choose("lock_secret") and reach_play()):
		return false
	var done := events_for("pindian", YangHong.JIAN)
	return (check(done.size() == count + 1 and done.back().winner == -1 and done.back().from_secret == [2,3]
		and not hand_at(0).has(id), "one physical chosen card settles the tied comparison")
		and check(get_offer(YangHong.PLAY).is_empty(), "间计 cannot be used twice in this same phase"))


func lusu_cycle(legacy: bool) -> bool:
	if not (setup_shi(852) and cancel_cast(LuSu.PLAY, "di_pair") and exchange() and extra_play()):
		return false
	if legacy:
		return (check(get_offer(LuSu.PLAY).is_empty(), "forms40 regression: 缔盟 disappears from an eligible second phase")
			and choose("end") and strict(FORMS40))
	return (check(not get_offer(LuSu.PLAY).is_empty(), "forms41: 缔盟 is offered anew in the second phase")
		and cancel_cast(LuSu.PLAY, "di_pair") and exchange()
		and check(events_for("skill_exchange", LuSu.DI).size() == 2, "one settled 缔盟 per phase") and strict(FORMS41))


func yanghong_cycle(legacy: bool) -> bool:
	if not (setup_shi(837) and cancel_cast(YangHong.PLAY, "jian_secret") and compare(2) and extra_play()):
		return false
	if legacy:
		return (check(get_offer(YangHong.PLAY).is_empty(), "forms40 regression: 间计 disappears from an eligible second phase")
			and choose("end") and strict(FORMS40))
	return (check(not get_offer(YangHong.PLAY).is_empty(), "forms41: 间计 is offered anew in the second phase")
		and cancel_cast(YangHong.PLAY, "jian_secret") and compare(3)
		and check(events_for("pindian", YangHong.JIAN).size() == 2, "one settled 间计 per phase") and strict(FORMS41))


func save_tape(path: String) -> bool:
	if not path.is_absolute_path() or FileAccess.file_exists(path):
		return check(false, "refusing to overwrite a tape: %s" % path)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return check(false, "could not write tape: %s" % path)
	file.store_string(JSON.stringify(match_.replay_record(), "  "))
	return true


func validate_old(path: String) -> bool:
	var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return check(tape is Dictionary and tape.get("form_rules") == FORMS40 and Replay.validate_replay(tape, true).ok,
		"literal unmodified forms40 tape replays in forms41: %s" % path.get_file())


func _run() -> void:
	var historical_dir := ""
	var result := true
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-dir="):
			var dir := arg.trim_prefix("--record-dir=")
			result = lusu_cycle(true) and save_tape(dir.path_join("lusu-forms40.json")) and yanghong_cycle(true) \
				and save_tape(dir.path_join("yanghong-forms40.json"))
			print("PC_SHI_PHASE_106_LEGACY_", "PASS" if result else "FAIL")
			quit(int(not result))
			return
		if arg.begins_with("--verify-dir="):
			historical_dir = arg.trim_prefix("--verify-dir=")
	result = lusu_cycle(false) and yanghong_cycle(false)
	if not historical_dir.is_empty():
		result = validate_old(historical_dir.path_join("lusu-forms40.json")) \
			and validate_old(historical_dir.path_join("yanghong-forms40.json")) and result
	print("PC_SHI_PHASE_106_RULES_", "PASS" if result else "FAIL")
	quit(int(not result))
