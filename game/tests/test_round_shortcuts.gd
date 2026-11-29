extends SceneTree
## Click the real clock and reuse the actual native screens; no mocked menu actions.

const Main := preload("res://presentation/liuli/main.tscn")
const Prefs := preload("res://application/client_preferences.gd")

var app: Control
var output := ""
var _clock_home := Rect2()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not _ok("--isolated-prefs" in OS.get_cmdline_user_args(), "isolated prefs required"):
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			output = arg.trim_prefix("--capture-dir=")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
	root.unresizable = true
	await _settle()
	root.size = Vector2i(1280, 720)
	await _settle()
	var prefs := Prefs.live()
	prefs.choose_aspect("auto")
	prefs.choose_round_clock_position(Prefs.DEFAULT_CLOCK_POSITION)
	app = Main.instantiate()
	root.add_child(app)
	await _settle()
	app._toggle_audio()
	app._start_match(1, "guanyu")
	await _settle()
	var session := app.get_node("MatchSession")
	var view: Dictionary = session.current_view()
	var op: Dictionary = {}
	for choice: Dictionary in view.decision.options:
		if choice.action == "use" and choice.effective == "sha" and choice.skill.is_empty() and int(choice.target) > 0:
			op = choice
			break
	if not _ok(not op.is_empty(), "real opening Sha fixture"):
		return
	if not await _exercise_clock_motion():
		return
	var hand_key := "Hand_%d" % int(op.card)
	if not await _click(hand_key) or not await _click("Seat_%d" % int(op.target)) or not await _clock():
		return
	var overlay := _node("RoundShortcuts") as Control
	if not _ok(_within_overlay(overlay) and _node("Round_ban").disabled and _node("Round_identities").disabled
		and (_node("ConfirmAction") as Control).get_focus_mode_with_override() == Control.FOCUS_NONE,
		"cross and toolbar are visible, underlying focus is blocked and pending actions are not fake"):
		return
	await _capture("round-wide.png")
	await _pointer((_node(hand_key) as Control).get_global_rect().get_center())
	if not _ok(not overlay.visible and not _node("ConfirmAction").disabled
		and session.current_view().revision == view.revision, "backdrop consumes the click without selecting a card underneath"):
		return

	if not await _clock():
		return
	prefs.choose_aspect("9:16")
	await _settle()
	if not _ok(overlay.visible, "resizing an open shortcut layer doesn't dismiss it"):
		return
	await _capture("round-narrow.png")
	print("ROUND_NARROW canvas=%s toolbar=%s stage=%s first=%s last=%s restart=%s leave=%s" % [overlay.get_global_rect(), _node("RoundSystemBar").get_global_rect(), _node("RoundActions").get_global_rect(), _node("Round_options").get_global_rect(), _node("Round_spine").get_global_rect(), _node("Round_restart").get_global_rect(), _node("Round_leave").get_global_rect()])
	if not _ok(_within_overlay(overlay)
		and _node("Round_spine").position.y > _node("Round_options").position.y, "narrow safe canvas wraps the system bar and keeps all four actions reachable"):
		return
	await _key(KEY_ESCAPE)
	prefs.choose_aspect("auto")
	await _settle()

	if not await _clock() or not await _click("Round_deck") or not _ok(_node("DeckCounter").visible and not overlay.visible, "deck opens the existing public counts"):
		return
	await _key(KEY_ESCAPE)
	if not await _clock() or not await _click("Round_history") or not _ok(_node("HistoryPopup").visible and not overlay.visible, "history opens the actual public log"):
		return
	await _key(KEY_ESCAPE)
	if not await _clock() or not await _click("Round_sound") or not _ok(_node("MusicVolume") != null and not overlay.visible, "music enters the native audio subsection"):
		return
	if not await _click("CloseSettings") or not await _clock() or not await _click("Round_spine") or not _ok(_node("DynamicSkinPage") != null, "Spine opens native dynamic-skin preview"):
		return
	if not await _click("CloseSettings") or not await _clock() or not await _click("Round_options") or not _ok(_node("MatchSpeed") != null, "options opens the existing settings"):
		return
	if not await _click("CloseSettings") or not await _clock() or not await _click("Round_auto"):
		return
	if not _ok(_node("AutoStop") != null and not overlay.visible, "round action enables actual autoplay"):
		return
	if not await _clock() or not _ok(_node("Round_auto").text == "取消托管", "auto state is reflected in the menu") or not await _click("Round_auto"):
		return
	if not _ok(_node("AutoStop") == null and not _node("ConfirmAction").disabled
		and session.current_view().revision == view.revision, "opening/closing tools and toggling autoplay preserve the pending action"):
		return

	if not await _clock() or not await _click("Round_restart"):
		return
	var dialog := _node("ConfirmRoundRestart") as ConfirmationDialog
	if not _ok(dialog != null and dialog.visible and overlay.visible, "restart asks first without discarding the match"):
		return
	await _key(KEY_ESCAPE)
	if not _ok(overlay.visible and session.current_view().revision == view.revision, "restart cancellation returns to the shortcut layer"):
		return
	await _key(KEY_ESCAPE)
	if not await _click("ConfirmAction") or not _ok(int(session.current_view().revision) > int(view.revision), "the earlier choice still submits"):
		return

	var original_table := _node("Arena").get_instance_id()
	var dropped_clock: Rect2 = _node("RoundClockArt").get_global_rect()
	if not await _clock() or not await _click("Round_restart"):
		return
	dialog = _node("ConfirmRoundRestart") as ConfirmationDialog
	dialog.get_ok_button().grab_focus()
	await _key(KEY_ENTER)
	var next: Dictionary = session.current_view()
	if not _ok(_node("Arena").get_instance_id() != original_table and next.revision == 0
		and next.seed == view.seed and next.players[0].hero == view.players[0].hero, "confirmation starts the same seeded match anew"):
		return
	var new_clock := _node("RoundClockArt") as Control
	if not _ok(new_clock.get_global_rect().is_equal_approx(dropped_clock), "the new table keeps the dropped position"):
		return
	var right := new_clock.get_global_rect().get_center()
	_mouse_button(right, true, MOUSE_BUTTON_RIGHT)
	_mouse_button(right, false, MOUSE_BUTTON_RIGHT)
	await _settle()
	if not _ok(new_clock.get_global_rect().is_equal_approx(_clock_home)
		and prefs.round_clock_position == Prefs.DEFAULT_CLOCK_POSITION, "right-click restores the responsive default"):
		return
	if not await _clock() or not await _click("Round_leave"):
		return
	var leave := app.get("_exit_dialog") as ConfirmationDialog
	if not _ok(leave.visible, "exit uses the existing confirmation"):
		return
	leave.get_ok_button().grab_focus()
	await _key(KEY_ENTER)
	if not _ok(session.current_view().is_empty() and _node("PickerBackdrop") != null, "exit returns to real selection without closing the app"):
		return
	print("ROUND_SHORTCUT_RESULT mouse_drag=true touch_drag=true tap_and_keyboard=true idle_fade=true bounds=true remembered=true reset=true responsive=true focus_modal=true no_clickthrough=true settings=true sound=true deck=true record=true spine=true auto=true restart_confirm=true leave=true")
	root.remove_child(app)
	app.queue_free()
	await _settle()
	quit(0)


