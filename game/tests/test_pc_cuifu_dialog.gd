extends SceneTree
const K:=preload("res://rules/match_kernel.gd")
const Session:=preload("res://application/match_session.gd")
const Army:=preload("res://content/pc_military_identity.gd")
const R:=preload("res://content/pc_hero_batch01.gd")
const Ai:=preload("res://rules/identity_ai.gd")
const Hud:=preload("res://presentation/original_pc/table/arena.tscn")
const Rules:=preload("res://rules/pc_native_cuifu_rules.gd")
const Tile:=preload("res://presentation/original_pc/hand/card_tile.gd")
var kernel=K.new()
var game:Session
var table
var submitted:=0
var accepted:=false
var capture_dir:=""
func _initialize()->void:run.call_deferred()
func frames(n:=2)->void:
	for i in n:await process_frame
func ck(ok:bool,what:String)->bool:
	if not ok:printerr("PC_CUIFU_FAIL ",what);quit(1)
	return ok
func shot(name_at:String)->void:
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im.is_empty() or im.save_png(capture_dir.path_join(name_at+".png"))!=OK:push_error("missing viewport evidence");quit(1)
func click(b:Control)->void:
	var p:=b.get_global_transform_with_canvas()*(b.size*0.5)
	var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;root.push_input(m,true)
	for down:bool in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;root.push_input(e,true)
	await frames()
func submit(request:int,revision:int,id:String)->void:
	submitted+=1;accepted=game.local_choice(request,revision,id)
