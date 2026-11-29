extends SceneTree
## Military-eight only; all damage, reactions and costs use published commands.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const M := preload("res://content/pc_military_identity.gd")
const F := preload("res://rules/pc_native_star_frontiers.gd")
const Divine := preload("res://rules/pc_native_divine_rules.gd")
const R := preload("res://rules/replay_codec.gd")
const Session := preload("res://application/match_session.gd")
const Draft := preload("res://content/pc_target_draft.gd")
const InputModel := preload("res://presentation/original_pc/table/native_skill_input.gd")
const AI := preload("res://rules/identity_ai.gd")

var k: K
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> bool:
	if ok:print("PASS ",message)
	else:
		failures+=1
		push_error("PC_HUIYAO_108: "+message)
	return ok

func decision() -> Dictionary:
	var seat:=k.waiting_seat()
	return k.view_for(seat).decision if seat>=0 else {}

func offer(action: String, card := -1, target := -1) -> Dictionary:
	for op: Dictionary in decision().get("options",[]):
		if op.action==action and (card<0 or card==op.card) and (target<0 or target==op.target):return op
	return {}

func submit(id: String) -> Dictionary:
	var d:=decision()
	return k.submit(int(d.actor),int(d.request_id),int(d.revision),id)

func play(action: String, card := -1, target := -1) -> bool:
	var op:=offer(action,card,target)
	return check(not op.is_empty() and submit(op.id).ok,"legal %s / %d / %d" % [action,card,target])

func reach(seat: int, kind: String, stage := "", effect := "") -> bool:
	for _step in 130:
		var d:=decision()
		if d.get("actor")==seat and d.get("kind")==kind and (stage.is_empty() or d.get("stage")==stage) and (effect.is_empty() or d.get("effect")==effect):
			return true
		var op:=offer("end")
		if op.is_empty():op=offer("pass")
		if op.is_empty():op=offer("discard")
		if op.is_empty() or not submit(op.id).ok:break
	return check(false,"reach %s %s/%s %s; got %s" % [seat,kind,stage,effect,decision().get("kind","none")])

func start(case_name := "normal", legacy := false) -> bool:
	k=K.new()
	if legacy:k._military_form_revision=K.NATIVE_107_CAST_RULES
	var ids: Array[int]=[760,3,5,7,8,9,10,26]
	var roles:=M.roles(M.EIGHT)
	if case_name=="fatal":
		roles[0]="zhong";roles[1]="zhu"
	if case_name=="fog":
		ids[7]=204
		roles[0]="nei";roles[7]="zhu"
	var heroes:=ids.map(func(id: int)->String:return H.key(id))
	var deck: Array=[]
	for i in 120:
		deck.append(["spade",i%13+1,"sha" if case_name=="fatal" and i in [0,1] else "shan"])
	if not check(k.start_military_hero_batch(108760,heroes[0],M.EIGHT,
		{"roles":roles,"heroes":heroes,"deck":deck},H.REVISION_B5_V1),"start 星周不疑 real military-eight: "+case_name):
		return false
	if case_name=="fatal":
		if not (reach(1,"play") and play("use",0,0) and reach(0,"dodge") and play("pass")
			and reach(1,"play") and play("use",1,0) and reach(0,"dodge") and play("pass")):
			return false
		if not check(k._players[0].hp==1,"two real 张飞 Sha hits take 星周不疑 to 1 HP"):return false
	if case_name=="fog":
		if not (reach(7,"play") and play("end") and reach(7,Divine.ASK,"weather_peer",Divine.FOG)
			and play("choose_peer",-1,0) and reach(7,Divine.ASK,"weather_star",Divine.FOG)
			and play("select") and reach(7,Divine.ASK,"weather_peer",Divine.FOG) and play("commit")):
			return false
		if not check(k._players[0].get("b36_weather",{}).get(Divine.FOG,[])==[7],"real 七星 payment applies 大雾 to seat 0"):return false
	return reach(0,"play")

func hui_events() -> Array:
	return k.view_for(0).events.filter(func(e: Dictionary)->bool:return e.kind=="damage" and e.get("card")==F.HUI)

func strict(rev: String) -> bool:
	var tape: Variant=JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape.form_rules==rev and R.validate_replay(tape,true).ok and k.audit_zones().is_empty(),
		"strict "+rev+" replay and all physical card zones")

func baseline(path: String) -> bool:
	if not (start("normal",true) and play(F.PLAY) and reach(0,F.ASK,"phantom_source")
		and play("b11_hui_from",-1,1) and reach(0,F.ASK,"phantom_target") and play("b11_hui_to",-1,0)
		and check(hui_events().size()==2,"main forms42 issues two distinct ordered follow-up receipts")
		and strict("native-military-forms-42")):
		return false
	if not path.is_absolute_path() or FileAccess.file_exists(path):return false
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:return false
	file.store_string(JSON.stringify(k.replay_record(),"  "))
	file.close()
	return true

