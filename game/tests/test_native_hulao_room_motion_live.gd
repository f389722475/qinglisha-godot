extends "res://tests/test_native_demo_front.gd"
## Real desktop framing, source media progress, native Spine poses and interaction lifecycle.
const Film := preload("res://presentation/original_pc/front/hulao_room_film.gd")
const View := preload("res://presentation/original_pc/front/activity_view.gd")
const Spine := preload("res://presentation/original_pc/front/hulao_room_spine.gd")

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),"real Windows, empty local capture fixture"):return
	create_timer(55.0).timeout.connect(func()->void:ck(false,"the room motion walkthrough timed out"))
	root.size=Vector2i(1360,768)
	AudioServer.set_bus_mute(0,true)
	var sc: PackedScene=load(ProjectSettings.get_setting("application/run/main_scene"))
	app=sc.instantiate()
	root.add_child(app)
	if not await wait_for("welcome",18.0) or not await tap("EnterGame") or not await wait_for("login"):return
	if not await signin("hulao-room-motion-026-fixture",PASS_A) or not await tap("Event") or not await wait_for("activity"):return
	var view:=app._activity_view as View
	var film:=view._film as Film
	if not ck(not film.visible and not film.is_playing() and film.stream==null,"activity list stays on unallocated still"):return
	Prefs.live().choose_motion("full")
	# The retail fixed-list animation initially locks the real pointer hit.
	await create_timer(0.67).timeout
	if not await tap("HulaoActivity"):return
	var entered:=Time.get_ticks_msec()
	if not ck(view._page=="hulao" and film.visible and film.is_playing() and film.loop and film.stream.resource_path.ends_with("/lobby-bg-loop.ogv"),
			"existing activity opens the real built native room clip"):return
	if not ck(view._body.modulate.a<0.01 and view._back.disabled
			and view._body.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED,"intro does not allow blind clicks on invisible controls"):return
	if not ck(_fits(film,view._area),"normal window covers with original aspect"):return
	var title:=view._title_spine as Spine
	var start:=view._single_spine as Spine
	if not ck(title!=null and start!=null and title.state!=null and start.state!=null
			and title._pages.size()==2 and start._pages.size()==2 and not view._title_image.visible
			and title.supports_track_events() and start.supports_track_events()
			and is_equal_approx(title.duration,179.0/30.0) and is_equal_approx(start.duration,242.0/30.0),
			"both original two-page Spine rigs bind to the real 3.6 evaluator"):return
	proofs.append({"native_title_seconds":title.duration,"native_button_seconds":start.duration,
		"source_loop_position_at_enter":film.stream_position})
	var title_samples:Dictionary={}
	var single_samples:Dictionary={}
	title.pose_sampled.connect(func(packet: Array,paged: bool)->void:
		if paged: title_samples[hash(var_to_bytes(packet))]=true)
	start.pose_sampled.connect(func(packet: Array,paged: bool)->void:
		if paged: single_samples[hash(var_to_bytes(packet))]=true)
	if not await _at(entered,650):return
	var first:=await _patch()
	await _draw("01-room-video-before-ui.png")
	if not await _at(entered,1980):return
	var second:=await _patch()
	if not ck(not first.is_empty() and not second.is_empty() and first!=second and film.stream_position>1.4
			and view._body.modulate.a<0.01,"changing room background pixels before the authored UI delay"):return
	if not await _at(entered,2690):return
	if not ck(view._body.modulate.a>0.1 and view._body.modulate.a<0.85
			and is_equal_approx(view._body.modulate.a,view._back.modulate.a),"delayed reveal is progressing linearly"):return
	await _draw("02-room-ui-partial-fade.png")
	if not await _at(entered,3280):return
	if not ck(view._room_tween==null and is_equal_approx(view._body.modulate.a,1.0) and not view._back.disabled
			and not view._back_frame.flip_h and view._back_frame.flip_v
			and title_samples.size()>5 and single_samples.size()>5,"full control interactivity and changing native tracks"):return
	await _draw("03-room-authored-title-and-button.png")
	root.size=Vector2i(1024,768)
	await frames(10)
	var anchor:=view._body.get_node("HulaoTitleArea") as Control
	var go:=btn("HulaoStart")
	if not ck(root.size==Vector2i(1024,768) and _fits(film,view._area)
			and anchor.position==view._area.position
			and (go.position+go.size/2).is_equal_approx(view._area.end-Vector2(300,288))
			and go.size==Vector2(254,229)
			and is_equal_approx(view._back_frame.position.x,view._area.end.x-114.0)
			and ((go.get_child(0) as TextureRect).texture as Texture2D).resource_path.ends_with("/img_hlg_kaizhan.png")
			and start.position.is_equal_approx(go.size/2+Vector2(15,0)) and film.stream_position>2.5,
			"4:3 cover/left title/L302 right button/15px Spine offset; resize does not restart video"):return
	var before:=film.stream_position
	if not await tap("HulaoGuide") or not ck(view._page=="hulao" and view._guide_layer!=null and film.is_playing() and film.stream_position>=before,"guide retains the existing room playback, no new or audible film"):return
	await _draw("04-native-guide-over-continuous-room.png")
	var cancel := InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	root.push_input(cancel)
	await frames(4)
	if not ck(view._guide_layer==null and view._page=="hulao" and view._room_tween==null,"guide back does not replay entry"):return
	go=btn("HulaoStart")
	var loop_seen:=false
	var prev:=film.stream_position
	var wrap_deadline:=Time.get_ticks_msec()+7500
	while Time.get_ticks_msec()<wrap_deadline:
		await process_frame
		var pos:=film.stream_position
		if pos<0.7 and prev>7.4:
			loop_seen=true
			proofs.append({"wrap_from":prev,"wrap_to":pos})
			break
		prev=pos
	if not ck(loop_seen and film.is_playing() and film.visible,"the original ~8.375s room stream loops in the real framebuffer"):return
	Prefs.live().choose_motion("reduced")
	await frames(6)
	if not ck(not film.is_playing() and not film.visible and view._title_image.visible and view._title_spine==null
			and view._single_spine==null and go.is_visible_in_tree() and not go.disabled,
			"reduced motion stops decoding and removes rigs; keeps the room usable"):return
	Prefs.live().choose_motion("off")
	await frames(4)
	if not ck(view._room_tween==null and view._body.modulate.a==1.0 and view._paper.texture.resource_path.ends_with("/img_hlg_bg.jpg")
			and not film.is_playing(),"off shows original static room without an imposed delay"):return
	await _draw("05-original-still-fallback-4x3.png")
	if not await tap("ActivityBack") or not ck(view._page=="list" and not film.is_playing(),"leaving room stops decoding"):return
	Prefs.live().choose_motion("full")
	if not await tap("HulaoActivity") or not ck(view._room_tween!=null,"each fresh detail entry uses the source reveal"):return
	Prefs.live().choose_motion("off")
	if not ck(view._room_tween==null and not view._back.disabled and not film.is_playing(),
			"switching motion off mid-reveal cancels the wait and restores controls immediately"):return
	if not await tap("ActivityBack") or not await tap("ActivityBack") or not await wait_for("lobby"):return
	if not ck(not is_instance_valid(view) and not is_instance_valid(film),"return to hall destroys the media owners"):return
	_write()
	print("NATIVE_HULAO_ROOM_MOTION_PASS ",proofs.size())
	app.queue_free()
	await frames(20)
	quit(0)

func _at(start: int, elapsed: int) -> bool:
	while Time.get_ticks_msec()-start < elapsed:await process_frame
	return ck(Time.get_ticks_msec()-start<elapsed+220,"sampled at authored room time %dms"%elapsed)

func _patch() -> PackedByteArray:
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	return image.get_region(Rect2i(1070,80,155,173)).get_data() if image!=null else PackedByteArray()

func _fits(film: Film, area: Rect2) -> bool:
	return is_equal_approx(film.size.aspect(),Film.PIXELS.aspect()) and film.get_rect().get_center().is_equal_approx(area.get_center()) 		and film.size.x+0.05>=area.size.x and film.size.y+0.05>=area.size.y
