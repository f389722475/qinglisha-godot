extends "res://tests/test_original_pc_equip_sound_live.gd"
## Real Army8 equipment acceptance, slot presentation clock and WASAPI.
const Slot := preload("res://presentation/original_pc/hud/equipment.gd")
var _out := ""
var _committed_at := 0
var _published: Array[Dictionary] = []


func _fixture() -> Session.Kernel:
	var ids := [802, 3, 5, 10, 1, 4, 6, 12]
	var deck: Array = [["spade", 6, "qinggang"], ["diamond", 5, "guanshi"], ["club", 3, "shan"], ["club", 3, "shan"],
		["club", 5, "dilu"]]
	for i in range(5, 84):
		deck.append(["club", 3, "shan"])
	var k := Session.Kernel.new()
	if k.start_military_hero_batch(278, Heroes.key(ids[0]), Army.EIGHT, {
		"heroes": ids.map(func(id: int) -> String: return Heroes.key(id)),
		"roles": ["zhu", "zhong", "fan", "nei", "fan", "fan", "zhong", "fan"], "deck": deck,
	}, Heroes.REVISION_B5_V1) and _reach(k, 0, false):
		return k
	return null


func _reach(k: Session.Kernel, to: int, publish: bool) -> bool:
	for i in 40:
		var actor := k.waiting_seat()
		if actor < 0:
			return false
		var d: Dictionary = k.view_for(actor).decision
		if actor == to and d.kind == "play":
			return true
		var choice: Dictionary = d.options[0]
		for op: Dictionary in d.options:
			if op.action in ["pass", "end"]:
				choice = op
				break
		if not k.submit(actor, d.request_id, d.revision, choice.id).ok:
			return false
		if publish:
			_session._publish()
			_session._timer.stop()
	return false


func _other_equip(k: Session.Kernel, who: int, material: int) -> bool:
	if not _reach(k, who, true):
		return false
	var d: Dictionary = k.view_for(who).decision
	for op: Dictionary in d.options:
		if op.action == "use" and int(op.card) == material:
			var ok := bool(k.submit(who, d.request_id, d.revision, op.id).ok)
			if ok:
				_session._publish()
				_session._timer.stop()
			return ok
	return false


func _age() -> float:
	return (Time.get_ticks_msec() - _committed_at) / 1000.0


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_check(frame != null and frame.save_png(_out.path_join(tag + ".png")) == OK, "Windows framebuffer: " + tag)


func _observe_clip(actor: int, index: int, material: int, tag: String, clip: String, audible: bool) -> void:
	var equipment := _app._table._layout_seats[actor].equipment as Slot
	var button := equipment._buttons[index]
	var fade_clock := equipment._landing_fades.get(index) as Tween
	var profile_ok := fade_clock != null
	var engine_elapsed_at_flash := 0.0
	var capture := false
	var waiting := false
	var fading := false
	var revealed := false
	var light_seen := false
	var light_gone := false
	var sound_before_light := false
	var peak := -200.0
	var max_clip_time := 0.0
	var minimum_alpha := 1.0
	var flash_start := -1.0
	var span := Vector2.ZERO
	while _age() < 1.8:
		var alpha := button.self_modulate.a
		var light := equipment._landing_lights.get(index) as Node2D
		var t := _age()
		minimum_alpha = minf(minimum_alpha, alpha)
		if fade_clock != null and light == null and not light_seen:
			var elapsed := fade_clock.get_total_elapsed_time()
			var expected := clampf((elapsed - 0.333) / 0.2, 0.0, 1.0)
			profile_ok = profile_ok and absf(expected - alpha) < 0.02
			waiting = waiting or (elapsed < 0.333 and alpha < 0.001)
			fading = fading or (expected > 0.001 and expected < 0.999 and alpha > 0.001 and alpha < 0.999)
			revealed = revealed or (elapsed >= 0.533 and alpha >= 0.999)
		if _fx.playing and light == null and t < 0.35:
			peak = maxf(peak, maxf(AudioServer.get_bus_peak_volume_left_db(_meter, 0), AudioServer.get_bus_peak_volume_right_db(_meter, 0)))
			sound_before_light = peak > -75.0
		if light != null:
			var player := light.get_node("AnimationPlayer") as AnimationPlayer
			if not light_seen:
				flash_start = t
				engine_elapsed_at_flash = fade_clock.get_total_elapsed_time() if fade_clock != null else 0.0
				light_seen = true
				var sprite := light.get_child(0) as Sprite2D
				span = sprite.texture.get_size()
				_check(light.get_parent() == button and light.position.is_equal_approx(button.size * 0.5)
					and player.current_animation == clip and is_equal_approx(player.get_animation(clip).length, 21.0 / 60.0),
					tag + " chooses the original source clip, attaches at the actual slot center, length 21 ticks",
					{"span":str(span), "position":str(light.position), "clip":String(player.current_animation)})
			max_clip_time = maxf(max_clip_time, player.current_animation_position)
			if not capture and max_clip_time > 3.0 / 60.0:
				capture = true
				await _shot(tag)
		elif light_seen:
			light_gone = not is_instance_valid(button.get_node_or_null("EquipSlotLandingLight"))
			if light_gone:
				break
		await process_frame
	_check(waiting and fading and revealed and light_seen and light_gone and capture
		and profile_ok and engine_elapsed_at_flash >= 0.866 - 0.00001 and max_clip_time > 0.30 and int(equipment._cards[index].id) == material,
		tag + " delay, fade, reveal, 21-tick flash, cleanup and final physical slot", {"flash_start":flash_start,
		"engine_elapsed_at_flash":engine_elapsed_at_flash,"phase_profile":profile_ok,"max_clip_time":max_clip_time,"wait":waiting,"fade":fading,"reveal":revealed,"gone":light_gone,"lowest_alpha":minimum_alpha})
	_check(sound_before_light == audible and _fx.stream.resource_path == SOUND and FileAccess.get_sha256(SOUND) == SHA,
		tag + " independent accepted native landing sound before the slot flash, obeying effects mute", {"peak_db":peak})
	_check(span == (Vector2(152,35) if clip == "slot_item" else Vector2(76,35)), tag + " correct source sprite size")


