extends "res://tests/test_native_hand_moves_and_cast_live.gd"
## Army8 using real cards and the actual Demo match event/audio pipeline.
var _data: Array[Dictionary] = []
var _lead := {}
var _pip := {}
var _sound := {}
var _hit_meter := -1
var _tail := 0


func _hp(seat: int) -> int:
	return _app._table._layout_seats[seat].paper._hp_fills.filter(func(sprite: Sprite2D) -> bool:
		return sprite.visible).size()


func _observe(state: Kernel) -> void:
	_lead.clear()
	_pip.clear()
	_sound.clear()
	_tail = int(state.view_for(0).events.back().seq)
	_app._battle_audio._stop_pc_hits()
	var arena := _app._table
	# The same harness can run against the old demo to measure failed order.
	if arena.has_signal("source_timed_hit_started"):
		arena.connect("source_timed_hit_started", func(seq: int, seat: int) -> void:
			var art: Array = [arena._hit_nodes, arena._fire_nodes, arena._thunder_nodes,
				arena._fire_sha_nodes, arena._thunder_sha_nodes, arena._lightning_nodes, arena._wine_hits]
			_lead[seq] = {"at": Time.get_ticks_msec(), "hp":_hp(seat), "seat":seat,
				"art": art.any(func(pool: Dictionary) -> bool: return pool.has(seat) and pool[seat].visible)})
	arena.source_hit_played.connect(func(seq: int, seat: int, _slot: int) -> void:
		_pip[seq] = {"at":Time.get_ticks_msec(),"hp":_hp(seat),"seat":seat})
	arena.ordered_card_damage.connect(func(event: Dictionary) -> void:
		var lanes: Array = [_app._battle_audio._hit_fx, _app._battle_audio._thunder_fx]
		lanes.append_array(_app._battle_audio._hit_overflow)
		var recently_started := lanes.filter(func(player: AudioStreamPlayer) -> bool:
			return player.playing and player.stream != null and player.get_playback_position() < 0.08)
		_sound[int(event.seq)] = {"at":Time.get_ticks_msec(), "new_asset":
			recently_started.map(func(player: AudioStreamPlayer) -> String: return player.stream.resource_path.get_file())})


func _hits(state: Kernel, card: String) -> Array:
	return _events(state, func(event: Dictionary) -> bool:
		return int(event.seq) > _tail and event.kind == "damage" and event.get("card") == card)


func _await_cues(state: Kernel, tag: String, hits: Array, ms: int, asset: String) -> void:
	if not _require(not hits.is_empty(), tag + " actual accepted HP notifications"):
		return
	var limit := Time.get_ticks_msec() + 2700
	var peak := -200.0
	var frame: Image
	var frame_after := Time.get_ticks_msec() + 70
	while Time.get_ticks_msec() < limit and hits.any(func(e: Dictionary) -> bool: return not _sound.has(int(e.seq))):
		await process_frame
		peak = maxf(peak, AudioServer.get_bus_peak_volume_left_db(_hit_meter, 0))
		if frame == null and not _lead.is_empty() and Time.get_ticks_msec() >= frame_after:
			await RenderingServer.frame_post_draw
			frame = root.get_texture().get_image()
	var audio_until := Time.get_ticks_msec() + 260
	while Time.get_ticks_msec() < audio_until:
		await process_frame
		peak = maxf(peak, AudioServer.get_bus_peak_volume_left_db(_hit_meter, 0))
	var details: Array[Dictionary] = []
	var previous := 0
	for hit: Dictionary in hits:
		var seq := int(hit.seq)
		var lead: Dictionary = _lead.get(seq, {})
		var cue: Dictionary = _pip.get(seq, {})
		var audio: Dictionary = _sound.get(seq, {})
		var after := int(state.view_for(0).players[int(hit.target)].hp)
		var dt := int(cue.get("at", 0)) - int(lead.get("at", 0))
		_require(lead.get("art", false) and int(lead.get("at", -1)) >= previous
			and dt >= ms - 2 and dt <= ms + 240 and lead.get("hp") == after + int(hit.amount) and cue.get("hp") == after,
			tag + " portrait lead -> exact HP order; delay=%d, lead=%s, cue=%s" % [dt, str(lead), str(cue)])
		var audio_matches: bool = audio.get("new_asset", []).is_empty() if asset.is_empty() else asset in audio.get("new_asset", [])
		_require(not audio.is_empty() and audio_matches and absi(int(audio.get("at", -1000)) - int(cue.get("at", 0))) < 40,
			tag + " hurt route belongs to same HP cue, not card flight or a second lightning clap: " + str(audio))
		previous = int(cue.get("at", 0))
		details.append({"damage":hit,"lead":lead,"hp":cue,"sound":audio,"delay_ms":dt})
	if not asset.is_empty():
		_require(peak > -70.0, tag + " non-silent PCM on the dedicated damage bus")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok,
		tag + " deterministic rule replay and unchanged card zones")
	if frame != null:
		_require(frame.save_png(_out.path_join(tag + ".png")) == OK, tag + " live frame")
	_data.append({"case":tag,"peak_db":peak,"cues":details})


