extends SceneTree
## FrontShell's production Army8 board, real kernel requests and input; no mock battle state.

const Front := preload("res://presentation/original_pc/front/front_shell.gd")
const App := preload("res://presentation/original_pc/front/demo_match.gd")
const Table := preload("res://presentation/original_pc/table/table.gd")
const Seat := preload("res://presentation/original_pc/table/seat.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Session := preload("res://application/match_session.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Replay := preload("res://rules/replay_codec.gd")
const BASE := Vector2i(1334, 750)
const WIDE := Vector2i(1680, 720)
const SEED := 278
const TAO_SHA := "a1be7f2a51c5d7792efeea226de27988ce492636612169d7dd0e276617d1e194"
const HEROES := ["guanyu", "zhangfei", "caocao", "ganning", "zhaoyun", "huangyueying", "simayi", "daqiao"]
const ROLES := ["zhu", "fan", "zhong", "nei", "fan", "fan", "zhong", "fan"]

var _front: Front
var _demo: App
var _table: Table
var _session: Session
var _sim: Session.Kernel
var _out := ""
var _checks: Array[Dictionary] = []
var _captures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out)
			and DirAccess.get_files_at(_out).is_empty() and DirAccess.get_directories_at(_out).is_empty(),
			"Windows live renderer and fresh isolated directory"):
		quit(2)
		return
	root.size = BASE
	_front = Front.new()
	_front.accounts.base = _out.path_join("local-test-accounts")
	root.add_child(_front)
	_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var deadline := Time.get_ticks_msec() + 5000
	while _front.state != "welcome" and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _check(_front.state == "welcome" and _front.accounts.login("rescue-fixture", "local isolated test"),
			"production front has an isolated local profile"):
		_finish()
		return
	var prefs := Prefs.live()
	prefs.bind_demo_account(_front.accounts)
	prefs.choose_aspect("auto")
	prefs.choose_motion("full")
	prefs.choose_response_preselection(false)
	prefs.choose_card_slide(true)
	for bus in ["music", "voice", "effects"]:
		prefs.choose_audio_level(bus, 0)
	_front._play("army8")
	_demo = _front._board as App
	if not _check(_demo != null, "production Army demo host"):
		_finish()
		return
	_session = _demo.get_node("MatchSession") as Session
	_session.changed.connect(func(_view_at: Dictionary) -> void: _session._timer.stop.call_deferred())
	if not await _drop_peach(false) or not await _drop_peach(true) \
			or not await _remote_victim(true) or not await _self_victim(false) or not await _self_victim(true) \
			or not await _remote_victim(false) \
			or not await _no_peaches():
		_finish()
		return
	_finish()


func _new_round(victim: int, peaches: Dictionary) -> bool:
	var cards: Array = []
	for i in 84:
		cards.append(["spade", 7, "sha"])
	for id: int in peaches:
		cards[id] = ["heart", peaches[id], "tao"]
	var hp := [4, 4, 4, 4, 4, 4, 4, 4]
	hp[victim] = 1
	_sim = Session.Kernel.new()
	if not _check(_sim.start_military_identity(SEED, HEROES[0], Army.EIGHT,
			{"heroes": HEROES, "roles": ROLES, "hp": hp, "deck": cards}), "fixed ordinary Army8 deal accepted"):
		return false
	for i in 36:
		var who := _sim.waiting_seat()
		if who == 0 and _current(who).get("kind") == "play":
			_demo._new_table()
			_table = _demo._table as Table
			_session._begin_live(_sim, Army.EIGHT)
			await _frames()
			var deadline := Time.get_ticks_msec() + 3000
			while _table.get_node_or_null("SourceOpening") != null and Time.get_ticks_msec() < deadline:
				await process_frame
			return true
		if not _other(who, ["pass"]):
			return false
	return _check(false, "first normal play phase reached")


