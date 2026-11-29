extends "res://tests/test_original_pc_country_table_live.gd"
## Real rendered Windows scene; stock game commands through MatchSession.

const Army := preload("res://content/pc_military_identity.gd")
const SEEDS := {Army.EIGHT: 8, Army.FIVE: 13}
var _mode := ""


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
		elif arg.begins_with("--military-mode="):
			_mode = arg.trim_prefix("--military-mode=")
	_seed = int(SEEDS.get(_mode, 0))
	if not _ok(DisplayServer.get_name() == "Windows" and _seed > 0 and "--seed=%d" % _seed in args
			and "--isolated-prefs" in args and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out)
			and DirAccess.get_files_at(_out).is_empty(), "renderer, stock seed and isolated output"):
		return
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_identity_opening_redraw("once") # not allowed to bleed into this mode
	root.size = WIDE
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	for key: String in LEGACY:
		_session.set(key, _out.path_join(key + "-untouched.json"))
	_session.card_rules_replay_path = _out.path_join("legacy-v17-untouched.json")
	_session.military_identity_replay_root = _out
	_session.changed.connect(func(_next: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_errors.append)
	for key: String in ["OfflineMode", _mode, "ModeStart"]:
		if not await _tap(key):
			return
	var limit := Time.get_ticks_msec() + 7000
	while _app._page != "picker" and Time.get_ticks_msec() < limit:
		await process_frame
	var capacity := Army.seat_count(_mode)
	var pick_seat := "Position%d" % capacity
	var picker: Control = _app.find_child(pick_seat, true, false).get_parent().get_parent() if _button(pick_seat) != null else null
	if not _ok(_app._page == "picker" and picker != null and not _button(pick_seat).disabled
			and _button("LastReplay").disabled, "correct seat picker and no cross-mode record"):
		return
	if not await _tap(pick_seat):
		return
	var shown_seed: int = picker.current_seed()
	if not _ok(posmod(-_lord_at(shown_seed, capacity), capacity) + 1 == capacity, "last relative seat changes the actual preview seed"):
		return
	if not await _tap("zhu") or not await _capture("01-native-picker.png") or not await _tap("Hero_caocao"):
		return
	var board := _app._table as BOARD
	var view := _view()
	if not _ok(view.mode_id == _mode and view.seed == _seed and view.active == 0 and view.phase == "play"
			and view.players[0].max_hp == 5 and view.players.size() == capacity and view.hand.size() == 6
			and _sole_turn_flame(), "UI enters real primary seat, no leaked legacy redraw and active original cue"):
		return
	if not _army_geometry(board, capacity) or not await _capture("02-opening-military.png"):
		return
	# A regular table capture (not the transitional crossed axes pose).
	var intro_limit := Time.get_ticks_msec() + 3500
	while board._opening != null and board._opening.visible and Time.get_ticks_msec() < intro_limit:
		await process_frame
	if not _ok(board._opening == null or not board._opening.visible, "source opening animation settles"):
		return
	if not await _capture("02-wide-table.png"):
		return
	for cfg: Array in [[WIDER, "20:9", "03-wide20x9-table.png"], [Vector2i(1024, 768), "4:3", "04-wide4x3-table.png"]]:
		Prefs.live().choose_aspect(cfg[1])
		root.size = cfg[0]
		await _settle()
		if not _army_geometry(board, capacity) or not await _capture(cfg[2]):
			return
	if not await _tap("DeckView"):
		return
	var inventory := board._board_deck
	if not _ok(inventory.visible and inventory._catalog_ruleset == Army.MODES[_mode].ruleset
			and not inventory._entries.muniu.visible and inventory._entries.fire_sha.text.contains("×5")
			and inventory._entries.thunder_sha.text.contains("×9") and inventory._entries.sha.text.contains("×30"),
			"deck viewer uses the real 160-print group"):
		return
	if not await _tap("ClosePCDeck"):
		return
	var last := capacity - 1
	var card := 151 if capacity == 8 else 153
	if not await _tap("Hand_%d" % card) or not await _tap("Seat_%d" % last, true):
		return
	if not _ok(not _button("ConfirmAction").disabled and board._target == last and _flame(last, true).is_playing(),
			"touch selects the last live seat and starts its native picked cue"):
		return
	if not await _capture("05-last-seat-picked.png") or not await _tap("ConfirmAction"):
		return
	var event := _card_event("use", card)
	if not _ok(event.get("card") == "sha" and int(event.get("target", -1)) == last and not _flame(last, true).is_playing(),
			"official Sha effect reaches that seat, clears selection and uses the same physical card"):
		return
	_app._battle_audio.set_enabled(false)
	Prefs.live().choose_motion("off")
	_session.set_fast(true)
	if not await _finish_game():
		return
	var path := _out.path_join(Army.MODES[_mode].replay)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
	var verification := Replay.validate_replay(data, false)
	var sha := FileAccess.get_sha256(path)
	var result := board.original_pc_result as RESULT
	if not _ok(verification.ok and verification.hash == _session._kernel.fingerprint() and data.setup.is_empty()
			and result.visible and result._detail.text.contains(Army.MODES[_mode].label)
			and result._rows.get_child_count() == capacity + 1,
			"the native result includes every seat; terminal record replays with no authored setup"):
		return
	if not await _capture("06-result.png"):
		return
	var scroll := result._rows.get_parent() as ScrollContainer
	var terminal_row := result._rows.get_child(capacity) as Control
	scroll.ensure_control_visible(terminal_row)
	await _settle()
	if not _ok(scroll.get_global_rect().grow(1.0).encloses(terminal_row.get_global_rect()),
			"last result row in full view: %s / %s" % [terminal_row.get_global_rect(), scroll.get_global_rect()]):
		return
	if not await _tap("LastReplayResult"):
		return
	if not _ok(_view().replay and _view().replay_index == 0 and _view().decision.is_empty()
			and _app._table._seat_total == capacity, "same board reconstructed for read-only playback"):
		return
	if not await _tap("ReplayStep"):
		return
	for i in range(_view().replay_index, data.commands.size()):
		_session.step_playback()
		if i % 24 == 0:
			await process_frame
	if not _ok(_view().replay_index == data.commands.size() and _session._kernel.fingerprint() == data.hash
			and FileAccess.get_sha256(path) == sha and not _session.has_replay(Army.FIVE if _mode == Army.EIGHT else Army.EIGHT)
			and not _session.has_replay() and _errors.is_empty(), "same final state and file; separate 5/8 and legacy outlets"):
		return
	if not await _tap("FinishedLeave") or not _ok(_button("LastReplay") != null and not _button("LastReplay").disabled,
			"can return to the same mode picker and open its recording"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	limit = Time.get_ticks_msec() + 5000
	while Loads.live().is_processing() and Time.get_ticks_msec() < limit:
		await process_frame
	await _settle()
	if not _ok(not Loads.live().is_processing(), "resources released"):
		return
	var receipt := FileAccess.open(_out.path_join("military-identity-live.json"), FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"status": "PASS", "mode": _mode, "seed": _seed, "seats": capacity, "target": last,
		"checks": _checks, "winner": verification.winner, "commands": data.commands.size(), "layouts": _capture_sizes,
		"fingerprint": data.hash, "replay_sha256": sha, "renderer": RenderingServer.get_current_rendering_method(),
		"screens": _frames}, "  ", true, true) + "\n")
	receipt.close()
	print("PC_MILITARY_IDENTITY_LIVE PASS %s checks=%d commands=%d" % [_mode, _checks, data.commands.size()])
	quit()


