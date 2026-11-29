extends "res://tests/test_native_demo_front.gd"
## Answer provenance: installed route 58/3, config visibility 3/4/7, no game.
var room: Control


func _run() -> void:
	create_timer(35).timeout.connect(func(): ck(false,"native landlord room timeout"))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(), "isolated Windows blank evidence directory"):return
	root.size=Vector2i(1334,750)
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	app=scene.instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login") or not await signin("happyfight-room-030",PASS_A):return
	await frames(8)
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("effects",75)
	Prefs.live().set_audio_enabled("effects",true)
	AudioServer.add_bus()
	var bus:=AudioServer.get_bus_count()-1
	AudioServer.set_bus_name(bus,"LandlordRoomCue")
	app._front_audio.effects.bus="LandlordRoomCue"
	if not await tap("Landlord"):return
	room = app._overlay.get_node_or_null("NativeLandlordRoom") if is_instance_valid(app._overlay) else null
	if not ck(is_instance_valid(room), "actual hall button opens independent room"):return
	var section_tabs := room.get_node("RoomControls/SectionButtons")
	if not ck(room._motion!=null and room._room.modulate.a<1.0 and room._room.scale.x>=0.7
			and not is_instance_valid(room._title_flash) and room._title.modulate.a==0.0
			and room._start_layer.modulate.a==0.0, "the first entrance scales/fades the panel before drawing the title or start layer"):return
	var samples: Array = []
	var overshoot := false
	var flash := false
	var deadline:=Time.get_ticks_msec()+1800
	while room._motion!=null and Time.get_ticks_msec()<deadline:
		var echo: Control = room._title_flash
		samples.append([room._motion.get_total_elapsed_time(),room._room.scale.x,room._room.modulate.a,
			room._start_layer.modulate.a,echo.scale.x if is_instance_valid(echo) else 0.0])
		overshoot = overshoot or room._room.scale.x>1.01
		if is_instance_valid(echo) and not flash:
			flash = (echo.get_child_count()==3 and room._room.scale.is_equal_approx(Vector2.ONE)
				and room._title.modulate.a==1.0 and room._start_layer.modulate.a<1.0
				and room._start_layer.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED)
			if flash: await _draw("00-second-beat.png")
		await process_frame
	proofs.append({"entrance_samples": samples})
	if not ck(overshoot and flash and room._motion==null and room._title_flash==null
			and room._room.scale==Vector2.ONE and room._start_layer.modulate.a==1.0
			and room._start_layer.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_INHERITED,
			"both beats rendered, temporary title cleared and final controls unlocked"):return
	if not ck(section_tabs.get_child_count()==3 and btn("Section2")==null and btn("Section5")==null
			and btn("Section6")==null and _section(3,55,5,true) and btn("LandlordStart").disabled,
			"native default room 58/3 Rule55, no hidden sections and official Start disabled"):return
	if not ck(_textured("RoomBackdrop","lobby_bg.jpg") and _textured("ActivityTitle5","lobby_activityname5.png"),
			"mounted original lobby background and actual default mode title art"):return
	var plate := room._room.get_node("NativePartPlate") as NinePatchRect
	var start := btn("LandlordStart")
	var gray := start.get_child(0).material as ShaderMaterial
	if not ck(plate.texture.resource_path.ends_with("/pub_inner_bg.png") and plate.size==Vector2(1200,600)
			and room._section_card.get_rect()==Rect2(117,98,900,554)
			and (start.position+start.size/2)==Vector2(1122,375)
			and gray.get_shader_parameter("disabled_tone")==true and start.get_child(1).material==gray
			and room.find_child("SectionRule",true,false)==null,
			"stock geometry, grayscale fallback and no fabricated room caption"):return
	await _draw("01-default-ordinary.png")

	await click_here(btn("LandlordStart").get_global_rect().get_center())
	if not ck(not is_instance_valid(app._board) and app._overlay.name=="LocalLandlordRoom", "disabled Start creates no fake match/board"):return
	var next_tab := btn("Section4")
	var tab_face := next_tab.get_node("SectionTabFace") as TextureRect
	var prev_cue: AudioStream = app._front_audio.effects.stream
	await mouse(next_tab.get_global_transform_with_canvas()*(next_tab.size/2),true)
	if not ck(tab_face.material==room._press_tone and room.selected_section==3 and app._front_audio.effects.stream==prev_cue,
			"holding the tab uses the native face filter without switching or dispatching audio"):return
	await mouse(Vector2(800,230),false)
	if not ck(tab_face.material==null and room.selected_section==3 and app._front_audio.effects.stream==prev_cue,
			"release outside cancels the tab and clears its filter"):return
	if not await tap("Section4"):return
	if not ck(room.selected_section==4 and room._room.scale==Vector2.ONE and room._room.modulate.a==1.0
			and is_instance_valid(room._title_flash) and room._start_layer.modulate.a<1.0,
			"section switches enter the title/start beat without replaying the panel entrance"):return
	var cue: AudioStream = app._front_audio.effects.stream
	if not ck(cue!=null and cue.resource_path.ends_with("/Label.mp3") and app._front_audio.effects.playing,
			"section release dispatches the source Label cue"):return
	var started := Time.get_ticks_msec()
	var peak := -200.0
	while Time.get_ticks_msec()-started<80:
		peak=maxf(peak,AudioServer.get_bus_peak_volume_left_db(bus,0))
		await process_frame
	proofs.append({"section_cue_peak_db":peak})
	if not ck(peak>-75.0,"section cue produced samples on the Windows audio bus"):return
	if room._motion!=null: await room._motion.finished
	if not ck(_section(4,35,11,false) and btn("LandlordStart").disabled, "Supreme changes source backdrop, rule and controls independently"):return
	root.size = Vector2i(1728,720)
	await frames(7)
	var back := btn("Close").get_global_rect()
	proofs.append({"corner": str(back), "root_pixels": str(root.size), "visible_stage": str(app.size), "scale": app._stage.scale.x})
	if not ck(absf(back.end.x-app.size.x)<1 and absf(back.position.y)<1,"return remains anchored on ultrawide real viewport"):return
	await _draw("02-supreme-wide.png")
	var help := btn("LandlordHelp")
	var help_art := help.get_child(0) as TextureRect
	await mouse(help.get_global_transform_with_canvas()*(help.size/2),true)
	if not ck(help_art.material==room._press_tone and not room.get_node("LandlordRules").visible,
			"the real question-mark press is bright while its guide remains closed"):return
	await mouse(Vector2(1150,390),false)
	if not ck(help_art.material==null and not room.get_node("LandlordRules").visible,"outside release closes no page and clears the question mark filter"):return
	if not await tap("LandlordHelp") or not ck(room.get_node("LandlordRules").visible and room.selected_section==4,
			"help reflects selected room without starting a match"):return
	await _escape()
	if not ck(not room.get_node("LandlordRules").visible and room.selected_section==4 and btn("Section4").has_focus(),
			"Escape closes help and restores actual selected tab focus"):return
	if not await tap("Section7"):return
	await create_timer(0.24).timeout
	if not ck(_section(7,70,5,false),"time room is separate Rule70 and only previews"):return
	if not await tap("Section3"):return
	await create_timer(0.24).timeout
	if not await tap("LandlordPractice"):return
	if not ck(_visible_bids()==[1,2,3] and not room.get_node("RoomControls").visible,
			"actual first actor receives original 1/2/3 buttons and no pass"):return
	await _draw("03-first-bid.png")
	var first := btn("Bid_3").get_global_rect().get_center()
	await mouse(first,true)
	if not ck(_visible_bids()==[1,2,3] and room._round.view_for(0).highest_bid==0,"press is not submission"):return
	await mouse(Vector2(870,240),false)
	if not ck(_visible_bids()==[1,2,3] and room._round.view_for(0).highest_bid==0,"release away cancels without bidding"):return
	if not await tap("Bid_3") or not ck(_resolved(0,3) and _visible_bids().is_empty(), "real 3x click becomes local landlord immediately"):return
	await _draw("04-landlord-result.png")
	if not await tap("BidCase1") or not ck(_visible_bids().is_empty(),"other acting practice seat does not offer controls"):return
	if not await _wait_bids([0,2,3]):return
	if not await tap("Bid_2") or not await _wait_resolved(0,2):return
	if not await tap("BidCase2") or not await _wait_bids([0,3]):return
	root.size=Vector2i(1024,768)
	await frames(7)
	await _draw("05-two-options-4x3.png")
	if not await tap("Bid_0") or not await _wait_resolved(1,2):return
	Prefs.live().choose_motion("off")
	if not await tap("BidCase1") or not ck(_visible_bids().is_empty(),"restarting snapshots invalidates old buttons"):return
	var old_room := room
	await _escape()
	await create_timer(0.55).timeout
	if not ck(room==old_room and room.get_node("RoomControls").visible and not room.get_node("LandlordBidPractice").visible
			and room._round.view_for(0).active_seat==-1 and _visible_bids().is_empty(), "leaving practice invalidates pending local bid callback"):return
	if not await tap("Close") or not ck(not is_instance_valid(app._overlay) and app.state=="lobby" and not is_instance_valid(app._board)
			and not app.accounts.current.progress.has("landlord"), "return to actual hall without board, award or progress"):return
	if not await tap("Landlord") or not ck(app._overlay.find_child("Section3",true,false).get_meta("selected")
			and app._overlay.find_child("TitleFlash",true,false)==null, "re-entry restores default section and motion off removes flash"):return
	await _escape()
	if not ck(not is_instance_valid(app._overlay),"Escape from root room returns to lobby"):return
	_write()
	print("NATIVE_LANDLORD_ROOM_PREVIEW_PASS ", proofs.filter(func(value): return value.has("check")).size())
	app.queue_free()
	await frames(20)
	quit()


