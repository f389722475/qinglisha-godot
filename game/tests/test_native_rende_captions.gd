extends SceneTree
## Reported visible wire verb. Use the actual table, native legal options, in-game clicks and physical card IDs.
const Kernel:=preload("res://rules/match_kernel.gd")
const Pc:=preload("res://presentation/original_pc/table/table.gd")
const Hud:=preload("res://presentation/original_pc/table/arena.tscn")
const Army:=preload("res://content/pc_military_identity.gd")
const Roster:=preload("res://content/pc_hero_batch01.gd")
const Ai:=preload("res://rules/identity_ai.gd")
const Session:=preload("res://application/match_session.gd")
var session:=Kernel.new()
var host:Session
var table
var out:=""
var failure:=""
func _initialize():call_deferred("_run")
func ck(ok:bool,s:String)->bool:
	if not ok:printerr("RENDE_UI_FAIL ",s);quit(1)
	return ok
func present()->void:
	var v:=session.view_for(0);v.merge({"replay":false,"playing":true,"fast":false},true);table.apply_view(v)
func submit(request:int,revision:int,id:String)->void:
	if not host.local_choice(request,revision,id):failure="rejected live input: "+id
func frame(n:=3)->void:
	for i in n:await process_frame
func press(b:BaseButton)->bool:
	if not ck(b!=null and b.is_visible_in_tree() and not b.disabled,"enabled real table control"):return false
	var at:=b.get_global_transform_with_canvas()*(b.size*0.5)
	var m:=InputEventMouseMotion.new();m.position=at;m.global_position=at;root.push_input(m,true)
	for down:bool in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.position=at;e.global_position=at;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;root.push_input(e,true)
	await frame()
	return ck(failure.is_empty(),failure)

func mouse_at(at:Vector2,down:bool)->void:
	var motion:=InputEventMouseMotion.new(); motion.position=at; motion.global_position=at;root.push_input(motion,true)
	var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.position=at;e.global_position=at;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;root.push_input(e,true)

func check_hold(skill:BaseButton,stamp:String) -> bool:
	var request:int=session.view_for(0).decision.request_id
	var at:=skill.get_global_transform_with_canvas()*(skill.size*0.5)
	mouse_at(at,true);await create_timer(0.23).timeout
	if not ck(table._gift_help==null or not table._gift_help.visible,"no short hold tooltip"):return false
	await create_timer(0.48).timeout
	var help=table._gift_help
	if not ck(help!=null and help.visible and help.description.text.contains("手牌") and help.panel.texture.resource_path.ends_with("pubui_tip.9.png") and help.icon.texture.resource_path.ends_with("sp_zhu.png"),"0.6s native anchored help uses the identified atlas sprites"):return false
	mouse_at(at,false);await frame()
	if not ck(help.visible and session.view_for(0).decision.request_id==request and not help.panel.get_global_rect().intersects(skill.get_global_rect()),"long-press release did not invoke skill or cover its anchor"):return false
	await capture(stamp+"00-held-tip")
	var outside:=Vector2(12,12)
	mouse_at(outside,true);mouse_at(outside,false);await frame()
	return ck(not help.visible and session.view_for(0).decision.request_id==request,"outside click closed help, did not submit input")
func _run()->void:
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and out.is_absolute_path() and "--isolated-prefs" in OS.get_cmdline_user_args(),"isolated native window"):return
	for id in [1,299]:
		if not await run_gift(id): return
	print("NATIVE_RENDE_PORTRAITS_PASS original_and_jie short_hold source_tip deadline select_unselect one_portrait late_confirm; no nonnative invert or recipient menu")
	quit()