func _lord_at(seed_value: int, n: int) -> int:
	for i in n:
		if Session.Kernel.identity_for_seed(seed_value, i, _mode) == "zhu":
			return i
	return -1


func _army_geometry(board: BOARD, capacity: int) -> bool:
	var table_bounds := board.get_global_rect()
	var previous: Rect2
	var top_left: float = INF
	var flank_left: float = 0.0
	for i in range(1, capacity):
		var seat := _button("Seat_%d" % i)
		if not _ok(seat != null and seat.is_visible_in_tree(), "physical seat %d/%d" % [i, capacity]):
			return false
		var rect := seat.get_global_rect()
		if not _ok(table_bounds.grow(0.5).encloses(rect) and rect.size.x >= 36.0
				and not rect.intersects(board.get_node("RoundClockArt").get_global_rect())
				and not rect.intersects(board._pc_phase.get_global_rect())
				and (i == 1 or rect.end.x < previous.position.x), "responsive ordered hit rectangles %dx%d seat %d: %s" %
					[root.size.x, root.size.y, i, rect]):
			return false
		if i == 1 or i == capacity - 1:
			flank_left = maxf(flank_left, rect.position.y)
		else:
			top_left = minf(top_left, rect.position.y)
		previous = rect
	return _ok(top_left < flank_left and board._played.has_readable_lane(), "clear raised center, lowered flanks and playable card lane")
