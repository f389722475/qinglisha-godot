extends "res://tests/test_original_pc_hit_channels_live.gd"
## Real Army8 physical replies and linked attacks with independent visual clocks.
var _casts: Array[Vector2i] = []
var _hits: Array[Vector2i] = []


func _prepare(k: Session.Kernel) -> bool:
	if not _check(k != null, "Army8 reaches legal input"):
		return false
	_session.stop()
	_app._rule_mode = Army.EIGHT
	_app._new_table()
	_casts.clear()
	_hits.clear()
	_app._table.source_sha_played.connect(func(seq: int, actor: int) -> void: _casts.append(Vector2i(seq, actor)))
	_app._table.source_hit_played.connect(func(seq: int, victim: int, _pip: int) -> void: _hits.append(Vector2i(seq, victim)))
	_session._begin_live(k, Army.EIGHT)
	await _frames(5)
	var deadline := Time.get_ticks_msec() + 4500
	while _app._table._opening != null and Time.get_ticks_msec() < deadline:
		await process_frame
	return _check(_app._table._opening == null, "main opening completes before display/effect tests")


func _confirmation(k: Session.Kernel, actor: int, action: String, card := -1, target := -1) -> bool:
	var d: Dictionary = k.view_for(actor).decision
	for o: Dictionary in d.get("options", []):
		if o.action == action and (card < 0 or int(o.card) == card) and (target < 0 or int(o.target) == target):
			var ok := _session.local_choice(d.request_id, d.revision, o.id) if actor == 0 else bool(k.submit(actor, d.request_id, d.revision, o.id).ok)
			if ok and actor != 0:
				_session._publish()
			_session._timer.stop()
			return ok
	return false


func _walk(k: Session.Kernel, actor: int, kind: String) -> bool:
	for i in 45:
		var seat := k.waiting_seat()
		if seat < 0:
			return false
		var d: Dictionary = k.view_for(seat).decision
		if seat == actor and d.kind == kind:
			return true
		if not (_confirmation(k, seat, "pass") or _confirmation(k, seat, "end") or _confirmation(k, seat, "discard")):
			return false
	return false


func _response_fixture(trick: String, responder: int) -> Session.Kernel:
	var ids := [802, 3, 5, 10, 1, 4, 6, 12]
	var rows: Array = []
	for i in 84:
		rows.append(["club", 7, "sha"])
	rows[4 * (1 - responder)] = ["spade", 1, trick]
	var k := Session.Kernel.new()
	return k if k.start_military_hero_batch(278, Heroes.key(ids[0]), Army.EIGHT,
		{"heroes": ids.map(func(id: int) -> String: return Heroes.key(id)),
		"roles": ["zhu", "zhong", "fan", "nei", "fan", "fan", "zhong", "fan"], "deck": rows}, Heroes.REVISION_B5_V1) else null


func _reply(trick: String, responder: int, decision_kind: String) -> void:
	var k := _response_fixture(trick, responder)
	if not await _prepare(k):
		return
	var declarer := 1 - responder
	if not _check(_walk(k, declarer, "play") and _confirmation(k, declarer, "use", 4 * declarer, responder if trick == "juedou" else -1)
			and _walk(k, responder, decision_kind), "legally open " + trick + " reply from seat %d" % responder):
		return
	var table := _app._table
	var prev_ray: int = table._attack_rays._seen if table._attack_rays != null else -1
	var prev_hit := _hits.size()
	var prev_cast := _casts.size()
	var before: Dictionary = _session.current_view()
	var last_seq := int(before.events.back().seq)
	# The local player has already discarded down for the remote Nanman.
	var material := 4 * responder + (3 if responder == 0 else 0)
	if not _check(_confirmation(k, responder, "respond", material), "real ordinary physical reply to " + trick,
			{"decision":k.view_for(responder).decision}):
		return
	var response: Array = k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return int(e.seq) > last_seq and e.kind == "respond" and e.get("card") == "sha" and int(e.actor) == responder)
	if not _check(response.size() == 1 and response[0].shown.id == material and response[0].shown.type == "sha"
			and not response[0].get("virtual", false) and not response[0].has("nature"), "actual published material has no element: " + trick, {"event":response}):
		return
	var seq := int(response[0].seq)
	var node := table._sha_nodes.get(responder) as Node2D
	if _check(_casts.size() == prev_cast + 1 and _casts.back() == Vector2i(seq, responder) and node != null and node.visible,
			"the accepted reply plays one source glyph at the responder: " + trick, {"casts":str(_casts)}):
		var clock := node.get_node("AnimationPlayer") as AnimationPlayer
		_check(node.position.is_equal_approx(Vector2(table._seat_origins()[responder])) and
			is_equal_approx(clock.get_animation(&"sha").length, 25.0 / 60.0), "original 25-tick arc and live seat origin: " + trick)
		var newest_frame := 0.0
		var sample: Image
		var deadline := Time.get_ticks_msec() + 1100
		while node.visible and Time.get_ticks_msec() < deadline:
			newest_frame = maxf(newest_frame, clock.current_animation_position)
			if sample == null and newest_frame > 0.075:
				await RenderingServer.frame_post_draw
				sample = root.get_texture().get_image()
			await process_frame
		_check(not node.visible and newest_frame > 0.35 and sample != null, "reply arc advances and clears normally: " + trick, {"observed_s":newest_frame})
		if sample != null:
			_check(sample.save_png(_output.path_join("reply-" + trick + ".png")) == OK, "reply window framebuffer: " + trick)
	_check((table._attack_rays._seen if table._attack_rays != null else -1) == prev_ray and _hits.size() == prev_hit,
		"pure reply fabricates neither attack line nor damage: " + trick)
	_check(k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record()).ok, "physical reply leaves legal zones and replay: " + trick)


