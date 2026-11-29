extends SceneTree
## Windows real-window regression. Use an isolated APPDATA for both invocations.
## First run writes its account preferences; --display-qa-reopen checks a new process.

const App := preload("res://presentation/original_pc/front/front_shell.gd")
const Prefs := preload("res://application/client_preferences.gd")
const EXPECTED := [60, 144, 165, 240]
const ACCOUNT := "qingli-output-windows-qa-v1"
const PASSWORD := "demo-fixture-only"

var _app: App
var _checks: Array[Dictionary] = []
var _failed := false
var _out := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String, data: Variant = null) -> void:
	_checks.append({"ok": ok, "check": label, "evidence": data})
	if not ok:
		_failed = true
		push_error("Display QA: " + label)


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _center(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size * 0.5)


func _click(control: Control) -> void:
	var at := _center(control)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event, true)
	await _frames(2)


func _find(id: String) -> Control:
	return _app._overlay.find_child(id, true, false) as Control


func _pick_popup(menu: PopupMenu, index: int) -> void:
	menu.set_focused_item(index)
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	key.window_id = root.get_window_id() if menu.is_embedded() else menu.get_window_id()
	key.physical_keycode = KEY_ENTER
	Input.parse_input_event(key)
	await _frames(3)


func _resolution_index(choices: OptionButton, key: String) -> int:
	for i in choices.item_count:
		if choices.get_item_metadata(i) == key:
			return i
	return -1


func _window_size_smoke() -> void:
	var choices := _find("WindowResolution") as OptionButton
	var prefs := Prefs.live()
	var original_extent := root.size
	var native_size := DisplayServer.screen_get_size(root.current_screen)
	var index := _resolution_index(choices, "1280x720")
	_check(choices.get_item_metadata(0) == "auto" and root.content_scale_size == Vector2i(1334, 750)
		and not choices.disabled, "Original preset dropdown includes custom without changing the design scale")
	if index == -1:
		print("No 1280x720 desktop work area; skipping optional resolution transform")
		return
	await _click(choices)
	_check(choices.get_popup().visible, "Resolution dropdown opens with a real pointer click")
	await _pick_popup(choices.get_popup(), index)
	await _frames(8)
	_check(prefs.retail_window_resolution == "1280x720" and root.size == Vector2i(1280, 720)
		and root.content_scale_size == Vector2i(1334, 750) and DisplayServer.screen_get_size(root.current_screen) == native_size,
		"Window preset resizes this window only (display mode and base canvas unchanged)",
		{"client": root.size, "screen": native_size, "design": root.content_scale_size})
	await _click(_find("WindowMode"))
	await _frames(8)
	_check(root.mode == Window.MODE_FULLSCREEN and choices.disabled and DisplayServer.screen_get_size(root.current_screen) == native_size,
		"Window mode is true nonexclusive fullscreen and disables window sizing")
	await _click(_find("WindowMode"))
	await _frames(8)
	_check(root.mode == Window.MODE_WINDOWED and root.size == Vector2i(1280, 720) and not choices.disabled,
		"Return from fullscreen restores the working window preset")
	await _click(choices)
	await _pick_popup(choices.get_popup(), 0)
	_check(prefs.retail_window_resolution == "auto" and root.size == Vector2i(1280, 720),
		"Custom selection leaves the current window geometry alone")
	root.size = original_extent
	await _frames(8)


func _check_settings_layout() -> void:
	var pane := _find("NativeSettingPane")
	var frame := _find("NativeSettingsFrame") as NinePatchRect
	var first := _find("TabSystem") as TextureButton
	var next := _find("TabGame") as TextureButton
	var scroll := _find("NativeSettingsScroll") as ScrollContainer
	_check(pane.position == (Vector2(1334, 750) - Vector2(793, 562)) * 0.5
		and frame.size == Vector2(793, 562) and frame.texture.get_size() == Vector2(300, 300)
		and frame.patch_margin_left == 100 and frame.patch_margin_bottom == 100,
		"Retail padded nine-patch panel and design-space center")
	_check(first.position == Vector2(-122, 18) and first.size == Vector2(214, 106)
		and next.position.y - first.position.y == 81 and first.disabled,
		"Source-sized side tabs use native relative origin and pitch")
	_check(scroll.position == Vector2(100, 30) and scroll.size == Vector2(693, 462)
		and scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_SHOW_NEVER,
		"Native scroll viewport clips content without showing a scrollbar")
	var wheel := InputEventMouseButton.new()
	wheel.position = _center(scroll)
	wheel.global_position = wheel.position
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	for i in 4:
		wheel.pressed = true
		root.push_input(wheel, true)
		var up := wheel.duplicate() as InputEventMouseButton
		up.pressed = false
		root.push_input(up, true)
	await _frames(4)
	var voice := _find("Audio_voice")
	_check(scroll.scroll_vertical > 0 and scroll.get_global_rect().encloses(voice.get_global_rect()),
		"Pointer wheel reaches the tucked-away third sound row", scroll.scroll_vertical)
	await _shot("display-sound-rows.png")
	scroll.scroll_vertical = 0
	await _frames(3)


