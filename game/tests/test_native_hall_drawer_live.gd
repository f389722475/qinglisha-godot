extends "res://tests/test_native_demo_front.gd"
## Original LobbyMenuDlg: real window, rendered hit targets, motion and actual local pages.

const SIZES := [Vector2i(1334, 750), Vector2i(3840, 2160), Vector2i(2560, 1080), Vector2i(1024, 768)]
const ITEMS := ["LocalRecords", "LocalReplays", "LobbySettings", "Resources", "Privacy", "Logout"]

func _run() -> void:
	create_timer(35).timeout.connect(func() -> void: ck(false, "drawer test deadline"))
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="):
			out = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args
		and out.is_absolute_path() and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),
		"real Windows and fresh isolated capture directory"):
		return
	root.size = SIZES[0]
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	app = scene.instantiate()
	root.add_child(app)
	if not await wait_for("welcome", 12) or not await tap("EnterGame") or not await wait_for("login") 		or not await signin("drawer-pc-native-022", PASS_A):
		return
	var hall: Control = app._hall
	var nick := hall.find_child("ProfileNickname", true, false) as Label
	var scope := hall.find_child("LocalProfileScope", true, false) as Label
	var name_hit := btn("ProfileName")
	if not ck(nick.get_theme_font("font").get_string_size(nick.text, HORIZONTAL_ALIGNMENT_LEFT,
		-1, nick.get_theme_font_size("font_size")).x > nick.size.x
		and nick.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS
		and nick.get_rect().end.x + 8 <= scope.position.x
		and name_hit.size.x <= nick.size.x and name_hit.tooltip_text == nick.text,
		"long local nickname trims before the scope badge without losing its full tooltip"):
		return
	if not await tap("HallPlus") or not _geometry(hall):
		return
	var panel: Control = hall.sheet.get_node("Panel")
	var initial_xf := panel.get_global_transform_with_canvas()
	var stage_xf: Transform2D = hall.sheet.get_global_transform_with_canvas()
	var settings := btn("LobbySettings")
	await click_here(settings.get_global_transform_with_canvas() * (settings.size / 2 + Vector2(0, 44)))
	if not ck(not is_instance_valid(app._overlay), "click within the slot but outside its original icon is ignored"):
		return
	await mouse(stage_xf * Vector2(30, 80), true)
	if not ck(not hall._drawer_closing, "press outside alone keeps the drawer open"):
		return
	await mouse(initial_xf * Vector2(46, 92), false)
	if not ck(is_instance_valid(hall.sheet) and not hall._drawer_closing,
		"outside press released inside the body is not a dismissal"):
		return
	await click_here(initial_xf * Vector2(65, 27))
	if not ck(hall._drawer_closing and is_instance_valid(hall.sheet), "release on top ornament animates dismissal"):
		return
	var closing_corner: Control = hall.sheet.get_node("ClosingCorner")
	var frozen_corner := closing_corner.position
	if not ck(frozen_corner == hall.sheet.size - Vector2(114, 134)
		and not panel.get_node("DrawerClose").visible and panel.position.y > hall.sheet.size.y - panel.size.y,
		"only a static corner remains at the screen edge while the panel descends"):
		return
	await create_timer(0.20).timeout
	if not ck(not is_instance_valid(hall.sheet) and root.gui_get_focus_owner() == btn("HallPlus")
		and app._front_audio.effects.stream.resource_path.ends_with("/PopUp.mp3"),
		"original dismissal cue, transition cleanup and return of focus"):
		return

	if not await tap("HallPlus") or not await tap("LobbySettings") or not _overlay("HallSettingsPanel"):
		return
	if not await tap("Close") or not ck(is_instance_valid(hall.sheet), "settings returns to its drawer"):
		return
	if not await tap("LocalRecords") or not _overlay("HallRecords") or not await tap("Close"):
		return
	if not await tap("LocalReplays") or not _overlay("HallReplays") or not await tap("Close"):
		return
	if not await tap("Resources") or not ck(is_instance_valid(btn("VerifyArt")), "real local resource checker") 		or not await tap("Close") or not await tap("Privacy") or not _overlay("LocalPrivacy") or not await tap("Close"):
		return
	if not await tap("Logout") or not _overlay("Confirm") or not await tap("Dismiss") 		or not ck(app.state == "lobby" and is_instance_valid(hall.sheet), "cancelling logout returns to the same drawer"):
		return
	await _draw("01-native-1334.png")

	for i in range(1, SIZES.size()):
		root.size = SIZES[i]
		# An OS resize and the root Control update can arrive in separate frames.
		# Wait for the new aspect and the existing drawer geometry as one settled snapshot.
		var deadline := Time.get_ticks_msec() + 1800
		while not _layout_settled(hall, SIZES[i]) and Time.get_ticks_msec() < deadline:
			await process_frame
		if not ck(_layout_settled(hall, SIZES[i]), "actual resized Windows viewport and settled aspect " + str(SIZES[i])) \
			or not _geometry(hall):
			return
		await _draw("%02d-%dx%d.png" % [i + 1, root.size.x, root.size.y])
		# One real button at each resized extent, projected through the stage transform.
		if not await tap("Privacy") or not _overlay("LocalPrivacy") or not await tap("Close"):
			return
	if not await tap("DrawerClose") or not ck(not is_instance_valid(hall.sheet), "close button works at the 4:3 edge"):
		return
	Prefs.live().choose_motion("off")
	if not await tap("HallPlus") or not ck(hall._drawer_progress == 1.0, "opening with motion disabled eventually fully opens"):
		return
	panel = hall.sheet.get_node("Panel")
	await click_here(hall.sheet.get_global_transform_with_canvas() * Vector2(55, 40))
	if not ck(not is_instance_valid(hall.sheet) and not hall._drawer_motion.is_valid(),
		"outside release dismisses synchronously with motion disabled"):
		return
	app.queue_free()
	await frames(20)
	_write()
	print("PC_NATIVE_DRAWER_PASS ", proofs.size())
	quit(0)

