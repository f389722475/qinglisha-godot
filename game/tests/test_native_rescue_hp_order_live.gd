extends "res://tests/test_native_death_hit_order_live.gd"
## Real Army8 Sha and Peach through the DemoMatch publisher, including burst input.
var _trace: Array[Dictionary] = []
var _rows: Array[Dictionary] = []
var _recover_bus := -1
var _peak_peach := -200.0


func _rescue_round(motion: String) -> Kernel:
	Prefs.live().choose_motion(motion)
	var roster := [15, 8, 9, 10, 11, 4, 6, 13]
	var deck: Array = []
	for index in 89:
		deck.append(["club", 5, "chitu"])
	deck[0] = ["spade", 7, "sha"]
	deck[1] = ["heart", 3, "tao"]
	var state := Kernel.new()
	if not _require(state.start_military_hero_batch(278, Heroes.key(15), Army.EIGHT, {
		"heroes": roster.map(func(id: int) -> String: return Heroes.key(id)),
		"roles": ["zhu", "zhong", "fan", "nei", "fan", "fan", "zhong", "fan"],
		"deck": deck, "hp": [4, 1, 4, 4, 4, 4, 4, 4],
	}, Heroes.REVISION_B5_V1), "real Sha-Peach deck"):
		return null
	_session.stop()
	_app._new_table()
	_session._begin_live(state, Army.EIGHT)
	_session._timer.stop()
	for frame in 7:
		await process_frame
	var deadline := Time.get_ticks_msec() + 4500
	while _app._table._opening != null and Time.get_ticks_msec() < deadline:
		await process_frame
	return state


func _snap_rescue(stage: String, seq := -1) -> Dictionary:
	var table := _app._table
	var seat = table._layout_seats[1]
	var effect: Variant = table._heal_nodes.get(1)
	var gain: Variant = seat._gain.get(0)
	var routes: Array[AudioStreamPlayer] = [_app._battle_audio._card_material_fx, _app._battle_audio._impact_fx]
	var peach := routes.filter(func(player: AudioStreamPlayer) -> bool:
		return player.playing and player.stream != null and player.stream.resource_path.get_file() == "raw_addhp.mp3")
	return {"stage":stage,"seq":seq,"frame":Engine.get_process_frames(),"ms":Time.get_ticks_msec(),
		"rule_hp":_session.current_view().players[1].hp,"shown_hp":_paint(1).hp,
		"ask_tao":seat.rescue_mark.visible,"heal":effect != null and effect.visible,"gain":gain != null and gain.visible,
		"flying":table.public_arrival_pending(),
		"peach_lanes":peach.map(func(player: AudioStreamPlayer) -> String: return player.name)}


func _first(stage: String) -> Dictionary:
	for row: Dictionary in _trace:
		if row.stage == stage:
			return row
	return {}


func _until_cue(cue: String, timeout := 2700) -> void:
	var limit := Time.get_ticks_msec() + timeout
	while Time.get_ticks_msec() < limit and _first(cue).is_empty():
		await process_frame


func _case_rescue(tag: String) -> void:
	var full := tag != "motion-off"
	var burst := tag == "same-event-loop"
	var state := await _rescue_round("full" if full else "off")
	if state == null or not _to_play(state, 0):
		return
	_trace.clear()
	_peak_peach = -200.0
	var table := _app._table
	table.source_timed_hit_started.connect(func(seq: int, target: int) -> void:
		if target == 1: _trace.append(_snap_rescue("strike", seq)))
	table.source_hit_played.connect(func(seq: int, target: int, _pip: int) -> void:
		if target == 1: _trace.append(_snap_rescue("lost", seq)))
	table.source_heal_played.connect(func(seq: int, target: int, _pip: int) -> void:
		if target == 1: _trace.append(_snap_rescue("recovered", seq)))
	if not _submit(state, 0, "use", 0, 1):
		return
	var decision: Dictionary = state.view_for(0).decision
	var before := _snap_rescue("damage-committed")
	_trace.append(before)
	_require(decision.get("kind") == "rescue" and decision.target == 1
		and before.rule_hp == 0, tag + " real rescue input is immediately legal (display does not delay rules)")
	_require(before.shown_hp == int(full) and before.ask_tao != full, tag + " no pending mask on a still-filled HP bar")
	if not burst and full:
		await _until_cue("lost")
		var lost := _first("lost")
		_require(lost.get("shown_hp", -1) == 0 and lost.get("ask_tao", false), tag + " request marker appears with impact")
		await _shot("01-dying")
	if not _submit(state, 0, "respond", 1):
		return
	var receipt := _snap_rescue("peach-committed")
	_trace.append(receipt)
	_require(receipt.rule_hp == 1, tag + " authoritative recovery commits immediately")
	_require(receipt.peach_lanes.size() == 1, tag + " native Peach cue belongs to physical cast")
	if full:
		_require(receipt.shown_hp == int(burst) and receipt.ask_tao != burst and receipt.flying,
			tag + " portrait stays at its pre-receipt paint while Peach is in flight")
		if not burst: await _shot("02-peach-in-flight")
		await _until_cue("recovered")
		var strike := _first("strike")
		var lost := _first("lost")
		var healed := _first("recovered")
		_require(strike.get("shown_hp", -1) == 1 and not strike.get("ask_tao", true)
			and lost.get("shown_hp", -1) == 0 and bool(lost.get("ask_tao", false)) != burst,
			tag + " original hit really drains old bar; don't flash a stale marker during a resolved burst")
		_require(healed.get("shown_hp", -1) == 1 and not healed.get("ask_tao", true)
			and healed.get("heal", false) and healed.get("gain", false) and not healed.get("flying", true)
			and int(lost.get("seq", 0)) < int(healed.get("seq", 0))
			and int(healed.get("frame", -1)) > int(lost.get("frame", 0))
			and _trace.filter(func(r: Dictionary) -> bool: return r.stage == "recovered").size() == 1,
			tag + " after real card arrival, exactly one recovery face clip and the relevant pip")
		if not burst: await _shot("03-recovered")
	else:
		_require(receipt.shown_hp == 1 and not receipt.ask_tao and not receipt.flying
			and _trace.size() == 2, tag + " static painter follows committed HP and no stale queued flashes")
	var peak := _peak_peach
	var until := Time.get_ticks_msec() + 550
	while peak < -68.0 and Time.get_ticks_msec() < until:
		await process_frame
		peak = _peak_peach
	_require(peak > -68.0, tag + " actual PCM on a dedicated Peach-effects test bus")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok,
		tag + " zones/replay valid")
	_rows.append({"case":tag,"trace":_trace.duplicate(true),"peach_pcm_peak_db":peak})


