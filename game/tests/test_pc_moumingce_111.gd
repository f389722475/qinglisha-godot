extends "res://tests/test_pc_shi_phase_106_rules.gd"
## Printed 624, normal military-8 start, actual owned hand and equipped card transfers.
const Strategy111 := preload("res://rules/pc_native_mougong_strategy_rules.gd")
const Edit111 := preload("res://content/pc_material_edit.gd")
const Ai111 := preload("res://rules/identity_ai.gd")
const FORMS45 := "native-military-forms-45"
const FORMS46 := "native-military-forms-46"
const PEER := 2
const OTHER := 4
const HAND_CARD := 0
const EQUIPPED_CARD := 1


func setup_ming() -> bool:
	match_ = K.new()
	match_._military_form_revision = FORMS46
	var heroes := [624,407,4,5,7,8,9,3].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 120:
		deck.append(["heart", id % 13 + 1, {EQUIPPED_CARD:"qinggang",2:"wuzhong"}.get(id,"shan")])
	return (check(match_.start_military_hero_batch(81,heroes[0],M.EIGHT,
		{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck},H.REVISION_B5_V1),"actual printed 624 military-8")
		and reach_play() and choose("use",{"card":EQUIPPED_CARD}) and reach_play()
		and choose("use",{"card":2}) and reach_play())


func open_ming() -> bool:
	return choose(Strategy111.PLAY,{"skill":Strategy111.MING}) and check(view().get("actor")==0
		and view().get("kind")==Strategy111.ASK and view().get("stage")=="ming_gift","actual 明策 active draft")


func hp_at(seat: int) -> int:
	return int(match_.view_for(0).players[seat].hp)


func mark() -> int:
	return int(match_.view_for(0).players[0].get("ce",0))


func fixed_wire(cards: Array[int], seat: int) -> String:
	return Edit111.option_id(cards,seat)


func submit_as(seat: int, d: Dictionary, token: String) -> bool:
	return match_.submit(seat,int(d.request_id),int(d.revision),token).ok


func receiver_prompt() -> bool:
	var d := view()
	return check(d.get("actor")==PEER and d.get("kind")==Strategy111.ASK and d.get("stage")=="ming_reply"
		and match_.view_for(0).decision.is_empty() and match_.view_for(3).decision.is_empty(),
		"only the gift receiver can answer after transfer")


func baseline_ming(path: String) -> bool:
	return (setup_ming() and open_ming() and choose("select",{"card":HAND_CARD})
		and check(view().get("stage")=="ming_peer" and get_offer("pass").is_empty()
			and hand_at(0).has(HAND_CARD) and events_for("skill_given",Strategy111.MING).is_empty(),
			"forms45 requires a separate irreversible material receipt before choosing a seat")
		and choose("choose_peer",{"target":PEER}) and receiver_prompt() and choose("draw") and reach_play()
		and strict(FORMS45) and save_tape(path))


func validate_draft() -> bool:
	var d := view()
	var spec: Dictionary = d.get("pc_material_edit",{})
	var expected_hand := hand_at(0)
	var expected_other := hand_at(PEER)
	var c: int = match_.replay_record().commands.size()
	if not check(spec.get("min")==1 and spec.get("max")==1 and HAND_CARD in spec.get("cards",[])
		and EQUIPPED_CARD in spec.get("cards",[]) and spec.get("targets")==[1,2,3,4,5,6,7]
		and get_offer("select").is_empty() and get_offer("choose_peer").is_empty(),
		"draft publishes both actual material areas and other-seat whitelist, without partial operations"):
		return false
	var cpu := Ai111.pick(match_.view_for(0))
	if not check(not Edit111.checked_choice(spec,String(cpu.get("id",""))).is_empty(),
		"AI chooses a legal combined receipt from the same private spec"):
		return false
	for bad: String in [fixed_wire([],PEER),fixed_wire([HAND_CARD,EQUIPPED_CARD],PEER),fixed_wire([HAND_CARD],0),
		fixed_wire([int(expected_other[0])],PEER),fixed_wire([HAND_CARD],99)]:
		if not check(not submit_as(0,d,bad),"malformed or unauthorised cast rejected: %s" % bad):return false
	if not (check(not submit_as(PEER,d,fixed_wire([HAND_CARD],PEER)) and match_.replay_record().commands.size()==c
		and hand_at(0)==expected_hand and hand_at(PEER)==expected_other and events_for("skill",Strategy111.MING).is_empty(),
		"draft and malformed receipts cannot expose, spend or transfer any card")
		and choose("pass") and reach_play() and check(hand_at(0)==expected_hand and hand_at(PEER)==expected_other,"cancelled draft costs nothing")
		and open_ming()):
		return false
	return check(not submit_as(0,d,fixed_wire([HAND_CARD],PEER)) and view().get("stage")=="ming_gift",
		"old request cannot pay into the reopened draft")