func run()->void:
	create_timer(20).timeout.connect(func()->void:push_error("Cui Fu test timed out");quit(1))
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--capture-dir="):capture_dir=s.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and capture_dir.is_absolute_path(),"requires a real window and capture directory"):return
	var heroes:=[860,9,10,5,13,7,11,16].map(func(i:int)->String:return R.key(i))
	if not ck(kernel.start_military_hero_batch(278,heroes[0],Army.EIGHT,{"roles":Army.roles(Army.EIGHT),"heroes":heroes},R.REVISION_B5_V1),"8-seat rules"):return
	for j in 70:
		var seat:int=kernel.waiting_seat();var v:Dictionary=kernel.view_for(seat);var d:Dictionary=v.decision
		if seat==0 and d.kind==Rules.ASK and d.options[0].action=="cx_dress":break
		var op:=Ai.pick(v)
		if not ck(not op.is_empty() and kernel.submit(seat,d.request_id,d.revision,op.id).ok,"reach original spell"):return
	table=Hud.instantiate();table.assemble(8);root.add_child(table);table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game=Session.new();root.add_child(game);game.local_pc_play_seconds=Session.DEMO_PLAY_SECONDS
	table.choice_requested.connect(submit);game.changed.connect(table.apply_view);game._begin_live(kernel,Army.EIGHT);await frames(6)
	var panel=table._cuifu_dress
	if not ck(panel!=null and panel.is_visible_in_tree() and panel.buttons.size()==3 and table._flow.get_child_count()==0,"dedicated card UI, no generic commands"):return
	var outfits:Array=panel.find_children("PCSpineOutfit*","TextureRect",true,false)
	if not ck(outfits.size()==3,"the visible picker owns three live rigs"):return
	for item in outfits:
		if not ck(item.rig.state.get_class()=="PCSpine36" and item.elapsed>0.0,"live Spine in actual match before clicking"):return
		if not ck(item.head_frame.is_visible_in_tree() and item.head_frame.get_parent()==item and item.head_frame.texture.resource_path.get_file()=="skin_dynamic_tittle1.png","Wei crest is outside the picker stencil"):return
	var rid:int=kernel.view_for(0).decision.request_id
	await shot("01-open")
	await click(panel.buttons[0])
	if not ck(panel.selected==1 and panel._tip.visible and panel._fx.visible and submitted==0,"first press previews actual card without sending"):return
	var anim:AnimationPlayer=panel._confirm.get_node("AnimationPlayer")
	var start_at:int=panel._fx.tick;await create_timer(0.11).timeout
	if not ck(anim.is_playing() and panel._fx.tick!=start_at and panel._fx.mesh.ticks()==43,"dynamic Spine selection and CSB confirmation both advance"):return
	await shot("02-preview")
	root.size=Vector2i(1600,720);await frames(4)
	await click(panel.buttons[2])
	if not ck(panel.selected==3 and submitted==0 and kernel.view_for(0).decision.request_id==rid and panel._description.get_parsed_text().contains("进攻坐骑"),"change preview, same private request"):return
	var body:RichTextLabel=panel._description
	if not ck(body.get_parsed_text().contains("[wèi]") and body.position==Vector2(48,30) and body.size.x==400 and panel._tip.size.x==507 and panel._tip.size.y-body.position.y-body.get_content_height()>=59,"rich source text intact, final line above the retail shadow"):return
	await shot("03-switch-wide")
	await click(panel.buttons[2])
	if not ck(submitted==1 and accepted and not panel._canvas.visible and kernel.view_for(0).players[0].get("xishang_scene")==3,"same card commits once and updates seat 0"):return
	var seat=table._layout_seats[0]
	var worn=seat._dress_face
	if not ck(worn!=null and worn._slot==3 and worn.is_visible_in_tree() and worn.position==Vector2(2,13),"third outfit moves to the real seat, native anchor"):return
	if not ck(worn.head_frame.is_visible_in_tree() and worn.head_frame.position==Vector2(-28.5,-5) and worn.head_frame.texture.resource_path.get_file()=="skin_dynamic_tittle1.png","native overhanging frame remains on the seat"):return
	for other in table._layout_seats:
		if other!=seat and not ck(other.find_child("PCDynamicHeadFrame",true,false)==null,"no dynamic crown on a static opponent"):return
	var start:float=worn.elapsed
	await frames(4)
	if not ck(worn.elapsed>start and not outfits[2].is_processing(),"seat advances, hidden picker stops"):return
	worn.set_playback_enabled(false)
	var paused:float=worn.elapsed
	await frames(3)
	if not ck(worn.elapsed==paused and worn.head_frame.is_visible_in_tree(),"paused seat keeps its real pose and frame"):return
	worn.set_playback_enabled(true)
	await frames(3)
	if not ck(worn.elapsed>paused,"seat resumes without recreating the evaluator"):return
	panel.choose(3)
	if not ck(submitted==1,"no stale resend"):return
	if panel._caiqiu!=null and panel._caiqiu.is_visible_in_tree():
		await click(panel._caiqiu._cancel)
		if not ck(submitted==2 and accepted and not panel._caiqiu.is_visible_in_tree(),"decline the separate follow-on 裁裘 dialog before inspection"):return
	var after_outfit:=submitted
	await shot("04-applied")
	await click(seat.face_hit)
	await create_timer(0.29).timeout
	var actions=table._face_actions
	if not ck(actions!=null and actions.stage=="shortcut","finished Xi Shang permits ordinary inspection"):return
	var skin:=actions.find_child("Skin",true,false) as Control
	if not ck(skin!=null,"retail keeps the skin entry visible for Cui Fu"):return
	await click(skin)
	if not ck(not actions.visible and table._face_tip.text=="此武将无法换肤" and worn._slot==3 and submitted==after_outfit,"ordinary skin change preserves the in-game outfit"):return
	await shot("05-dressing-guard")
	# Isolate the reported focus rectangle from deck changes and from true selection.
	var matte:=ColorRect.new();matte.color=Color8(48,42,35);root.add_child(matte);matte.position=Vector2(72,92);matte.size=Vector2(192,238)
	var t:=Tile.new();matte.add_child(t);t.position=Vector2(28,28);t.size=Vector2(136,182)
	t.setup({"id":92,"type":"sha","suit":"diamond","rank":13},true,false)
	await frames();await RenderingServer.frame_post_draw
	var base:=root.get_texture().get_image()
	await click(t);await RenderingServer.frame_post_draw
	var clicked:=root.get_texture().get_image()
	var xf:=root.get_final_transform()*t.get_global_transform_with_canvas()
	var area:=Rect2i(xf*Vector2(-3,-3),xf.basis_xform(t.size+Vector2(6,6)))
	if not ck(t.has_focus() and not t.selected and base.get_region(area).get_data()==clicked.get_region(area).get_data(),"unselected mouse focus adds no custom frame"):return
	game.stop();game.queue_free();table.queue_free();matte.queue_free();await frames(3)
	print("PC_CUIFU_1476_PASS actual_table local_8_seats 1>3>3 one_reply both_aspects native_animation original_picker_and_seat_headframes no_mouse_focus_frame");quit()