func _exercise_clock_motion() -> bool:
	var dial := _node("RoundClockArt") as Control
	var handle := _node("RoundMenuButton") as Button
	var arena := _node("Arena") as Control
	_clock_home = dial.get_global_rect()
	var center := _clock_home.get_center()
	_mouse_motion(Vector2(810, 450), false)
	await create_timer(1.72).timeout
	var idle_alpha := dial.modulate.a
	if not _ok(is_equal_approx(idle_alpha, 0.55), "the idle clock, including both hands, fades to 55%"):
		return false
	await _capture("clock-idle.png")
	_mouse_motion(center, false)
	await create_timer(0.16).timeout
	if not _ok(is_equal_approx(dial.modulate.a, 1.0), "mouse hover wakes the idle clock"):
		return false

	_mouse_button(center, true)
	var jitter := center + Vector2(2, 1)
	_mouse_motion(jitter, true, jitter - center)
	_mouse_button(jitter, false)
	await _settle()
	var menu := _node("RoundShortcuts") as Control
	if not _ok(menu != null and menu.visible and dial.get_global_rect().is_equal_approx(_clock_home),
		"a short press with slight movement is still a tap"):
		return false
	await _key(KEY_ESCAPE)

	_mouse_button(center, true)
	var delta := Vector2(280, 110)
	var middle := center + delta
	_mouse_motion(middle, true, delta)
	await _settle()
	if not _ok(dial.get_global_rect().get_center().distance_to(middle) < 1.0 and is_equal_approx(dial.modulate.a, 1.0),
		"the clock follows the mouse before release even after leaving its original bounds"):
		return false
	var outside := Vector2(1440, 830)
	_mouse_motion(outside, true, outside - middle)
	_mouse_button(outside, false)
	await _settle()
	var prefs := Prefs.live()
	var file := ConfigFile.new()
	if not _ok(not menu.visible and arena.get_global_rect().encloses(dial.get_global_rect())
		and prefs.round_clock_position.is_equal_approx(Vector2.ONE)
		and file.load(prefs.path) == OK and file.get_value("appearance", "round_clock_position", Vector2.ZERO) == prefs.round_clock_position,
		"drag release is clamped, saved once as a relative position, and doesn't open the menu"):
		return false

	prefs.choose_aspect("9:16")
	await _settle()
	if not _ok(arena.get_global_rect().encloses(dial.get_global_rect())
		and arena.get_global_rect().end.distance_to(dial.get_global_rect().end) < 12.0,
		"the corner anchor stays inside the actual 9:16 game canvas"):
		return false
	var down := dial.get_global_rect().get_center() + Vector2(-6, 4)
	var shift := Vector2(-64, -224)
	var target := down + shift
	var expected := dial.get_global_rect().get_center() + shift
	_touch(down, true)
	_touch_drag(target, shift)
	await _settle()
	if not _ok(dial.get_global_rect().get_center().distance_to(expected) < 1.0 and is_equal_approx(dial.modulate.a, 1.0),
		"touch drag follows the finger without a jump in a scaled canvas"):
		return false
	_touch(target, false)
	await _settle()
	if not _ok(not menu.visible, "releasing a touch drag does not activate the shortcut"):
		return false
	var saved: Vector2 = prefs.round_clock_position
	var placed := dial.get_global_rect()
	_touch(target, true)
	_touch_drag(target + Vector2(-40, -40), Vector2(-40, -40))
	_touch(target + Vector2(-40, -40), false, true)
	await _settle()
	if not _ok(not menu.visible and prefs.round_clock_position == saved and dial.get_global_rect().is_equal_approx(placed),
		"a canceled touch restores the last dropped position without activating"):
		return false
	_mouse_button(target, true, MOUSE_BUTTON_LEFT, InputEvent.DEVICE_ID_EMULATION)
	_touch(target, true)
	_mouse_button(target, false, MOUSE_BUTTON_LEFT, InputEvent.DEVICE_ID_EMULATION)
	_touch(target, false)
	await _settle()
	if not _ok(menu.visible, "a touch tap opens the shortcut once despite the emulated mouse events"):
		return false
	await _key(KEY_ESCAPE)
	prefs.choose_aspect("auto")
	await _settle()
	handle.grab_focus()
	await _key(KEY_ENTER)
	if not _ok(menu.visible, "keyboard activation still works after dragging"):
		return false
	await _key(KEY_ESCAPE)
	print("ROUND_CLOCK_INPUT idle_alpha=%.2f mouse_grab=true touch_grab=true clipped=false saved=%s" % [idle_alpha, saved])
	return true


