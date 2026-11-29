extends "res://tests/test_pc_shi_phase_106_rules.gd"
const X := preload("res://rules/pc_native_mougong_xunyu_rules.gd")
const Targets := preload("res://content/pc_target_draft.gd")
const Materials := preload("res://content/pc_material_edit.gd")
const Ai := preload("res://rules/identity_ai.gd")
const FORMS45 := "native-military-forms-45"
const FORMS46 := "native-military-forms-46"


func start_quhu() -> bool:
	match_ = K.new()
	match_._military_form_revision = FORMS46
	var heroes := [670,3,4,5,7,8,9,10].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 120:
		deck.append(["heart",id % 13 + 1,"qinggang" if id == 2 else "tao"])
	return (check(match_.start_military_hero_batch(81,heroes[0],M.EIGHT,
		{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck},H.REVISION_B5_V1),"live military-8 with selectable 谋荀彧")
		and reach_play() and choose("use",{"card":2}) and choose(X.PLAY))


func wire(id: String, who: int, d: Dictionary) -> Dictionary:
	return match_.submit(who,int(d.request_id),int(d.revision),id)


func skill_counts() -> Array:
	return events_for("skill_commit_counts",X.QU)


func menu_expected() -> bool:
	return check(view().get("kind")==X.ASK and view().get("stage")=="quhu_seal",
		"current participant has a private seal request")


func settle_branch(hp_before: int, high: bool) -> bool:
	var panel: Array = skill_counts()
	if not check(panel.size()==1 and int(panel[0].counts[0]) == (2 if high else 1)
		and int(panel[0].counts[1])==2 and int(panel[0].counts[2])==2,
		"the counts are only published once all three are committed"):
		return false
	var hp := int(match_.view_for(2).players[2].hp)
	return (check(hp == hp_before-int(high),"higher/equal commitment causes real damage; smallest does not")
		and check(hand_at(1).has(1),"first other seat receives the physical source card by tie order")
		and check((not hand_at(1).has(4) and not hand_at(2).has(8)) if high else (hand_at(1).has(4) and hand_at(2).has(8)),
			"damage branch discards the others' sealed cards; low branch returns them")
		and check(match_.view_for(0).players[0].get("weapon",{}).is_empty()==high,"real equipment is only spent when chosen"))


func old_round(path: String) -> bool:
	if not (start_quhu() and check(view().get("stage")=="quhu_first","forms45 opens sequential target selection")
		and choose("choose_peer",{"target":2})
		and check(view().get("stage")=="quhu_second","forms45 requires second authority command")
		and choose("choose_peer",{"target":1})):
		return false
	var hp := int(match_.view_for(2).players[2].hp)
	for costs: Array in [[1,2],[4,5],[8,9]]:
		if not menu_expected(): return false
		for id: int in costs:
			if not choose("select",{"card":id}): return false
		if not choose("commit"): return false
	return reach_play() and settle_branch(hp,true) and strict(FORMS45) and save_tape(path)


func new_pair() -> bool:
	if not start_quhu():return false
	var d := view()
	var spec: Dictionary = d.get("pc_target_draft",{})
	if not (check(spec.get("min")==2 and spec.get("max")==2 and 0 not in spec.seats,
		"both distinct other portraits are required together")
		and check(not match_.view_for(1).decision.has("pc_target_draft")
			and events_for("skill",X.QU).is_empty(),"local target drafting has no public skill effect")):
		return false
	var old_peer := get_offer("choose_peer",{"target":1})
	var history := match_.replay_record()
	if not check(not old_peer.is_empty() and not wire(old_peer.id,0,d).ok
		and not wire("pc_target_draft:1",0,d).ok and not wire("pc_target_draft:0,1",0,d).ok
		and not wire("pc_target_draft:1,1",0,d).ok and not wire("pc_target_draft:1,2",1,d).ok
		and history==match_.replay_record(),"raw, partial, duplicate, own and wrong-actor targets cannot advance"):
		return false
	var ai_pair: Dictionary = Ai.pick(match_.view_for(0))
	if not check(not Targets.checked_choice(spec,ai_pair.get("id","")).is_empty(),"AI uses legal combined target receipt"):
		return false
	return (check(wire(Targets.CANCEL,0,d).ok,"target draft can be abandoned before paying")
		and check(events_for("skill",X.QU).is_empty() and not get_offer(X.PLAY).is_empty(),"cancel returns without consuming phase use")
		and choose(X.PLAY)
		and check(wire("pc_target_draft:2,1",0,view()).ok,"accept a single request; later participants follow normal seat order")
		and check(not wire("pc_target_draft:2,1",0,d).ok,"stale pair rejected"))


func batch_seals(high: bool) -> bool:
	if not new_pair():return false
	var hp := int(match_.view_for(2).players[2].hp)
	var initial := [hand_at(0),hand_at(1),hand_at(2)]
	var batch: Array = [[1,2] if high else [1],[4,5],[8,9]]
	for seat: int in 3:
		if not menu_expected():return false
		var d := view()
		var spec: Dictionary = d.get("pc_material_edit",{})
		var ids: Array[int] = []
		ids.assign(batch[seat])
		if not (check(d.actor==seat and not spec.is_empty() and not spec.can_cancel
				and Materials.can_submit(spec,ids,-1) and spec.min==1,"only current actor sees their own hand/equipment draft")
			and check(not match_.view_for(3).decision.has("pc_material_edit")
				and not match_.view_for((seat+1)%3).decision.has("pc_material_edit")
				and skill_counts().is_empty()
				and initial==[hand_at(0),hand_at(1),hand_at(2)]
				and not match_.view_for(0).players[0].get("weapon",{}).is_empty(),
				"neither sealed IDs nor counts are disclosed or removed before the third receipt")):
			return false
		var baseline := match_.replay_record()
		var wire_id := Materials.option_id(ids,-1)
		if not (check(not wire(wire_id,(seat+1)%3,d).ok and not wire("pc_material_commit:-1:",seat,d).ok
			and not wire("pc_material_commit:-1:119",seat,d).ok and not wire("pc_target_draft_cancel",seat,d).ok
			and not wire("pc_material_commit:-1:%d,%d" % [ids[0],ids[0]],seat,d).ok
			and baseline==match_.replay_record(),"reject empty, duplicate, foreign, cancel or wrong-seat seal without side effects")
			and check(not Materials.checked_choice(spec,Ai.pick(match_.view_for(seat)).get("id","")).is_empty(),"AI offers a valid private group")
			and check(wire(wire_id,seat,d).ok,"one private group accepted")):
			return false
	return reach_play() and settle_branch(hp,high) and strict(FORMS46)


func _run() -> void:
	var old := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="):
			var result := old_round(arg.trim_prefix("--record-legacy="))
			print("PC_MOUQUHU_111_LEGACY_","PASS" if result else "FAIL")
			quit(int(not result))
			return
		if arg.begins_with("--verify-legacy="):old=arg.trim_prefix("--verify-legacy=")
	var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(old)) if not old.is_empty() else null
	var okay := (check(tape is Dictionary and tape.get("form_rules")==FORMS45 and Replay.validate_replay(tape,true).ok,
		"unaltered forms45 legacy tape strict validation") and batch_seals(true) and batch_seals(false))
	print("PC_MOUQUHU_111_RULES_","PASS" if okay else "FAIL")
	quit(int(not okay))
