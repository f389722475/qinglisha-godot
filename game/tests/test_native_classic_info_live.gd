extends "res://tests/test_native_demo_front.gd"
const Mode := preload("res://presentation/original_pc/front/classic_mode_view.gd")

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out),"isolated Windows front"):return
	create_timer(45).timeout.connect(func():ck(false,"classic information timeout"))
	root.size=Vector2i(1334,750)
	app=(load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login") or not await signin("classic-mode-info",PASS_A):return
	Prefs.live().choose_motion("off")
	Prefs.live().choose_audio_level("effects",75)
	Prefs.live().set_audio_enabled("effects",true)
	AudioServer.add_bus()
	var bus:=AudioServer.get_bus_count()-1
	AudioServer.set_bus_name(bus,"ClassicInfoCue")
	app._front_audio.effects.bus="ClassicInfoCue"
	if not await tap("Classic"):return
	var page := app._classic_view as Mode
	var book := page._book
	if not ck(page._info_scroll.size==Vector2(489,80) and page._info_icons==4
			and page._info_text.get_parsed_text().contains("1主2忠1内4反")
			and not page._info_text.get_parsed_text().contains("本地")
			and page.find_child("LocalModeHelp",true,false)==null,
			"8-player bottom uses the installed info and four authentic inline images"):return
	await _draw("01-army-info-strip.png")
	var help := btn("ModeHelp")
	var old_audio: AudioStream=app._front_audio.effects.stream
	await mouse(_at(help),true)
	var help_face:=help.get_child(0) as TextureRect
	if not ck(help_face.material is ShaderMaterial and help_face.material.shader==Mode.BRIGHTNESS
			and not book.visible and old_audio==app._front_audio.effects.stream,
			"help press brightens the original glyph without playing sound or opening"):return
	await mouse(Vector2(900,200),false)
	if not ck(help_face.material==null and not book.visible and old_audio==app._front_audio.effects.stream,
			"release outside cancels the question-mark button"):return
	if not await tap("ModeHelp"):return
	if not ck(book.visible and book.get_meta("mode_id")==15 and book.section==4
			and book._icon_count>20 and book._description.get_parsed_text().contains("8人军争身份模式")
			and book._frame.size==Vector2(808,520) and book._tab_texts[1].text=="军争卡组"
			and page._inner.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED,
			"original independent CardBook desc, source inline images and modal lock"):return
	var cue: AudioStream=app._front_audio.effects.stream
	if not ck(cue!=null and cue.resource_path.ends_with("/TinyButton.mp3") and app._front_audio.effects.playing,
			"valid question release dispatches TinyButton"):return
	var until:=Time.get_ticks_msec()+90
	var peak:=-200.0
	while Time.get_ticks_msec()<until:
		peak=maxf(peak,AudioServer.get_bus_peak_volume_left_db(bus,0))
		await process_frame
	proofs.append({"question_cue_peak_db":peak})
	if not ck(peak>-75.0,"TinyButton reaches the WASAPI bus"):return
	await _draw("02-army-rule-modal.png")
	if not await tap("ClassicBookCardTab") or not ck(_total(book._stock)==160 and book._cards.visible,
			"military book tab shows the base printed card counts"):return
	await _draw("03-army-card-book.png")
	var outside:=Vector2(80,55)
	await mouse(_at(book._cards),true)
	await mouse(outside,false)
	if not ck(book.visible,"content-origin drag cannot dismiss the book"):return
	await click_here(_at(btn("Entry_5")))
	if not ck(not book.visible and page.active_entry==Mode.IDENTITY and not is_instance_valid(app._board),
			"clicking outside dismisses only, never clicks through to another tab"):return
	if not await tap("Section_standard5") or not await tap("ModeHelp") or not await tap("ClassicBookCardTab"):return
	if not ck(book._tab_texts[1].text=="标准卡组" and _total(book._stock)==108,
			"standard changes the tab and inventory instead of reusing Army counts"):return
	root.size=Vector2i(1600,720)
	await frames(7)
	if not ck(book.get_rect().is_equal_approx(page._visible_area) and book._shade.size==book.size
			and (book._book.position+book._book.size/2).is_equal_approx(book.size/2),
			"live wide viewport recenters the book and covers the entire visible area"):return
	_escape()
	if not ck(not book.visible and help.has_focus() and app.state=="classic","Escape closes only the book and restores focus"):return
	if not await tap("Entry_6"):return
	await frames(6)
	var sc:=page._info_scroll
	if not ck(page.selected_key=="army_high" and page._info_text.get_content_height()>sc.size.y,
			"long original Highness info actually overflows the 80 px viewport"):return
	var at:=_at(sc)
	await mouse(at,true)
	await mouse(at-Vector2(0,70),false)
	if not ck(sc.scroll_vertical>0 and page.selected_key=="army_high","vertical drag scrolls within the strip only"):return
	await _draw("04-highness-strip-scrolled.png")
	if not await tap("Section_duel_high") or not ck(sc.scroll_vertical==0 and page._info_icons==2,
			"switching section resets scroll and loads its own info/marks"):return
	await create_timer(0.50).timeout
	if not await tap("Entry_14"):return
	if not ck(page.selected_key=="country_local" and not page._info_panel.visible and not help.visible
			and not btn("StartGame").disabled,"local-only Country has no manufactured source copy and remains runnable"):return
	if not await tap("Section_country_standard") or not await tap("ModeHelp"):return
	if not ck(book.visible and book._description.get_parsed_text().contains("国战")
			and btn("ClassicBookCardTab").visible and btn("StartGame").disabled,
			"source Country rules and cardbook are present without enabling an unsupported room"):return
	_escape()
	_write()
	print("PC_CLASSIC_INFO PASS ",proofs.size())
	app.queue_free()
	await frames(20)
	quit()


func _total(pool: Control) -> int:
	var total:=0
	if is_instance_valid(pool):
		for child: Node in pool.get_children():
			total+=int(child.get_meta("stock_count",0))
	return total


func _at(button: Control) -> Vector2:
	return button.get_global_transform_with_canvas()*(button.size/2)


func _escape() -> void:
	for down: bool in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=KEY_ESCAPE
		event.pressed=down
		root.push_input(event,true)
