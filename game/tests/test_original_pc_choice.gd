extends SceneTree
## Real viewport input, renderer readback, and MatchSession's normal AI timer.
## The test picks a policy for later turns, but executes every local command through the UI.

const Scene := preload("res://presentation/original_pc/live/choice_lab.tscn")
const SourceScene := preload("res://presentation/original_pc/live/choice_source_layout.tscn")
const HandScene := preload("res://presentation/original_pc/live/choice_source_hand.tscn")
const Lab := preload("res://presentation/original_pc/live/choice_lab.gd")
const Seats := preload("res://presentation/original_pc/live/identity_seat_layout.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const C := preload("res://content/identity_catalog.gd")
const Session := preload("res://application/match_session.gd")
const BASE := Vector2i(1334, 750)
const SEED := 94
const FIRST_CARD := 29
const FIRST_HIT := "use:29:1:sha:"
const FINAL_HASH := "3ca78bbd2cca736ff081cb228fb382ef290aa4d6ca4caf0fef850e6cf87d01d6"
const FINAL_EVENTS_HASH := "92216760596a4fa567b07668a4e8af0a84a1c399c21e2541500805b8aeb3cffe"
var _lab: Lab
var _session: Session
var _output := ""
var _events: Array[Dictionary] = []
var _fx_events: Array[Vector2i] = []
var _storage_errors := PackedStringArray()
var _checks := 0
var _captures := 0
var _gui_local := 0
var _responsive: Array[Dictionary] = []
var _use_source_seats := false
var _use_source_hand := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_output = arg.trim_prefix("--capture-dir=")
	if not _expect("--isolated-prefs" in OS.get_cmdline_user_args() and _output.is_absolute_path()
			and DirAccess.dir_exists_absolute(_output) and DirAccess.get_files_at(_output).is_empty()
			and DirAccess.get_directories_at(_output).is_empty(), "fresh output directory"):
		return
	if not _expect(DisplayServer.get_name().to_lower() != "headless", "real window required"):
		return
	root.unresizable = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = BASE
	_use_source_hand = "--source-hand" in OS.get_cmdline_user_args()
	_use_source_seats = _use_source_hand or "--source-seats" in OS.get_cmdline_user_args()
	var scene := HandScene if _use_source_hand else (SourceScene if _use_source_seats else Scene)
	_lab = scene.instantiate() as Lab
	_lab.auto_start = false
	root.add_child(_lab)
	_session = _lab.session
	_session.replay_path = _output.path_join("identity-live-replay.json")
	_session.presentation_events.connect(func(batch: Array[Dictionary], _view: Dictionary) -> void: _events.append_array(batch))
	_session.storage_error.connect(func(message: String) -> void: _storage_errors.append(message))
	_lab.sha_presented.connect(func(seq: int, actor: int) -> void: _fx_events.append(Vector2i(seq, actor)))

	await _layout_frame()
	await _click(_control("Start"))
	var first := _session.current_view()
	var initial_context := _lab._context()
	if not _expect(first.seed == SEED and first.decision.kind == "play" and not first.replay,
			"Start opens a normal seed 94 match without an injected setup"):
		return
	if _use_source_seats:
		# Independent values read from the SgsConfig p00 table at reference size.
		var recorded := PackedVector2Array([Vector2(1236.5, 281.5), Vector2(667, 136.5), Vector2(97.5, 281.5)])
		if not _expect(_lab.use_source_seats and Seats.reference_centers(Rect2(Vector2.ZERO, Vector2(BASE)), 1.0) == recorded,
				"uses SgsConfig [2, 5, 8], not the standalone layout demo"):
			return
		var inset := Seats.reference_centers(Rect2(26, 15, 1260, 708), 1.0)
		if not _expect(inset == PackedVector2Array([Vector2(1188.5, 296.5), Vector2(656, 151.5), Vector2(123.5, 296.5)]),
				"source geometry uses the usable table rectangle, not hard-coded window coordinates"):
			return
		for i in range(recorded.size()):
			if not _expect(_source_center(i + 1).distance_to(recorded[i]) <= 0.1, "exact nominal seat %d center" % (i + 1)):
				return
		if not _check_source_geometry(Rect2(Vector2.ZERO, Vector2(BASE))):
			return
	# The viewer can see the protagonist's public role only. Other roles and cards must stay hidden.
	for p: Dictionary in first.players:
		if not _expect((p.id == 0 or p.role.is_empty()) and not p.has("hand"), "only viewer-authorized projection"):
			return
		var role: Sprite2D = _seat(int(p.id)).get_node("PortraitPanel/FrameOrigin/Role")
		if not _expect(role.texture.resource_path.get_file() == ("game_figure_zhu.png" if int(p.id) == 0 else "game_figure_unknow.png"),
				"visible badge uses the filtered role"):
			return

	await _click(_card(FIRST_CARD))
	if not _expect(_target(1).visible and not _target(2).visible and _target(3).visible
			and _control("Confirm").disabled, "offer only legal targets for the material"):
		return
	_pointer(_seat(2).get_global_transform() * Vector2(90, 113))
	if not _expect(_control("Confirm").disabled and _session.current_view() == first, "ineligible seat has no input effect"):
		return
	_key(KEY_ESCAPE)
	if not _expect(_session.current_view() == first and _lab._selection.material == -1 and _fx_events.is_empty(),
			"Escape clears the choice without submitting or starting the animation"):
		return
	await _click(_card(FIRST_CARD))
	await _click(_target(1))
	await _click(_control("ClearSelection"))
	if not _expect(_session.current_view() == first and not _target(1).visible
			and root.gui_get_focus_owner() == _card(FIRST_CARD), "clear is not pass; selection focus restored"):
		return

	# Transfer the captured context through reopening the exact same initial request.
	await _click(_card(FIRST_CARD))
	await _click(_target(1))
	var confirm_pos := _center(_control("Confirm"))
	await _click_corner()
	if not _expect(_lab.get_node("Surface/Shade").visible and root.gui_get_focus_owner() == _lab.get_node("%Resume"),
			"corner opens menu and focuses its primary action"):
		return
	_pointer((_corner().get_node("Icon") as Sprite2D).global_position)
	if not _expect(_lab.get_node("Surface/Shade").visible, "corner ignores a repeat during its rotation"):
		return
	# Confirm can lie behind a real menu button at some table heights.
	# Probe an underlying live control behind the shade, not the menu itself.
	var popup: Control = _lab.get_node("Surface/Shade/MenuPanel")
	var blocked_point := confirm_pos
	if popup.get_global_rect().has_point(blocked_point):
		blocked_point = _center(_target(3))
	if not _expect(not popup.get_global_rect().has_point(blocked_point), "blocked pointer probe outside modal controls"):
		return
	_pointer(blocked_point)
	for index in range(6):
		_key(KEY_TAB)
		var focused := root.gui_get_focus_owner()
		if not _expect(focused != null and (_lab.get_node("Surface/Shade").is_ancestor_of(focused) or focused == _corner()),
				"Tab remains in modal or close control"):
			return
	if not _expect(_session.current_view() == first and not _lab._submit(initial_context, FIRST_HIT),
			"modal blocks both underlying pointer and delayed commit"):
		return
	await create_timer(0.33).timeout
	if not await _capture("02-corner-menu.png", BASE):
		return
	_key(KEY_ESCAPE)
	if not _expect(not _lab.get_node("Surface/Shade").visible and root.gui_get_focus_owner() == _corner()
			and _lab._selection.target == 1, "Escape restores corner focus, without erasing the table selection"):
		return
	await _click_corner()
	_key(KEY_ENTER)
	if not _expect(not _lab.get_node("Surface/Shade").visible and _session.current_view() == first,
			"focused Resume follows the native Enter path"):
		return
	await create_timer(0.31).timeout
	await _click_corner()
	await _click(_lab.get_node("%Restart") as Button)
	if not _expect(_session.current_view() == first and _lab._context().y == initial_context.y
			and _lab._context().z == initial_context.z and not _lab._submit(initial_context, FIRST_HIT),
			"old generation cannot submit even when request and revision are reused"):
		return
	if not _expect(not _session.local_choice(first.decision.request_id, first.decision.revision, "not-an-option"),
			"authority rejects a fabricated option"):
		return
	if not _expect(_events.size() == first.events.size() * 2
			and _events.slice(first.events.size()) == first.events, "new scope publishes the initial public events once"):
		return
	_events = _events.slice(first.events.size())

	# Ordinary Sha hits: the authority emits both use and damage before any animation ends.
	await _click(_card(FIRST_CARD))
	await _click(_target(1))
	if not await _capture("01-selected-sha.png", BASE):
		return
	var live_context := _lab._context()
	var confirm := _center(_control("Confirm"))
	_mouse(confirm, true)
	if not _expect(_session.current_view() == first and _fx_events.is_empty(), "press alone does not commit"):
		return
	_mouse(confirm, false)
	_gui_local += 1
	var hit_view := _session.current_view()
	var use := _find_from(first.events.back().seq, "use", 0, 1, "sha")
	var damage := _find_from(first.events.back().seq, "damage", 0, 1, "sha")
	if not _expect(not use.is_empty() and not damage.is_empty() and int(damage.seq) > int(use.seq)
			and hit_view.players[1].hp == first.players[1].hp - 1 and not _has_card(FIRST_CARD)
			and _fx_events == [Vector2i(int(use.seq), 0)] and _fx_at_actor(0),
			"accepted Sha consumed, damaged target, and fired one effect on actor 0"):
		return
	if not _expect(not _lab._submit(live_context, FIRST_HIT) and not _session.local_choice(live_context.y, live_context.z, FIRST_HIT)
			and hit_view == _session.current_view() and _fx_events.size() == 1, "duplicate commit is inert at both boundaries"):
		return
	if not await _capture("03-sha-hit.png", BASE):
		return
	_session.set_fast(true)
	var current := await _next_local_or_end()
	while not current.is_empty() and current.winner.is_empty() and current.decision.kind != "dodge":
		if not await _choose_gui(current, Ai.pick(current)):
			return
		current = await _next_local_or_end()
	if not _expect(not current.is_empty() and current.decision.get("kind") == "dodge"
			and current.decision.source == 2, "AI really challenges local player with Sha"):
		return
	var reply: Dictionary = Ai.pick(current)
	var incoming: Dictionary = _find_from(int(use.seq), "use", 2, 0, "sha")
	if not _expect(reply.action == "respond" and reply.effective == "shan" and not incoming.is_empty(),
			"the response is actually an offered Shan"):
		return
	var local_hp := int(current.players[0].hp)
	await _click(_card(reply.card))
	if not _expect(_control("Confirm").text == "打出闪" and _control("Pass").visible
			and _session.current_view() == current, "response and explicit pass are separate from selection"):
		return
	if not await _check_size(Vector2i(1024, 768), "04-response-4x3.png"):
		return
	if not await _check_size(Vector2i(1680, 720), "05-response-21x9.png"):
		return
	if not await _check_size(Vector2i(540, 760), "08-response-narrow.png"):
		return
	if _use_source_seats and not await _check_size(Vector2i(1920, 540), "11-response-32x9.png"):
		return
	root.size = Vector2i(1680, 720)
	await _layout_frame()
	_key(KEY_ESCAPE)
	if not _expect(_session.current_view() == current and _control("Confirm").disabled, "response Escape does not pass"):
		return
	if not await _choose_gui(current, reply):
		return
	if not _expect(_session.current_view().revision > current.revision
			and (_session.current_view().decision.is_empty() or _session.current_view().decision.request_id != current.decision.request_id),
			"response closes its request before the FX is needed"):
		return
	var answered := _session.current_view()
	var response := _find_from(int(incoming.seq), "respond", 0, 2, "shan")
	if not _expect(not response.is_empty() and _find_from(int(incoming.seq), "damage", 2, 0, "sha").is_empty()
			and int(answered.players[0].hp) == local_hp and not _has_card(reply.card), "local Shan consumes the card and prevents the hit"):
		return
	current = await _next_local_or_end()
	while not current.is_empty() and current.winner.is_empty():
		if not await _choose_gui(current, Ai.pick(current)):
			return
		current = await _next_local_or_end()
	if not _expect(not current.is_empty() and current.winner == "lord" and current.revision == 33 and _storage_errors.is_empty(),
			"real AI and GUI local commands finish identity match"):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(_session.replay_path))
	if not _expect(data is Dictionary and Replay.validate_replay(data, false).ok
			and data.hash == FINAL_HASH and data.setup == {} and data.commands.size() == 33, "normal completed replay without fixtures"):
		return
	if not _expect(_fx_matches_use(_events, _fx_events), "live effect stream is exactly the accepted uses of Sha"):
		return
	var live_events := _events.duplicate(true)
	var live_fx := _fx_events.duplicate()
	var live_final := _project_final(current)
	var live_record: String = FileAccess.get_sha256(_session.replay_path)
	var event_hash := JSON.stringify(live_events, "", true, true).sha256_text()
	if not _expect(live_events.size() == 91 and event_hash == FINAL_EVENTS_HASH
			and data.commands.filter(func(cmd: Dictionary) -> bool: return int(cmd.actor) == 0).size() == _gui_local,
			"record proves every local GUI command and the full accepted event trace"):
		return

	# Load the real replay from the menu. Step all commands through the same viewport.
	await _click_corner()
	_events.clear()
	_fx_events.clear()
	await _click(_lab.get_node("%Replay") as Button)
	var replay := _session.current_view()
	if not _expect(replay.replay and replay.decision.is_empty() and replay.replay_index == 0
			and not _target(1).visible and _card(FIRST_CARD).disabled and _hidden_fx(),
			"loading the replay clears prior selection/FX and disables live input"):
		return
	await _click(_card(FIRST_CARD))
	if not _expect(_session.current_view() == replay and _lab._selection.material == -1,
			"replay hand cannot submit"):
		return
	await _click(_control("ReplayStep"))
	if not _expect(_session.current_view().replay_index == 1 and _fx_at_actor(0), "native step plays source actor's Sha"):
		return
	if not await _capture("06-replay-step.png", Vector2i(1680, 720)):
		return
	for i in range(1, int(replay.replay_size)):
		await _click(_control("ReplayStep"))
		if not _expect(int(_session.current_view().replay_index) == i + 1, "step applies exactly one command"):
			return
	var played := int(_session.current_view().replay_index)
	var replay_ok := (_events == live_events and _fx_events == live_fx
		and _project_final(_session.current_view()) == live_final
		and FileAccess.get_sha256(_session.replay_path) == live_record)
	if not _expect(replay_ok, "identical entire event sequence, FX routing, terminal public snapshot and unchanged recording"):
		return
	if not await _capture("09-replay-result.png", Vector2i(1680, 720)):
		return

	# Same material, different target: the opposing AI dodges. Also test leaving during a live effect.
	await _click_corner()
	_events.clear()
	_fx_events.clear()
	_session.set_fast(false)
	await _click(_lab.get_node("%Restart") as Button)
	if not await _check_size(Vector2i(960, 540), "07-compact.png"):
		return
	await _click(_card(FIRST_CARD))
	await _click(_target(3))
	await _click(_control("Confirm"))
	var dodge_att := _find_from(0, "use", 0, 3, "sha")
	if not _expect(not dodge_att.is_empty() and _fx_at_actor(0)
			and int(_session.current_view().waiting_for) == 3, "different target opens real AI dodge window"):
		return
	current = await _next_local_or_end()
	var enemy_reply := _find_from(int(dodge_att.seq), "respond", 3, 0, "shan")
	if not _expect(not current.is_empty() and not enemy_reply.is_empty()
			and current.players[3].hp == first.players[3].hp and int(current.players[3].hand_count) == int(first.players[3].hand_count) - 1
			and _find_from(int(dodge_att.seq), "damage", 0, 3, "sha").is_empty(), "AI Shan prevents hit on seat 3"):
		return
	if not await _capture("10-ai-shan.png", Vector2i(960, 540)):
		return

	await _click_corner()
	await _click(_lab.get_node("%Restart") as Button)
	await _click(_card(FIRST_CARD))
	await _click(_target(3))
	# Let the corner's 0.3 s guard elapse before starting the pending AI timer.
	await create_timer(0.31).timeout
	_pointer(_center(_control("Confirm")))
	if not _expect(_fx_at_actor(0) and int(_session.current_view().waiting_for) == 3, "cleanup starts with outstanding AI and an active effect"):
		return
	await _click_corner()
	if not _expect(_lab.get_node("Surface/Shade").visible and int(_session.current_view().waiting_for) == 3,
			"cleanup menu is open before the scheduled AI response"):
		return
	await _click(_lab.get_node("%Leave") as Button)
	var event_count := _events.size()
	var fx_count := _fx_events.size()
	await create_timer(0.55).timeout
	if not _expect(_session.current_view().is_empty() and _lab._selection.material == -1 and _hidden_fx()
			and _events.size() == event_count and _fx_events.size() == fx_count
			and FileAccess.get_sha256(_session.replay_path) == live_record,
			"leaving kills the pending timer and FX, with no late events or changes to the recording"):
		return

	var handle := FileAccess.open(_output.path_join("choice-test.json"), FileAccess.WRITE)
	if not _expect(handle != null, "write evidence"):
		return
	handle.store_string(JSON.stringify({
		"status": "PASS", "engine": Engine.get_version_info().string, "display": DisplayServer.get_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "adapter": RenderingServer.get_video_adapter_name(),
		"assertions": _checks, "captures": _captures, "seed": SEED, "hero": "guanyu", "commands": data.commands.size(),
		"local_gui_commands_in_recording": _gui_local, "winner": live_final[2],
		"sha_hit": use, "damage": damage, "incoming": incoming, "local_shan": response, "ai_shan": enemy_reply,
		"replay_state_hash": data.hash, "replay_file_sha256": live_record, "full_public_event_count": live_events.size(),
		"full_public_event_sha256": event_hash,
		"fx_events": live_fx.map(func(entry: Vector2i) -> Array: return [entry.x, entry.y]),
		"replay_equals_live": replay_ok, "viewport_sizes": _responsive,
		"original_client_run": false, "uses_fixture": false, "source_seats": _use_source_seats, "source_hand": _use_source_hand,
	}, "  ") + "\n")
	handle.close()
	print("ORIGINAL_PC_CHOICE PASS: %d assertions · %d live local GUI commands · %d/%d replay · %d events" % [
		_checks, _gui_local, played, data.commands.size(), live_events.size()])
	quit(0)


