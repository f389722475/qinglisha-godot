extends SceneTree

const Main := preload("res://presentation/liuli/main.tscn")
const Duel := preload("res://rules/dianjiang_rules.gd")
const Codec := preload("res://rules/replay_codec.gd")

var app: Control
var capture_dir := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not _ok("--isolated-prefs" in OS.get_cmdline_user_args(), "isolated run required"):
		return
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
	var session := app.get_node("MatchSession")
	var test_path := "user://qa-duel-%d.json" % OS.get_process_id()
	session.duel_replay_path = test_path if capture_dir.is_empty() else capture_dir.path_join("smoke-dianjiang-replay.json")
	session.replay_path = "user://qa-identity-no-write-%d.json" % OS.get_process_id()
	if not await _click("OpenSettings") or not await _click("MatchSpeed") or not await _click("Tab_sound") or not await _click("MatchSound") or not await _click("CloseSettings"):
		return
	if not await _click("OfflineMode"):
		return
	var list := _node("ModesScroll") as ScrollContainer
	for i in range(5):
		await _pointer(list.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	if not _ok(list.scroll_vertical > 0, "mode list really scrolls"):
		return
	if not await _click("single") or not await _click("ModeStart"):
		return
	var picker_deadline := Time.get_ticks_msec() + 2500
	while app.get("_page") != "picker" and Time.get_ticks_msec() < picker_deadline:
		await process_frame
	if not _ok(app.get("_page") == "picker", "prepared duel picker appears") or not await _click("GoSecond"):
		return
	await _capture("dianjiang-picker.png")
	if not await _click("Dianjiang_guanyu"):
		return
	if not _ok(_node("Dianjiang_guanyu") == null, "own hero cannot also be the opponent"):
		return
	if not await _click("Dianjiang_caocao"):
		return
	var view: Dictionary = session.current_view()
	if not _ok(view.get("mode_id") == Duel.ID and view.players.size() == 2 and view.players[0].hero == "guanyu" and view.players[1].hero == "caocao",
		"point-duel is the authoritative mode"):
		return
	if not _ok(view.players[0].role == "fan" and view.players[1].role == "zhu" and view.lord == 1, "human chose second move"):
		return
	if not _ok(not _node("Seat_2").visible and not _node("Seat_3").visible and _node("Seat_0").get_node("DuelRole").text == "后手", "unused seats hidden"):
		return
	await _capture("dianjiang-table.png")
	if not await _click("MatchMenu"):
		return
	_node("Arena").get("_auto_timer").wait_time = 0.035
	if not await _click("MatchAuto"):
		return
	var deadline := Time.get_ticks_msec() + 24000
	while Time.get_ticks_msec() < deadline and session.current_view().winner.is_empty():
		await create_timer(0.08).timeout
	view = session.current_view()
	if not _ok(view.winner not in ["", "draw"] and _node("Result").visible, "actual native duel reached settlement"):
		return
	if not _ok(FileAccess.file_exists(session.duel_replay_path) and not FileAccess.file_exists(session.replay_path), "replays remain mode-separated"):
		return
	var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(session.duel_replay_path))
	if not _ok(Codec.validate_replay(record, false).ok and record.setup.opponent == "caocao" and not record.setup.goes_first,
		"mode-specific replay verifies"):
		return
	await create_timer(1.4).timeout
	await _capture("dianjiang-result.png")
	if not await _click("LastReplayResult"):
		return
	view = session.current_view()
	if not _ok(view.replay and view.mode_id == Duel.ID and view.players.size() == 2 and view.replay_index == 0,
		"mode-specific replay opens paused"):
		return
	if not await _click("ReplayStep") or not _ok(session.current_view().replay_index == 1, "recorded duel command applied"):
		return
	print("DIANJIANG_UI_RESULT mode=single.dianjiang flow=picker,match,settlement,replay commands=%d hash=%s renderer=%s" %
		[record.commands.size(), record.get("hash", "").left(12), DisplayServer.get_name()])
	root.remove_child(app)
	app.queue_free()
	await _settle()
	quit(0)


func _node(key: String) -> Node:
	return app.find_child(key, true, false)


func _click(key: String) -> bool:
	await _settle()
	var button := _node(key) as BaseButton
	if not _ok(button != null and button.is_visible_in_tree() and not button.disabled, "clickable " + key):
		return false
	await _pointer(button.get_global_rect().get_center())
	return true


func _pointer(pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var move := InputEventMouseMotion.new()
	move.position = pos
	root.push_input(move, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = pos
		event.pressed = down
		root.push_input(event, true)
	await _settle()


func _settle() -> void:
	for i in range(4):
		await process_frame


func _capture(file: String) -> void:
	if not capture_dir.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(capture_dir.path_join(file))


func _ok(result: bool, why: String) -> bool:
	if not result:
		push_error("DIANJIANG_UI: " + why)
		quit(1)
	return result
