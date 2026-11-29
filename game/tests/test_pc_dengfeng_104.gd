extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Natural seat 7 equips actual printed cards, then seat 0's preparation
## triggers 登锋. No forced frames, rule state mutation or scene dependence.
const Flow := preload("res://rules/pc_native_mougong_movement_rules.gd")
const Zone := preload("res://content/pc_skill_zone.gd")
const AI := preload("res://rules/identity_ai.gd")
const FORMS38 := "native-military-forms-38"
const FORMS39 := "native-military-forms-39"
const EQUIP_STAGE := "deng_equip"
const PEER := 7
var proof_dir := ""


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--legacy-dir="): proof_dir = arg.trim_prefix("--legacy-dir=")
	var writing := "--write-legacy" in args
	var okay := check("--isolated-prefs" in args and proof_dir.is_absolute_path(), "isolated profile and absolute replay directory supplied")
	if okay and writing:
		okay = write_legacy()
	elif okay:
		okay = validate_history() and rule_batch() and rule_one() and rule_trace_edges()
	print("PC_DENGFENG_104_%s_%s" % ["BASELINE" if writing else "RULES",
		"PASS" if okay and failures == 0 else "FAIL"])
	quit(int(not okay or failures > 0))


func natural(mode: String, quantity: int, form: String) -> bool:
	k = K.new()
	k._military_form_revision = form
	var heroes := [814,4,5,7,8,9,10,3].map(func(n: int) -> String: return H.key(n))
	var roles := M.roles(M.EIGHT)
	roles[PEER] = "zhu"
	roles[0] = "nei"
	var deck: Array = []
	var stock := {0:"zhuge", 1:"baiyin", 2:"chitu", 70:"sha"}
	for n: int in 120:
		deck.append(["heart", n % 13+1, stock.get(n,"tao")])
	if not check(k.start_military_hero_batch(81,heroes[0],M.EIGHT,{"roles":roles,"heroes":heroes,
			"deck":deck,"hp":[7,7,7,7,7,7,7,4]},H.REVISION_B5_V1),"seed81 army8 version "+form) or not reach(PEER,"play"):
		return false
	for id: int in quantity:
		if not play("use",id,PEER): return false
	if not (play("end") and reach(0,Flow.ASK,"deng_peer") and play("choose_peer",-1,PEER)
			and check(decision().stage=="deng_mode","real preparation asks the affected target's mode")):
		return false
	for o: Dictionary in decision().options:
		if o.action=="deng_mode" and o.effective==mode:
			return check(submit(o.id).ok,"chosen mode "+mode)
	return check(false,"missing mode "+mode)


func _cards_returned(ids: Array[int], quantity: int, both: bool) -> bool:
	var peer: Dictionary = k._players[PEER]
	var slots := ["weapon","armor","offensive_mount"]
	var expected_hp := 5 if 1 in ids else 4
	if not check(int(peer.hp)==expected_hp and int(k._players[0].hp)==4-int(both)
			and (70 in k._players[0].hand)==both and k.audit_zones().is_empty()
			and decision().get("stage")!=EQUIP_STAGE,"gain Sha/back-water HP and Baiyin trigger occur once, then picker closes"):
		return false
	for i: int in quantity:
		var moved := i in ids
		if not check((int(peer[slots[i]])==-1 if moved else int(peer[slots[i]])==i) and (i in peer.hand)==moved
				and i not in k._players[0].hand and i not in k._discard,
				"equipment %d is retained or transferred exclusively to its original owner" % i):
			return false
	return true


func strict(expected: String) -> bool:
	var tape: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape is Dictionary and tape.get("form_rules")==expected and k.audit_zones().is_empty()
		and REPLAY.validate_replay(tape,true).ok,"strict replay " + expected)