func _choose_gui(view: Dictionary, op: Dictionary) -> bool:
	if not _expect(not op.is_empty(), "auto policy selects an actually offered option"):
		return false
	var context := _lab._context()
	if int(op.card) >= 0:
		var tile := _card(op.card)
		if not _expect(is_instance_valid(tile) and not tile.disabled, "card material exists and is enabled: %s" % op.id):
			return false
		if _lab._selection.material != int(op.card):
			await _click(tile)
		var key := "%s:%s:%s" % [op.action, op.effective, op.skill]
		if key != _lab._selection.variant:
			var variant: Button = _lab._variant_buttons.get(key)
			if not _expect(is_instance_valid(variant), "virtual card variant available"):
				return false
			await _click(variant)
		if op.action == "use" and int(op.target) != int(view.viewer):
			await _click(_target(op.target))
		if not _expect(_lab._selection.confirm_option() == op.id, "exact option selected by pointer: %s" % op.id):
			return false
		await _click(_control("Confirm"))
	else:
		await _click(_control(String(op.action).capitalize().replace(" ", "")))
	_gui_local += 1
	return _expect(_lab._context() != context and int(_session.current_view().revision) > int(view.revision),
		"pointer committed one accepted choice: %s" % op.id)


func _next_local_or_end() -> Dictionary:
	var deadline := Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < deadline:
		var view := _session.current_view()
		if not view.is_empty() and (not view.winner.is_empty() or not view.decision.is_empty()):
			await _layout_frame()
			return _session.current_view()
		await process_frame
	_expect(false, "timed out waiting for real AI timer to progress")
	return {}


