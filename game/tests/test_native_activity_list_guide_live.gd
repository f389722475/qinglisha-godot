extends "res://tests/test_native_demo_front.gd"
## One input-driven walkthrough verifies original fixed-list timing and Hulao modal behavior.
const View := preload("res://presentation/original_pc/front/activity_view.gd")
const Guide := preload("res://presentation/original_pc/front/hulao_guide_view.gd")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in args
			and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),"fresh Windows capture"):return
	create_timer(70.0).timeout.connect(func()->void:ck(false,"activity front proof timed out"))
	root.size=Vector2i(1360,768)
	app=(load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",18) or not await tap("EnterGame") or not await wait_for("login"):return
	if not await signin("activity-list-guide-034-fixture",PASS_A):return
	Prefs.live().choose_audio_level("effects",75)
	Prefs.live().set_audio_enabled("effects",true)
	AudioServer.add_bus()
	var bus:=AudioServer.get_bus_count()-1
	AudioServer.set_bus_name(bus,"ActivityCardCue")
	app._front_audio.effects.bus="ActivityCardCue"
	# Establish the real resource/texture load before timing the authored <600 ms
	# motion, especially on the first pipeline compilation in compatibility mode.
	Prefs.live().choose_motion("off")
	if not await tap("Event") or not await wait_for("activity"):return
	await frames(6)
	if not await tap("ActivityBack") or not await wait_for("lobby"):return
	Prefs.live().choose_motion("full")
	var event_at := _at(btn("Event"))
	_pointer(event_at,true);_pointer(event_at,false)
	if not ck(app.state=="activity","synchronous real click entered the activity"):return
	var view := app._activity_view as View
	var card := btn("HulaoActivity")
	var has_mid := btn("MidautumnActivity")!=null
	var tiger_offset := -129.5 if has_mid else 0.0
	if not ck(view._page=="list" and card.disabled and view._back.disabled and view._list_tween!=null,
			"list is in its real intro and invisible/transition controls cannot accept clicks"):return
	var samples:Array = []
	var slide := false
	var rock := false
	var chrome := false
	var blanked := false
	var loop_deadline:=Time.get_ticks_msec()+3000
	while view._list_tween!=null and Time.get_ticks_msec()<loop_deadline:
		var elapsed := view._list_elapsed
		var dx := card.position.x+card.size.x/2-view._area.get_center().x-tiger_offset
		samples.append([elapsed,dx,view._back_frame.position.y-view._area.position.y])
		if elapsed < 0.23 and dx>80.0:slide=true
		if elapsed > 0.26 and elapsed < 0.34 and dx< -0.5:rock=true
		if elapsed>0.41 and elapsed<0.59 and view._back_frame.position.y-view._area.position.y< -1.0:chrome=true
		if not blanked:
			var at := view.get_global_transform_with_canvas()*view._area.get_center()
			_pointer(at,true);_pointer(at,false)
			blanked=true
		if elapsed>0.15 and elapsed<0.4 and view._page!="list":
			ck(false,"input during list transition incorrectly left the list")
			return
		await process_frame
	proofs.append({"live_fixed_list_samples":samples})
	if not ck(slide and rock and chrome and view._list_tween==null and not card.disabled and not view._back.disabled
			and view._page=="list" and (card.position+card.size/2).is_equal_approx(view._area.get_center()+Vector2(tiger_offset,0)),
			"visible rightward-origin slide, overshoot, delayed chrome and timed unlock"):return
	await frames(4)
	var source := card.get_node("ActivityCardPicture") as TextureRect
	var title := card.get_node("ActivityCardTitle") as TextureRect
	proofs.append({"card_size":str(card.size),"picture_size":str(source.size),"position":str(source.position),
		"title_position":str(title.position),"paths":[source.texture.resource_path,title.texture.resource_path],
		"body_children":view._body.get_child_count(),"flipped":view._back_frame.flip_v,
		"back_x":view._back_frame.position.x,"back_x_expected":view._area.end.x-114.0})
	if not ck(card.size.is_equal_approx(Vector2(254,469)) and source.size.is_equal_approx(Vector2(288,427)) and source.position.is_equal_approx(title.position)
			and (source.position+source.size/2).is_equal_approx(card.size/2+Vector2(4,2))
			and source.texture.resource_path.ends_with("activity_mode_pic84.png")
			and title.texture.resource_path.ends_with("activity_mode_pic_title84.png")
			and view._body.get_child_count()==(2 if has_mid else 1) and card.get_child_count()==3 and view._back_frame.flip_v
			and absf(view._back_frame.position.x-(view._area.end.x-114.0))<0.08,
			"Tiger keeps historical 84/4 art and original right corner; fixed list has no fake arrows"):return
	await _draw("01-activity-fixed-card.png")
	var frame := card.get_node("ActivityCardFrame") as TextureRect
	var at := _at(card)
	var before: AudioStream = app._front_audio.effects.stream
	await mouse(at,true)
	if not ck(source.material==view._pressed_art and title.material==null and frame.material==null
			and app._front_audio.effects.stream==before and view._page=="list",
			"press brightens the actual portrait, not the frame/title, without audio or navigation"):return
	await _draw("01b-activity-portrait-pressed.png")
	var idle_image := Image.load_from_file(out.path_join("01-activity-fixed-card.png"))
	var held_image := Image.load_from_file(out.path_join("01b-activity-portrait-pressed.png"))
	var changed := 0
	var outside_changed := 0
	var portrait := Rect2i(source.get_global_transform_with_canvas().origin.floor(),
		source.get_global_transform_with_canvas().basis_xform(source.size).ceil()).grow(2)
	for y in range(0,idle_image.get_height(),4):
		for x in range(0,idle_image.get_width(),4):
			if idle_image.get_pixel(x,y)==held_image.get_pixel(x,y): continue
			if portrait.has_point(Vector2i(x,y)): changed+=1
			else: outside_changed+=1
	proofs.append({"changed_portrait_samples":changed,"changed_outside_samples":outside_changed})
	if not ck(changed>1500 and outside_changed==0,"framebuffer changes only in the portrait rectangle while held"):return
	_move_held(at+view.get_global_transform_with_canvas().basis_xform(Vector2(65,0)))
	_move_held(at)
	_pointer(at,false)
	await frames(3)
	if not ck(view._page=="list" and view._card_dragged and source.material==null
			and app._front_audio.effects.stream==before,
			"drag over 50 local pixels then release at the origin cancels opening and clears pressed art"):return
	if not await tap("HulaoActivity") or not ck(view._page=="hulao","real pointer opens room"):return
	var opening_cue: AudioStream=app._front_audio.effects.stream
	if not ck(opening_cue!=null and opening_cue.resource_path.ends_with("/HugeButtom.mp3") and app._front_audio.effects.playing,
			"valid release produces the original HugeButtom cue"):return
	var started := Time.get_ticks_msec()
	var peak := -200.0
	while Time.get_ticks_msec()-started<80:
		peak=maxf(peak,AudioServer.get_bus_peak_volume_left_db(bus,0))
		await process_frame
	proofs.append({"activity_cue_peak_db":peak})
	if not ck(peak>-75.0,"activity entrance cue produced samples on the Windows audio bus"):return
	loop_deadline=Time.get_ticks_msec()+5500
	while view._room_tween!=null and Time.get_ticks_msec()<loop_deadline:await process_frame
	var room: Control=view._body
	var film:=view._film
	var room_title:=view._title_spine
	var start:=btn("HulaoStart")
	var room_guide:=btn("HulaoGuide")
	if not ck(view._room_tween==null and film.is_playing() and room_title!=null,"room reveal complete with active native media"):return
	var opened_at:=film.stream_position
	if not await tap("HulaoGuide"):return
	var guide:=view._guide_layer as Guide
	if not ck(guide!=null and view._page=="hulao" and view._body==room and view._title_spine==room_title
			and view._film==film and film.is_playing() and film.stream_position>opened_at
			and room.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED
			and room.focus_behavior_recursive==Control.FOCUS_BEHAVIOR_DISABLED and view._back.disabled,
			"guide is a modal over the unchanged running background, title and room input"):return
	if not _geometry(view,guide,0):return
	await _draw("02-guide-first-modal-wide.png")
	var blank := view.get_global_transform_with_canvas()*(view._area.position+Vector2(22,22))
	var picture := _at(guide._picture)
	_pointer(picture,true); _pointer(blank,false)
	await frames(4)
	if not ck(view._guide_layer==guide,"content-origin drag to blank does not dismiss"):return
	if not await tap("HulaoGuideNext") or not _geometry(view,guide,1):return
	var cue: AudioStream=app._front_audio._tracks.get("TinyButton")
	if not ck(cue!=null and app._front_audio.effects.stream==cue,
			"the installed TinyButton cue is dispatched through the real frontend audio player"):return
	root.size = Vector2i(1024,768)
	await frames(9)
	if not ck(root.size==Vector2i(1024,768),"real 4:3 window") or not _geometry(view,guide,1):return
	await _draw("03-guide-second-modal-4x3.png")
	if not await tap("HulaoGuidePrevious") or not _geometry(view,guide,0):return
	if not await tap("HulaoGuideNext") or not await tap("HulaoGuideNext"):return
	if not ck(view._guide_layer==null and view._body==room and film.is_playing() and not view._back.disabled,
			"知道了 closes modal and restores same native room without a fresh entry"):return
	if not await tap("HulaoGuide") or not _geometry(view,view._guide_layer,0):return
	blank = view.get_global_transform_with_canvas()*(view._area.position+Vector2(22,22))
	_pointer(blank,true); _pointer(_at(start),false)
	await frames(5)
	if not ck(view._guide_layer==null and app.state=="activity" and not is_instance_valid(app._board)
			and view._body==room and not view._back.disabled,"blank-origin release over 开战 closes and cannot click through"):return
	if not await tap("HulaoGuide"):return
	Prefs.live().choose_motion("off")
	await frames(6)
	guide=view._guide_layer
	if not ck(guide!=null and not film.is_playing() and room.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED
			and view._back.disabled,"turning motion off mid-modal keeps the overlay and lock"):return
	_escape()
	await frames(5)
	if not ck(view._guide_layer==null and view._page=="hulao" and not view._back.disabled
			and root.gui_get_focus_owner()==room_guide,"Escape dismisses only guide and returns focus to its trigger"):return
	if not await tap("ActivityBack") or not ck(view._page=="list" and view._list_tween==null and not btn("HulaoActivity").disabled,
			"from the room the existing list returns settled"):return
	if not await tap("ActivityBack") or not await wait_for("lobby"):return
	if not await tap("Event") or not await wait_for("activity"):return
	view=app._activity_view
	if not ck(view._list_tween==null and not view._back.disabled and not btn("HulaoActivity").disabled,
			"fresh list with motion off has no hidden hit window"):return
	_write()
	print("NATIVE_ACTIVITY_LIST_GUIDE_PASS ",proofs.size())
	app.queue_free()
	await frames(20)
	quit(0)

func _geometry(view: View, guide: Guide, expected: int) -> bool:
	if not ck(guide!=null and guide.step==expected and guide.get_rect().is_equal_approx(view._area)
			and guide._shade.size.is_equal_approx(view._area.size) and is_equal_approx(guide._shade.color.a,0.75)
			and guide._title.size.is_equal_approx(Vector2(464,99)) and is_equal_approx(guide._rule.size.x,600.0)
			and guide._picture.size.is_equal_approx(Vector2(760,440)) and guide._next_button.size.is_equal_approx(Vector2(216,62))
			and guide._picture.texture.resource_path.ends_with("_0%d.png"%(expected+3))
			and guide._next_label.text==("继续" if expected==0 else "知道了")
			and guide._previous.visible==(expected>0),
			"native page %d uses authored primitives, source image and adaptive overlay"%expected):return false
	var stack := Rect2(guide._content.position+guide._title.position,guide._title.size)
	stack = stack.merge(Rect2(guide._content.position+guide._next_button.position,guide._next_button.size))
	return ck(is_equal_approx(stack.get_center().y,guide.size.y/2)
		and is_equal_approx(guide._title.size.y,guide._rule.position.y)
		and is_equal_approx(guide._rule.get_rect().end.y,guide._picture.position.y)
		and is_equal_approx(guide._picture.get_rect().end.y,guide._next_button.position.y)
		and (not guide._previous.visible or guide._previous.has_node("GuideUnderline")),
		"contiguous measured stack centered; previous is an underlined link")

func _at(button: Control) -> Vector2:
	return button.get_global_transform_with_canvas()*(button.size/2)

func _pointer(where: Vector2,down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = where
	event.global_position = where
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(event,true)

func _move_held(where: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position=where
	event.global_position=where
	event.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(event,true)

func _escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	root.push_input(event)