func _garden() -> void:
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("voice", 100)
	var state := await _scene(15, 3, 1, "taoyuan")
	if state == null or not _to_play(state, 0):
		return
	# Drain the previous fixture's Peach tail (the audio host persists
	# across its fixed rounds). All audio from the new cast is untouched.
	var tested_lanes: Array[AudioStreamPlayer] = [_app._battle_audio._card_material_fx, _app._battle_audio._impact_fx]
	for player: AudioStreamPlayer in tested_lanes:
		player.stop()
	await create_timer(0.18).timeout
	_peak_peach = -200.0
	var paths_seen := {}
	var t := _app._table
	var touched: Array[Dictionary] = []
	t.source_heal_played.connect(func(seq: int, seat: int, pip: int) -> void:
		touched.append({"seq":seq,"seat":seat,"pip":pip,"shown_hp":_paint(seat).hp,"flying":t.public_arrival_pending()}))
	if not _submit(state, 0, "use", 0, 0):
		return
	var post: Array = state.view_for(0).players
	var events := _events(state, func(e: Dictionary) -> bool: return e.kind == "heal" and e.get("card") == "taoyuan")
	_require(events.size() == 2 and post[0].hp == 4 and post[1].hp == 2 and _paint(0).hp == 3 and _paint(1).hp == 1
		and t.public_arrival_pending(), "Peach Garden holds both recipients' old paint until its public face")
	var calls := _app._battle_audio._card_call_players.filter(func(player: AudioStreamPlayer) -> bool:
		return player.playing and player.stream != null and player.stream.resource_path.get_file().begins_with("card_12_"))
	_require(calls.size() == 1,"only the original Peach Garden cast is heard")
	var until := Time.get_ticks_msec() + 1500
	while touched.size() < 2 and Time.get_ticks_msec() < until:
		for player: AudioStreamPlayer in tested_lanes:
			if player.playing and player.stream != null:
				paths_seen[player.stream.resource_path.get_file()] = true
		await process_frame
	_require(touched.size() == 2 and touched[0].seat == 0 and touched[0].pip == 3 and touched[0].shown_hp == 4
		and touched[1].seat == 1 and touched[1].pip == 1 and touched[1].shown_hp == 2
		and not touched[0].flying and not touched[1].flying
		and not paths_seen.has("raw_addhp.mp3") and _peak_peach < -68.0,
		"Garden field recovery is silent on Peach routes; paths=%s peak=%.2f" % [str(paths_seen.keys()), _peak_peach])
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok,
		"Garden real rules reproduce")
	_rows.append({"case":"peach-garden","trace":touched,"peach_pcm_peak_db":_peak_peach,"effects_paths":paths_seen.keys()})


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _out = arg.trim_prefix("--capture-dir=")
	if not _require(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() == "WASAPI"
			and DirAccess.dir_exists_absolute(_out) and "--isolated-prefs" in OS.get_cmdline_user_args(), "real Windows audio and isolated prefs"):
		quit(2)
		return
	root.size = Vector2i(1600, 900)
	var prefs := Prefs.live()
	prefs.choose_audio_level("music", 0)
	prefs.choose_audio_level("voice", 0)
	prefs.choose_audio_level("effects", 100)
	AudioServer.set_bus_mute(0, true)
	_app = Demo.instantiate() as App
	root.add_child(_app)
	AudioServer.add_bus()
	_recover_bus = AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(_recover_bus, "PeachCueMeter")
	_app._battle_audio._card_material_fx.bus = "PeachCueMeter"
	_app._battle_audio._impact_fx.bus = "PeachCueMeter"
	_session = _app._session
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_app._rule_mode = Army.EIGHT
	process_frame.connect(func() -> void:
		_peak_peach = maxf(_peak_peach, AudioServer.get_bus_peak_volume_left_db(_recover_bus, 0)))
	await _case_rescue("waited")
	await _case_rescue("same-event-loop")
	await _case_rescue("motion-off")
	await _garden()
	_require(_rows.size() == 4, "real rescue branches and Peach Garden reported")
	var proof := FileAccess.open(_out.path_join("receipt.json"),FileAccess.WRITE)
	if proof == null:
		quit(2)
		return
	proof.store_string(JSON.stringify({"pass":not failed,"cases":_rows,"display":DisplayServer.get_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"audio":AudioServer.get_driver_name()}, "  "))
	proof.close()
	_session.stop()
	print("PC_RESCUE_HP_ORDER cases=%d pass=%s" % [_rows.size(),not failed])
	quit(int(failed))
