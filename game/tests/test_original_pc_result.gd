extends SceneTree
## Windows acceptance in the existing host, using real live decisions and the
## normal replay codec. Nothing writes a user's last replay or preferences.

const Candidate := preload("res://presentation/original_pc/result/result_candidate.tscn")
const Combined := preload("res://presentation/original_pc/table/combined_candidate.tscn")
const ResultPanel := preload("res://presentation/original_pc/result/result_panel.gd")
const App := preload("res://presentation/liuli/main.gd")
const Kernel := preload("res://rules/match_kernel.gd")
const Duel := preload("res://rules/dianjiang_rules.gd")
const AI := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const BASE := Vector2i(1334, 750)
const STAMP := {
	"victory": {"role": "zhong", "winner": "lord", "commands": 29, "title": "胜利", "cue": "Win.mp3",
		"hash": "9b048d257bc2088484421bbf212890d97f4d4e1114aebaebf687c653319a5929"},
	"fail": {"role": "nei", "winner": "fan", "commands": 24, "title": "失败", "cue": "Fail.mp3",
		"hash": "68501bf6fd9214f19a2ef313b41b316ae3b76bd6b1afbe93843743f666b78ab5"},
	"draw": {"role": "nei", "winner": "draw", "commands": 720, "title": "平局", "cue": "Win.mp3",
		"hash": "1fc06759191feb24f9fee5b03789d104230105c23f00c95d42cc93bde40a43bb"},
}

var _app: App
var _session: Node
var _out := ""
var _combined := false
var _checks := 0
var _captures := PackedStringArray()
var _geometry: Array[Dictionary] = []
var _records: Dictionary = {}
var _events: Array[Dictionary] = []
var _capture_fx := AudioEffectCapture.new()
var _impact: AudioStreamPlayer
var _errors := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	_combined = "--combined" in OS.get_cmdline_user_args()
	if not _require(DisplayServer.get_name() != "headless" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out)
			and DirAccess.get_files_at(_out).is_empty() and DirAccess.get_directories_at(_out).is_empty(),
			"Windows real framebuffer, fresh capture directory, isolated preferences"):
		return
	root.unresizable = true
	await process_frame
	root.size = BASE
	await _settle()
	_app = (Combined if _combined else Candidate).instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession")
	_session.presentation_events.connect(_collect)
	_session.storage_error.connect(func(msg: String) -> void: _errors.append(msg))
	_impact = _app.find_child("ImpactFx", true, false) as AudioStreamPlayer
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "PC Result QA")
	_capture_fx.buffer_length = 0.6
	AudioServer.add_bus_effect(bus, _capture_fx)
	_impact.bus = &"PC Result QA"
	var prefs := Prefs.live()
	prefs.choose_audio_level("music", 0)
	prefs.choose_audio_level("voice", 0)
	var live_file := _out.path_join("victory-live.json")
	if not await _live(96, "victory", live_file):
		return
	var panel := _panel()
	if not await _art_ready(panel, true) or not await _audio_matches("victory"):
		return
	if not await _capture("01-victory-reveal.png"):
		return
	var hash := FileAccess.get_sha256(live_file)
	var old: Control = _app._table
	if not _require(panel._animation.is_playing(), "watch-replay available before the victory clip ends"):
		return
	if not await _click(panel.get_node("Actions/LastReplayResult")):
		return
	if not _require(_app._table != old and _app.get_node("MatchSession") == _session and _view().get("replay")
			and _view().get("replay_index") == 0 and not _panel().visible,
			"real replay button opens saved recording on original host, not the old table"):
		return
	if not await _finish_replay("victory") or not await _art_ready(_panel(), true):
		return
	panel = _panel()
	await create_timer(1.56).timeout
	if not _require(not panel._animation.is_playing() and is_equal_approx(panel._animation.current_animation_position, 1.5)
			and panel.visible and not panel.get_node("Actions/LastReplayResult").visible,
			"natural one-shot holds its terminal pose, with no watch-replay loop"):
		return
	if not await _capture("02-victory-replay-hold.png"):
		return
	if not await _click(panel.get_node("Actions/FinishedLeave")):
		return
	var left_intact := FileAccess.get_sha256(live_file) == hash
	if not _require(_app._page == "picker" and _view().is_empty() and left_intact,
			"leaving replay (page=%s, empty=%s, bytes unchanged=%s)" % [_app._page, _view().is_empty(), left_intact]):
		return

	live_file = _out.path_join("defeat-live.json")
	if not await _live(30, "fail", live_file):
		return
	panel = _panel()
	if not await _art_ready(panel, true) or not await _audio_matches("fail"):
		return
	if not await _capture("03-defeat-reveal.png") or not await _check_modal(panel):
		return
	# Turn motion off while it is playing. This must neither publish another
	# finished event nor stop the independent terminal sound.
	prefs.choose_motion("off")
	if not _require(not panel._animation.is_playing()
			and is_equal_approx(panel._animation.current_animation_position, 1.5) and _impact.playing,
			"changing motion during reveal seeks to a readable final pose, leaving cue alone"):
		return
	if not await _capture("04-defeat-motion-off.png") or not await _layout_checks(panel):
		return
	var saved_loss := FileAccess.get_sha256(live_file)
	if not await _click(panel.get_node("Actions/LastReplayResult")) or not await _finish_replay("fail"):
		return
	if not await _art_ready(_panel(), false):
		return
	if not await _click(_panel().get_node("Actions/RestartMatch")):
		return
	if not _require(_app._page == "arena" and _view().seed == 30 and not _view().replay
			and _view().winner.is_empty() and not _panel().visible and FileAccess.get_sha256(live_file) == saved_loss,
			"restart uses the same seed/hero with no animation and does not overwrite the finished replay"):
		return

	if not await _draw_route(prefs):
		return
	if not await _duel_route(prefs):
		return
	if not _require(_errors.is_empty() and _events.size() == 8,
			"one event per terminal; no duplicate events or errors: " + str(_errors)):
		return
	var out := FileAccess.open(_out.path_join("result-test.json"), FileAccess.WRITE)
	if not _require(out != null, "save the acceptance receipt"):
		return
	out.store_string(JSON.stringify({"result": "PASS", "engine": Engine.get_version_info().string,
		"display": DisplayServer.get_name(), "renderer": RenderingServer.get_current_rendering_method(),
		"candidate": "combined" if _combined else "result",
		"checks": _checks, "captures": _captures, "cases": _records, "window_checks": _geometry,
		"terminal_events": _events}, "  ", true) + "\n")
	out.close()
	print("ORIGINAL_PC_RESULT PASS: %d assertions · live victory and defeat · round-limit draw · isolated duel" % _checks)
	AudioServer.remove_bus(bus)
	_capture_fx = null
	var loads := Loads.live()
	while loads.is_processing():
		await process_frame
	_app.queue_free()
	await _settle()
	await RenderingServer.frame_post_draw
	quit()