func run_gift(hero: int) -> bool:
	session = Kernel.new()
	var generals:Array=[hero,5,7,16,9,3,10,14].map(func(i:int)->String:return Roster.key(i))
	var deck:Array=[]
	var faces:=[["spade",13,"sha"],["heart",7,"wuxie"],["club",5,"sha"],["club",13,"wuxie"],["diamond",7,"shan"],["heart",4,"tao"]]
	for i in 90: deck.append(faces[i % faces.size()].duplicate())
	var setup:={"roles":Army.roles(Army.EIGHT),"heroes":generals,"deck":deck}
	if not ck(session.start_military_hero_batch(27,generals[0],Army.EIGHT,setup,Roster.REVISION_B5_V1),"native Liu Bei build"):return false
	for i in 100:
		var seat:=session.waiting_seat();var v:=session.view_for(seat);var d:Dictionary=v.decision
		if seat==0 and d.kind=="play":break
		var op:=Ai.pick(v)
		if not ck(not op.is_empty() and session.submit(seat,d.request_id,d.revision,op.id).ok,"enter play"):return false
	table=Hud.instantiate();table.assemble(8);root.add_child(table);table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host=Session.new();root.add_child(host);host.local_pc_play_seconds=Session.DEMO_PLAY_SECONDS
	table.choice_requested.connect(submit);host.changed.connect(table.apply_view);host._begin_live(session,Army.EIGHT);await frame(6)
	var skill:BaseButton
	for b:BaseButton in table._standard_skills:
		if b.text=="仁德" and b.visible:skill=b
	if not ck(skill!=null and table.find_children("Action_pc_rende_gift*","BaseButton",true,false).is_empty(),"only real right rail enters 仁德"):return false
	var stamp:=str(hero)+"-"
	# Let the opening animation finish naturally instead of photographing it over the controls.
	await create_timer(2.4).timeout
	await geometry(stamp+"normal",skill)
	var clock_end:int=host.current_view().decision_clock.deadline_ms
	var left:float=table._self_timebar.fraction
	if not await check_hold(skill,stamp):return false
	if not ck(table._self_timebar.visible and table._self_timebar.fraction<left and host.current_view().decision_clock.deadline_ms==clock_end,"real room time passes during help; no clock reset"):return false
	var before:Array=session.view_for(0).hand.map(func(c:Dictionary)->int:return int(c.id))
	if not await press(skill):return false
	var start:Dictionary=session.view_for(0).decision
	if not ck(start.kind=="pc_rende" and start.gift_picker.targets.size()==7 and not session.view_for(3).decision.has("gift_picker") and table.find_children("Action_give*","BaseButton",true,false).is_empty(),"real private stage, no recipient menu"):return false
	if not ck(not table._gift_help.visible and not skill.tooltip_text and table._flow.get_node("ConfirmAction").disabled and table._flow.get_node_or_null("GiftInvert")==null and table._flow.get_child_count()==2 and table._self_timebar.deadline_ms==clock_end,"tap opens only confirm/cancel, no fabricated inversion or help; clock continues"):return false
	await geometry(stamp+"selected",skill)
	if not await press(table._row.get_node("Hand_%d"%before[1])):return false
	if not await press(table._row.get_node("Hand_%d"%before[0])):return false
	if not await press(table._row.get_node("Hand_%d"%before[1])):return false
	if not ck(table._gift.cards==[before[0]] and table._row.get_node("Hand_%d"%before[0]).selected,"multi-select and revoke individual card"):return false
	if not await press(table._layout_seats[1]):return false
	if not await press(table._flow.get_node("GiftCancel")):return false
	if not ck(session.view_for(0).decision.kind=="play" and before==session.view_for(0).hand.map(func(c:Dictionary)->int:return int(c.id)),"cancellation no transfer"):return false
	if not await press(skill):return false
	for id:int in before.slice(0,3):
		if not await press(table._row.get_node("Hand_%d"%id)):return false
	if not ck(table._flow.get_node("ConfirmAction").disabled and table._gift.cards.size()==3 and int(session.view_for(0).decision.material_count)==0 and table._layout_seats[0].disabled,"multiple raised cards with no target stay noncommitting"):return false
	await capture(stamp+"01-cards-no-target")
	if not await press(table._layout_seats[2]):return false
	if not await press(table._layout_seats[2]):return false
	if not ck(table._flow.get_node("ConfirmAction").disabled,"click same portrait deselects"):return false
	if not await press(table._layout_seats[2]):return false
	if not await press(table._layout_seats[3]):return false
	if not ck(table._gift.target==3 and table._layout_seats[3]._picked and table._layout_seats[3]._target_swords.visible and not table._layout_seats[2]._target_swords.visible and not table._flow.get_node("ConfirmAction").disabled and session.view_for(3).hand.all(func(c:Dictionary)->bool:return c.id not in before),"selected sword and other faces dim; no transfer before confirm"):return false
	await capture(stamp+"02-portrait-ready")
	if not await press(table._flow.get_node("ConfirmAction")):return false
	await frame(15)
	var after:Array=session.view_for(3).hand.map(func(c:Dictionary)->int:return int(c.id))
	if not ck(before.slice(0,3).all(func(i:int)->bool:return i in after) and after.count(before[2])==1 and session.view_for(2).hand.all(func(c:Dictionary)->bool:return c.id not in before) and failure.is_empty(),"third recipient receives all and only chosen materials"):return false
	var d:Dictionary=session.view_for(0).decision
	if hero==299:
		if not ck(d.kind=="pc_rende" and not d.has("gift_picker") and d.options.any(func(o:Dictionary)->bool:return o.action=="pc_rende_basic"),"界仁德 distinct optional basic-card step"):return false
		if not await press(table._flow.get_node("Action_pass")):return false
	if not await press(skill):return false
	var next:Array=session.view_for(0).decision.gift_picker.targets
	if not ck((3 in next)==(hero==1) and table._layout_seats[3].disabled==(hero==299),"same-recipient rule differs by version"):return false
	if not await press(table._flow.get_node("GiftCancel")):return false
	if not ck(table._action_name("unmapped_future_verb",{"kind":"play"},{"card":-1,"target":-1,"skill":"","effective":""})=="选择此项","no wire captions"):return false
	host.stop();host.queue_free();table.queue_free();await frame()
	return true

func capture(name_stem: String) -> void:
	await create_timer(0.32).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name_stem+".png"))

func geometry(stem:String,skill:BaseButton)->void:
	await frame()
	var measurements:={}
	for b in table._standard_skills:
		if b.visible and b.caption_texture!=null:
			var tr:Transform2D=root.get_final_transform()*b.get_global_transform_with_canvas()
			var rect:Rect2=tr*Rect2(Vector2.ZERO,b.size)
			measurements[b.text]={"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],
				"title":b.caption_texture.resource_path.get_file(),"plate":str(b.plate),"active":b.active_style,"selected":b.chosen}
	var file:=FileAccess.open(out.path_join(stem+".json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(measurements))
	if skill != null: await capture(stem)
