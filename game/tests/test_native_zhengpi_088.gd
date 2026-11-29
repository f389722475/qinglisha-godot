extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
const Bi := preload("res://rules/pc_native_batch04_round_campaign.gd")
const Targets := preload("res://content/pc_target_draft.gd")
const Zone := preload("res://content/pc_skill_zone.gd")
const Materials := preload("res://content/pc_material_edit.gd")
const Ai := preload("res://rules/identity_ai.gd")
var old_dir := ""
var alternate_hand_id := -1


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--forms27="):
			old_dir = arg.trim_prefix("--forms27=")
	if (historical() and mixed("h0") and mixed("h2") and short_supply() and failures == 0):
		print("PC_088_ZHENGPI_RULE_PASS")
		quit(0)
	else:
		if k != null: print("STOP ", JSON.stringify(decision()))
		quit(1)


func historical() -> bool:
	if not check(DirAccess.dir_exists_absolute(old_dir),"pinned old directory"): return false
	var files := DirAccess.get_files_at(old_dir)
	if not check(files.size() == 10,"legacy decisions, partial takes and old excessive counts preserved"): return false
	for file: String in files:
		var rec: Variant = JSON.parse_string(FileAccess.get_file_as_string(old_dir.path_join(file)))
		if not check(rec is Dictionary and rec.form_rules==K.NATIVE_087_CAST_RULES and REPLAY.validate_replay(rec,true).ok,
				"strict forms27 "+file):
			return false
	return true


func enter(short: bool) -> bool:
	var file := "07-short-number.json" if short else "01-mixed-number.json"
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(old_dir.path_join(file)))
	rec.form_rules = K.NATIVE_089_CAST_RULES
	k = REPLAY.start_record(rec,true)
	if not check(k!=null,"actual military8 with fixed legal deck, default 28 path"):
		return false
	for row: Dictionary in rec.commands:
		if String(row.option).begins_with("sp4_campaign_peer"):
			break # next input uses the v28 portrait receipt, not a mutated frame
		if not check(k.submit(int(row.actor),int(row.request_id),int(row.revision),row.option).ok,
				"real start command " + row.option):
			return false
	var d := decision()
	var spec: Dictionary = d.get("pc_target_draft",{})
	var old := offer("sp4_campaign_peer",-1,0)
	var picks: Array[int] = [0]
	var wire := Targets.option_id(picks)
	var ai := Ai.pick(k.view_for(1))
	if not (check(d.get("stage")=="bi_peers" and spec.get("zhengpi",false) and spec.min==1 and spec.max==1
			and 0 in spec.seats and 1 not in spec.seats and not Targets.checked_choice(spec,ai.id).is_empty(),
			"one true portrait confirmation, not replaying a partial seat selection")
			and rejects([old.id,Targets.PREFIX+"1",Targets.PREFIX+"0,0",Targets.PREFIX],wire)):
		return false
	return check(submit(wire).ok and decision().stage=="bi_number" and k.waiting_seat()==0,
			"only the specifically selected opponent chooses number")


func rejects(ids: Array, legal: String) -> bool:
	var before := k.fingerprint()
	var d := decision()
	for id: String in ids:
		if not check(not submit(id).ok,"reject "+id): return false
	return check(not k.submit((int(d.actor)+1)%8,int(d.request_id),int(d.revision),legal).ok 		and not k.submit(int(d.actor),int(d.request_id),int(d.revision)-1,legal).ok 		and before==k.fingerprint(), "stale/wrong actor and malformed choices are nonmutating")


func strict() -> bool:
	return check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(),true).ok
		and k.replay_record().form_rules==K.NATIVE_089_CAST_RULES, "forms29 inherited strict replay and zones")


func last_seq(viewer: int) -> int:
	var events: Array = k.view_for(viewer).events
	return 0 if events.is_empty() else int(events.back().seq)


func by_event(kind: String, seq: int) -> Array:
	return k.view_for(1).events.filter(func(e: Dictionary) -> bool:
		return e.seq>seq and e.kind==kind and e.get("skill","")==Bi.BI)


