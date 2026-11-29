extends SceneTree
const K:=preload("res://rules/match_kernel.gd")
const Session:=preload("res://application/match_session.gd")
const Army:=preload("res://content/pc_military_identity.gd")
const R:=preload("res://content/pc_hero_batch01.gd")
const AI:=preload("res://rules/identity_ai.gd")
const Arena:=preload("res://presentation/original_pc/table/arena.tscn")
const Prefs:=preload("res://application/client_preferences.gd")
const Audio:=preload("res://presentation/battle/battle_audio.gd")
const Menu:=preload("res://presentation/original_pc/table/portrait_actions.gd")
const TRACE:="res://tests/fixtures/pc_portrait_shortcuts.json"
var k:=K.new()
var table
var host:Session
var sends:=0
var sounds:Array[String]=[]
var out:=""
var opt:Dictionary
func _initialize()->void:run.call_deferred()
func frames(n:=2)->void:
	for i in n:await process_frame
func ck(ok:bool,msg:String)->bool:
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:quit(1)
	return ok
func point(c:Control)->Vector2:return c.get_global_transform_with_canvas()*(c.size*0.5)
func mouse(pos:Vector2,down:bool)->void:
	var e:=InputEventMouseButton.new();e.position=pos;e.global_position=pos;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;e.pressed=down;root.push_input(e,true)
func move(pos:Vector2)->void:
	var e:=InputEventMouseMotion.new();e.position=pos;e.global_position=pos;root.push_input(e,true)
func click(pos:Vector2)->void:
	move(pos);mouse(pos,true);mouse(pos,false);await frames()
func key(code:Key)->void:
	for down:bool in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.pressed=down;root.push_input(e,true)
func shot(n:String)->void:
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im.save_png(out.path_join(n+".png"))!=OK:push_error("capture failed");quit(1)
func submit(req:int,rev:int,id:String)->void:sends+=1;host.local_choice(req,rev,id)
func retail_parity()->bool:
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(TRACE))
	for row:String in data.cases:
		var xs:=row.split("|")
		var own:=not xs[0].ends_with("other")
		var room:=xs[0].begins_with("room")
		var found:Dictionary={}
		for sequence:Array in Menu.entries(own,room,room,xs[0].ends_with("free")):
			found["#"+sequence[0][2]+".png"]=sequence[1]
		var start_at:=xs[1].split(",")
		if Menu.ORIGIN!=Vector2(float(start_at[0]),233.0-float(start_at[1])) or xs[2]!="3":return false
		for i in range(3,xs.size()):
			var bits:=xs[i].split(":")
			if bits.size()!=2:continue # dressing tip, clicked through in the Cui Fu fixture
			var at:=bits[1].get_slice("@",0).split(",")
			if found.get(bits[0])!=Vector2(float(at[0]),233.0-float(at[1])) or bits[1].get_slice("@",1)!="0.25":return false
			found.erase(bits[0])
		if not found.is_empty():return false
	return data.cases.size()==6
func make_match()->bool:
	var heroes:=[5,1,3,9,13,7,11,16].map(func(i:int)->String:return R.key(i))
	for seed_at in range(278,294):
		k=K.new()
		if not k.start_military_hero_batch(seed_at,heroes[0],Army.EIGHT,{"roles":Army.roles(Army.EIGHT),"heroes":heroes},R.REVISION_B5_V1):return false
		for j in 140:
			var at:int=k.waiting_seat();var view:Dictionary=k.view_for(at);var d:Dictionary=view.decision
			if at==0 and d.get("kind")=="play":
				var attacks:Array=view.hand.filter(func(c:Dictionary)->bool:return c.type=="sha").map(func(c:Dictionary)->int:return c.id)
				var choices:Array=d.options.filter(func(o:Dictionary)->bool:return o.action=="use" and o.target>0 and int(o.card) in attacks)
				if not choices.is_empty():opt=choices[0];return true
				break
			var choice:=AI.pick(view)
			if choice.is_empty() or not k.submit(at,d.request_id,d.revision,choice.id).ok:break
	return false
