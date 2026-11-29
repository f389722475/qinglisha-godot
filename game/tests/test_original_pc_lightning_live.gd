extends SceneTree
## One physical-deck Windows path: self → safe judgment and transfer → source-less hit.

const Scene := preload("res://presentation/original_pc/table/lightning_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const C := preload("res://content/identity_catalog.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const WIDE := Vector2i(1334, 750)
const PHONE := Vector2i(540, 420)
const SEED := 6570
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
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=6570" in args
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
	_session.supply_replay_path = _out.path_join("v7-not-touched.json")
	_session.lightning_replay_path = _out.path_join("identity-v8-live.json")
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
			and not FileAccess.file_exists(_session.taoyuan_replay_path) and not FileAccess.file_exists(_session.delayed_replay_path)
			and not FileAccess.file_exists(_session.supply_replay_path), "no error or existing-version save target touched"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	var deadline := Time.get_ticks_msec() + 3000
	while Loads.live().is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _settle()
	var file := FileAccess.open(_out.path_join("lightning-live.json"), FileAccess.WRITE)
	if not _ok(file != null and not Loads.live().is_processing(), "write receipt after stop"):
		return
	file.store_string(JSON.stringify({"status":"PASS", "assertions":_checks, "seed":SEED, "screens":_screens,
		"portrait_pixels":_portrait_px, "replay_commands":_replay_commands,
		"engine":Engine.get_version_info().string, "renderer":RenderingServer.get_current_rendering_method()}, "  ", true, true)+"\n")
	file.close()
	print("ORIGINAL_PC_LIGHTNING_LIVE PASS: %d assertions, %d frames" % [_checks,_screens.size()])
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
	return _ok(_view().seed == SEED and _view().pc_identity_ruleset == C.PC_LIGHTNING_RULESET
		and not ResourceLoader.has_cached("res://assets/local/original_pc/lightning/seal_strip.png")
		and _view().players[0].judgment.is_empty(), "v8 real deal, marker lazy-loaded")


func _place() -> bool:
	if not await _tap("Hand_87"):
		return false
	var hand := _app.find_child("Hand_87", true, false) as BaseButton
	if not _ok(hand != null and hand._type == "shandian" and hand._caption == "♠A 闪电"
			and not ResourceLoader.has_cached("res://assets/local/original_pc/lightning/lightning_hit.tscn"),
			"stock face and lazy hit effect before setting Lightning"):
		return false
	# The original sends exactly one self-seat target. No portrait pick required.
	if not await _tap("ConfirmAction"):
		return false
	var v := _view()
	var seal: BaseButton = _table._judgment_marks.get(0,{}).get("shandian")
	var cue := _app.find_child("CardFx",true,false) as AudioStreamPlayer
	if not _ok(v.players[0].judgment[0].card.id == 87 and v.decision.kind == "play"
		and seal != null and seal.visible and seal._art.is_playing() and seal._art.sprite_frames.get_frame_count(&"shandian") == 51
		and seal._flakes == null and cue.stream.resource_path.ends_with("/lightning/card_11_1.mp3")
		and _table._delay_panel == null and _app.find_child("LightningFx",true,false) == null,
		"place original moving seat mark and play card 11 voice, no premature thunder or judgment"):
		return false
	return await _capture("01-lightning-hung.png")


func _pending() -> bool:
	for key in ["Action_end", "Hand_60", "ConfirmAction"]:
		if not await _tap(key):
			return false
	if not await _advance_peers():
		return false
	var v := _view()
	var panel: Control = _table._delay_panel
	if not _ok(v.decision.kind == "counter" and v.decision.effect == "shandian" and v.decision.target == 0
			and v.delayed_judgment.frame == v.decision.judgment_frame and _results(v).is_empty()
			and panel.visible and not panel._judged.visible and _app.find_child("SkipCurrentWuxie",true,false) == null,
			"real counter choice exists only on the next judgment, with no face and no group ignore"):
		return false
	return await _capture("02-own-pending.png")


func _resolve() -> bool:
	if not await _tap("Action_pass"):
		return false
	var v := _view()
	var rows := _results(v)
	var panel: Control = _table._delay_panel
	if not _ok(rows.size() == 1 and rows[0].shown.id == 14 and not rows[0].effective and rows[0].next_seat == 1
			and v.players[0].judgment.is_empty() and v.players[1].judgment[0].card.id == 87
			and _table._judgment_marks[1].shandian.visible and not _table._judgment_marks[0].shandian.visible
			and panel._outcome == "transfer" and "传给赵云" in panel._full_line
			and _table._lightning_nodes.is_empty() and _app.find_child("LightningFx",true,false) == null,
			"♣8 flips, moves the same mark to Zhao Yun and emits no thunder"):
		return false
	if not await _capture("03-transfer.png"):
		return false
	for key in ["Action_end", "Hand_58", "ConfirmAction", "Hand_15", "ConfirmAction"]:
		if not await _tap(key):
			return false
	v = _view()
	if not _ok(v.decision.get("effect") == "shandian" and v.decision.target == 1
			and v.delayed_judgment.card.id == 87 and not panel._judged.visible, "receiving seat gets its own hidden choice"):
		return false
	Prefs.live().choose_aspect("9:20")
	root.size = PHONE
	await _settle()
	var pass_button := _app.find_child("Action_pass", true, false) as BaseButton
	if not _ok(pass_button != null and _view().revision == v.revision, "resize leaves response pending"):
		return false
	var hit := _px(pass_button)
	if not _ok(hit.size.y >= 43.5 and not hit.intersects(_px(panel)) and not hit.intersects(_px(_table._scroll)),
			"9:20 pass target stays 44px clear of the judgment and hand"):
		return false
	_portrait_px["Action_pass"] = [hit.size.x,hit.size.y]
	if not await _tap("Action_pass",true):
		return false
	v = _view()
	rows = _results(v)
	var damage: Array = v.events.filter(func(e: Dictionary) -> bool: return e.kind == "damage" and e.get("card") == "shandian")
	var thunder := _app.find_child("LightningFx",true,false) as AudioStreamPlayer
	var fx: Node2D = _table._lightning_nodes.get(1)
	if not _ok(rows.size() == 2 and rows[1].shown.id == 75 and rows[1].effective
			and v.players[1].hp == 1 and v.players[1].judgment.is_empty() and not _table._judgment_marks[1].shandian.visible
			and damage.size() == 1 and damage[0].actor == -1 and damage[0].amount == 3 and damage[0].nature == "thunder"
			and _table._event_text(damage[0]).contains("无来源的雷电伤害")
			and fx != null and fx.visible and fx._player.is_playing() and panel._outcome == "hit" and panel._judged.visible
			and thunder != null and thunder.playing and thunder.stream.resource_path.ends_with("/lightning/lightning.mp3")
			and not v.has("delayed_judgment") and _session._kernel.audit_zones().is_empty(),
			"touch flips ♠7 for one 3-point source-less hit, on the actual victim with original thunder"):
		return false
	if not await _capture("04-portrait-hit.png"):
		return false
	Prefs.live().choose_aspect("auto")
	root.size = WIDE
	await _settle()
	# Scrub the actual live-created source node to a fully visible second-layer
	# pose, before taking the wide evidence frame. The rules are untouched.
	fx.show_frame(26)
	var mirrored := fx.get_node("Flash1") as Sprite2D
	var first := fx.get_node("Flash0") as Sprite2D
	var pose := mirrored.texture as AtlasTexture
	if not _ok(not first.visible and mirrored.visible and mirrored.scale.x < 0.0 and pose.region.size == Vector2(220,220)
			and not pose.region.is_equal_approx((first.texture as AtlasTexture).region)
			and fx.position.is_equal_approx(_table._seat_origins()[1]), "animated track swaps to the mirrored source layer at the resized seat"):
		return false
	return await _capture("05-wide-hit-source-tick26.png")


func _advance_peers() -> bool:
	# Isolated presentation harness: regular commands on physical deck, other
	# three seats end play and discard by the ordinary legal AI projection.
	for i in 32:
		var sim: RefCounted = _session._kernel
		var seat: int = sim.waiting_seat()
		if seat <= 0:
			return _ok(seat == 0, "returns to local decision")
		var v: Dictionary = sim.view_for(seat)
		var d: Dictionary = v.decision
		var op := Ai.pick(v)
		if d.kind == "play" or d.kind == "counter":
			var action := "end" if d.kind == "play" else "pass"
			op = {}
			for choice: Dictionary in d.options:
				if choice.action == action:
					op = choice
					break
		if not _ok(not op.is_empty() and sim.submit(seat,d.request_id,v.revision,op.id).ok, "peer submits real legal command"):
			return false
		_session._publish()
		await _settle()
	return _ok(false, "peer loop exceeded legal fixture")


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
	if not _ok(sim.finished() and sim.audit_zones().is_empty(), "shuffled match reaches settlement"):
		return false
	_session._publish()
	var recording := FileAccess.get_file_as_string(_session.lightning_replay_path)
	var record: Dictionary = JSON.parse_string(recording) if not recording.is_empty() else {}
	if not _ok(Replay.validate_replay(record,false).ok and record.ruleset == C.PC_LIGHTNING_RULESET,
			"on-disk v8 record re-evaluates deterministically"):
		return false
	_replay_commands = record.commands.size()
	_app._open_replay()
	_table = _app._table
	for i in 12:
		_session.step_playback()
	await _settle()
	var v := _view()
	if not _ok(v.replay_index == 12 and v.replay and not v.playing and v.decision.is_empty()
			and v.delayed_judgment.card.type == "shandian" and not _table._delay_panel._judged.visible
			and not _table._judgment_marks[0].shandian._art.is_playing(), "paused replay keeps the pending slot hidden and seal static"):
		return false
	if not await _tap("ReplayStep"):
		return false
	if not _ok(_table._delay_panel._outcome == "transfer" and _table._judgment_marks[1].shandian.visible,
			"paused replay reconstructs the transfer state"):
		return false
	for i in 4:
		_session.step_playback()
	await _settle()
	var thunder := _app.find_child("LightningFx",true,false) as AudioStreamPlayer
	return _ok(_view().replay_index == 17 and _results(_view()).size() == 2 and _view().players[1].hp == 1
		and _table._delay_panel._outcome == "hit" and _table._lightning_nodes.is_empty()
		and thunder != null and not thunder.playing
		and FileAccess.get_file_as_string(_session.lightning_replay_path) == recording,
		"paused replay reconstructs the hit without replaying strike motion or thunder audio")


func _results(v: Dictionary) -> Array:
	return v.events.filter(func(e: Dictionary) -> bool: return e.kind == "judge" and e.get("effect") == "shandian")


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
		push_error("LIGHTNING LIVE FAIL [%d] %s" % [_checks,what])
		quit(1)
	return value
