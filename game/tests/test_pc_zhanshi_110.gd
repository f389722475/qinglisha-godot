extends "res://tests/test_pc_shi_phase_106_rules.gd"
## No fixture-only authority state: own Slash triggers FuYu, then a live Pindian.
const FORMS44 := "native-military-forms-44"
const FORMS45 := "native-military-forms-45"
const BET := "star_zhanshi"
const FU := "star_fuyu"
const PEER := 7


func start_compare() -> bool:
	match_ = K.new()
	var heroes := [902,3,4,5,7,8,9,10].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 120:
		var point := 13 if id == 3 else 1 if id == 28 else id % 13 + 1
		deck.append(["heart",point,{0:"sha",2:"qinggang"}.get(id,"tao")])
	return (check(match_.start_military_hero_batch(81,heroes[0],M.EIGHT,
		{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck},H.REVISION_B5_V1),"live military-8 with selectable 星王朗")
		and reach_play() and choose("use",{"card":2})
		and choose("use",{"card":0,"target":PEER}) and choose("b11_fu_compare")
		and choose("lock_compare",{"card":3}) and choose("lock_compare",{"card":28}))


func resolved() -> bool:
	var compares := events_for("pindian",FU)
	var bet_skill := events_for("skill",BET)
	return (check(compares.size()==1 and compares[0].winner==0,"locked physical cards reveal and rank 13 beats 1")
		and check(bet_skill.size()==2 and bet_skill[0].targets==[0,PEER],"equal-cost prediction paid; correct seat earns reward")
		and check(not hand_at(0).has(1) and not hand_at(0).has(2)
			and match_.view_for(0).players[0].get("weapon",{}).is_empty() and hand_at(0).size()==5,
			"one hand card and equipped card consumed; winner prediction draws exactly three"))


func old_round(path: String) -> bool:
	if not (start_compare() and check(view().get("stage")=="seats","forms44 opens legacy per-seat draft directly")):
		return false
	return (choose("b11_zhan_seat",{"target":0}) and choose("b11_zhan_seat",{"target":PEER})
		and choose("b11_zhan_ready") and choose("b11_zhan_cost",{"card":1})
		and choose("b11_zhan_cost",{"card":2}) and reach_play() and resolved() and strict(FORMS44) and save_tape(path))


func wire(id: String, who: int, d: Dictionary) -> Dictionary:
	return match_.submit(who,int(d.request_id),int(d.revision),id)


func batch() -> bool:
	if not (start_compare() and check(view().get("stage")=="bet_offer","predicting first requires an explicit offer")
		and check(not view().has("pc_zhanshi_edit") and events_for("pindian",FU).is_empty(),"both comparison cards remain sealed")
		and choose("b11_zhan_begin")):
		return false
	var d := view()
	var edit: Dictionary = d.get("pc_zhanshi_edit",{})
	if not (check(edit.get("targets",[])==[0,PEER] and edit.get("max")==2
			and 1 in edit.cards and 2 in edit.cards and 3 not in edit.cards and 28 not in edit.cards,
			"private legal cards: hand/equipment, never either locked card")
		and check(not match_.view_for(PEER).decision.has("pc_zhanshi_edit")
			and events_for("pindian",FU).is_empty(),"selection does not disclose candidates or comparison")):
		return false
	var before := match_.replay_record()
	for bad: String in ["b11_zhan_bet:0,7:1","b11_zhan_bet:0,0:1,2","b11_zhan_bet:0,7:1,1",
			"b11_zhan_bet:0:3","b11_zhan_bet:1:1","b11_zhan_bet:0:28","b11_zhan_bet:00:1","b11_zhan_bet::"]:
		if not check(not wire(bad,0,d).ok,"reject malformed, unowned or locked material: %s" % bad):
			return false
	var bet_id := "b11_zhan_bet:0,7:1,2"
	return (check(not wire(bet_id,PEER,d).ok and before==match_.replay_record(),"invalid receipt did not settle or advance")
		and check(wire(bet_id,0,d).ok and not wire(bet_id,0,d).ok,"one batch accepted, second attempt stale")
		and reach_play() and resolved() and strict(FORMS45))


func cancellation() -> bool:
	for open: bool in [false,true]:
		if not start_compare():return false
		if open and not choose("b11_zhan_begin"):return false
		var before := hand_at(0).size()
		if not (choose("pass") and reach_play() and check(events_for("pindian",FU).size()==1
			and events_for("skill",BET).is_empty() and hand_at(0).size()==before-1,
			"decline/cancel costs no betting card or skill; original comparison still resolves") and strict(FORMS45)):
			return false
	return true


func _run() -> void:
	var old := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="):
			var result := old_round(arg.trim_prefix("--record-legacy="))
			print("PC_ZHANSHI_110_LEGACY_","PASS" if result else "FAIL")
			quit(int(not result))
			return
		if arg.begins_with("--verify-legacy="):old=arg.trim_prefix("--verify-legacy=")
	var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(old)) if not old.is_empty() else null
	var okay := (check(tape is Dictionary and tape.get("form_rules")==FORMS44 and Replay.validate_replay(tape,true).ok,
		"unaltered forms44 legacy tape strict validation") and batch() and cancellation())
	print("PC_ZHANSHI_110_RULES_","PASS" if okay else "FAIL")
	quit(int(not okay))
