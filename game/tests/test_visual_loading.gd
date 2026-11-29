extends SceneTree
## Cold start/cancellation checks in a rendered window, without opening or writing a user's replay.

const Main := preload("res://presentation/liuli/main.tscn")
const Loads := preload("res://presentation/visual_loads.gd")
const Chrome := preload("res://appearance/ui_theme_library.gd")
const Motion := preload("res://appearance/motion_library.gd")
const Prefs := preload("res://application/client_preferences.gd")
const SKIN := "武动乾坤"

var _app: Control


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not _ok("--isolated-prefs" in OS.get_cmdline_user_args() and DisplayServer.get_name().to_lower() != "headless",
			"rendered window and isolated preferences required"):
		return
	Prefs.live().choose_identity_opening_redraw("disabled")
	Engine.max_fps = 60
	root.size = Vector2i(1280, 720)
	_app = Main.instantiate()
	root.add_child(_app)
	var session := _app.get_node("MatchSession")
	session.replay_path = "user://qa-loading-%d.json" % OS.get_process_id()
	session.duel_replay_path = "user://qa-loading-duel-%d.json" % OS.get_process_id()
	var loader := Loads.live()
	var plate := Chrome.asset_path("arena.HandCounterPlate", "liuli")
	var opening_plate := Chrome.asset_path("arena.OpeningScore", "liuli")
	var settlement := Chrome.asset_path("result.Panel.Frame", "liuli")
	var motion := Motion.clip_path("guanyu", SKIN)
	if not _ok(not motion.is_empty() and not loader.is_processing() and not ResourceLoader.has_cached(plate),
			"title starts without an eager arena or motion batch"):
		return
	await _frames(3)
	if not _click("OfflineMode"):
		return
	await _frames(3)
	if not _click("ModeStart"):
		return
	if not _ok(_node("ModeStart").disabled and _node("Notice").text.contains("准备"), "input gets immediate loading feedback"):
		return
	if not await _until(func() -> bool: return _node("PreparingPicker") != null, "arena assembly spans rendered frames"):
		return
	if not _ok(not _node("PreparingPicker").is_visible_in_tree() and _app.get("_page") == "title",
			"the menu remains the active screen during assembly") or not _click("CloseSettings"):
		return
	await _frames(4)
	if not _ok(_app.get("_page") == "title" and _node("PickerBackdrop") == null and not loader.is_processing()
			and not ResourceLoader.has_cached(plate), "back cancels the staged picker and releases its artwork"):
		return
	if not _click("OfflineMode"):
		return
	await _frames(3)
	if not _click("ModeStart") or not await _until(func() -> bool: return _app.get("_page") == "picker", "second start shows the picker"):
		return
	var preview := _node("PickerBackdrop")
	if not _ok(preview != null and not ResourceLoader.has_cached(settlement), "settlement art is not loaded by the picker"):
		return
	if not _click("Hero_guanyu"):
		return
	session.get("_timer").stop()
	var view: Dictionary = session.current_view()
	if not _ok(_node("Arena") == preview, "the live arena reuses the backdrop (page: %s)" % _app.get("_page")):
		return
	if not _ok(view.get("players", []).size() == 4 and view.get("hand", []).size() >= 4 and _app.get("_entry_art").is_empty(),
			"the live game deals its hand and releases entry art"):
		return
	if not _ok(not ResourceLoader.has_cached(settlement), "the live game still defers settlement art"):
		return
	if not _ok(not opening_plate.is_empty() and _node("OpeningHandScore") == null and not ResourceLoader.has_cached(opening_plate),
			"disabled opening does not mount or load the score (phase: %s)" % view.phase):
		return
	var portrait := _node("Seat_0").get_node("Portrait") as TextureRect
	var original := portrait.texture
	var prefs := Prefs.live()
	prefs.choose_dynamic_skin("guanyu", SKIN)
	if not _ok(loader.is_processing() and not portrait.has_node("DynamicPortrait") and portrait.self_modulate.a == 1.0,
			"the cold request keeps a visible static portrait"):
		return
	prefs.choose_motion("reduced")
	if not await _until(func() -> bool: return not loader.is_processing(), "cancelled motion load is drained"):
		return
	if not _ok(not portrait.has_node("DynamicPortrait") and not ResourceLoader.has_cached(motion)
			and prefs.dynamic_skin_for("guanyu") == SKIN and portrait.texture == original,
			"a late resource cannot revive the disabled animation"):
		return
	prefs.choose_motion("full")
	if not await _until(func() -> bool: return portrait.has_node("DynamicPortrait"), "a fresh request plays the clip"):
		return
	if not _ok(portrait.get_node("DynamicPortrait").is_processing() and session.current_view().revision == view.revision,
			"motion delivery does not advance the rules"):
		return
	print("VISUAL_LOADING_RESULT picker_cancel=true released_art=true reused_arena=true lazy_settlement=true lazy_opening_score=true cold_static=true stale_motion_ignored=true resumed_motion=true rule_revision_preserved=true")
	_app._toggle_audio()
	await create_timer(0.14).timeout
	_app.queue_free()
	await _frames(3)
	quit(0)


func _node(key: String) -> Node:
	return _app.find_child(key, true, false)


func _click(key: String) -> bool:
	var button := _node(key) as BaseButton
	if not _ok(button != null and button.is_visible_in_tree() and not button.disabled, "clickable " + key):
		return false
	var pos := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pos
		event.pressed = down
		root.push_input(event, true)
	return true


func _frames(count: int) -> void:
	for i in range(count):
		await RenderingServer.frame_post_draw


func _until(condition: Callable, reason: String) -> bool:
	var deadline := Time.get_ticks_msec() + 2500
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await RenderingServer.frame_post_draw
	return _ok(condition.call(), reason)


func _ok(result: bool, reason: String) -> bool:
	if not result:
		push_error("VISUAL_LOADING: " + reason)
		quit(1)
	return result
