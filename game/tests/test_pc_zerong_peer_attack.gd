extends "res://tests/test_pc_zerong_portraits.gd"
## Real peer command in a Windows military-eight match; no fabricated presentation events.
const PEER := 1
const PEER_SHA := 4
const EFFECT_BUS := &"PCPeerDynamicEffectQA"
var _cues: Array[StringName] = []
var _used_peer_sha := false


func _setup_peer() -> bool:
	k = Kernel.new()
	var heroes := [3, 851, 9, 10, 14, 4, 7, 11].map(func(id: int) -> String: return Roster.key(id))
	var deck := []
	for i in 150:
		deck.append(["heart", 7, "sha"] if i == PEER_SHA else ["club", 8, "shan"])
	return k.start_military_hero_batch(85165, heroes[0], Army.EIGHT, {
		"roles": Army.roles(Army.EIGHT), "heroes": heroes, "deck": deck,
	}, Roster.REVISION_B5_V1) and _play()


func _next_peer_turn() -> bool:
	# Pass normal intervening rule windows as their actual controller.
	for _i in 50:
		var d := decision()
		if d.get("kind") == "play" and int(d.actor) == PEER:
			return not option("use", PEER_SHA, 0).is_empty()
		if d.is_empty(): return false
		var opt := option("end" if d.kind == "play" else "pass")
		if opt.is_empty(): opt = AI.pick(k.view_for(int(d.actor)))
		if not submit(opt): return false
	return false


func run() -> void:
	create_timer(40).timeout.connect(func() -> void: ck(false, "peer attack timed out"))
	var args := OS.get_cmdline_user_args()
	if not ck("--isolated-prefs" in args and DisplayServer.get_name() == "Windows", "isolated Windows run"): return
	for arg: String in args:
		if arg.begins_with("--capture="): capture = arg.trim_prefix("--capture=")
	if not capture.is_empty(): DirAccess.make_dir_recursive_absolute(capture)
	DisplayServer.window_set_size(Vector2i(1334, 750))
	Engine.max_fps = 60
	await settle()
	if not ck(root.size == Vector2i(1334, 750), "peer real 1334×750 viewport"): return
	Pref.live().choose_skin(Hero.ZERONG, Motion.SKIN)
	if not ck(Pref.live().choose_skin_attack(Motion.SKIN, false), "peer must ignore our disabled copy of this skin"): return
	Pref.live().choose_motion("full")
	if not ck(_setup_peer(), "fixed military-eight rules provide a real peer Sha"): return
	await begin()
	session._timer.stop()
	var idx := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(idx, EFFECT_BUS)
	var effect_pcm := AudioEffectCapture.new()
	AudioServer.add_bus_effect(idx, effect_pcm)
	table.source_dynamic_skin_cue.connect(func(cue: StringName, actor: int) -> void:
		_cues.append(cue)
		audio.play_dynamic_skin_effect(cue, actor)
		if audio.dynamic_skin_channel(PEER) != null: audio.dynamic_skin_channel(PEER).bus = EFFECT_BUS)
	table.source_dynamic_skin_canceled.connect(audio.stop_dynamic_skin_effect)
	session.presentation_events.connect(func(events: Array[Dictionary], _view: Dictionary) -> void:
		for e in events:
			if e.kind == "use" and int(e.get("actor", -1)) == PEER and int(e.get("target", -1)) == 0 and e.get("card") == "sha":
				_used_peer_sha = true)
	var motion: Motion
	for _i in 80:
		motion = table._layout_seats[PEER]._form_motion
		if is_instance_valid(motion) and motion.is_visible_in_tree() and motion.elapsed > 0.15:
			break
		await process_frame
	if not ck(is_instance_valid(motion) and motion._attack == null and _cues.is_empty()
			and not is_instance_valid(table._layout_seats[0]._form_motion)
			and table._seat_at_layout(1) == PEER, "remote second slot owns the one live portrait before any attack"): return
	if not ck(_next_peer_turn(), "legally progress to the peer's actual play phase"): return
	session._publish()
	session._timer.stop()
	var op := option("use", PEER_SHA, 0)
	if not ck(submit(op), "kernel commits the peer's actual physical Sha on our seat"): return
	session._publish()
	session._timer.stop()
	var peer: Control = table._layout_seats[PEER]
	if not ck(_used_peer_sha and motion._attack_active and motion._attack.visible and not motion.figure.visible,
			"published peer use triggers its world rig, not our local portrait"): return
	print("PEER_ANCHOR seat=", peer.position, " scale=", peer.scale, " attack=", motion._attack.position)
	if not ck(motion._attack.position.is_equal_approx(Vector2(534.0, 450.0)),
			"native peer slot-2 offset and clamp differ from self (534,400)"): return
	var heard := false
	for _i in 45:
		if audio.dynamic_skin_channel(PEER) != null and audio.dynamic_skin_channel(PEER).playing:
			for sample: Vector2 in effect_pcm.get_buffer(effect_pcm.get_frames_available()):
				heard = heard or sample.length_squared() > 0.00000002
		if heard: break
		await process_frame
	if not ck(heard and _cues == [&"effect_dynamicSkin_85102"] and
			audio.dynamic_skin_channel(PEER).stream.resource_path.ends_with("effect_dynamicSkin_85102.mp3"),
			"isolated bus measures one correct peer cue"): return
	await create_timer(0.32).timeout
	if not ck(motion._attack_active and motion._attack._layers.any(func(r: Node2D) -> bool:
			return r.is_visible_in_tree() and not r.idx.is_empty() and r.atlas != null),
			"peer mid-track renders authored textured world pose"): return
	await photo("85102-peer-slot2-attack")
	for _i in 180:
		if not motion._attack_active: break
		await process_frame
	if not ck(not motion._attack_active and not motion._attack.visible and motion.figure.visible
			and motion.figure_track == "DaiJi" and _cues.size() == 1,
			"completed peer attack restores its body with no duplicate cue"): return
	await end_board()
	AudioServer.remove_bus(AudioServer.get_bus_index(EFFECT_BUS))
	print("PC_85102_PEER_ATTACK_PASS")
	quit()
