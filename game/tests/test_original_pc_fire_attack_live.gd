extends SceneTree
## One shuffled Windows match: reveal, receive damage, then pay another Fire Attack.

const Scene := preload("res://presentation/original_pc/table/fire_attack_candidate.tscn")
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
const SEED := 135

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
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=135" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"Windows display, isolated settings and a fresh output"):
		return
	root.size = WIDE
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	var prior := ["replay_path", "pc_identity_replay_path", "harvest_replay_path", "taoyuan_replay_path",
		"delayed_replay_path", "supply_replay_path", "lightning_replay_path", "snatch_replay_path", "collateral_replay_path", "duel_replay_path"]
	for key in prior:
		_session.set(key, _out.path_join(key + "-not-touched.json"))
	_session.fire_attack_replay_path = _out.path_join("identity-v11-live.json")
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_storage_errors.append)
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 80)
	Prefs.live().choose_identity_opening_redraw("disabled")
	if not await _enter() or not await _show_hand_card() or not await _pay_for_fire():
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
	var file := FileAccess.open(_out.path_join("fire-attack-live.json"), FileAccess.WRITE)
	if not _ok(file != null and not Loads.live().is_processing(), "write actual Windows receipt"):
		return
	file.store_string(JSON.stringify({"status": "PASS", "seed": SEED, "assertions": _checks,
		"screens": _frames, "portrait_pixels": _portrait_pixels, "replay_commands": _playback_steps,
		"engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method()}, "  ", true, true) + "\n")
	file.close()
	print("ORIGINAL_PC_FIRE_ATTACK_LIVE PASS: %d assertions, %d frames" % [_checks, _frames.size()])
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
	return _ok(_view().seed == SEED and _view().pc_identity_ruleset == C.PC_FIRE_ATTACK_RULESET
		and _view().active == 3 and _view().players[3].hero == "guanyu", "v11 shuffled deck with Guan Yu as lord")


func _show_hand_card() -> bool:
	if not _remote(3, "use", 96, 0):
		return false
	var v := _view()
	var d: Dictionary = v.decision
	var voice := _app.find_child("CardFx", true, false) as AudioStreamPlayer
	if not _ok(d.kind == "fire_show" and not v.has("fire_reveal") and _button("Action_pass") == null
			and _button("ConfirmAction").disabled and _button("ConfirmAction").text == "展示"
			and voice.playing and voice.stream.resource_path.ends_with("/fire_attack/card_83_1.mp3"),
			"target gets the mandatory reveal and the caster's original voice"):
		return false
	if not await _tap("Hand_57") or not await _capture("01-mandatory-reveal.png") or not await _tap("ConfirmAction"):
		return false
	v = _view()
	var revealed := _events("fire_show")
	if not _ok(v.decision.is_empty() and v.fire_reveal.shown.id == 57 and revealed.size() == 1
			and _has_card(v.hand, 57) and int(v.players[0].hand_count) == 4
			and not v.public_ordering_ids.has(57) and _table._played._held_reveal == int(revealed.front().seq),
			"shown in center and still owned, awaiting the remote caster's response"):
		return false
	if not _remote(3, "discard", 76):
		return false
	return _ok(_view().players[0].hp == 3 and _table._fire_nodes.has(0), "remote caster really inflicts fire")


func _pay_for_fire() -> bool:
	if not _remote_end(3) or not await _tap("Hand_98"):
		return false
	if not _ok(not _button("Seat_0").disabled and _button("ConfirmAction").disabled,
			"self-target exists only as an explicit selection, never an implicit default"):
		return false
	for key in ["Seat_0", "Seat_1", "ConfirmAction", "Action_pass"]:
		if not await _tap(key):
			return false
	if not _remote(1, "reveal", 77):
		return false
	var v := _view()
	if not _ok(v.decision.kind == "fire_pay" and v.fire_reveal.shown.id == 77 and _button("Hand_49").disabled
			and _button("Hand_71").disabled and _button("Action_pass").text == "放弃"
			and _has_card(_session._kernel.view_for(1).hand, 77) and not _has_card(v.hand, 77),
			"only matched club material is selectable; no reveal leaked into the opponent's hand"):
		return false
	Prefs.live().choose_aspect("9:20")
	root.size = PHONE
	await _settle()
	var row: Control = null
	for entry in _table._played._entries:
		if entry.id == 77:
			row = entry.tile
			break
	if not _ok(row != null and row.visible and _pixels(row).size.y >= 43.5 and _view().revision == v.revision,
			"portrait retains the public hand face without advancing the choice"):
		return false
	if not await _tap("Hand_9", true):
		return false
	var confirm := _pixels(_button("ConfirmAction"))
	var pass_button := _pixels(_button("Action_pass"))
	var hand := _pixels(_table._scroll)
	var prompt := _pixels(_table._prompt)
	if not await _capture("02-portrait-matching-suit.png"):
		return false
	if not _ok(confirm.size.y >= 43.5 and pass_button.size.y >= 43.5 and not confirm.intersects(pass_button)
			and not confirm.intersects(hand) and not pass_button.intersects(hand) and not confirm.intersects(prompt)
			and not pass_button.intersects(prompt), "44px rendered actions without overlap: %s / %s" % [confirm, pass_button]):
		return false
	_portrait_pixels = {"pay": [confirm.size.x, confirm.size.y], "pass": [pass_button.size.x, pass_button.size.y]}
	Prefs.live().choose_aspect("auto")
	root.size = WIDE
	await _settle()
	if not await _tap("ConfirmAction"):
		return false
	var hit: Array = _events("damage")
	var impact := _app.find_child("HitFx", true, false) as AudioStreamPlayer
	if not _ok(hit.size() == 2 and hit[1].actor == 0 and hit[1].target == 1 and hit[1].nature == "fire"
			and _view().players[1].hp == 3 and _session._kernel._discard.has(9) and not _view().has("fire_reveal")
			and _has_card(_session._kernel.view_for(1).hand, 77) and _table._fire_nodes.has(1)
			and _table._fire_nodes[1].visible and impact.playing
			and impact.stream.resource_path.ends_with("/fire_attack/raw_hit_huo.mp3"),
			"exact discard enables elemental damage and original fire CSB/audio on the recipient"):
		return false
	var node: Node2D = _table._fire_nodes[1]
	var player := node.get_node("AnimationPlayer") as AnimationPlayer
	var deadline := Time.get_ticks_msec() + 600
	while player.current_animation_position < 0.33 and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _ok(node.visible and player.current_animation_position >= 0.33
			and player.get_animation(&"fire").length > 0.93, "authored animation advances on the rendered clock"):
		return false
	return await _capture("03-actual-fire-impact.png")


func _has_card(cards: Array, id: int) -> bool:
	return cards.any(func(card: Dictionary) -> bool: return int(card.id) == id)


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
	var disk := FileAccess.get_file_as_string(_session.fire_attack_replay_path)
	var record: Dictionary = JSON.parse_string(disk) if not disk.is_empty() else {}
	if not _ok(Replay.validate_replay(record, false).ok and record.ruleset == C.PC_FIRE_ATTACK_RULESET,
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
	var v := _view()
	return _ok(v.replay and not v.playing and int(v.replay_index) == proof_step and v.decision.is_empty()
		and _events("fire_show").size() == 2 and _events("damage").size() == 2 and _table._fire_nodes.is_empty()
		and not v.has("fire_reveal") and int(v.players[1].hp) == 3
		and FileAccess.get_file_as_string(_session.fire_attack_replay_path) == disk,
		"paused replay preserves the two public reveals and fire damage without re-triggering the effect")


func _remote(seat: int, action: String, material := -1, target := -1) -> bool:
	var view: Dictionary = _session._kernel.view_for(seat)
	for op: Dictionary in view.decision.get("options", []):
		if (op.action == action and (material < 0 or op.card == material) and (target < 0 or op.target == target)):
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
		push_error("FIRE ATTACK LIVE FAIL [%d] %s" % [_checks, message])
		quit(1)
	return value
