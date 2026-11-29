extends SceneTree
## Real window input, settlement and replay for the native opening hand phase.

const Main := preload("res://presentation/liuli/main.tscn")
const Score := preload("res://presentation/liuli/opening_hand_score.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Codec := preload("res://rules/replay_codec.gd")
const C := preload("res://content/identity_catalog.gd")

var app: Control
var session: Node
var captures := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not _ok("--isolated-prefs" in args and "--seed=1" in args and DisplayServer.get_name() != "headless",
			"requires a real window, --isolated-prefs and the seed 1 lord fixture"):
		return
	for arg in args:
		if arg.begins_with("--capture-dir="):
			captures = arg.trim_prefix("--capture-dir=")
	if not captures.is_empty():
		DirAccess.make_dir_recursive_absolute(captures)
	if not _ok(Score.score_for([{"type": "sha"}, {"type": "shan"}, {"type": "shan"}, {"type": "tao"}]) == 58, "deterministic points and duplicate penalty"):
		return
	var prefs := Prefs.live()
	prefs.choose_identity_opening_redraw("unlimited")
	prefs.choose_audio_level("music", 0)
	root.unresizable = true
	root.size = Vector2i(1280, 720)
	Engine.max_fps = 60
	await _frames()
	app = Main.instantiate()
	root.add_child(app)
	session = app.get_node("MatchSession")
	session.replay_path = "user://qa-opening-%d.json" % OS.get_process_id() if captures.is_empty() else captures.path_join("opening-replay.json")
	if not await _click("OfflineMode") or not await _choose_twice():
		return
	if not await _click("ModeStart"):
		return
	var deadline := Time.get_ticks_msec() + 2500
	while app.get("_page") != "picker" and Time.get_ticks_msec() < deadline:
		await process_frame
	if not await _click("Hero_guanyu"):
		return
	var initial: Dictionary = session.current_view()
	if not _ok(initial.get("phase") == "opening_hand" and initial.hand.size() == 4 and initial.decision.redraw_left == 2
		and _node("RoundClock").text.ends_with("第0轮") and _score_matches(initial), "live choice opens after the first deal with real digit art"):
		return
	var score := int(_node("OpeningHandScore").score)
	var redraw := _node("Action_redraw") as Button
	var button_art := redraw.get_theme_stylebox("normal") as StyleBoxTexture
	if not _ok(redraw.text.is_empty() and button_art != null and button_art.texture.resource_path.ends_with("/huanpai2.png"),
		"use the original opening button asset"):
		return
	for tile in _node("HandStrip").get_children():
		if not _ok(tile.disabled and not tile.get_node("Disabled").visible, "cards are bright and cannot be submitted separately"):
			return
	await _capture("opening-16x9.png")
	root.size = Vector2i(1024, 768)
	await _frames(7)
	if not _ok(root.size == Vector2i(1024, 768) and _score_matches(initial), "score avoids the cards in a compact window"):
		return
	if not await _click("Action_redraw"):
		return
	var redrawn: Dictionary = session.current_view()
	var impact := app.get_node("BattleAudio/ImpactFx") as AudioStreamPlayer
	if not _ok(redrawn.phase == "opening_hand" and redrawn.decision.redraw_left == 1 and redrawn.hand != initial.hand and _score_matches(redrawn),
		"redraw really changed the current hand and the remaining count"):
		return
	if not _ok(redrawn.discard_count == 4 and impact.stream != null and impact.stream.resource_path.ends_with("/opening_redraw.mp3"),
		"committed redraw moves four cards and selects the original cue"):
		return
	await _capture("redrawn-4x3.png")
	# The preference for the next game must not rewrite this game or its recording.
	prefs.choose_identity_opening_redraw("disabled")
	if not await _click("Action_pass"):
		return
	var kept: Dictionary = session.current_view()
	if not _ok(kept.phase == "play" and kept.hand.slice(0, 4) == redrawn.hand and _node("OpeningHandScore") == null
		and _node("RoundClock").text.ends_with("第1轮"), "keep removes the opening overlay and proceeds to the lord's first turn"):
		return
	root.size = Vector2i(1280, 720)
	await _frames(7)
	session.set_fast(true)
	_node("Arena").get("_auto_timer").wait_time = 0.022
	if not await _click("MatchMenu") or not await _click("MatchAuto"):
		return
	deadline = Time.get_ticks_msec() + 46000
	while String(session.current_view().winner).is_empty() and Time.get_ticks_msec() < deadline:
		await create_timer(0.08).timeout
	if not _ok(not String(session.current_view().winner).is_empty() and FileAccess.file_exists(session.replay_path), "opening game reaches and saves a real result"):
		return
	var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(session.replay_path))
	if not _ok(record.ruleset == C.OPENING_RULESET and record.setup.opening_redraw == "twice" and Codec.validate_replay(record, false).ok,
		"recorded policy and legal commands verify"):
		return
	if not await _click("LastReplayResult"):
		return
	var playback: Dictionary = session.current_view()
	if not _ok(playback.replay and playback.replay_index == 0 and playback.hand == initial.hand and _score_matches(playback)
		and _node("Action_redraw") == null, "paused replay has the same hand and score but no live action"):
		return
	if not await _click("ReplayStep"):
		return
	playback = session.current_view()
	if not _ok(playback.replay_index == 1 and playback.hand == redrawn.hand and _score_matches(playback), "first recorded command reproduces the replacement"):
		return
	if not await _click("ReplayStep") or not _ok(session.current_view().hand == kept.hand and _node("OpeningHandScore") == null, "second recorded command reproduces keeping"):
		return
	print("OPENING_HAND_UI_RESULT actual_deal=true redraw=true keep=true original_art=true score=%d->%d compact=true cue=true replay=true commands=%d hash=%s renderer=%s" %
		[score, Score.score_for(redrawn.hand), record.commands.size(), String(record.hash).left(12), DisplayServer.get_name()])
	app._toggle_audio()
	await create_timer(0.16).timeout
	quit(0)


