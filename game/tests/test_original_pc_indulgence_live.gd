extends SceneTree
## One physical-deck Windows path: placement → response → reveal → replay.

const Scene := preload("res://presentation/original_pc/table/indulgence_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const C := preload("res://content/identity_catalog.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const WIDE := Vector2i(1334, 750)
const PHONE := Vector2i(540, 420)
const SEED := 826
var _app: App
var _session: Session
var _table: Control
var _out := ""
var _checks := 0
var _screens: Array[String] = []
var _errors: Array[String] = []
var _portrait_px := {}
var _replay_commands := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=826" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"real Windows display, isolated settings, fresh capture and deterministic shuffled deck"):
		return
	root.size = WIDE
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.replay_path = _out.path_join("v1-not-touched.json")
	_session.pc_identity_replay_path = _out.path_join("v3-not-touched.json")
	_session.harvest_replay_path = _out.path_join("v4-not-touched.json")
	_session.taoyuan_replay_path = _out.path_join("v5-not-touched.json")
	_session.delayed_replay_path = _out.path_join("identity-v6-live.json")
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_errors.append)
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 80)
	Prefs.live().choose_identity_opening_redraw("disabled")
	if not await _enter() or not await _place() or not await _pending():
		return
	if not await _resolve() or not await _record_and_replay():
		return
	if not _ok(_errors.is_empty() and not FileAccess.file_exists(_session.replay_path)
			and not FileAccess.file_exists(_session.pc_identity_replay_path)
			and not FileAccess.file_exists(_session.harvest_replay_path)
			and not FileAccess.file_exists(_session.taoyuan_replay_path), "no error or existing-version save target touched"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	var deadline := Time.get_ticks_msec() + 3000
	while Loads.live().is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _settle()
	var file := FileAccess.open(_out.path_join("indulgence-live.json"), FileAccess.WRITE)
	if not _ok(file != null and not Loads.live().is_processing(), "write receipt after stop"):
		return
	file.store_string(JSON.stringify({"status":"PASS", "assertions":_checks, "seed":SEED, "screens":_screens,
		"portrait_pixels":_portrait_px, "replay_commands":_replay_commands,
		"engine":Engine.get_version_info().string, "renderer":RenderingServer.get_current_rendering_method()}, "  ", true, true)+"\n")
	file.close()
	print("ORIGINAL_PC_INDULGENCE_LIVE PASS: %d assertions, %d frames" % [_checks,_screens.size()])
	quit()


func _enter() -> bool:
	for key in ["OfflineMode", "identity", "ModeStart"]:
		if not await _tap(key):
			return false
	var deadline := Time.get_ticks_msec()+5000
	while _app._page != "picker" and Time.get_ticks_msec()<deadline:
		await process_frame
	if not _ok(_app._page == "picker", "reached regular free picker"):
		return false
	for key in ["FreeChoose", "Hero_zhangfei"]:
		if not await _tap(key):
			return false
	_table = _app._table
	return _ok(_view().seed == SEED and _view().pc_identity_ruleset == C.PC_DELAY_RULESET
		and not ResourceLoader.has_cached("res://assets/local/original_pc/indulgence/seal_strip.png")
		and _view().players[0].judgment.is_empty(), "v6 real deal, marker lazy-loaded")


func _place() -> bool:
	for key in ["Hand_82", "Seat_1", "ConfirmAction"]:
		if not await _tap(key):
			return false
	var view := _view()
	var seal: BaseButton = _table._judgment_marks.get(1, {}).get("lebu")
	var cue := _app.find_child("CardFx",true,false) as AudioStreamPlayer
	if not _ok(seal != null and seal.visible and seal._art.is_playing() and seal._art.sprite_frames.get_frame_count(&"lebu") == 26
		and _table._target_rays._targets == [1] and cue.stream.resource_path.ends_with("/indulgence/card_15_1.mp3")
		and view.decision.kind == "play" and not view.has("delayed_judgment") and _table._delay_panel == null
		and view.players[1].judgment[0].card.id == 82 and _table._played._entries.is_empty(),
		"local placement paints one native seal and target line; no duplicate central face or immediate Wuxie"):
		return false
	return await _capture("01-placement.png")


func _pending() -> bool:
	for key in ["Action_end", "Hand_14", "ConfirmAction"]:
		if not await _tap(key):
			return false
	var view := _view()
	var panel: Control = _table._delay_panel
	if not _ok(view.phase == "judge" and view.decision.get("judgment_frame",-1) == view.delayed_judgment.frame
			and panel != null and panel.visible and panel._outcome == "waiting" and not panel._judged.visible
			and _table._judge_panel == null and _app.find_child("SkipCurrentWuxie",true,false) == null,
			"delayed judgment is not Bagua or group ignore; hidden draw stays hidden"):
		return false
	if not await _capture("02-wide-pre-judge.png"):
		return false
	Prefs.live().choose_aspect("9:20")
	root.size = PHONE
	await _settle()
	if not _ok(_view().revision == view.revision and panel.visible and not panel._judged.visible
			and _view().decision.judgment_frame == view.decision.judgment_frame, "narrow resize preserves unchanged pre-reveal choice"):
		return false
	for key in ["ConfirmAction","Action_pass"]:
		var button := _app.find_child(key,true,false) as BaseButton
		var hit := _px(button)
		if not _ok(hit.size.y >= 43.5 and not hit.intersects(_px(panel))
				and not hit.intersects(_px(_table._scroll)), "portrait target ≥44px clear of judgment and hand"):
			return false
		_portrait_px[key] = [hit.size.x,hit.size.y]
	return await _capture("03-portrait-pre-judge.png")


func _resolve() -> bool:
	if not await _tap("Action_pass",true):
		return false
	var view := _view()
	var results := _results(view)
	var panel: Control = _table._delay_panel
	if not _ok(results.size() == 1 and results[0].shown.suit == "diamond"
			and results[0].effective and view.phase == "discard" and view.active == 1
			and view.players[1].judgment.is_empty() and not _table._judgment_marks[1].lebu.visible
			and panel._outcome == "skip" and panel._judged.visible and panel._check.visible
			and _table._judge_panel == null and _session._kernel.audit_zones().is_empty(),
			"touch passes; ♦10 is red but not a heart, so it skips play, not draw or discard"):
		return false
	await create_timer(0.26).timeout
	if not await _capture("04-portrait-result.png"):
		return false
	Prefs.live().choose_aspect("auto")
	root.size = WIDE
	await _settle()
	return await _capture("05-wide-result.png")


func _record_and_replay() -> bool:
	var sim: RefCounted = _session._kernel
	for i in 1600:
		if sim.finished():
			break
		var seat: int = sim.waiting_seat()
		var visible: Dictionary = sim.view_for(seat)
		var op := Ai.pick(visible)
		if op.is_empty() or not sim.submit(seat,visible.decision.request_id,visible.revision,op.id).ok:
			return _ok(false, "regular AI could not finish at step %d" % i)
	if not _ok(sim.finished() and sim.audit_zones().is_empty(), "actual full play reaches terminal state"):
		return false
	_session._publish()
	var recording_text := FileAccess.get_file_as_string(_session.delayed_replay_path)
	var record: Dictionary = JSON.parse_string(recording_text) if not recording_text.is_empty() else {}
	if not _ok(Replay.validate_replay(record,false).ok and record.ruleset == C.PC_DELAY_RULESET, "on-disk replay is genuine v6"):
		return false
	_replay_commands = record.commands.size()
	_app._open_replay()
	_table = _app._table
	for i in 3:
		if not await _tap("ReplayStep"):
			return false
	var view := _view()
	if not _ok(view.replay_index == 3 and view.replay and not view.playing and view.decision.is_empty()
			and view.has("delayed_judgment") and not _table._delay_panel._judged.visible
			and not _table._judgment_marks[1].lebu._art.is_playing(), "paused replay shows only the pending public state"):
		return false
	if not await _tap("ReplayStep"):
		return false
	return _ok(view.replay and _view().phase == "discard" and _results(_view()).size() == 1
		and _table._delay_panel._judged.visible and _table._delay_panel._effect == null
		and FileAccess.get_file_as_string(_session.delayed_replay_path) == recording_text,
		"paused replay advances deterministically, no rebroadcast motion or save rewrite")


func _results(view: Dictionary) -> Array:
	return view.events.filter(func(e: Dictionary) -> bool: return e.kind == "judge" and e.get("effect") == "lebu")


func _view() -> Dictionary:
	return _session.current_view()


func _px(c: Control) -> Rect2:
	return root.get_stretch_transform() * (c.get_global_transform() * Rect2(Vector2.ZERO,c.size))


func _tap(key: String, touch := false) -> bool:
	await _settle()
	var button := _app.find_child(key,true,false) as BaseButton
	if not _ok(button != null and not button.disabled and button.is_visible_in_tree(),"real widget "+key):
		return false
	var hit := button.get_global_rect()
	var ancestor: Node = button.get_parent()
	while ancestor != null:
		if ancestor is ScrollContainer:
			ancestor.ensure_control_visible(button)
			await _settle()
			hit = button.get_global_rect().intersection(ancestor.get_global_rect())
			break
		ancestor = ancestor.get_parent()
	if not _ok(hit.size.x >= 3.0 and hit.size.y >= 3.0, "visible hit "+key):
		return false
	for pressed in [true,false]:
		if touch:
			var event := InputEventScreenTouch.new()
			event.window_id = root.get_window_id()
			event.index = 0
			event.position = root.get_stretch_transform() * hit.get_center()
			event.pressed = pressed
			Input.parse_input_event(event)
			Input.flush_buffered_events()
			await process_frame
		else:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
			event.pressed = pressed
			event.position = hit.get_center()
			event.global_position = event.position
			root.push_input(event,true)
	await _settle()
	return true


func _settle() -> void:
	for i in 4:
		await process_frame


func _capture(label: String) -> bool:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if not _ok(frame.get_size() == root.size and frame.save_png(_out.path_join(label)) == OK, "save drawn frame "+label):
		return false
	_screens.append(label)
	return true


func _ok(value: bool, what: String) -> bool:
	_checks += 1
	if not value:
		push_error("INDULGENCE LIVE FAIL [%d] %s" % [_checks,what])
		quit(1)
	return value
