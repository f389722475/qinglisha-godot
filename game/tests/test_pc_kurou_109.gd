extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Both printed Mou Huang Gai IDs, including a previously equipped physical card.
const Armor := preload("res://rules/pc_native_mougong_armor_rules.gd")
const UI := preload("res://presentation/original_pc/table/native_skill_input.gd")
const AI := preload("res://rules/identity_ai.gd")
const OLD := "native-military-forms-43"
const NEW := "native-military-forms-44"
const PEER := 2


func _run() -> void:
	var proof := ""
	var record := false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--proof-dir="): proof = arg.trim_prefix("--proof-dir=")
		if arg == "--record": record = true
	var ok := false
	if proof.is_absolute_path():
		var old := proof.path_join("legacy-forms43.json")
		ok = baseline(old) if record else verify_legacy(old) and draft_and_submit() and heavy(33010,1) and heavy(644,2) and equipment_draft() and ai_gift()
	print(("PC_KUROU_109_BASELINE_" if record else "PC_KUROU_109_RULES_") + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))


func open_gift(hero: int) -> bool:
	k = K.new()
	var heroes := [hero,3,4,5,7,8,9,10].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id: int in 120:
		deck.append(["heart",id % 13 + 1,{1:"tao",2:"jiu",3:"qinggang"}.get(id,"shan")])
	return (check(k.start_military_hero_batch(81,heroes[0],M.EIGHT,
		{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck},H.REVISION_B5_V1),
		"real military eight with version %d" % hero) and reach(0,Armor.ASK,"ku_gift"))


func hp() -> int:
	return int(k._players[0].hp)


func shield() -> int:
	return int(k._players[0].get("b4_shield",0))


func strict(version: String) -> bool:
	var tape: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape is Dictionary and tape.form_rules == version and REPLAY.validate_replay(tape,true).ok
		and k.audit_zones().is_empty(),"strict replay and physical card audit: " + version)


func baseline(path: String) -> bool:
	if not (not FileAccess.file_exists(path) and open_gift(644)): return false
	var prior := decision()
	var health := hp()
	if not (play("select",0) and decision().get("stage") == "ku_peer" and decision().request_id != prior.request_id
		and hp() == health and k._players[0].hand.has(0) and play("choose_peer",-1,PEER)
		and k._players[PEER].hand.has(0) and hp() == health-1 and shield() == 2 and strict(OLD)):
		return false
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(k.replay_record(),"  "))
	file.close()
	return true


func verify_legacy(path: String) -> bool:
	var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return check(old is Dictionary and old.form_rules == OLD and REPLAY.validate_replay(old,true).ok,
		"historical two-request tape is not reinterpreted")


func draft_and_submit() -> bool:
	if not open_gift(644): return false
	var d := decision()
	var health := hp()
	var count: int = k.replay_record().commands.size()
	var binding: Dictionary = {}
	for row: Dictionary in k.view_for(0).players[0].native_skill_buttons:
		if row.key == Armor.KU:
			binding = row
	if not check(not binding.is_empty() and d.has("pc_material_edit") and offer("select").is_empty()
		and k.view_for(PEER).decision.is_empty(),"private native material editor uses the actual rail"):
		return false
	var local := UI.new()
	local.arm_material_edit(binding,d)
	local.toggle_material(0)
	if not check(local.selected().is_empty(),"card alone cannot confirm"):
		return false
	local.toggle_material(0)
	local.seat = PEER
	if not check(local.selected().is_empty(),"target alone cannot confirm"):
		return false
	local.toggle_material(0)
	var receipt := local.selected()
	var one: Array[int] = [0]
	var two: Array[int] = [0,1]
	var foreign: Array[int] = [4]
	if not check(not receipt.is_empty() and local.can_target(PEER)
		and not submit(EDIT.option_id(one,-1)).ok and not submit(EDIT.option_id(one,0)).ok
		and not submit(EDIT.option_id(two,PEER)).ok and not submit(EDIT.option_id(foreign,PEER)).ok
		and not k.submit(PEER,d.request_id,d.revision,receipt.id).ok
		and k.replay_record().commands.size() == count and hp() == health and shield() == 0,
		"forged, wrong-seated or partial commands and local edits cannot pay"): return false
	host = Session.new()
	root.add_child(host)
	host._begin_live(k,M.EIGHT)
	host._timer.stop()
	var accepted := host.local_choice(d.request_id,d.revision,receipt.id)
	host._timer.stop()
	host.stop()
	host.queue_free()
	return check(accepted and k.replay_record().commands.size() == count+1
		and k._players[PEER].hand.has(0) and not k._players[0].hand.has(0)
		and hp() == health-1 and shield() == 2 and decision().kind == "play",
		"single MatchSession choice gives a card and pays one HP, granting two armor") and strict(NEW)


func heavy(hero: int, id: int) -> bool:
	if not open_gift(hero): return false
	var health := hp()
	var cost: Array[int] = [id]
	return check(submit(EDIT.option_id(cost,PEER)).ok and hp() == health-2 and shield() == 4
		and k._players[PEER].hand.has(id),"Tao/Jiu branch pays two HP and grants four armor") and strict(NEW)


func equipment_draft() -> bool:
	if not open_gift(33010): return false
	var health := hp()
	if not (play("pass") and hp() == health and shield() == 0 and play("use",3,0)
		and play("end") and reach(0,Armor.ASK,"ku_gift")):
		return false
	var spec: Dictionary = decision().pc_material_edit
	var cost: Array[int] = [3]
	return check(k._players[0].weapon == 3 and 3 in spec.cards and not k._players[0].hand.has(3)
		and submit(EDIT.option_id(cost,PEER)).ok and k._players[0].weapon == -1
		and k._players[PEER].hand.has(3) and hp() == health-1 and shield() == 2,
		"real equipped weapon is a legal gift next turn; declining earlier was free") and strict(NEW)


func ai_gift() -> bool:
	if not open_gift(644): return false
	var ai := AI.pick(k.view_for(0))
	return check(String(ai.id).begins_with(EDIT.PREFIX) and submit(ai.id).ok
		and decision().kind == "play","AI invokes via a legal single combined reply") and strict(NEW)