func _live(seed: int, outcome: String, path: String) -> bool:
	_session.replay_path = path
	_app._start_match(seed, "guanyu")
	# Real opponent Timer cadence. Only seat zero is supplied by this harness.
	var end := Time.get_ticks_msec() + 12000
	while _view().winner.is_empty() and Time.get_ticks_msec() < end:
		var view := _view()
		if not view.decision.is_empty():
			var opt := AI.pick(view)
			if not _require(not opt.is_empty() and _session.local_choice(view.decision.request_id,
					view.decision.revision, opt.id), "submit current locally legal command"):
				return false
		await process_frame
	if not _check_terminal(outcome, false):
		return false
	if not _require(FileAccess.file_exists(path), "real host wrote the finished replay immediately"):
		return false
	var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not _check_record(outcome, record):
		return false
	_records[outcome]["record_file_sha256"] = FileAccess.get_sha256(path)
	return true


func _finish_replay(outcome: String) -> bool:
	if not _require(_view().get("replay", false), "canonical replay is open"):
		return false
	var count: int = STAMP[outcome].commands
	for i in range(count - 1):
		_session.step_playback()
		if i % 18 == 17:
			await process_frame
	if not _require(_view().replay_index == count - 1 and _view().winner.is_empty() and not _panel().visible,
			"pre-terminal replay has no result UI"):
		return false
	_capture_fx.clear_buffer()
	if not await _click(_app._table.find_child("ReplayStep", true, false) as Button):
		return false
	return _check_terminal(outcome, true) and _require(_view().replay_index == count and _view().decision.is_empty(),
		"final step consumes exactly the saved command count")


