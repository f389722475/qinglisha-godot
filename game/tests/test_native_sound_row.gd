extends SceneTree

const SoundRow := preload("res://presentation/original_pc/front/sound_row.gd")
var _failures: Array[String] = []
var _levels: Array[int] = []
var _enabled: Array[bool] = []

func _initialize() -> void:
	call_deferred(&"_run")

func _require(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
		printerr("NATIVE_SOUND_ROW FAIL: " + message)

func _mouse(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.global_position = point
	event.pressed = pressed
	root.push_input(event, true)

func _motion(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)

func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)

func _capture(path: String) -> void:
	if DisplayServer.get_name() == "headless" or path.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_require(image != null and image.save_png(path) == OK, "Windows rendering capture")

func _run() -> void:
	root.size = Vector2i(800, 450)
	root.content_scale_size = root.size
	var row := SoundRow.new()
	row.position = Vector2(40, 40)
	row.setup("游戏音效", 37, true)
	row.level_changed.connect(func(level: int) -> void: _levels.append(level))
	row.enabled_changed.connect(func(enabled: bool) -> void: _enabled.append(enabled))
	root.add_child(row)
	await process_frame
	var slider := row.get_node("Volume") as HSlider
	var toggle := row.get_node("Enabled") as Button
	var checkmark := toggle.get_node("Checkmark") as TextureRect
	var progress := row.get_node("Progress") as TextureProgressBar
	var disabled_progress := row.get_node("DisabledProgress") as TextureRect
	_require(row.size == Vector2(610, 57) and slider.size == Vector2(217, 36), "native row and track sizes")
	_require(slider.editable and toggle.button_pressed and progress.visible and not disabled_progress.visible,
		"enabled initial controls")
	_require(slider.value == 37 and progress.value == 37 and _levels.is_empty() and _enabled.is_empty(),
		"initial value without emitting")
	_require(checkmark.texture != null and checkmark.texture.get_size() == Vector2(51, 52)
		and progress.texture_progress != null and progress.texture_progress.get_size() == Vector2(220, 16)
		and slider.get_theme_icon(&"grabber").get_size() == Vector2(22, 22), "actual imported retail assets")

	var track := slider.get_global_rect()
	var center := track.get_center()
	var start := Vector2(track.position.x + 1.0, center.y)
	_mouse(start, true)
	_motion(Vector2(track.end.x + 33.0, center.y))
	_mouse(Vector2(track.end.x + 33.0, center.y), false)
	_require(slider.value == 100 and progress.value == 100 and _levels.size() == 2 and _levels[-1] == 100,
		"click then drag clamps to 100")
	_key(KEY_LEFT)
	_require(slider.value == 99 and _levels[-1] == 99, "keyboard adjusts one percentage point")
	_key(KEY_HOME)
	_require(slider.value == 0 and _levels[-1] == 0, "keyboard can select 0 without disabling")

	var click := toggle.get_global_rect().get_center()
	_mouse(click, true)
	_mouse(click, false)
	_require(_enabled == [false] and not slider.editable and not progress.visible and disabled_progress.visible,
		"checkbox disables track and switches to separate full grayscale progress")
	var previous_len := _levels.size()
	_mouse(center, true)
	_mouse(center, false)
	_require(slider.value == 0 and _levels.size() == previous_len, "disabled slider ignores clicks")

	toggle.grab_focus()
	_key(KEY_SPACE)
	_require(_enabled == [false, true] and slider.editable and slider.value == 0,
		"keyboard checkbox restores retained zero")
	row.setup("背景音乐", 59, true)
	_require(slider.value == 59 and _levels.size() == previous_len and _enabled.size() == 2,
		"reconfiguration does not emit")

	var capture := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			capture = arg.trim_prefix("--capture=")
	if not capture.is_empty():
		var muted := SoundRow.new()
		muted.position = Vector2(40, 115)
		muted.setup("背景音乐", 72, false)
		root.add_child(muted)
		await _capture(capture)
	if _failures.is_empty():
		print("NATIVE_SOUND_ROW PASS")
	quit(0 if _failures.is_empty() else 1)
