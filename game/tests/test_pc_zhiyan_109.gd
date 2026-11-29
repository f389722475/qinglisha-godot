extends SceneTree
## Naturally lower 星徐晃 to 2 HP so both skill branches coexist in one play phase.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Rules := preload("res://rules/pc_native_jie5_phases.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Session := preload("res://application/match_session.gd")
const Edit := preload("res://content/pc_material_edit.gd")
const NativeInput := preload("res://presentation/original_pc/table/native_skill_input.gd")
const AI := preload("res://rules/identity_ai.gd")
const Arena := preload("res://presentation/original_pc/table/arena.tscn")
const PEER := 1

var k: K
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> bool:
	if ok:print("PASS ",label)
	else:
		failures+=1
		push_error("PC_ZHIYAN_109: "+label)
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

func modes() -> Dictionary:
	var result: Dictionary={}
	for o: Dictionary in decision().get("options",[]):
		if o.action==Rules.PLAY and o.skill==Rules.ZHI:result[o.mode]=o
	return result

func take_mode(name: String) -> bool:
	var op: Dictionary=modes().get(name,{})
	return check(not op.is_empty() and submit(op.id).ok,"legal 治严 "+name)

func hit(id: int) -> bool:
	var hp: int=k._players[0].hp
	if not (reach(7,"play") and play("use",id,0)):return false
	if decision().get("kind")=="dodge" and not play("pass"):return false
	return check(k._players[0].hp==hp-1,"ordinary Sha damages 星徐晃 once")

func open_case(legacy := false) -> bool:
	k=K.new()
	if legacy:k._military_form_revision="native-military-forms-43"
	var roster: Array=[524,5,6,7,9,10,26,3].map(func(id: int)->String:return H.key(id))
	var roles:=Army.roles(Army.EIGHT)
	roles[0]="nei";roles[7]="zhu"
	var deck: Array=[]
	for i in 120:
		deck.append(["spade",i%13+1,{0:"sha",1:"sha",4:"qinggang",5:"renwang",6:"chitu",7:"sha",36:"jiu"}.get(i,"shan")])
	return (check(k.start_military_hero_batch(109524,roster[0],Army.EIGHT,
		{"roles":roles,"heroes":roster,"deck":deck},H.REVISION_B5_V1),"start 星徐晃 real military-eight")
		and hit(0) and hit(1)
		and reach(0,"play") and play("use",4,0) and play("use",5,0) and play("use",6,0)
		and check(k._players[0].hp==2 and k._players[0].max_hp==4 and k._players[0].hand.size()==3
			and modes().has_all(["fill","give"]) and not offer("use",7,PEER).is_empty()
			and not decision().get("pc_material_play",{}).has(Rules.ZHI),
			"two real hits and three real equips create HP2 / max4 / hand3: both branches and the original attack are offered"))

func strict(expected_revision: String) -> bool:
	var tape: Variant=JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape.form_rules==expected_revision and Replay.validate_replay(tape,true).ok and k.audit_zones().is_empty(),
		"strict "+expected_revision+" replay and all physical card zones")

func exercise_fill() -> bool:
	return (take_mode("fill") and check(k._players[0].hand.size()==4 and k._players[0].hp==2
		and not modes().has("fill") and modes().has("give") and offer("use",7).is_empty()
		and 36 in k._players[0].hand and not offer("use",36,0).is_empty(),
		"fill draws to max HP, bars using Sha on others, still allows own Wine and independent gift branch"))

func exercise_window_give() -> bool:
	if not (take_mode("give") and decision().get("stage")=="excess"):return false
	var cards: Array[int]=[]
	for o: Dictionary in decision().options:
		if o.action=="b5_zhi_select":cards.append(o.card)
	if not check(cards.size()>=2,"legacy selector still lists candidate physical hand cards"):return false
	var old: Array=k._players[PEER].hand.duplicate()
	return (play("b5_zhi_select",cards[0]) and play("b5_zhi_select",cards[1]) and play("b5_zhi_give",-1,PEER)
		and check(k._players[PEER].hand.size()==old.size()+2 and k._players[0].hand.size()==2 and modes().is_empty()
			and cards.slice(0,2).all(func(id: int)->bool:return id in k._players[PEER].hand),
			"legacy selects twice then gives exactly two once; neither phase-limited branch remains"))

