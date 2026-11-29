extends "res://tests/test_native_demo_front.gd"
## One production front-to-table run. Do not pause or replace VisualLoads.
const Prepare := preload("res://presentation/original_pc/front/army_prepare.gd")
const Native := preload("res://presentation/original_pc/table/standard_skin_portrait.gd")
const SkinCatalog := preload("res://appearance/pc_skin_catalog.gd")

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out), "isolated Windows production entry"): return
	create_timer(52.0).timeout.connect(func() -> void: ck(false, "integration deadline"))
	root.size = Vector2i(1800, 950)
	var cap := AudioEffectCapture.new()
	cap.buffer_length = 1.0
	AudioServer.add_bus()
	var idx := AudioServer.get_bus_count()-1
	AudioServer.set_bus_name(idx, "IntegrationFrontBGM")
	AudioServer.add_bus_effect(idx, cap)
	app = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome", 12.0): return
	var music: AudioStreamPlayer = app._front_audio.music
	music.bus = "IntegrationFrontBGM"
	if not ck(music.stream is AudioStreamOggVorbis and music.stream.resource_name == "welcome-186"
			and music.playing and not music.stream_paused, "new account opening uses the original early Demo theme soundtrack"): return
	if not await _audible(cap): return
	if not await tap("EnterGame") or not await wait_for("login") or not await signin("demo-integration-qa", PASS_A): return
	if not ck(music.stream is AudioStreamMP3 and music.stream.resource_path.is_empty()
			and music.stream == app._front_audio._lobby_music and music.playing,
			"lobby switches to the independent native MP3, not the theme film"): return
	if not await _audible(cap): return
	var rail: Control = app._hall.find_child("HallBadgeReference", true, false)
	var motion: Node2D = rail.find_child("HallBadge_12", true, false).get_node_or_null("NativePackBadgeMotion")
	if not ck(motion != null and motion.is_processing()
			and rail.find_children("NativePackBadgeMotion", "", true, false).size() == 16
			and rail.find_child("HallBadge_15", true, false).get_node_or_null("NativePackBadgeMotion") == null,
			"only the sixteen source-configured base catalogue badges mount Spine, standard base stays unchanged"): return
	var tick: float = motion.elapsed
	await create_timer(0.2).timeout
	if not ck(motion.elapsed > tick, "visible lobby badge advances without hover"): return
	await _draw("01-native-lobby-badges.png")
	Prefs.live().choose_motion("off")
	if not ck(not motion.visible and not motion.is_processing(), "global motion off preserves the static badge and pauses Spine"): return
	Prefs.live().choose_motion("full")
	if not await tap("HallBadge_12") or not ck(app._overlay.find_children("NativePackBadgeMotion", "", true, false).size() == 16,
			"personal info uses the same authored badge animations"): return
	if not await tap("ProfileBadgeBack"): return
	var back := InputEventKey.new()
	back.keycode = KEY_ESCAPE
	back.pressed = true
	root.push_input(back, true)
	await frames(5)
	if not ck(app._overlay == null, "profile exits through normal Escape route"): return
	if not await tap("Classic") or not await tap("Section_army8"): return
	var pinned: Array[Resource] = []
	for rel in [Prepare.BOARD, Prepare.BACK, Prepare.FRAME, "original_pc/army_draft/game_chr_bg_selectable.png",
			"original_pc/army_draft/game_sel_chr_list_header.png", "original_pc/army_draft/change_chr_free.png"]:
		pinned.append(load(Prepare.Art.path_for(rel)))
	if not await tap("StartGame"): return
	var prep := app._board._screen as Prepare
	await create_timer(0.55).timeout
	if not ck(prep.stage == "preparing" and prep._resources.size() == pinned.size()
			and prep._match_caption.visible and prep._tip.visible and prep._timeline.is_playing()
			and prep._audio.stream.resource_path.is_empty() and prep._audio.playing,
			"real cached loads complete while the preparation word, wheel, tip and audio are still observable"): return
	await _draw("02-hot-cache-matching.png")
	var until := Time.get_ticks_msec()+1800
	var observed_one := false
	while prep.stage == "preparing" and Time.get_ticks_msec()<until:
		observed_one = observed_one or prep._seconds_drawn >= 1
		await process_frame
	if not ck(prep.stage == "ready_motion" and observed_one and not prep._match_caption.visible and prep._tip.visible,
			"real counter reaches one and disappears only at stop-wheel; bottom tip remains"): return
	var first_tip: String = prep._tip.text
	until = Time.get_ticks_msec()+3600
	while prep._tip.text == first_tip and Time.get_ticks_msec()<until: await process_frame
	if not ck(prep.stage == "ready_motion" and prep._tip.text != first_tip, "continuous three-second tips rotate while stop-wheel is on screen"): return
	await _draw("03-stop-wheel-rotated.png")
	until = Time.get_ticks_msec()+5500
	while prep.stage != "lineup" and Time.get_ticks_msec()<until: await process_frame
	if not ck(prep.stage == "lineup" and prep._tip.get_index() > prep._lineup_layer.get_index() and prep._lineup_layer.clip_contents
			and is_equal_approx(prep._lineup_layer.size.y, prep._tip.position.y)
			and prep._lineup[0].get_node("ProfileCard/ProfilePortrait").texture.resource_path.ends_with("/portrait_310.png")
			and prep._lineup[0].get_node("ProfileCard/ProfileName").text == "demo-integration"
			and prep._lineup[1].get_node("ProfileCard/AnonymousBack").texture.resource_path.ends_with("/portrait_default.png")
			and prep.find_children("*Rank*", "", true, false).is_empty(),
			"native cards stay behind the tip, show the local account portrait, and invent no AI profile or rank"): return
	await create_timer(1.05).timeout
	await _draw("04-lineup-tip-foreground.png")
	if not await wait_for_army_picker() or not await tap("FreeChoose"): return
	await fill("GeneralSearch", "#499")
	if not await tap("Hero_pc_hero_499") or not await tap("Hero_pc_hero_499"): return
	if not await _stage("army_skin", 6.0): return
	var card := btn("ArmySkin_49903")
	if not ck(card != null and Prefs.live().skin_for("pc_hero_499").is_empty()
			and not SkinCatalog.standard_pack_path("pc_hero_499", "49903").is_empty(), "current local Yang Yi exact skin is available but not equipped"): return
	var preview: Control = card.find_child("SkinMotionPreview", true, false)
	await create_timer(0.28).timeout
	var rig := preview._rig as Native if preview != null else null
	if not ck(rig != null and rig.is_processing() and rig.elapsed > 0.12 and not card.has_focus()
			and _has_shu_stencil(rig), "unselected Yang Yi skin advances without hover/focus with official clip and Shu head frame"): return
	await RenderingServer.frame_post_draw
	var region := Rect2i(rig.get_global_transform_with_canvas().origin, rig.size * rig.get_global_transform_with_canvas().get_scale()).grow(-10)
	var pixels := root.get_texture().get_image().get_region(region).get_data()
	await create_timer(0.24).timeout
	await RenderingServer.frame_post_draw
	if not ck(pixels != root.get_texture().get_image().get_region(region).get_data(), "unselected skin really animates on the displayed framebuffer"): return
	await _draw("05-yangyi-auto-motion.png")
	if not await tap("ArmySkin_49903") or not await wait_for_army_arena(): return
	var seat: Control = app._board._table._layout_seats[0]
	await frames(8)
	var active := seat._motion as Native
	if not ck(active != null and _has_shu_stencil(active) and active.position == Vector2(2, 13)
			and active.size == Native.EXTENT and active.elapsed > 0.0
			and Prefs.live().skin_for("pc_hero_499") == "49903",
			"same selected ID continues onto real self seat in native dynamic coordinates"): return
	await create_timer(1.05).timeout
	await _draw("06-yangyi-native-seat.png")
	_write()
	print("QINGLI_DEMO_INTEGRATION_PASS ", proofs.size())
	quit()

func _stage(page: String, seconds: float) -> bool:
	var until := Time.get_ticks_msec()+int(seconds*1000.0)
	while app._board._page != page and Time.get_ticks_msec()<until: await process_frame
	return ck(app._board._page == page, "battle front stage " + page)

func _has_shu_stencil(rig: Native) -> bool:
	return rig._head != null and rig._head.texture != null 		and rig._head.texture.resource_path.ends_with("skin_dynamic_tittle2.png") 		and rig._head.position.y == -5 and rig._head.get_parent() == rig._portrait.get_parent() 		and rig._portrait.material != null and rig._portrait.material.shader == Native.Form.STENCIL_SHADER

func _audible(cap: AudioEffectCapture) -> bool:
	cap.clear_buffer()
	await create_timer(0.23).timeout
	var pcm := cap.get_buffer(cap.get_frames_available())
	var peak := 0.0
	for frame: Vector2 in pcm: peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	return ck(pcm.size() > 0 and peak > 0.0001, "active front music emits WASAPI audio samples")
