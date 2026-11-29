extends "res://tests/test_pc_portrait_actions.gd"
## Actual Army8 portrait menu, native packs and selected cosmetic preferences.
const SkinCatalog := preload("res://appearance/pc_skin_catalog.gd")
const Native := preload("res://presentation/original_pc/table/standard_skin_portrait.gd")
const Wipe := preload("res://presentation/original_pc/table/static_skin_sweep.gdshader")
var switch_audio: Audio
var pcm := AudioEffectCapture.new()
var kept_picker := false

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out), "real Windows isolated skin test"): return
	create_timer(40.0).timeout.connect(func() -> void: push_error("skin swap timed out"); quit(1))
	root.size = Vector2i(1334,750)
	AudioServer.set_bus_mute(0,true)
	AudioServer.add_bus()
	var meter := AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(meter, "SkinConfirmMeter")
	pcm.buffer_length = 0.5
	AudioServer.add_bus_effect(meter, pcm)
	switch_audio = Audio.new()
	switch_audio.music = AudioStreamPlayer.new()
	switch_audio.voice = AudioStreamPlayer.new()
	switch_audio.add_child(switch_audio.music)
	switch_audio.add_child(switch_audio.voice)
	root.add_child(switch_audio)
	switch_audio._menu_fx.bus = "SkinConfirmMeter"
	Prefs.live().choose_audio_level("effects", 100)
	Prefs.live().choose_motion("full")
	var hero := R.key(5)
	Prefs.live().choose_skin(hero,"")
	if not ck(make_match() and not SkinCatalog.standard_pack_path(hero,"502").is_empty()
		and not SkinCatalog.standard_pack_path(hero,"503").is_empty()
		and SkinCatalog.standard_pack_path(R.key(3),"502").is_empty(),"real start, two exact native packs, no cross-hero mapping"):return
	table = Arena.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host = Session.new()
	root.add_child(host)
	host.changed.connect(table.apply_view)
	host.changed.connect(func(_v: Dictionary) -> void: host._timer.stop.call_deferred())
	table.choice_requested.connect(submit)
	table.menu_sound_requested.connect(switch_audio.play_menu)
	table.menu_sound_requested.connect(func(id: String) -> void: sounds.append(id))
	host._begin_live(k,Army.EIGHT)
	await frames(8)
	var own: Control = table._layout_seats[0]
	var state := k.fingerprint()
	if not await _select_skin(own,"502",true):return
	if not ck(is_instance_valid(own._manual_motion_switch), "first accepted animated skin uses authored small switch clip"):return
	var rig := own._motion as Native
	if not ck(rig != null and rig._figure.duration > 0.0 and rig.visible and own._portrait.self_modulate.a == 0.0,
		"selecting 502 actually mounts the PC Spine portrait on the current seat"):return
	var region: Rect2 = own._portrait.get_global_rect().grow(-12)
	await RenderingServer.frame_post_draw
	var before := root.get_texture().get_image().get_region(Rect2i(region)).get_data()
	await shot("01-battle-502")
	var tick := rig.elapsed
	await create_timer(0.34).timeout
	await RenderingServer.frame_post_draw
	var after := root.get_texture().get_image().get_region(Rect2i(region)).get_data()
	if not ck(rig.elapsed > tick and before != after, "real rendered seat pixels and native pose change"):return
	if not await _select_skin(own,"503",true):return
	if not ck(own._motion is Native and own._motion != rig
		and own._portrait.texture.resource_path.ends_with("/503.png"),"same hero can choose a different animated skin without restarting"):return
	await shot("02-battle-503")
	if not await _select_skin(own,"501",false):return
	if not ck(own._motion == null and own._portrait.self_modulate.a == 1.0
		and own._portrait.texture.resource_path.ends_with("/501.png"),"switch back to true static skin, no stale dynamic rig"):return
	await shot("03-battle-501-static")
	if not await _select_skin(own,"",false):return
	var sweep: Node2D = own._static_skin_switch
	if not ck(sweep != null and sweep._particles != null and own._portrait.material.shader == Wipe,
			"ordinary static-to-static change has the native spark particles and the paired portrait wipe"):return
	await create_timer(0.55).timeout
	var progress: float = own._portrait.material.get_shader_parameter("reveal")
	if not ck(progress > 0.05 and progress < 0.9, "bottom-up reveal actually progresses on the live seat"):return
	await shot("03b-live-static-spark")
	await create_timer(1.45).timeout
	if not ck(not is_instance_valid(own._static_skin_switch) and own._portrait.material == own._origin.material,
			"wipe and particles clean up and restore the ordinary seat material"):return
	if not await _select_skin(own,"502",false):return
	Prefs.live().choose_motion("off")
	await frames(8)
	if not ck(own._motion == null and own._portrait.self_modulate.a == 1.0
		and own._portrait.texture.resource_path.ends_with("/502.png"),"motion off keeps this same skin still"):return
	Prefs.live().choose_motion("full")
	await frames(8)
	if not ck(own._motion is Native and own._motion.is_processing() and sends == 0 and k.fingerprint() == state,
		"motion resumes immediately; all four cosmetic swaps leave rules untouched"):return
	var config := ConfigFile.new()
	if not ck(config.load(Prefs.live().path)==OK and config.get_value("skins",hero,"")=="502", "saved same native selection"):return
	var live := own._motion as Native
	live._figure.state = null # Fail the renderer, not the rules or selected ID.
	await frames(3)
	if not ck(live.failed and not live.visible and own._portrait.self_modulate.a == 1.0
		and own._portrait.texture.resource_path.ends_with("/502.png"), "late render failure restores the same illustrated skin"):return
	host.stop()
	table.queue_free()
	host.queue_free()
	switch_audio.queue_free()
	await frames(4)
	print("NATIVE_PC_SKIN_SWAP_LIVE_PASS")
	quit()