func _draw_route(prefs: Node) -> bool:
	var simulation := Kernel.new()
	if not _require(simulation.start_match(30, "guanyu"), "ordinary identity setup for round cap"):
		return false
	var choice_count := 0
	while not simulation.finished() and choice_count <= STAMP.draw.commands:
		var seat := simulation.waiting_seat()
		var choice: Dictionary = simulation.view_for(seat).decision
		var selected: Dictionary = choice.options.front()
		for option: Dictionary in choice.options:
			if option.action in ["end", "discard", "pass"]:
				selected = option
				break
		if not simulation.submit(seat, choice.request_id, choice.revision, selected.id).ok:
			break
		choice_count += 1
	if not _require(simulation.finished() and choice_count == STAMP.draw.commands and simulation.view_for(0).winner == "draw",
			"round-cap draw uses only legal decisions, no fixed setup or modified kernel"):
		return false
	var record := simulation.replay_record()
	if not _check_record("draw", record):
		return false
	var path := _out.path_join("draw-rule-replay.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not _require(file != null, "write isolated draw input"):
		return false
	file.store_string(JSON.stringify(record, "", true, true))
	file.close()
	var original := FileAccess.get_sha256(path)
	_records.draw.record_file_sha256 = original
	_session.replay_path = path
	prefs.choose_motion("full")
	_app._open_replay()
	if not await _finish_replay("draw") or not await _art_ready(_panel(), true) or not await _audio_matches("draw"):
		return false
	if not await _capture("07-draw-reveal.png"):
		return false
	var panel := _panel()
	prefs.choose_audio_level("effects", 0)
	prefs.choose_motion("reduced")
	if not _require(not panel._animation.is_playing() and is_equal_approx(panel._animation.current_animation_position, 1.5)
			and not _impact.playing, "reduced mode holds the draw pose; effects mute silences the shared channel"):
		return false
	if not await _capture("08-draw-reduced.png"):
		return false
	prefs.choose_motion("full")
	if not _require(not panel._animation.is_playing(), "restoring motion does not replay a published outcome"):
		return false
	_app._open_replay()
	if not await _finish_replay("draw") or not await _art_ready(_panel(), true):
		return false
	if not _require(_panel()._animation.is_playing() and not _impact.playing, "muted repeat of the real final step does not start terminal audio"):
		return false
	if not await _click(_panel().get_node("Actions/FinishedLeave")):
		return false
	return _require(_app._page == "picker" and _view().is_empty() and FileAccess.get_sha256(path) == original,
		"exit while draw clip is still playing returns to picker; no replay rewrite")


func _check_record(outcome: String, record: Dictionary) -> bool:
	var expected: Dictionary = STAMP[outcome]
	var verdict := Replay.validate_replay(record, false)
	if not _require(verdict.ok and record.commands.size() == expected.commands and verdict.hash == expected.hash
			and verdict.winner == expected.winner, "schema/command legality/fingerprint " + outcome):
		return false
	_records[outcome] = {"winner": verdict.winner, "role": expected.role, "commands": expected.commands,
		"fingerprint": verdict.hash, "seed": record.seed}
	return true


func _duel_route(prefs: Node) -> bool:
	var identity_path: String = _session.replay_path
	var identity_bytes := FileAccess.get_sha256(identity_path)
	var path := _out.path_join("duel-live.json")
	_session.duel_replay_path = path
	prefs.choose_audio_level("effects", 100)
	if _combined:
		_app._show_modes()
		_app._start_from_menu(Duel.ID) # Use the real staged route instead of jumping to the duel.
		for i in range(240):
			if _app._page == "picker":
				break
			await RenderingServer.frame_post_draw
		if not _require(_app._page == "picker" and _app.find_child("DianjiangPicker", true, false) != null
				and _app.find_child("PickerBackdrop", true, false) == null and _view().is_empty()
				and _app._entry_art.has(App.ORIGINAL_PC_TABLE), "duel picker retains the staged source table resource until confirmation"):
			return false
	else:
		_app._select_mode(Duel.ID)
	_app._start_dianjiang("guanyu", "caocao", false)
	if _combined and not _require(_app._table.get_script().resource_path == App.ORIGINAL_PC_TABLE
			and _app._entry_art.is_empty(), "duel confirmation consumes staged resources and mounts the source table"):
		return false
	_session.set_fast(true)
	var deadline := Time.get_ticks_msec() + 9000
	while _view().winner.is_empty() and Time.get_ticks_msec() < deadline:
		var v := _view()
		if not v.decision.is_empty():
			var option := AI.pick(v)
			if not _require(not option.is_empty() and _session.local_choice(v.decision.request_id,
					v.decision.revision, option.id), "duel's own legal decision"):
				return false
		await process_frame
	var won: bool = _view().get("winner") == "fan"
	var record: Dictionary
	if FileAccess.file_exists(path):
		record = JSON.parse_string(FileAccess.get_file_as_string(path))
	var verdict := Replay.validate_replay(record, false)
	var panel := _panel()
	if not _require(verdict.ok and _view().winner in ["lord", "fan"] and _view().players[0].role == "fan"
			and panel.visible and panel._solo != null and not panel._panel.visible and panel._rows.get_child_count() == 0
			and panel._outcome == ("victory" if won else "fail")
			and panel._detail.text.contains("点将单挑") and panel._detail.text.contains("后手获胜" if won else "先手获胜")
			and FileAccess.get_sha256(identity_path) == identity_bytes and Replay.mode_id(record) == Duel.ID,
			"real point-duel reaches its own win/lose variant and writes only the duel recording"):
		return false
	if _combined:
		var seat := _app._table.get_node("Seat_0") as Control
		var inspect := _app._table.get_node("Seat_1/PanelArt/FrameOrigin/Role") as Sprite2D
		if not _require(seat.get_node("DuelOrder").text == "后手" and not inspect.visible
				and not _app._table.get_node("Seat_2").visible and not _app._table.get_node("Seat_3").visible,
				"both original panels keep duel order without substituting identity marks or empty seats"):
			return false
	if not await _art_ready(panel, false):
		return false
	var hash := FileAccess.get_sha256(path)
	if not await _click(panel.get_node("Actions/LastReplayResult")):
		return false
	for i in range(record.commands.size()):
		_session.step_playback()
		if i % 16 == 15:
			await process_frame
	panel = _panel()
	if not _require(_view().get("replay") and _view().replay_index == record.commands.size()
			and panel.visible and panel._detail.text.begins_with("后手获胜" if won else "先手获胜")
			and panel._solo == null and panel._rows.get_child_count() == 3
			and panel._restart_button.disabled and not panel._replay_button.visible
			and root.gui_get_focus_owner() == panel.get_node("Actions/FinishedLeave"),
			"mode-correct duel replay disables unsupported restart and focuses the remaining action"):
		return false
	_records["duel"] = {"winner": verdict.winner, "commands": record.commands.size(),
		"fingerprint": verdict.hash, "record_file_sha256": hash, "seed": record.seed}
	if not await _art_ready(panel, false) or not await _capture("09-duel-fast-replay.png"):
		return false
	if not await _click(panel.get_node("Actions/FinishedLeave")):
		return false
	return _require(_app._page == "picker" and _view().is_empty()
		and FileAccess.get_sha256(path) == hash and FileAccess.get_sha256(identity_path) == identity_bytes,
		"leaving duel replay preserves both independent records and returns to the duel picker")


func _check_terminal(outcome: String, replay: bool) -> bool:
	var expected: Dictionary = STAMP[outcome]
	var v := _view()
	var panel := _panel()
	return _require(not v.is_empty() and v.winner == expected.winner and v.players[0].role == expected.role
		and bool(v.replay) == replay and panel.visible and panel._outcome == outcome
		and panel._title.text == expected.title and panel._rows.get_child_count() == v.players.size() + 1
		and panel._rows.get_child(1).find_children("*", "TextureRect", true, false).size() == 1
		and panel._detail.text.contains("录像") == replay and not _app._table.original_pc_menu.is_open,
		"read-only DTO, own result, local table rows and distinct playback status: " + outcome)


func _check_modal(panel: ResultPanel) -> bool:
	var corner: Button = _app._table.original_pc_menu.corner
	var recorded: Dictionary = _view().duplicate(true)
	await _pointer(corner.get_global_rect().get_center())
	if not _require(not _app._table.original_pc_menu.is_open and _view() == recorded
			and root.gui_get_focus_owner() == panel._restart_button, "click cannot leak to board; result has focus"):
		return false
	var chain: Array[Control] = [panel._replay_button, panel.get_node("Actions/FinishedLeave")]
	if panel._roster.get_v_scroll_bar().visible:
		chain.append(panel._roster)
	chain.append(panel._restart_button)
	for node in chain:
		_key(KEY_TAB)
		if not _require(root.gui_get_focus_owner() == node, "Tab stays in result: expected %s, actual %s"
				% [node.name, root.gui_get_focus_owner()]):
			return false
	return true


func _layout_checks(panel: ResultPanel) -> bool:
	for sample in [["4:3", Vector2i(1024, 768)], ["21:9", Vector2i(1680, 720)],
			["32:9", Vector2i(1920, 540)]]:
		Prefs.live().choose_aspect(sample[0])
		root.size = sample[1]
		await _settle()
		var canvas := panel.get_global_rect().grow(0.1)
		var frame := panel._panel.get_global_rect()
		var measured: Array[Array] = []
		var y := -1.0
		var rows := 0
		for b: Button in panel._actions.get_children():
			var rect := b.get_global_rect()
			var hit_size := rect.size * root.get_stretch_transform().get_scale().abs()
			if not _require(canvas.encloses(rect) and not rect.intersects(frame) and hit_size.y >= 43.99
					and hit_size.x >= 43.99, "%s: action fits, no panel overlap, >=44px" % sample[0]):
				print("layout debug: canvas=%s panel=%s button=%s hit=%s" % [canvas, frame, rect, hit_size])
				return false
			if not is_equal_approx(y, rect.position.y):
				rows += 1
				y = rect.position.y
			measured.append([rect.position.x, rect.position.y, hit_size.x, hit_size.y])
		if not _require(root.size == sample[1] and canvas.encloses(frame),
				"result remains inside fitted landscape display " + String(sample[0])):
			return false
		_geometry.append({"aspect": sample[0], "window_px": [root.size.x, root.size.y], "rows": rows, "actions": measured})
		if sample[0] == "21:9" and not await _capture("05-result-21x9.png"):
			return false
	Prefs.live().choose_aspect("auto")
	root.size = BASE
	await _settle()
	return true


func _art_ready(panel: ResultPanel, playing: bool) -> bool:
	var end := Time.get_ticks_msec() + 2000
	while panel._animation == null and Time.get_ticks_msec() < end:
		await process_frame
	return _require(panel._animation != null and panel._animation.get_animation(&"result").length == 1.5
		and panel._animation.is_playing() == playing, "native visual clip available at the selected motion setting: " + panel._outcome)


func _audio_matches(outcome: String) -> bool:
	var expected: String = STAMP[outcome].cue
	await create_timer(0.20).timeout
	var peak := 0.0
	for stereo: Vector2 in _capture_fx.get_buffer(_capture_fx.get_frames_available()):
		peak = maxf(peak, maxf(absf(stereo.x), absf(stereo.y)))
	_records[outcome]["observed_effects_pcm_peak"] = peak
	return _require(_impact.playing and _impact.stream != null and _impact.stream.resource_path.get_file() == expected
		and peak > 0.0005, "actual %s stream with nonzero PCM on effects bus (%f)" % [expected, peak])


func _collect(events: Array[Dictionary], view: Dictionary) -> void:
	for event: Dictionary in events:
		if event.kind == "match_end":
			_events.append({"winner": view.winner, "seed": view.seed, "replay": view.replay})


func _panel() -> ResultPanel:
	return _app._table.get_node("Result") as ResultPanel


func _view() -> Dictionary:
	return _session.current_view()


func _click(button: Button) -> bool:
	if not _require(button != null and button.is_visible_in_tree() and not button.disabled, "visible, enabled GUI button"):
		return false
	await _pointer(button.get_global_rect().get_center())
	return true


func _pointer(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event, true)
	await _settle()


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _capture(name: String) -> bool:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var panel := _panel()
	var frame := panel._panel.get_global_rect()
	if not _require(panel.get_global_rect().grow(0.1).encloses(frame)
			and frame.end.y <= panel._actions.get_global_rect().position.y,
			"settled panel does not grow into the action area: " + name):
		return false
	if not _require(image.get_size() == root.size and image.save_png(_out.path_join(name)) == OK,
			"read same-size Windows framebuffer " + name):
		return false
	_captures.append(name)
	return true


func _settle() -> void:
	await process_frame
	await process_frame


func _require(ok: bool, detail: String) -> bool:
	_checks += 1
	if not ok:
		push_error("ORIGINAL_PC_RESULT FAIL [%d]: %s" % [_checks, detail])
		quit(1)
	return ok
