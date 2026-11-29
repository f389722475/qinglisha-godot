extends SceneTree
## Seeded ordinary play with legal XiongJin draws, equips and phase transitions.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const Army := preload("res://content/pc_military_identity.gd")
const D := preload("res://rules/pc_native_star_dongzhuo.gd")
const Edit := preload("res://content/pc_material_edit.gd")
const R := preload("res://rules/replay_codec.gd")
const AI := preload("res://rules/identity_ai.gd")
const Session := preload("res://application/match_session.gd")
const Arena := preload("res://presentation/original_pc/table/arena.tscn")
const OWN_SET := [1,2,3]
const OWN_LEGACY := "native-military-forms-45"
const CURRENT := "native-military-forms-46"

var k: K
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,label: String) -> bool:
	if ok:print("PASS ",label)
	else:
		failures+=1
		push_error("PC_XIONGJIN_111: "+label)
	return ok

func decision() -> Dictionary:
	var a:=k.waiting_seat()
	return k.view_for(a).decision if a>=0 else {}

func offer(action: String,id := -1,target := -1) -> Dictionary:
	for op: Dictionary in decision().get("options",[]):
		if op.action==action and (id<0 or op.card==id) and (target<0 or op.target==target):return op
	return {}

func submit(id: String) -> Dictionary:
	var d:=decision()
	return k.submit(d.actor,d.request_id,d.revision,id)

func play(action: String,id := -1,target := -1) -> bool:
	var op:=offer(action,id,target)
	return check(not op.is_empty() and submit(op.id).ok,"legal %s (%d,%d)" % [action,id,target])

func reach(a: int,kind: String,stage := "",target := -1) -> bool:
	for _i in 130:
		var d:=decision()
		if d.get("actor")==a and d.get("kind")==kind and (stage.is_empty() or d.get("stage")==stage) and (target<0 or d.get("target")==target):return true
		var op:=offer("end")
		if op.is_empty():op=offer("pass")
		if op.is_empty():op=offer("discard")
		if op.is_empty() or not submit(op.id).ok:break
	return check(false,"reach %d %s/%s target %d, got %s/%s" % [a,kind,stage,target,decision().get("kind","none"),decision().get("stage","")])

func start(legacy := false,caster := 0,empty_nonbasic := false) -> bool:
	k=K.new()
	k._military_form_revision=OWN_LEGACY if legacy else CURRENT
	var roster: Array=[820,3,9,10,14,19,25,26]
	var roles:=Army.roles(Army.EIGHT)
	if caster==7:
		roster[0]=26;roster[7]=820
		roles[0]="nei";roles[7]="zhu"
	var heroes:=roster.map(func(id: int)->String:return H.key(id))
	var deck: Array=[]
	for id in 128:
		var names: Dictionary={0:"sha",1:"guohe",2:"lebu",3:"renwang",4:"lebu",5:"jiu",6:"tao",7:"sha"}
		if empty_nonbasic:names={4:"lebu"}
		deck.append(["heart",id%13+1,String(names.get(id,"shan"))])
	return check(k.start_military_hero_batch(111820,heroes[0],Army.EIGHT,
		{"roles":roles,"heroes":heroes,"deck":deck},H.REVISION_B5_V1),"open real army-eight for 雄进")

func own_open(legacy := false) -> bool:
	return (start(legacy) and reach(0,D.ASK,"draw",0) and play("b11_x_draw")
		and reach(0,"play") and play("use",3,0) and play("end"))

func other_open(legacy := false,caster := 0,discarder := 1) -> bool:
	return (start(legacy,caster) and reach(caster,D.ASK,"draw",caster) and play("pass")
		and reach(caster,"play") and play("end")
		and reach(caster,D.ASK,"draw",discarder) and play("b11_x_draw") and reach(discarder,"play") and play("end"))

func strict(revision: String) -> bool:
	var tape: Variant=JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape.form_rules==revision and R.validate_replay(tape,true).ok and k.audit_zones().is_empty(),
		"strict "+revision+" replay and physical zones")

func save_tape(path: String) -> bool:
	if not path.is_absolute_path() or FileAccess.file_exists(path):return false
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:return false
	file.store_string(JSON.stringify(k.replay_record(),"  "))
	file.close()
	return true

