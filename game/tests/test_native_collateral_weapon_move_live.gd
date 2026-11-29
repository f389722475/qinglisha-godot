extends "res://tests/test_native_delayed_judgment_sequence_live.gd"
## Uses production DemoMatch, both ends of a public equipment move and sound.


func _loan(state: Kernel, caster: int, material: int, holder: int, victim: int) -> bool:
	for op: Dictionary in state.view_for(caster).decision.get("options", []):
		if op.action == "use" and op.card == material and op.target == holder and op.get("collateral_victim") == victim:
			return _choose(state, caster, op, "Borrowed Sword two-target confirmation")
	return _require(false, "the holder and practical attack target are offered")


func _sound_playing(fragment: String) -> bool:
	return _app._battle_audio._card_call_players.any(func(player: AudioStreamPlayer) -> bool:
		return player.playing and player.stream != null and player.stream.resource_path.contains(fragment))


func _pcm_for(meter: int, fragment: String) -> float:
	var peak := -200.0
	var until := Time.get_ticks_msec() + 700
	while Time.get_ticks_msec() < until:
		if not _sound_playing(fragment):
			break
		await process_frame
		peak = maxf(peak, AudioServer.get_bus_peak_volume_left_db(meter,0))
		if peak > -68.0:
			break
	return peak


func _weapon(owner: int) -> Dictionary:
	return _app._table._view.players[owner].weapon


func _stage(prefix: String, seq: int) -> Node2D:
	var motion: Node2D = _app._table._draw_motion
	return motion.get_node_or_null("%s_%d" % [prefix,seq]) as Node2D if is_instance_valid(motion) else null


func _refuse(caster: int, meter: int) -> void:
	var card_id := 3 if caster == 0 else 11
	var state := await _fixture(15, {card_id:["club",12,"jiedao"], 4:["spade",6,"qinggang"], 7:["spade",7,"sha"]})
	if state == null or not _to_play(state,1) or not _submit(state,1,"use",4,1) or not _to_play(state,caster):
		return
	await _settle_moves()
	while _sound_playing("/"):
		await process_frame
	if not _loan(state,caster,card_id,1,3):
		return
	var peak := await _pcm_for(meter,"/card_14_")
	if not _require(peak > -68.0 and state.view_for(1).decision.get("kind") == "collateral_sha"
			and _weapon(1).get("id") == 4, "audible Borrowed Sword call precedes decision; weapon still equipped"):
		return
	var origins: Dictionary = _app._table._seat_origins()
	if not _submit(state,1,"pass"):
		return
	var gift := _events(state, func(e: Dictionary) -> bool: return e.kind == "collateral_given")
	if not _require(gift.size() == 1 and gift[0].shown.id == 4 and gift[0].target == caster
			and _weapon(1).is_empty() and _weapon(caster).is_empty()
			and state.view_for(caster).hand.any(func(c: Dictionary) -> bool: return c.id == 4)
			and not _sound_playing("/card_25_"),
			"public exact weapon from holder to hand, no new equip or weapon call"):
		return
	var seq := int(gift[0].seq)
	var stage := _stage("OwnHandTransfer" if caster == 0 else "PublicHandTransfer", seq)
	var hand_tile := _app._table._row.get_node_or_null("Hand_4") as Tile
	if not _require(stage != null and stage.visible, "committed weapon move mounts one real flight in the Demo"):
		return
	var base: Node2D = stage.get_child(0) if caster == 0 else stage
	var drawn: Tile = base.get_child(0) as Tile
	var start := base.position + Tile.FACE * base.scale * 0.5
	_require(start.distance_to(origins[1]) < 1.0 and drawn._type == "qinggang",
		"public face, not a generic back, starts at the actual holder's portrait")
	var expect: Vector2
	if caster == 0:
		_require(hand_tile != null and is_zero_approx(hand_tile.modulate.a), "real incoming tile is not duplicated during flight")
		expect = _app._table._visible_hand_face(4, _app._table._hand_viewport(), true).get_center()
	else:
		_require(hand_tile == null and state.view_for(0).hand.all(func(c: Dictionary) -> bool: return c.id != 4),
			"spectator sees only the public move, not the receiver's hidden hand")
		expect = origins[caster]
	var moved := false
	var closest := INF
	var max_progress := 0.0
	var track_vector := expect - start
	var until := Time.get_ticks_msec() + 1600
	var shot := false
	while is_instance_valid(base) and is_instance_valid(stage) and stage.visible and Time.get_ticks_msec() < until:
		var center := base.position + Tile.FACE * base.scale * 0.5
		moved = moved or center.distance_to(start) > 8.0
		closest = minf(closest,center.distance_to(expect))
		max_progress = maxf(max_progress,(center-start).dot(track_vector) / track_vector.length_squared())
		if not shot and center.distance_to(start) > 12.0 and center.distance_to(expect) > 24.0:
			shot = true
			await _shot("weapon-to-own-hand" if caster == 0 else "weapon-between-other-seats")
		await process_frame
	var landed := closest < 12.0
	if caster == 0:
		landed = hand_tile != null and hand_tile.modulate.a > 0.98 and max_progress >= 0.50 \
			and _app._table._visible_hand_face(4,_app._table._hand_viewport(),true).get_center().distance_to(expect) < 2.0
	_require(moved and landed,
		"intermediate movement and continuous arrival; live hand tile restored")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record(),true).ok,
		"transfer does not alter rules or deterministic replay")
	_proof.append({"case":"local-receiver" if caster == 0 else "remote-receiver", "pcm":peak, "card":4,
		"event":seq,"moving_frame_captured":shot,"closest_sample_px":closest,"max_progress":max_progress,"landed":landed})