func write_legacy() -> bool:
	for which: String in ["equip-one","both-two","empty-both"]:
		var equip_count := 0 if which=="empty-both" else 3
		var chosen: Array[int] = []
		if which != "empty-both": chosen.append(0)
		if which == "both-two": chosen.append(1)
		var both := which!="equip-one"
		if not natural("both" if both else "equip",equip_count,FORMS38): return false
		if equip_count > 0:
			if not check(decision().get("stage")==EQUIP_STAGE and not decision().has("pc_skill_zone"),
					"legacy equipment request does not show purpose-built picker"): return false
			for id: int in chosen:
				if not play("select",id): return false
			if not play("commit"): return false
		if not _cards_returned(chosen,equip_count,both) or not strict(FORMS38): return false
		var file := FileAccess.open(proof_dir.path_join("legacy-%s-forms38.json" % which),FileAccess.WRITE)
		if not check(file!=null,"store immutable old tape"): return false
		var tape: Dictionary = k.replay_record()
		file.store_string(JSON.stringify(tape,"  "))
		file.close()
		print("PC_DENGFENG_104_BASELINE case=",which," actions=",tape.commands.size()," returned=",chosen)
	return true


func validate_history() -> bool:
	for which: String in ["equip-one","both-two","empty-both"]:
		var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(proof_dir.path_join("legacy-%s-forms38.json" % which)))
		if not check(row is Dictionary and row.get("form_rules")==FORMS38
				and REPLAY.validate_replay(row,true).ok,"strict main pre-change replay: "+which): return false
	return true


func group() -> Dictionary:
	var d := decision()
	if d.get("kind") != Flow.ASK or d.get("stage") != EQUIP_STAGE: return {}
	return Flow.deng_equip_spec(k,k._frames.back(),d)


func rule_batch() -> bool:
	if not natural("both",3,FORMS39): return false
	var d := decision()
	var spec := group()
	if not check(spec.get("spell")==1346 and spec.flags==Zone.EQUIP and spec.min==1 and spec.max==2
			and spec.offered.keys()==["c0","c1","c2"] and k.view_for(PEER).decision.is_empty()
			and d.options.all(func(op: Dictionary) -> bool: return op.target==PEER and op.action.begins_with("remove_")),
			"only exact public equipment IDs enter the mandatory bounded group"): return false
	var before := k.fingerprint()
	var seq: int = k.replay_record().commands.size()
	var bad: Array[String] = [Zone.GROUP, Zone.GROUP+"h0", Zone.GROUP+"c0,c0", Zone.GROUP+"c0,c1,c2",
		Zone.GROUP+"c4", Zone.GROUP+"c-1", "pass:-1:-1::", "commit:-1:-1:mou_dengfeng:mou_dengfeng",
		"select:0:-1:mou_dengfeng:mou_dengfeng", String(d.options[0].id)]
	for id: String in bad:
		if not check(not submit(id).ok and k.fingerprint()==before and k.replay_record().commands.size()==seq,
				"reject malformed, over-cap, hidden or single-stage receipt: "+id): return false
	var valid := Zone.GROUP + "c0,c1"
	if not check(not k.submit(PEER,d.request_id,d.revision,valid).ok
			and not k.submit(0,int(d.request_id)-1,d.revision,valid).ok and k.fingerprint()==before,
			"another seat or stale request cannot alter equipment"): return false
	if not check(submit(valid).ok and k.replay_record().commands.size()==seq+1
			and k.replay_record().commands.back().option==valid,"one receipt commits the full two-equipment batch"):
		return false
	return _cards_returned([0,1],3,true) and strict(FORMS39)


func rule_one() -> bool:
	if not natural("equip",1,FORMS39): return false
	var spec := group()
	if not check(spec.get("max")==2 and spec.offered.size()==1
			and not Zone.checked_group(spec,Zone.GROUP+"c0").is_empty(),
			"room cap two, but one actual slot is selectable and sufficient"): return false
	var ai := AI.pick(k.view_for(0))
	if not check(ai.get("id") == Zone.GROUP + "c0" and submit(ai.id).ok,
			"AI publishes the same complete legal group as a single valid selection"): return false
	return _cards_returned([0],1,false) and strict(FORMS39)


func rule_trace_edges() -> bool:
	if not natural("both",0,FORMS39) or not check(group().is_empty(),"no equipped cards, no impossible selector"):
		return false
	if not _cards_returned([],0,true) or not strict(FORMS39): return false
	if not natural("sha",3,FORMS39): return false
	return check(group().is_empty() and k._players[PEER].weapon==0 and k._players[PEER].armor==1
		and k._players[PEER].offensive_mount==2 and 70 in k._players[0].hand and k._players[0].hp==4,
		"separate Sha branch does not touch equipment or lose HP") and strict(FORMS39)