func _section(id: int, rule: int, bg: int, playable_exercise: bool) -> bool:
	var b := btn("Section%d"%id)
	var hit := b.get_node_or_null("SectionTabFace") as TextureRect
	return (room.selected_section==id and b.get_meta("selected") and is_instance_valid(hit.texture)
		and hit.texture.resource_path.ends_with("mode_sec_bg_on.png")
		and room.get_meta("mode_id")==58 and room.get_meta("rule_id")==rule
		and _textured("SectionArt","table_activity_bg%d.png"%bg)
		and btn("LandlordPractice").is_visible_in_tree()==playable_exercise)



func _textured(id: String, file: String) -> bool:
	var node := room.find_child(id,true,false) as TextureRect
	return is_instance_valid(node) and is_instance_valid(node.texture) and node.texture.resource_path.ends_with(file)


func _visible_bids() -> Array[int]:
	var values: Array[int] = []
	for i in 4:
		var b := btn("Bid_%d"%i)
		if is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled:
			values.append(i)
	return values


func _resolved(winner: int, bid: int) -> bool:
	var state: Dictionary = room._round.view_for(0)
	return state.active_seat==-1 and state.landlord_seat==winner and state.highest_bid==bid


func _wait_bids(values: Array[int]) -> bool:
	var cutoff := Time.get_ticks_msec()+3000
	while _visible_bids()!=values and Time.get_ticks_msec()<cutoff:
		await process_frame
	return ck(_visible_bids()==values,"exact legal choices for current actual bid: "+str(values))


func _wait_resolved(winner: int, bid: int) -> bool:
	var cutoff := Time.get_ticks_msec()+3000
	while not _resolved(winner,bid) and Time.get_ticks_msec()<cutoff:
		await process_frame
	return ck(_resolved(winner,bid) and _visible_bids().is_empty(),"highest bid or 3x wins in chosen exercise")


func _escape() -> void:
	var event:=InputEventKey.new()
	event.keycode=KEY_ESCAPE
	event.pressed=true
	root.push_input(event,true)
	event=InputEventKey.new()
	event.keycode=KEY_ESCAPE
	root.push_input(event,true)
	await frames(4)
