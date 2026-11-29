extends "res://tests/test_original_pc_country_practice_live.gd"
## Windows renderer, genuine decisions and save/replay; only the clock is
## stepped by the harness. No appended events, seeded hands or forced deaths.

const Scenario := preload("res://tests/test_original_pc_country_fierce_rules.gd")

var _entry: Dictionary = {}
var _render: Dictionary = {}
var _material_sha: Dictionary = {}
var _material_shan: Dictionary = {}


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	_seed = Scenario.SEED
	_flavor = Country.FIERCE
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=42" in args
			and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(), "fresh Windows instance and storage"):
		return
	Prefs.live().choose_aspect("20:9")
	Prefs.live().choose_motion("off")
	Prefs.live().choose_audio_level("music", 40)
	Prefs.live().choose_audio_level("effects", 55)
	root.size = WIDER
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	for key in LEGACY:
		_session.set(key, _out.path_join(key + "-untouched.json"))
	_session.card_rules_replay_path = _out.path_join("identity-untouched.json")
	_session.country_replay_root = _out
	_session.changed.connect(func(_next: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_errors.append)
	for key in ["OfflineMode", Country.ID, "ModeStart"]:
		if not await _tap(key):
			return
	var until := Time.get_ticks_msec() + 5700
	while _app._page != "picker" and Time.get_ticks_msec() < until:
		await process_frame
	var picker := _app.find_child("CountryPicker", true, false) as Control
	if not _ok(picker != null, "country picker starts from the real menu"):
		return
	var rules := _button("CountryRules") as OptionButton
	var index := Country.OPTIONS.keys().find(_flavor)
	rules.select(index)
	rules.item_selected.emit(index)
	await _settle()
	if not await _choose(picker, Scenario.MAIN) or not await _choose(picker, Scenario.VICE) or not await _tap("CountryStart"):
		return
	var board := _app._table as BOARD
	var audio := _app._battle_audio
	if not _ok(board != null and board._seat_total == 6 and _view().country_ruleset == Country.FIERCE
			and _app._bgm.playing and _app._bgm.stream == audio._ordinary_track, "ordinary music and six-seat board at launch"):
		return
	_session.set_fast(true)
	for i in 183:
		if not _ok(not _view().country_fierce and _advance_local_or_ai(_view()), "legal route to the endgame at %d" % i):
			return
		if i % 12 == 0:
			await process_frame
	await _settle()
	var before := _view()
	_session.set_fast(false)
	Prefs.live().choose_motion("full")
	if not await _capture("01-before-fierce.png"):
		return
	if not _ok(_advance_local_or_ai(before) and _view().country_fierce and board.country_fierce_arrived(),
			"natural boundary reached through a live kernel command"):
		return
	_entry = _recent("gz_fierce")
	var stage := board._country_fierce
	var cue := audio._fierce_cue
	if not _ok(stage != null and stage.intro_running() and _app._bgm.stream == audio._ordinary_track
			and cue != null and cue.playing and cue.stream.resource_path.ends_with("aozhan_start.mp3"),
			"one-shot entry uses the original clip and original cue; normal BGM has not switched yet"):
		return
	if not await _wait_intro_pose(stage):
		return
	_render.intro_tick = stage._intro_tick
	if not await _capture("02-original-fierce-entry.png"):
		return
	until = Time.get_ticks_msec() + 2400
	while stage.intro_running() and Time.get_ticks_msec() < until:
		await process_frame
	await _settle()
	if not _ok(not stage.intro_running() and audio._fierce_track != null and _app._bgm.stream == audio._fierce_track
			and _app._bgm.playing and audio._fierce_track.loop and _app._bgm.get_playback_position() > 0.0,
			"BGM switches to the looping original stream when the intro finishes"):
		return
	var tick := stage._fire_tick
	var fire_pose: Dictionary = stage._fire_slot.pose
	if not await _capture("03-original-fierce-fire.png"):
		return
	until = Time.get_ticks_msec() + 1000
	while stage._fire_slot.pose == fire_pose and Time.get_ticks_msec() < until:
		await process_frame
	if not _ok(stage._fire_tick != tick and not stage._fire_slot.pose.is_empty()
			and stage._fire_slot.pose != fire_pose, "the original full-table fire actually advances"):
		return
	_render.fire_ticks = [tick, stage._fire_tick]
	if not await _capture("04-fire-next-frame.png"):
		return
	var op := Scenario.preferred(_view())
	if not _ok(_view().decision.kind == "play" and op.effective == "sha" and op.skill.is_empty()
			and before.hand.any(func(c: Dictionary) -> bool: return c.id == op.card and c.type == "tao"),
			"an already-held Peach becomes Sha, not a new physical card or skill"):
		return
	var hand := _button("Hand_%d" % int(op.card))
	if not _ok(hand != null and hand._fierce_face and hand.tooltip_text.contains("只能当杀或闪")
			and board.get_node("Goal").text == stage.HINT, "both original Peach face frames and the state notice are bound"):
		return
	if not await _tap("Hand_%d" % int(op.card)) or not await _tap("Seat_%d" % int(op.target)) or not await _tap("ConfirmAction"):
		return
	_material_sha = _recent("use", "sha", int(op.card))
	if not _ok(not _material_sha.is_empty() and _material_sha.virtual and _material_sha.shown.type == "tao",
			"confirm through original table gestures sends a real Peach-as-Sha"):
		return
	root.size = Vector2i(1024, 768)
	Prefs.live().choose_aspect("4:3")
	await _settle()
	if not _ok(stage._fire_slot.position.is_equal_approx(board.size * 0.5)
			and stage._fire_slot.scale.is_equal_approx(board.size / Vector2(1334, 750)),
			"ambient fire fills the resized landscape viewport"):
		return
	var still := _view()
	Prefs.live().choose_motion("off")
	Prefs.live().choose_audio_level("music", 0)
	await _settle()
	if not _ok(not stage.is_processing() and stage._fire_slot.visible and not stage.intro_running()
			and _app._bgm.stream_paused and _view().revision == still.revision,
			"no new input or replay while muting music or freezing persistent fire"):
		return
	Prefs.live().choose_audio_level("music", 40)
	if not await _capture("05-mirror-snapshot-4x3.png"):
		return
	# Restore the actual live projection to a new table without republishing
	# the original event batch. This tests snapshot presentation, not transport.
	_app._new_table()
	board = _app._table as BOARD
	_app._session_changed(still)
	stage = board._country_fierce
	if not _ok(stage != null and stage._fire_slot.visible and not stage.intro_running() and not board.country_fierce_arrived()
			and not cue.playing and _app._bgm.playing and _app._bgm.stream == audio._fierce_track,
			"fresh table from the live snapshot directly restores stage art and BGM, not the intro or SFX"):
		return
	var dodge := {}
	for i in 28:
		var v := _view()
		if v.decision.get("kind") == "dodge":
			var candidate := Scenario.preferred(v)
			if v.hand.any(func(c: Dictionary) -> bool: return c.id == candidate.card and c.type == "tao"):
				dodge = candidate
				break
		if not _step(v):
			return
	if not _ok(not dodge.is_empty(), "live counter-window offers Peach as Shan"):
		return
	if not await _tap("Hand_%d" % int(dodge.card)) or not await _tap("ConfirmAction"):
		return
	_material_shan = _recent("respond", "shan", int(dodge.card))
	if not _ok(not _material_shan.is_empty() and _material_shan.virtual and _material_shan.shown.type == "tao",
			"live Peach-as-Shan consumes the original printed card"):
		return
	_session.set_fast(true)
	for i in 310:
		if not _view().winner.is_empty():
			break
		if not _step(_view()):
			return
		if i % 14 == 0:
			await process_frame
	if not _ok(not _view().winner.is_empty() and _session._kernel.audit_zones().is_empty(), "natural settlement with conserved card zones"):
		return
	var path := _out.path_join(Country.RECORD_NAMES[Country.FIERCE])
	var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var hash_at := FileAccess.get_sha256(path)
	if not _ok(Replay.validate_replay(record, false).ok and record.hash == _session._kernel.fingerprint()
			and not FileAccess.file_exists(_out.path_join(Country.RECORD_NAMES[Country.STANDARD])),
			"distinct v2 save with original v1 slot unused"):
		return
	await _await_result(board.original_pc_result)
	if not await _tap("LastReplayResult"):
		return
	board = _app._table as BOARD
	if not _ok(_view().replay and not _view().country_fierce and _app._bgm.stream == audio._ordinary_track,
			"fresh replay starts before the transition with no previous BGM leaking"):
		return
	for i: int in record.commands.size():
		_session.step_playback()
		if _view().country_fierce:
			break
		if i % 20 == 0:
			await process_frame
	stage = board._country_fierce
	if not _ok(_view().country_fierce and not _view().playing and stage != null and stage._fire_slot.visible
			and not stage.intro_running() and not _app._bgm.playing and not cue.playing,
			"paused replay reflects the state without a transient or audible music start"):
		return
	_session.set_fast(false)
	if not await _tap("ReplayToggle") or not _ok(_view().playing and _app._bgm.playing
			and _app._bgm.stream == audio._fierce_track and not cue.playing and not stage.intro_running(),
			"resume uses the stage theme without replaying the entry"):
		return
	if not await _tap("ReplayToggle") or not await _capture("06-fierce-paused-replay.png"):
		return
	for i in range(int(_view().replay_index), record.commands.size()):
		_session.step_playback()
		if i % 18 == 0:
			await process_frame
	if not _ok(_errors.is_empty() and _session._kernel.fingerprint() == record.hash and FileAccess.get_sha256(path) == hash_at,
			"reconstructed terminal hash and byte-identical saved recording"):
		return
	var receipt := FileAccess.open(_out.path_join("country-fierce-live.json"), FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"status": "PASS", "checks": _checks, "seed": _seed, "entry": _entry, "render": _render,
		"layout": _capture_sizes, "screens": _frames, "sha_material": _material_sha, "shan_material": _material_shan,
		"replay_sha256": hash_at, "match_hash": record.hash, "winner": _view().winner, "commands": record.commands.size(),
		"audio_driver": AudioServer.get_driver_name(), "restored_projection": true}, "\t"))
	receipt.close()
	_app.queue_free()
	await _settle()
	var drain_until := Time.get_ticks_msec() + 7000
	while Loads.live().is_processing() and Time.get_ticks_msec() < drain_until:
		await process_frame
	if Loads.live().is_processing():
		push_error("resource loads did not drain before the test renderer shut down")
		quit(1)
		return
	print("PC_COUNTRY_FIERCE_LIVE PASS checks=%d" % _checks)
	quit()


func _wait_intro_pose(stage: Control) -> bool:
	var until := Time.get_ticks_msec() + 1700
	while stage.intro_running() and stage._intro_tick < 18 and Time.get_ticks_msec() < until:
		await process_frame
	return _ok(stage.intro_running() and stage._intro_tick >= 18 and stage._intro_slots[0].visible, "real intro triangles visible")


func _step(view: Dictionary) -> bool:
	if view.decision.is_empty():
		return _ok(_advance_local_or_ai(view), "the live session ticks its local AI")
	var op := Scenario.preferred(view)
	return _ok(not op.is_empty() and _session.local_choice(view.decision.request_id, view.revision, op.id),
		"normal live command after stage entry")


func _recent(kind: String, effect := "", material_id := -1) -> Dictionary:
	for e: Dictionary in _view().events.duplicate():
		if e.kind == kind and (effect.is_empty() or (e.get("card") == effect and e.get("shown", {}).get("id") == material_id)):
			return e
	return {}