func _ordinary(blocked: bool, wine: bool) -> void:
	var cards := {0: ["club", 7, "sha"]}
	if blocked:
		cards[4] = ["heart", 2, "shan"]
	if wine:
		cards[1] = ["spade", 9, "jiu"]
	var state := await _fixture(15, cards)
	if state == null or not _to_play(state, 0):
		return
	await _settle_moves()
	if wine and not _submit(state, 0, "use", 1, 0):
		return
	_observe(state)
	if not _submit(state, 0, "use", 0, 1):
		return
	if blocked:
		if not _submit(state, 1, "respond", 4):
			return
		await _settle_moves()
		_require(_hits(state, "sha").is_empty() and _lead.is_empty() and _pip.is_empty()
			and _app._table._shan_nodes.has(1), "physical Dodge starts only its own portrait glyph")
		_data.append({"case":"physical-dodge", "hits": _hits(state, "sha").size()})
		return
	await _await_cues(state, "wine-sha" if wine else "normal-sha", _hits(state, "sha"),
		250 if wine else 150, "raw_hit_new2.mp3" if wine else "raw_hit_new.mp3")


func _chain(nature: String) -> void:
	var state := await _fixture(15, {0: ["club", 12, "tiesuo"], 1: ["heart", 7, "sha", nature]})
	if state == null or not _to_play(state, 0):
		return
	var duo: Dictionary = {}
	for op: Dictionary in state.view_for(0).decision.options:
		if op.effective == "tiesuo" and op.get("targets", []) == [0, 1]:
			duo = op
			break
	if not _choose(state, 0, duo, "physical Iron Chain commits matching seats"):
		return
	await _settle_moves()
	_observe(state)
	if not _submit(state, 0, "use", 1, 1):
		return
	var hits := _hits(state, "sha")
	_require(hits.size() == 2 and int(hits[0].target) == 1 and int(hits[1].target) == 0
		and hits[1].get("chain_from") == 1, "one direct then one actual propagated " + nature + " hit")
	await _await_cues(state, nature + "-chain", hits, 200 if nature == "fire" else 100,
		"raw_hit_huo.mp3" if nature == "fire" else "raw_hit_lei.mp3")


func _duel() -> void:
	var state := await _fixture(15, {0: ["club", 1, "juedou"]})
	if state == null or not _to_play(state, 0):
		return
	await _settle_moves()
	_observe(state)
	if not _submit(state, 0, "use", 0, 1):
		return
	await _await_cues(state, "juedou", _hits(state, "juedou"), 150, "raw_hit_old.mp3")


func _fire_attack() -> void:
	var state := await _fixture(15, {0: ["heart", 2, "huogong"], 1: ["heart", 9, "tao"], 4: ["heart", 6, "jiu"]})
	if state == null or not _to_play(state, 0) or not _submit(state, 0, "use", 0, 1):
		return
	if not _submit(state, 1, "reveal", 4):
		return
	await _settle_moves()
	_observe(state)
	if not _submit(state, 0, "discard", 1):
		return
	await _await_cues(state, "huogong", _hits(state, "huogong"), 200, "raw_hit_huo.mp3")


func _lightning() -> void:
	# 32 starting physical cards, two draws per seat before lord's judgment.
	var state := await _fixture(15, {0: ["spade", 1, "shandian"], 48: ["spade", 6, "sha"]})
	if state == null or not _to_play(state, 0) or not _submit(state, 0, "use", 0, 0):
		return
	for i in range(7):
		if not _to_play(state, i) or not _submit(state, i, "end"):
			return
	if not _to_play(state, 7):
		return
	_observe(state)
	if not _submit(state, 7, "end"):
		return
	for i in range(8):
		if not _hits(state, "shandian").is_empty():
			break
		if state.waiting_seat() != 7 or not _submit(state, 7, "discard"):
			break
	var hits := _hits(state, "shandian")
	var clap: AudioStreamPlayer = _app._battle_audio._lightning_fx
	_require(hits.size() == 1 and hits[0].actor == -1 and hits[0].target == 0 and hits[0].amount == 3
		and clap != null and clap.playing and clap.stream.resource_path.ends_with("/lightning.mp3"),
		"a physical delayed Lightning flips and plays its sole original clap")
	await _await_cues(state, "shandian", hits, 200, "")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _require(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() == "WASAPI"
			and DirAccess.dir_exists_absolute(_out) and "--isolated-prefs" in OS.get_cmdline_user_args(), "isolated D3D12/WASAPI"):
		quit(2)
		return
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 100)
	AudioServer.set_bus_mute(0, true)
	AudioServer.add_bus()
	_hit_meter = AudioServer.get_bus_count() - 1
	var meter := "NativeDamageTimingMeter"
	AudioServer.set_bus_name(_hit_meter, meter)
	_app = Demo.instantiate() as App
	root.add_child(_app)
	_app._battle_audio._hit_fx.bus = meter
	_app._battle_audio._thunder_fx.bus = meter
	_app._battle_audio.child_entered_tree.connect(func(node: Node) -> void:
		if node is AudioStreamPlayer and String(node.name).begins_with("HitFxOverlap"):
			node.bus = meter)
	_session = _app._session
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_app._rule_mode = Army.EIGHT
	await _ordinary(false, false)
	await _ordinary(true, false)
	await _ordinary(false, true)
	await _chain("fire")
	await _chain("thunder")
	await _duel()
	await _fire_attack()
	await _lightning()
	_require(_data.size() == 8, "eight full fixtures")
	var receipt := FileAccess.open(_out.path_join("damage-timing.json"), FileAccess.WRITE)
	if receipt == null:
		quit(2)
		return
	receipt.store_string(JSON.stringify({"pass":not failed, "cases":_data, "audio":AudioServer.get_driver_name()}, "  "))
	print("NATIVE_DAMAGE_TIMING cases=%d failed=%s" % [_data.size(), failed])
	_session.stop()
	quit(int(failed))

