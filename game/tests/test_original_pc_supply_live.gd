extends SceneTree
## One physical-deck Windows path: two delays → two responses → one replay.

const Scene := preload("res://presentation/original_pc/table/supply_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const C := preload("res://content/identity_catalog.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const WIDE := Vector2i(1334, 750)
const PHONE := Vector2i(540, 420)
const SEED := 689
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
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=689" in args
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
	_session.delayed_replay_path = _out.path_join("v6-not-touched.json")
	_session.supply_replay_path = _out.path_join("identity-v7-live.json")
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
			and not FileAccess.file_exists(_session.taoyuan_replay_path) and not FileAccess.file_exists(_session.delayed_replay_path), "no error or existing-version save target touched"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	var deadline := Time.get_ticks_msec() + 3000
	while Loads.live().is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _settle()
	var file := FileAccess.open(_out.path_join("supply-live.json"), FileAccess.WRITE)
	if not _ok(file != null and not Loads.live().is_processing(), "write receipt after stop"):
		return
	file.store_string(JSON.stringify({"status":"PASS", "assertions":_checks, "seed":SEED, "screens":_screens,
		"portrait_pixels":_portrait_px, "replay_commands":_replay_commands,
		"engine":Engine.get_version_info().string, "renderer":RenderingServer.get_current_rendering_method()}, "  ", true, true)+"\n")
	file.close()
	print("ORIGINAL_PC_SUPPLY_LIVE PASS: %d assertions, %d frames" % [_checks,_screens.size()])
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
	return _ok(_view().seed == SEED and _view().pc_identity_ruleset == C.PC_SUPPLY_RULESET
		and not ResourceLoader.has_cached("res://assets/local/original_pc/supply/seal_strip.png")
		and _view().players[0].judgment.is_empty(), "v7 real deal, marker lazy-loaded")


func _place() -> bool:
	for key in ["Hand_82", "Seat_1", "ConfirmAction", "Hand_85"]:
		if not await _tap(key):
			return false
	var far := _app.find_child("Seat_2", true, false) as BaseButton
	if not _ok(far != null and far.disabled, "ordinary hero cannot target distance 2 for Supply"):
		return false
	for key in ["Seat_1", "ConfirmAction"]:
		if not await _tap(key):
			return false
	var view := _view()
	var marks: Dictionary = _table._judgment_marks.get(1, {})
	var le: BaseButton = marks.get("lebu")
	var grain: BaseButton = marks.get("bingliang")
	var cue := _app.find_child("CardFx",true,false) as AudioStreamPlayer
	var source_spacing := false
	if le != null and grain != null:
		var first := _px(le)
		var second := _px(grain)
		# JudgeArea.lua:105–116 advances by 40 for a 47-wide JudgeCard.
		# The original edges overlap, but both marker centers remain distinct.
		source_spacing = absf(second.position.x - first.position.x - first.size.x * 40.0 / 47.0) < 0.1 \
			and first.intersects(second) and not first.has_point(second.get_center()) \
			and not second.has_point(first.get_center())
	if not _ok(le != null and grain != null and le.visible and grain.visible and source_spacing
			and grain._art.is_playing() and grain._art.sprite_frames.get_frame_count(&"bingliang") == 31
			and view.players[1].judgment[0].card.id == 82 and view.players[1].judgment[1].card.id == 85
			and cue.stream.resource_path.ends_with("/supply/card_84_1.mp3")
			and _table._target_rays._targets == [1] and _table._played._entries.is_empty()
			and view.decision.kind == "play" and not view.has("delayed_judgment"),
			"one seat shows both independent seals, native Supply art, voice and line; no placement counter"):
		return false
	return await _capture("01-two-seals.png")


func _pending() -> bool:
	if not await _tap("Action_end"):
		return false
	var view := _view()
	var panel: Control = _table._delay_panel
	if not _ok(view.phase == "judge" and view.decision.effect == "bingliang"
			and view.decision.judgment_frame == view.delayed_judgment.frame and view.delayed_judgment.card.id == 85
			and panel != null and panel.visible and panel._outcome == "waiting" and not panel._judged.visible
			and _table._judge_panel == null and _app.find_child("SkipCurrentWuxie",true,false) == null,
			"end turn opens a Supply-only response; no Bagua panel, group ignore, or leaked face"):
		return false
	if not await _capture("02-wide-supply-pending.png"):
		return false
	Prefs.live().choose_aspect("9:20")
	root.size = PHONE
	await _settle()
	if not _ok(_view().revision == view.revision and panel.visible and not panel._judged.visible
			and _view().decision.judgment_frame == view.decision.judgment_frame, "resize preserves the live response"):
		return false
	for key in ["ConfirmAction","Action_pass"]:
		var button := _app.find_child(key,true,false) as BaseButton
		if not _ok(button != null, "portrait action exists " + key):
			return false
		var hit := _px(button)
		if not _ok(hit.size.y >= 43.5 and not hit.intersects(_px(panel))
				and not hit.intersects(_px(_table._scroll)), "portrait target ≥44px clear of judgment and hand"):
			return false
		_portrait_px[key] = [hit.size.x,hit.size.y]
	return true


func _resolve() -> bool:
	var first_frame: int = _view().decision.judgment_frame
	if not await _tap("Action_pass",true):
		return false
	var view := _view()
	var results := _results(view)
	var panel: Control = _table._delay_panel
	if not _ok(results.size() == 1 and results[0].effect == "bingliang"
			and results[0].shown.id == 34 and results[0].shown.suit == "diamond" and results[0].effective
			and view.decision.effect == "lebu" and view.decision.judgment_frame != first_frame
			and not _table._judgment_marks[1].bingliang.visible and _table._judgment_marks[1].lebu.visible
			and panel._card_face.type == "lebu" and not panel._judged.visible and panel._earlier_text == "粮：跳过摸牌",
			"first touch flips ♦2, removes only Supply and leaves an independent pending Indulgence"):
		return false
	if not await _capture("03-portrait-second-response.png") or not await _tap("Action_pass",true):
		return false
	view = _view()
	results = _results(view)
	var skips: Array = view.events.filter(func(evt: Dictionary) -> bool:
		return evt.kind == "phase_skipped" and evt.actor == 1).map(func(evt: Dictionary) -> String: return evt.phase)
	if not _ok(results.size() == 2 and results[1].effect == "lebu" and results[1].shown.id == 55
			and results[1].shown.suit == "club" and results[1].effective and skips == ["draw","play"]
			and view.active == 2 and view.players[1].hand_count == 4 and view.players[1].judgment.is_empty()
			and not _table._judgment_marks[1].lebu.visible and panel._outcome == "skip" and panel._judged._type == "zhuge"
			and panel._judged.visible and _session._kernel.audit_zones().is_empty(),
			"second touch flips ♣A; only Guan Yu skips both phases, no extra draw or stranded material"):
		return false
	Prefs.live().choose_aspect("auto")
	root.size = WIDE
	await create_timer(0.26).timeout
	await _settle()
	return await _capture("04-wide-both-results.png")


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
	if not _ok(sim.finished() and sim.audit_zones().is_empty(), "shuffled match reaches terminal state"):
		return false
	_session._publish()
	var recording_text := FileAccess.get_file_as_string(_session.supply_replay_path)
	var record: Dictionary = JSON.parse_string(recording_text) if not recording_text.is_empty() else {}
	if not _ok(Replay.validate_replay(record,false).ok and record.ruleset == C.PC_SUPPLY_RULESET, "on-disk replay is genuine v7"):
		return false
	_replay_commands = record.commands.size()
	_app._open_replay()
	_table = _app._table
	for i in 3:
		if not await _tap("ReplayStep"):
			return false
	var view := _view()
	if not _ok(view.replay_index == 3 and view.replay and not view.playing and view.decision.is_empty()
			and view.delayed_judgment.card.type == "bingliang" and not _table._delay_panel._judged.visible
			and not _table._judgment_marks[1].bingliang._art.is_playing(), "paused replay keeps Supply's face hidden and seal static"):
		return false
	if not await _tap("ReplayStep"):
		return false
	if not _ok(_view().delayed_judgment.card.type == "lebu" and not _table._delay_panel._judged.visible
			and _table._delay_panel._earlier_text == "粮：跳过摸牌", "replay advances to the distinct second frame"):
		return false
	if not await _tap("ReplayStep"):
		return false
	return _ok(_view().replay_index == 5 and _results(_view()).size() == 2 and _view().active == 2
		and _table._delay_panel._judged.visible and _table._delay_panel._effect == null
		and FileAccess.get_file_as_string(_session.supply_replay_path) == recording_text,
		"paused replay reconstructs both results without reapplying motion or rewriting its file")


func _results(view: Dictionary) -> Array:
	return view.events.filter(func(e: Dictionary) -> bool: return e.kind == "judge" and e.get("effect") in ["lebu","bingliang"])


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
		push_error("SUPPLY LIVE FAIL [%d] %s" % [_checks,what])
		quit(1)
	return value
