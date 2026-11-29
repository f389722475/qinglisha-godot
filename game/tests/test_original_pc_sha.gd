extends SceneTree
## Two checks on the same scene: sequenced native playback and deterministic scrubs
## for framebuffer comparison with the original renderer.

const Scene := preload("res://presentation/original_pc/sha/sha_effect.tscn")
const Effect := preload("res://presentation/original_pc/sha/sha_effect.gd")
const DemoScene := preload("res://tests/original_pc_sha_demo.tscn")
const MATTE := Color(24.0 / 255, 22.0 / 255, 19.0 / 255)
const LIGHT_MATTE := Color(186.0 / 255, 159.0 / 255, 113.0 / 255)
const BASE := Vector2i(1334, 750)
const SPRITES := [&"sha_c", &"sha-a_Copy_Copy", &"sha-a_Copy", &"sha-a", &"sha-b"]
var _out := ""
var _proof: Dictionary = {"frames": {}, "responsive": []}
var _effect: Effect
var _checks := 0
var _captures := 0
var _finished := 0
var _clicks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _check("--isolated-prefs" in OS.get_cmdline_user_args() and _out.is_absolute_path()
			and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(), "new capture dir"):
		return
	if not _check(DisplayServer.get_name().to_lower() != "headless", "real display required"):
		return
	root.unresizable = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = BASE
	var canvas := Control.new()
	root.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var matte := ColorRect.new()
	canvas.add_child(matte)
	matte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	matte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	matte.color = MATTE
	_effect = Scene.instantiate() as Effect
	canvas.add_child(_effect)
	_effect.playback_finished.connect(func() -> void: _finished += 1)
	if not _check(not _effect.visible and _effect.place_at(Vector2(BASE) / 2, Vector2(BASE)), "starts hidden"):
		return
	await _settle()

	# Ascend all ticks, then reverse selected ticks to catch stale key state.
	for f in range(26):
		_effect.show_frame(f)
		_proof.frames[str(f)] = _state()
		if not await _capture("godot-f%02d.png" % f, BASE):
			return
	for f in [0, 8, 6, 2, 0, 25]:
		_effect.show_frame(f)
		if not _check(_state() == _proof.frames[str(f)], "out-of-order seek %d" % f):
			return
	if not _check(_finished == 0, "scrubbing cannot emit animation end"):
		return
	matte.color = LIGHT_MATTE
	for f in [0, 6, 24, 25]:
		_effect.show_frame(f)
		if not await _capture("godot-light-f%02d.png" % f, BASE):
			return
	matte.color = MATTE

	var clock := _effect.get_node("AnimationPlayer") as AnimationPlayer
	clock.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_effect.play_once()
	# Probe both sides of each quantized frame, with one uninterrupted play
	# rather than a seek or a scene reload per frame.
	var t := 0.0
	for f in range(25):
		for phase in [0.1, 0.9]:
			var next: float = (f + phase) / Effect.SOURCE_RATE
			clock.advance(next - t)
			t = next
			if not _check(_state() == _proof.frames[str(f)] and _effect.visible,
					"sequential step at %.1f holds tick %d" % [(f + phase), f]):
				return
	clock.advance(0.02)
	if not _check(_finished == 1 and not _effect.visible and _state() == _proof.frames["25"],
			"manual clock reaches a transparent frame 25 exactly once"):
		return
	_finished = 0
	clock.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE

	# Center and an off-axis source position, tested at three extra real sizes.
	for target: Vector2i in [Vector2i(1600, 720), Vector2i(1024, 768), Vector2i(540, 760)]:
		root.size = target
		await _settle()
		var center := (Vector2(target) * Vector2(0.68, 0.52)).round()
		var k := minf(target.x / 1334.0, target.y / 750.0)
		if not _check(canvas.size.is_equal_approx(Vector2(target)) and _effect.place_at(center, canvas.size), "real resize"):
			return
		_effect.show_frame(6)
		var main := _effect.get_node("sha-b") as Sprite2D
		var echo := _effect.get_node("sha-a_Copy_Copy") as Sprite2D
		if not _check(main.global_position.is_equal_approx(center)
				and echo.global_position.is_equal_approx(center + Vector2(3, -10.5) * k)
				and _effect.scale.is_equal_approx(Vector2.ONE * k), "source pivot and equal scaling"):
			return
		var file := "source-%dx%d.png" % [target.x, target.y]
		_proof.responsive.append({"size": [target.x, target.y], "origin": [center.x, center.y], "scale": k, "capture": file})
		if not await _capture(file, target):
			return
	var prior := _effect.position
	if not _check(not _effect.place_at(Vector2.INF, canvas.size) and _effect.position == prior,
			"reject invalid layout without disturbing the effect"):
		return

	# A native button under the effect still gets input, even in the opaque part.
	var underneath := Button.new()
	underneath.position = prior - Vector2(24, 24)
	underneath.custom_minimum_size = Vector2(48, 48)
	underneath.size = Vector2(48, 48)
	underneath.focus_mode = Control.FOCUS_NONE
	underneath.pressed.connect(func() -> void: _clicks += 1)
	canvas.add_child(underneath)
	canvas.move_child(underneath, _effect.get_index())
	_mouse(prior, true)
	_mouse(prior, false)
	if not _check(_clicks == 1, "effect does not intercept a button below it"):
		return
	underneath.queue_free()

	_effect.play_once()
	if not _check(_effect.visible and _state() == _proof.frames["0"], "one-shot starts at source frame zero"):
		return
	var start := Time.get_ticks_msec()
	await create_timer(0.085).timeout
	if not _check(_effect.visible and _finished == 0 and _state() != _proof.frames["0"], "clock really advances"):
		return
	_effect.place_at(prior + Vector2(25, -15), canvas.size)
	if not _check(_state() != _proof.frames["0"], "moving during playback does not rewind"):
		return
	while _finished == 0 and Time.get_ticks_msec() - start < 900:
		await process_frame
	var elapsed := Time.get_ticks_msec() - start
	if not _check(_finished == 1 and not _effect.visible and elapsed >= 365 and elapsed <= 650,
			"one-shot finishes at approx 25/60 seconds and hides: %d ms" % elapsed):
		return
	_effect.play_once()
	await create_timer(0.075).timeout
	_effect.play_once()
	if not _check(_state() == _proof.frames["0"], "retrigger restarts cleanly"):
		return
	_effect.stop_and_hide()
	await create_timer(0.46).timeout
	if not _check(not _effect.visible and _finished == 1, "cancel hides with no delayed finish signal"):
		return

	# Exercise the actual demo's wiring independently from direct test requests.
	canvas.free()
	root.size = BASE
	var demo := DemoScene.instantiate()
	root.add_child(demo)
	await _settle()
	var slider: HSlider = demo.get_node("%Frame")
	slider.value = 10.0
	var side: Button = demo.get_node("%Side")
	var side_at := side.get_global_rect().get_center()
	_mouse(side_at, true)
	_mouse(side_at, false)
	await _settle()
	if not _check(side.button_pressed and demo.effect.position.x > 667 and demo.get_node("%Readout").text.contains("10"),
			"demo slider and click change frame and seat"):
		return
	if not await _capture("sha-demo.png", BASE):
		return

	var report := FileAccess.open(_out.path_join("godot-states.json"), FileAccess.WRITE)
	if not _check(report != null, "write evidence"):
		return
	_proof["status"] = "PASS"
	_proof["checks"] = _checks
	_proof["captures"] = _captures
	_proof["elapsed_playback_ms"] = elapsed
	_proof["engine"] = Engine.get_version_info().string
	_proof["display"] = DisplayServer.get_name()
	_proof["adapter"] = RenderingServer.get_video_adapter_name()
	report.store_string(JSON.stringify(_proof, "  ") + "\n")
	report.close()
	print("ORIGINAL_PC_SHA PASS: %d assertions, %d renderer captures, one shot %d ms" % [_checks, _captures, elapsed])
	quit()


func _state() -> Array:
	var out: Array = []
	for path in SPRITES:
		var sprite := _effect.get_node(NodePath(path)) as Sprite2D
		var rgba := sprite.self_modulate
		out.append({"name": str(path), "pos_xy": [sprite.position.x, sprite.position.y],
			"scale_xy": [sprite.scale.x, sprite.scale.y], "opacity": roundi(rgba.a * 255),
			"rgb": [roundi(rgba.r * 255), roundi(rgba.g * 255), roundi(rgba.b * 255)]})
	return out


func _capture(file: String, wanted: Vector2i) -> bool:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not _check(image != null and image.get_size() == wanted, "framebuffer " + file):
		return false
	_captures += 1
	return _check(image.save_png(_out.path_join(file)) == OK, "save " + file)


func _settle() -> void:
	for i in range(4):
		await process_frame


func _mouse(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	root.push_input(event, true)


func _check(ok: bool, description: String) -> bool:
	if not ok:
		push_error("ORIGINAL_PC_SHA FAIL: " + description)
		quit(1)
		return false
	_checks += 1
	return true
