extends SceneTree
## Real-Windows workflow in the existing host. A verified seed-94 recording is
## copied into a fresh test path; it is never written back to its source.

const Scene := preload("res://presentation/original_pc/menu/menu_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Tray := preload("res://presentation/original_pc/menu/ingame_tray.gd")
const Prefs := preload("res://application/client_preferences.gd")
const AI := preload("res://rules/identity_ai.gd")
const Duel := preload("res://rules/dianjiang_rules.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const BASE := Vector2i(1334, 750)
const REPLAY_SHA := "d872e41f229b9e9887b71e5340d8af4c09a80ab2b1b572eaa4972a659030d485"

var _app: App
var _session: Node
var _arena: Control
var _tray: Tray
var _exit: ConfirmationDialog
var _output := ""
var _replay := ""
var _checks := 0
var _frames := PackedStringArray()
var _sizes: Array[Dictionary] = []
var _badges: Array[StringName] = []
var _cues := PackedStringArray()
var _issued := PackedStringArray()
var _auto_option := ""
var _menu_pcm := AudioEffectCapture.new()
var _menu_peak := 0.0
var _muted_peak := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_output = arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--replay-fixture="):
			_replay = arg.trim_prefix("--replay-fixture=")
	if not _expect(DisplayServer.get_name() != "headless" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and _output.is_absolute_path() and DirAccess.dir_exists_absolute(_output)
			and DirAccess.get_files_at(_output).is_empty() and DirAccess.get_directories_at(_output).is_empty()
			and "--seed=94" in OS.get_cmdline_user_args()
			and _replay.is_absolute_path() and FileAccess.get_sha256(_replay) == REPLAY_SHA,
			"fresh captures and the pinned previous replay, in a real isolated Window"):
		return
	root.unresizable = true
	root.size = BASE
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession")
	_exit = _app._exit_dialog
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "PC Menu QA")
	_menu_pcm.buffer_length = 0.9
	AudioServer.add_bus_effect(bus, _menu_pcm)
	(_app.find_child("MenuFx", true, false) as AudioStreamPlayer).bus = &"PC Menu QA"
	var working_replay := _output.path_join("identity-verified-input.json")
	if not _expect(DirAccess.copy_absolute(_replay, working_replay) == OK, "copy a test replay, do not modify it in place"):
		return
	_session.replay_path = working_replay
	# Change only the test process's opening option, not the user's preferences.
	Prefs.live().identity_opening_redraw = "disabled"
	if not await _start_from_title():
		return
	await _settle()
	_bind_arena()
	var opening := _view().duplicate(true)
	if not _expect(root.size == BASE and opening.decision.kind == "play" and opening.hand.size() == 6
			and _tray != null and _app.get_node("MatchSession") == _session, "normal started identity and exactly the existing session host"):
		return
	if not await _menu_guards(opening):
		return
	if not await _settings_routes(opening):
		return
	if not await _record_and_exit(opening):
		return
	if not await _autoplay(opening):
		return
	if not await _replay_routes(working_replay):
		return
	if not await _duel_route():
		return
	if not _expect(FileAccess.get_sha256(working_replay) == REPLAY_SHA and FileAccess.get_sha256(_replay) == REPLAY_SHA,
			"live cancellation, leave and playback kept recording bytes and original input intact"):
		return
	var out := FileAccess.open(_output.path_join("menu-test.json"), FileAccess.WRITE)
	if not _expect(out != null, "save receipt"):
		return
	out.store_string(JSON.stringify({
		"result": "PASS", "checks": _checks, "engine": Engine.get_version_info().string,
		"renderer": str(RenderingServer.get_current_rendering_method()), "display": DisplayServer.get_name(),
		"seed": 94, "host": "existing Liuli main / MatchSession / SettingsPage / HistoryPopup",
		"window_checks": _sizes, "captures": _frames, "auto_option": _auto_option,
		"verified_replay_sha256": REPLAY_SHA, "local_choices_sent_in_identity": _issued,
		"first_menu_actions": _badges, "menu_cues_observed": _cues,
		"menu_pcm_peak": _menu_peak, "muted_pcm_peak": _muted_peak,
	}, "  ", true) + "\n")
	print("ORIGINAL_PC_MENU PASS: %d assertions · existing host · settings, record, leave, local AI and replay" % _checks)
	var test_bus := AudioServer.get_bus_index("PC Menu QA")
	AudioServer.remove_bus(test_bus)
	_menu_pcm = null
	var loads := Loads.live()
	var drain_until := Time.get_ticks_msec() + 2000
	while loads.is_processing() and Time.get_ticks_msec() < drain_until:
		await process_frame
	_app.queue_free()
	await _settle()
	# Window/AudioServer can still own the final queued presentation work.
	await RenderingServer.frame_post_draw
	quit()


func _start_from_title() -> bool:
	if not await _click("OfflineMode") or not await _click("identity") or not await _click("ModeStart"):
		return false
	var deadline := Time.get_ticks_msec() + 3500
	while _app._page != "picker" and Time.get_ticks_msec() < deadline:
		await process_frame
	await _settle()
	var preview := _find("PickerBackdrop") as Control
	if not _expect(preview != null and preview.original_pc_menu.corner.disabled,
			"actual title-to-picker path prepares the candidate but cannot open the tray before a match"):
		return false
	if not await _click("FreeChoose") or not await _click("Hero_guanyu"):
		return false
	return _expect(_app._table == preview and not preview.original_pc_menu.corner.disabled,
		"selecting a general promotes the existing preview, enables the menu and starts a real match")


func _bind_arena() -> void:
	_arena = _app._table
	_tray = _arena.original_pc_menu as Tray
	_tray.sound_requested.connect(func(key: String) -> void: _cues.append(key))
	_arena.choice_requested.connect(func(_request: int, _revision: int, option: String) -> void: _issued.append(option))


func _menu_guards(opening: Dictionary) -> bool:
	await _open_tray()
	var plus := _tray.corner
	var strip: Control = _tray.get_node("OriginalPCMenuStrip")
	if not _expect(_tray.is_open and _tray._slide < 1.0 and _tray.covers_table
			and strip.position.x > _tray._strip_rest.x and _cues.has("caidan"),
			"actual plus opens the source slide, starts a cue and blocks the table immediately"):
		return false
	var menu_fx := _app.find_child("MenuFx", true, false) as AudioStreamPlayer
	if not _expect(menu_fx.stream != null and menu_fx.playing, "the existing audio host plays the actual menu stream"):
		return false
	await create_timer(0.31).timeout
	_menu_peak = _pcm_peak()
	if not _expect(_menu_peak > 0.0005, "non-zero PCM on the real menu stream before enabling mute"):
		return false
	if not _expect(is_equal_approx(_tray._slide, 1.0) and absf((plus.get_node("Icon") as Sprite2D).rotation_degrees - 45.0) < 0.1
			and not _arena.get_node("MatchMenu").visible and not _arena.get_node("MenuPopup").visible,
			"tray settles, plus becomes cross, old tray is not stacked underneath"):
		return false
	_badges.assign(_tray._alive_actions)
	if not _expect(_badges == [&"leave", &"history", &"settings", &"auto"],
			"only four executable local entries; no escape / surrender / room / capture / peek actions"):
		return false
	if not await _geometry(BASE, "01-menu-16x9.png"):
		return false
	await _open_tray()
	await create_timer(0.31).timeout
	if not _expect(not _tray.covers_table and _view() == opening, "clicking the same plus-as-cross closes without gameplay"):
		return false
	await _open_tray()
	await create_timer(0.31).timeout
	for i in range(6):
		_key(KEY_TAB)
		var focused := root.gui_get_focus_owner()
		if not _expect(focused == plus or _tray._strip.is_ancestor_of(focused), "Tab stays within open menu"):
			return false
	var end_button := _button("Action_end")
	if not _expect(end_button != null, "live end-play exists beneath the menu"):
		return false
	await _pointer(end_button.get_global_rect().get_center())
	if not _expect(_view() == opening and _issued.is_empty() and not _tray.is_open,
			"outside click dismisses rather than activating the underlying end-play"):
		return false
	await create_timer(0.31).timeout
	if not _expect(not _tray.covers_table and plus.has_focus(), "dismissal restores focus after slide"):
		return false
	await _open_tray()
	_key(KEY_ESCAPE)
	await create_timer(0.31).timeout
	return _expect(not _tray.covers_table and _view() == opening and _cues.has("label"),
		"Escape closes without advancing the decision")


func _settings_routes(opening: Dictionary) -> bool:
	await _show_menu_item("PC_settings")
	if not _expect(_app._settings_page != null and _app._settings_page._tab == "options"
			and _arena._settings_open and not _tray.covers_table and _view() == opening,
			"PC settings opens the existing options page on the very same live match"):
		return false
	if not await _click("Tab_display") or not await _choose("BattleMotion", "off"):
		return false
	if not await _choose("AspectRatio", "4:3"):
		return false
	if not _expect(_app._display.fitted_rect.size.aspect() > 1.33 and _app._display.fitted_rect.size.aspect() < 1.34,
			"screen ratio uses existing DisplaySurface in this candidate"):
		return false
	if not await _choose("AspectRatio", "auto"):
		return false
	if not await _choose("DisplayResolution", "960x540"):
		return false
	if not _expect(root.size == Vector2i(960, 540), "resolution choice changes the real Windows client area"):
		return false
	if not await _choose("DisplayResolution", "auto"):
		return false
	root.size = BASE
	await _settle()
	if not await _click("Tab_sound"):
		return false
	var effects := _find("EffectsVolume") as HSlider
	if not _expect(effects != null and effects.is_visible_in_tree(), "existing effects slider"):
		return false
	await _pointer(Vector2(effects.get_global_rect().position.x + 2, effects.get_global_rect().get_center().y))
	if not _expect(Prefs.live().audio_level("effects") == 0, "real slider mutes independent effects channel"):
		return false
	if not await _click("Tab_appearance") or not await _click("GoStaticSkins"):
		return false
	if not _expect(_find("StaticSkinPage") != null and _find("DynamicSkinPage") == null, "static manager remains independent"):
		return false
	if not await _click("Ext_dynamic"):
		return false
	if not _expect(_find("DynamicSkinPage") != null and _find("StaticSkinPage") == null, "dynamic manager remains independent"):
		return false
	if not await _click("CloseSettings") or not _expect(_app._settings_page == null and not _arena._settings_open
			and _tray.corner.has_focus() and _view() == opening, "closing settings restores corner focus and original live request"):
		return false
	_menu_pcm.clear_buffer()
	await _open_tray()
	var menu_fx := _app.find_child("MenuFx", true, false) as AudioStreamPlayer
	if not _expect(_tray.is_open and _tray._slide == 1.0 and _tray._animation == null and not menu_fx.playing,
			"off motion snaps both visuals; a muted host makes no playback for the still-dispatched menu cue"):
		return false
	for fixture in [[Vector2i(1024, 768), "02-menu-4x3.png"], [Vector2i(1680, 720), "03-menu-21x9.png"],
		[Vector2i(540, 760), "04-menu-narrow.png"], [Vector2i(1920, 540), "08-menu-32x9.png"]]:
		if not await _geometry(fixture[0], fixture[1]):
			return false
	Prefs.live().choose_aspect("9:20")
	if not await _geometry(Vector2i(540, 420), "09-menu-wrap-9x20.png", true):
		return false
	_muted_peak = _pcm_peak()
	if not _expect(_muted_peak < 0.00001, "muted audio bus has no menu PCM during open and resizes"):
		return false
	if not await _click("PC_settings") or not _expect(_app._settings_page != null,
			"actual pointer reaches the lower row on the extremely narrow fitted canvas"):
		return false
	if not await _click("CloseSettings") or not await _click("DeckView"):
		return false
	if not _expect(_arena._deck.visible and not _tray.covers_table,
			"reused original corner does not steal the narrow deck button"):
		return false
	_key(KEY_ESCAPE)
	await _settle()
	Prefs.live().choose_aspect("auto")
	root.size = BASE
	await _settle()
	_key(KEY_ESCAPE)
	await _settle()
	if not await _click("SortHand") or not _expect(_arena._sorted, "retained hand sorting works under new chrome"):
		return false
	if not await _click("SortHand") or not await _click("RoundMenuButton"):
		return false
	if not _expect(_arena._round_open(), "retained clock is still an actual entry, separate from the tray"):
		return false
	if not await _click("Round_options"):
		return false
	return await _click("CloseSettings") and _expect(not _arena._round_open() and _view() == opening,
		"clock also routes to the same settings without consuming a turn")


func _record_and_exit(opening: Dictionary) -> bool:
	await _show_menu_item("PC_history")
	var history := _find("History") as RichTextLabel
	if not _expect(history.is_visible_in_tree() and _arena._pc_history_blocker.visible
			and history.get_parsed_text().contains("身份局开始") and history.get_parsed_text().contains("摸了")
			and not history.get_parsed_text().contains("【") and _view() == opening,
			"real record shows public draw counts but no hidden card names in the opening"):
		return false
	if not await _capture("05-record.png") or not await _click("ClosePCRecord"):
		return false
	if not _expect(not history.is_visible_in_tree() and not _arena._pc_modal_open() and _tray.corner.has_focus(),
			"record returns without changing the match"):
		return false
	await _show_menu_item("PC_leave")
	if not _expect(_exit.visible and _arena._exit_open and _view() == opening,
			"Exit opens existing confirmation, not immediate loss / exit"):
		return false
	await _dialog_click(_exit.get_cancel_button())
	return _expect(not _exit.visible and not _arena._exit_open and _tray.corner.has_focus()
		and _view() == opening and _issued.is_empty(), "Cancel keeps the exact same board and pending choice")


func _autoplay(opening: Dictionary) -> bool:
	_auto_option = AI.pick(opening).id
	await _show_menu_item("PC_auto")
	if not _expect(_arena._autoplay and not _arena._auto_timer.is_stopped() and _view() == opening,
			"local AI enabled, no immediate or synthetic command"):
		return false
	await _open_tray()
	if not _expect(_arena._auto_timer.is_stopped() and (_button("PC_auto").accessibility_name == "取消托管"),
			"showing the tray holds the local AI timer and exposes its active state"):
		return false
	await create_timer(0.78).timeout
	if not _expect(_view() == opening and _issued.is_empty(), "no local AI command slipped through modal"):
		return false
	if not await _capture("06-auto-armed.png"):
		return false
	_key(KEY_ESCAPE)
	var deadline := Time.get_ticks_msec() + 2000
	while _issued.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _expect(_issued.size() == 1 and _issued[0] == _auto_option and int(_view().revision) > int(opening.revision),
			"the resumed real AI submits the current offered option through the host"):
		return false
	if not await _click("AutoStop") or not _expect(not _arena._autoplay and _arena._auto_timer.is_stopped(),
			"on-table cancel stops the same AI, not a second auto flag"):
		return false
	await _show_menu_item("PC_leave")
	if not _expect(_exit.visible, "an unfinished live match still asks for confirmation"):
		return false
	await _dialog_click(_exit.get_ok_button())
	return _expect(_view().is_empty() and _app._page == "picker" and _app.get_node("MatchSession") == _session,
		"confirmed exit returned to the host's picker and stopped the old session")


func _replay_routes(working_replay: String) -> bool:
	var clicked := await _click("LastReplay")
	if not clicked:
		return false
	_bind_arena()
	var view := _view().duplicate(true)
	if not _expect(view.replay and view.decision.is_empty() and view.replay_size == 33
			and view.replay_index == 0 and not view.playing, "validated previous record opens in read-only playback"):
		return false
	await _open_tray()
	if not _expect(_tray._alive_actions == [&"leave", &"history", &"settings"] and not _button("PC_auto").is_visible_in_tree()
			and not _arena._autoplay and _arena._auto_timer.is_stopped(), "replay has no auto action or live request"):
		return false
	if not await _capture("07-replay-menu.png"):
		return false
	_key(KEY_ESCAPE)
	await _settle()
	if not await _click("ReplayStep") or not _expect(_view().replay_index == 1 and _view().decision.is_empty(),
			"native next-step remains available when the tray closes"):
		return false
	for i in range(32):
		if not await _click("ReplayStep"):
			return false
	if not _expect(_view().replay_index == 33 and _view().winner == "lord" and _view().decision.is_empty()
			and _arena.get_node("Result").visible,
			"replay reaches the existing settlement without creating a live decision"):
		return false
	await _show_menu_item("PC_leave")
	return _expect(not _exit.visible and _view().is_empty() and _app._page == "picker"
		and FileAccess.get_sha256(working_replay) == REPLAY_SHA, "exiting replay does not record or play a live command")


func _duel_route() -> bool:
	_app._rule_mode = Duel.ID
	_app._start_dianjiang("guanyu", "zhaoyun", true)
	await _settle()
	_bind_arena()
	var before := _view().duplicate(true)
	if not _expect(before.get("mode_id") == Duel.ID and before.players.size() == 2,
			"second shipped mode uses the same tray without loading identity-only behavior"):
		return false
	await _show_menu_item("PC_settings")
	if not _expect(_app._settings_page.initial_mode == before.mode_id, "duel settings retain current mode"):
		return false
	return await _click("CloseSettings") and _expect(_view() == before, "duel returns to the same local choice")


func _geometry(dimensions: Vector2i, file: String, expect_wrap := false) -> bool:
	root.size = dimensions
	await _settle()
	var viewport := _tray.get_global_rect().intersection(root.get_visible_rect())
	var unit := root.get_stretch_transform()
	var trail: Array[Rect2] = []
	var minimum := INF
	var row_positions := {}
	var plus := _tray.get_global_transform() * _tray.corner_hit_bounds()
	for id: StringName in _tray._alive_actions:
		var button: Button = _tray._icons[id]
		var box := button.get_global_rect()
		var pixels: Vector2 = (unit * box).size
		minimum = minf(minimum, minf(pixels.x, pixels.y))
		if not _expect(root.size == dimensions and viewport.grow(0.3).encloses(box) and not box.intersects(plus)
				and not trail.any(func(rect: Rect2) -> bool: return rect.intersects(box)), str(dimensions) + " non-overlapping usable menu hit targets"):
			return false
		trail.append(box)
		row_positions[roundi(box.position.y)] = true
	if not _expect(minimum >= 43.9 and viewport.grow(0.3).encloses(plus), "targets stay readable and the plus is within bounds"):
		return false
	var deck: Control = _arena.get_node("DeckView")
	if not _expect(not plus.intersects(deck.get_global_rect()), "closed-state plus cannot steal the deck entry"):
		return false
	if not _expect(row_positions.size() > 1 if expect_wrap else row_positions.size() == 1,
			"usable canvas has the expected elastic row count"):
		return false
	_sizes.append({"window": [dimensions.x, dimensions.y], "min_icon_hit_px": minimum, "rows": row_positions.size(),
		"fitted_ratio": viewport.size.aspect()})
	return await _capture(file)


func _show_menu_item(name: String) -> void:
	await _open_tray()
	if _tray._seconds > 0.0:
		await create_timer(_tray._seconds + 0.03).timeout
	await _click(name)


func _open_tray() -> void:
	var glyph := _tray.corner.get_node("Icon") as Sprite2D
	await _pointer(glyph.global_position)


func _choose(key: String, value: String) -> bool:
	if not await _click(key):
		return false
	var b := _button(key) as OptionButton
	var popup := b.get_popup()
	if not _expect(popup.visible, "real popup of " + key):
		return false
	for i in range(b.item_count):
		if b.get_item_metadata(i) == value:
			popup.set_focused_item(i)
			_key(KEY_ENTER)
			await _settle()
			return _expect(not popup.visible and b.get_item_metadata(b.selected) == value, "selected: " + value)
	return _expect(false, "offered option: " + value)


func _dialog_click(button: Button) -> void:
	# Dispatch through the parent Window, like a click on its real embedded
	# ConfirmationDialog. Child-only push_input omits Window focus routing.
	await _pointer(Vector2(_exit.position) + button.get_global_rect().get_center())


func _pcm_peak() -> float:
	var peak := 0.0
	for stereo: Vector2 in _menu_pcm.get_buffer(_menu_pcm.get_frames_available()):
		peak = maxf(peak, maxf(absf(stereo.x), absf(stereo.y)))
	return peak


func _click(name: String) -> bool:
	var b := _button(name)
	if not _expect(b != null and b.is_visible_in_tree() and not b.disabled, "visible and available: " + name):
		return false
	await _pointer(b.get_global_rect().get_center())
	return true


func _pointer(point: Vector2, viewport: Viewport = null) -> void:
	if viewport == null:
		viewport = root
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	viewport.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		viewport.push_input(event, true)
	await _settle()


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _capture(file: String) -> bool:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not _expect(image != null and not image.is_empty() and image.save_png(_output.path_join(file)) == OK,
			"Windows framebuffer: " + file):
		return false
	_frames.append(file)
	return true


func _settle() -> void:
	await process_frame
	await process_frame


func _view() -> Dictionary:
	return _session.current_view()


func _find(name: String) -> Node:
	return _app.find_child(name, true, false)


func _button(name: String) -> BaseButton:
	return _find(name) as BaseButton


func _expect(ok: bool, detail: String) -> bool:
	_checks += 1
	if not ok:
		push_error("ORIGINAL_PC_MENU FAIL [%d]: %s" % [_checks, detail])
		quit(1)
	return ok
