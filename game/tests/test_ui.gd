extends SceneTree
## Exercises the real Control input path; optional screenshots from a real Windows viewport.

const Main := preload("res://presentation/main.tscn")
const Kernel := preload("res://rules/match_kernel.gd")
const Ai := preload("res://rules/identity_ai.gd")
const U := preload("res://presentation/ui_kit.gd")

var app: Control
var session: Node
var capture_dir := ""
var clicks := 0
var failure := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var window_size := root.size
	root.unresizable = true
	await process_frame
	root.size = window_size
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.trim_prefix("--capture-dir=")
	app = Main.instantiate()
	root.add_child(app)
	session = app.get_node("MatchSession")
	session.replay_path = "user://smoke-test-last-identity.json" if capture_dir.is_empty() else capture_dir.path_join("ui-smoke-replay.json")
	if not _expect(U.asset("shousha/landscape.jpg") is Texture2D and U.asset("font/shousha.ttf") is Font, "original landscape and calligraphy font load"):
		return
	var sound := U.asset("sound/sha.mp3") as AudioStreamMP3
	if not _expect(sound != null and sound.get_length() > 0.0, "sha MP3 imports as a nonempty stream"):
		return
	await _settle()
	await _capture("01-choose-character.png")

	if not await _click("PickerSound"):
		return
	if not await _click("GalleryTab"):
		return
	if not _expect(_button("StartMatch").disabled, "gallery portraits must not start an unimplemented match"):
		return
	if not await _click("RosterTab") or not await _click("Hero_guanyu"):
		return
	var opening := _find_opening()
	if not _expect(not opening.is_empty(), "deterministic sha opening available"):
		return
	var seed_field: LineEdit = app.find_child("SeedEdit", true, false)
	seed_field.text = str(opening.seed)
	seed_field.text_changed.emit(seed_field.text)
	if not await _click("StartMatch"):
		return
	var view: Dictionary = session.current_view()
	if not _expect(view.players[0].role == "zhu" and view.waiting_for == 0, "GUI start opens lord's legal choices"):
		return
	if not _check_layout():
		return
	if not await _click("Hand_%d" % int(opening.option.card)) or not await _click("Seat_%d" % int(opening.option.target)):
		return
	await _capture("02-choose-sha-target.png")
	if not await _check_drawer(int(opening.option.card), int(view.revision)):
		return
	if not await _click("ConfirmAction"):
		return
	view = session.current_view()
	if not _expect(view.decision.is_empty() and view.waiting_for == opening.option.target, "confirmed click opens target's response"):
		return
	if not await _click("MatchHistory"):
		return
	var history := app.find_child("HistoryPopup", true, false) as Control
	if not _expect(history.visible and not history.get_node("History").get_parsed_text().is_empty(), "public record opens"):
		return
	if not await _click("MatchHistory") or not await _click("MatchMenu") or not await _click("MatchSpeed") or not await _click("MatchMenu"):
		return

	var deadline := Time.get_ticks_msec() + 45000
	var decisions := 0
	var captured_response := false
	while Time.get_ticks_msec() < deadline:
		view = session.current_view()
		if not view.winner.is_empty():
			break
		if int(view.waiting_for) != 0:
			await create_timer(0.015).timeout
			continue
		var option := Ai.pick(view)
		if not _expect(not option.is_empty(), "test driver finds local legal option"):
			return
		if not captured_response and view.decision.kind == "counter":
			var band := app.find_child("ResponseBand", true, false) as Control
			if not _expect(band.visible and _button("Action_pass") != null, "counter prompts expose the response band and cancel button"):
				return
			await _capture("05-response.png")
			captured_response = true
		if not await _choose(option):
			return
		decisions += 1
	if not _expect(view.winner not in ["", "draw"], "GUI match must finish by identity victory"):
		return
	await _settle()
	if not _expect(FileAccess.file_exists(session.replay_path), "finished match writes replay"):
		return
	await _capture("04-result.png")

	if not await _click("FinishedLeave") or not await _click("LastReplay"):
		return
	view = session.current_view()
	if not _expect(view.replay and view.replay_index == 0 and view.replay_size > 0, "actual saved replay opens paused"):
		return
	if not await _click("ReplayStep"):
		return
	if not _expect(session.current_view().replay_index == 1, "replay step uses the first saved input"):
		return

	print("UI_RESULT clicks=%d local_decisions=%d seed=%d winner=%s replay=true deck_drawer=true viewport=%s display=%s" %
		[clicks, decisions + 1, opening.seed, view.get("winner", "") if not view.replay else _replay_winner(), root.get_visible_rect().size, DisplayServer.get_name()])
	root.remove_child(app)
	app.queue_free()
	await _settle()
	quit(0)