func legacy(folder: String) -> bool:
	return (own_open(true) and reach(0,D.ASK,"form")
		and check(OWN_SET.all(func(id: int)->bool:return id in k._discard),"original own phase auto discards hand trick cards and equipped armor")
		and strict(OWN_LEGACY) and save_tape(folder.path_join("legacy-own-forms45.json"))
		and other_open(true) and reach(0,D.ASK,"form")
		and check(k._players[1].hand==[4] and k._discard.has(5) and k._discard.has(6) and k._discard.has(7),
			"original other phase auto discards basic cards, keeps the trick")
		and strict(OWN_LEGACY) and save_tape(folder.path_join("legacy-other-forms45.json")))

func validate_request(a: int,ids: Array[int],excluded: int) -> bool:
	var d:=decision()
	var count: int=k.replay_record().commands.size()
	var spec: Dictionary=d.get("pc_material_edit",{})
	if not check(k._active==a and k._phase=="discard" and d.get("actor")==a and d.get("stage")=="x_discard"
		and d.get("effect")==D.XIONG and d.options.size()==1 and d.options[0].action=="b11_x_confirm_discard"
		and not spec.get("can_cancel",true) and spec.get("cards")==ids
		and spec.get("min")==ids.size() and spec.get("max")==ids.size() and k.view_for((a+1)%8).decision.is_empty(),
		"private and mandatory exact category set before ordinary discard"):
		return false
	var subset:=ids.duplicate()
	subset.pop_back()
	var wrong:=subset.duplicate()
	wrong.append(excluded)
	var duplicate:Array[int]=[]
	duplicate.assign(ids)
	duplicate[duplicate.size()-1]=ids[0]
	return check([Edit.option_id(subset,-1),Edit.option_id(wrong,-1),Edit.option_id(duplicate,-1),Edit.option_id(ids,a)].all(
		func(wire: String)->bool:return submit(wire).get("reason")=="not_offered")
		and not k.submit((a+1)%8,d.request_id,d.revision,Edit.option_id(ids,-1)).ok
		and offer("pass").is_empty() and k.replay_record().commands.size()==count,
		"cannot decline, omit, pay forbidden category, duplicate, add a target or reply for another seat")

func click(control: Control) -> bool:
	if not check(control!=null and control.is_visible_in_tree(),"visible production control"):return false
	var at:=control.get_global_transform_with_canvas()*(control.size*0.5)
	var motion:=InputEventMouseMotion.new()
	motion.position=at;motion.global_position=at;root.push_input(motion,true)
	for down: bool in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=at;e.global_position=at;e.button_index=MOUSE_BUTTON_LEFT
		e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;e.pressed=down
		root.push_input(e,true)
	for _i in 4:await process_frame
	return true

func use_table(own: bool,wire: String) -> bool:
	root.size=Vector2i(1334,750)
	var table:=Arena.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host:=Session.new()
	root.add_child(host)
	var sent: Array[String]=[]
	host.changed.connect(table.apply_view)
	table.choice_requested.connect(func(req: int, rev: int, id: String)->void:
		if host.local_choice(req,rev,id):sent.append(id)
		host._timer.stop())
	host._begin_live(k,Army.EIGHT)
	host._timer.stop()
	for _i in 100:
		if table._opening==null and table._auto_input_clear():break
		await create_timer(0.06).timeout
	var ok:=false
	if own:
		var confirm:=func()->Button:return table.find_child("ConfirmAction",true,false) as Button
		ok=(check(table._skill_input.mode=="material_edit" and table._skill_input.spell==1356 and confirm.call().disabled
			and table.find_child("SkillCancel",true,false)==null,"production skill material request is not cancellable")
			and await click(table._row.get_node_or_null("Hand_1")) and await click(table._row.get_node_or_null("Hand_2"))
			and check(confirm.call().disabled and sent.is_empty(),"own hand selection alone cannot leave out equipped armor")
			and await click(table._layout_seats[0].equipment.get_node("Armor"))
			and await click(confirm.call()))
	else:
		var button: Button=null
		for ctl: Node in table._flow.get_children():
			if ctl is Button and String(ctl.text).begins_with("弃置"):
				button=ctl
				break
		ok=(check(table._skill_input.mode.is_empty(),"a player without the skill keeps only their actual skill rail")
			and await click(button))
	ok=check(sent==[wire],"production table sends exactly one expected receipt") and ok
	host._timer.stop();host.stop();host.queue_free();table.queue_free()
	return ok

