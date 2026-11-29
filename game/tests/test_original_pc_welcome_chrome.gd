extends SceneTree
## Real Windows viewport; navigate the production entry and validate actual framebuffer geometry.

var app: Control
var output := ""
var records: Array[Dictionary] = []
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, description: String) -> bool:
	records.append({"pass": ok, "check": description})
	if not ok:
		failed = true
		printerr("WELCOME FAIL: ", description)
		_finish()
	return ok


func _finish() -> void:
	if output.is_absolute_path():
		var file := FileAccess.open(output.path_join("results.json"), FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify(records, "  "))
	if not failed:
		print("NATIVE_WELCOME_CHROME_PASS ", records.size())
	quit(1 if failed else 0)


func _frames(count := 3) -> void:
	for i in count:
		await process_frame


func _wait_for(state: String) -> bool:
	var deadline := Time.get_ticks_msec() + 10000
	while app.get("state") != state and Time.get_ticks_msec() < deadline:
		await process_frame
	return _check(app.get("state") == state, "production route reached: " + state)


func _click(node: BaseButton) -> void:
	var point := node.get_global_transform_with_canvas() * (node.size * 0.5)
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	root.push_input(move, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		event.global_position = point
		root.push_input(event, true)
	await _frames()


func _draw(filename: String, window_size: Vector2i) -> bool:
	await RenderingServer.frame_post_draw
	var pixels := root.get_texture().get_image()
	return _check(
		pixels != null and pixels.get_size() == window_size and pixels.save_png(output.path_join(filename)) == OK,
		"framebuffer " + filename + " at " + str(window_size)
	)


func _near(a: float, b: float) -> bool:
	return absf(a - b) <= 1.1


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			output = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in OS.get_cmdline_user_args() and output.is_absolute_path(), "Windows isolated profile"):
		return
	root.size = Vector2i(1334, 750)
	AudioServer.set_bus_mute(0, true)
	AudioServer.add_bus()
	var meter := AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(meter, "WelcomeMeter")
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	app = scene.instantiate()
	root.add_child(app)
	if not await _wait_for("welcome"):
		return
	if not _check(app.get("accounts").recent().is_empty(), "empty test-only AppData profile, no real user account"):
		return
	var fx := app.get("_front_audio").effects as AudioStreamPlayer
	fx.bus = "WelcomeMeter"
	var chrome := app.find_child("NativeWelcomeChrome", true, false) as Control
	var notice := chrome.get_node("WelcomeTopRight/WelcomeNotice") as TextureButton
	var service := chrome.get_node("WelcomeTopRight/WelcomeService") as TextureButton
	var age := chrome.get_node("WelcomeAge") as TextureButton
	var footer := chrome.get_node("WelcomeFooter/LogoStrip") as TextureRect
	var scrim := chrome.get_node("WelcomeFooterScrim") as ColorRect
	if not _check(notice.texture_normal.get_size() == Vector2(103, 103) and service.texture_normal.get_size() == Vector2(89, 94) and age.texture_normal.resource_path.ends_with("/login_age_alert.png"), "authored atlas frame identities and dimensions"):
		return
	for physical: Vector2i in [Vector2i(1334, 750), Vector2i(2560, 1080), Vector2i(1600, 1200), Vector2i(3840, 2160)]:
		root.size = physical
		await _frames(6)
		var xf := root.get_final_transform()
		var covered := xf * scrim.get_global_rect()
		var f := xf * footer.get_global_rect()
		var s := xf * service.get_global_rect()
		var n := xf * notice.get_global_rect()
		var a := xf * age.get_global_rect()
		if not _check(root.size == physical and _near(covered.position.x, 0) and _near(covered.end.x, physical.x)
			and _near(covered.end.y, physical.y) and _near(f.end.y, physical.y)
			and _near(f.get_center().x, physical.x * 0.5) and _near(s.end.x, physical.x)
			and _near(n.end.x, s.position.x) and _near(a.position.x, 10 * xf.get_scale().x),
			"uniform aspect, edge pins and no unused scrim at " + str(physical)):
			return
		if not await _draw("welcome-%dx%d.png" % [physical.x, physical.y], physical):
			return
	root.size = Vector2i(1600, 720)
	await _frames(6)
	for pair in [[notice, "notice"], [service, "service"], [age, "age"]]:
		fx.stop()
		fx.stream = null
		await _click(pair[0])
		var overlay := app.find_child("WelcomeInfo_" + pair[1], true, false) as Control
		if not _check(overlay != null and app.get("state") == "welcome" and not overlay.get_node("WelcomeInfoText").text.is_empty(), "native hit opens the real local " + pair[1] + " panel"):
			return
		if pair[1] != "age":
			var peak := -200.0
			var cutoff := Time.get_ticks_msec() + 350
			while peak < -75.0 and Time.get_ticks_msec() < cutoff:
				peak = maxf(peak, AudioServer.get_bus_peak_volume_left_db(meter, 0))
				await process_frame
			if not _check(fx.stream != null and fx.stream.resource_path.ends_with("/TinyButton.mp3") and peak >= -75.0, "native TinyButton reaches the Windows audio mix: " + pair[1]):
				return
		elif not _check(fx.stream == null, "age notice has no invented click cue"):
			return
		var enter := app.find_child("EnterGame", true, false) as BaseButton
		await _click(enter)
		if not _check(is_instance_valid(overlay) and not app.get("_background").get("_armed"), "overlay prevents click-through into StartGame"):
			return
		await _click(overlay.get_node("Close") as Button)
		if not _check(not is_instance_valid(overlay) and chrome.is_visible_in_tree(), "close restores welcome controls"):
			return
	var start := app.find_child("EnterGame", true, false) as BaseButton
	await _click(start)
	if not await _wait_for("login"):
		return
	var login_shade := app.find_child("LoginShade", true, false) as ColorRect
	var login_rect := root.get_final_transform() * login_shade.get_global_rect()
	if not _check(_near(login_rect.position.x, 0) and _near(login_rect.end.x, root.size.x), "login modal scrim also fills the expanded sides"):
		return
	if not await _draw("login-wide.png", root.size):
		return
	_finish()
