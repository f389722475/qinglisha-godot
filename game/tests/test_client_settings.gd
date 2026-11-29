extends SceneTree

const Main := preload("res://presentation/liuli/main.tscn")
const Prefs := preload("res://application/client_preferences.gd")
const DisplaySurface := preload("res://presentation/display_surface.gd")
const DynamicData := preload("res://appearance/modern_dynamic_data.gd")

var app: Control
var prefs: Node
var capture_dir := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	prefs = Prefs.live()
	if not _ok("--isolated-prefs" in OS.get_cmdline_user_args(), "must not use user's preferences"):
		return
	prefs.choose_identity_opening_redraw("disabled")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.trim_prefix("--capture-dir=")
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
	root.unresizable = true
	await process_frame
	root.size = Vector2i(1280, 720)
	await _settle()
	app = Main.instantiate()
	root.add_child(app)
	var display := app.get_node("DisplaySurface") as DisplaySurface
	if not await _click("OpenSettings"):
		return
	await _capture("menu-options.png")
	if not await _click("Page_hero") or not _ok(_node("StaticSkinPage") == null, "hero gallery does not share skin manager controls"):
		return
	if not await _click("Page_card") or not await _click("Page_other") or not await _click("Page_options"):
		return
	if not await _click("Tab_display"):
		return
	if not _ok((_node("AspectRatio") as OptionButton).item_count == Prefs.ASPECTS.size() and Prefs.ASPECTS.size() >= 14, "all presets offered"):
		return
	if not await _test_resolution():
		return
	await _capture("settings-display.png")
	for key: String in Prefs.ASPECTS:
		var area := Rect2(26, 18, 1220, 680)
		var ratio: Vector2i = Prefs.ASPECTS[key]
		var fitted := DisplaySurface.fit(area, ratio)
		if not _ok(area.grow(0.1).encloses(fitted) and fitted.get_center().is_equal_approx(area.get_center())
			and (ratio == Vector2i.ZERO or is_equal_approx(fitted.size.aspect(), Vector2(ratio).aspect())), "safe fit " + key):
			return
	if not await _choose("AspectRatio", "4:3"):
		return
	if not _ok(prefs.aspect == "4:3" and is_equal_approx(display.fitted_rect.size.aspect(), 4.0 / 3.0)
			and display.fitted_rect.position.x > 100 and root.size == Vector2i(1280, 720), "4:3 is centered, without changing desktop resolution"):
		return
	if not await _click("CloseSettings") or not await _click("OpenSettings") or not await _click("Tab_display"):
		return
	if not await _choose("AspectRatio", "9:16"):
		return
	if not _ok(prefs.aspect == "9:16" and is_equal_approx(display.fitted_rect.size.aspect(), 9.0 / 16.0), "vertical manual ratio applies"):
		return
	if not await _choose("AspectRatio", "auto"):
		return
	root.size = Vector2i(1600, 720)
	await _settle()
	if not _ok(display.fitted_rect == display.safe_rect and absf(display.canvas.size.aspect() - 20.0 / 9.0) < 0.01, "auto follows the real wide window"):
		return
	if not await _click("CloseSettings") or not await _click("OfflineMode"):
		return
	await _capture("menu-start.png")
	if not await _click("guozhan") or not _ok(_node("ModeStart").disabled, "unported mode cannot start") or not await _click("identity"):
		return
	if not await _click("ModeStart") or not await _wait_until(func() -> bool: return app.get("_page") == "picker", "prepared picker appears") or not await _click("Hero_guanyu"):
		return
	var session: Node = app.get_node("MatchSession")
	var view: Dictionary = session.current_view()
	if not _ok(not view.is_empty() and view.players[0].hero == "guanyu", "live table is open"):
		return
	var attack: Dictionary = {}
	for option: Dictionary in view.decision.options:
		if option.skill == "wusheng" and int(option.target) > 0:
			attack = option
			break
	if not _ok(not attack.is_empty(), "seed offers a real Wusheng command"):
		return
	if not await _click("Hand_%d" % int(attack.card)) or not await _click("Seat_%d" % int(attack.target)):
		return
	if not _ok(not _node("ConfirmAction").disabled, "live choice before settings"):
		return
	var seat := _node("Seat_0") as Control
	var portrait := seat.get_node("Portrait") as TextureRect
	var before := portrait.texture
	var frame := seat.get_node("RankFrame") as TextureRect
	var original_frame := frame.texture
	await _capture("arena-plus.png")
	if not await _click("MatchMenu") or not _ok(_node("MenuPopup").visible and not _node("MenuPlate").visible, "plus switches to original X plate"):
		return
	await _capture("arena-tray.png")
	if not await _click("CloseMenu") or not _ok(not _node("MenuPopup").visible and _node("MenuPlate").visible, "X returns to plus"):
		return
	if not await _click("MatchMenu") or not await _click("Hand_%d" % int(attack.card)):
		return
	if not _ok(not _node("MenuPopup").visible and not _node("ConfirmAction").disabled and session.current_view().revision == view.revision,
		"outside click dismissed tray without changing selected card or choice"):
		return
	if not await _click("MatchMenu") or not await _click("LeaveMatch"):
		return
	var leave := app.get("_exit_dialog") as ConfirmationDialog
	if not _ok(leave.visible, "leave opens existing exit confirmation"):
		return
	await _key(KEY_ESCAPE)
	if not _ok(not leave.visible and _node("MenuPopup").visible and session.current_view().revision == view.revision, "cancel leave keeps the existing match and menu"):
		return
	if not await _click("MatchSettings") or not await _click("Page_start") or not await _click("ModeStart"):
		return
	var confirm := _node("ConfirmNewMatch") as ConfirmationDialog
	if not _ok(confirm != null and confirm.visible and session.current_view().revision == view.revision, "start from live table asks before leaving"):
		return
	await _key(KEY_ESCAPE)
	if not _ok(_node("ConfirmNewMatch") == null and _node("SettingsPage") != null and session.current_view().revision == view.revision,
		"cancel keeps the menu and current match"):
		return
	if not await _click("Page_options") or not await _click("Tab_appearance"):
		return
	if not await _choose("UiTheme", "decade"):
		return
	if not _ok(prefs.ui_theme == "decade" and frame.texture != original_frame and portrait.texture == before, "UI theme changed chrome without swapping the portrait"):
		return
	var bounds := seat.get_global_rect()
	var new_frame := frame.texture
	if not _ok(_node("CharacterSkin") == null, "appearance page does not own the static or dynamic picker"):
		return
	if not await _click("Page_extension") or not await _click("Ext_dynamic"):
		return
	if not _ok(_node("DynamicSkinPage") != null and _node("StaticSkinPage") == null
		and (_node("DynamicVariant") as OptionButton).item_count == DynamicData.ENTRIES.guanyu.size() + 1, "dynamic manager is independent and uses verified catalog"):
		return
	if not await _choose("DynamicVariant", "武动乾坤"):
		return
	var preview := _node("DynamicLivePreview") as Control
	if not await _wait_until(func() -> bool: return preview.is_visible_in_tree() and preview.is_processing(), "cooked skin opens a real preview") or not _ok(preview.clip_contents, "preview is clipped"):
		return
	var preview_pixels := await _motion_pixels(preview)
	if not _ok(preview_pixels >= 100, "live preview changes actual framebuffer pixels"):
		return
	if not await _click("SaveDynamicSkin"):
		return
	if not _ok(prefs.dynamic_skin_for("guanyu") == "武动乾坤" and prefs.skin_for("guanyu").is_empty() and portrait.texture == before
		and seat.get_node_or_null("Portrait/DynamicPortrait") == null, "changing dynamic selection leaves static art intact and doesn't animate under settings"):
		return
	await _capture("menu-dynamic-skin.png")
	root.size = Vector2i(1024, 768)
	await _settle()
	var side := _node("SideTabs") as BoxContainer
	if not _ok(not side.vertical and (_node("MenuBody") as Control).get_global_rect().position.y >= (_node("ExtensionsScroll") as Control).get_global_rect().end.y,
		"compact menu uses a top scrolling row with separate content below"):
		return
	await _capture("menu-extension-compact.png")
	root.size = Vector2i(720, 960)
	await _settle()
	if not _ok(root.size == Vector2i(720, 960) and not side.vertical
		and root.get_visible_rect().grow(0.5).encloses((_node("CloseSettings") as Control).get_global_rect()),
		"portrait desktop window keeps extension navigation and Back reachable"):
		return
	await _capture("menu-extension-portrait.png")
	root.size = Vector2i(1600, 720)
	var restored_geometry := func() -> bool:
		return root.size == Vector2i(1600, 720) and seat.get_global_rect().is_equal_approx(bounds)
	if not await _wait_until(restored_geometry, "window resize restores the wide table geometry"):
		return
	if not await _click("Ext_static") or not _ok(_node("StaticSkinPage") != null and _node("DynamicSkinPage") == null, "static manager has its own page"):
		return
	if not await _choose("CharacterSkin", "义薄云天"):
		return
	if not _ok(prefs.skin_for("guanyu") == "义薄云天" and portrait.texture != before, "static selection changes the portrait"):
		return
	if not _ok(prefs.dynamic_skin_for("guanyu") == "武动乾坤" and frame.texture == new_frame,
			"static selection preserves the motion preference and theme frame"):
		return
	if not _ok(seat.get_global_rect().is_equal_approx(bounds) and session.current_view().revision == view.revision,
			"static selection preserves the geometry and pending decision"):
		return
	await _capture("menu-static-skin.png")
	if not await _click("PreviewSkinVoice"):
		return
	var audio: AudioStream = app.get("_cue").stream
	if not _ok(audio != null and audio.resource_path.contains("/modern/voice/guanyu/") and audio.get_length() > 0.0, "skin preview uses real modern skill audio"):
		return
	if not await _click("SkinVoiceLink") or not await _click("PreviewSkinVoice"):
		return
	audio = app.get("_cue").stream
	if not _ok(not prefs.skin_voices and audio != null and audio.resource_path.ends_with("/sound/wusheng.mp3") and portrait.texture != before,
		"unlinking voice preserves the selected portrait and falls back to original sound"):
		return
	var save := ConfigFile.new()
	if not _ok(save.load(prefs.path) == OK and save.get_value("display", "aspect") == "auto"
		and save.get_value("appearance", "ui") == "decade" and save.get_value("skins", "guanyu") == "义薄云天" and save.get_value("dynamic_skins", "guanyu") == "武动乾坤", "distinct persisted settings"):
		return
	var reloaded := Prefs.new()
	reloaded.path = prefs.path
	reloaded.read_saved()
	var same := reloaded.aspect == "auto" and reloaded.ui_theme == "decade" and reloaded.skin_for("guanyu") == "义薄云天" and reloaded.dynamic_skin_for("guanyu") == "武动乾坤" and not reloaded.skin_voices
	reloaded.free()
	if not _ok(same, "new preferences instance restores all choices"):
		return
	if not await _click("SkinVoiceLink") or not await _click("Page_options") or not await _click("Tab_display") or not await _choose("AspectRatio", "4:3"):
		return
	if not await _click("CloseSettings") or not _ok(not _node("ConfirmAction").disabled and session.current_view().revision == view.revision, "live ratio and appearance changes preserve card and target"):
		return
	if not await _wait_until(func() -> bool: return seat.has_node("Portrait/DynamicPortrait"), "arena receives the requested motion"):
		return
	var live := seat.get_node_or_null("Portrait/DynamicPortrait") as Control
	if not _ok(live != null and live.is_visible_in_tree() and live.is_processing() and live.clip_contents
		and live.get_global_rect().is_equal_approx(portrait.get_global_rect()) and _node("RankFrame").texture == new_frame,
		"the animation fits the real portrait slot and leaves chrome unchanged"):
		return
	var board_pixels := await _motion_pixels(live)
	if not _ok(board_pixels >= 100, "live board presents changing rendered pixels"):
		return
	await _capture("arena-dynamic-guanyu.png")
	if not await _click("MatchMenu") or not await _click("MatchSettings"):
		return
	if not _ok(not live.is_visible_in_tree() and not live.is_processing(), "opening the menu suspends the arena animation"):
		return
	if not await _click("Tab_display") or not await _choose("BattleMotion", "reduced") or not await _click("CloseSettings"):
		return
	if not _ok(seat.get_node_or_null("Portrait/DynamicPortrait") == null and portrait.texture != before
		and is_equal_approx(portrait.self_modulate.a, 1.0) and prefs.dynamic_skin_for("guanyu") == "武动乾坤",
		"reduced mode releases the motion node and restores the selected static art"):
		return
	await _capture("modern-chrome-and-skin.png")
	if not await _click("MatchMenu") or not await _click("MatchSettings") or not await _click("Tab_display") \
		or not await _choose("BattleMotion", "full") or not await _click("CloseSettings"):
		return
	if not await _wait_until(func() -> bool: return seat.has_node("Portrait/DynamicPortrait"), "standard motion resumes"):
		return
	if not _ok(not _node("ConfirmAction").disabled
		and session.current_view().revision == view.revision, "restoring full motion preserves the pending Wusheng choice"):
		return
	print("DYNAMIC_PORTRAIT_UI_RESULT preview_pixels=%d board_pixels=%d responsive=true reduced_fallback=true modal_suspend=true static_choice_preserved=true" %
		[preview_pixels, board_pixels])
	if not await _click("ConfirmAction"):
		return
	audio = app.get("_cue").stream
	if not _ok(session.cue_context().get("hero") == "guanyu" and audio != null and audio.resource_path.contains("/modern/voice/guanyu/"),
		"real Wusheng skill routes its actor's skin voice"):
		return
	app._toggle_audio()
	audio = null
	await create_timer(0.1).timeout
	print("CLIENT_SETTINGS_RESULT handsha_menu=true start_confirm=true tray_dismiss=true independent_skin_pages=true compact_menu=true native_popup=true fixed=4:3,9:16 auto=20:9 theme_and_skin_independent=true live_choice_preserved=true skill_voice=true skin_voice_fallback=true persisted=true renderer=", DisplayServer.get_name())
	root.remove_child(app)
	app.queue_free()
	await _settle()
	quit(0)