func _project_final(view: Dictionary) -> Array:
	return [view.players, view.hand, view.winner, view.round, view.revision, view.deck_count, view.discard_count]


func _fx_matches_use(events: Array[Dictionary], fx: Array[Vector2i]) -> bool:
	var expected: Array[Vector2i] = []
	var last := 0
	for e: Dictionary in events:
		if int(e.seq) <= last:
			return false
		last = int(e.seq)
		if e.kind == "use" and e.card == "sha":
			expected.append(Vector2i(e.seq, e.actor))
	return expected == fx


func _find_from(seq: int, kind: String, actor: int, target: int, card: String) -> Dictionary:
	for e: Dictionary in _events:
		if (int(e.seq) > seq and e.kind == kind and int(e.get("actor", -1)) == actor
				and int(e.get("target", -1)) == target and e.get("card") == card):
			return e
	return {}


func _has_card(id: int) -> bool:
	return _session.current_view().hand.any(func(card: Dictionary) -> bool: return int(card.id) == id)


func _seat(i: int) -> Control:
	return _lab.get_node("Surface/Table/Actors/Seat%d" % i) as Control


func _target(i: int) -> Button:
	return _seat(i).get_node("Target") as Button


func _source_center(i: int) -> Vector2:
	return _seat(i).get_global_transform() * Lab.PLAYER_IMAGE_CENTER


