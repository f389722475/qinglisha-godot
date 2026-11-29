extends SceneTree
## Ordinary Windows match: one printed Chain and another stored as grain.

const Scene := preload("res://presentation/original_pc/table/cards_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const C := preload("res://content/identity_catalog.gd")
const AI := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const SEED := 3926
const WIDE := Vector2i(1334, 750)
const WIDER := Vector2i(1600, 720)
const OX := 160
const GRAIN := 103
const HAND := 104
const LEGACY := [
	"replay_path", "pc_identity_replay_path", "harvest_replay_path", "taoyuan_replay_path",
	"delayed_replay_path", "supply_replay_path", "lightning_replay_path", "snatch_replay_path",
	"collateral_replay_path", "fire_attack_replay_path", "chain_replay_path", "elemental_sha_replay_path",
	"wine_replay_path", "military_replay_path", "skills_replay_path", "duel_replay_path",
]

var _app: App
var _session: Session
var _out := ""
var _checks := 0
var _frames: Array[String] = []
var _capture_sizes: Array[String] = []
var _errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=3926" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"actual Windows renderer, isolated prefs and fresh output"):
		return
	root.size = WIDE
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	for key in LEGACY:
		_session.set(key, _out.path_join(key + "-not-touched.json"))
	_session.card_rules_replay_path = _out.path_join("identity-v17-live.json")
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_errors.append)
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_identity_opening_redraw("disabled")
	for key in ["OfflineMode", "identity", "ModeStart"]:
		if not await _tap(key):
			return
	var deadline := Time.get_ticks_msec() + 5000
	while _app._page != "picker" and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _ok(_app._page == "picker", "native picker opens"):
		return
	for key in ["FreeChoose", "Hero_zhangfei"]:
		if not await _tap(key):
			return
	var v := _view()
	if not _ok(v.pc_identity_ruleset == C.PC_CARD_RULES and v.seed == SEED and v.lord == 0
			and v.players[0].hero == "zhangfei" and _session._kernel.replay_record().setup.size() == 1,
			"natural deal from the full v17 deck"):
		return
	if not _authored_flames() or not await _capture("00-turn-flame-wide.png"):
		return
	if not await _chain_from_grain() or not await _real_recast():
		return
	var result := await _settle_and_replay()
	if result.is_empty():
		return
	if not _ok(_errors.is_empty() and LEGACY.all(func(key: String) -> bool:
		return not FileAccess.file_exists(_session.get(key))), "kept all prior replay stores untouched"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	deadline = Time.get_ticks_msec() + 3000
	while Loads.live().is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _settle()
	var out := FileAccess.open(_out.path_join("cards-live.json"), FileAccess.WRITE)
	if not _ok(out != null and not Loads.live().is_processing(), "write Windows proof"):
		return
	result.merge({"status": "PASS", "seed": SEED, "assertions": _checks, "screens": _frames,
		"landscapes": _capture_sizes, "engine": Engine.get_version_info().string,
		"renderer": RenderingServer.get_current_rendering_method()})
	out.store_string(JSON.stringify(result, "  ", true, true) + "\n")
	out.close()
	print("PC_CARDS_LIVE PASS: %d assertions, %d frames, %d replay commands" % [_checks, _frames.size(), result.commands])
	quit()


func _flame(seat: int, picked := false) -> AnimatedSprite2D:
	var button := _button("Seat_%d" % seat)
	if button == null:
		return null
	var part := "PickedFlame" if picked else "TurnFlame"
	return button.get_node_or_null("PanelArt/FrameOrigin/NativeSeatFlames/" + part) as AnimatedSprite2D


func _sole_turn_flame() -> bool:
	var view := _view()
	for i in view.players.size():
		var flame := _flame(i)
		var expected: bool = i == int(view.active) and view.players[i].alive and view.winner.is_empty()
		if flame == null or flame.is_visible_in_tree() != expected:
			return false
	return true


func _authored_flames() -> bool:
	var green := _flame(0)
	var gold := _flame(0, true)
	if not _ok(green != null and gold != null and _sole_turn_flame()
			and green.is_playing() and not gold.is_visible_in_tree() and not gold.is_playing(),
			"original green lights only the current seat; unpicked yellow does not loop"):
		return false
	var frame_holds := [[3, 4, 3, 4, 3, 4, 3, 4, 4, 3, 3, 2, 1],
		[3, 4, 3, 4, 3, 4, 3, 3, 4, 3, 4, 2, 1]]
	var clips := [green, gold]
	for k in clips.size():
		var clip: AnimatedSprite2D = clips[k]
		var frames := clip.sprite_frames
		var holds: Array[int] = []
		for i in frames.get_frame_count(clip.animation):
			holds.append(roundi(frames.get_frame_duration(clip.animation, i)))
		if not _ok(holds == frame_holds[k] and frames.get_animation_speed(clip.animation) == 60.0
				and frames.get_animation_loop(clip.animation) and clip.position == Vector2(0, 3)
				and clip.scale.is_equal_approx(Vector2.ONE * (1.04 if k == 1 else 1.06)),
				"pinned Cocos timing, centered source pose and inclusive loop: " + String(clip.animation)):
			return false
	return true


func _observe_two_flame_loops() -> bool:
	var green := _flame(0)
	var gold := _flame(0, true)
	if not _ok(green.is_visible_in_tree() and gold.is_visible_in_tree() and green.is_playing() and gold.is_playing(),
			"confirmed target and current turn are independent on the same real seat"):
		return false
	var observed: Array[bool] = [false, false]
	green.animation_looped.connect(func() -> void: observed[0] = true, CONNECT_ONE_SHOT)
	gold.animation_looped.connect(func() -> void: observed[1] = true, CONNECT_ONE_SHOT)
	var deadline := Time.get_ticks_msec() + 2200
	while (not observed[0] or not observed[1]) and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _ok(observed[0] and observed[1], "both authored sequences reach a subsequent loop in the real renderer"):
		return false
	for mode in ["reduced", "off"]:
		Prefs.live().choose_motion(mode)
		await _settle()
		if not _ok(green.visible and gold.visible and not green.is_playing() and not gold.is_playing()
				and green.frame == 0 and gold.frame == 0, "static cues under motion setting: " + mode):
			return false
	Prefs.live().choose_motion("full")
	return _ok(green.is_playing() and gold.is_playing(), "full motion resumes both loops")


func _chain_from_grain() -> bool:
	if not await _tap("Hand_%d" % OX) or not await _tap("ConfirmAction"):
		return false
	Prefs.live().choose_aspect("20:9")
	root.size = WIDER
	await _settle()
	for key in ["Hand_%d" % GRAIN, "As_muniu", "ConfirmAction", "Action_pass", "Hand_%d" % GRAIN]:
		if not await _tap(key, true):
			return false
	var v := _view()
	var grain := _button("Hand_%d" % GRAIN)
	var other: Dictionary = _session._kernel.view_for(1)
	if not _ok(v.players[0].treasure.id == OX and v.cargo.size() == 1 and v.cargo[0].id == GRAIN
			and other.cargo.is_empty() and other.players[0].cargo_count == 1
			and grain.accessibility_name.begins_with("粮 · ") and _button("RecastAction") == null
			and not _button("Seat_0").disabled and _button("ConfirmAction").disabled,
			"stored printed Chain stays private; usable, not reforgable"):
		return false
	var self_seat := _button("Seat_0")
	self_seat.grab_focus()
	var hover := InputEventMouseMotion.new()
	hover.position = self_seat.get_global_rect().get_center()
	hover.global_position = hover.position
	root.push_input(hover, true)
	await _settle()
	if not _ok(self_seat.has_focus() and not _flame(0, true).is_visible_in_tree()
			and not _flame(0, true).is_playing(), "legal target with hover and keyboard focus is not a picked target"):
		return false
	if not await _capture("01-unpicked-target-20x9.png") or not await _tap("Seat_0", true):
		return false
	if not await _observe_two_flame_loops() or not await _capture("02-picked-target-20x9.png"):
		return false
	if not await _tap("Seat_0", true) or not _ok(not _flame(0, true).is_visible_in_tree() and _flame(0).is_playing(),
			"deselect stops yellow without stopping the current green"):
		return false
	if not await _tap("Seat_0", true) or not await _capture("01-grain-chain-20x9.png") or not await _tap("ConfirmAction", true):
		return false
	if not _ok(not _flame(0, true).is_visible_in_tree() and not _flame(0, true).is_playing(), "confirmation clears the selection cue"):
		return false
	v = _view()
	return _ok(v.players[0].linked and v.cargo.is_empty() and _card_event("use", GRAIN).card == "tiesuo",
		"touch confirmed the grain as a real use on self")


func _real_recast() -> bool:
	Prefs.live().choose_aspect("auto")
	root.size = WIDE
	await _settle()
	if not await _tap("Hand_%d" % HAND):
		return false
	var recast := _button("RecastAction")
	if not _ok(recast != null and not recast.disabled and recast._word == &"game_btn_txt_recast"
			and _button("ConfirmAction").disabled, "hand Chain has the original independent recast action"):
		return false
	if not await _capture("02-hand-recast-16x9.png") or not await _tap("RecastAction"):
		return false
	var event := _card_event("discard", HAND)
	return _ok(event.get("reason") == "recast" and _view().players[0].linked and _card_event("use", HAND).is_empty(),
		"mouse reforge is not a second use")


func _settle_and_replay() -> Dictionary:
	var initial_state := _view().players.duplicate(true) as Array
	var sim = _session._kernel
	var prefix: int = sim.replay_record().commands.size()
	var initial_active := int(_view().active)
	var handed_off := false
	for i in 1800:
		if sim.finished():
			break
		var seat: int = sim.waiting_seat()
		var v: Dictionary = sim.view_for(seat)
		var op := AI.pick(v)
		if not _ok(not op.is_empty() and sim.submit(seat, v.decision.request_id, v.revision, op.id).ok,
				"AI can complete the same real game"):
			return {}
		if not handed_off and not sim.finished() and int(sim.view_for(0).active) != initial_active:
			_session._publish()
			await _settle()
			if not _ok(_sole_turn_flame() and not _flame(initial_active).is_playing()
					and _flame(int(_view().active)).is_playing(), "new turn moves the running green to the real next seat"):
				return {}
			handed_off = true
			Prefs.live().choose_motion("off")
	if not _ok(handed_off and sim.finished() and sim.audit_zones().is_empty(), "real game changes turns and reaches settlement"):
		return {}
	_session._publish()
	var path := _session.card_rules_replay_path
	var disk := FileAccess.get_file_as_string(path)
	var record: Dictionary = JSON.parse_string(disk) if not disk.is_empty() else {}
	if not _ok(record.get("ruleset") == C.PC_CARD_RULES and Replay.validate_replay(record, false).ok,
			"full v17 record round-trips"):
		return {}
	# Resume through the same on-screen playback path, not a fixture load.
	Prefs.live().choose_motion("full")
	_app._open_replay()
	for i in prefix:
		_session.step_playback()
	await _settle()
	var view := _view()
	if not _ok(view.replay and not view.playing and view.replay_index == prefix and view.players == initial_state
			and _card_event("use", GRAIN).get("card") == "tiesuo"
			and _card_event("discard", HAND).get("reason") == "recast"
			and FileAccess.get_file_as_string(path) == disk, "paused replay: same zone positions, uses and reforge without rewriting disk"):
		return {}
	if not _ok(_sole_turn_flame() and not _flame(int(view.active)).is_playing()
			and not _flame(0, true).is_visible_in_tree(), "pause shows the static turn cue without a running flame or stale target"):
		return {}
	return {"checked_step": prefix, "commands": record.commands.size(), "identity_hash": record.hash,
		"seat_flames": {"source_samples_per_loop": 41, "full_motion_observed": true, "turn_handoff": true,
			"selection_cancellation": true, "paused_replay_static": true}}


func _card_event(kind: String, id: int) -> Dictionary:
	for e: Dictionary in _view().events:
		if e.kind == kind and int(e.get("shown", {}).get("id", -1)) == id:
			return e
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
	var pixels := frame.get_size()
	if not _ok(pixels == root.size and pixels.x > pixels.y and frame.save_png(_out.path_join(name_at)) == OK, "capture " + name_at):
		return false
	var dimensions := "%dx%d" % [pixels.x, pixels.y]
	if not _capture_sizes.has(dimensions):
		_capture_sizes.append(dimensions)
	_frames.append(name_at)
	return true


func _ok(value: bool, message: String) -> bool:
	_checks += 1
	if not value:
		push_error("CARD RULES LIVE FAIL [%d] %s" % [_checks, message])
		quit(1)
	return value