func modern(cancelled: bool) -> bool:
	if not start():return false
	var hp: Array=k._players.map(func(p: Dictionary)->int:return p.hp)
	var c: int=k.replay_record().commands.size()
	var d:=decision()
	var op:=offer(F.PLAY)
	if not check(not op.is_empty() and op.skill==F.HUI,"live ordinary play offers 慧夭"):return false
	var host:=Session.new()
	root.add_child(host)
	host._begin_live(k,M.EIGHT)
	host._timer.stop()
	var paid:=host.local_choice(d.request_id,d.revision,op.id)
	host._timer.stop()
	host.stop()
	host.queue_free()
	var actual:=hui_events()
	var follow:=decision()
	var spec: Dictionary=follow.get("pc_target_draft",{})
	if not check(paid and actual.size()==1 and int(actual[0].actor)==-1 and int(actual[0].target)==0 and actual[0].amount==1
		and not actual[0].get("virtual_damage",false) and k._players[0].hp==int(hp[0])-1
		and follow.get("stage")=="phantom_pair" and spec.get("min")==2 and spec.get("max")==2
		and spec.get("seats")==[0,1,2,3,4,5,6,7] and spec.get("first_seats")==[1,2,3,4,5,6,7]
		and spec.get("can_cancel",false) and k.view_for(1).decision.is_empty() and k.replay_record().commands.size()==c+1,
		"real MatchSession first applies 1 actual sourceless damage, then opens one private ordered pair request"):
		return false
	var input:=InputModel.new()
	input.arm_target_draft(follow)
	var expected: Array[int]=[1,0]
	if not check(not input.can_target(0),"owner is not eligible as first/source seat"):return false
	input.toggle_target(1)
	if not check(input.selected().is_empty() and input.can_target(0),"one selection cannot confirm; owner eligible as second/victim seat"):return false
	input.toggle_target(0)
	if not check(input.selected().get("id")==Draft.option_id(expected),"existing draft preserves source/victim tap order"):
		return false
	input.toggle_target(0)
	input.toggle_target(1)
	input.toggle_target(7)
	input.toggle_target(2)
	if not check(input.picked_seats==[7,2] and k.replay_record().commands.size()==c+1 and hui_events().size()==1,
		"both seats can be changed locally without paying again or producing a receipt"):
		return false
	if cancelled:
		return (check(submit(Draft.CANCEL).ok and k._players[0].hp==int(hp[0])-1 and k.replay_record().commands.size()==c+2
			and hui_events().size()==1 and decision().get("kind")=="play" and offer(F.PLAY).is_empty(),
			"native post-damage cancel drops the virtual event, never refunds actual damage or skill use") and strict("native-military-forms-43"))
	var broken: Array[String]=[Draft.option_id([0,1]),Draft.option_id([1,1]),Draft.option_id([1]),Draft.option_id([1,8]),Draft.option_id([1,0,7])]
	if not check(broken.all(func(id: String)->bool:return submit(id).get("reason")=="not_offered")
		and not k.submit(1,follow.request_id,follow.revision,Draft.option_id(expected)).ok
		and k.replay_record().commands.size()==c+1 and decision().request_id==follow.request_id,
		"self-source, duplicate, incomplete, invalid seat, third seat and another submitter never pass authority"):
		return false
	var ai:=AI.pick(k.view_for(0))
	if not check(not Draft.checked_choice(spec,ai.get("id","")).is_empty(),"AI selects an already legal ordered pair"):return false
	if not check(submit(Draft.option_id(expected)).ok and k.replay_record().commands.size()==c+2,
		"exact one confirming receipt applies the chosen ordered pair"):return false
	var final:=hui_events()
	return (check(final.size()==2 and final[1].actor==1 and final[1].target==0 and final[1].amount==1
		and final[1].get("virtual_damage",false) and final[1].hp_loss==0 and k._players[0].hp==int(hp[0])-1
		and offer(F.PLAY).is_empty(),"second event is attributed virtual damage only: no HP debit or second activation")
		and strict("native-military-forms-43"))

func stopped(case_name: String) -> bool:
	if not start(case_name):return false
	var hp: int=k._players[0].hp
	if not play(F.PLAY):return false
	if case_name=="fatal":
		for _i in 16:
			if decision().get("kind")!="rescue":break
			if not play("pass"):return false
	var events: Array=k.view_for(0).events
	if case_name=="fog":
		return (check(k._players[0].hp==hp and hui_events().is_empty() and decision().get("kind")=="play"
			and events.any(func(e: Dictionary)->bool:return e.kind=="damage_prevented" and e.get("skill")==Divine.FOG and e.get("card")==F.HUI),
			"naturally applied 大雾 prevents real first damage, so no pair/virtual event opens") and strict("native-military-forms-43"))
	return (check(not k._players[0].alive and hui_events().size()==1 and decision().get("effect")!=F.HUI
		and events.any(func(e: Dictionary)->bool:return e.kind=="death" and e.actor==0),
		"unrescued death from first damage never opens the paid owner’s follow-up") and strict("native-military-forms-43"))

func _run() -> void:
	var record_legacy:=""
	var verify_legacy:=""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="):record_legacy=arg.trim_prefix("--record-legacy=")
		if arg.begins_with("--verify-legacy="):verify_legacy=arg.trim_prefix("--verify-legacy=")
	var ok:=false
	if not record_legacy.is_empty():ok=baseline(record_legacy)
	else:
		var result:=modern(false)
		var cancelled:=modern(true)
		var fog:=stopped("fog")
		var fatal:=stopped("fatal")
		ok=result and cancelled and fog and fatal
		if not verify_legacy.is_empty():
			var old: Variant=JSON.parse_string(FileAccess.get_file_as_string(verify_legacy))
			ok=check(old is Dictionary and old.form_rules=="native-military-forms-42" and R.validate_replay(old,true).ok,
				"independently captured main forms42 remains strict") and ok
	print("PC_HUIYAO_108_"+("LEGACY_" if not record_legacy.is_empty() else "RULES_")+("PASS" if ok and failures==0 else "FAIL"))
	quit(int(not ok or failures>0))