func _card(id: int) -> Button:
	return _lab.get_node_or_null("%%Hand/Hand_%d" % id) as Button


func _control(key: String) -> Button:
	return _lab.get_node_or_null("%Actions/" + key) as Button


func _corner() -> Button:
	return _lab.get_node("Surface/Corner") as Button


func _fx_at_actor(actor: int) -> bool:
	var fx: Node2D = _lab.get_node("Surface/Table/Effects/Sha%d" % actor)
	return fx.visible and fx.global_position.distance_to(_seat(actor).get_global_transform() * Lab.PLAYER_IMAGE_CENTER) < 0.01


func _hidden_fx() -> bool:
	for fx: Node2D in _lab.get_node("Surface/Table/Effects").get_children():
		if fx.visible:
			return false
	return true


func _click_corner() -> void:
	var icon: Sprite2D = _corner().get_node("Icon")
	_pointer(icon.global_position)
	await _layout_frame()


func _click(button: Button) -> void:
	if not _expect(is_instance_valid(button), "real control to click"):
		return
	var scroll := _lab.get_node("%HandScroll") as ScrollContainer
	if scroll.is_ancestor_of(button) and not scroll.get_global_rect().has_point(_center(button)):
		scroll.ensure_control_visible(button)
		await _layout_frame()
	_pointer(_center(button))
	await _layout_frame()


