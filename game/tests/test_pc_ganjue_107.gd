extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Check phase accounting at the common actual equipment-to-Sha cast.
const Tempo := preload("res://rules/pc_native_sp_tempo_rules.gd")
const SKILL := "shi_ganjue"
const OLD := "native-military-forms-41"
const NEW := "native-military-forms-42"


func _run() -> void:
	var proof := ""
	var record := false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--proof-dir="): proof = arg.trim_prefix("--proof-dir=")
		if arg == "--record": record = true
	var ok := proof.is_absolute_path() and scenario(proof.path_join("legacy-forms41.json"),record)
	print(("PC_GANJUE_107_BASELINE_" if record else "PC_GANJUE_107_RULES_") + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))


func start_sun() -> bool:
	k = K.new()
	var heroes := [834,407,4,5,7,8,9,3].map(func(x: int) -> String: return H.key(x))
	var deck: Array = []
	for id: int in 120:
		deck.append(["club" if id in [16,17,18,19] else "heart",id % 13 + 1,
			{0:"qinggang",1:"renwang"}.get(id,"shan")])
	return (check(k.start_military_hero_batch(81,heroes[0],M.EIGHT,
		{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck},H.REVISION_B5_V1),"actual military-eight")
		and reach(0,"play") and play("use",0,0) and play("use",1,0))


func conversions() -> Array:
	return decision().get("options",[]).filter(func(o: Dictionary) -> bool:
		return o.skill == SKILL and o.effective == "sha")


func conversion(card: int, peer: int) -> Dictionary:
	for o: Dictionary in conversions():
		if o.card == card and o.target == peer: return o
	return {}


func extra_play() -> bool:
	var turn := int(k.view_for(0).turn)
	if not (play("end") and decision().get("kind") == Tempo.ASK and decision().get("stage") == "guanwei_cost"
			and decision().get("actor") == 1 and play("sp_t_guanwei") and reach(0,"play")):
		return check(false,"natural Guānwēi after real same-suit card uses")
	var phases: Array = k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == "phase" and e.actor == 0 and e.phase == "play")
	return check(k.view_for(0).turn == turn and phases.size() == 2, "two real play phases in one turn")


func scenario(path: String, legacy: bool) -> bool:
	if not legacy:
		var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not check(old is Dictionary and old.form_rules == OLD and REPLAY.validate_replay(old,true).ok,
			"baseline tape still replays"): return false
	if not start_sun(): return false
	var first := conversion(0,4)
	var hp: int = k.view_for(4).players[4].hp
	if not (check(not first.is_empty() and k._distance(0,4) > k._attack_reach(0,"qinggang"),
			"equipment may target outside its normal weapon range")
		and check(submit(first.id).ok and reach(0,"play") and k.view_for(4).players[4].hp == hp-1,
			"with no card of the same suit target takes damage")
		and check(k._sha_used == 0 and k._discard.count(0) == 1 and k._players[0].armor == 1 and conversions().is_empty(),
			"only paid equipment is spent, no normal quota use, cannot convert a second time in phase 1")
		and extra_play()):
		return false
	if legacy:
		if not check(conversions().is_empty(), "historical phase 2 incorrectly suppresses eligible equipped armor"): return false
	else:
		var second := conversion(1,5)
		if not check(not second.is_empty() and submit(second.id).ok and decision().get("kind") == "dodge"
			and decision().get("actor") == 5,"phase 2 conversion can be legally dodged by a same-suit holder"): return false
		if not (play("respond") and reach(0,"play")
			and check(k._discard.count(1) == 1 and k._sha_used == 0 and conversions().is_empty(),
				"second physical equipment paid once, no quota use and no repeat")):
			return false
	var tape: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	if not check(tape is Dictionary and tape.form_rules == (OLD if legacy else NEW)
		and REPLAY.validate_replay(tape,true).ok and k.audit_zones().is_empty(), "strict replay and physical card zones"): return false
	if legacy:
		if FileAccess.file_exists(path): return false
		var f := FileAccess.open(path,FileAccess.WRITE)
		if f == null: return false
		f.store_string(JSON.stringify(tape,"  "))
		f.close()
	return true
