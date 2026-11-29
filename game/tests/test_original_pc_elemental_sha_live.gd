extends SceneTree
## One shuffled Windows match: both native Sha faces, dodge, and elemental chain hits.

const Scene := preload("res://presentation/original_pc/table/elemental_sha_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const C := preload("res://content/identity_catalog.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const WIDE := Vector2i(1334, 750)
const WIDER := Vector2i(1600, 720)
const SEED := 7148

var _app: App
var _session: Session
var _table: Control
var _out := ""
var _checks := 0
var _frames: Array[String] = []
var _storage_errors: Array[String] = []
var _wide_pixels := {}
var _playback_steps := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=7148" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"Windows display, isolated settings and a fresh output"):
		return
	root.size = WIDE
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	var prior := ["replay_path", "pc_identity_replay_path", "harvest_replay_path", "taoyuan_replay_path",
		"delayed_replay_path", "supply_replay_path", "lightning_replay_path", "snatch_replay_path", "collateral_replay_path", "fire_attack_replay_path", "chain_replay_path", "duel_replay_path"]
	for key in prior:
		_session.set(key, _out.path_join(key + "-not-touched.json"))
	_session.elemental_sha_replay_path = _out.path_join("identity-v13-live.json")
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_storage_errors.append)
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 80)
	Prefs.live().choose_identity_opening_redraw("disabled")
	if not await _enter() or not await _declare_and_dodge() or not await _hit_both_elements():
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
	var file := FileAccess.open(_out.path_join("elemental-sha-live.json"), FileAccess.WRITE)
	if not _ok(file != null and not Loads.live().is_processing(), "write actual Windows receipt"):
		return
	file.store_string(JSON.stringify({"status": "PASS", "seed": SEED, "assertions": _checks,
		"screens": _frames, "wide_pixels": _wide_pixels, "replay_commands": _playback_steps,
		"engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method()}, "  ", true, true) + "\n")
	file.close()
	print("ORIGINAL_PC_ELEMENTAL_SHA_LIVE PASS: %d assertions, %d frames" % [_checks, _frames.size()])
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
	return _ok(_view().seed == SEED and _view().pc_identity_ruleset == C.PC_ELEMENTAL_SHA_RULESET
		and _view().active == 0 and _view().players[0].hero == "zhangfei", "v13 shuffled deck with Zhang Fei as lord")


func _declare_and_dodge() -> bool:
	Prefs.live().choose_aspect("20:9")
	root.size = WIDER
	await _settle()
	if not await _tap("Hand_109", true) or not await _tap("Seat_1", true):
		return false
	var fire := _button("Hand_109")
	var thunder := _button("Hand_115")
	var confirm := _pixels(_button("ConfirmAction"))
	var hand := _pixels(_table._scroll)
	if not _ok(fire._layers[0].frame == &"card_normal_1_6" and thunder._layers[0].frame == &"card_normal_1_7"
			and str(fire.accessibility_name).contains("火杀") and str(thunder.accessibility_name).contains("雷杀")
			and _table._prompt.text.contains("火杀") and confirm.size.y >= 43.5 and not confirm.intersects(hand),
			"two original textures, correct target prompt and usable confirm at 20:9"):
		return false
	_wide_pixels = {"confirm": [confirm.size.x, confirm.size.y]}
	if not await _capture("01-wide-sha-faces.png") or not await _tap("ConfirmAction", true):
		return false
	var remote: Dictionary = _session._kernel.view_for(1).decision
	var voice := _app.find_child("CardFx", true, false) as AudioStreamPlayer
	var fire_stack := _public_tile(109)
	if not _ok(remote.kind == "dodge" and remote.effect == "sha" and remote.nature == "fire"
			and voice.playing and voice.stream.resource_path.ends_with("/elemental_sha/card_1_6_1.mp3")
			and fire_stack != null and fire_stack._layers[0].frame == &"card_normal_1_6",
			"fire announcement, face and the ordinary Sha dodge request"):
		return false
	if not _remote(1, "respond", 31):
		return false
	if not _ok(_events("damage").is_empty() and _table._fire_sha_nodes.is_empty()
			and _view().players[1].hp == 4 and _table._shan_nodes.has(1),
			"a real Shan prevents damage and the fire hit animation"):
		return false
	Prefs.live().choose_aspect("auto")
	root.size = WIDE
	await _settle()
	return true


func _hit_both_elements() -> bool:
	for key in ["Hand_107", "Seat_3", "ConfirmAction"]:
		if not await _tap(key):
			return false
	if not _resolve_dodge(3):
		return false
	var hits := _events("damage")
	var impact := _app.find_child("HitFx", true, false) as AudioStreamPlayer
	if not _ok(hits.size() == 1 and hits[0].target == 3 and hits[0].nature == "fire" and hits[0].amount == 1
			and _view().players[3].hp == 3 and _table._fire_sha_nodes.has(3) and _table._fire_sha_nodes[3].visible
			and _table._fire_sha_nodes[3].clip == &"fire_sha" and impact.playing
			and impact.stream.resource_path.ends_with("/fire_attack/raw_hit_huo.mp3"),
			"the second fire Sha really contacts the target with the original hit clip and SFX"):
		return false
	if not await _capture("02-fire-sha-hit.png"):
		return false
	for key in ["Hand_100", "Seat_3", "Seat_0", "ConfirmAction"]:
		if not await _tap(key):
			return false
	if not _ok(_view().players[0].linked and _view().players[3].linked, "normal Chain linked both seats"):
		return false
	for key in ["Hand_115", "Seat_3", "ConfirmAction"]:
		if not await _tap(key):
			return false
	var voice := _app.find_child("CardFx", true, false) as AudioStreamPlayer
	var thunder_stack := _public_tile(115)
	if not _ok(voice.playing and voice.stream.resource_path.ends_with("/elemental_sha/card_1_7_1.mp3")
			and thunder_stack != null and thunder_stack._layers[0].frame == &"card_normal_1_7",
			"native thunder announcement and card face"):
		return false
	if not _resolve_dodge(3):
		return false
	hits = _events("damage")
	var v := _view()
	var thunder_fx := _app.find_child("ChainThunderFx", true, false) as AudioStreamPlayer
	if not _ok(hits.size() == 3 and hits[1].target == 3 and hits[1].actor == 0 and hits[1].nature == "thunder"
			and hits[2].target == 0 and hits[2].actor == 0 and hits[2].nature == "thunder" and hits[2].chain_from == 3
			and v.players[0].hp == 3 and v.players[3].hp == 2 and not v.players[0].linked and not v.players[3].linked
			and _table._thunder_sha_nodes.has(0) and _table._thunder_sha_nodes.has(3)
			and _table._thunder_sha_nodes[0].visible and _table._thunder_sha_nodes[3].visible and _table._lightning_nodes.is_empty()
			and thunder_fx.playing and thunder_fx.stream.resource_path.ends_with("/chain/raw_hit_lei.mp3"),
			"the original thunder hit appears on both recipients, not the unrelated Lightning judgment"):
		return false
	return await _capture("03-thunder-sha-chain.png")


func _resolve_dodge(at: int) -> bool:
	var sim = _session._kernel
	if sim.waiting_seat() == at:
		var d: Dictionary = sim.view_for(at).decision
		if d.kind == "dodge":
			return _remote(at, "pass")
	return true


func _remote(at: int, action: String, id := -1) -> bool:
	var sim = _session._kernel
	var d: Dictionary = sim.view_for(at).decision
	for op: Dictionary in d.get("options", []):
		if op.action == action and (id < 0 or op.card == id):
			if not _ok(at > 0 and sim.submit(at, d.request_id, d.revision, op.id).ok,
					"remote decision submitted from a natural hand: " + op.id):
				return false
			_session._publish()
			return true
	return _ok(false, "missing response %s from %d" % [action, at])


func _public_tile(id: int) -> Button:
	for row in _table._played._entries:
		if row.id == id:
			return row.tile
	return null


func _record_and_replay() -> bool:
	var sim = _session._kernel
	var mark: int = sim.replay_record().commands.size()
	for i in 2500:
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
	var disk := FileAccess.get_file_as_string(_session.elemental_sha_replay_path)
	var record: Dictionary = JSON.parse_string(disk) if not disk.is_empty() else {}
	if not _ok(Replay.validate_replay(record, false).ok and record.ruleset == C.PC_ELEMENTAL_SHA_RULESET,
			"on-disk deterministic v13 replay"):
		return false
	_playback_steps = record.commands.size()
	_app._open_replay()
	_table = _app._table
	for i in mark:
		if not await _tap("ReplayStep"):
			return false
	var v := _view()
	var thunder := _public_tile(115)
	return _ok(v.replay and not v.playing and int(v.replay_index) == mark and _events("damage").size() == 3
		and thunder != null and thunder._layers[0].frame == &"card_normal_1_7"
		and v.players[0].hp == 3 and v.players[3].hp == 2 and _table._thunder_sha_nodes.is_empty()
		and FileAccess.get_file_as_string(_session.elemental_sha_replay_path) == disk,
		"paused replay shows the same printed face and HP without replaying old hit FX")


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
		push_error("ELEMENTAL SHA LIVE FAIL [%d] %s" % [_checks, message])
		quit(1)
	return value