func _test_resolution() -> bool:
	if not _ok(DisplayServer.get_name() == "Windows" and not root.is_embedded(), "real native Windows window is required for the resolution acceptance test"):
		return false
	var screen := root.current_screen
	var desktop := DisplayServer.screen_get_size(screen)
	if not await _choose("DisplayResolution", "1024x768"):
		return false
	await RenderingServer.frame_post_draw
	print("DISPLAY_WINDOW_METRICS mode=%d size=%s visible=%s texture=%s selected=%s" % [
		root.mode, root.size, root.get_visible_rect().size, root.get_texture().get_image().get_size(), prefs.resolution_for("window")])
	if not _ok(root.mode == Window.MODE_WINDOWED and root.size == Vector2i(1024, 768)
		and Vector2i(root.get_texture().get_image().get_size()) == Vector2i(1024, 768), "windowed preset changed native pixels and viewport texture"):
		return false
	await _capture("display-windowed-1024x768.png")
	if not await _choose("DisplayResolution", "1280x720") or not await _choose("DisplayResolution", "auto"):
		return false
	if not _ok(root.size == Vector2i(1280, 720) and prefs.resolution_for("window") == "auto", "auto keeps the current window"):
		return false
	if not await _choose("DisplayMode", "fullscreen"):
		return false
	if not _ok(root.mode == Window.MODE_FULLSCREEN and root.size == desktop, "fullscreen uses actual monitor pixels"):
		return false
	if not await _choose("DisplayResolution", "960x540"):
		return false
	await RenderingServer.frame_post_draw
	if not _ok(root.size == desktop and Vector2i(root.get_texture().get_image().get_size()) == Vector2i(960, 540)
		and DisplayServer.screen_get_size(screen) == desktop, "fullscreen resolution sets render pixels without switching the system display mode"):
		return false
	await _capture("display-fullscreen-render-960x540.png")
	if not await _choose("DisplayMode", "windowed"):
		return false
	if not _ok(root.mode == Window.MODE_WINDOWED and root.size == Vector2i(1280, 720)
		and root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS, "leaving fullscreen restores previous window and native canvas mode"):
		return false
	if not _ok(prefs.resolution_for("window") == "auto" and prefs.resolution_for("render") == "960x540", "independent display preferences"):
		return false
	print("DISPLAY_PIXELS_RESULT windowed=1024x768 fullscreen_display=%s fullscreen_render=960x540 restored=1280x720" % desktop)
	return true