func _run() -> void:
	create_timer(30.0).timeout.connect(func() -> void: printerr("PC_EQUIP_SLOT_LIVE TIMEOUT"); quit(1))
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() == "WASAPI"
			and "--isolated-prefs" in args and _out.is_absolute_path(), "isolated real Windows and WASAPI"):
		quit(2)
		return
	root.size = Vector2i(1334, 750)
	var prefs := Prefs.live()
	prefs.choose_motion("full")
	prefs.choose_audio_level("music", 0)
	prefs.choose_audio_level("voice", 0)
	prefs.choose_audio_level("effects", 100)
	AudioServer.set_bus_mute(0, true)
	AudioServer.add_bus()
	_meter = AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(_meter, "EquipMeter")
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_view: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.presentation_events.connect(func(events: Array[Dictionary], _view: Dictionary) -> void:
		for e: Dictionary in events:
			if e.kind == "equip":
				_committed_at = Time.get_ticks_msec()
				_published.append(e))
	_app._rule_mode = Army.EIGHT
	_app._new_table()
	var match_state := _fixture()
	if not _check(match_state != null, "real Army8 deck reaches legal local play"):
		_finish(_out.path_join("receipt.json"))
		return
	_session._begin_live(match_state, Army.EIGHT)
	await _frames()
	var until := Time.get_ticks_msec() + 4500
	while _app._table._opening != null and Time.get_ticks_msec() < until:
		await process_frame
	_fx = _app.find_child("EquipLandingFx", true, false) as AudioStreamPlayer
	if _fx != null:
		_fx.bus = "EquipMeter"
	var own := _app._table._layout_seats[0].equipment as Slot
	var before := match_state.fingerprint()
	if not await _tap("Hand_0"):
		_finish(_out.path_join("receipt.json"))
		return
	_check(match_state.fingerprint() == before and own._landing_fades.is_empty() and not _fx.playing,
		"selection alone is static and silent")
	if not await _tap("ConfirmAction"):
		_finish(_out.path_join("receipt.json"))
		return
	await _observe_clip(0, 0, 0, "local-weapon", "slot_item", true)
	if not await _tap("Hand_1") or not await _tap("ConfirmAction"):
		_finish(_out.path_join("receipt.json"))
		return
	_check(own._landing_fades.has(0) and int(own._cards[0].id) == 1, "accepted replacement restarts only the new physical weapon slot")
	prefs.choose_motion("off")
	_check(own._buttons[0].self_modulate.a == 1.0 and own._landing_fades.is_empty() and own._landing_lights.is_empty(),
		"turning motion off restores legal readable equipment and cancels pending light")
	prefs.choose_motion("full")
	_session._publish()
	_check(own._landing_fades.is_empty(), "publishing the same snapshot and re-enabling motion do not replay the accepted landing")
	prefs.choose_audio_level("effects", 0)
	if _check(_other_equip(match_state, 1, 4), "real remote seat lands defensive horse"):
		await _observe_clip(1, 3, 4, "remote-horse", "slot_mount", false)
	var timeline := _session.current_view().duplicate(true)
	timeline.replay = true
	timeline.playing = false
	timeline.decision = {}
	timeline.replay_index = 2
	timeline.replay_size = 4
	timeline.replay_speed = 1.0
	_app._table.apply_view(timeline)
	_app._present_events(_published, timeline)
	var other := _app._table._layout_seats[1].equipment as Slot
	_check(own._landing_fades.is_empty() and other._landing_fades.is_empty() and other._landing_lights.is_empty(),
		"paused replay suppresses the original accepted event batch")
	_check(_published.size() == 3 and match_state.audit_zones().is_empty()
		and Replay.validate_replay(match_state.replay_record()).ok, "three real arrivals; no zone or replay corruption")
	_finish(_out.path_join("receipt.json"))
