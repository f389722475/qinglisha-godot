extends SceneTree

const Player := preload("res://presentation/original_pc/menu/replay_player.gd")
var failures := 0
var speeds: Array[float] = []
var toggles := 0
var restarts := 0

func _initialize() -> void:
	call_deferred(&"_run")

func _require(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		printerr("NATIVE_REPLAY_PLAYER FAIL: ", why)

func _button(p: Vector2, down: bool, which := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = p
	e.global_position = p
	e.button_index = which
	e.pressed = down
	root.push_input(e, true)

func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(e, true)

func _click(p: Vector2, which := MOUSE_BUTTON_LEFT) -> void:
	_button(p, true, which)
	_button(p, false, which)

func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		root.push_input(e, true)

func _run() -> void:
	create_timer(7.0).timeout.connect(func() -> void: printerr("NATIVE_REPLAY_PLAYER TIMEOUT"); quit(1))
	root.size = Vector2i(1334, 750)
	root.content_scale_size = root.size
	var player := Player.new()
	player.setup(true, 1.0)
	player.speed_requested.connect(func(speed: float) -> void: speeds.append(speed))
	player.toggle_requested.connect(func() -> void: toggles += 1)
	player.restart_requested.connect(func() -> void: restarts += 1)
	root.add_child(player)
	player.relayout(Rect2(Vector2.ZERO, Vector2(root.size)))
	await process_frame
	var toggle := player.get_node("ReplayToggle") as TextureButton
	var restart := player.get_node("ReplayRestart") as TextureButton
	var selector := player.get_node("ReplaySpeed") as HSlider
	var number := player.get_node("SpeedNumber") as Label
	var box := selector.get_global_rect()
	var y := box.get_center().y
	_require(player.position == Vector2(173.5, 538.5) and player.size == Vector2(987, 153), "retail bottom-origin placement and extent")
	_require(toggle.texture_normal.resource_path.ends_with("playrecord_pause.png") and selector.value == 1 and speeds.is_empty(), "1× playback state with no side effect")
	_require(selector.get_theme_icon(&"grabber").get_size() == Vector2(122, 122), "authored replay speed thumb")

	for i: int in [0, 1, 2, 3, 4]:
		_click(Vector2(box.position.x + 129.0 * i, y))
	_require(speeds == [0.5, 1.0, 2.0, 4.0, 8.0], "each authored step emits its playback speed")

	_button(Vector2(box.end.x, y), true)
	_move(Vector2(box.position.x + 65.0, y))
	_require(speeds.size() == 5 and selector.value > 0 and selector.value < 1, "slider thumb follows the active pointer")
	_move(Vector2(box.position.x - 112.0, y))
	_require(speeds.size() == 5 and selector.value == 0 and number.text == "0.5", "drag previews and clamps without emitting until release")
	# Replay frames must not overwrite the user's uncommitted slider preview.
	player.setup(true, 8.0)
	_require(selector.value == 0 and speeds.size() == 5, "authoritative frame refresh preserves preview")
	_button(Vector2(box.position.x - 112.0, y), false)
	_require(speeds.size() == 6 and speeds[-1] == 0.5, "bounded drag commit")
	_key(KEY_RIGHT)
	_require(speeds.size() == 7 and speeds[-1] == 1.0, "keyboard detent change")
	_click(toggle.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	_require(toggles == 0, "secondary click does not issue a transport command")
	_click(toggle.get_global_rect().get_center())
	_require(toggles == 1, "left click issues transport command")
	player.setup(false, 1.0)
	_require(toggle.texture_normal.resource_path.ends_with("playrecord_play.png"), "paused shows Play art")
	player.setup(false, 1.0, true)
	_click(toggle.get_global_rect().get_center())
	_click(restart.get_global_rect().get_center())
	_require(toggles == 1 and restarts == 1 and speeds.size() == 7, "finished disables resume but restart does not reset speed")
	player.setup(false, -999.0)
	_require(selector.value == 1 and speeds.size() == 7, "invalid callback values never issue a speed command")

	player.relayout(Rect2(25, 55, 800, 700))
	_require(player.position.x >= 25 and player.get_global_rect().size.x <= 800.0 + 0.01, "narrow layout scales without clipping endpoints")
	player.relayout(Rect2(Vector2.ZERO, Vector2(root.size)))
	root.gui_release_focus()
	player.toggle_controls()
	await create_timer(0.24).timeout
	_require(not player.visible, "optional native table-tap visibility uses a fade")
	player.reveal(false)
	_require(player.visible and is_equal_approx(player.modulate.a, 1.0), "hidden controls can be made visible without side effects")

	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture=") and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			_require(image != null and image.save_png(arg.trim_prefix("--capture=")) == OK, "actual Windows framebuffer")
	if failures == 0:
		print("NATIVE_REPLAY_PLAYER PASS")
	quit(1 if failures else 0)