func _overlay(id: String) -> bool:
	return ck(is_instance_valid(app._overlay) and app._overlay.name == id, "opens " + id)

func _layout_settled(hall: Control, window: Vector2i) -> bool:
	if root.size != window:
		return false
	var sheet: Control = hall.sheet
	var panel: Control = sheet.get_node("Panel")
	var art: Control = panel.get_node("Backdrop")
	var extent := sheet.size
	# Root content scaling rounds to whole design pixels.
	return absf(extent.x / extent.y - float(window.x) / window.y) < 0.002 \
		and panel.size.is_equal_approx(Vector2(extent.x, 240)) \
		and is_equal_approx(panel.position.y, extent.y - 240) and art.size.is_equal_approx(panel.size)

func _geometry(hall: Control) -> bool:
	var sheet: Control = hall.sheet
	var panel: Control = sheet.get_node("Panel")
	var extent := panel.size
	var bg := panel.get_node("Backdrop") as NinePatchRect
	var px := extent.x
	var gap := (px - 240.0 - 110.0 - 6.0 * 86.0) / 9.0
	if gap <= 0.0:
		gap = 10.0
	proofs.append({"window_px":str(root.size),"frame": str(hall._frame),"app":str(app.size),
		"sheet":str(sheet.size),"panel":str(extent),"panel_top":panel.position.y,
		"expected_top":sheet.size.y-240,"nine":str(bg.size),"caps":[bg.patch_margin_left,bg.patch_margin_top]})
	if not ck(extent.is_equal_approx(Vector2(sheet.size.x, 240)) and is_equal_approx(panel.position.y, sheet.size.y - 240)
		and bg.size.is_equal_approx(extent) and bg.texture.get_size() == Vector2(24, 346)
		and bg.patch_margin_left == 8 and bg.patch_margin_top == 115,
		"two visible groups drive 240px native height with unstretched nine-patch caps"):
		return false
	var rule := panel.get_node("Rule2") as ColorRect
	var mine := panel.get_node("Heading2") as Label
	var sys := panel.get_node("Heading4") as Label
	if not ck(mine.text == "我的:" and sys.text == "系统:" and mine.get_theme_font_size("font_size") == 30
		and rule.position == Vector2(120, 119) and rule.size == Vector2(px - 240, 1)
		and not panel.has_node("Heading3") and not panel.has_node("Bag") and not panel.has_node("Mail"),
		"original row prefixes, divider, and no vacant rewards or fake service rows"):
		return false
	for i in ITEMS.size():
		var slot := panel.get_node("Slot" + ITEMS[i]) as Control
		var b := slot.get_node(ITEMS[i]) as Button
		var cx := 273.0 + gap + maxi(0, i - 1) * (86.0 + gap)
		var cy := 60.0 if i == 0 else 180.0
		if not ck(slot.size == Vector2(105, 103) and b.size == Vector2(107, 82)
			and (slot.position + b.position + b.size / 2).is_equal_approx(Vector2(cx, cy)),
			"native slot and icon hit target " + ITEMS[i]):
			return false
	var close := panel.get_node("DrawerClose") as Control
	var icon := close.get_child(1) as TextureRect
	if not ck(close.position == Vector2(px - 114, 106) and icon.size == Vector2(42, 44)
		and close.position + icon.position + icon.size / 2 == Vector2(px - 44, 190),
		"native corner anchor and close art dimensions"):
		return false
	return true
