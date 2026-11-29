extends SceneTree
## Runtime policy check only. Do not open or test a portrait layout.

const App := preload("res://presentation/liuli/main.tscn")
const Preferences := preload("res://application/client_preferences.gd")
const Presets := preload("res://presentation/display_surface.gd")
var _errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check("--isolated-prefs" in OS.get_cmdline_user_args(), "must not use the user's config"):
		quit(1)
		return
	var prefs: Node = Preferences.live()
	var legacy := ConfigFile.new()
	# An old config must be tolerated without migrating its file on startup.
	legacy.set_value("display", "aspect", "9:20")
	legacy.set_value("display", "window_resolution", "720x1280")
	legacy.set_value("display", "render_resolution", "1080x2400")
	var fixture_path: String = prefs.path.get_basename() + "-legacy.cfg"
	if not _check(legacy.save(fixture_path) == OK, "isolated legacy settings fixture"):
		quit(1)
		return
	prefs.path = fixture_path
	var old_bytes := FileAccess.get_file_as_bytes(fixture_path)
	prefs.read_saved()
	_check(prefs.aspect == "auto" and prefs.resolution_for("window") == "auto"
		and prefs.resolution_for("render") == "auto" and FileAccess.get_file_as_bytes(fixture_path) == old_bytes,
		"deprecated keys fall back without overwriting user settings at read")
	root.size = Vector2i(1600, 720)
	var app := App.instantiate()
	root.add_child(app)
	await process_frame
	var surface := app.find_child("DisplaySurface", true, false) as Presets
	_check(surface.fitted_rect == surface.safe_rect
		and is_equal_approx(surface.fitted_rect.size.aspect(), 20.0 / 9.0), "Auto follows a wide current window")
	prefs.choose_aspect("16:9")
	await process_frame
	_check(is_equal_approx(surface.fitted_rect.size.aspect(), 16.0 / 9.0)
		and surface.fitted_rect.get_center().is_equal_approx(surface.safe_rect.get_center()), "fixed wide preset letterboxes")
	for id: String in Preferences.ASPECTS:
		var dim: Vector2i = Preferences.ASPECTS[id]
		_check(id == "auto" or dim.x > dim.y, "horizontal aspect only: " + id)
	for id: String in Preferences.RESOLUTIONS:
		var dim: Vector2i = Preferences.RESOLUTIONS[id]
		_check(id == "auto" or dim.x > dim.y, "horizontal resolution only: " + id)
	_check(int(ProjectSettings.get_setting("display/window/handheld/orientation")) == DisplayServer.SCREEN_LANDSCAPE,
		"mobile project orientation is landscape (configuration only)")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	if _errors == 0:
		print("LANDSCAPE_PRESETS PASS: wide auto and fixed ratio; legacy portrait preferences read safely")
	quit(int(_errors != 0))


func _check(value: bool, label: String) -> bool:
	if not value:
		_errors += 1
		push_error("LANDSCAPE PRESETS: " + label)
	return value