func _center(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func _pointer(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	_mouse(at, true)
	_mouse(at, false)


func _mouse(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(event, true)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = down
		root.push_input(key, true)


func _layout_frame() -> void:
	await process_frame
	await process_frame


func _check_size(dimensions: Vector2i, name: String) -> bool:
	root.size = dimensions
	await _layout_frame()
	var viewport := Rect2(Vector2.ZERO, Vector2(dimensions))
	var hand: Control = _lab.get_node("Surface/Table/HandPanel")
	var hand_bounds := hand.get_global_rect()
	var action: Control = _lab.get_node("%Actions")
	if not _expect(viewport.encloses(hand_bounds) and viewport.encloses(action.get_global_rect())
			and not hand_bounds.intersects(action.get_global_rect()), "hand and actions inside viewport and not overlapping"):
		return false
	for i in range(4):
		var panel: Control = _seat(i).get_node("PortraitPanel")
		if not _expect(viewport.encloses(panel.get_global_rect()) and not panel.get_global_rect().intersects(hand_bounds)
				and not panel.get_global_rect().intersects(action.get_global_rect()), "viewport seat %d clear of input lanes" % i):
			return false
	var corner_icon := _corner().get_node("Icon") as Sprite2D
	if not _expect(viewport.has_point(corner_icon.global_position), "corner remains within viewport"):
		return false
	var row := {"size": [dimensions.x, dimensions.y], "capture": name}
	if _use_source_seats:
		if not _check_source_geometry(viewport):
			return false
		row.seat_centers = range(1, 4).map(func(i: int) -> Array:
			var at := _source_center(i)
			return [at.x, at.y])
	_responsive.append(row)
	return await _capture(name, dimensions)


func _check_source_geometry(viewport: Rect2) -> bool:
	var right := _source_center(1)
	var top := _source_center(2)
	var left := _source_center(3)
	var right_panel: Control = _seat(1).get_node("PortraitPanel")
	var left_panel: Control = _seat(3).get_node("PortraitPanel")
	var top_panel: Control = _seat(2).get_node("PortraitPanel")
	var corner_hit := _corner().get_global_rect().intersection(viewport)
	var centers_ok := (left.x < top.x and top.x < right.x and top.y < left.y and top.y < right.y
		and absf(top.x - viewport.get_center().x) < 0.1 and absf(left.y - right.y) < 0.1)
	var no_overlap := (not right_panel.get_global_rect().intersects(corner_hit)
		and not right_panel.get_global_rect().intersects(top_panel.get_global_rect())
		and not left_panel.get_global_rect().intersects(top_panel.get_global_rect()))
	return (_expect(centers_ok, "right/top/left order retained after fitting")
		and _expect(no_overlap, "corner and opposing seat hit zones stay disjoint"))


func _capture(name: String, dimensions: Vector2i) -> bool:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if not _expect(frame != null and frame.get_size() == dimensions and frame.save_png(_output.path_join(name)) == OK,
			"Windows framebuffer capture: " + name):
		return false
	_captures += 1
	return true


func _expect(ok: bool, detail: String) -> bool:
	_checks += 1
	if not ok:
		push_error("ORIGINAL_PC_CHOICE FAIL [%d]: %s" % [_checks, detail])
		quit(1)
	return ok