func _motion_pixels(control: Control) -> int:
	await RenderingServer.frame_post_draw
	var first := root.get_texture().get_image()
	var scale_to_buffer := Vector2(first.get_size()) / root.get_visible_rect().size
	var region := control.get_global_rect()
	var crop := Rect2i(Rect2(region.position * scale_to_buffer, region.size * scale_to_buffer)).grow(-3)
	crop = crop.intersection(Rect2i(Vector2i.ZERO, first.get_size()))
	if not crop.has_area():
		return 0
	await create_timer(0.43).timeout
	await RenderingServer.frame_post_draw
	var second := root.get_texture().get_image()
	var a := first.get_region(crop)
	var b := second.get_region(crop)
	a.convert(Image.FORMAT_RGBA8)
	b.convert(Image.FORMAT_RGBA8)
	var start := a.get_data()
	var end := b.get_data()
	var changed := 0
	for i in range(0, start.size(), 4):
		if absi(start[i] - end[i]) + absi(start[i + 1] - end[i + 1]) + absi(start[i + 2] - end[i + 2]) > 18:
			changed += 1
	return changed


func _node(key: String) -> Node:
	return app.find_child(key, true, false)


func _click(key: String) -> bool:
	await _settle()
	var button := _node(key) as BaseButton
	if not _ok(button != null and button.is_visible_in_tree() and not button.disabled, "clickable " + key):
		return false
	var scroll := button.get_parent()
	while scroll != null and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	if scroll != null:
		scroll.ensure_control_visible(button)
		await _settle()
	var pos := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pos
		event.pressed = down
		root.push_input(event, true)
	await _settle()
	return true