func _drop_peach(stale: bool) -> bool:
	root.size = WIDE if stale else BASE
	Prefs.live().choose_motion("full")
	if not await _new_round(1, {1: 4, 8: 5}) or not await _tap(_table, "Hand_0") \
			or not await _tap(_table, "Seat_1") or not await _tap(_table, "ConfirmAction"):
		return false
	var decision := _view().decision as Dictionary
	var offered: Array = decision.get("options", []).filter(func(op: Dictionary) -> bool:
		return int(op.card) == 1 and op.action == "respond" and op.effective == "tao" and op.skill.is_empty())
	var victim := _seat(1)
	await _settle_paint(func() -> bool: return victim.rescue_mark.visible)
	if not _check(decision.get("kind") == "rescue" and decision.target == 1 and decision.actor == 0
			and offered.size() == 1 and offered[0].target == -1 and victim.rescue_mark.visible,
			"ordinary cross-seat rescue: target is on the live request, not its physical Peach option"):
		return false
	var sent: Array[Array] = []
	_table.choice_requested.connect(func(id: int, revision: int, option: String) -> void:
		sent.append([id, revision, option]))
	var before: int = _sim.replay_record().commands.size()
	var actor_hp := int(_view().players[0].hp)
	if not await _tap(_table, "Hand_1"):
		return false
	var confirm := _table.find_child("ConfirmAction", true, false) as Button
	var tile := _table.find_child("Hand_1", true, false) as Tile
	if not _check(tile != null and confirm != null and not confirm.disabled
			and _table._selected_id == 1 and sent.is_empty() and _sim.replay_record().commands.size() == before,
			"clicking Peach enables the real Confirm without spending the card"):
		return false

	var start := _drag_hand_press(tile)
	var drag := _table._card_drag
	if not _check(is_instance_valid(drag) and is_instance_valid(drag.use_zone) and not drag.visible,
			"the current rescue Peach arms the real drop area but leaves it hidden until movement"):
		_drag_button(start, false)
		return false
	var zone := drag.use_zone
	var host := _table.get_global_transform_with_canvas()
	var extent := Vector2(861, 245) * (_table.size / Vector2(BASE)).min(Vector2.ONE)
	if not _check(zone.drop_area.size.is_equal_approx(extent), "rescue reuses the native use area at this viewport"):
		return false
	var center := zone.drop_area.get_center()
	var miss := Vector2(zone.drop_area.position.x - 22.0, center.y)
	if not stale:
		_drag_motion(host * miss, MOUSE_BUTTON_MASK_LEFT)
		await _frames()
		if not _check(zone.visible and zone._idle.visible and not zone.in_area and tile._drag_detached,
				"the actual Peach print detaches and follows the pointer outside the zone"):
			return false
		_drag_button(host * miss, false)
		await _frames()
		if not _check(not zone.visible and not tile._drag_detached and _table._selected_id == 1
				and _sim.replay_record().commands.size() == before and sent.is_empty(),
				"release outside returns the same selected Peach without a command"):
			return false
		_drag_hand_press(tile)

	_drag_motion(host * center, MOUSE_BUTTON_MASK_LEFT)
	await _frames()
	if not _check(zone.visible and zone.in_area and zone._hot.visible and not zone._idle.visible
			and tile._drag_detached and victim.rescue_mark.visible and sent.is_empty()
			and _table._layout_seats.all(func(seat: Seat) -> bool: return seat._drag_target == Seat.DragTarget.NONE),
			"lit 861x245 drop area presents no manually selectable seats and never commits on hover"):
		return false
	if stale:
		if not _other(0, ["pass"]):
			return false
		_session._publish()
		await _frames()
		var remote := _current(2)
		_drag_button(host * center, false)
		await _frames()
		return _check(remote.get("kind") == "rescue" and remote.request_id != decision.request_id
			and remote.target == 1 and not zone.visible and sent.is_empty()
			and _sim.replay_record().commands.size() == before + 1 and _view().players[1].hp == 0,
			"an expired held drag cannot submit into the next rescuer's request")

	var cancel := InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	root.push_input(cancel, true)
	await _frames()
	_drag_button(host * center, false)
	await _frames()
	if not _check(_view().decision == decision and _sim.replay_record().commands.size() == before
			and sent.is_empty() and not tile._drag_detached and not zone.visible and _table._selected_id == 1,
			"Escape cancels the drag, preserving the existing draft and making its release inert"):
		return false
	_drag_hand_press(tile)
	_drag_motion(host * center, MOUSE_BUTTON_MASK_LEFT)
	await _frames()
	await _capture("08-remote-rescue-peach-lit.png")
	_drag_button(host * center, false)
	_drag_button(host * center, false)
	await _frames()
	await _settle_paint(func() -> bool: return not victim.rescue_mark.visible)
	var exact: Array = _view().events.filter(func(event: Dictionary) -> bool:
		return (event.kind == "respond" and event.actor == 0 and event.card == "tao" and event.target == 1
			and int(event.get("shown", {}).get("id", -1)) == 1))
	if not _check(sent == [[decision.request_id, decision.revision, offered[0].id]]
			and exact.size() == 1 and _sim.replay_record().commands.size() == before + 1
			and _view().players[1].alive and _view().players[1].hp == 1 and _view().players[0].hp == actor_hp
			and not victim.rescue_mark.visible and not zone.visible and _sim.audit_zones().is_empty()
			and Replay.validate_replay(_sim.replay_record()).ok,
			"one release (including duplicate delivery) consumes only the offered Peach, saves only its request target and keeps replay valid",
			{"sent": sent, "matching_events": exact.size(), "actor_hp": _view().players[0].hp,
				"target_hp": _view().players[1].hp, "commands_before": before,
				"commands_after": _sim.replay_record().commands.size()}):
		return false
	await _capture("09-remote-rescue-peach-accepted.png")
	return true