func mixed(back: String) -> bool:
	if not enter(false): return false
	var d := decision()
	var amount: Dictionary = d.pc_charge_amount
	if not check(amount.offers.size()==3 and amount.offers.all(func(id: String)->bool:return not id.is_empty())
			and amount.cancel=="" and k.view_for(1).decision.is_empty(),"chooser gets all three real amounts, no extra pass"):
		return false
	if not check(submit(amount.offers[2]).ok and k.waiting_seat()==1,"legal three-amount chosen by recipient"): return false
	d=decision()
	var z: Dictionary=d.pc_skill_zone
	var h0:Array=k._players[0].hand.duplicate()
	var h1:Array=k._players[1].hand.duplicate()
	var wire:=Zone.group_id(PackedStringArray([back,"c1","c2"]))
	var bad:=offer("sp4_campaign_take",1,0)
	var ai:=Ai.pick(k.view_for(1))
	if not (check(d.stage=="bi_take" and z.spell==1627 and z.target==0 and z.group=={"min":3,"max":3}
					and z.equip.weapon.id=="c1" and z.judge.front().id=="c2" and z.pass==""
					and z.hand.size()==h0.size() and z.hand.all(func(o:Dictionary)->bool:return not o.has("face"))
					and k.view_for(0).decision.is_empty()
					and not Zone.checked_group(k._pc_zone_group(1),ai.id).is_empty(),
					"one exact private mixed group, all backs opaque, valid AI batch")
			and rejects([bad.id,Zone.GROUP+"h0,c1",Zone.GROUP+"h0,c1,c2,h1",Zone.GROUP+"h0,h0,c1",
					Zone.GROUP+"h999,c1,c2",Zone.GROUP+"c0,c1,c2","pass"],wire)):
		return false
	var seq:=last_seq(1)
	var before:int=k.replay_record().commands.size()
	if not check(submit(wire).ok and k.replay_record().commands.size()==before+1
			and k._players[1].hand.size()==h1.size()+3 and k._players[0].hand.size()==h0.size()-1
			and 1 in k._players[1].hand and 2 in k._players[1].hand
			and k._players[0].weapon<0 and k.view_for(0).players[0].judgment.is_empty(),
			"exact confirmation makes one receipt and all three live movements"):
		return false
	var moves:=by_event("skill_taken",seq)
	var secret:=moves.filter(func(e:Dictionary)->bool:return e.zone=="hand")
	var missing:Array=h0.filter(func(id:int)->bool:return id not in k._players[0].hand)
	if not check(moves.size()==3 and secret.size()==1 and not secret.front().has("shown") and missing.size()==1,
			"only previously public cards are identified in the shared motion events"): return false
	if alternate_hand_id<0: alternate_hand_id=int(missing.front())
	elif not check(int(missing.front())==alternate_hand_id,"different anonymous back position carries no physical information"):
		return false
	d=decision()
	var g:Dictionary=d.pc_material_edit
	var gifts:Array[int]=[4,5,6]
	var gift:=Materials.option_id(gifts,-1)
	if not (check(d.stage=="bi_give" and g.min==3 and g.max==3 and g.targets.is_empty()
			and not g.can_cancel and not Materials.checked_choice(g,Ai.pick(k.view_for(1)).id).is_empty(),
			"return exact count 3; no extra target/pass and AI can submit")
			and rejects([offer("sp4_campaign_card",4).id,Materials.PREFIX+"-1:4,5",Materials.PREFIX+"-1:4,4,5",
				Materials.PREFIX+"0:4,5,6",Materials.PREFIX+"-1:4,5,135"],gift)):
		return false
	seq=last_seq(1)
	before=k.replay_record().commands.size()
	if not check(submit(gift).ok and k.replay_record().commands.size()==before+1 			and gifts.all(func(id:int)->bool:return id in k._players[0].hand),
			"one final return transfers all three requested cards"):
		return false
	var given:=by_event("skill_given",seq)
	return check(given.size()==1 and given.front().amount==3 and k.view_for(1).players[1].zhengpi_limit==2,
		"one real give batch, accepting three raises future peer limit") and strict()


func short_supply() -> bool:
	if not enter(true): return false
	var d:=decision()
	var amount:Dictionary=d.pc_charge_amount
	if not (check(amount.offers.size()==3 and not amount.offers[0].is_empty() and amount.offers[1]=="" 					and amount.offers[2]=="" and d.options.size()==1 and k._players[0].weapon==33
					and k._players[0].hand.is_empty(),"only one actually available, original second/third options are not offered")
			and rejects(["sp4_campaign_number:-1:-1:sp4_zhengpi:sp4_zhengpi:3"],amount.offers[0])
			and check(submit(amount.offers[0]).ok,"one-stock quantity valid")):
		return false
	d=decision()
	var z:Dictionary=d.pc_skill_zone
	if not (check(z.group=={"min":1,"max":1} and z.hand.is_empty() and z.equip.weapon.id=="c33"
					and z.judge.is_empty() and z.pass=="","even a single card still requires exact confirmation")
			and check(submit(Zone.GROUP+"c33").ok,"take one physical weapon")):
		return false
	d=decision()
	var g:Dictionary=d.pc_material_edit
	var returned:Array[int]=[33]
	return check(g.min==1 and g.max==1 and submit(Materials.option_id(returned,-1)).ok
					and 33 in k._players[0].hand,"one real take/return quantity with strict zones") and strict()