func _mouse_button(at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT, device := 0) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = button
	event.pressed = down
	event.device = device
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down and button == MOUSE_BUTTON_LEFT else 0
	root.push_input(event, true)


func _mouse_motion(at: Vector2, down: bool, delta := Vector2.ZERO) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = delta
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(event, true)


func _touch(at: Vector2, down: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = down
	event.canceled = canceled
	root.push_input(event, true)


func _touch_drag(at: Vector2, delta: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = at
	event.relative = delta
	root.push_input(event, true)


func _within_overlay(overlay: Control) -> bool:
	var bounds := overlay.get_global_rect().grow(0.5)
	var stages := ["Round_restart", "Round_history", "Round_auto", "Round_leave", "Round_options", "Round_spine"]
	for key in stages:
		var child := _node(key) as Control
		if not child.is_visible_in_tree() or not bounds.encloses(child.get_global_rect()):
			return false
	return not _node("Round_restart").get_global_rect().intersects(_node("Round_history").get_global_rect())


func _clock() -> bool:
	if not await _click("RoundMenuButton"):
		return false
	return _ok(_node("RoundShortcuts") != null and _node("RoundShortcuts").visible, "the original clock opens the shortcut layer")


func _node(key: String) -> Node:
	return app.find_child(key, true, false)


func _click(key: String) -> bool:
	await _settle()
	var node := _node(key) as BaseButton
	if not _ok(node != null and node.is_visible_in_tree() and not node.disabled, "clickable " + key):
		return false
	await _pointer(node.get_global_rect().get_center())
	return true


func _pointer(at: Vector2) -> void:
	_mouse_button(at, true)
	_mouse_button(at, false)
	await _settle()


func _key(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)
	await _settle()


func _settle() -> void:
	for i in range(4):
		await process_frame


func _capture(file: String) -> void:
	if not output.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join(file))


func _ok(ok: bool, message: String) -> bool:
	if not ok:
		push_error("ROUND_SHORTCUT " + message)
		quit(1)
	return ok
