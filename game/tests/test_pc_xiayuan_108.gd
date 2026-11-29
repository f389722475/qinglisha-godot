extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Real 克己 armor, real Sha damage and an off-turn 谋于禁 reply.
const Armor := preload("res://rules/pc_native_mougong_armor_rules.gd")
const UI := preload("res://presentation/original_pc/table/native_skill_input.gd")
const AI := preload("res://rules/identity_ai.gd")
const OLD := "native-military-forms-42"
const NEW := "native-military-forms-43"
const PEER := 1
const ATTACKER := 2
const FIRST := 28
const SECOND := 29


func _run() -> void:
	var proof := ""
	var record := false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--proof-dir="): proof = arg.trim_prefix("--proof-dir=")
		if arg == "--record": record = true
	var ok := false
	if proof.is_absolute_path():
		var tape := proof.path_join("legacy-forms42.json")
		ok = old_case(tape) if record else verify_old(tape) and confirmed() and canceled_and_retry() and partial_armor()
	print(("PC_XIAYUAN_108_BASELINE_" if record else "PC_XIAYUAN_108_RULES_") + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))


func start_xia(two_armor := false) -> bool:
	k = K.new()
	var heroes := [641,640,3,4,5,7,8,9].map(func(id: int) -> String: return H.key(id))
	var roles := M.roles(M.EIGHT)
	roles[roles.find("zhong")] = roles[PEER]
	roles[PEER] = roles[0]
	roles[0] = "zhong"
	var deck: Array = []
	for id: int in 120:
		deck.append(["heart",id % 13 + 1,{4:"sha",5:"zhuge",6:"sha"}.get(id,"shan")])
	return (check(k.start_military_hero_batch(81,heroes[0],M.EIGHT,
		{"roles":roles,"heroes":heroes,"deck":deck},H.REVISION_B5_V1),"real military eight")
		and reach(PEER,"play") and play(Armor.PLAY) and play("ke_hp" if two_armor else "discard")
		and check(shield() == (2 if two_armor else 1),"real 克己 grants the defender armor")
		and play("end") and reach(ATTACKER,"play") and play("use",5,ATTACKER))


func shield() -> int:
	return int(k._players[PEER].get("b4_shield",0))


func hit(card: int) -> bool:
	return play("use",card,PEER) and decision().get("actor") == PEER and play("pass")


func strict(version: String) -> bool:
	var tape: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape is Dictionary and tape.form_rules == version and REPLAY.validate_replay(tape,true).ok
		and k.audit_zones().is_empty(),"strict replay and physical-card accounting: " + version)


func old_case(path: String) -> bool:
	if not (not FileAccess.file_exists(path) and start_xia() and hit(4) and decision().get("stage") == "xia_pay"):
		return false
	var d := decision()
	if not (play("discard",FIRST) and decision().request_id != d.request_id
		and k._players[0].hand.has(FIRST) and shield() == 0 and play("discard",SECOND)
		and shield() == 1 and strict(OLD)):
		return false
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(k.replay_record(),"  "))
	file.close()
	return true


func verify_old(path: String) -> bool:
	var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return check(tape is Dictionary and tape.form_rules == OLD and REPLAY.validate_replay(tape,true).ok,
		"old two-transaction payment tape still replays")


func confirmed() -> bool:
	if not (start_xia() and hit(4)): return false
	var d := decision()
	var spec: Dictionary = d.get("pc_material_edit",{})
	var buttons: Array = k.view_for(0).players[0].native_skill_buttons
	var bind: Dictionary = {}
	for button: Dictionary in buttons:
		if button.key == Armor.XIA: bind = button
	if not check(d.get("stage") == "xia_pay" and d.get("actor") == 0 and d.get("target") == PEER
		and not bind.is_empty() and spec.get("min") == 2 and spec.get("max") == 2
		and spec.get("cards") == k._players[0].hand and spec.get("targets").is_empty()
		and k.view_for(ATTACKER).decision.is_empty() and offer("discard").is_empty(),
		"off-turn private exact-two own-hand draft; no naked discard option"): return false
	var local := UI.new()
	local.arm_material_edit(bind,d)
	var count: int = k.replay_record().commands.size()
	local.toggle_material(FIRST)
	if not check(local.selected().is_empty(),"one card cannot confirm"): return false
	local.toggle_material(FIRST)
	local.toggle_material(SECOND)
	local.toggle_material(FIRST)
	var receipt := local.selected()
	if not check(not receipt.is_empty() and k.replay_record().commands.size() == count and shield() == 0,
		"ordinary material controller can deselect without transmitting"):
		return false
	var lone: Array[int] = [FIRST]
	var duplicate: Array[int] = [FIRST,FIRST]
	var foreign: Array[int] = [FIRST,5]
	var legal: Array[int] = [SECOND,FIRST]
	if not check(not submit(EDIT.option_id(lone,-1)).ok and not submit(EDIT.option_id(duplicate,-1)).ok
		and not submit(EDIT.option_id(foreign,-1)).ok and not submit(EDIT.option_id(legal,PEER)).ok
		and not k.submit(ATTACKER,d.request_id,d.revision,receipt.id).ok and k.replay_record().commands.size() == count,
		"reject incomplete, duplicate, outside-own-hand, forged seat and wrong responder"): return false
	host = Session.new()
	root.add_child(host)
	host._begin_live(k,M.EIGHT)
	host._timer.stop()
	var accepted := host.local_choice(d.request_id,d.revision,receipt.id)
	host._timer.stop()
	host.stop()
	host.queue_free()
	return (check(accepted and k.replay_record().commands.size() == count+1 and shield() == 1
		and k._discard.count(FIRST) == 1 and k._discard.count(SECOND) == 1,"one authoritative reply spends each card once and restores armor")
		and hit(6) and check(shield() == 0 and decision().kind == "play" and decision().actor == ATTACKER,
			"successful invocation limits use for the rest of the round") and strict(NEW))


func canceled_and_retry() -> bool:
	return (start_xia() and hit(4) and play("pass")
		and check(k._players[0].hand.has(FIRST) and k._players[0].hand.has(SECOND)
			and shield() == 0 and not k._players[0].has("b12_xia_round"), "declining does not spend or set round quota")
		and strict(NEW))


func partial_armor() -> bool:
	return (start_xia(true) and hit(4) and check(shield() == 1 and decision().kind == "play",
		"partial armor loss opens no skill reply") and hit(6)
		and check(shield() == 0 and decision().get("stage") == "xia_pay","exhaustion on a later real hit now opens reply")
		and check(submit(String(AI.pick(k.view_for(0)).id)).ok and shield() == 1,"AI commits a legal pair for an ally")
		and strict(NEW))