func _drag_hand_press(tile: Tile) -> Vector2:
	var point := tile.get_global_rect().get_center()
	point.x = tile.get_global_rect().position.x + 12.0
	_drag_motion(point, 0)
	_drag_button(point, true)
	return point


func _drag_motion(point: Vector2, buttons: MouseButtonMask) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.button_mask = buttons
	root.push_input(event, true)


func _drag_button(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	root.push_input(event, true)


func _remote_victim(save: bool) -> bool:
	root.size = BASE
	Prefs.live().choose_motion("full")
	if not await _new_round(1, {1: 4, 8: 5}):
		return false
	var seat := _seat(1)
	var mark := seat.rescue_mark
	var player := mark.get_node("Aura/AnimationPlayer") as AnimationPlayer
	var visibility: Array[bool] = []
	mark.visibility_changed.connect(func() -> void: visibility.append(mark.is_visible_in_tree()))
	var started := [0]
	player.animation_started.connect(func(name_at: StringName) -> void:
		if name_at == &"ask_aura":
			started[0] += 1)
	if not _check(not mark.visible and _view().players[1].hp == 1, "one HP is not a rescue visual") \
			or not await _tap(_table, "Hand_0") or not await _tap(_table, "Seat_1") \
			or not await _tap(_table, "ConfirmAction"):
		return false
	var opened: Dictionary = _view().decision
	await _settle_paint(func() -> bool: return mark.visible)
	if not _check(opened.get("kind") == "rescue" and opened.target == 1 and _sim.waiting_seat() == 0
			and _view().players[1].hp == 0 and _view().players[1].alive and _view().players[1].role.is_empty()
			and mark.is_visible_in_tree() and player.is_playing() and not seat.paper._stamp.visible
			and not _seat(0).rescue_mark.visible, "real Slash opens a live rescue window only on the other victim"):
		return false
	if save and not _check(_geometry(seat, "other victim @ 1334x750"), "retail text inside the scaled other-seat portrait"):
		return false
	if save:
		var layer := mark.get_node("Aura/1") as Sprite2D
		var basis := layer.scale
		var seconds := player.current_animation_position
		await create_timer(0.19).timeout
		if not _check(player.current_animation_position != seconds and not basis.is_equal_approx(layer.scale)
				and _view().decision == opened, "the CSB-derived aura changes scale on the rendered clock",
				{"start_seconds": seconds, "end_seconds": player.current_animation_position}):
			return false
		await _capture("01-other-dying-1334x750.png")
		if not await _settings_roundtrip(seat, player):
			return false
	var starts_before: int = started[0]
	var command_count: int = _sim.replay_record().commands.size()
	_session._publish()
	await _frames()
	if not _check(_view().decision == opened and mark.visible and started[0] == starts_before
			and _sim.replay_record().commands.size() == command_count,
			"same-request publication keeps rescue and does not restart its aura or issue a command"):
		return false
	if not await _tap(_table, "Action_pass"):
		return false
	var remote := _current(2)
	if not _check(_sim.waiting_seat() == 2 and remote.get("kind") == "rescue" and remote.target == 1
			and remote.request_id != opened.request_id and _current(1).is_empty() and _view().decision.is_empty()
			and mark.visible and player.is_playing() and started[0] == starts_before and visibility == [true],
			"poll skips victim with no Peach, advances to a distinct remote rescuer without resetting the mark",
			{"from": opened.request_id, "to": remote.get("request_id"), "started": started[0], "visibility": visibility.duplicate()}):
		return false
	root.size = WIDE
	await _frames()
	if not _check(_geometry(seat, "remote rescuer polling @ 1680x720") and mark.visible and player.is_playing(),
			"same dying portrait stays anchored after resizing during remote-seat polling"):
		return false
	if save:
		await _capture("02-other-dying-1680x720-remote-rescuer.png")
	if not _other(2, ["respond"] if save else ["pass"], "tao" if save else "", 8 if save else -1):
		return false
	_session._publish()
	await _frames()
	await _settle_paint(func() -> bool: return not mark.visible and seat.paper._stamp.visible != save)
	var after: Dictionary = _view().players[1]
	if not _check(not mark.visible and not player.is_playing() and visibility == [true, false]
			and after.alive == save and after.hp == (1 if save else 0)
			and after.role == ("" if save else "fan") and seat.paper._stamp.visible != save
			and _sim.audit_zones().is_empty(), "healing or the final pass clears rescue; terminal death alone reveals the role",
			{"saved": save, "hp": after.hp, "role": after.role, "visibility": visibility}):
		return false
	await _capture("03-other-rescued.png" if save else "07-other-died-after-polling.png")
	return true


func _self_victim(drop: bool) -> bool:
	root.size = BASE
	Prefs.live().choose_motion("full")
	if not await _new_round(0, {0: 6}):
		return false
	if not await _tap(_table, "Action_end"):
		return false
	for i in 12:
		if _sim.waiting_seat() != 0:
			break
		if not _other(0, ["discard", "pass"], "", -1, -1, 0):
			return false
	if not _check(_sim.waiting_seat() == 1 and _current(1).get("kind") == "play",
			"legal advance from own turn to adjacent opponent"):
		return false
	var seat := _seat(0)
	var player := seat.rescue_mark.get_node("Aura/AnimationPlayer") as AnimationPlayer
	if not _other(1, ["use"], "sha", -1, 0):
		return false
	_session._publish()
	await _frames()
	await _settle_paint(func() -> bool: return seat.rescue_mark.visible)
	var self_ask: Dictionary = _view().decision
	if not _check(_sim.waiting_seat() == 0 and self_ask.get("kind") == "rescue" and self_ask.target == 0
			and _view().players[0].hp == 0 and _view().players[0].alive
			and seat.rescue_mark.visible and player.is_playing() and not _seat(1).rescue_mark.visible,
			"remote physical Slash opens self-rescue and keeps the other seat unmarked"):
		return false
	if not _check(_geometry(seat, "self @ 1334x750"), "native rescue text anchored to the self portrait"):
		return false
	if not drop:
		await _capture("04-self-dying-1334x750.png")
	Prefs.live().choose_motion("off")
	root.size = WIDE
	await _frames()
	if not _check(_view().decision == self_ask and _geometry(seat, "static self @ 1680x720")
			and seat.rescue_mark.visible and not player.is_playing() and not seat.rescue_mark.get_node("Aura").visible,
			"static self mark remains anchored and leaves the same legal Peach request"):
		return false
	if drop:
		var tile := _table.find_child("Hand_0", true, false) as Tile
		if not _check(tile != null and not tile.disabled, "self-rescue has a visible physical Peach"):
			return false
		var before: int = _sim.replay_record().commands.size()
		_drag_hand_press(tile)
		var drag := _table._card_drag
		if not _check(is_instance_valid(drag) and is_instance_valid(drag.use_zone), "seat zero is a valid rescue target for the drop area"):
			return false
		var destination := _table.get_global_transform_with_canvas() * drag.use_zone.drop_area.get_center()
		_drag_motion(destination, MOUSE_BUTTON_MASK_LEFT)
		await _frames()
		if not _check(drag.use_zone.in_area and _sim.replay_record().commands.size() == before,
				"wide, motion-off self-rescue highlights immediately without submitting"):
			return false
		await _capture("10-self-rescue-peach-lit-wide.png")
		_drag_button(destination, false)
		await _frames()
		if not _check(_sim.replay_record().commands.size() == before + 1 and not drag.use_zone.visible,
				"self-rescue release submits one prepared option and cleans up the light"):
			return false
	else:
		await _capture("05-self-dying-static-1680x720.png")
		if not await _tap(_table, "Hand_0") or not await _tap(_table, "ConfirmAction"):
			return false
	var after: Dictionary = _view().players[0]
	if not _check(after.alive and after.hp == 1 and not seat.rescue_mark.visible and not player.is_playing()
			and _view().events.any(func(e: Dictionary) -> bool:
				return e.kind == "respond" and e.actor == 0 and e.card == "tao" and int(e.get("shown", {}).get("id", -1)) == 0)
			and _sim.audit_zones().is_empty(), "actual self-Peach clears the mask and consumes the exact card"):
		return false
	if not drop:
		await _capture("06-self-rescued.png")
	return true


func _no_peaches() -> bool:
	root.size = BASE
	Prefs.live().choose_motion("full")
	if not await _new_round(1, {}):
		return false
	var mark := _seat(1).rescue_mark
	var visible_frames: Array[bool] = []
	mark.visibility_changed.connect(func() -> void: visible_frames.append(mark.is_visible_in_tree()))
	if not await _tap(_table, "Hand_0") or not await _tap(_table, "Seat_1") or not await _tap(_table, "ConfirmAction"):
		return false
	await _settle_paint(func() -> bool: return _seat(1).paper._stamp.visible)
	var view := _view()
	if not _check(not view.players[1].alive and view.players[1].hp == 0 and _seat(1).paper._stamp.visible
			and view.decision.get("kind") != "rescue" and not mark.visible and visible_frames.is_empty()
			and view.events.any(func(e: Dictionary) -> bool: return e.kind == "dying" and e.actor == 1)
			and view.events.any(func(e: Dictionary) -> bool: return e.kind == "death" and e.actor == 1),
			"no Peach anywhere: the same rules batch yields dying and death without a stale rescue frame",
			{"request": view.decision.get("kind"), "visibility_changes": visible_frames}):
		return false
	await _capture("08-no-peaches-no-rescue-flash.png")
	return true


func _settings_roundtrip(seat: Seat, player: AnimationPlayer) -> bool:
	var revision: int = _view().revision
	var ask: Dictionary = _view().decision
	var before := _sim.fingerprint()
	if not await _open_settings():
		return false
	var mark := seat.rescue_mark
	if not _check(_front._overlay != null and _front._overlay.name == "MatchSettings"
			and _table._exit_open and mark.visible and not player.is_playing() and not mark.get_node("Aura").visible,
			"actual settings suspend the rescue animation; underlying model remains dying"):
		return false
	if not await _choose_settings_motion("off") or not await _tap(_front._overlay, "CloseSettings"):
		return false
	if not _check(not _table._exit_open and _front._overlay == null and Prefs.live().motion == "off"
			and mark.visible and not player.is_playing(), "native settings switch off the aura without losing the printed message"):
		return false
	if not await _open_settings() or not await _choose_settings_motion("full") \
			or not await _tap(_front._overlay, "CloseSettings"):
		return false
	await _frames()
	return _check(Prefs.live().motion == "full" and player.is_playing() and mark.visible and _view().revision == revision
		and _view().decision == ask and _sim.fingerprint() == before, "resuming animation has no effect on the open request")


func _choose_settings_motion(value: String) -> bool:
	var overlay := _front._overlay
	if not await _tap(overlay, "Tab_appearance") or not await _tap(overlay, "BattleMotion"):
		return false
	var choice := overlay.find_child("BattleMotion", true, false) as OptionButton
	var popup := choice.get_popup()
	if not _check(popup.visible, "actual match motion dropdown opens"):
		return false
	for i in choice.item_count:
		if choice.get_item_metadata(i) != value:
			continue
		popup.set_focused_item(i)
		for down: bool in [true, false]:
			var key := InputEventKey.new()
			key.keycode = KEY_ENTER
			key.pressed = down
			root.push_input(key, true)
		await _frames()
		return _check(choice.get_selected_metadata() == value and not popup.visible, "dropdown accepted " + value)
	return _check(false, "actual motion dropdown missing " + value)


func _open_settings() -> bool:
	if not await _tap(_table, "OriginalPCPlus"):
		return false
	await create_timer(0.28).timeout
	return await _tap(_table, "PC_settings")


func _geometry(seat: Seat, label: String) -> bool:
	var mask := seat.rescue_mark.get_node("Mask") as Sprite2D
	var glyph := seat.rescue_mark.get_node("AskTao") as Sprite2D
	var aura := seat.rescue_mark.get_node("Aura") as Node2D
	var plate_bounds := seat._portrait.get_global_rect()
	var glyph_bounds := glyph.get_global_transform() * glyph.get_rect()
	var pixels := root.get_stretch_transform() * glyph_bounds
	var expected := seat._origin.to_global(Seat.PC_PIVOT - seat._rest_position)
	var timeline := aura.get_node("AnimationPlayer") as AnimationPlayer
	var track := timeline.get_animation(&"ask_aura")
	var pass_button := _table.find_child("Action_pass", true, false) as Button
	return _check(glyph.texture.get_size() == Vector2(48, 137) and glyph.texture.resource_path.ends_with("/hit/ask-tao.png")
		and FileAccess.get_sha256(glyph.texture.resource_path) == TAO_SHA
		and glyph.global_position.distance_to(expected) <= 1.0 and plate_bounds.grow(1.0).encloses(glyph_bounds)
		and Rect2(Vector2.ZERO, Vector2(root.size)).grow(1.0).encloses(pixels)
		and (pass_button == null or not pass_button.is_visible_in_tree() or not pass_button.get_global_rect().intersects(glyph_bounds))
		and mask.get_index() < aura.get_index() and aura.get_index() < glyph.get_index()
		and track.loop_mode == Animation.LOOP_LINEAR and is_equal_approx(track.length, 1.0)
		and is_equal_approx(track.step, 1.0 / 60.0),
		label, {"viewport": str(root.size), "portrait": str(plate_bounds), "glyph": str(glyph_bounds), "glyph_pixels": str(pixels),
			"expected_center": str(expected), "actual_center": str(glyph.global_position),
			"tracks": track.get_track_count(), "step": track.step})


func _view() -> Dictionary:
	return _session.current_view()


func _seat(index_at: int) -> Seat:
	return _table._layout_seats[index_at] as Seat


func _current(who: int) -> Dictionary:
	return _sim.view_for(who).get("decision", {})


func _other(who: int, actions: Array, effect := "", material := -1, target := -1, keep_material := -1) -> bool:
	var d := _current(who)
	for op: Dictionary in d.get("options", []):
		if op.action in actions and (effect.is_empty() or op.effective == effect) \
			and (material < 0 or op.card == material) and (target < 0 or op.target == target) and (keep_material < 0 or op.card != keep_material):
			return _check(_sim.submit(who, d.request_id, d.revision, op.id).ok, "accepted fixture command",
				{"who": who, "request": d.kind, "option": op.id})
	return _check(false, "missing fixture command", {"who": who, "actions": actions, "effect": effect, "request": d})


func _tap(container: Node, name_at: String) -> bool:
	await _frames()
	var b := container.find_child(name_at, true, false) as BaseButton
	if not _check(b != null and not b.disabled and b.is_visible_in_tree(), "actual pointer target " + name_at):
		return false
	var p := b.get_global_rect().get_center()
	if name_at == "OriginalPCPlus":
		var menu := _table.original_pc_menu
		p = menu.get_global_transform() * menu.corner_hit_bounds().get_center()
	elif name_at.begins_with("Hand_"):
		p.x = b.get_global_rect().position.x + 12.0
	var cursor := InputEventMouseMotion.new()
	cursor.position = p
	cursor.global_position = p
	root.push_input(cursor, true)
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = p
		click.global_position = p
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		click.pressed = down
		root.push_input(click, true)
		await process_frame
	await _frames()
	return true


func _settle_paint(expect: Callable) -> void:
	var until := Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < until and not expect.call():
		await process_frame


func _frames() -> void:
	for i in 3:
		await process_frame


func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if _check(frame.get_size() == root.size and frame.save_png(_out.path_join(filename)) == OK,
			"capture " + filename, {"pixels": str(frame.get_size())}):
		_captures.append(filename)


func _check(ok: bool, label: String, proof: Dictionary = {}) -> bool:
	_checks.append({"check": label, "ok": ok, "evidence": proof})
	if not ok:
		printerr("PC_RESCUE_LIVE FAIL ", label, " ", proof)
	return ok


func _finish() -> void:
	var errors := _checks.filter(func(item: Dictionary) -> bool: return not item.ok).size()
	var out := FileAccess.open(_out.path_join("seat-rescue-live.json"), FileAccess.WRITE)
	if out == null:
		printerr("Cannot write live rescue receipt")
		quit(2)
		return
	out.store_string(JSON.stringify({"seed": SEED, "display": DisplayServer.get_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "engine": Engine.get_version_info().string,
		"checks": _checks, "screenshots": _captures, "errors": errors}, "  ") + "\n")
	out.close()
	if _session != null:
		_session.stop()
	Prefs.live().bind_demo_account()
	print("PC_RESCUE_LIVE checks=%d failures=%d" % [_checks.size(), errors])
	quit(1 if errors else 0)