func _select_cap(cap: int) -> void:
	var fps := _find("FrameCap") as OptionButton
	await _click(fps)
	var menu := fps.get_popup()
	_check(menu.visible, "FPS dropdown opens with a real pointer click", cap)
	if cap == 144:
		await _shot("display-dropdown.png")
	await _pick_popup(menu, fps.get_item_index(cap))
	_check(not menu.visible and fps.get_selected_id() == cap and Engine.max_fps == cap,
		"Dropdown selects and applies the engine cap", [cap, fps.get_selected_id(), Engine.max_fps])


func _measure_fps() -> float:
	# Allow presentation and shader transients from opening the dropdown to settle.
	await create_timer(0.25).timeout
	var start := Time.get_ticks_usec()
	var frames := 0
	while Time.get_ticks_usec() - start < 700_000:
		await process_frame
		frames += 1
	return snappedf(frames * 1_000_000.0 / float(Time.get_ticks_usec() - start), 0.1)


func _status() -> Dictionary:
	return _app._display.output_status()


func _shot(name: String) -> void:
	if _out.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(_out.get_base_dir().path_join(name)) == OK, "Saved live UI screenshot", name)


func _army8_smoke() -> void:
	_app._close_overlay()
	_app._classic()
	await _click(_app._classic_view.find_child("Section_army8", true, false) as Control)
	var intro: AnimationPlayer = _app._classic_view._creation
	if intro and intro.is_playing(): await intro.animation_finished
	await _click(_app._classic_view.find_child("StartGame", true, false) as Control)
	var prepare_deadline := Time.get_ticks_msec() + 14000
	while is_instance_valid(_app._board) and _app._board._page == "prepare" and Time.get_ticks_msec() < prepare_deadline:
		await process_frame
	var picker := _app._board.get_node_or_null("DisplaySurface/Surface/MilitaryPicker") if is_instance_valid(_app._board) else null
	if picker == null and is_instance_valid(_app._board):
		picker = _app._board.find_child("MilitaryPicker", true, false)
	_check(_app.state == "match" and picker != null, "Windows D3D12 production path opens the Army8 picker")
	if picker == null:
		return
	var hero := picker.find_child("Hero_*", true, false) as Control
	_check(hero != null, "Production picker shows an actionable portrait")
	if hero == null:
		return
	await _click(hero)
	await _click(picker.find_child("ConfirmGeneral", true, false) as Control)
	var until := Time.get_ticks_msec() + 17000
	while not is_instance_valid(_app._board._table) and Time.get_ticks_msec() < until:
		await process_frame
	var view: Dictionary = _app._board._session.current_view()
	_check(is_instance_valid(_app._board._table) and view.get("players", []).size() == 8,
		"Actual Army8 board renders under the saved output configuration", _status())
	await _shot("display-army8.png")


