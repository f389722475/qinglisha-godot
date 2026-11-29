extends SceneTree
## Natural v15 match, with real scene input and isolated replay storage.

const Scene := preload("res://presentation/original_pc/table/military_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const C := preload("res://content/identity_catalog.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const WIDE := Vector2i(1334, 750)
const WIDER := Vector2i(1600, 720)
const SEED := 4733
const ME := 0
const VICTIM := 1
const PLAIN_SHA := 18
const OX := 160
const FAN := 148
const SUPPLY := 128 # Shan, only storable while in ordinary play.

var _app: App
var _session: Session
var _table: Control
var _out := ""
var _checks := 0
var _frames: Array[String] = []
var _storage_errors: Array[String] = []
var _prefix := 0
var _steps := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=4733" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"Windows renderer, isolated settings and a fresh output"):
		return
	root.size = WIDE
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	var prior := ["replay_path", "pc_identity_replay_path", "harvest_replay_path", "taoyuan_replay_path",
		"wine_replay_path", "delayed_replay_path", "supply_replay_path", "lightning_replay_path", "snatch_replay_path", "collateral_replay_path",
		"fire_attack_replay_path", "chain_replay_path", "elemental_sha_replay_path", "duel_replay_path"]
	for key in prior:
		_session.set(key, _out.path_join(key + "-not-touched.json"))
	_session.military_replay_path = _out.path_join("identity-v15-live.json")
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_storage_errors.append)
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 80)
	Prefs.live().choose_identity_opening_redraw("disabled")
	if not await _enter() or not await _equip_and_store() or not await _fan():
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
	var file := FileAccess.open(_out.path_join("military-live.json"), FileAccess.WRITE)
	if not _ok(file != null and not Loads.live().is_processing(), "write Windows evidence"):
		return
	file.store_string(JSON.stringify({"status": "PASS", "seed": SEED, "assertions": _checks, "screens": _frames,
		"replay_commands": _steps, "military_prefix": _prefix,
		"landscapes": ["1334x750", "1600x720"],
		"engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method()}, "  ", true, true) + "\n")
	file.close()
	print("ORIGINAL_PC_MILITARY_LIVE PASS: %d assertions, %d frames" % [_checks, _frames.size()])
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
	return _ok(_view().seed == SEED and _view().pc_identity_ruleset == C.PC_MILITARY_RULESET
		and _view().active == ME and _view().players[ME].hero == "zhangfei", "v15 natural deck, Zhang Fei as lord")


func _equip_and_store() -> bool:
	Prefs.live().choose_aspect("20:9")
	root.size = WIDER
	await _settle()
	var fan := _button("Hand_%d" % FAN)
	var ox := _button("Hand_%d" % OX)
	if not _ok(fan._layers[1].frame == &"card_name_87" and fan._layers[2].frame == &"card_texture_87"
			and ox._layers[1].frame == &"card_name_12134" and ox._layers[2].frame == &"card_texture_12134",
			"stock title and card illustration for weapon and treasure"):
		return false
	for id in [FAN, OX]:
		if not await _tap("Hand_%d" % id, true):
			return false
		var confirm := _pixels(_button("ConfirmAction"))
		if not _ok(confirm.size.y >= 43.5 and not confirm.intersects(_pixels(_table._scroll)), "reachable touch confirmation in 20:9"):
			return false
		if not await _tap("ConfirmAction", true):
			return false
	var local: Control = _table._layout_seats[ME]
	if not _ok(_view().players[ME].weapon.id == FAN and _view().players[ME].treasure.id == OX
			and local.equipment._buttons[0].is_visible_in_tree() and local.equipment._buttons[4].is_visible_in_tree(),
			"two real equipment plates, with distinct slots on the same seat"):
		return false
	if not await _tap("Hand_%d" % SUPPLY, true) or not await _tap("ConfirmAction", true):
		return false
	var v := _view()
	var remote: Dictionary = _session._kernel.view_for(VICTIM)
	if not _ok(v.decision.kind == "ox_transfer" and _button("Action_give_to_1").is_visible_in_tree()
			and v.cargo.size() == 1 and v.cargo[0].id == SUPPLY and remote.cargo.is_empty()
			and remote.players[ME].cargo_count == 1 and not _events("ox_stored")[0].has("shown")
			and str(_button("Hand_%d" % SUPPLY).accessibility_name).begins_with("粮 · ")
			and local.equipment._buttons[4].tooltip_text.contains("粮：1 张"), "private grain, public count and legal transfer buttons"):
		return false
	if not await _capture("01-ox-transfer-20x9.png") or not await _tap("Action_pass", true):
		return false
	Prefs.live().choose_aspect("auto")
	root.size = WIDE
	await _settle()
	return true


func _fan() -> bool:
	for key in ["Hand_%d" % PLAIN_SHA, "Seat_1", "ConfirmAction"]:
		if not await _tap(key):
			return false
	if not _ok(_view().decision.kind == "fan_change" and _table._prompt.text.contains("火杀")
			and _events("damage").is_empty(), "before dodge, the fan is an optional declaration"):
		return false
	if not await _capture("02-fan-choice-16x9.png") or not await _tap("Action_invoke"):
		return false
	var use_event: Dictionary = _events("use")[-1]
	var used := _public_tile(PLAIN_SHA)
	var voice := _app.find_child("CardFx", true, false) as AudioStreamPlayer
	if not _ok(use_event.nature == "fire" and use_event.shown.id == PLAIN_SHA and not use_event.shown.has("nature")
			and used != null and used._layers[0].frame == &"card_normal_1_6"
			and voice.playing and voice.stream.resource_path.ends_with("elemental_sha/card_1_6_1.mp3"),
			"physical Sha remains ordinary, effective public face and voice become fire"):
		return false
	if _remote_decision().get("kind") == "dodge" and not _remote("pass"):
		return false
	var hits := _events("damage")
	var impact := _app.find_child("HitFx", true, false) as AudioStreamPlayer
	if not _ok(hits.size() == 1 and hits[0].target == VICTIM and hits[0].nature == "fire" and hits[0].amount == 1
			and _view().players[VICTIM].hp == 2 and _table._fire_sha_nodes.has(VICTIM)
			and _table._fire_sha_nodes[VICTIM].visible and _table._fire_sha_nodes[VICTIM].clip == &"fire_sha"
			and impact.playing and impact.stream.resource_path.ends_with("fire_attack/raw_hit_huo.mp3"),
			"actual hit uses the original fire animation and audio"):
		return false
	return await _capture("03-fan-fire-hit-16x9.png")


func _record_and_replay() -> bool:
	var sim = _session._kernel
	_prefix = sim.replay_record().commands.size()
	var saw_mounts := false
	Prefs.live().choose_motion("off")
	for i in 2000:
		if sim.finished():
			break
		var at: int = sim.waiting_seat()
		var view: Dictionary = sim.view_for(at)
		var pick := Ai.pick(view)
		if pick.is_empty() or not sim.submit(at, view.decision.request_id, view.revision, pick.id).ok:
			return _ok(false, "ordinary AI could not finish at %d" % i)
		var me: Dictionary = sim.view_for(ME).players[ME]
		if not saw_mounts and not me.offensive_mount.is_empty() and not me.defensive_mount.is_empty():
			_session._publish()
			await _settle()
			var gear: Control = _table._layout_seats[ME].equipment
			var left: Button = gear._buttons[3]
			var right: Button = gear._buttons[2]
			saw_mounts = left.is_visible_in_tree() and right.is_visible_in_tree() and left.position.y == right.position.y \
				and left.position.x < right.position.x and not left.get_rect().intersects(right.get_rect())
			if not _ok(saw_mounts, "both mounted suit/rank strips render side by side"):
				return false
	if not _ok(saw_mounts and sim.finished() and sim.audit_zones().is_empty(), "same shuffled game reaches settlement"):
		return false
	Prefs.live().choose_motion("full")
	_session._publish()
	var disk := FileAccess.get_file_as_string(_session.military_replay_path)
	var record: Dictionary = JSON.parse_string(disk) if not disk.is_empty() else {}
	if not _ok(Replay.validate_replay(record, false).ok and record.ruleset == C.PC_MILITARY_RULESET, "on-disk v15 replay valid"):
		return false
	_steps = record.commands.size()
	_app._open_replay()
	_table = _app._table
	if not _ok(_view().replay and not _view().playing, "open actual replay screen"):
		return false
	var saw_choice := false
	for i in _prefix:
		_session.step_playback()
		saw_choice = saw_choice or _session._kernel.view_for(ME).decision.get("kind") == "fan_change"
	await _settle()
	var v := _view()
	return _ok(saw_choice and int(v.replay_index) == _prefix and v.players[VICTIM].hp == 2
		and v.players[ME].treasure.id == OX and v.cargo[0].id == SUPPLY
		and _public_tile(PLAIN_SHA)._layers[0].frame == &"card_normal_1_6" and _table._fire_sha_nodes.is_empty()
		and FileAccess.get_file_as_string(_session.military_replay_path) == disk,
		"paused replay reproduces equipment, private grain and converted Sha, without replaying the hit animation or rewriting disk")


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
		push_error("MILITARY LIVE FAIL [%d] %s" % [_checks, message])
		quit(1)
	return value