func cast_ming(id: int) -> bool:
	var c: int = match_.replay_record().commands.size()
	if not (check(submit_as(0,view(),fixed_wire([id],PEER)),"actual one-shot material+seat receipt")
		and check(match_.replay_record().commands.size()==c+1,"exactly one accepted payment command") and receiver_prompt()):
		return false
	var gifts := events_for("skill_given",Strategy111.MING)
	if not check(gifts.size()==1 and gifts[0].get("target")==PEER and hand_at(PEER).has(id) and not hand_at(0).has(id),
		"accepted cast commits exactly the chosen real gift"):
		return false
	return check((int(gifts[0].get("shown",{}).get("id",-1))==id and match_._players[0].weapon==-1) if id==EQUIPPED_CARD
		else not gifts[0].has("shown"),"only a previously public equipped gift has a public face")


func hand_and_ce() -> bool:
	if not (setup_ming() and open_ming() and validate_draft() and cast_ming(HAND_CARD)):
		return false
	var hp := hp_at(PEER)
	var other_hp := hp_at(OTHER)
	var hand := hand_at(0).size()
	if not (choose("lose_hp") and reach_play()
		and check(hp_at(PEER)==hp-1 and hand_at(0).size()==hand+2 and mark()==1 and hp_at(OTHER)==other_hp
			and get_offer(Strategy111.PLAY,{"skill":Strategy111.MING}).is_empty(),"normal lose-HP/draw/策 settlement, no same-phase re-use")
		and choose("end") and check(view().get("kind")==Tempo.ASK and view().get("stage")=="guanwei_cost","real 观微 after phase")
		and choose("sp_t_guanwei") and check(view().get("stage")=="ce_peer" and view().get("actor")==0,
			"策 remains independent and naturally triggers at the next play phase opening")
		and choose("choose_peer",{"target":OTHER}) and reach_play()):
		return false
	return check(mark()==0 and hp_at(OTHER)==other_hp-1,"phase-start 策 paid and damaged the separate selected peer") and strict(FORMS46)


func equip_and_draw() -> bool:
	if not (setup_ming() and open_ming()):return false
	var hp := hp_at(PEER)
	var before := hand_at(PEER).size()
	return (check(match_._players[0].weapon==EQUIPPED_CARD,"actual legal equipped source before transfer")
		and cast_ming(EQUIPPED_CARD) and choose("draw") and reach_play()
		and check(hp_at(PEER)==hp and hand_at(PEER).size()==before+2 and mark()==0,
			"equipment gift plus receiver-only draw leaves no 策 and costs no HP") and strict(FORMS46))


func _run() -> void:
	var prior := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="):
			var old := baseline_ming(arg.trim_prefix("--record-legacy="))
			print("PC_MOUMINGCE_111_LEGACY_","PASS" if old else "FAIL")
			quit(int(not old));return
		if arg.begins_with("--verify-legacy="):
			prior=arg.trim_prefix("--verify-legacy=")
	var ok := hand_and_ce() and equip_and_draw()
	if not prior.is_empty():
		var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(prior))
		ok=check(tape is Dictionary and tape.get("form_rules")==FORMS45 and Replay.validate_replay(tape,true).ok,
			"unmodified forms45 split receipt remains strictly valid") and ok
	print("PC_MOUMINGCE_111_RULES_","PASS" if ok else "FAIL")
	quit(int(not ok))
