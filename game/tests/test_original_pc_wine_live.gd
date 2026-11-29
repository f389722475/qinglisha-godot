extends SceneTree
## A natural Windows match (393): touch Wine on a wide screen, let a boosted
## Thunder Sha hit and propagate, then use the remaining Wine to survive.

const Scene := preload("res://presentation/original_pc/table/wine_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const C := preload("res://content/identity_catalog.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const WIDE := Vector2i(1334, 750)
const WIDER := Vector2i(1600, 720)
const SEED := 393
const ME := 0
const VICTIM := 1
const WINE := 121
const RESCUE_WINE := 120
const THUNDER := 111
const CHAIN := 104

var _app: App
var _session: Session
var _table: Control
var _out := ""
var _checks := 0
var _frames: Array[String] = []
var _storage_errors: Array[String] = []
var _prefix := 0
var _steps := 0
var _red_delta := 0.0
var _wine_events: Array[Vector2i] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=393" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"Windows renderer, isolated settings and a fresh output"):
		return
	root.size = WIDE
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	var prior := ["replay_path", "pc_identity_replay_path", "harvest_replay_path", "taoyuan_replay_path",
		"delayed_replay_path", "supply_replay_path", "lightning_replay_path", "snatch_replay_path", "collateral_replay_path",
		"fire_attack_replay_path", "chain_replay_path", "elemental_sha_replay_path", "duel_replay_path"]
	for key in prior:
		_session.set(key, _out.path_join(key + "-not-touched.json"))
	_session.wine_replay_path = _out.path_join("identity-v14-live.json")
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_storage_errors.append)
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 80)
	Prefs.live().choose_identity_opening_redraw("disabled")
	if not await _enter() or not await _drink() or not await _hit() or not await _rescue():
		return
	if not await _record_and_replay():
		return
	if not _ok(_storage_errors.is_empty() and prior.all(func(key: String) -> bool:
		return not FileAccess.file_exists(_session.get(key))), "no storage error and no older replay written"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	var deadline := Time.get_ticks_msec() + 3000
	while Loads.live().is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _settle()
	var file := FileAccess.open(_out.path_join("wine-live.json"), FileAccess.WRITE)
	if not _ok(file != null and not Loads.live().is_processing(), "write Windows evidence"):
		return
	file.store_string(JSON.stringify({"status": "PASS", "seed": SEED, "assertions": _checks, "screens": _frames,
		"replay_commands": _steps, "rescue_command": _prefix, "mask_red_delta": _red_delta,
		"engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method()}, "  ", true, true) + "\n")
	file.close()
	print("ORIGINAL_PC_WINE_LIVE PASS: %d assertions, %d frames" % [_checks, _frames.size()])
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
	_table.source_wine_played.connect(func(seq: int, actor: int) -> void: _wine_events.append(Vector2i(seq, actor)))
	return _ok(_view().seed == SEED and _view().pc_identity_ruleset == C.PC_WINE_RULESET
		and _view().active == ME and _view().players[ME].hero == "zhangfei", "v14 natural deck, Zhang Fei as lord")


func _drink() -> bool:
	for key in ["Hand_%d" % CHAIN, "Seat_0", "Seat_1", "ConfirmAction"]:
		if not await _tap(key):
			return false
	while _remote_decision().get("kind") == "counter":
		if not _remote("pass"):
			return false
	if not _ok(_view().players[ME].linked and _view().players[VICTIM].linked, "real Chain links local and victim"):
		return false
	Prefs.live().choose_aspect("20:9")
	root.size = WIDER
	await _settle()
	# Compare the static overlay with motion off, after verifying live playback.
	var button := _button("Hand_%d" % WINE)
	if not _ok(button._layers[0].frame == &"card_normal_82" and button._layers[0].at == Vector2(36, 4)
			and button._layers[1].frame == &"card_texture_82" and str(button.accessibility_name).contains("酒"),
			"source Wine art and title offset in hand"):
		return false
	if not await _tap("Hand_%d" % WINE, true):
		return false
	var confirm := _pixels(_button("ConfirmAction"))
	if not _ok(confirm.size.y >= 43.5 and not confirm.intersects(_pixels(_table._scroll)), "reachable Wine confirmation in 20:9"):
		return false
	await RenderingServer.frame_post_draw
	var before := root.get_texture().get_image()
	if not await _tap("ConfirmAction", true):
		return false
	var voice := _app.find_child("CardFx", true, false) as AudioStreamPlayer
	var used := _public_tile(WINE)
	var seat: Control = _table._layout_seats[ME]
	if not _ok(_view().players[ME].hp == 4 and _view().players[ME].wine_ready
			and seat._wine_mask.visible and str(seat.accessibility_name).contains("已饮酒")
			and _button("Hand_%d" % RESCUE_WINE).disabled and _wine_events.size() == 1
			and _table._wine_nodes[ME].visible and _table._wine_nodes[ME].clip == &"wine"
			and voice.playing and voice.stream.resource_path.ends_with("wine/card_82_1.mp3")
			and used != null and used._layers[0].frame == &"card_normal_82",
			"real Wine use, public face, authored Anim_Jiu, stock audio, pending mask and no second active use"):
		return false
	Prefs.live().choose_motion("off")
	await _settle()
	if not _ok(seat._wine_mask.visible and not _table._wine_nodes[ME].visible,
			"static public mask survives turning off motion"):
		return false
	await RenderingServer.frame_post_draw
	var after := root.get_texture().get_image()
	var box := _pixels(seat)
	var y := int(box.position.y + box.size.y * 0.83)
	var red := 0.0
	for x in range(int(box.position.x + box.size.x * 0.30), int(box.position.x + box.size.x * 0.70)):
		var old := before.get_pixel(x, y)
		var new := after.get_pixel(x, y)
		red = maxf(red, (new.r - old.r) - maxf(new.g - old.g, new.b - old.b))
	_red_delta = red
	if not _ok(red > 0.10, "read back red overlay pixels (%s)" % red) or not await _capture("01-wine-mask-wide.png"):
		return false
	Prefs.live().choose_motion("full")
	Prefs.live().choose_aspect("auto")
	root.size = WIDE
	await _settle()
	return true


func _hit() -> bool:
	for key in ["Hand_%d" % THUNDER, "Seat_1", "ConfirmAction"]:
		if not await _tap(key):
			return false
	if _remote_decision().get("kind") == "dodge" and not _remote("pass"):
		return false
	var hits := _events("damage")
	var v := _view()
	var audio := _app.find_child("ChainThunderFx", true, false) as AudioStreamPlayer
	if not _ok(hits.size() == 2 and hits[0].target == VICTIM and hits[0].wine_boost == 1 and hits[0].nature == "thunder"
			and hits[0].amount == 2 and hits[1].target == ME and hits[1].chain_from == VICTIM and hits[1].amount == 2
			and v.players[ME].hp == 2 and v.players[VICTIM].hp == 2 and not v.players[ME].wine_ready
			and not v.players[ME].linked and not _table._layout_seats[ME]._wine_mask.visible
			and audio != null and audio.playing and audio.stream.resource_path.ends_with("chain/raw_hit_lei2.mp3"),
			"live two-point thunder and transfer; original strong hit audio"):
		return false
	var strike: Node2D = _table._wine_hits[VICTIM]
	if not _ok(strike.visible and strike._ray.visible and not _table._lightning_nodes.has(VICTIM)
			and _table._wine_hits.has(ME), "original two-point ray and no Lightning judgment"):
		return false
	var deadline := Time.get_ticks_msec() + 850
	while (not strike._number.visible or strike._number.modulate.a < 0.48) and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _ok(strike._number.visible and strike._number.modulate.a >= 0.48
			and _table._thunder_sha_nodes.has(VICTIM) and not strike._ray.visible
			and _table._layout_seats[VICTIM]._loss.has(2) and _table._layout_seats[VICTIM]._loss.has(3),
			"stock damage glyphs and two loss pips after contact"):
		return false
	return await _capture("02-wine-thunder-chain.png")


func _rescue() -> bool:
	if not await _tap("Action_end") or not await _tap("Hand_95") or not await _tap("ConfirmAction"):
		return false
	# All remaining inputs until the dying prompt are remote, drawn in this
	# shuffled match. No state injection and no AI reliance for the route.
	for row in [
		[1,"use",7,0], [1,"use",81,1], [2,"respond",74], [1,"recast",100],
		[1,"end"], [1,"discard",116], [1,"discard",19], [2,"use",57,2],
		[2,"use",0,0], [2,"end"], [3,"use",16,0],
	]:
		if not _ok(_session._kernel.waiting_seat() == row[0], "expected offer for remote seat %d" % row[0]):
			return false
		if not _remote(row[1], row[2] if row.size() >= 3 else -1, row[3] if row.size() == 4 else -1):
			return false
		await process_frame
	Prefs.live().choose_aspect("20:9")
	root.size = WIDER
	await _settle()
	var v := _view()
	if not _ok(v.decision.kind == "rescue" and v.decision.actor == ME and v.players[ME].hp == 0
			and _table._prompt.text.contains("酒") and not _button("Hand_%d" % RESCUE_WINE).disabled,
			"natural self-rescue prompt, reachable by touch in 20:9"):
		return false
	if not await _tap("Hand_%d" % RESCUE_WINE, true) or not await _capture("03-wine-rescue-wide.png"):
		return false
	if not _ok(_table._detail.text == "自救：回复 1 点体力", "contextual rescue guidance, not the active-use limit"):
		return false
	# Return to the baseline landscape size without losing selection.
	Prefs.live().choose_aspect("auto")
	root.size = WIDE
	await _settle()
	if not await _tap("ConfirmAction"):
		return false
	var heals := _events("heal").filter(func(item: Dictionary) -> bool: return item.get("card") == "jiu")
	var current := _view()
	var voice := _app.find_child("CardFx", true, false) as AudioStreamPlayer
	if not _ok(heals.size() == 1 and heals[0].amount == 1 and heals[0].target == ME
			and current.players[ME].hp == 1 and not current.players[ME].wine_ready
			and _wine_events.size() == 2 and _wine_events[-1].y == ME
			and voice.playing and voice.stream.resource_path.ends_with("wine/card_82_1.mp3")
			and (not _table._heal_nodes.has(ME) or not _table._heal_nodes[ME].visible)
			and _public_tile(RESCUE_WINE) != null,
			"Wine rescue: heals=%s hp=%s clips=%s cue=%s peach=%s tile=%s" % [
				heals, current.players[ME].hp, _wine_events, voice.stream.resource_path,
				_table._heal_nodes.has(ME) and _table._heal_nodes[ME].visible, _public_tile(RESCUE_WINE) != null]):
		return false
	return true


func _record_and_replay() -> bool:
	var sim = _session._kernel
	_prefix = sim.replay_record().commands.size()
	for i in 2000:
		if sim.finished():
			break
		var at: int = sim.waiting_seat()
		var view: Dictionary = sim.view_for(at)
		var pick := Ai.pick(view)
		if pick.is_empty() or not sim.submit(at, view.decision.request_id, view.revision, pick.id).ok:
			return _ok(false, "ordinary AI could not finish at %d" % i)
	if not _ok(sim.finished() and sim.audit_zones().is_empty(), "same shuffled game reaches settlement"):
		return false
	_session._publish()
	var disk := FileAccess.get_file_as_string(_session.wine_replay_path)
	var record: Dictionary = JSON.parse_string(disk) if not disk.is_empty() else {}
	if not _ok(Replay.validate_replay(record, false).ok and record.ruleset == C.PC_WINE_RULESET, "on-disk v14 replay valid"):
		return false
	_steps = record.commands.size()
	_app._open_replay()
	_table = _app._table
	if not _ok(_view().replay and not _view().playing, "open actual replay screen"):
		return false
	var saw_mask := false
	for i in _prefix:
		_session.step_playback()
		saw_mask = saw_mask or _view().players[ME].wine_ready
	await _settle()
	var v := _view()
	return _ok(saw_mask and int(v.replay_index) == _prefix and v.players[ME].hp == 1
		and not v.players[ME].wine_ready and not _table._layout_seats[ME]._wine_mask.visible
		and _public_tile(RESCUE_WINE) != null and _table._wine_nodes.is_empty() and _table._wine_hits.is_empty()
		and FileAccess.get_file_as_string(_session.wine_replay_path) == disk,
		"paused replay reproduces mask/rescue without launching stale animations or touching disk")


func _remote_decision() -> Dictionary:
	var sim = _session._kernel
	var at: int = sim.waiting_seat()
	return sim.view_for(at).decision if at > 0 else {}


func _remote(action: String, id := -1, target := -1) -> bool:
	var sim = _session._kernel
	var at: int = sim.waiting_seat()
	var d := _remote_decision()
	for op: Dictionary in d.get("options", []):
		if op.action == action and (id < 0 or op.card == id) and (target < 0 or op.target == target):
			if not _ok(sim.submit(at,d.request_id,d.revision,op.id).ok, "remote decision: " + op.id):
				return false
			_session._publish()
			return true
	return _ok(false, "missing %s:%d from %d in %s" % [action,id,at,d.get("kind")])


func _public_tile(id: int) -> Button:
	for row in _table._played._entries:
		if row.id == id:
			return row.tile
	return null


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
		push_error("WINE LIVE FAIL [%d] %s" % [_checks, message])
		quit(1)
	return value
