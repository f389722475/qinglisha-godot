extends SceneTree
## Open the actual candidate like a player and exercise standard UI inputs on Windows landscape.

const YScene := preload("res://presentation/original_pc/table/yongjian_candidate.tscn")
const SScene := preload("res://presentation/original_pc/table/special_cards_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const C := preload("res://content/identity_catalog.gd")
const AI := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const WIDE := Vector2i(1334, 750)
const WIDER := Vector2i(1600, 720)
const OTHER_STORES := ["replay_path", "pc_identity_replay_path", "harvest_replay_path", "taoyuan_replay_path",
	"delayed_replay_path", "supply_replay_path", "lightning_replay_path", "snatch_replay_path", "collateral_replay_path",
	"fire_attack_replay_path", "chain_replay_path", "elemental_sha_replay_path", "wine_replay_path",
	"military_replay_path", "skills_replay_path", "card_rules_replay_path", "pack_replay_path", "duel_replay_path"]

var _app: App
var _session: Session
var _out := ""
var _checks := 0
var _frames: Array[String] = []
var _errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var special := "--cards=special" in args
	var seed := 2937 if special else 1993
	var tag := "special" if special else "yongjian"
	var ruleset := C.Special.RULESET if special else C.Yongjian.RULESET
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=%d" % seed in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"stock Windows rendering/input, fresh logs, isolated preferences"):
		return
	root.size = WIDE
	root.unresizable = true
	_app = (SScene if special else YScene).instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	for key in OTHER_STORES:
		_session.set(key, _out.path_join(key + "-not-touched.json"))
	_session.yongjian_replay_path = _out.path_join("yongjian-replay.json")
	_session.special_replay_path = _out.path_join("special-replay.json")
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_errors.append)
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_identity_opening_redraw("disabled")
	for key in ["OfflineMode", "identity", "ModeStart"]:
		if not await _tap(key):
			return
	var deadline := Time.get_ticks_msec() + 6000
	while _app._page != "picker" and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _ok(_app._page == "picker", "native picker opens"):
		return
	for key in ["FreeChoose", "Hero_zhangfei"]:
		if not await _tap(key):
			return
	var v := _view()
	if not _ok(v.pc_identity_ruleset == ruleset and v.seed == seed and v.lord == 0
			and v.players[0].hero == "zhangfei" and _session._kernel.replay_record().setup.size() == 1,
			"normal entry and natural deal, no fixed playtest state"):
		return
	if special:
		if not await _special():
			return
	else:
		if not await _yongjian():
			return
	var result := await _settle_and_replay(ruleset, _out.path_join(tag + "-replay.json"))
	if result.is_empty():
		return
	if not _ok(_errors.is_empty() and OTHER_STORES.all(func(key: String) -> bool:
		return not FileAccess.file_exists(_session.get(key))), "older save stores untouched"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	deadline = Time.get_ticks_msec() + 3000
	while Loads.live().is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _settle()
	var file := FileAccess.open(_out.path_join(tag + "-live.json"), FileAccess.WRITE)
	if not _ok(file != null and not Loads.live().is_processing(), "save acceptance receipt"):
		return
	result.merge({"status": "PASS", "ruleset": ruleset, "seed": seed, "assertions": _checks,
		"screens": _frames, "landscapes": ["1334x750", "1600x720"],
		"engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method()})
	file.store_string(JSON.stringify(result, "  ", true, true) + "\n")
	file.close()
	print("CARD_LAB_LIVE PASS: %s, %d assertions, %d frames, %d replay commands" % [tag, _checks, _frames.size(), result.commands])
	quit()


func _yongjian() -> bool:
	Prefs.live().choose_aspect("20:9")
	root.size = WIDER
	for key in ["Hand_185", "As_zheji_yongjian_gift", "Seat_1"]:
		if not await _tap(key, true):
			return false
	if not await _capture("01-gift-target-20x9.png") or not await _tap("ConfirmAction", true):
		return false
	var weapon: Dictionary = _view().players[1].weapon
	if not _ok(weapon.get("type") == "zheji" and weapon.id == 185 and _event("yj_gift").target == 1,
			"normal UI gift moves the selected real card straight into the recipient's weapon slot"):
		return false
	Prefs.live().choose_aspect("auto")
	root.size = WIDE
	for key in ["Hand_176", "ConfirmAction"]:
		if not await _tap(key):
			return false
	if not _pass_counters() or not _ok(_view().decision.kind == "yj_bloom_pay", "tree card reached its real discard choice"):
		return false
	for key in ["Hand_155", "ConfirmAction"]:
		if not await _tap(key):
			return false
	if not await _capture("02-bloom-second-choice-16x9.png") or not await _tap("Action_yj_done"):
		return false
	return _ok(_event("discard").shown.id == 155 and _event("discard").reason == "kaihua"
		and _event("draw").amount == 2 and _view().decision.kind == "play", "one chosen equipment card pays for two draws")


func _special() -> bool:
	Prefs.live().choose_aspect("20:9")
	root.size = WIDER
	for key in ["Hand_165", "Seat_1", "Seat_2"]:
		if not await _tap(key, true):
			return false
	if not await _capture("01-two-targets-20x9.png") or not await _tap("ConfirmAction", true):
		return false
	for _target in [1, 2]:
		if not _pass_counters() or not await _tap("Action_hidden", true):
			return false
	for key in ["Hand_91", "ConfirmAction", "Hand_70", "ConfirmAction"]:
		if not await _tap(key, true):
			return false
	if not _ok(_event("sp_give").target == 2 and _view().players[1].hand_count == 4 and _view().players[2].hand_count == 4,
			"two actual acquisitions, then two actual return transfers"):
		return false
	Prefs.live().choose_aspect("auto")
	root.size = WIDE
	for key in ["Hand_166", "Seat_1", "ConfirmAction"]:
		if not await _tap(key):
			return false
	if not _pass_counters() or not await _capture("02-secret-mark-16x9.png") or not await _tap("Action_sp_unexpected"):
		return false
	var sim = _session._kernel
	if sim.waiting_seat() == 1:
		var view: Dictionary = sim.view_for(1)
		if view.decision.kind == "sp_respond":
			if not _ok(not view.decision.has("sp_mark"), "defender did not receive the mark"):
				return false
			var pass_choice: Dictionary = view.decision.options.filter(func(o: Dictionary) -> bool: return o.action == "pass")[0]
			if not _ok(sim.submit(1, view.decision.request_id, view.revision, pass_choice.id).ok, "recorded defender pass"):
				return false
	_session._publish()
	return _ok(_event("sp_mark").get("require") == "sha" and _event("damage").get("card") == "qizhengxiangsheng",
		"the actual secret choice became the declared damage branch")


func _pass_counters() -> bool:
	var sim = _session._kernel
	while sim.waiting_seat() >= 0:
		var seat: int = sim.waiting_seat()
		var v: Dictionary = sim.view_for(seat)
		if v.decision.kind != "counter":
			break
		var skip: Dictionary = v.decision.options.filter(func(o: Dictionary) -> bool: return o.action == "pass")[0]
		if not _ok(sim.submit(seat, v.decision.request_id, v.revision, skip.id).ok, "remote uncountered use"):
			return false
	_session._publish()
	return true


func _settle_and_replay(ruleset: String, path: String) -> Dictionary:
	var original := _view().players.duplicate(true) as Array
	var sim = _session._kernel
	var prefix: int = sim.replay_record().commands.size()
	Prefs.live().choose_motion("off")
	for i in 1800:
		if sim.finished():
			break
		var seat: int = sim.waiting_seat()
		var v: Dictionary = sim.view_for(seat)
		var op := AI.pick(v)
		if not _ok(not op.is_empty() and sim.submit(seat, v.decision.request_id, v.revision, op.id).ok, "shuffled live match continues"):
			return {}
	if not _ok(sim.finished() and sim.audit_zones().is_empty(), "the same match reaches real settlement"):
		return {}
	_session._publish()
	var disk := FileAccess.get_file_as_string(path)
	var record: Dictionary = JSON.parse_string(disk) if not disk.is_empty() else {}
	if not _ok(record.get("ruleset") == ruleset and Replay.validate_replay(record, false).ok, "versioned live replay round trip"):
		return {}
	_app._open_replay()
	for i in prefix:
		_session.step_playback()
	await _settle()
	var state := _view()
	if not _ok(state.replay and not state.playing and state.replay_index == prefix and state.players == original
			and FileAccess.get_file_as_string(path) == disk, "pause/step restores real same-round zone positions"):
		return {}
	return {"checked_step": prefix, "commands": record.commands.size(), "identity_hash": record.hash}


func _event(kind: String) -> Dictionary:
	var rows: Array = _view().events
	for i in range(rows.size() - 1, -1, -1):
		if rows[i].kind == kind:
			return rows[i]
	return {}


func _view() -> Dictionary:
	return _session.current_view()


func _button(key: String) -> BaseButton:
	return _app.find_child(key, true, false) as BaseButton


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
		push_error("CARD LAB LIVE FAIL [%d] %s" % [_checks, message])
		quit(1)
	return value