func _choose(key: String, value: String) -> bool:
	if not await _click(key):
		return false
	var option := _node(key) as OptionButton
	var popup := option.get_popup()
	if not _ok(popup.visible, "real option menu: " + key):
		return false
	for i in range(option.item_count):
		if option.get_item_metadata(i) == value:
			popup.set_focused_item(i)
			for down in [true, false]:
				var event := InputEventKey.new()
				event.keycode = KEY_ENTER
				event.pressed = down
				root.push_input(event, true)
			await _settle()
			return _ok(option.get_selected_metadata() == value and not popup.visible, "selected " + value)
	return _ok(false, "missing option " + value)


func _key(keycode: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = down
		root.push_input(event, true)
	await _settle()


func _settle() -> void:
	for i in range(4):
		await process_frame
	if DisplayServer.get_name().to_lower() != "headless":
		await RenderingServer.frame_post_draw


func _wait_until(condition: Callable, reason: String) -> bool:
	var deadline := Time.get_ticks_msec() + 2500
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return _ok(condition.call(), reason)


func _capture(file: String) -> void:
	if not capture_dir.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(capture_dir.path_join(file))


func _ok(result: bool, why: String) -> bool:
	if not result:
		push_error("CLIENT_SETTINGS: " + why)
		quit(1)
	return result