func _no_transfer(use_sha: bool) -> void:
	var deck := {0:["spade",6,"qinggang"], 4:["club",12,"jiedao"], 3:["spade",7,"sha"]}
	if not use_sha:
		deck[2] = ["spade",11,"wuxie"]
	var state := await _fixture(15, deck)
	if state == null or not _to_play(state,0) or not _submit(state,0,"use",0,0) or not _to_play(state,1):
		return
	if not _loan(state,1,4,0,2):
		return
	if use_sha:
		var response: Dictionary = state.view_for(0).decision
		if not _require(response.get("kind") == "collateral_sha", "held Sha uses the real nested request"):
			return
		var chosen := {}
		for op: Dictionary in response.options:
			if op.card == 3:
				chosen = op
				break
		if not _choose(state,0,chosen,"answer Borrowed Sword with actual Sha"):
			return
		_require(_events(state, func(e: Dictionary) -> bool:
			return e.kind == "use" and e.get("card") == "sha" and e.actor == 0 and e.target == 2).size() == 1
			and _sound_playing("/card_1_"), "holder uses and voices actual Sha, not a weapon move")
	else:
		if not _submit(state,0,"respond",2):
			return
		_require(_events(state, func(e: Dictionary) -> bool: return e.kind == "nullified" and e.get("card") == "jiedao").size() == 1,
			"Wuxie cancels Borrowed Sword before the holder's forced use")
	_require(_events(state,func(e: Dictionary) -> bool: return e.kind == "collateral_given").is_empty()
		and _weapon(0).get("id") == 0, "no stale migration for answered or negated loan")
	_proof.append({"case":"nested-Sha" if use_sha else "Wuxie", "has_weapon":_weapon(0).get("id") == 0})


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _require(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() == "WASAPI"
			and DirAccess.dir_exists_absolute(_out) and "--isolated-prefs" in OS.get_cmdline_user_args(), "real isolated Windows"):
		quit(2)
		return
	create_timer(47).timeout.connect(func() -> void: printerr("COLLATERAL TIMEOUT"); quit(2))
	root.size = Vector2i(1600,900)
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music",0)
	Prefs.live().choose_audio_level("voice",100)
	AudioServer.set_bus_mute(0,true)
	AudioServer.add_bus()
	var meter := AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(meter,"CollateralCardCalls")
	_app = Demo.instantiate() as App
	root.add_child(_app)
	for player: AudioStreamPlayer in _app._battle_audio._card_call_players:
		player.bus = "CollateralCardCalls"
	_session = _app._session
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_app._rule_mode = Army.EIGHT
	await _refuse(0,meter)
	await _refuse(2,meter)
	await _no_transfer(true)
	await _no_transfer(false)
	_require(_proof.size() == 4, "all four branches came to an observable result")
	var out := FileAccess.open(_out.path_join("receipt.json"), FileAccess.WRITE)
	if out == null:
		quit(2)
		return
	out.store_string(JSON.stringify({"pass":not failed,"driver":AudioServer.get_driver_name(),"cases":_proof}, "  "))
	out.close()
	print("NATIVE_COLLATERAL_WEAPON_MOVE cases=%d failed=%s" % [_proof.size(),failed])
	_session.stop()
	quit(int(failed))