func _elemental_chain(nature: String, source_sound: String) -> void:
	var k := _fixture(nature)
	if not await _prepare(k):
		return
	for control in ["Hand_0", "Seat_0", "Seat_1", "ConfirmAction"]:
		if not await _tap(control):
			return
	if not _check(k.view_for(0).players[0].linked and k.view_for(0).players[1].linked, "actual Iron Chain connects two live seats: " + nature):
		return
	var tail := int(k.view_for(0).events.back().seq)
	for control in ["Hand_1", "Seat_1", "ConfirmAction"]:
		if not await _tap(control):
			return
	var reports: Array = k.view_for(0).events.filter(func(e: Dictionary) -> bool: return int(e.seq) > tail)
	var damage := reports.filter(func(e: Dictionary) -> bool: return e.kind == "damage")
	var releases := reports.filter(func(e: Dictionary) -> bool: return e.kind == "link_changed" and not e.linked and e.reason == "damage")
	var uses := reports.filter(func(e: Dictionary) -> bool: return e.kind == "use" and e.card == "sha")
	if not _check(damage.size() == 2 and releases.size() == 2 and uses.size() == 1
			and damage[0].target == 1 and damage[1].target == 0 and damage[1].get("chain_from") == 1
			and damage[0].nature == nature and damage[1].nature == nature and damage[0].amount == 1 and damage[1].amount == 1
			and damage[0].seq < releases[0].seq and releases[0].seq < damage[1].seq and damage[1].seq < releases[1].seq,
			"real publish order: one declaration, direct hit then unlink, transmitted hit then unlink: " + nature, {"damage":damage, "releases":releases}):
		return
	var table := _app._table
	var pool: Dictionary = table._fire_sha_nodes if nature == "fire" else table._thunder_sha_nodes
	var sample: Image
	var peaks := Vector2.ZERO
	var audible := false
	var deadline := Time.get_ticks_msec() + 2600
	while Time.get_ticks_msec() < deadline:
		for i in [0, 1]:
			var node := pool.get(i) as Node2D
			if node != null and node.visible:
				var player := node.get_node("AnimationPlayer") as AnimationPlayer
				peaks[i] = maxf(peaks[i], player.current_animation_position)
		if sample == null and maxf(peaks.x, peaks.y) > 0.08:
			await RenderingServer.frame_post_draw
			sample = root.get_texture().get_image()
		audible = audible or not _matching(source_sound).is_empty()
		if pool.has(0) and pool.has(1) and not pool[0].visible and not pool[1].visible and _hits.size() == 2:
			break
		await process_frame
	var one := pool.get(1) as Node2D
	var two := pool.get(0) as Node2D
	if not _check(one != null and two != null and one != two and _hits == [Vector2i(damage[0].seq, 1), Vector2i(damage[1].seq, 0)]
			and _casts == [Vector2i(uses[0].seq, 0)] and table._attack_rays._seen == int(uses[0].seq),
			"each actual loser gets a distinct timed native hit; only initial use gets a ray and glyph: " + nature):
		return
	var first := one.get_node("AnimationPlayer") as AnimationPlayer
	var second := two.get_node("AnimationPlayer") as AnimationPlayer
	var clip := StringName(nature + "_sha")
	_check(is_equal_approx(first.get_animation(clip).length, 8.0/30.0) and is_equal_approx(second.get_animation(clip).length, 8.0/30.0)
		and one.position.is_equal_approx(Vector2(table._seat_origins()[1])) and two.position.is_equal_approx(Vector2(table._seat_origins()[0])),
		"8 per-portrait 1/30-second animation frames for both hits: " + nature)
	# These events intentionally do not start together in full motion.
	# The separate channel and cue tests measure PCM and overlap independently.
	_check(audible and not one.visible and not two.visible and minf(peaks.x, peaks.y) >= 6.0/30.0 and sample != null,
		"both actual players advance and hide naturally while the hurt route is audible: " + nature, {"observed_s":str(peaks)})
	if sample != null:
		_check(sample.save_png(_output.path_join("chain-" + nature + ".png")) == OK, "native linked hit window framebuffer: " + nature)
	for seat in [0, 1]:
		_check(not table._layout_seats[seat]._chain_clip.visible and not table._layout_seats[seat]._linked,
			"unlink close ends without lingering portrait chain: %s %d" % [nature, seat])
	_check(k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record()).ok, "elemental cast leaves legal zones and replay: " + nature)


func _run() -> void:
	create_timer(55.0).timeout.connect(func() -> void: printerr("PC_ORDINARY_SHA_PHASES TIMEOUT"); quit(1))
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_output = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() == "WASAPI"
		and "--isolated-prefs" in args and _output.is_absolute_path(), "real Windows and WASAPI"):
		quit(2)
		return
	root.size = Vector2i(1334, 750)
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("voice", 0)
	Prefs.live().choose_audio_level("effects", 85)
	AudioServer.set_bus_mute(0, true)
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_view: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.military_identity_replay_root = _output
	await _reply("juedou", 1, "duel")
	await _reply("nanman", 0, "aoe_sha")
	await _elemental_chain("fire", "raw_hit_huo.mp3")
	await _elemental_chain("thunder", "raw_hit_lei.mp3")
	_session.stop()
	var report := FileAccess.open(_output.path_join("receipt.json"), FileAccess.WRITE)
	if report == null:
		quit(2)
		return
	report.store_string(JSON.stringify({"checks":_checks,"driver":AudioServer.get_driver_name(),"failures":_errors}, "  "))
	print("PC_ORDINARY_SHA_PHASES checks=%d failures=%d" % [_checks.size(), _errors])
	quit(1 if _errors else 0)
