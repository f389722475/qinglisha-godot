extends SceneTree
## Runs the isolated component with actual Controls, viewport input and renderer readback.

const DemoScene := preload("res://tests/original_pc_corner_demo.tscn")
const Demo := preload("res://tests/original_pc_corner_demo.gd")
const CornerButton := preload("res://presentation/original_pc/corner_button.gd")
const CASES := [
	Vector2i(1334, 750), Vector2i(1024, 768), Vector2i(1280, 800),
	Vector2i(1600, 720), Vector2i(960, 540), Vector2i(540, 760),
]
var _output := ""
var _checks := 0
var _captures := 0
var _demo: Demo


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			_output = argument.trim_prefix("--capture-dir=")
	if not _expect("--isolated-prefs" in OS.get_cmdline_user_args() and _output.is_absolute_path()
		and DirAccess.dir_exists_absolute(_output), "isolated preferences and an existing capture directory"):
		return
	if not _expect(DisplayServer.get_name().to_lower() != "headless", "actual renderer required"):
		return
	root.unresizable = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = CASES[0]
	_demo = DemoScene.instantiate() as Demo
	root.add_child(_demo)
	var corner := _demo.corner
	var icon := corner.get_node("Icon") as Sprite2D
	var mat := corner.material as ShaderMaterial
	var sizes: Array = []
	for target: Vector2i in CASES:
		root.size = target
		await _settle()
		if not _expect(root.size == target and _demo.size.is_equal_approx(Vector2(target)), "real window resize " + str(target)):
			return
		var bounds := Rect2(Vector2.ZERO, Vector2(target))
		if not _check_geometry(bounds):
			return
		var record := {"window": [target.x, target.y], "image": "%sx%s-menu.png" % [target.x, target.y],
			"hit_rect": _rect_json(_rect(corner)), "glyph_rect": _rect_json(_rect(icon))}
		if not await _capture(record.image, target):
			return
		sizes.append(record)

	root.size = CASES[0]
	await _settle()
	var pt := icon.global_position
	var outside := Vector2(pt.x - 110.0, pt.y)
	await _click(outside)
	if not _expect(_demo.activations == 0, "outside does not activate"):
		return
	_press(pt, true)
	await _settle()
	if not _expect(corner.is_pressed() and mat.get_shader_parameter(&"pressed_tone") == true
		and _demo.activations == 0, "native press lights both layers, no premature activation"):
		return
	if not await _capture("1334x750-pressed.png", CASES[0]):
		return
	# The cursor leaves before its release: the host receives no activation.
	_press(outside, false)
	await _settle()
	if not _expect(_demo.activations == 0, "release outside cancels press"):
		return
	var started := Time.get_ticks_msec()
	await _click(pt)
	if not _expect(_demo.activations == 1 and _demo.menu_open, "exactly one menu activation on release"):
		return
	await _click(pt)
	if not _expect(_demo.activations == 1, "host suppresses repeated activation during rotation"):
		return
	var observed_angle := icon.rotation_degrees
	while icon.rotation_degrees < 44.99 and Time.get_ticks_msec() - started < 650:
		await process_frame
	var elapsed := Time.get_ticks_msec() - started
	if not _expect(observed_angle > 0.0 and observed_angle < 45.0 and is_equal_approx(icon.rotation_degrees, 45.0)
		and elapsed >= 240 and elapsed < 650, "interpolated open animation, reaches 45 degrees"):
		return
	corner.release_focus()
	if not await _capture("1334x750-open.png", CASES[0]):
		return
	await _click(pt)
	await create_timer(0.36).timeout
	if not _expect(_demo.activations == 2 and not _demo.menu_open and is_zero_approx(icon.rotation_degrees), "closing returns to zero"):
		return
	corner.disabled = true
	await _settle()
	await _click(pt)
	if not _expect(_demo.activations == 2 and mat.get_shader_parameter(&"disabled_tone") == true, "disabled input and gray tone"):
		return
	if not await _capture("1334x750-disabled.png", CASES[0]):
		return
	corner.disabled = false
	corner.glyph = CornerButton.Glyph.BACK
	corner.release_focus()
	await _settle()
	if not _expect(icon.get_rect().size == Vector2(49, 49) and is_zero_approx(icon.rotation_degrees), "return uses its own 49px sprite and resets rotation"):
		return
	if not await _capture("1334x750-back.png", CASES[0]):
		return
	await _click(pt)
	if not _expect(_demo.activations == 3 and not _demo.menu_open, "return emits input without owning navigation"):
		return
	corner.grab_focus()
	var confirm := InputEventAction.new()
	confirm.action = &"ui_accept"
	confirm.pressed = true
	root.push_input(confirm, true)
	confirm = confirm.duplicate() as InputEventAction
	confirm.pressed = false
	root.push_input(confirm, true)
	await _settle()
	if not _expect(_demo.activations == 4, "keyboard activation in focus"):
		return
	corner.release_focus()
	corner.glyph = CornerButton.Glyph.MENU
	var sibling := (load("res://presentation/original_pc/corner_button.tscn") as PackedScene).instantiate() as CornerButton
	sibling.hide()
	_demo.add_child(sibling)
	if not _expect(sibling.material != corner.material, "shader state is local to each button instance"):
		return
	sibling.queue_free()
	_demo.set_safe_insets(Vector4(26, 15, 48, 27))
	await _settle()
	var safe := Rect2(26, 15, 1260, 708)
	if not _check_geometry(safe):
		return
	if not await _capture("1334x750-safe-inset.png", CASES[0]):
		return
	await _click(Vector2(1320, 70))
	if not _expect(_demo.activations == 4, "decorative overhang clipped from both painting and pointer input"):
		return
	await _click(icon.global_position)
	if not _expect(_demo.activations == 5, "safe-area icon remains hit-testable"):
		return
	var file := FileAccess.open(_output.path_join("corner-test.json"), FileAccess.WRITE)
	if not _expect(file != null, "open research receipt"):
		return
	file.store_string(JSON.stringify({"pass": true, "engine": Engine.get_version_info().string,
		"display": DisplayServer.get_name(), "renderer": RenderingServer.get_current_rendering_method(),
		"adapter": RenderingServer.get_video_adapter_name(), "sizes": sizes,
		"rotation_observed_mid_degrees": observed_angle, "rotation_elapsed_ms": elapsed,
		"safe_rect": _rect_json(safe), "captures": _captures, "assertions": _checks,
		"original_run_baseline": false, "production_menu_connected": false}, "  ") + "\n")
	file.close()
	print("ORIGINAL_PC_CORNER PASS: %d checks, %d captured states, %d tested window sizes" % [_checks, _captures, sizes.size()])
	quit(0)


