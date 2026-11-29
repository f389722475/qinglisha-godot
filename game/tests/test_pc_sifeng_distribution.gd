extends SceneTree
## Real local military-8 decisions; no test code writes to simulation zones.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const M := preload("res://content/pc_military_identity.gd")
const Legacy := preload("res://rules/replay_codec.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Cao := preload("res://rules/pc_native_shi_caozhen_rules.gd")
const TargetDraft := preload("res://content/pc_target_draft.gd")
const Distribution := preload("res://content/pc_sifeng_distribution.gd")

var k: K
var errors := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> bool:
	if ok: print("PASS ",message)
	else:
		errors += 1
		push_error("PC_082_SIFENG " + message)
	return ok


func decision() -> Dictionary:
	var waiting := k.waiting_seat()
	return {} if waiting < 0 else k.view_for(waiting).decision


func offer(action: String, card := -1, seat := -1) -> Dictionary:
	for op: Dictionary in decision().get("options",[]):
		if op.action==action and (card<0 or op.card==card) and (seat<0 or op.target==seat): return op
	return {}


func submit(option: String) -> Dictionary:
	var d := decision()
	return k.submit(int(d.actor),int(d.request_id),int(d.revision),option)


func choose(action: String, card := -1, seat := -1) -> bool:
	var o := offer(action,card,seat)
	return check(not o.is_empty() and submit(o.id).ok,"legal "+action+" "+str(card)+"→"+str(seat))


func reach(seat: int, kind: String, stage := "") -> bool:
	for _step in 160:
		var d := decision()
		if d.get("actor") == seat and d.get("kind") == kind and (stage.is_empty() or d.get("stage") == stage): return true
		var action := offer("end")
		if action.is_empty(): action = offer("pass")
		if action.is_empty():
			var discards: Array = d.get("options",[]).filter(func(o: Dictionary) -> bool: return o.action=="discard")
			if discards.is_empty(): break
			discards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.card)>int(b.card))
			action = discards.front()
		if not submit(action.id).ok: break
	return check(false,"unreachable kind %s/%s via %s" % [kind,stage,decision()])


func start() -> bool:
	var heroes := [913,9,10,14,19,25,26,28].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 150:
		deck.append(["spade" if id==36 else "heart",id%13+1,"sha" if id==4 else "shan"])
	k = K.new()
	return check(k.start_military_hero_batch(81,heroes[0],M.EIGHT,
		{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck},H.REVISION_B5_V1),"natural military-8 seed81") and reach(0,Cao.ASK,"si_offer")


func stored(seat: int, view: int) -> Dictionary:
	return k.view_for(view).players[seat].get("general_piles",{}).get(Cao._key(0),{})


func verify_history() -> void:
	var captured := {
		"01-before-offer": "e9973e876f087e7f81570cbe5a90fc64eda6f3aa54ebfe1684561ece13a15fbd",
		"02-after-first-assignment": "ac19f27a54552c81916302947b4a564a1e039f32a8054b7b53c636cc04a3f803",
		"03-before-take": "3789ae252681cbfa4981a7eeee92d294547013a0b6eccce0b292e77687321ba0",
	}
	for arg: String in OS.get_cmdline_user_args():
		if not (arg.begins_with("--forms21=") or arg.begins_with("--forms22=")): continue
		var expected := "native-military-forms-"+arg.substr(7,2)
		var dir := arg.get_slice("=",1)
		for row: String in captured:
			var path := dir.path_join(row+".json")
			var rec: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if check(rec is Dictionary and rec.form_rules==expected and rec.hash==captured[row],"pre-change "+expected+" "+row):
				check(Legacy.validate_replay(rec,true).ok,"strict old replay reproduces hash for "+row)


