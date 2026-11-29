extends "res://tests/test_pc_zerong_portraits.gd"
## Windows compatibility renderer, actual hand/target clicks, isolated effect PCM.
## Uses a real military game so proof is from the kernel→session→table path.
var _cues: Array[StringName] = []
var _effect_capture: AudioEffectCapture
var _returned := false
var _covered_before_complete := false


func _observe(m: Motion) -> void:
	if m._attack_active:
		_returned = _returned or m._attack_return != null
		_covered_before_complete = _covered_before_complete or (m.figure.visible and not m._attack.visible)


func _fixture() -> bool:
	k = Kernel.new()
	var heroes := [851, 3, 9, 10, 14, 4, 7, 11].map(func(id: int) -> String: return Roster.key(id))
	var deck := [["heart", 5, "tao"], ["heart", 7, "sha"], ["club", 9, "juedou"], ["spade", 8, "sha"]]
	for i in range(4, 150):
		deck.append(["club" if i % 2 == 0 else "diamond", 7, "shan"])
	return k.start_military_hero_batch(85164, Hero.ZERONG, Army.EIGHT, {
		"roles": Army.roles(Army.EIGHT), "heroes": heroes, "deck": deck, "hp": [2, 4, 4, 4, 4, 4, 4, 4],
	}, Roster.REVISION_B5_V1) and _play()


func _hear_effect() -> bool:
	for _i in range(90):
		if _cues.size() == 1 and audio.dynamic_skin_channel(0) != null and audio.dynamic_skin_channel(0).playing:
			for sample in _effect_capture.get_buffer(_effect_capture.get_frames_available()):
				if sample.length_squared() > 0.00000002:
					return true
		await process_frame
	return false


func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture = arg.trim_prefix("--capture=")
	DisplayServer.window_set_size(Vector2i(1334, 750))
	Engine.max_fps = 60
	var prefs := Pref.live()
	prefs.choose_skin(Hero.ZERONG, Motion.SKIN)
	prefs.choose_motion("full")
	if not ck(_fixture(), "real injured 笮融 draws 桃、杀、决斗 in 军八"): return
	await begin()
	session._timer.stop()
	var effect_bus := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(effect_bus, &"PCDynamicSkinEffectQA")
	_effect_capture = AudioEffectCapture.new()
	AudioServer.add_bus_effect(effect_bus, _effect_capture)
	table.source_dynamic_skin_cue.connect(func(cue: StringName, actor: int) -> void:
		_cues.append(cue)
		audio.play_dynamic_skin_effect(cue, actor)
		if audio.dynamic_skin_channel(0) != null:
			audio.dynamic_skin_channel(0).bus = &"PCDynamicSkinEffectQA")
	table.source_dynamic_skin_canceled.connect(audio.stop_dynamic_skin_effect)
	var m := await _motion(0)
	if not ck(m != null and m.figure_track == "ChuChang" and m.backdrop.duration < m.figure.duration,
			"body begins authored ChuChang; backdrop stays BeiJing"): return
	if not ck(await _actual_pixels(m), "entry pose actually moves rendered pixels"): return
	await photo("01-entry")
	for _i in 450:
		if m.figure_track == "DaiJi": break
		await process_frame
	if not ck(m.figure_track == "DaiJi" and m.figure.visible and m._attack == null and _cues.is_empty(),
			"entry completes to DaiJi; no attack and no attack sound"): return
	await photo("02-idle")
	await click(hand(0))
	await click(b("ConfirmAction"))
	if not ck(accepted and own().hp == 3 and m._attack == null and _cues.is_empty(),
			"committed real 桃 heals without attack or attack cue"): return
	await click(hand(1))
	await click(table._layout_seats[1].face_hit)
	if not ck(m._attack == null and _cues.is_empty(), "target hover/pick does not start attack"): return
	await click(b("ConfirmAction"))
	if not ck(accepted and m._attack_active and m._attack.visible and not m.figure.visible,
			"committed 杀 hides only the clipped figure and starts the separate world rig"): return
	var attack_at := m._attack.position
	if not ck(attack_at.is_equal_approx(Vector2(534.0, 400.0)),
			"self fallback offset and minimum-room correction: %s (%s, root %s)" % [attack_at, table.size, root.size]): return
	if not ck(await _hear_effect() and String(audio.dynamic_skin_channel(0).stream.resource_path).ends_with("effect_dynamicSkin_85102.mp3"),
			"authored t=0 cue played once; isolated effect bus received nonzero PCM"): return
	var observation := _observe.bind(m)
	process_frame.connect(observation)
	await create_timer(0.43).timeout
	await photo("03-attack")
	if not ck(m._attack_active, "attack still active mid-track"): return
	for _i in 150:
		if not m._attack_active: break
		await process_frame
	if not ck(_returned and _covered_before_complete and not m._attack_active and not m._attack.visible
			and m.figure.visible and m.figure_track == "DaiJi" and _cues.size() == 1,
			"GuiWei and ZheZhao dispatched before completion, one sound, returns to idle"): return
	process_frame.disconnect(observation)
	await photo("04-return")
	if not ck(await _actual_pixels(m), "backdrop and idle still render moving authored geometry"): return
	while decision().get("kind") != "play":
		var opt := option("pass")
		if not ck(not opt.is_empty() and submit(opt), "close real response window"): return
		session._publish()
		await settle()
	var first_rig: Node2D = m._attack
	await click(hand(2))
	await click(table._layout_seats[1].face_hit)
	await click(b("ConfirmAction"))
	if not ck(accepted and m._attack_active and m._attack == first_rig and _cues.size() == 2, "committed 决斗 restarts the same rig exactly once"): return
	table.set_settings_open(true)
	if not ck(not is_instance_valid(m) or (not m._attack_active and not m._attack.visible),
			"settings interrupts world pose immediately"): return
	if not ck(not audio.dynamic_skin_channel(0).playing, "interruption stops the isolated authored cue"): return
	await end_board()
	print("PC_DYNAMIC_85102_PIPELINE_PASS")
	quit()
