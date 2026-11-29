extends SceneTree
## One shuffled Windows match: native recast, select two seats, then trigger one fire propagation.

const Scene := preload("res://presentation/original_pc/table/chain_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const C := preload("res://content/identity_catalog.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const WIDE := Vector2i(1334, 750)
const PHONE := Vector2i(540, 560)
const SEED := 7098

var _app: App
var _session: Session
var _table: Control
var _out := ""
var _checks := 0
var _frames: Array[String] = []
var _storage_errors: Array[String] = []
var _portrait_pixels := {}
var _playback_steps := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=7098" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"Windows display, isolated settings and a fresh output"):
		return
	root.size = WIDE
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	var prior := ["replay_path", "pc_identity_replay_path", "harvest_replay_path", "taoyuan_replay_path",
		"delayed_replay_path", "supply_replay_path", "lightning_replay_path", "snatch_replay_path", "collateral_replay_path", "fire_attack_replay_path", "duel_replay_path"]
	for key in prior:
		_session.set(key, _out.path_join(key + "-not-touched.json"))
	_session.chain_replay_path = _out.path_join("identity-v12-live.json")
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_storage_errors.append)
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 80)
	Prefs.live().choose_identity_opening_redraw("disabled")
	if not await _enter() or not await _recast_then_link() or not await _fan_out_fire():
		return
	if not await _record_and_replay():
		return
	if not _ok(_storage_errors.is_empty() and prior.all(func(key: String) -> bool:
		return not FileAccess.file_exists(_session.get(key))), "no storage error or older replay written"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	var deadline := Time.get_ticks_msec() + 3000
	while Loads.live().is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _settle()
	var file := FileAccess.open(_out.path_join("chain-live.json"), FileAccess.WRITE)
	if not _ok(file != null and not Loads.live().is_processing(), "write actual Windows receipt"):
		return
	file.store_string(JSON.stringify({"status": "PASS", "seed": SEED, "assertions": _checks,
		"screens": _frames, "portrait_pixels": _portrait_pixels, "replay_commands": _playback_steps,
		"engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method()}, "  ", true, true) + "\n")
	file.close()
	print("ORIGINAL_PC_CHAIN_LIVE PASS: %d assertions, %d frames" % [_checks, _frames.size()])
	quit()


func _enter() -> bool:
	for key in ["OfflineMode", "identity", "ModeStart"]:
		if not await _tap(key):
			return false
	var deadline := Time.get_ticks_msec() + 5000
	while _app._page != "picker" and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _ok(_app._page == "picker", "lobby to normal free picker"):
		return false
	for key in ["FreeChoose", "Hero_zhangfei"]:
		if not await _tap(key):
			return false
	_table = _app._table
	return _ok(_view().seed == SEED and _view().pc_identity_ruleset == C.PC_CHAIN_RULESET
		and _view().active == 0 and _view().players[0].hero == "zhangfei", "v12 shuffled deck with Zhang Fei as lord")


func _recast_then_link() -> bool:
	var revision := int(_view().revision)
	if not await _tap("Hand_104"):
		return false
	var recast := _button("RecastAction")
	if not _ok(recast != null and recast._word == &"game_btn_txt_recast"
			and _button("ConfirmAction").disabled and not _button("Seat_0").disabled,
			"the physical Chain has a separate original recast button; confirm needs a target"):
		return false
	if not await _tap("RecastAction"):
		return false
	var recast_event := _events("discard")
	if not _ok(_view().revision == revision + 1 and _view().hand.size() == 6
			and recast_event.size() == 1 and recast_event[0].shown.id == 104
			and recast_event[0].reason == "recast" and _events("use").is_empty(),
			"recast commits one command and draws a replacement, without a trick announcement"):
		return false
	Prefs.live().choose_aspect("9:20")
	root.size = PHONE
	await _settle()
	if not await _tap("Hand_99", true) or not await _tap("Seat_2", true):
		return false
	if not _ok(_table._target == 2 and not _button("ConfirmAction").disabled and _button("RecastAction") != null,
			"one seat is legal; recast remains explicitly separate"):
		return false
	if not await _tap("Seat_0", true):
		return false
	if not _ok(_table._target == 2 and _table._second_target == 0 and _button("Seat_1").disabled
			and _button("Seat_3").disabled and not _button("Seat_2").disabled and not _button("Seat_0").disabled,
			"two chosen seats stay toggleable and a third cannot be added"):
		return false
	# Deselect the first click, then put it back in the opposite order.
	if not await _tap("Seat_2", true) or not await _tap("Seat_2", true):
		return false
	var confirm := _pixels(_button("ConfirmAction"))
	var reforge := _pixels(_button("RecastAction"))
	var hand := _pixels(_table._scroll)
	var line := _pixels(_table._prompt)
	if not _ok(confirm.size.y >= 43.5 and reforge.size.y >= 43.5 and not confirm.intersects(reforge)
			and not confirm.intersects(hand) and not reforge.intersects(hand)
			and not confirm.intersects(line) and not reforge.intersects(line),
			"9:20 hit regions do not overlap: %s / %s" % [confirm, reforge]):
		return false
	_portrait_pixels = {"confirm": [confirm.size.x, confirm.size.y], "recast": [reforge.size.x, reforge.size.y]}
	if not await _capture("01-portrait-two-targets.png") or not await _tap("ConfirmAction", true):
		return false
	var v := _view()
	var used := _events("use")
	var voice := _app.find_child("CardFx", true, false) as AudioStreamPlayer
	if not _ok(used.size() == 1 and used[0].card == "tiesuo" and used[0].targets == [0, 2]
			and v.players[0].linked and v.players[2].linked and not v.players[1].linked and not v.players[3].linked
			and voice.playing and voice.stream.resource_path.ends_with("/chain/card_85_1.mp3"),
			"two public link poses and one authentic original card voice"):
		return false
	Prefs.live().choose_aspect("auto")
	root.size = WIDE
	await _settle()
	await create_timer(0.15).timeout
	return _ok(_button("Seat_0")._chain_clip.is_visible_in_tree() and _button("Seat_2")._chain_clip.is_visible_in_tree(),
		"portrait resize retains the two board overlays without rotating the portraits") and await _capture("02-linked-portraits.png")


func _fan_out_fire() -> bool:
	for key in ["Hand_96", "Seat_2", "ConfirmAction"]:
		if not await _tap(key):
			return false
	var sim = _session._kernel
	var remote: Dictionary = sim.view_for(2).decision
	if not _ok(remote.get("kind") == "fire_show", "the live target must show a physical card"):
		return false
	var revealed: Dictionary = {}
	for option: Dictionary in remote.options:
		if option.card == 18:
			revealed = option
			break
	if not _ok(not revealed.is_empty() and sim.submit(2, remote.request_id, remote.revision, revealed.id).ok,
			"only this remote decision is fixed, using the natural shuffled hand"):
		return false
	_session._publish()
	if not await _tap("Hand_14") or not await _tap("ConfirmAction"):
		return false
	var v := _view()
	var damage := _events("damage")
	var impact := _app.find_child("HitFx", true, false) as AudioStreamPlayer
	if not _ok(damage.size() == 2 and damage[0].actor == 0 and damage[0].target == 2
			and damage[1].actor == 0 and damage[1].target == 0 and damage[1].chain_from == 2
			and damage[0].amount == 1 and damage[1].amount == 1 and damage[1].nature == "fire"
			and v.players[0].hp == 3 and v.players[2].hp == 3 and not v.players[0].linked and not v.players[2].linked
			and _table._fire_nodes.has(0) and _table._fire_nodes.has(2)
			and _table._fire_nodes[0].visible and _table._fire_nodes[2].visible
			and impact.playing and impact.stream.resource_path.ends_with("/fire_attack/raw_hit_huo.mp3"),
			"fire reaches the two chained seats with the same source and original animation/audio"):
		return false
	return await _capture("03-fire-propagation.png")


func _record_and_replay() -> bool:
	var sim = _session._kernel
	var proof_step: int = sim.replay_record().commands.size()
	for i in 2500:
		if sim.finished():
			break
		var seat: int = sim.waiting_seat()
		var v: Dictionary = sim.view_for(seat)
		var pick := Ai.pick(v)
		if pick.is_empty() or not sim.submit(seat, v.decision.request_id, v.revision, pick.id).ok:
			return _ok(false, "ordinary AI stops before settlement at %d" % i)
	if not _ok(sim.finished() and sim.audit_zones().is_empty(), "the same shuffled match reaches settlement"):
		return false
	_session._publish()
	var disk := FileAccess.get_file_as_string(_session.chain_replay_path)
	var record: Dictionary = JSON.parse_string(disk) if not disk.is_empty() else {}
	if not _ok(Replay.validate_replay(record, false).ok and record.ruleset == C.PC_CHAIN_RULESET,
			"on-disk v12 command replay"):
		return false
	_playback_steps = record.commands.size()
	_app._open_replay()
	_table = _app._table
	for i in proof_step:
		if not await _tap("ReplayStep"):
			return false
		if i == 1 and not _ok(_view().players[0].linked and _view().players[2].linked
				and _button("Seat_0")._chain_clip.is_visible_in_tree(), "paused replay renders the same persistent link pose"):
			return false
	var v := _view()
	return _ok(v.replay and not v.playing and int(v.replay_index) == proof_step and v.decision.is_empty()
		and _events("damage").size() == 2 and _table._fire_nodes.is_empty()
		and not v.players[0].linked and not v.players[2].linked and v.players[0].hp == 3
		and FileAccess.get_file_as_string(_session.chain_replay_path) == disk,
		"paused replay restores the board without replaying in-flight visual effects or writing anything")


func _view() -> Dictionary:
	return _session.current_view()


func _events(kind: String) -> Array:
	return _view().events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _button(key: String) -> BaseButton:
	return _app.find_child(key, true, false) as BaseButton


func _pixels(c: Control) -> Rect2:
	return root.get_stretch_transform() * (c.get_global_transform() * Rect2(Vector2.ZERO, c.size))


func _tap(key: String, touch := false) -> bool:
	await _settle()
	var button := _button(key)
	if not _ok(button != null and not button.disabled and button.is_visible_in_tree(), "live widget " + key):
		return false
	var hit := button.get_global_rect()
	var parent := button.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			parent.ensure_control_visible(button)
			await _settle()
			hit = button.get_global_rect().intersection(parent.get_global_rect())
			break
		parent = parent.get_parent()
	for pressed in [true, false]:
		if touch:
			var event := InputEventScreenTouch.new()
			event.window_id = root.get_window_id()
			event.position = root.get_stretch_transform() * hit.get_center()
			event.pressed = pressed
			Input.parse_input_event(event)
			Input.flush_buffered_events()
			await process_frame
		else:
			var event := InputEventMouseButton.new()
			event.position = hit.get_center()
			event.global_position = event.position
			event.button_index = MOUSE_BUTTON_LEFT
			event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
			event.pressed = pressed
			root.push_input(event, true)
	await _settle()
	return true


func _settle() -> void:
	for i in 4:
		await process_frame


func _capture(name_at: String) -> bool:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if not _ok(frame.get_size() == root.size and frame.save_png(_out.path_join(name_at)) == OK, "capture " + name_at):
		return false
	_frames.append(name_at)
	return true


func _ok(value: bool, message: String) -> bool:
	_checks += 1
	if not value:
		push_error("CHAIN LIVE FAIL [%d] %s" % [_checks, message])
		quit(1)
	return value
