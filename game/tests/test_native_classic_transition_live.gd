extends "res://tests/test_native_demo_front.gd"
const Mode := preload("res://presentation/original_pc/front/classic_mode_view.gd")

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out),"isolated Windows classic route"):return
	create_timer(40).timeout.connect(func()->void:ck(false,"classic transition timeout"))
	root.size=Vector2i(1600,720)
	app=(load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login") or not await signin("classic-motion-visual",PASS_A):return
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("effects",75)
	Prefs.live().set_audio_enabled("effects",true)
	AudioServer.add_bus()
	var bus:=AudioServer.get_bus_count()-1
	AudioServer.set_bus_name(bus,"ClassicModeCue")
	app._front_audio.effects.bus="ClassicModeCue"
	if not await tap("Classic"):return
	var page: Mode=app._classic_view
	var start := btn("StartGame")
	var intro_length := page._creation.get_animation(&"entrance").length
	if not ck(page._creation_art.visible and page._creation.is_playing()
			and is_equal_approx(intro_length,40.0/60.0) and start.disabled
			and not page._animated_start.visible and not page._base_start.visible
			and page.find_child("StartAvailability",true,false)==null,
			"native start intro runs up to its authored frame-40 handoff, with real input disabled"):return
	var cue_before: AudioStream=app._front_audio.effects.stream
	await click_here(_at(start))
	if not ck(app.state=="classic" and not page._press_start.visible and not is_instance_valid(app._board)
			and app._front_audio.effects.stream==cue_before,
			"press/release during the intro makes no match, mask or extra cue"):return
	var startup_frames: Array = []
	while page._creation.is_playing():
		var elapsed := page._creation.current_animation_position
		startup_frames.append(elapsed)
		if elapsed>=22.0/60.0 and elapsed<0.54: break
		await process_frame
	if not ck(page._creation.is_playing() and not startup_frames.is_empty()
			and page._creation_art.get_node("zhan").visible,"the source frame-22 glyph has appeared during creation"):return
	if not ck(start.disabled,"held press begins while the original button is still disabled"):return
	await mouse(_at(start),true)
	if not ck(not page._press_start.visible and app.state=="classic","starting the hold cannot show the normal-button press mask"):return
	await _draw("00a-start-native-creation.png")
	await wait_classic_start_entrance()
	if not ck(not page._creation_art.visible and page._animated_start.visible and not start.disabled
			and page._idle.is_playing(),"authored handoff activates idle and the same real button"):return
	await mouse(_at(start),false)
	if not ck(app.state=="classic" and not is_instance_valid(app._board) and not page._press_start.visible,
			"a press that began in the intro cannot become a click just by holding until handoff"):return
	await _draw("00b-start-native-idle.png")
	await mouse(_at(start),true)
	if not ck(page._press_start.visible and page._press_start.material==page._press_start.get_child(0).material
			and page._press_start.material.shader==Mode.BRIGHTNESS and app.state=="classic"
			and app._front_audio.effects.stream==cue_before,"real press shows native bright mask art without starting or playing a guessed cue"):return
	await _draw("00c-start-native-pressed.png")
	await mouse(Vector2(30,50),false)
	if not ck(not page._press_start.visible and app.state=="classic" and app._front_audio.effects.stream==cue_before,
			"outside release clears only the mask; no match or extra cue"):return
	var during := Image.load_from_file(out.path_join("00a-start-native-creation.png"))
	var idle := Image.load_from_file(out.path_join("00b-start-native-idle.png"))
	var mask := Image.load_from_file(out.path_join("00c-start-native-pressed.png"))
	var rect := Rect2i(start.get_global_rect())
	var n_motion := _pixel_count(during,idle,rect)
	var n_mask := _pixel_count(idle,mask,rect)
	proofs.append({"intro_seconds":intro_length,"changed_creation_samples":n_motion,"changed_press_samples":n_mask})
	if not ck(n_motion>250 and n_mask>250,"start surface changes in rendered pixels in both transition and press"):return
	if page._enter and page._enter.is_running(): await page._enter.finished
	for id: int in [Mode.COUNTRY,Mode.FREE,Mode.HIGHNESS,Mode.IDENTITY]:
		# The native tab debounce is measured from input, not from end of tween.
		await create_timer(0.10).timeout
		var hit:=btn("Entry_"+str(id))
		var at:=hit.get_global_transform_with_canvas()*(hit.size*0.5)
		await click_here(at)
		if not ck(page.active_entry==id and page._enter.is_running() and page._inner.modulate.a<1.0
				and page._inner.scale.x>=0.7 and page._inner.scale.x<1.1 and page._title_echo!=null,
				"tab %d shows the native in-between panel scale, alpha and title echo"%id):return
		var source: AudioStreamMP3=app._front_audio.effects.stream
		if not ck(source!=null and source.resource_path.ends_with("/classic/Label.mp3") and app._front_audio.effects.playing,
				"tab %d triggered the native Label cue through the real front audio player"%id):return
		var started:=Time.get_ticks_msec()
		var peak:=-200.0
		while Time.get_ticks_msec()-started<80:
			peak=maxf(peak,AudioServer.get_bus_peak_volume_left_db(bus,0))
			await process_frame
		if not ck(peak>-75.0,"actual tab cue at Windows audio bus"):return
		if id==Mode.COUNTRY: await _draw("01-panel-in-motion.png")
		var a:=page._section_column.get_child(0) as Button
		var b:=page._section_column.get_child(1) as Button
		var limit:=Time.get_ticks_msec()+350
		while a.position.x==b.position.x and Time.get_ticks_msec()<limit: await process_frame
		if not ck(a.position.x>b.position.x and b.position.x<page._section_targets[b].x,
				"tab %d sections move separately from the left, first one leads"%id):return
		if id==Mode.COUNTRY: await _draw("02-staggered-left-controls.png")
		if page._enter.is_running(): await page._enter.finished
		if not ck(page._inner.scale==Vector2.ONE and is_equal_approx(page._inner.modulate.a,1.0)
				and a.position==page._section_targets[a] and b.position==page._section_targets[b],
				"tab %d restores exact final layout/hit boxes"%id):return
	await wait_classic_start_entrance()
	if not ck(page._idle.is_playing() and page._animated_start.visible and not page._start.disabled,
			"8-player route resumes the original KZchixu idle clip"):return
	await _draw("03-settled-native-layout.png")
	if not await tap("Section_standard5"):return
	if not ck(page.selected_key=="standard5" and page._title_fade.is_running() and page._start.disabled,
			"changing only the section uses the native title echo without an invented panel transition"):return
	if not ck(page._base_start.visible and not page._creation_art.visible and not page._animated_start.visible
			and page._base_start.get_child(0).material.get_shader_parameter("disabled_tone"),
			"unavailable section stays in the authored gray fallback, not either clip"):return
	if not await tap("Section_army8"):return
	if not ck(page._creation.is_playing() and page._start.disabled,"switching back to a runnable section performs a fresh native creation"):return
	if not await tap("Section_standard5"):return
	await create_timer(0.70).timeout
	if not ck(page._start.disabled and page._base_start.visible and not page._creation.is_playing(),
			"changing section during intro cancels the obsolete handoff and keeps Start inactive"):return
	if not await tap("Section_army8"):return
	Prefs.live().choose_motion("off")
	if not ck(not page._creation.is_playing() and not page._creation_art.visible
			and page._base_start.visible and not page._start.disabled and not page._idle.is_playing(),
			"turning motion off resolves the active entrance immediately to the usable static button"):return
	await create_timer(0.50).timeout
	if not await tap("Entry_14"):return
	if not ck(page.active_entry==Mode.COUNTRY and not page._enter.is_running() and page._title_echo==null
			and page._inner.modulate.a==1.0 and page._inner.scale==Vector2.ONE and not page._idle.is_playing()
			and app._front_audio.effects.playing,"motion off settles visuals immediately but still plays the original button cue"):return
	_write()
	print("PC_CLASSIC_TRANSITION PASS ",proofs.size())
	quit()

func _at(button: Control) -> Vector2:
	return button.get_global_transform_with_canvas()*(button.size/2)

func _pixel_count(first: Image, second: Image, bounds: Rect2i) -> int:
	var count := 0
	var region := bounds.intersection(Rect2i(Vector2i.ZERO,first.get_size()))
	for y in range(region.position.y,region.end.y,4):
		for x in range(region.position.x,region.end.x,4):
			if first.get_pixel(x,y)!=second.get_pixel(x,y): count+=1
	return count