func _finish() -> void:
	if not _out.is_empty():
		var file := FileAccess.open(_out, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify({
				"engine": Engine.get_version_info().string,
				"device": RenderingServer.get_video_adapter_name(),
				"driver": RenderingServer.get_current_rendering_driver_name(),
				"method": RenderingServer.get_current_rendering_method(),
				"status": _status() if is_instance_valid(_app) and is_instance_valid(_app._display) else {},
				"checks": _checks,
			}, "  ") + "\n")
	print("QINGLI_DISPLAY_LIVE ", "FAIL" if _failed else "PASS", " (", _checks.size(), " checks)")
	quit(1 if _failed else 0)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--display-qa-output="):
			_out = arg.trim_prefix("--display-qa-output=")
	var reopen := "--display-qa-reopen" in args
	var compat := "--display-qa-compat" in args
	if not OS.has_feature("windows") or DisplayServer.get_name().to_lower() == "headless":
		_check(false, "This test requires an actual Windows window")
		_finish()
		return
	root.size = Vector2i(1334, 750)
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	_app = scene.instantiate() as App
	root.add_child(_app)
	for frame in 180:
		if _app.state == "welcome":
			break
		await process_frame
	_check(_app.state == "welcome", "Production project opens its welcome scene", _app.state)
	if _app.state != "welcome":
		_finish()
		return
	_app._login_page()
	_app._account.text = ACCOUNT
	_app._password.text = PASSWORD
	await _click(_app._page.get_node("LoginSubmit") as Control)
	_check(_app.state == "lobby", "Production local login enters the lobby", _app.state)
	if _app.state != "lobby":
		_finish()
		return
	_app._lobby_settings()
	await _frames(4)
	var prefs := Prefs.live()
	var fps := _find("FrameCap") as OptionButton
	if fps == null:
		_check(false, "Production display tab contains the FPS dropdown")
		_finish()
		return
	_check(RenderingServer.get_current_rendering_driver_name() ==
		("opengl3" if compat else "d3d12"), "Expected actual Windows rendering driver")
	var found: Array[int] = []
	for i in fps.item_count:
		found.append(fps.get_item_id(i))
	_check(found == EXPECTED, "FPS dropdown contains only 60 / 144 / 165 / 240", found)

	if compat:
		var hdr := _find("HDROutput") as Button
		_check(hdr.disabled and not _status().hdr_available and not _status().hdr_enabled,
			"Compatibility mode shows HDR as unavailable, not as an active output", _status())
		await _shot("display-compat-sdr.png")
		_finish()
		return

	if reopen:
		_check(prefs.frame_cap == 240 and prefs.vsync and prefs.hdr_output and fps.get_selected_id() == 240,
			"New process restores this local account's three display preferences")
		_check(_status().frame_cap == 240 and _status().vsync_mode == DisplayServer.VSYNC_ENABLED,
			"New process reapplies saved output choices to the engine", _status())
		_check(_status().hdr_requested,
			"New process reapplies actual HDR request, independently of which monitor is active", _status())
		if _resolution_index(_find("WindowResolution") as OptionButton, "1280x720") >= 0:
			_check(prefs.retail_window_resolution == "1280x720" and root.size == Vector2i(1280, 720)
				and root.content_scale_size == Vector2i(1334, 750),
				"New process reapplies the current account's persisted window size", root.size)
		var hz: float = _status().refresh_hz
		if hz > 0.0 and hz < 240.0:
			var paced := await _measure_fps()
			_check(paced <= hz * 1.12, "VSync paces a 240 FPS request to the current screen refresh",
				[hz, paced])
		await _shot("display-restored.png")
		await _army8_smoke()
		_finish()
		return

	_check(prefs.frame_cap == 60 and prefs.vsync and not prefs.hdr_output, "Clean account defaults to 60 FPS, VSync on, HDR off")
	await _check_settings_layout()
	await _window_size_smoke()
	await _click(_find("VSync"))
	_check(not prefs.vsync and _status().vsync_mode == DisplayServer.VSYNC_DISABLED,
		"VSync off is applied to the real window", _status())
	var measured: Array[float] = []
	for cap: int in EXPECTED:
		await _select_cap(cap)
		var actual := await _measure_fps()
		measured.append(actual)
		_check(actual <= cap * 1.08, "Actual real-window rendered loop respects the configured FPS cap", [cap, actual])
	_check(measured[0] >= 45.0 and measured[3] > measured[0] + 15.0,
		"Higher FPS caps change the measured loop throughput with VSync off", measured)
	await _click(_find("VSync"))
	_check(prefs.vsync and _status().vsync_mode == DisplayServer.VSYNC_ENABLED,
		"VSync on is applied again to the real window", _status())
	var hdr_status: Dictionary = _status()
	_check(hdr_status.hdr_available and not hdr_status.hdr_requested and not hdr_status.hdr_enabled,
		"D3D12 backend is wired; no HDR output was requested by default", hdr_status)
	await _click(_find("HDROutput"))
	await create_timer(1.15).timeout
	hdr_status = _status()
	_check(prefs.hdr_output and hdr_status.hdr_requested,
		"HDR click reaches Windows DisplayServer native request, not only HDR 2D", hdr_status)
	var label := _find("HDROutputStatus") as Label
	_check((label.text.contains("HDR 已启用")) == hdr_status.hdr_enabled,
		"Display UI accurately distinguishes requested SDR from active HDR", label.text)
	await _shot("display-native.png")
	await _click(_find("HDROutput"))
	_check(not _status().hdr_requested and not _status().hdr_enabled, "HDR off clears the engine request", _status())
	await _click(_find("HDROutput"))
	var choices := _find("WindowResolution") as OptionButton
	var preset := _resolution_index(choices, "1280x720")
	if preset >= 0:
		await _click(choices)
		await _pick_popup(choices.get_popup(), preset)
		var saved := ConfigFile.new()
		_check(saved.parse(String(_app.accounts.current.prefs)) == OK
			and saved.get_value("display", "pc_window_resolution") == "1280x720",
			"Chosen window size is written to this local account's new key")
	_finish()