func own(table: bool) -> bool:
	if not (own_open() and reach(0,D.ASK,"x_discard")):return false
	var expected: Array[int]=[]
	expected.assign(OWN_SET)
	var d:=decision()
	var count: int=k.replay_record().commands.size()
	if not (validate_request(0,expected,0) and check(k._players[0].armor==3 and 1 in k._players[0].hand and 2 in k._players[0].hand,
		"owing the cards does not discard before confirmation")):return false
	var wire:=Edit.option_id(expected,-1)
	var accepted: bool=await use_table(true,wire) if table else submit(wire).ok
	return (check(accepted and k.replay_record().commands.size()==count+1 and not k.submit(0,d.request_id,d.revision,wire).ok
		and OWN_SET.all(func(id: int)->bool:return k._discard.count(id)==1) and 0 in k._players[0].hand,
		"own confirms once, all specified cards leave their right zones as one batch, basics remain")
		and reach(0,D.ASK,"form") and strict(CURRENT))

func other(table: bool) -> bool:
	var caster:=7 if table else 0
	var discarder:=0 if table else 1
	if not (other_open(false,caster,discarder) and reach(discarder,D.ASK,"x_discard")):return false
	# Initial cards are dealt from the first (lord) seat, not fixed local seat 0.
	var kept:=4
	var expected: Array[int]=[]
	for id: int in k._players[discarder].hand:
		if k._cards[id].type in ["sha","shan","tao","jiu"]:expected.append(id)
	if not (validate_request(discarder,expected,kept) and check(k.view_for(caster).decision.is_empty() and kept in k._players[discarder].hand,
		"the affected seat, not the caster, owns the hidden hand request")):return false
	var count: int=k.replay_record().commands.size()
	var d:=decision()
	var wire:=String(d.options[0].id)
	if not table:
		var ai:=AI.pick(k.view_for(discarder))
		if not check(ai.get("id")==wire or not Edit.checked_choice(d.pc_material_edit,ai.get("id","")).is_empty(),
			"AI emits whole set rather than a subset or optional pass"):return false
		wire=ai.id
	var accepted: bool=await use_table(false,wire) if table else submit(wire).ok
	return (check(accepted and k.replay_record().commands.size()==count+1 and kept in k._players[discarder].hand
		and expected.all(func(id: int)->bool:return k._discard.count(id)==1),"other seat discards only every basic once")
		and strict(CURRENT))

func empty() -> bool:
	return (start(false,0,true) and reach(0,D.ASK,"draw",0) and play("b11_x_draw") and reach(0,"play") and play("end")
		and check(decision().get("stage")!="x_discard" and k._phase=="discard" and decision().kind=="discard",
		"empty nonbasic category creates no skill window and does not consume normal over-limit discard")
		and strict(CURRENT))

func _run() -> void:
	var record:=""
	var verify:=""
	var table:=false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="):record=arg.trim_prefix("--record-legacy=")
		if arg.begins_with("--verify-legacy="):verify=arg.trim_prefix("--verify-legacy=")
		if arg=="--table-smoke":table=true
	var ok:=false
	if not record.is_empty():ok=legacy(record)
	else:
		var own_ok:=await own(table)
		var other_ok:=await other(false)
		var empty_ok:=empty()
		ok=own_ok and other_ok and empty_ok
		if table:ok=(await other(true)) and ok
		if not verify.is_empty():
			for branch: String in ["own","other"]:
				var tape: Variant=JSON.parse_string(FileAccess.get_file_as_string(verify.path_join("legacy-%s-forms45.json"%branch)))
				ok=check(tape is Dictionary and tape.get("form_rules")==OWN_LEGACY and R.validate_replay(tape,true).ok,
					"original forms45 "+branch+" continues to validate") and ok
	print("PC_XIONGJIN_111_"+("LEGACY_" if not record.is_empty() else "RULES_")+("PASS" if ok and failures==0 else "FAIL"))
	quit(int(not ok or failures>0))
