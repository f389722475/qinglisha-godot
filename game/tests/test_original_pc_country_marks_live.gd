extends "res://tests/test_original_pc_country_practice_live.gd"
## Real menu and commands, no synthetic reward, replay message or mock animation.

const Marks := preload("res://presentation/original_pc/country/country_marks.gd")
var _fish := false
var _marks: Marks
var _started: Array[Dictionary] = []


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	_fish = "--fish" in args
	_seed = 19
	_flavor = Country.STANDARD
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=19" in args
			and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(), "fresh Windows viewport and file storage"):
		return
	Prefs.live().choose_aspect("20:9")
	Prefs.live().choose_motion("off")
	Prefs.live().choose_audio_level("music", 0)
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
	var end := Time.get_ticks_msec() + 5600
	while _app._page != "picker" and Time.get_ticks_msec() < end:
		await process_frame
	var picker := _app.find_child("CountryPicker", true, false) as Control
	if not _ok(picker != null and _view().is_empty(), "real source chooser"):
		return
	var rules := _button("CountryRules") as OptionButton
	var index := Country.OPTIONS.keys().find(_flavor)
	rules.select(index)
	rules.item_selected.emit(index)
	await _settle()
	if not await _choose(picker, "gz_32031" if _fish else "gz_32046"):
		return
	if not await _choose(picker, "gz_32035" if _fish else "gz_32047") or not await _tap("CountryStart"):
		return
	var board := _app._table as BOARD
	_marks = board._country_marks
	if not _ok(_marks != null and _marks._owners.is_empty() and _view().players[0].gz_revealed == 0,
			"source marks start empty when generals are dark"):
		return
	_marks.grant_started.connect(func(seq: int, seat: int, key: StringName) -> void:
		_started.append({"seq": seq, "seat": seat, "key": key, "ms": Time.get_ticks_msec()}))
	_session.set_fast(true)
	if _view().decision.get("kind") == "opening_hand" and not await _tap("Action_pass"):
		return
	if not await _until_local("gz_reveal", 18):
		return
	_session.set_fast(false)
	Prefs.live().choose_motion("full")
	if not await _tap("Action_gz_both"):
		return
	var key := &"gz_fish" if _fish else &"gz_bond"
	var remote: Dictionary = _session._kernel.view_for(2)
	if not _ok(remote.players[0].gz_marks == _view().players[0].gz_marks and not remote.players[0].has("gz_skills")
			and remote.players[1].gz_vice.is_empty() and int(remote.players[0].gz_marks.get(String(key), 0)) == (2 if _fish else 1),
			"only already-public counters project to the other seat"):
		return
	if not await _wait_for_mark(&"gz_vanguard", 14) or not await _capture("01-first-grant.png"):
		return
	var first_pose: Dictionary = _marks._slots[0].pose
	if not await _wait_for_mark(&"gz_vanguard", 39) or not _ok(_marks._slots[0].pose != first_pose, "original vertices advance"):
		return
	if not await _capture("02-first-grant-later.png") or not await _wait_for_flight(&"gz_vanguard"):
		return
	if not await _capture("03-fly-to-rail.png") or not await _wait_for_mark(key, 28):
		return
	if not _ok(_started.size() == 2 and _started[0].key == &"gz_vanguard" and _started[1].key == key
			and _started[1].seq > _started[0].seq and int(_started[1].ms) - int(_started[0].ms) >= 1400
			and _marks._concealed(0, &"gz_vanguard") == 0 and _marks._concealed(0, key) == (2 if _fish else 1),
			"native acquisition queue is sequential, including the compact counters"):
		return
	root.size = Vector2i(1024, 768)
	Prefs.live().choose_aspect("4:3")
	await _settle()
	if not _ok(_marks._pivot.position.is_equal_approx(board.size * 0.5)
			and _marks._pivot.visible and _marks._origins[0].x >= board._scroll.position.x,
			"centering and rail reflow in-flight on a second landscape aspect"):
		return
	if not await _capture("04-fish-grant-4x3.png" if _fish else "04-bond-grant-4x3.png"):
		return
	if _fish:
		# Cancel the active fish and its queued duplicate via the actual preference;
		# no play request/counters should be affected by switching accessibility mode.
		var revision := int(_view().revision)
		Prefs.live().choose_motion("reduced")
		await _settle()
		if not _ok(not _marks.is_processing() and not _marks._pivot.visible and not _marks._flyout.visible
				and _marks._waiting.is_empty() and int(_view().revision) == revision and int(_marks._owners[0].gz_fish) == 2,
				"reduced motion clears pending visuals but not the two earned tokens"):
			return
	else:
		if not await _wait_done():
			return
	var rail := _marks._icon_rect(0, 0, Vector2(30, 34))
	if not _ok(not rail.intersects((board.get_node("SortHand") as Control).get_rect())
			and not rail.intersects((board.get_node("MatchHistory") as Control).get_rect())
			and rail.end.y <= board._scroll.position.y, "compact mark rail doesn't overlap sorting, history or hand hitboxes"):
		return
	if not await _capture("05-owned-rail-4x3.png"):
		return
	root.size = WIDER
	Prefs.live().choose_aspect("20:9")
	if not await _until_local("play", 24):
		return
	var action := "Action_pcgz_fish_draw" if _fish else "Action_pcgz_bond_draw"
	var hand := int(_view().players[0].hand_count)
	if not await _tap(action) or not _ok(int(_view().players[0].hand_count) == hand + (1 if _fish else 2),
			"normal legal draw path pays one actual mark"):
		return
	if not await _assert_spent(board, key, "06-fish-spent.png" if _fish else "06-bond-spent.png"):
		return
	if not _fish:
		if not await _tap("Action_pcgz_vanguard_begin"):
			return
		var target := -1
		for op: Dictionary in _view().decision.options:
			if op.action == "pcgz_mark_target" and _view().players[int(op.target)].gz_vice.is_empty():
				target = int(op.target)
				break
		if not _ok(target > 0, "real first mark has a dark target") or not await _tap("Seat_%d" % target):
			return
		if not await _tap("Action_gz_look_vice"):
			return
		var peek := _view()
		var stranger: Dictionary = _session._kernel.view_for(2)
		if not _ok(peek.decision.get("intel", {}).has("hero") and peek.players[target].gz_vice.is_empty()
				and str(stranger.events).find('"intel"') == -1 and not stranger.decision.has("intel"),
				"the visual mark cannot reveal the private inspected deputy"):
			return
		if not await _tap("Action_gz_ack") or not await _assert_spent(board, &"gz_vanguard", "07-first-mark-spent.png"):
			return
	_session.set_fast(true)
	if _fish and not await _ai_mark_rail(board):
		return
	if not await _finish_game():
		return
	var path := _out.path_join(Country.RECORD_NAMES[_flavor])
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var verdict := Replay.validate_replay(saved, false)
	if not _ok(verdict.ok and verdict.hash == _session._kernel.fingerprint(), "the real match recording still recalculates"):
		return
	var recorded_hash := FileAccess.get_sha256(path)
	await _await_result(board.original_pc_result)
	if not await _tap("LastReplayResult"):
		return
	var replay_board := _app._table as BOARD
	for cmd in saved.commands.size():
		_session.step_playback()
		if cmd < 8:
			var projected := _view()
			if not _ok(not replay_board._country_marks.is_processing()
					and replay_board._country_marks._owners.get(0, {}) == (
						projected.players[0].gz_marks if projected.players[0].gz_marks.values().max() > 0 else {}),
					"paused replay reconciles exactly, no grant animation"):
				return
		if cmd % 18 == 0:
			await process_frame
	if not _ok(_view().replay and _session._kernel.fingerprint() == saved.hash and FileAccess.get_sha256(path) == recorded_hash
			and _errors.is_empty(), "timeline reconstructed the same terminal hash without modifying recorded bytes"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	end = Time.get_ticks_msec() + 5000
	while Loads.live().is_processing() and Time.get_ticks_msec() < end:
		await process_frame
	await _settle()
	var file := FileAccess.open(_out.path_join("country-marks-live.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"status": "PASS", "fish": _fish, "checks": _checks, "screens": _frames,
		"landscapes": _capture_sizes, "started": _started, "fingerprint": saved.hash, "record_sha256": recorded_hash,
		"commands": saved.commands.size(), "renderer": RenderingServer.get_current_rendering_method()}, "  ", true, true) + "\n")
	file.close()
	print("PC_COUNTRY_MARKS_LIVE PASS %s: %d checks, %d commands" % ["fish" if _fish else "bond", _checks, saved.commands.size()])
	quit()