func _score_matches(view: Dictionary) -> bool:
	var panel := _node("OpeningHandScore") as TextureRect
	if panel == null or panel.texture == null or not panel.is_visible_in_tree():
		return false
	var expected := Score.score_for(view.hand)
	var tens := panel.get_node("Tens") as TextureRect
	var units := panel.get_node("Units") as TextureRect
	var box := panel.get_global_rect()
	for tile: Control in _node("HandStrip").get_children():
		if box.intersects(tile.get_global_rect()):
			return false
	return (
		root.get_visible_rect().encloses(box) and panel.score == expected and tens.visible and units.visible
		and tens.texture.resource_path.ends_with("/%d.png" % floori(expected / 10.0))
		and units.texture.resource_path.ends_with("/%d.png" % (expected % 10))
	)


func _choose_twice() -> bool:
	if not await _click("IdentityOpeningRedraw"):
		return false
	var option := _node("IdentityOpeningRedraw") as OptionButton
	var popup := option.get_popup()
	if not _ok(popup.visible, "opening selector opens the native list"):
		return false
	for i in range(option.item_count):
		if option.get_item_metadata(i) != "twice":
			continue
		popup.set_focused_item(i)
		for down in [true, false]:
			var key := InputEventKey.new()
			key.keycode = KEY_ENTER
			key.pressed = down
			root.push_input(key, true)
		await _frames()
		return _ok(Prefs.live().identity_opening_redraw == "twice", "mode selector saved the next opening policy")
	return _ok(false, "missing twice option")


func _node(name: String) -> Node:
	return app.find_child(name, true, false)


func _click(name: String) -> bool:
	await _frames()
	var b := _node(name) as BaseButton
	if not _ok(b != null and b.is_visible_in_tree() and not b.disabled, "clickable " + name):
		return false
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = b.get_global_rect().get_center()
		e.pressed = down
		root.push_input(e, true)
	await _frames()
	return true


func _frames(count := 3) -> void:
	for _i in range(count):
		await RenderingServer.frame_post_draw


func _capture(name: String) -> void:
	if not captures.is_empty():
		await create_timer(0.42).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(captures.path_join(name))


func _ok(valid: bool, reason: String) -> bool:
	if not valid:
		push_error("OPENING_HAND_UI: " + reason)
		quit(1)
	return valid