func rules() -> bool:
	verify_history()
	if not start(): return false
	var d := decision()
	if not check(d.has("pc_target_draft") and not d.has("materials") and not d.has("pc_sifeng_distribution"),"phase 1 avatar draft before drawing any private cards"): return false
	var before := k.fingerprint()
	var prior_draw: Array = k._deck.duplicate()
	for forged in ["","0","1,1","1,2,3,4","8","01"]:
		check(not submit(TargetDraft.PREFIX+forged).ok and k.fingerprint()==before and k._deck==prior_draw,
			"ineligible avatar draft cannot draw the top cards "+forged)
	check(not submit("invoke:-1:-1:shi_sifeng:shi_sifeng").ok,"new version doesn't accept the legacy invoke shortcut")
	var count: int = k.replay_record().commands.size()
	if not check(submit(TargetDraft.CANCEL).ok and k.replay_record().commands.size()==count+1
		and stored(1,0).is_empty() and k.view_for(0).events.all(func(e: Dictionary) -> bool: return e.get("skill","")!=Cao.SI)
		and not decision().has("pc_sifeng_distribution") and k._ordering.is_empty(),"initial cancellation doesn't reserve, place or announce"):
		return false

	if not start(): return false
	var seats: Array[int] = [2,1,3]
	var source := decision()
	if not (check(submit(TargetDraft.option_id(seats)).ok,"first confirmation locks exactly the 2,1,3 seat order") and reach(0,Cao.ASK,"si_assign")):
		return false
	d = decision()
	var spec: Dictionary = d.get("pc_sifeng_distribution",{})
	if not check(spec.get("seats")==seats and spec.pool==[34,35,36] and spec.faces.size()==3
		and d.options.size()==1 and d.options[0].id==Distribution.fallback(spec)
		and d.request_id!=source.request_id and d.revision!=source.revision
		and k.view_for(1).decision.is_empty() and k.view_for(2).decision.is_empty()
		and k.audit_zones().is_empty() and stored(1,0).is_empty() and stored(1,1).is_empty(),
		"private second request fixes the three real IDs and doesn't announce any pile while drafting"):
		return false
	var result := Distribution.option_id(seats,[[35],[36,34],[]])
	before=k.fingerprint()
	count=k.replay_record().commands.size()
	for forged: String in [TargetDraft.CANCEL,TargetDraft.option_id(seats),"assign_card:36:1:shi_sifeng:shi_sifeng",
		"pc_sifeng_distribute:1=36,34;2=35;3=","pc_sifeng_distribute:2=35;1=36,34;4=",
		"pc_sifeng_distribute:2=35;1=36,36;3=","pc_sifeng_distribute:2=35;1=36;3="]:
		check(not submit(forged).ok and k.fingerprint()==before and decision().request_id==d.request_id,
			"no cross-stage/corrupt receipt "+forged)
	check(not k.submit(0,source.request_id,source.revision,result).ok and not k.submit(1,d.request_id,d.revision,result).ok,
		"stale/foreign commits rejected")
	if not check(submit(result).ok and k.replay_record().commands.size()==count+1 and k.replay_record().commands.back().option==result
		and k._ordering.is_empty() and k.audit_zones().is_empty() and not decision().has("pc_sifeng_distribution"),
		"one complete receipt moves all three and leaves no residual draft"):
		return false
	check(Cao._queue(k,2,0)==[35] and Cao._queue(k,1,0)==[36,34] and Cao._queue(k,3,0).is_empty(),
		"per-recipient order preserves FIFO and empty lane stays absent")
	check(stored(1,1).count==2 and not stored(1,1).has("faces") and not stored(1,7).has("faces")
		and stored(1,0).faces.map(func(face: Dictionary) -> int: return int(face.id))==[36,34],
		"observer/holder get counts but only Cao Zhen gets full ordered faces")
	var announced: Array = k.view_for(1).events.filter(func(e:Dictionary)->bool:return e.kind=="general_store" and e.skill==Cao.SI)
	check(announced.size()==2 and announced.all(func(e:Dictionary)->bool:return not e.has("shown") and not e.has("ids")),
		"one public anonymous count per nonempty seat, no physical ID leaks")
	if not (reach(1,"play") and choose("use",4,0) and reach(1,Cao.ASK,"si_discard")): return false
	check(Cao._queue(k,1,0)==[34] and 36 in k._discard,"real red Sha consumes reordered black 36 before 34")
	if not (choose("discard",5) and reach(0,Cao.ASK,"si_finish")): return false
	check(choose("take_pile") and 34 in k._players[0].hand and Cao._queue(k,1,0).is_empty(),"already-supported tail effect: clear/receive physical 34")
	if not reach(0,Cao.ASK,"si_finish"): return false
	var hp: int = k._players[2].hp
	check(choose("burn_pile") and 35 in k._discard and k._players[2].hp==hp-1 and stored(2,0).is_empty()
		and k.audit_zones().is_empty(),"other seat's remaining 35 can be removed for one actual damage")
	return check(Legacy.validate_replay(k.replay_record(),true).ok,"new atomic command replays zones, marks and resolution")



func bot_path() -> bool:
	if not start(): return false
	var first := Ai.pick(k.view_for(0))
	if not check(first.get("action")==Cao.SI_TARGET and submit(first.id).ok and reach(0,Cao.ASK,"si_assign"),
		"existing local bot picks a real offered portrait in the new version"): return false
	var seat := int(first.target)
	var second := Ai.pick(k.view_for(0))
	var spec: Dictionary = decision().pc_sifeng_distribution
	return check(spec.seats==[seat] and second.id==Distribution.fallback(spec) and submit(second.id).ok
		and Cao._queue(k,seat,0)==[34,35,36] and k.audit_zones().is_empty(),
		"existing AI/room fallback remains one valid batch and uses display-independent order")


func _run() -> void:
	var ok := rules() and bot_path()
	if ok and not errors: print("PC_082_SIFENG_RULE_PASS")
	quit(0 if ok and not errors else 1)
