extends SceneTree
## Real desktop GPU frames plus real game entry. No fixed load completion delay.

const Boot := preload("res://presentation/original_pc/front/boot_view.gd")
const Prefs := preload("res://application/client_preferences.gd")
const NATIVE := Vector2i(1334, 750)
const WIDE := Vector2i(1600, 720)
var _out := ""
var _checks: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out)
			and DirAccess.get_files_at(_out).is_empty(), "real Windows viewport, isolated capture"):
		return
	create_timer(18.0).timeout.connect(func() -> void: _check(false, "test watchdog"))
	root.size = NATIVE
	Prefs.live().choose_motion("full")
	var path := String(ProjectSettings.get_setting("application/run/main_scene"))
	var app: Control = (load(path) as PackedScene).instantiate()
	root.add_child(app)
	var first := app.get_node_or_null("NativeLoading") as Boot
	if not _check(app.state == "loading" and first != null and _exact_nodes(first), "production _ready uses the two real Spine loops"):
		return
	var start := Time.get_ticks_msec()
	while app.state == "loading" and Time.get_ticks_msec() - start < 10000:
		await process_frame
	var natural_wait := Time.get_ticks_msec() - start
	if not _check(app.state == "welcome" and app.find_child("EnterGame", true, false) != null
			and not is_instance_valid(first), "actual local data delivered, welcome entered and loader freed"):
		return
	root.remove_child(app)
	app.queue_free()

	# Natural resource prep may complete before many frames on a warm cache.
	# Exercise the exact shared view without holding the production front artificially.
	var specimen := Boot.new()
	root.add_child(specimen)
	specimen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not _check(_exact_nodes(specimen) and _bounds(specimen), "source center, bottom 30, 24px color and source-size art"):
		return
	var hashes := {}
	var latest := {}
	for rig in specimen._rigs:
		rig.pose_sampled.connect(func(packet: Array, _multi: bool) -> void: latest[rig.name] = hash(packet))
	await RenderingServer.frame_post_draw
	if not await _frame("01-native-boot-a.png"):
		return
	hashes = latest.duplicate()
	await create_timer(0.32).timeout
	if not await _frame("02-native-boot-b.png"):
		return
	if not _check(hashes.size() == 2 and latest.size() == 2 and latest.LoadingParticles != hashes.LoadingParticles
			and latest.LoadingLogo != hashes.LoadingLogo, "both authored loop poses change across rendered frames"):
		return
	root.size = WIDE
	await process_frame
	if not await _frame("03-native-boot-wide.png"):
		return
	if not _check(_bounds(specimen) and specimen.size.aspect() > 2.0, "wide view re-centers rigs and keeps hint anchored"):
		return
	specimen.fail("fixture: preparation failed")
	var durations := [specimen._rigs[0].duration, specimen._rigs[1].duration]
	var frozen := latest.duplicate()
	await create_timer(0.15).timeout
	if not _check(not specimen.is_processing() and latest == frozen and specimen._status.text == "fixture: preparation failed",
			"real error terminates animation and shows status without false progress"):
		return
	root.remove_child(specimen)
	specimen.queue_free()
	var still := Boot.new()
	still.animate = false
	root.add_child(still)
	still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not _check(_exact_nodes(still) and not still.is_processing(), "reduced/off retains initial native pose without ticking"):
		return
	root.remove_child(still)
	still.queue_free()
	print("PC_FULLSCREEN_BOOT PASS ", _checks.size(), " checks; renderer ", RenderingServer.get_current_rendering_method())
	var f := FileAccess.open(_out.path_join("boot-results.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks": _checks, "paths": path, "natural_wait_ms": natural_wait,
		"durations": durations}, "  "))
	quit()


func _exact_nodes(view: Boot) -> bool:
	return (view._rigs.size() == 2 and view._rigs[0].name == "LoadingParticles" and view._rigs[1].name == "LoadingLogo"
		and view._rigs[0].duration > 0.0 and view._rigs[1].duration > 0.0
		and view._rigs.all(func(rig: Node2D) -> bool: return rig.scale == Vector2.ONE)
		and view._background.texture != null and view._background.texture.get_size() == Vector2(1534, 750)
		and view._strip.texture != null and view._strip.texture.get_size() == Vector2(1169, 40)
		and view._status.get_theme_font_size("font_size") == 24 and view._status.get_theme_color("font_color") == Boot.INK)


func _bounds(view: Boot) -> bool:
	return (view._background.size.is_equal_approx(view.size)
		and view._rigs.all(func(rig: Node2D) -> bool: return rig.position.is_equal_approx(view.size * 0.5))
		and is_equal_approx(view._strip.position.y + view._strip.size.y, view.size.y - 30.0)
		and is_equal_approx(view._strip.position.x + view._strip.size.x * 0.5, view.size.x * 0.5))


func _frame(file: String) -> bool:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	return _check(image.get_size() == root.size and image.save_png(_out.path_join(file)) == OK, "GPU frame " + file)


func _check(ok: bool, what: String) -> bool:
	if ok:
		_checks.append(what)
		return true
	printerr("PC_FULLSCREEN_BOOT FAIL: ", what)
	quit(1)
	return false
