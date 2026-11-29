extends SceneTree
## One shuffled Windows match exercises both branches and the real seat/hand widgets.

const Scene := preload("res://presentation/original_pc/table/collateral_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const Rules := preload("res://rules/match_kernel.gd")
const C := preload("res://content/identity_catalog.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const WIDE := Vector2i(1334, 750)
const PHONE := Vector2i(540, 560)
const SEED := 7999
const WEAPON := 56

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
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=7999" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"Windows display, isolated settings and a fresh output"):
		return
	root.size = WIDE
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	var prior := ["replay_path", "pc_identity_replay_path", "harvest_replay_path", "taoyuan_replay_path",
		"delayed_replay_path", "supply_replay_path", "lightning_replay_path", "snatch_replay_path", "duel_replay_path"]
	for key in prior:
		_session.set(key, _out.path_join(key + "-not-touched.json"))
	_session.collateral_replay_path = _out.path_join("identity-v10-live.json")
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_storage_errors.append)
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 80)
	Prefs.live().choose_identity_opening_redraw("disabled")
	if not await _enter() or not await _choose_pair_and_receive() or not await _answer_borrowed_sha():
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
	var file := FileAccess.open(_out.path_join("collateral-live.json"), FileAccess.WRITE)
	if not _ok(file != null and not Loads.live().is_processing(), "write actual Windows receipt"):
		return
	file.store_string(JSON.stringify({"status": "PASS", "seed": SEED, "assertions": _checks,
		"screens": _frames, "portrait_pixels": _portrait_pixels, "replay_commands": _playback_steps,
		"engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method()}, "  ", true, true) + "\n")
	file.close()
	print("ORIGINAL_PC_COLLATERAL_LIVE PASS: %d assertions, %d frames" % [_checks, _frames.size()])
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
	return _ok(_view().seed == SEED and _view().pc_identity_ruleset == C.PC_COLLATERAL_RULESET
		and _view().active == 3 and _view().players[3].hero == "zhaoyun", "v10 shuffled deck with Zhao Yun as lord")


func _choose_pair_and_receive() -> bool:
	if not _remote(3, "use", WEAPON, 3) or not _remote_end(3) or not await _tap("Hand_95"):
		return false
	if not _ok(_button("Seat_0").disabled and _button("Seat_1").disabled and _mark(3, "paiju_txt_useSha")
			and _button("ConfirmAction").disabled, "only armed Zhao Yun can be holder; one step cannot commit"):
		return false
	if not await _tap("Seat_3"):
		return false
	if not _ok(_button("Seat_1").disabled and not _button("Seat_0").disabled and _mark(0, "paiju_txt_beiSha")
			and _button("ConfirmAction").disabled, "Crossbow range is evaluated from seat 3; user can be a victim"):
		return false
	if not await _tap("Seat_3") or not _ok(_button("Seat_0").disabled and _table._target == -1,
			"unselecting the holder clears the ordered pair") or not await _tap("Seat_3") or not await _tap("Seat_0"):
		return false
	if not await _capture("01-ordered-targets.png") or not await _tap("ConfirmAction"):
		return false
	var rays: Node2D = _table._target_rays
	var cue := _app.find_child("CardFx", true, false) as AudioStreamPlayer
	var d: Dictionary = _view().decision
	if not _ok(d.kind == "counter" and d.target == 3 and d.collateral_victim == 0 and rays._second_target == 0
			and rays._targets == [3] and not rays._rays[1].visible and cue.playing
			and cue.stream.resource_path.ends_with("collateral/card_14_1.mp3"),
			"one ordered use, original voice, first ray and held Wuxie"):
		return false
	var deadline := Time.get_ticks_msec() + 1100
	while not rays._rays[1].visible and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _ok(rays._rays[1].visible and rays._rays[1].position.is_equal_approx(rays._origins[3]),
			"delayed second ray starts from weapon holder"):
		return false
	if not await _capture("02-two-stage-rays.png") or not await _tap("Action_pass") or not _remote(3, "pass"):
		return false
	var v := _view()
	var give := _events("collateral_given")
	return _ok(v.players[3].weapon.is_empty() and v.players[0].weapon.is_empty()
		and v.hand.any(func(c: Dictionary) -> bool: return c.id == WEAPON)
		and give.size() == 1 and give[0].shown.id == WEAPON
		and not _session._kernel._discard.has(WEAPON), "refusal moves a real weapon into the caster's hand")


func _answer_borrowed_sha() -> bool:
	if not await _tap("Hand_56") or not await _tap("ConfirmAction") or not await _tap("Action_end"):
		return false
	while _view().decision.get("kind") == "discard":
		var material: int = _view().decision.options.back().card
		if not await _tap("Hand_%d" % material) or not await _tap("ConfirmAction"):
			return false
	if not _remote(1, "use", 94, 0, 1) or not await _tap("Action_pass"):
		return false
	var v := _view()
	var d: Dictionary = v.decision
	if not _ok(d.kind == "collateral_sha" and d.collateral_victim == 1 and _button("Action_pass").text == "交出武器"
			and _button("ConfirmAction").disabled and _mark(0, "paiju_txt_useSha") and _mark(1, "paiju_txt_beiSha"),
			"local holder chooses to use Sha or give up an equipped weapon"):
		return false
	Prefs.live().choose_aspect("9:20")
	root.size = PHONE
	await _settle()
	if not _ok(_view().revision == v.revision and not _table._target_rays.visible,
			"aspect reflow keeps the action while releasing old ray positions"):
		return false
	if not await _tap("Hand_23", true):
		return false
	var confirm := _button("ConfirmAction")
	var give := _button("Action_pass")
	var a := _pixels(confirm)
	var b := _pixels(give)
	if not await _capture("03-portrait-use-sha.png"):
		return false
	var hand := _pixels(_table._scroll)
	var prompt := _pixels(_table._prompt)
	if not _ok(a.size.y >= 43.5 and b.size.y >= 43.5 and not a.intersects(b)
			and not a.intersects(hand) and not b.intersects(hand) and not a.intersects(prompt)
			and not b.intersects(prompt), "portrait touch targets stay clear of prompt and hand: %s / %s" % [a, b]):
		return false
	_portrait_pixels = {"confirm": [a.size.x, a.size.y], "give": [b.size.x, b.size.y]}
	var quota: int = _session._kernel._sha_used
	if not await _tap("ConfirmAction", true):
		return false
	var sha := _events("use").filter(func(e: Dictionary) -> bool: return e.card == "sha" and e.shown.id == 23)
	var remote: Dictionary = _session._kernel.view_for(1).decision
	if not _ok(sha.size() == 1 and sha[0].actor == 0 and sha[0].target == 1 and remote.kind == "dodge"
		and _view().players[0].weapon.id == WEAPON and _session._kernel._sha_used == quota
		and _events("collateral_given").size() == 1, "a nested use, not an ordinary discard response or turnover"):
		return false
	return _remote(1, "pass")


func _record_and_replay() -> bool:
	var sim := _session._kernel as Rules
	var proof_step: int = sim.replay_record().commands.size()
	for i in 1400:
		if sim.finished():
			break
		var seat := sim.waiting_seat()
		var view := sim.view_for(seat)
		var pick := Ai.pick(view)
		if pick.is_empty() or not sim.submit(seat, view.decision.request_id, view.revision, pick.id).ok:
			return _ok(false, "normal AI stops at %d" % i)
	if not _ok(sim.finished() and sim.audit_zones().is_empty(), "the same shuffled match reaches settlement"):
		return false
	_session._publish()
	var disk := FileAccess.get_file_as_string(_session.collateral_replay_path)
	var record: Dictionary = JSON.parse_string(disk) if not disk.is_empty() else {}
	if not _ok(Replay.validate_replay(record, false).ok and record.ruleset == C.PC_COLLATERAL_RULESET,
			"on-disk v10 deterministic command replay"):
		return false
	_playback_steps = record.commands.size()
	Prefs.live().choose_aspect("auto")
	root.size = WIDE
	_app._open_replay()
	_table = _app._table
	while int(_view().replay_index) < proof_step:
		if not await _tap("ReplayStep"):
			return false
	return _ok(_view().replay and not _view().playing and _view().replay_index == proof_step
		and _view().decision.is_empty() and _events("collateral_given").size() == 1 and _table._target_rays == null
		and _view().players[0].weapon.id == WEAPON and FileAccess.get_file_as_string(_session.collateral_replay_path) == disk,
		"paused replay reproduces the equipment and never starts a live targeting motion")


func _remote(seat: int, action: String, material := -1, target := -1, victim := -1) -> bool:
	var view: Dictionary = _session._kernel.view_for(seat)
	for op: Dictionary in view.decision.get("options", []):
		if (op.action == action and (material < 0 or op.card == material) and (target < 0 or op.target == target)
				and (victim < 0 or op.get("collateral_victim") == victim)):
			if not _ok(seat > 0 and _session._kernel.submit(seat, view.decision.request_id, view.revision, op.id).ok,
					"remote deterministic action " + op.id):
				return false
			_session._publish()
			return true
	return _ok(false, "missing remote action %s at seat %d" % [action, seat])


func _remote_end(seat: int) -> bool:
	if not _remote(seat, "end"):
		return false
	while _session._kernel.waiting_seat() == seat and _session._kernel.view_for(seat).decision.kind == "discard":
		if not _remote(seat, "discard", _session._kernel.view_for(seat).decision.options.back().card):
			return false
	return true


func _mark(seat: int, key: String) -> bool:
	var mark := _button("Seat_%d" % seat).get_node_or_null("CollateralTip") as Sprite2D
	return mark != null and mark.visible and mark.get_meta("key") == key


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
		push_error("COLLATERAL LIVE FAIL [%d] %s" % [_checks, message])
		quit(1)
	return value