func legacy(path: String) -> bool:
	if not (open_case(true) and exercise_fill() and exercise_window_give() and strict("native-military-forms-43")):
		return false
	if not path.is_absolute_path() or FileAccess.file_exists(path):return false
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:return false
	file.store_string(JSON.stringify(k.replay_record(),"  "))
	file.close()
	return true

func modern() -> bool:
	if not (open_case() and exercise_fill() and take_mode("give")):return false
	var d:=decision()
	var spec: Dictionary=d.get("pc_material_edit",{})
	var hand: Array=k._players[0].hand.duplicate()
	var n: int=k.replay_record().commands.size()
	var binding: Dictionary={}
	for b: Dictionary in k.view_for(0).players[0].get("native_skill_buttons",[]):
		if b.key==Rules.ZHI:binding=b;break
	if not check(d.get("stage")=="excess" and not binding.is_empty() and spec.get("cards")==hand
		and spec.get("min")==2 and spec.get("max")==2 and spec.get("targets")==[1,2,3,4,5,6,7]
		and k.view_for(PEER).decision.is_empty() and offer("b5_zhi_select",6).is_empty(),
		"material + recipient draft exposes only exact own hand IDs and legal other targets, not actual equipment"):
		return false
	var input:=NativeInput.new()
	input.arm_material_edit(binding,d)
	input.seat=PEER
	input.toggle_material(int(hand[0]))
	if not check(input.selected().is_empty(),"one card plus target cannot confirm when two are required"):return false
	input.toggle_material(int(hand[1]))
	var pair: Array[int]=[int(hand[0]),int(hand[1])]
	if not check(input.selected().get("id")==Edit.option_id(pair,PEER),"existing input model builds one joint receipt"):return false
	input.toggle_material(int(hand[1]))
	if not check(input.selected().is_empty() and k.replay_record().commands.size()==n and k._players[0].hand==hand,
		"local undo changes no receipt or card ownership"):return false
	var broken: Array[String]=[Edit.option_id([pair[0]],PEER),Edit.option_id([pair[0],pair[1],int(hand[2])],PEER),
		Edit.option_id([pair[0],pair[0]],PEER),Edit.option_id([pair[0],6],PEER),Edit.option_id(pair,0),Edit.option_id(pair,-1)]
	if not check(broken.all(func(id: String)->bool:return submit(id).get("reason")=="not_offered")
		and not k.submit(PEER,d.request_id,d.revision,Edit.option_id(pair,PEER)).ok
		and k.replay_record().commands.size()==n,"underpay, overpay, duplicate, equipment, self, targetless, and other submitter all rejected"):
		return false
	var ai:=AI.pick(k.view_for(0))
	if not check(not Edit.checked_choice(spec,ai.get("id","")).is_empty(),"AI produces one legal complete receipt"):return false
	var host:=Session.new()
	root.add_child(host)
	host._begin_live(k,Army.EIGHT)
	host._timer.stop()
	var accepted:=host.local_choice(d.request_id,d.revision,Edit.option_id(pair,PEER))
	var duplicate:=host.local_choice(d.request_id,d.revision,Edit.option_id(pair,PEER))
	host._timer.stop()
	host.stop()
	host.queue_free()
	return (check(accepted and not duplicate and k.replay_record().commands.size()==n+1 and k._players[0].hand.size()==2
		and pair.all(func(id: int)->bool:return k._players[PEER].hand.count(id)==1 and id not in k._players[0].hand)
		and modes().is_empty() and offer("use",7).is_empty(),
		"real MatchSession gives exactly two selected cards once; duplicate receipt fails and fill's target restriction remains")
		and strict("native-military-forms-44"))

