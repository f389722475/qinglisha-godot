extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## The two printed IDs share rule 1218, but must each resolve it in a real match.
const Martial := preload("res://rules/pc_native_mougong_martial_rules.gd")


func _run() -> void:
	var ok := scenario(697) and scenario(33011)
	print("PC_MOU_YIJUE_108_RULES_" + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))


func scenario(hero: int) -> bool:
	k = K.new()
	var ids := [hero,3,4,5,7,8,9,10].map(func(n: int) -> String: return H.key(n))
	var deck: Array = []
	for id: int in 120:
		deck.append(["heart",id % 13 + 1,{0:"sha",1:"guohe",2:"sha",4:"tao"}.get(id,"shan")])
	if not (check(k.start_military_hero_batch(81,ids[0],M.EIGHT,
		{"roles":M.roles(M.EIGHT),"heroes":ids,"deck":deck,"hp":[4,1,3,4,3,4,4,4]},H.REVISION_B5_V1),
		"real military-eight: %d" % hero)
		and reach(0,Martial.ASK,"ws_target") and play("choose_peer",-1,1)
		and play("use",0,1) and play("pass") and reach(0,"play")):
		return false
	var turn := int(k.view_for(0).turn)
	var prior := marks("damage_prevented")
	if not check(prior.size() == 1 and prior[0].target == 1 and k._players[1].hp == 1,
		"first lethal damage is prevented for this target"): return false
	var victim_hand: int = k.view_for(1).hand.size()
	if not (play("use",1,1) and reach(0,"play")
		and check(k.view_for(1).hand.size() == victim_hand and marks("card_ineffective").size() == 1,
			"later genuine trick on same target is canceled without removing a card")
		and play("end") and reach(0,Martial.ASK,"ws_target") and play("choose_peer",-1,1)
		and check(int(k.view_for(0).turn) > turn,"played around the rest of the table")
		and play("use",2,1) and play("pass")):
		return false
	if not check((decision().get("kind") == "rescue" or not k._players[1].alive) and int(k._players[1].hp) == 0
		and k._players[0].get("b26_jue_prevented",{}).get(1) == turn,
		"following turn reaches dying or death, without a second prevention for this target"): return false
	var tape: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape is Dictionary and REPLAY.validate_replay(tape,true).ok
		and k.audit_zones().is_empty(),"strict replay and zone audit for %d" % hero)


func marks(kind: String) -> Array:
	return k.view_for(0).events.filter(func(event: Dictionary) -> bool:
		return event.kind == kind and event.get("skill") == Martial.JUE and int(event.actor) == 0)