func _check_geometry(bounds: Rect2) -> bool:
	var unit := minf(bounds.size.x / Demo.BASE.x, bounds.size.y / Demo.BASE.y)
	var corner := _demo.corner
	var icon := corner.get_node("Icon") as Sprite2D
	var plate := corner.get_node("CornerPlate") as Sprite2D
	var glyph_box := _rect(icon)
	var hit_box := _rect(corner)
	var expected_center := Vector2(bounds.end.x, bounds.position.y) + Vector2(-45, 55) * unit
	return _expect(hit_box.size.is_equal_approx(Vector2(214, 134) * unit)
		and absf(hit_box.position.x - (bounds.end.x - 114 * unit)) < 0.1
		and absf(hit_box.end.x - (bounds.end.x + 100 * unit)) < 0.1
		and is_equal_approx(hit_box.position.y, bounds.position.y), "anchor and plate size in " + str(bounds)) \
		and _expect(glyph_box.get_center().distance_to(expected_center) < 0.1
		and glyph_box.size.is_equal_approx(Vector2(53, 53) * unit)
		and bounds.encloses(glyph_box) and plate.flip_v,
		"icon scale, native shape and safe location")


func _rect(item: CanvasItem) -> Rect2:
	# Only unrotated cases feed geometry checks; draw-orientation tests use readback.
	var local := (item as Sprite2D).get_rect() if item is Sprite2D else Rect2(Vector2.ZERO, (item as Control).size)
	return item.get_global_transform() * local


func _rect_json(value: Rect2) -> Array:
	return [value.position.x, value.position.y, value.size.x, value.size.y]


func _click(pt: Vector2) -> void:
	_press(pt, true)
	_press(pt, false)
	await _settle()


func _press(pt: Vector2, down: bool) -> void:
	var move := InputEventMouseMotion.new()
	move.position = pt
	move.global_position = pt
	move.button_mask = MOUSE_BUTTON_MASK_LEFT if not down else 0
	root.push_input(move, true)
	var event := InputEventMouseButton.new()
	event.position = pt
	event.global_position = pt
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(event, true)


func _settle() -> void:
	for i in range(3):
		await process_frame


func _capture(filename: String, target: Vector2i) -> bool:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if not _expect(frame != null and frame.get_size() == target, "real framebuffer: " + filename):
		return false
	_captures += 1
	return _expect(frame.save_png(_output.path_join(filename)) == OK, "save framebuffer: " + filename)


func _expect(ok: bool, detail: String) -> bool:
	if not ok:
		push_error("ORIGINAL_PC_CORNER FAIL: " + detail)
		quit(1)
		return false
	_checks += 1
	return true