func _find_opening() -> Dictionary:
	for seed in range(1, 251):
		if Kernel.identity_for_seed(seed, 0) != "zhu":
			continue
		var g := Kernel.new()
		g.start_match(seed, "guanyu")
		var view: Dictionary = g.view_for(0)
		for o: Dictionary in view.decision.options:
			if o.action != "use" or o.effective != "sha" or not o.skill.is_empty():
				continue
			# See a real AI dodge as well as the local clicks.
			var other: Dictionary = g.view_for(int(o.target))
			if other.hand.any(func(c: Dictionary) -> bool: return c.type == "shan"):
				return {"seed": seed, "option": o}
	return {}


func _check_layout() -> bool:
	var p0 := _button("Seat_0")
	var p1 := _button("Seat_1")
	var p2 := _button("Seat_2")
	var p3 := _button("Seat_3")
	var hand := app.find_child("HandStrip", true, false) as Control
	var skills := app.find_child("SkillArea", true, false) as Control
	var controls := app.find_child("MatchControls", true, false) as Control
	var r := root.get_visible_rect()
	if not _expect(p0 != null and p1 != null and p2 != null and p3 != null and hand != null and skills != null and controls != null, "all arena zones exist"):
		return false
	var y := r.size.y
	var x := r.size.x
	return _expect(
		p0.get_global_rect().get_center().y > y * 0.8 and p0.get_global_rect().get_center().x > x * 0.78
		and hand.get_global_rect().end.x <= skills.get_global_rect().position.x
		and skills.get_global_rect().end.x < p0.get_global_rect().position.x
		and controls.get_global_rect().end.y < hand.get_global_rect().position.y
		and p1.get_global_rect().get_center().x > x * 0.78 and p3.get_global_rect().get_center().x < x * 0.22
		and absf(p1.position.y - p3.position.y) < 2.0 and p1.get_global_rect().get_center().y > y * 0.3
		and absf(p2.get_global_rect().get_center().x - x * 0.5) < 3.0 and p2.get_global_rect().get_center().y < y * 0.25,
		"arena follows the reference: own seat lower-right, hand then skill area, other seats left/top/right"
	)


func _check_drawer(card_id: int, revision: int) -> bool:
	if not await _click("DeckView"):
		return false
	var drawer := app.find_child("DeckDrawer", true, false) as Control
	var cards := drawer.get_node("Cards") as Control
	var last := cards.get_child(24) as Control
	if not _expect(drawer.visible and cards.get_child_count() == 25 and last != null and last.position.x + last.size.x <= cards.size.x + 1.0,
		"drawer shows the first 25 public card entries in bounds"):
		return false
	await _capture("03-deck-drawer.png")
	if not await _click("DeckNext") or not _expect(cards.get_child(0).name == &"Catalogue_25", "drawer pages the catalogue"):
		return false
	if not await _click("DeckPrev"):
		return false
	if not await _click("Hand_%d" % card_id):
		return false
	return _expect(not drawer.visible and not _button("ConfirmAction").disabled and int(session.current_view().revision) == revision,
		"click outside dismisses drawer without clicking through or changing match state")


func _choose(o: Dictionary) -> bool:
	if int(o.card) < 0:
		return await _click("Action_" + String(o.action))
	if not await _click("Hand_%d" % int(o.card)):
		return false
	var variant := _button("As_" + String(o.effective))
	if variant != null and variant.is_visible_in_tree():
		if not await _click(variant.name):
			return false
	if o.action == "use" and int(o.target) > 0:
		if not await _click("Seat_%d" % int(o.target)):
			return false
	return await _click("ConfirmAction")


func _click(key: String) -> bool:
	await _settle()
	var btn := _button(key)
	if not _expect(btn != null and btn.is_visible_in_tree() and not btn.disabled, "clickable button: " + key):
		return false
	var rect := btn.get_global_rect()
	var pt := rect.get_center()
	var strip := btn.get_parent()
	if strip.name == &"HandStrip" and btn.get_index() < strip.get_child_count() - 1:
		var next := strip.get_child(btn.get_index() + 1) as Control
		# Only click the exposed left edge when later hand cards overlap this one.
		pt.x = (rect.position.x + minf(rect.end.x, next.get_global_rect().position.x)) * 0.5
	if not _expect(root.get_visible_rect().has_point(pt), "button within viewport: " + key):
		return false
	var motion := InputEventMouseMotion.new()
	motion.position = pt
	motion.global_position = pt
	root.push_input(motion, true)
	for is_pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = pt
		ev.global_position = pt
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = is_pressed
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if is_pressed else 0
		root.push_input(ev, true)
	clicks += 1
	await _settle()
	return true


func _settle() -> void:
	for i in range(3):
		await process_frame


func _button(key: String) -> Button:
	return app.find_child(key, true, false) as Button


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		failure = true
		push_error("UI_SMOKE " + message)
		quit(1)
	return condition


func _capture(file: String) -> void:
	if capture_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var png := root.get_texture().get_image()
	if not _expect(png != null and not png.is_empty(), "rendered viewport produced pixels"):
		return
	if not _expect(png.save_png(capture_dir.path_join(file)) == OK, "saved " + file):
		return


func _replay_winner() -> String:
	var codec := preload("res://rules/replay_codec.gd")
	var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(session.replay_path))
	return String(codec.validate_replay(record).get("winner", ""))

