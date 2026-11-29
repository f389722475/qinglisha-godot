extends SceneTree
## Forms43 reward declaration from real army-eight cooperative draw progress.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const M := preload("res://content/pc_military_identity.gd")
const Rules := preload("res://rules/pc_native_mougong_cooperation_rules.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Session := preload("res://application/match_session.gd")
const Draft := preload("res://content/pc_target_draft.gd")
const NativeInput := preload("res://presentation/original_pc/table/native_skill_input.gd")
const AI := preload("res://rules/identity_ai.gd")

var k: K
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> bool:
	if ok: print("PASS ",label)
	else:
		failures+=1
		push_error("PC_XIEJI_108: "+label)
	return ok

func decision() -> Dictionary:
	var seat:=k.waiting_seat()
	return k.view_for(seat).decision if seat>=0 else {}

func offer(action: String, id := -1, target := -1) -> Dictionary:
	for o: Dictionary in decision().get("options",[]):
		if o.action==action and (id<0 or id==o.card) and (target<0 or target==o.target):return o
	return {}

func submit(id: String) -> Dictionary:
	var d:=decision()
	return k.submit(int(d.actor),int(d.request_id),int(d.revision),id)

func play(action: String, id := -1, target := -1) -> bool:
	var o:=offer(action,id,target)
	return check(not o.is_empty() and submit(o.id).ok,"legal %s / %d / %d" % [action,id,target])

func reach(seat: int, kind: String, stage := "") -> bool:
	for _step in 120:
		var d:=decision()
		if d.get("actor")==seat and d.get("kind")==kind and (stage.is_empty() or d.get("stage")==stage):return true
		var o:=offer("end")
		if o.is_empty():o=offer("pass")
		if o.is_empty():o=offer("discard")
		if o.is_empty() or not submit(o.id).ok:break
	return check(false,"reach %d %s/%s, got %s" % [seat,kind,stage,decision().get("kind","none")])

func open_case(legacy := false, enough := true) -> bool:
	k=K.new()
	if legacy:k._military_form_revision=K.NATIVE_107_CAST_RULES
	var heroes: Array=[710,6,7,9,10,14,19,26].map(func(id: int)->String:return H.key(id))
	var deck: Array=[]
	for i in 120:
		deck.append(["heart",i%13+1,{0:"wuzhong",1:"wuzhong",2:"chitu"}.get(i,"shan")])
	if not (check(k.start_military_hero_batch(108710,heroes[0],M.EIGHT,
		{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck},H.REVISION_B5_V1),"start 谋张飞 real military-eight")
		and reach(0,Rules.ASK,"coop_peer") and play("choose_peer",-1,1) and reach(0,Rules.ASK,"coop_mode")):
		return false
	var draw: Dictionary={}
	for o: Dictionary in decision().options:
		if o.action=="coop_mode" and o.effective=="draw":draw=o;break
	if not (check(not draw.is_empty() and submit(draw.id).ok,"choose printed 并进 condition")
		and reach(0,"play") and play("use",2,0) and play("use",0,0) and reach(0,"play")):
		return false
	if enough and not (play("use",1,0) and reach(0,"play")):return false
	if not (play("end") and reach(1,"play") and play("end")):return false
	if not enough:return reach(2,"play")
	return reach(0,Rules.ASK,"xie_targets" if legacy else "xie_draft")

func observed(after: int, kind: String, card := "") -> Array:
	return k.view_for(0).events.filter(func(e: Dictionary)->bool:
		return int(e.seq)>after and e.kind==kind and (card.is_empty() or e.get("card")==card))

func strict(rev: String) -> bool:
	var row: Variant=JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(row.form_rules==rev and Replay.validate_replay(row,true).ok and k.audit_zones().is_empty(),
		"strict "+rev+" replay and all physical card zones")

func baseline(path: String) -> bool:
	if not (open_case(true) and play("choose_peer",-1,7) and play("choose_peer",-1,1) and play("commit")
		and reach(1,"dodge") and play("respond") and reach(7,"dodge") and play("respond")
		and strict("native-military-forms-42")):
		return false
	if not path.is_absolute_path() or FileAccess.file_exists(path):return false
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:return false
	file.store_string(JSON.stringify(k.replay_record(),"  "))
	file.close()
	return true

func modern(cancel: bool) -> bool:
	if not open_case():return false
	var d:=decision()
	var spec: Dictionary=d.get("pc_target_draft",{})
	var n: int=k.replay_record().commands.size()
	var hp: Array=k._players.map(func(p: Dictionary)->int:return p.hp)
	var hand: Array=k._players[0].hand.duplicate()
	var before: int=k.view_for(0).events.back().seq
	var coop:=observed(-1,"cooperation_finished")
	var groups: Array=d.options.filter(func(o: Dictionary)->bool:return o.action=="b27_xie_group")
	if not check(spec.get("min")==1 and spec.get("max")==3 and spec.get("seats")==[1,2,6,7]
		and groups.size()==14 and coop.any(func(e: Dictionary)->bool:return e.skill==Rules.XIE and e.success and e.target==1)
		and k._equipment(0,"offensive_mount")=="chitu" and k.view_for(1).decision.is_empty(),
		"natural two 无中 plus two draw phases complete 并进; 赤兔 gives four legal seats and excludes distant seats"):
		print("XIEJI_FIXTURE spec=",spec," groups=",groups.size()," coop=",coop," horse=",k._equipment(0,"offensive_mount")," spectator=",k.view_for(1).decision)
		return false
	var ai:=AI.pick(k.view_for(0))
	if not check(not Draft.checked_choice(spec,ai.get("id","")).is_empty(),"AI picks an offered legal complete set"):
		return false
	var ui:=NativeInput.new()
	ui.arm_target_draft(d)
	ui.toggle_target(7)
	ui.toggle_target(6)
	ui.toggle_target(6)
	ui.toggle_target(2)
	ui.toggle_target(1)
	ui.toggle_target(6)
	var chosen: Array[int]=[7,2,1]
	if not check(ui.picked_seats==chosen and ui.selected().get("id")==Draft.option_id(chosen)
		and k.replay_record().commands.size()==n and observed(before,"use","sha").is_empty(),
		"native input reselects locally, caps at three, and emits neither interim receipts nor Sha"):
		return false
	var forged: Array[String]=[Draft.option_id([1,2,6,7]),Draft.option_id([1,1]),Draft.option_id([4]),Draft.option_id([0]),Draft.option_id([])]
	if not check(forged.all(func(id: String)->bool:return submit(id).get("reason")=="not_offered")
		and not k.submit(1,d.request_id,d.revision,Draft.option_id(chosen)).ok
		and k.replay_record().commands.size()==n,"over-cap, duplicate, unreachable, self, empty and another submitter rejected"):
		return false
	var host:=Session.new()
	root.add_child(host)
	host._begin_live(k,M.EIGHT)
	host._timer.stop()
	var used:=host.local_choice(d.request_id,d.revision,Draft.CANCEL if cancel else ui.selected().id)
	host._timer.stop()
	host.stop()
	host.queue_free()
	if not check(used and k.replay_record().commands.size()==n+1,"actual MatchSession records only one final action"):
		return false
	if cancel:
		return check(observed(before,"use","sha").is_empty() and k._players[0].hand==hand
			and k._players.map(func(p: Dictionary)->int:return p.hp)==hp,"cancelled draft never attacks, damages or draws") and strict("native-military-forms-43")
	if not (reach(1,"dodge") and play("pass") and reach(2,"dodge") and play("respond") and reach(7,"dodge") and play("pass")):
		return false
	var uses:=observed(before,"use","sha")
	return check(uses.map(func(e: Dictionary)->int:return e.target)==[1,2,7]
		and uses.all(func(e: Dictionary)->bool:return e.actor==0 and e.virtual and not e.has("nature"))
		and k._players[1].hp==int(hp[1])-1 and k._players[2].hp==hp[2] and k._players[7].hp==int(hp[7])-1
		and k._players[0].hand.size()==hand.size()+2,
		"exact three ordinary uses in original seat order, independent Dodge, two hits and exactly two draw cards") \
		and strict("native-military-forms-43")

func no_reward() -> bool:
	if not open_case(false,false):return false
	return (check(observed(-1,"cooperation_finished").any(func(e: Dictionary)->bool:return e.skill==Rules.XIE and not e.success)
		and decision().get("stage")!="xie_draft","one 无中 only: six real draws never produce 协击 reward")
		and strict("native-military-forms-43"))

func _run() -> void:
	var record:=""
	var verify:=""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="):record=arg.trim_prefix("--record-legacy=")
		if arg.begins_with("--verify-legacy="):verify=arg.trim_prefix("--verify-legacy=")
	var ok:=false
	if not record.is_empty():ok=baseline(record)
	else:
		var result:=modern(false)
		var cancel:=modern(true)
		var fail_coop:=no_reward()
		ok=result and cancel and fail_coop
		if not verify.is_empty():
			var tape: Variant=JSON.parse_string(FileAccess.get_file_as_string(verify))
			ok=check(tape is Dictionary and tape.form_rules=="native-military-forms-42" and Replay.validate_replay(tape,true).ok,
				"independent forms42 two-click tape remains strict") and ok
	print("PC_XIEJI_108_"+("LEGACY_" if not record.is_empty() else "RULES_")+("PASS" if ok and failures==0 else "FAIL"))
	quit(int(not ok or failures>0))
