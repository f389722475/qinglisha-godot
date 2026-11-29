extends SceneTree
## Exercises the Liuli scenes through Control mouse input and real window resizes.

const Main := preload("res://presentation/liuli/main.tscn")
const C := preload("res://content/identity_catalog.gd")
const Codec := preload("res://rules/replay_codec.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Card := preload("res://presentation/liuli/card.tscn")
const Strip := preload("res://presentation/card_strip.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Voice := preload("res://appearance/voice_library.gd")
const FX := preload("res://presentation/battle/battle_fx.gd")

var app: Control
var session: Node
var capture_dir := ""
var clicks := 0
var failed := false
var _last_fx_sequence := 0
var _seen := {}
var _off_batches := 0
var _reduced_batches := 0
var _hit_sound := false
var _death_voice := false
var _terminal_sound := false
var _capture_hit := false
var _card_pcm := AudioEffectCapture.new()
var _card_peak := 0.0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not _expect("--isolated-prefs" in OS.get_cmdline_user_args(), "isolated run required"):
		return
	Prefs.live().choose_identity_opening_redraw("disabled")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.trim_prefix("--capture-dir=")
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
	root.unresizable = true
	await process_frame
	if not await _resize(Vector2i(1280, 720)):
		return
	app = Main.instantiate()
	root.add_child(app)
	session = app.get_node("MatchSession")
	session.presentation_events.connect(_inspect_event_batch)
	# Tap only the actual card cue in this isolated process, not background or microphone audio.
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "QA Card Capture")
	_card_pcm.buffer_length = 0.6
	AudioServer.add_bus_effect(bus, _card_pcm)
	(_find("CardFx") as AudioStreamPlayer).bus = &"QA Card Capture"
	session.replay_path = "user://liuli-ui-test-%s.json" % OS.get_process_id() if capture_dir.is_empty() else capture_dir.path_join("liuli-smoke-replay.json")
	await _capture("01-title.png")
	if not await _click("OfflineMode"):
		return
	if not await _click("guozhan") or not _expect(_button("ModeStart").disabled, "unported mode cannot start"):
		return
	if not await _click("identity"):
		return
	await _capture("02-modes.png")
	if not await _click("ModeStart"):
		return
	var picker_deadline := Time.get_ticks_msec() + 2500
	while app.get("_page") != "picker" and Time.get_ticks_msec() < picker_deadline:
		await process_frame
	if not _expect(app.get("_page") == "picker", "prepared identity picker is presented"):
		return
	await _settle()
	var preview_table := _find("PickerBackdrop")
	var scroll := _find("CandidateScroll") as ScrollContainer
	var candidates := scroll.get_node("Candidates") as Control
	if not _expect(candidates.get_child_count() == 5 and _same_row(candidates), "five candidates fit a single row on desktop"):
		return
	await _capture("03-picker.png")
	if not await _click("Swap_0") or not _expect(candidates.get_child(0).name == &"Hero_huangyueying", "换 changes one candidate"):
		return
	if not await _click("FreeChoose") or not _expect(candidates.get_child_count() == C.HERO_ORDER.size(), "free chooser shows the native roster"):
		return
	if not await _resize(Vector2i(1024, 768)):
		return
	if not _expect(not _same_row(candidates) and scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page, "compact candidates wrap and can scroll"):
		return
	await _capture("04-picker-compact.png")
	await _pointer(scroll.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	if not _expect(scroll.scroll_vertical > 0, "wheel scrolls the compact candidate list"):
		return
	if not await _click("FreeChoose") or not await _click("zhu") or not _expect(_button("Position2").disabled, "lord does not select a relative seat"):
		return
	if not await _click("random") or not await _resize(Vector2i(1280, 720)) or not await _click("Hero_guanyu"):
		return
	var view: Dictionary = session.current_view()
	if not _expect(not view.is_empty() and view.players[0].hero == "guanyu" and view.players[0].role == "zhu", "offline picker starts seed=1, lord Guan Yu"):
		return
	if not _expect(_find("Arena") == preview_table, "identity picker promotes the same arena instead of rebuilding it"):
		return
	if not _check_table(false):
		return
	if not _check_typography(view):
		return
	if not _expect(int(_seen.get("draw", 0)) == 4 and _player_path("ImpactFx").ends_with("/start.mp3"),
		"real opening deal animates one card back per seat and plays the opening cue"):
		return
	await _capture("04b-deal-fx.png")
	var opening: Dictionary = {}
	for op: Dictionary in view.decision.options:
		if op.action == "use" and op.effective == "sha" and op.skill.is_empty() and int(op.target) > 0:
			opening = op
			break
	if not _expect(not opening.is_empty(), "local player has a real Sha choice"):
		return
	var opening_key := "Hand_%d" % int(opening.card)
	var tile_id := _button(opening_key).get_instance_id()
	var pip_id := _find("Seat_0").get_node("Health").get_child(0).get_instance_id()
	if not await _click("SortHand") or not _expect(_find("SortHand").texture_normal.resource_path.ends_with("/zidongpaixu.png"), "sorted mode uses the original automatic-sort label"):
		return
	if not await _click("SortHand") or not _expect(_find("SortHand").texture_normal.resource_path.ends_with("/btn-paixu.png"), "toggling again restores the original sort bitmap"):
		return
	if not await _click(opening_key) or not await _click("Seat_%d" % int(opening.target)):
		return
	if not _expect(_button(opening_key).get_instance_id() == tile_id
		and _find("Seat_0").get_node("Health").get_child(0).get_instance_id() == pip_id,
		"sorting, picking and targeting preserve the same hand and unchanged health nodes"):
		return
	if not _expect(not _button("ConfirmAction").disabled, "selecting card and target enables confirmation"):
		return
	await _capture("05-arena.png")
	if not await _resize(Vector2i(1600, 720)) or not _check_table(false):
		return
	await _capture("06-arena-wide.png")
	if not await _resize(Vector2i(1024, 768)) or not _check_table(true):
		return
	await _capture("07-arena-compact.png")
	if not await _resize(Vector2i(720, 960)) or not _check_table(true) or not _check_hand_overflow():
		return
	await _capture("07b-arena-tall.png")
	if not _expect(not _button("ConfirmAction").disabled and session.current_view().revision == view.revision, "live resize preserves the pending command"):
		return

	if not await _resize(Vector2i(1280, 720)) or not await _click("DeckView"):
		return
	var drawer := _find("DeckCounter") as Control
	var stats_scroll := drawer.get_node("Sheet/Scroll") as ScrollContainer
	var grid := stats_scroll.get_node("Columns") as GridContainer
	if not _expect(drawer.visible and grid.columns == 6 and grid.get_child_count() == 6, "configured six-column counter opens"):
		return
	await _capture("08-counter.png")
	if not await _resize(Vector2i(1024, 768)):
		return
	print("LIULI_COUNTER rect=%s scroll=%s columns=%d content=%s range=%.1f page=%.1f" %
		[drawer.size, stats_scroll.size, grid.columns, grid.size, stats_scroll.get_v_scroll_bar().max_value, stats_scroll.get_v_scroll_bar().page])
	await _capture("09-counter-compact.png")
	if not _expect(grid.columns == 3 and stats_scroll.get_v_scroll_bar().max_value > stats_scroll.get_v_scroll_bar().page, "counter reflows from six to three scrollable columns"):
		return
	var scroll_pt := stats_scroll.get_global_rect().get_center()
	await _pointer(scroll_pt, MOUSE_BUTTON_WHEEL_DOWN)
	if not _expect(stats_scroll.scroll_vertical > 0, "wheel scrolls the compact counter"):
		return
	await _capture("10-counter-scrolled.png")
	var before := session.current_view() as Dictionary
	var under_modal := _button("Hand_%d" % int(opening.card)).get_global_rect()
	var outside := Vector2(under_modal.position.x + 7.0, under_modal.end.y - 10.0)
	if not _expect(not drawer.get_node("Sheet").get_global_rect().has_point(outside), "outside click fixture is outside the counter panel"):
		return
	await _pointer(outside)
	if not _expect(not drawer.visible and session.current_view().revision == before.revision and not _button("ConfirmAction").disabled, "counter consumes outside click; does not click through to a selected card"):
		return

	_card_pcm.clear_buffer()
	if not await _click("ConfirmAction"):
		return
	if not _expect(session.current_view().revision > view.revision and _button(opening_key) == null,
		"confirm commits a validated real command and removes the spent hand node"):
		return
	if not _expect(_find("PlayedCards").get_child_count() > 0 and _seen.has("use")
		and _player_path("CardFx").ends_with("/sha.mp3"), "real Sha creates a public card, flight, and sound without waiting for the animation"):
		return
	await create_timer(0.08).timeout
	await _capture("10a-play-fx.png")
	# The original clip starts softly, and the Dummy backend mixes in blocks.
	var audio_deadline := Time.get_ticks_msec() + 650
	while _card_peak <= 0.001 and Time.get_ticks_msec() < audio_deadline:
		var frames := _card_pcm.get_frames_available()
		if frames > 0:
			for frame in _card_pcm.get_buffer(frames):
				_card_peak = maxf(_card_peak, maxf(absf(frame.x), absf(frame.y)))
		if _card_peak <= 0.001:
			await create_timer(0.045).timeout
	if not _expect(_card_peak > 0.001, "the real Sha cue produces non-silent decoded PCM"):
		return
	if not await _click("MatchHistory"):
		return
	var history := _find("HistoryPopup") as Control
	if not _expect(history.visible and not history.get_node("History").get_parsed_text().is_empty(), "public match log shows actual events"):
		return
	if not await _click("MatchHistory") or not await _click("MatchMenu") or not await _click("MatchSettings"):
		return
	if not await _click("Tab_sound") or not await _check_mixer():
		return
	if not await _click("Tab_display") or not await _choose_motion("off"):
		return
	if not await _click("CloseSettings") or not await _exercise_response():
		return
	if not _expect(_off_batches > 0, "real choices continue without visual effects in Off"):
		return
	if not await _click("MatchMenu") or not await _click("MatchSettings") or not await _click("Tab_display") or not await _choose_motion("reduced"):
		return
	if not await _click("Tab_general") or not await _click("MatchSpeed") or not _expect(session.fast, "native speed control updates the session"):
		return
	if not await _click("CloseSettings") or not await _click("MatchMenu"):
		return
	await _capture("11-menu-compact.png")
	# Shorten only the smoke test's local-AI pause, not production game rules or timing.
	_find("Arena").get("_auto_timer").wait_time = 0.035
	if not await _click("MatchAuto"):
		return
	var deadline := Time.get_ticks_msec() + 55000
	while Time.get_ticks_msec() < deadline:
		view = session.current_view()
		if not view.winner.is_empty():
			break
		await create_timer(0.08).timeout
	if not _expect(view.winner not in ["", "draw"], "native controls and autoplay reach an actual victory"):
		return
	var winner: String = view.winner
	var result_frame := _find("Result").get_node("Panel/Frame") as TextureRect
	var art_deadline := Time.get_ticks_msec() + 2500
	while result_frame.texture == null and Time.get_ticks_msec() < art_deadline:
		await process_frame
	if not _expect(result_frame.texture != null and not _find("FrameFallback").visible, "actual settlement displays the original frame after loading"):
		return
	if not _expect(_reduced_batches > 0 and _seen.has("damage") and _seen.has("death")
		and _hit_sound and _death_voice and _terminal_sound,
		"the match emitted reduced damage/death effects and independent hit/death/finish audio cues"):
		return
	var file := ConfigFile.new()
	var prefs := Prefs.live()
	if not _expect(file.load(prefs.path) == OK and file.get_value("display", "motion") == "reduced"
		and file.get_value("audio", "music") == 0 and file.get_value("audio", "voice") == 100
		and file.get_value("audio", "effects") == prefs.audio_level("effects"), "the options survive reading the saved preferences"):
		return
	if not _expect(FileAccess.file_exists(session.replay_path), "finished match wrote a replay"):
		return
	var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(session.replay_path))
	if not _expect(Codec.validate_replay(record).get("winner", "") == winner, "saved replay independently reconstructs the result"):
		return
	for p: Dictionary in view.players:
		var rail := _find("Seat_%d" % int(p.id)).get_node("Health")
		var filled := 0
		for pip in rail.get_children():
			if pip.get_meta("ui_texture") != "hp.4":
				filled += 1
		if not _expect(rail.get_child_count() == int(p.max_hp) and filled == maxi(0, int(p.hp)),
			"reused health icons still reflect real post-match health"):
			return
	await create_timer(1.4).timeout
	await _capture("12-result-compact.png")
	if not await _resize(Vector2i(1280, 720)):
		return
	await _capture("13-result.png")
	_last_fx_sequence = 0
	if not await _click("LastReplayResult"):
		return
	view = session.current_view()
	if not _expect(view.replay and view.replay_index == 0 and view.replay_size > 0, "result opens a real paused replay"):
		return
	if not await _click("ReplayStep") or not _expect(session.current_view().replay_index == 1, "replay step applies the first recorded choice"):
		return
	await _capture("14-replay.png")

	print("LIULI_UI_RESULT window_sizes=1280x720,1600x720,1024x768,720x960 responsive=true hand_overlap=true local_response=true clicks=%d winner=%s replay=true counter_scroll=true renderer=%s" %
		[clicks, winner, DisplayServer.get_name()])
	print("BATTLE_PRESENTATION_RESULT effects=%s no_motion_batches=%d reduced_batches=%d draw_private=true mix_separate=true card_pcm_peak=%.4f hit_sound=%s death_voice=%s finish_sound=%s replay_open_silent=true" %
		[JSON.stringify(_seen), _off_batches, _reduced_batches, _card_peak, _hit_sound, _death_voice, _terminal_sound])
	app._toggle_audio()
	# Let the mixer drain its stop ramp before the test forcibly removes the scene.
	await create_timer(0.12).timeout
	root.remove_child(app)
	app.queue_free()
	await _settle()
	quit(1 if failed else 0)


func _check_typography(view: Dictionary) -> bool:
	var arena := _find("Arena")
	var skill := _find("SkillCaption") as Button
	var font := skill.get_theme_font("font") as FontVariation
	var count := arena.get_node("OwnCardCount/Number")
	var rank := arena.get_node("HandStrip").get_child(0).get_node("Rank") as Label
	var suit := rank.get_parent().get_node("Suit") as Label
	var action := _button("ConfirmAction") as Button
	var style := action.get_theme_stylebox("normal") as StyleBoxTexture
	if not _expect(font != null and font.base_font.resource_path.ends_with("/HYZLSJ-sfnt-v1.ttf")
			and font.base_font.has_char("武".unicode_at(0)) and skill.theme_type_variation == &"BattleSkill"
			and skill.get_theme_constant("outline_size") > 0,
			"original brush font and dark outline render the live skill label"):
		return false
	for character in "再起祸首武圣一0123456789／":
		if not _expect(font.has_char(character.unicode_at(0)), "HUD glyph is available: " + character):
			return false
	if not _expect(count.get_node("Held").text == str(view.players[0].hand_count) and count.get_node("Slash").text == "／"
			and count.get_node("Limit").text == str(view.players[0].hp)
			and arena.get_node("DeckView/Remaining").get_theme_font("font") == font,
			"live count and slash are shaped independently with the original HUD font"):
		return false
	if not _expect(rank.get_theme_font("font") is SystemFont and suit.get_theme_font("font").resource_path.ends_with("/suits.ttf")
			and style != null and action.text.is_empty() and style.texture.resource_path.ends_with("/btn.png"),
			"ranks, suits and baked action lettering use separate real render paths"):
		return false
	var clock_font := arena.get_node("RoundClock").get_theme_font("font") as FontVariation
	if not _expect(arena.get_node("Seat_0/Name").get_theme_font("font").resource_path.ends_with("/shousha.ttf")
			and clock_font != null and clock_font.base_font.resource_path.ends_with("/shousha.ttf") and clock_font.spacing_glyph > 0,
			"hero names and clock retain the original Shousha family"):
		return false
	print("LIULI_TYPOGRAPHY_RESULT hud_font=%s shousha_body=true rank_sans=true suit_font=true sprite_action=true live_counts=true" % font.base_font.get_font_name())
	return true


func _player_path(name_at: String) -> String:
	var player := _find(name_at) as AudioStreamPlayer
	return player.stream.resource_path if player != null and player.stream != null else ""


func _choose_motion(mode: String) -> bool:
	if not await _click("BattleMotion"):
		return false
	var option := _button("BattleMotion") as OptionButton
	var popup := option.get_popup()
	if not _expect(popup.visible, "real battle-motion menu is open"):
		return false
	for i in range(option.item_count):
		if option.get_item_metadata(i) != mode:
			continue
		popup.set_focused_item(i)
		for down in [true, false]:
			var event := InputEventKey.new()
			event.keycode = KEY_ENTER
			event.pressed = down
			root.push_input(event, true)
		await _settle()
		return _expect(Prefs.live().motion == mode and not popup.visible, "changed battle motion to " + mode)
	return _expect(false, "missing motion level " + mode)


func _check_mixer() -> bool:
	var prefs := Prefs.live()
	var music := app.get("_bgm") as AudioStreamPlayer
	var voice := app.get("_cue") as AudioStreamPlayer
	var card := _find("CardFx") as AudioStreamPlayer
	var effects := _find("EffectsVolume") as HSlider
	var music_bar := _find("MusicVolume") as HSlider
	var music_rect := music_bar.get_global_rect()
	var fx_rect := effects.get_global_rect()
	await _pointer(Vector2(music_rect.position.x + 1, music_rect.get_center().y))
	await _pointer(Vector2(fx_rect.position.x + fx_rect.size.x * 0.69, fx_rect.get_center().y))
	var level: int = prefs.audio_level("effects")
	if not _expect(prefs.audio_level("music") == 0 and level > 0 and level < 100
		and music.volume_linear < 0.001 and prefs.audio_level("voice") == 100
		and is_equal_approx(card.volume_linear, db_to_linear(-10.0) * level / 100.0)
		and is_equal_approx(voice.volume_linear, db_to_linear(-9.0)),
		"real sliders change only their corresponding playback groups"):
		return false
	await _capture("10c-audio-options.png")
	if not await _click("MatchSound") or not _expect(not card.playing and not voice.playing, "master mute stops battle audio"):
		return false
	return await _click("MatchSound")


func _inspect_event_batch(events: Array[Dictionary], view: Dictionary) -> void:
	var fx := _find("BattleFx")
	if view.replay and view.replay_index == 0:
		var voice := app.get("_cue") as AudioStreamPlayer
		var impact := _find("ImpactFx") as AudioStreamPlayer
		_expect(fx.get_child_count() == 0 and not voice.playing and not impact.playing, "opening paused replay starts with no live cues")
		return
	var mode: String = Prefs.live().motion
	var lite := mode == "reduced" or bool(view.fast)
	if not _expect(fx.get_child_count() <= (FX.LIMIT_LITE if lite else FX.LIMIT_FULL), "battle effects remain bounded"):
		return
	var had_event := false
	for event in events:
		var seq := int(event.seq)
		if not _expect(seq > _last_fx_sequence, "presentation only receives new event sequences"):
			return
		_last_fx_sequence = seq
		had_event = had_event or event.kind in FX.EFFECTS
		if event.kind == "damage":
			_hit_sound = _hit_sound or _player_path("ImpactFx").ends_with("/hurt.mp3")
		elif event.kind == "death" and not view.replay:
			var hero: String = view.players[int(event.actor)].hero
			var expected := Voice.death(hero, Prefs.live().skin_for(hero), Prefs.live().skin_voices)
			var voice := app.get("_cue") as AudioStreamPlayer
			_death_voice = _death_voice or (expected != null and voice.stream == expected and voice.playing)
		elif event.kind == "match_end" and not view.replay:
			_terminal_sound = _player_path("ImpactFx").ends_with("/finish.mp3")
		var node := fx.get_node_or_null("Fx_%s_%d" % [event.kind, seq])
		if node == null:
			continue
		_seen[event.kind] = int(_seen.get(event.kind, 0)) + 1
		if event.kind == "draw":
			var ghost := node.get_child(0) as TextureRect
			if not _expect(not lite and not event.has("shown") and ghost != null
				and ghost.texture.resource_path.ends_with("/cardback1.png"), "the private draw uses only the card back"):
				return
		elif event.kind == "damage" and not _capture_hit and not capture_dir.is_empty():
			_capture_hit = true
			_capture_damage.call_deferred()
	if had_event and mode == "off":
		_off_batches += 1
		_expect(fx.get_child_count() == 0, "effect layer stays empty in Off")
	elif had_event and lite:
		_reduced_batches += 1


func _capture_damage() -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_expect(image.save_png(capture_dir.path_join("11b-damage-fx.png")) == OK, "saved live damage frame")


func _exercise_response() -> bool:
	var deadline := Time.get_ticks_msec() + 16000
	while Time.get_ticks_msec() < deadline:
		var view: Dictionary = session.current_view()
		var d: Dictionary = view.decision
		if d.is_empty():
			if not view.winner.is_empty():
				break
			await create_timer(0.04).timeout
			continue
		var response := String(d.kind) in ["counter", "dodge", "duel", "rescue"]
		if response:
			if not _expect(_find("ResponseBand").visible and _button("Action_pass") != null, "actual response exposes the response band and cancel"):
				return false
			await _capture("10b-live-response.png")
		var op := Ai.pick(view)
		if not _expect(not op.is_empty(), "local decision has a legal choice"):
			return false
		if int(op.card) < 0:
			if not await _click("Action_" + String(op.action)):
				return false
		else:
			if not await _click("Hand_%d" % int(op.card)):
				return false
			var variant := _button("As_" + String(op.effective))
			if variant != null and variant.is_visible_in_tree():
				if not await _click(String(variant.name)):
					return false
			if op.action == "use" and int(op.target) > 0:
				if not await _click("Seat_%d" % int(op.target)):
					return false
			if not await _click("ConfirmAction"):
				return false
		if not _expect(session.current_view().revision > view.revision, "local decision advanced through Control input"):
			return false
		if response:
			return true
	return _expect(false, "deterministic UI match did not reach a local response")


func _check_hand_overflow() -> bool:
	var live: Control = _find("HandStrip")
	var strip := Strip.new()
	app.add_child(strip)
	strip.hide()
	strip.size = live.size
	strip.card_size = live.get("card_size")
	strip.lift = live.get("lift")
	strip.separation = live.get("separation")
	# Layout-only stress fixture: no command or card is injected into the live match.
	for i in range(14):
		var spec: Array = C.DECK.SPECS[i]
		var card := Card.instantiate()
		strip.add_child(card)
		card.setup({"id": i, "suit": spec[0], "rank": spec[1], "type": spec[2]}, true, false)
	strip.arrange()
	var first := strip.get_child(0) as Control
	var second := strip.get_child(1) as Control
	var last := strip.get_child(13) as Control
	var gap_px := second.position.x - first.position.x
	var fit := gap_px > 0.0 and gap_px < first.size.x and last.position.x + last.size.x <= strip.size.x + 1.0
	strip.free()
	return _expect(fit, "14 cards automatically overlap, stay in bounds and keep distinct hit strips")


func _check_table(compact: bool) -> bool:
	var view := root.get_visible_rect()
	var own := _button("Seat_0").get_global_rect()
	var left := _button("Seat_3").get_global_rect()
	var center := _button("Seat_2").get_global_rect()
	var right := _button("Seat_1").get_global_rect()
	var hand: Rect2 = _find("HandStrip").get_global_rect()
	var skills: Rect2 = _find("SkillArea").get_global_rect()
	var actions: Rect2 = _find("MatchControls").get_global_rect()
	var history := _button("MatchHistory").get_global_rect()
	var detail: Rect2 = _find("ResponseBand").get_global_rect()
	for rect in [own, left, center, right, hand, skills, actions, history, detail]:
		if not _expect(view.grow(1.0).encloses(rect), "layout is in bounds: %s inside %s" % [rect, view]):
			return false
	var opponents_fit := not left.intersects(center) and not center.intersects(right) and not left.intersects(right)
	var same_y := absf(center.position.y - left.position.y) < 1.0 and absf(center.position.y - right.position.y) < 1.0
	return _expect(opponents_fit and same_y == compact and own.get_center().x > view.size.x * 0.8
		and not hand.intersects(skills) and not hand.intersects(own) and not actions.intersects(hand) and not history.intersects(hand) and (not compact or not detail.intersects(history)),
		"responsive seats, hand, action row, history and skill rail do not overlap (compact=%s)" % compact)


func _same_row(group: Control) -> bool:
	var y: float = group.get_child(0).position.y
	for child: Control in group.get_children():
		if absf(child.position.y - y) > 1.0:
			return false
	return true


func _resize(size_px: Vector2i) -> bool:
	root.size = size_px
	await _settle()
	var viewport := root.get_visible_rect().size
	print("LIULI_VIEWPORT requested=%s window=%s logical=%s" % [size_px, root.size, viewport])
	return _expect(root.size == size_px and absf(viewport.aspect() - Vector2(size_px).aspect()) < 0.01,
		"real window resize preserves requested aspect")


func _find(key: String) -> Node:
	return app.find_child(key, true, false)


func _button(key: String) -> BaseButton:
	return _find(key) as BaseButton


func _click(key: String) -> bool:
	await _settle()
	var btn := _button(key)
	if not _expect(btn != null and btn.is_visible_in_tree() and not btn.disabled, "clickable: " + key):
		return false
	var rect := btn.get_global_rect()
	var pt := rect.get_center()
	var strip := btn.get_parent()
	if strip.name == &"HandStrip" and btn.get_index() < strip.get_child_count() - 1:
		var next := strip.get_child(btn.get_index() + 1) as Control
		pt.x = (rect.position.x + minf(rect.end.x, next.get_global_rect().position.x)) * 0.5
	if not _expect(root.get_visible_rect().has_point(pt), "button in viewport: " + key):
		return false
	await _pointer(pt)
	clicks += 1
	return true


func _pointer(pt: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pt
	motion.global_position = pt
	root.push_input(motion, true)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = pt
		ev.global_position = pt
		ev.button_index = button
		ev.pressed = down
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down and button == MOUSE_BUTTON_LEFT else 0
		root.push_input(ev, true)
	await _settle()


func _settle() -> void:
	for i in range(4):
		await process_frame


func _capture(name_of_file: String) -> void:
	if capture_dir.is_empty():
		return
	await _settle()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if _expect(image != null and not image.is_empty(), "rendered " + name_of_file):
		_expect(image.save_png(capture_dir.path_join(name_of_file)) == OK, "saved " + name_of_file)


func _expect(ok: bool, detail: String) -> bool:
	if not ok:
		failed = true
		push_error("LIULI_UI_SMOKE " + detail)
		quit(1)
	return ok