func run()->void:
	create_timer(20).timeout.connect(func()->void:push_error("portrait test timed out");quit(1))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(out.is_absolute_path() and DisplayServer.get_name()=="Windows" and OS.get_user_data_dir().contains("qa"),"real Windows viewport, isolated preferences"):return
	if not ck(make_match(),"military eight, live playable target and self Zhao Yun"):return
	if not ck(retail_parity(),"native LuaJIT: exact names and geometry, six configurations"):return
	Prefs.live().choose_skin(R.key(5),"")
	table=Arena.instantiate();table.assemble(8);root.add_child(table);table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host=Session.new();root.add_child(host);host.local_pc_play_seconds=Session.DEMO_PLAY_SECONDS
	var audio:=Audio.new()
	audio.music=AudioStreamPlayer.new();audio.add_child(audio.music)
	audio.voice=AudioStreamPlayer.new();audio.add_child(audio.voice)
	root.add_child(audio)
	table.choice_requested.connect(submit);table.menu_sound_requested.connect(func(v:String)->void:sounds.append(v))
	table.menu_sound_requested.connect(audio.play_menu)
	host.changed.connect(table.apply_view);host._begin_live(k,Army.EIGHT);await frames(8)
	var own=table._layout_seats[0];var ai=table._layout_seats[1]
	var unchanged:Dictionary=k.view_for(0).decision
	var request:int=unchanged.request_id
	var room_reference:bool=table._portrait_room_reference
	await click(point(own.face_hit))
	var menu=table._face_actions
	if not ck(menu!=null and menu.stage=="shortcut" and menu.seat_index==0,"actual tap on non-targetable face opens self menu"):return
	await create_timer(0.31).timeout
	if not ck(menu.find_child("Info",true,false)!=null and menu.find_child("Skin",true,false)!=null and menu.find_child("Mute",true,false)==null and menu._present.size()==(4 if room_reference else 2),"correct self menu for room capability"):return
	await shot("01-self-shortcuts")
	for i in 7:
		key(KEY_TAB);await frames(1)
		var focus:=root.gui_get_focus_owner()
		if not ck(focus!=null and menu.is_ancestor_of(focus),"tab stays in open seat menu"):return
	await click(point(menu.find_child("Info",true,false)))
	if not ck(audio._menu_fx.playing and audio._menu_fx.stream.resource_path.ends_with("/TinyButton.mp3"),"native TinyButton cue starts through battle audio"):return
	if not ck(menu.stage=="info" and menu.find_child("Dialog",true,false).size==Vector2(906,450) and menu.find_child("PublicSkills",true,false).get_parsed_text().contains("龙胆"),"single-mode information uses Zhao Yun's real skill"):return
	await shot("02-self-info")
	await click(Vector2(20,265))
	if not ck(not menu.visible,"outside click closes info"):return
	await click(point(own.face_hit));await create_timer(0.31).timeout;await click(point(menu.find_child("Skin",true,false)))
	await create_timer(0.54).timeout
	var pick=menu.find_child("PCPickSkin",true,false)
	if not ck(menu.stage=="skins" and pick!=null and pick._ids.size()==7,"six installed skins plus default in native strip"):return
	var epic:Node2D=pick._items.get_node("Skin_502/SourceBadge")
	var festival:Node2D=pick._items.get_node("Skin_503/SourceBadge")
	if not ck(epic._sprite.texture.resource_path.ends_with("shishi.png") and festival._sprite.texture.resource_path.ends_with("skinFestivalIcon17.png") and not festival._particles.is_empty(),"source epic timeline and festival badge active"):return
	await shot("03-skins")
	await _epic_flash(epic)
	var sid:String=pick._ids[0];var before:String=own._portrait.texture.resource_path;var other_before:String=ai._portrait.texture.resource_path
	await click(point(pick._items.get_node("Skin_"+sid)))
	if not ck(not menu.visible and Prefs.live().skin_for(R.key(5))==sid and own._portrait.texture.resource_path.ends_with("/"+sid+".png") and own._portrait.texture.resource_path!=before and ai._portrait.texture.resource_path==other_before,"selected card applied to live seat only"):return
	var disk:=ConfigFile.new()
	if not ck(disk.load(Prefs.live().path)==OK and disk.get_value("skins",R.key(5),"")==sid,"skin selection persists to the isolated profile"):return
	await shot("04-applied")
	if not ck(sends==0 and k.view_for(0).decision.request_id==request and sounds.count("pc_portrait_tiny")==2,"cosmetics never submit or advance a play, two native button cues"):return
	root.size=Vector2i(1600,720);await frames(4)
	await click(point(ai.face_hit));await create_timer(0.29).timeout
	if not ck(menu.stage=="shortcut" and menu.find_child("Skin",true,false)==null and menu.find_child("Mute",true,false)!=null and menu._present.size()==(4 if room_reference else 2),"opponent cannot change skins; correct guest menu size"):return
	await shot("05-ai-shortcuts-wide")
	if room_reference:
		await click(point(menu.find_child("Egg",true,false)))
		if not ck(not menu.visible and table._face_tip.text=="暂未开放","online-only prop does not affect local rules"):return
		await click(point(ai.face_hit))
	if not ck(menu.stage=="shortcut" and menu.seat_index==1,"opponent shortcut reopened on the same seat"):return
	var closing_at:=Time.get_ticks_msec()
	while menu.visible and Time.get_ticks_msec()-closing_at<4600:await process_frame
	if not ck(not menu.visible,"entry plus 3 second hold and exit"):return
	var pos:=point(ai.face_hit);move(pos);mouse(pos,true);move(Vector2(650,400));mouse(Vector2(650,400),false);await frames()
	if not ck(not menu.visible,"drag off face cancels"):return
	move(pos);mouse(pos,true)
	var started:=Time.get_ticks_usec()
	var swept:=false
	while menu.stage!="info" and Time.get_ticks_usec()-started<1000000:
		await process_frame
		if ai.face_hit.cooldown.visible:swept=true
	mouse(pos,false);await frames()
	if not ck(swept and not ai.face_hit.cooldown.visible,"native hold countdown only between 500 and 600ms"):return
	if not ck(menu.stage=="info" and menu.seat_index==1 and menu.find_child("PublicSkills",true,false).get_parsed_text().contains("仁德"),"long press goes directly to the right opponent's skill"):return
	await click(Vector2(25,265))
	var card=table._row.get_node("Hand_%d"%int(opt.card));await click(point(card));await frames()
	var target=table._layout_seats[int(opt.target)]
	if not ck(not target.disabled,"real card selection exposes legal target"):return
	await click(point(target.face_hit))
	if not ck(not menu.visible and table._target==int(opt.target) and sends==0,"selectable portrait is a target, not a shortcut or a premature submit"):return
	print("PC_PORTRAIT_ACTIONS_OK room_reference=",room_reference," skin=",sid," sounds=",sounds," path=",own._portrait.texture.resource_path)
	quit(0)

func _epic_flash(badge:Node2D)->void:
	# Observe the real elapsed-clock animation, without seeking a known good frame.
	var frames_seen:Dictionary={}
	var elapsed:=Time.get_ticks_msec()
	while Time.get_ticks_msec()-elapsed<410:
		await process_frame
		if badge._flash.visible and badge._flash.modulate.a>0:
			frames_seen[badge._flash.texture.resource_path]=true
	ck(frames_seen.size()>1,"epic atlas frames advance in the live picker")