func _wait_for_mark(key: StringName, tick: int) -> bool:
	var end := Time.get_ticks_msec() + 3500
	while Time.get_ticks_msec() < end:
		if _marks._active.get("key", &"") == key and _marks._pivot.visible and _marks._tick >= tick:
			return _ok(_marks._clip.ticks() == 81 and _marks._slots.any(func(slot: Node2D) -> bool: return slot.visible),
				"actual native pose on the active mark " + String(key))
		await process_frame
	return _ok(false, "could not see " + String(key) + " after legal reveal")


func _wait_for_flight(key: StringName) -> bool:
	var end := Time.get_ticks_msec() + 2500
	while Time.get_ticks_msec() < end:
		if _marks._active.get("key", &"") == key and _marks._flyout.visible:
			return _ok(not _marks._pivot.visible and _marks._flyout.texture == CountryArt.mark(String(key)),
				"center pose hands off to the native 0.2s moving glyph")
		await process_frame
	return _ok(false, "mark did not fly to the rail")


func _wait_done() -> bool:
	var end := Time.get_ticks_msec() + 3500
	while _marks.is_processing() and Time.get_ticks_msec() < end:
		await process_frame
	return _ok(not _marks.is_processing() and not _marks._pivot.visible and not _marks._flyout.visible
			and _marks._waiting.is_empty(), "one-shot queue completes without a stale overlay")