func gift_first_cancel() -> bool:
	if not (open_case() and take_mode("give")):return false
	var d:=decision()
	var c: int=k.replay_record().commands.size()
	var before: Array=k._players[0].hand.duplicate()
	if not (check(d.get("pc_material_edit",{}).get("min")==1,"pre-fill gift uses actual HP2, not max HP4")
		and play("pass") and check(k._players[0].hand==before and modes().has_all(["fill","give"])
			and k.replay_record().commands.size()==c+1,"cancel charges neither option")
		and take_mode("give")):
		return false
	return (check(submit(Edit.option_id([int(before[0])],PEER)).ok and k._players[0].hand.size()==2
		and modes().has("fill") and not modes().has("give"),"gift-first then fill remains valid without mixing the two counters")
		and take_mode("fill") and check(k._players[0].hand.size()==4 and modes().is_empty(),"fill is selectable after spending gift")
		and strict("native-military-forms-44"))

func click_control(control: Control) -> bool:
	if not check(control != null and control.is_visible_in_tree(),"visible production control"):
		return false
	var at:=control.get_global_transform_with_canvas()*(control.size*0.5)
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	root.push_input(motion,true)
	for down: bool in [true,false]:
		var mouse:=InputEventMouseButton.new()
		mouse.position=at
		mouse.global_position=at
		mouse.button_index=MOUSE_BUTTON_LEFT
		mouse.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		mouse.pressed=down
		root.push_input(mouse,true)
	for _i in 4:await process_frame
	return true

func table_smoke() -> bool:
	if not (open_case() and exercise_fill() and take_mode("give")):return false
	root.size=Vector2i(1334,750)
	var table:=Arena.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host:=Session.new()
	root.add_child(host)
	var sent: Array[String]=[]
	host.local_pc_play_seconds=60
	host.changed.connect(table.apply_view)
	table.choice_requested.connect(func(req: int, rev: int, wire: String)->void:
		if host.local_choice(req,rev,wire):sent.append(wire)
		host._timer.stop())
	host._begin_live(k,Army.EIGHT)
	host._timer.stop()
	for _i in 95:
		if table._opening==null and table._auto_input_clear():break
		await create_timer(0.06).timeout
	var d:=decision()
	var count: int=k.replay_record().commands.size()
	var a:=int(d.pc_material_edit.cards[0])
	var b:=int(d.pc_material_edit.cards[1])
	var wire:=Edit.option_id([a,b],PEER)
	var confirm:=func()->Button:return table.find_child("ConfirmAction",true,false) as Button
	var checked:=check(table._skill_input.mode=="material_edit" and table._skill_input.spell==11198,
		"production arena automatically binds real 治严 gift request")
	if checked:
		checked=(await click_control(table._row.get_node_or_null("Hand_%d" % a))
			and await click_control(table._row.get_node_or_null("Hand_%d" % b))
			and await click_control(table._layout_seats[PEER].face_hit)
			and check(confirm.call()!=null and not confirm.call().disabled and sent.is_empty()
				and k.replay_record().commands.size()==count,"selected card tiles and portrait are still local draft")
			and await click_control(confirm.call())
			and check(sent==[wire] and k.replay_record().commands.size()==count+1
				and a in k._players[PEER].hand and b in k._players[PEER].hand,
				"production Confirm submits one combined receipt through the live session"))
	host.stop()
	host.queue_free()
	table.queue_free()
	return checked

func _run() -> void:
	var record:=""
	var verify:=""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="):record=arg.trim_prefix("--record-legacy=")
		if arg.begins_with("--verify-legacy="):verify=arg.trim_prefix("--verify-legacy=")
	var ok:=false
	if not record.is_empty():ok=legacy(record)
	else:
		var atomic:=modern()
		var fallback:=open_case() and exercise_fill() and exercise_window_give() and strict("native-military-forms-44")
		var cancellation:=gift_first_cancel()
		ok=atomic and fallback and cancellation
		if not verify.is_empty():
			var tape: Variant=JSON.parse_string(FileAccess.get_file_as_string(verify))
			ok=check(tape is Dictionary and tape.form_rules=="native-military-forms-43" and Replay.validate_replay(tape,true).ok,
				"both independent forms43 baseline branches still strictly replay") and ok
		if "--table-smoke" in OS.get_cmdline_user_args():ok=(await table_smoke()) and ok
	print("PC_ZHIYAN_109_"+("LEGACY_" if not record.is_empty() else "RULES_")+("PASS" if ok and failures==0 else "FAIL"))
	quit(int(not ok or failures>0))
