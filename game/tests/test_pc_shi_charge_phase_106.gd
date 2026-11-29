extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Actual military-eight opener -> pay a skill -> 观微 grants a new play phase.
const Farm := preload("res://rules/pc_native_shi_dengai_rules.gd")
const Brash := preload("res://rules/pc_native_shi_zhonghui_rules.gd")
const Tempo := preload("res://rules/pc_native_sp_tempo_rules.gd")
const Draft := preload("res://content/pc_target_draft.gd")
const OLD := "native-military-forms-40"


func _run() -> void:
	var log_dir := ""
	var write := false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--proof-dir="): log_dir = arg.trim_prefix("--proof-dir=")
		if arg == "--record": write = true
	var ok := log_dir.is_absolute_path() and scenario(861, log_dir, write) and scenario(868, log_dir, write)
	print(("PC_SHI_CHARGE_PHASE_106_BASELINE_" if write else "PC_SHI_CHARGE_PHASE_106_RULES_") + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))


func opening(hero: int) -> bool:
	var heroes := [hero,407,4,5,7,8,9,3].map(func(n: int) -> String: return H.key(n))
	var deck: Array = []
	for id: int in 120:
		deck.append(["heart", id % 13 + 1, {0:"wuzhong",1:"guohe"}.get(id,"shan")])
	k = K.new()
	return check(k.start_military_hero_batch(81,heroes[0],M.EIGHT,
		{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck},H.REVISION_B5_V1),
		"actual military-eight general %d" % hero) and reach(0,"play")


func charge() -> int:
	return int(k.view_for(0).players[0].charge)


func amount(value: int) -> bool:
	for op: Dictionary in decision().get("options",[]):
		if op.action == "charge_amount" and op.get("amount") == value:
			return check(submit(op.id).ok, "valid amount %d" % value)
	return check(false, "no offer to spend %d" % value)


func spend(farm: bool, target: int) -> bool:
	var before := charge()
	var peer_cards: int = k.view_for(target).hand.size()
	if not (play(Farm.PLAY if farm else Brash.PLAY) and amount(1)): return false
	if farm:
		var spec: Dictionary = decision().get("pc_target_draft", {})
		if not check(not spec.is_empty(), "retained field target draft"):
			return false
		var targets: Array[int] = [target]
		if not check(submit(Draft.option_id(targets)).ok and k.view_for(target).hand.size() == peer_cards + 1,
			"farm moves exactly one physical heart to chosen recipient"):
			return false
	return check(decision().kind == "play" and charge() == before - 1,
		"settling the skill spends one charge and remains in play")


func extra_play() -> bool:
	var turn := int(k.view_for(0).turn)
	if not (play("end") and decision().get("kind") == Tempo.ASK and decision().get("stage") == "guanwei_cost"
			and decision().get("actor") == 1 and play("sp_t_guanwei") and reach(0,"play")):
		return check(false, "missing natural 观微")
	var phases: Array = k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == "phase" and e.actor == 0 and e.phase == "play")
	return check(k.view_for(0).turn == turn and phases.size() == 2, "same turn with two actual play stages")


func scenario(hero: int, path: String, legacy: bool) -> bool:
	var farm := hero == 861
	var cast := Farm.PLAY if farm else Brash.PLAY
	var tape := path.path_join("legacy-%d-forms40.json" % hero)
	if not legacy:
		var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(tape))
		if not check(old is Dictionary and old.form_rules == OLD and REPLAY.validate_replay(old,true).ok,
			"original forms40 tape still validates: %d" % hero): return false
	if not (opening(hero) and play("use",0) and reach(0,"play")): return false
	var loaded := charge()
	if not (check(loaded >= (1 if farm else 2), "charged from regular game state")
		and play(cast) and play("pass")
		and check(charge() == loaded and not offer(cast).is_empty(), "cancel does not consume charge or quota")
		and spend(farm,3)
		and play("use",1,7) and play("hidden") and reach(0,"play")
		and check(charge() > 0 and offer(cast).is_empty(), "has charge but cannot use twice in the first play phase")
		and extra_play()):
		return false
	if legacy:
		if not check(offer(cast).is_empty(), "reproduced whole-turn lock: %d" % hero): return false
	else:
		if not (check(not offer(cast).is_empty(), "available again during a new play phase: %d" % hero)
			and spend(farm,4) and check(offer(cast).is_empty(), "cannot use twice in the second play phase")):
			return false
	var record: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	if not check(record is Dictionary and (legacy or k._native_106_skill_cast_rules())
		and record.form_rules == (OLD if legacy else k._military_form_revision)
		and REPLAY.validate_replay(record,true).ok and k.audit_zones().is_empty(), "strict replay and physical-card accounting"): return false
	if legacy:
		if FileAccess.file_exists(tape): return false
		var file := FileAccess.open(tape, FileAccess.WRITE)
		if file == null: return false
		file.store_string(JSON.stringify(record,"  "))
		file.close()
	return true