func _select_skin(own: Control, id: String, watch_preview: bool) -> bool:
	await click(point(own.face_hit))
	await create_timer(0.30).timeout
	var menu = table._face_actions
	var button := menu.find_child("Skin",true,false) as Control
	if not ck(button != null, "own portrait shortcut has skin button " + id):return false
	await click(point(button))
	await create_timer(0.40).timeout
	var picker: Control = menu.find_child("PCPickSkin",true,false)
	if not ck(picker != null,"actual skin selector " + id):return false
	var card: Control = picker._items.get_node_or_null("Skin_" + (id if not id.is_empty() else "default"))
	if not ck(card != null,"same native catalogue entry " + id):return false
	picker._scroll.ensure_control_visible(card)
	await frames(3)
	await frames(8)
	if watch_preview:
		var preview: Control = card.find_child("SkinMotionPreview",true,false)
		if not ck(preview != null and preview._rig is Native and preview._rig.is_processing()
				and card.get_node_or_null("NativeDynamicSkinFrame") != null,
				"visible card plays the original frame and motion without a hover " + id):return false
		if not kept_picker:
			kept_picker = true
			var active_rig: Control = preview._rig
			var live_view := host.current_view()
			var advanced := live_view.duplicate(true)
			advanced.decision.request_id += 77
			table.apply_view(advanced)
			await frames(3)
			table.apply_view(live_view)
			await frames(3)
			if not ck(menu.visible and menu.find_child("PCPickSkin", true, false) == picker
					and preview._rig == active_rig and card.get_mouse_filter_with_override() != Control.MOUSE_FILTER_IGNORE,
					"ordinary presentation updates preserve the same picker and live rig and leave it clickable"):return false
		await shot("picker-" + id)
	var before := sounds.size()
	pcm.clear_buffer()
	await click(point(card))
	await frames(8)
	await create_timer(0.10).timeout
	var packet := pcm.get_buffer(pcm.get_frames_available())
	var peak := 0.0
	for pair: Vector2 in packet: peak = maxf(peak, maxf(absf(pair.x), absf(pair.y)))
	return ck(not menu.visible and Prefs.live().skin_for(R.key(5)) == id
		and sounds.size() == before + 1 and switch_audio._menu_fx.stream.resource_path.ends_with("/TinyButton.mp3")
		and packet.size() > 0 and peak > 0.0001, "accepted change saves once and emits the stock button cue on WASAPI " + id)
