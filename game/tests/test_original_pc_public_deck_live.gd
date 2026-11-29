extends "res://tests/test_original_pc_drag_play_live.gd"
## PC actual DeckView -> public CardRecorder-style reference sheet.
const VisualLoads := preload("res://presentation/visual_loads.gd")
const Audio := preload("res://presentation/battle/battle_audio.gd")
const Ink := preload("res://presentation/original_pc/hud/board_hud_art.gd")
var _audio_evidence := {}


func _wheel(p: Vector2) -> void:
	var b := InputEventMouseButton.new()
	b.position = p
	b.global_position = p
	b.button_index = MOUSE_BUTTON_WHEEL_DOWN
	b.pressed = true
	b.factor = 1.0
	root.push_input(b, true)


func _audio_sample(player: AudioStreamPlayer, bus: int) -> bool:
	var peak := -200.0
	var elapsed := 0.0
	var path := ""
	var until := Time.get_ticks_msec() + 400
	while Time.get_ticks_msec() < until:
		await process_frame
		if player.playing:
			path = player.stream.resource_path
			elapsed = maxf(elapsed, player.get_playback_position())
		peak = maxf(peak, maxf(AudioServer.get_bus_peak_volume_left_db(bus, 0),
			AudioServer.get_bus_peak_volume_right_db(bus, 0)))
		if elapsed >= 0.035 and peak > -74.0:
			break
	_audio_evidence = {"path": path, "position": elapsed, "peak_db": peak}
	return path.ends_with("/portrait_actions/TinyButton.mp3") and elapsed >= 0.035 and peak > -74.0


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_capture = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() == "WASAPI"
			and "--isolated-prefs" in args and _capture.is_absolute_path()
			and DirAccess.dir_exists_absolute(_capture), "actual Windows viewport with isolated WASAPI"):
		quit(2)
		return
	root.size = Vector2i(1334, 750)
	var pref := Prefs.live()
	pref.choose_motion("off")
	pref.choose_audio_level("music", 0)
	pref.choose_audio_level("voice", 0)
	pref.choose_audio_level("effects", 85)
	AudioServer.set_bus_mute(0, true)
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_app._rule_mode = Army.EIGHT
	_app._new_table()
	_table = _app._table as Table
	_session = _app._session
	_session.military_identity_replay_root = _capture
	_session.changed.connect(func(_view: Dictionary) -> void: _session._timer.stop.call_deferred())
	_table.choice_requested.connect(func(id: int, rev: int, choice: String) -> void: _sent.append([id, rev, choice]))
	var audio := _app._battle_audio as Audio
	var menu := audio.get_node("MenuFx") as AudioStreamPlayer
	AudioServer.add_bus()
	var bus := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, &"DeckCueMeter")
	menu.bus = &"DeckCueMeter"
	var state := _fixture()
	if not _check(state != null, "genuine Army8 round with a legal ordinary hand"):
		await _write_result()
		return
	_session._begin_live(state, Army.EIGHT)
	await _frames()
	var hand := _table.find_child("Hand_0", true, false) as Tile
	await _tap(hand)
	var old := state.fingerprint()
	var deck := _table._board_deck
	var widget := _table._deck_entry
	var menu_events: Array[String] = []
	_table.menu_sound_requested.connect(menu_events.append)
	var original_decision: Dictionary = _session.current_view().decision.duplicate(true)
	await _tap(widget)
	var result := await _audio_sample(menu, bus)
	_check(result and menu_events == ["pc_deck_tiny"], "native open click produces real TinyButton PCM",
		{"signals": menu_events.duplicate(), "audio": _audio_evidence})
	var v := _session.current_view()
	var expected := "牌堆 %d  ·  弃牌 %d" % [v.deck_count, v.discard_count]
	_check(deck.visible and deck._counts.text == expected and str(v.deck_count) == widget.remaining.text,
		"public counts match only the current authorized totals", {"deck": v.deck_count, "discard": v.discard_count})
	_check(deck._sheet.size.x == 890 and deck._title.get_theme_font_size(&"font_size") == 40,
		"native rendered 890-wide sheet and forty-point title", {"ruleset": deck._catalog_ruleset,
			"military_ruleset": v.get("military_ruleset"), "mode": v.get("mode_id"),
			"table": str(_table.size), "psize": str(root.size), "unit": _table._screen_unit(),
			"sheet": str(deck._sheet.size)})
	_check(deck._note.text.contains("固定") and deck._note.text.contains("不含暗牌"), "catalog explicitly labels its public fixed source")
	_check(state.fingerprint() == old and _table._selected_id == 0 and _sent.is_empty(),
		"opening does not change drafted card, request or kernel")
	_table._send(original_decision.options[0].id, original_decision.request_id, original_decision.revision)
	_check(_sent.is_empty(), "even a direct local Confirm route is blocked under the sheet")

	var pools = deck.get("_wide_scrolls")
	if _check(pools is Array and pools.size() == 4 and not deck._scroll.visible, "four separate native scroll pools"):
		var row_label: Label = deck._entries.sha
		var title_amount := deck._rows.sha.get_child(1) as Label
		var native_recipe_sha := 0
		for row: Array in Army.Prints.ROWS:
			if row[2] == "sha" and row.size() == 3:
				native_recipe_sha += 1
		_check(row_label.get_theme_font_size(&"font_size") == 24
			and title_amount.get_theme_font_size(&"font_size") == 30 and title_amount.text == "x%d" % native_recipe_sha,
			"print name 24 and fixed numeric count 30; ignores private/fixture deck", {"count": native_recipe_sha})
		_check(deck._wide_head.size.is_equal_approx(Vector2(834, 45))
			and pools[2].position.is_equal_approx(Vector2(439, 124)),
			"native shared heading and equipment list offsets")
		var pool := pools[2] as ScrollContainer
		var others: Array = [pools[0].scroll_vertical, pools[1].scroll_vertical, pools[3].scroll_vertical]
		for tick in 6:
			_wheel(_center(pool))
		await _frames()
		_check(pool.scroll_vertical > 0 and [pools[0].scroll_vertical, pools[1].scroll_vertical,
			pools[3].scroll_vertical] == others, "actual wheel scrolls equipment without moving other columns")
		_check(not pool.get_v_scroll_bar().is_visible_in_tree(),
			"authored scroll bar is hidden but wheel movement still works")
		await _screenshot("01-native-public-deck")
		root.size = Vector2i(1680, 720)
		await _frames()
		_check(deck._native_wide and deck._sheet.size.x == 890 and deck._counts.text == expected
			and pool.scroll_vertical > 0, "wide resizing preserves native width, public contents and active scroll")
		await _screenshot("02-wide-public-deck")
		root.size = Vector2i(740, 560)
		await _frames()
		_check(not deck._native_wide and deck._scroll.visible and not pool.visible
			and deck._groups[2].get_parent() == deck._columns and deck._close.is_visible_in_tree(),
			"compact reflow preserves all groups and the close control")
		await _screenshot("03-compact-fixed-catalog")

	var out := root.get_visible_rect().position + Vector2(9, 9)
	_move(out)
	_button(out, true)
	_button(out, false)
	await _frames()
	_check(not deck.visible and widget.has_focus() and menu_events.size() == 1
		and _table._selected_id == 0 and state.fingerprint() == old,
		"outside dismissal is silent and returns focus with the exact draft intact")
	pref.choose_audio_level("effects", 0)
	await _tap(widget)
	_check(deck.visible and not menu.playing, "turning effects off leaves the same utility functional and silent")
	await _tap(deck._close)
	_check(not deck.visible and widget.has_focus() and _sent.is_empty(), "explicit Close returns focus without a choice")
	_check(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok
		and _session.current_view().decision == original_decision, "zones and replay still validate at same request")
	await _write_result()


func _write_result() -> void:
	if is_instance_valid(_session):
		_session.stop()
	if is_instance_valid(_app):
		_app.queue_free()
	var deadline := Time.get_ticks_msec() + 4500
	while VisualLoads.live().is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _frames()
	var failures := _checks.filter(func(item: Dictionary) -> bool: return not item.ok).size()
	var f := FileAccess.open(_capture.path_join("public-deck-live.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"checks": _checks, "audio": _audio_evidence,
			"driver": AudioServer.get_driver_name(), "failures": failures}, "  "))
		f.close()
	else:
		failures += 1
	print("PC_PUBLIC_DECK checks=%d failures=%d" % [_checks.size(), failures])
	quit(int(failures != 0))