func _ai_mark_rail(board: BOARD) -> bool:
	var baseline := int(_view().events.back().seq)
	for i in 160:
		var view := _view()
		for event: Dictionary in view.events:
			if int(event.seq) <= baseline or event.kind != "gz_mark" or event.get("amount") != 1 or int(event.actor) <= 0:
				continue
			var seat := int(event.actor)
			if int(_marks._owners.get(seat, {}).get(event.mark, 0)) <= 0:
				continue
			var panel := board._layout_seats[seat] as BOARD.SourceSeat
			var extent := Rect2(panel.position, panel.size * panel.scale)
			var glyph := _marks._icon_rect(seat, 0, Vector2(30, 34))
			var badge: Sprite2D = panel.paper._hand_badge
			var count := board.get_global_transform().affine_inverse() * badge.get_global_transform() * badge.get_rect()
			if not _ok(extent.encloses(glyph) and not glyph.intersects(count) and not _marks.is_processing(),
					"real AI's public mark is drawn on its portrait even with motion suppressed"):
				return false
			return await _capture("08-ai-owned-mark.png")
		if not view.winner.is_empty() or not _advance_local_or_ai(view):
			break
		if i % 10 == 0:
			await process_frame
	return _ok(false, "the recorded seed did not produce a visible AI mark")


func _assert_spent(board: BOARD, key: StringName, capture: String) -> bool:
	if not _fish:
		await create_timer(0.50).timeout
	var event: Dictionary = {}
	for e: Dictionary in _view().events:
		if e.kind == "gz_mark" and e.get("mark") == String(key) and e.get("amount") == -1 and e.actor == 0:
			event = e
	if not _ok(not event.is_empty(), "spend originates in the accepted public event"):
		return false
	var face := board._played.get_node_or_null("Played_%d" % int(event.seq)) as Control
	if not _ok(face != null and face.is_visible_in_tree() and face._special_mark != null
			and face._special_mark == Marks.Art.card(key) and face._special_mark.get_size() == Vector2(133, 181)
			and face._layers.is_empty() and not face.has_focus(), "native special card in public discard row, no synthetic rank or suit"):
		return false
	return await _capture(capture)
