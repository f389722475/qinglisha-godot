extends "res://presentation/table_command_view.gd"
## Archived Liuli fixture; production has no dependency on this class.
const Art := preload("res://appearance/skin_library.gd")
const S := preload("res://presentation/liuli/skin.gd")
const BattleFx := preload("res://presentation/battle/battle_fx.gd")
const RoundShortcuts := preload("res://presentation/liuli/round_shortcuts.gd")
const RoundMenuHandle := preload("res://presentation/liuli/round_menu_handle.gd")
const CARD := preload("res://presentation/liuli/card.tscn")
const HERO := preload("res://presentation/liuli/hero.tscn")
const OPENING_SCORE := preload("res://presentation/liuli/opening_hand_score.tscn")
var _battle_fx: BattleFx
var _round_shortcuts: RoundShortcuts
var _recent_tween: Tween
var _action_art: Dictionary[String, Texture2D] = {}
var _face_art: Dictionary[String, Texture2D] = {}
var _opening_score: Control
@onready var _clock_handle: RoundMenuHandle = $RoundClockArt/RoundMenuButton


func install_original_pc_result(panel: Control) -> void:
	# Swap the result slot before either scene enters the tree, so the
	# unavailable Liuli result never binds its own textures and controls.
	assert(not is_inside_tree())
	var preview := get_node("Result")
	var index := preview.get_index()
	remove_child(preview)
	preview.free()
	panel.name = "Result"
	U.fit(panel, self)
	move_child(panel, index)
	original_pc_result = panel


func _ready() -> void:
	S.bind(self)
	while true:
		var seat := get_node_or_null("Seat_%d" % _layout_seats.size()) as Control
		if seat == null:
			break
		_layout_seats.append(seat)
	_sync_role_counts("identity")
	for i in range(_layout_seats.size()):
		_layout_seats[i].pressed.connect(_pick_target.bind(i))
	$MatchMenu.pressed.connect(func() -> void:
		menu_sound_requested.emit("caidan")
		_toggle_popup(_menu))
	$MenuPopup/CloseMenu.pressed.connect(_close_tray_with_sound)
	$DismissMenu.pressed.connect(_close_tray_with_sound)
	_menu.visibility_changed.connect(_sync_tray)
	_sync_tray()
	$MenuPopup/MatchSettings.pressed.connect(func() -> void:
		menu_sound_requested.emit("xuanzhe")
		_close_popups()
		settings_requested.emit())
	$MenuPopup/LeaveMatch.pressed.connect(func() -> void:
		menu_sound_requested.emit("xuanzhe")
		leave_requested.emit())
	$MenuPopup/MatchAuto.pressed.connect(func() -> void:
		menu_sound_requested.emit("xuanzhe")
		_toggle_auto())
	_clock_handle.pressed.connect(_open_round_shortcuts)
	$MatchHistory.pressed.connect(_open_history.bind($MatchHistory))
	$MatchHelp.pressed.connect(_toggle_popup.bind(_help))
	$DeckView.pressed.connect(_open_deck.bind($DeckView))
	$SortHand.pressed.connect(_toggle_sort)
	_skill.pressed.connect(func() -> void: _detail.text = _skill.tooltip_text)
	if original_pc_result != null:
		_result.visibility_changed.connect(_sync_pc_menu_input)
		_result.showcase_sound_requested.connect(menu_sound_requested.emit)
		_result.single_leave_requested.connect(leave_requested.emit)
	_result.get_node("Actions/RestartMatch").pressed.connect(
		func() -> void: restart_requested.emit(int(_view.seed), _view.players[0].hero))
	_result.get_node("Actions/FinishedLeave").pressed.connect(func() -> void: leave_requested.emit())
	_result.get_node("Actions/LastReplayResult").pressed.connect(func() -> void: replay_open_requested.emit())
	var clock := Timer.new()
	add_child(clock)
	clock.timeout.connect(_update_clock)
	clock.start(1.0)
	_auto_timer = Timer.new()
	_auto_timer.one_shot = true
	_auto_timer.wait_time = 0.72
	_auto_timer.timeout.connect(_auto_step)
	add_child(_auto_timer)
	for popup in [_help, _menu, _history_panel, _deck]:
		popup.visibility_changed.connect(_schedule_auto)
	_battle_fx = BattleFx.new()
	_battle_fx.name = "BattleFx"
	U.fit(_battle_fx, self)
	move_child(_battle_fx, $RoundClockArt.get_index())
	Prefs.live().motion_changed.connect(_reset_recent_fade)
	Prefs.live().motion_changed.connect(_refresh_dynamic)
	Prefs.live().dynamic_skin_changed.connect(_on_dynamic_selection)
	if original_pc_result != null:
		_result.z_index = 0
	if original_pc_menu != null:
		_mount_original_pc_menu()
	resized.connect(_reflow)
	prepare_picker("")


func prepare_picker(role: String) -> void:
	var army := Army.MODES.has(military_preview_mode)
	if army:
		_seat_total = mini(Army.seat_count(military_preview_mode), _layout_seats.size())
		for i in _seat_total:
			_layout_seats[i].show()
		_sync_role_counts(military_preview_mode)
	_second_target = -1
	_skip_wuxie = false
	_clock_handle.show_wuxie_skip(false)
	_preview_role = role
	for i in range(_layout_seats.size()):
		_layout_seats[i].show_empty(role if i == 0 else "", i == 0)
	$Goal.text = GOALS.get(role, "请选择角色")
	$HelpPopup/Text.text = GOALS.get(role, "进入对局后会显示身份目标。")
	_set_hand_count(0, 0)
	$DeckView/Remaining.text = str(Army.Prints.ROWS.size() if army else C.DECK.SPECS.size())
	$RoundClock.text = "00:00  第0轮"
	$SkillArea.hide()
	$SortHand.disabled = true
	$MatchHistory.disabled = true
	$DeckView.disabled = true
	$MatchMenu.disabled = true
	_clock_handle.set_available(false)
	U.clear(_hand_tiles())
	U.clear(_recent)
	_recent_keys.clear()
	_sequence = -1
	_reflow()


func _reflow() -> void:
	if size.x < 1.0 or size.y < 1.0:
		return
	var pad := minf(size.x * edge_inset_ratio, size.y * 0.075)
	var gap := maxf(7.0, minf(size.x, size.y) * 0.014)
	var aspect := size.x / size.y
	_arrange_tray()
	var compact := aspect < compact_aspect
	var opening: bool = _view.get("phase") == "opening_hand"
	var type_scale := clampf(1.0 + maxf(0.0, compact_aspect - aspect) * 0.78, 1.0, 1.52)
	for pair in [[$RoleCounts, 15], [$Goal, 16], [_round_clock, 18], [_prompt, 21], [_detail, 18 if opening else 16]]:
		pair[0].add_theme_font_size_override("font_size", roundi(pair[1] * type_scale))
	var scale_hint := clampf(minf(size.y * 0.218 / seat_tile_size.y, size.x / (seat_tile_size.x * 7.0)), 0.69, 1.27)
	var seat := seat_tile_size * scale_hint
	var footer := size.y - maxf(5.0, pad * 0.31)
	var own := Vector2(size.x - pad - gap * 0.7 - seat.x, footer - seat.y)
	var top := gap + pad * 0.28
	var side_top := top + seat.y * 0.79
	var remote_floor := _place_seats(Rect2(own, seat), pad, gap, top, side_top, scale_hint, compact)
	var skill_width := skill_rail_width * scale_hint
	var strip_left := pad + gap * 6.25 if not compact else pad
	var strip_end := own.x - skill_width - gap * 2.0
	var reserve := hand_card_size * scale_hint
	var hand_top := size.y - _hand_height(reserve, gap)
	var skill_top := footer - maxf(64.0, seat.y * 0.58)
	S.rect($SkillArea, Rect2(own.x - skill_width - gap, skill_top, skill_width, seat.y * 0.46))
	$SkillArea/SkillCaption.size.x = skill_width
	var count_left := own.x - skill_width - gap
	var plate_size := Vector2(418, 175) * scale_hint
	S.rect($HandCounterPlate, Rect2(Vector2(count_left - plate_size.x * 0.22, size.y - plate_size.y - 2.0), plate_size))
	S.rect($OwnCardCount, Rect2(count_left, size.y - 31.0 * scale_hint, skill_width + gap, 30.0 * scale_hint))
	S.rect($OwnCardCount/Number, Rect2(Vector2(38, 0) * scale_hint, Vector2(70, 30) * scale_hint))
	for pair in [[$OwnCardCount/Number/Held, 27], [$OwnCardCount/Number/Slash, 22], [$OwnCardCount/Number/Limit, 19]]:
		pair[0].add_theme_font_size_override("font_size", roundi(pair[1] * scale_hint))
	_arrange_hand(Rect2(strip_left, hand_top, maxf(reserve.x, strip_end - strip_left), size.y - hand_top - 2.0), reserve, gap)
	var action_h := maxf(56.0 if opening else 43.0, gap * 4.4)
	var action_bottom := hand_top - gap * 3.95
	var text_w := size.x - pad * 4.0
	var action_y := _arrange_actions(Rect2((size.x - text_w) * 0.5, action_bottom - action_h, text_w, action_h))
	S.rect(_prompt, Rect2(pad, action_y - gap * 3.1, size.x - 2.0 * pad, gap * 2.8))
	var played_h := reserve.y * 0.87
	var played_y := maxf(top + seat.y + gap * 2.0, (remote_floor + action_y - played_h) * 0.5)
	var played_x := size.x * (0.5 if compact else 0.54)
	_arrange_recent(Rect2(played_x - text_w * 0.27, played_y, text_w * 0.54, played_h), reserve * 0.87, gap * 0.28)
	var utility_left := pad - gap * 0.35
	var utility_w := gap * 6.25
	var utility_h := utility_w * 0.84
	var utility_y := hand_top - utility_h * 1.21
	if compact:
		utility_left = pad
		utility_y = hand_top - utility_h - gap
	var history_x := utility_left + (utility_w + gap if compact else 0.0)
	var history_y := utility_y + (0.0 if compact else utility_h + gap * 2.2)
	S.rect($SortHand, Rect2(utility_left, utility_y, utility_w, utility_h))
	S.rect($MatchHistory, Rect2(history_x, history_y, utility_w, utility_h))
	var detail_margin := maxf(pad * 2.0, history_x + utility_w + gap) if compact else pad * 2.0
	S.rect(_detail, Rect2(detail_margin, action_bottom + gap * 0.75, size.x - detail_margin * 2.0, gap * 2.3))
	S.rect(_response_band, _detail.get_rect())
	var log_w := minf(size.x * (0.54 if compact else 0.32), 492.0)
	var log_h := clampf(size.y * 0.36, 190.0, 372.0)
	_arrange_history(Rect2(pad if compact else pad + utility_w + gap, utility_y - log_h - gap, log_w, log_h))
	var clock_size := clampf(gap * 4.6, 44.0, 60.0)
	var clock_at := Vector2(pad + seat.x + gap * 3.0, side_top + seat.y * 0.42)
	if compact:
		# Keep the entry reachable alongside the left margin in tall/compact windows.
		clock_at = Vector2(pad + gap * 0.7, $MatchHelp.get_rect().end.y + gap * 1.5)
		clock_size = maxf(clock_size, 42.0 / _canvas_unit())
	if Army.MODES.has(_view.get("mode_id", military_preview_mode)):
		# The old three-opponent default can sit on the new outer/top column.
		# Change the home only; a saved drag position remains authoritative.
		clock_at = Vector2($MatchHelp.position.x, maxf($MatchHelp.get_rect().end.y, $Goal.get_rect().end.y) + gap)
		var flank := _layout_seats[_seat_total - 1]
		var flank_bounds := Rect2(flank.position, flank.size * flank.scale)
		if Rect2(clock_at, Vector2.ONE * (clock_size + gap)).intersects(flank_bounds):
			clock_at.y = flank_bounds.end.y + gap
	_clock_handle.arrange(clock_at, clock_size, size, _canvas_unit())
	for hand in [$RoundClockArt/MinuteHand, $RoundClockArt/SecondHand]:
		hand.position = Vector2.ONE * clock_size * 0.5
		hand.scale = Vector2.ONE * (clock_size / 47.0)
	$ChatCorner.visible = not compact
	$ChatSlot.visible = not compact
	_layout_shortcut_layer()
	_place_opening_score()


func _place_seats(own: Rect2, pad: float, gap: float, top: float, side_top: float, scale_hint: float, compact: bool) -> float:
	var n := _seat_total
	var seat := own.size
	var remote_floor := side_top + seat.y
	var seat_gap := clampf((size.x - 2.0 * pad) / (n * 10.0), gap * 2.4, gap * 5.0)
	for i in range(n):
		var tile := _layout_seats[_seat_at_layout(i)]
		var at := own.position
		if i > 0:
			if n == 2:
				at = Vector2((size.x - seat.x) * 0.5, gap * 7.2 if compact else top)
				remote_floor = at.y + seat.y
			elif compact:
				var across := maxi(1, mini(n - 1, floori((size.x - 2.0 * pad + seat_gap) / (seat.x + seat_gap))))
				var row := floori(float(i - 1) / across)
				var actual := mini(across, n - 1 - row * across)
				var width := actual * seat.x + (actual - 1) * seat_gap
				at = Vector2((size.x - width) * 0.5 + ((i - 1) % across) * (seat.x + seat_gap), gap * 7.2 + row * (seat.y + gap * 2.0))
				remote_floor = at.y + seat.y
			elif i == 1:
				at = Vector2(size.x - pad - seat.x, side_top)
			elif i == n - 1:
				at = Vector2(pad, side_top)
			else:
				var left := size.x * 0.20
				var span := size.x * 0.60
				at = Vector2(left + span * float(i - 1) / maxi(1, n - 2) - seat.x * 0.5, top)
		S.rect(tile, Rect2(at, seat_tile_size))
		tile.scale = Vector2.ONE * scale_hint
	return remote_floor


func _arrange_hand(bounds: Rect2, reserve: Vector2, gap: float) -> void:
	_hand.card_size = reserve
	_hand.lift = gap * 1.75
	_hand.separation = gap * 0.14
	S.rect(_hand, bounds)
	_arrange_hand_tiles()


func _arrange_recent(bounds: Rect2, card_size: Vector2, gap: float) -> void:
	_recent.card_size = card_size
	_recent.separation = gap
	S.rect(_recent, bounds)
	_recent.arrange()


func _arrange_actions(bounds: Rect2) -> float:
	S.rect(_buttons, bounds)
	return bounds.position.y


func _arrange_tray() -> void:
	if original_pc_menu != null:
		original_pc_menu.arrange()
		return
	# These normalized points describe the hit areas of the original art, not a screen size.
	var corner_width := clampf(minf(size.y * 0.167, size.x * 0.105), 91.0, 128.0)
	var corner := Vector2(corner_width, corner_width * 1080.0 / 1434.0)
	var position_at := Vector2(size.x - corner.x + corner.x * 0.024, 0.0)
	S.rect($MenuPlate, Rect2(position_at, corner))
	var plus := position_at + corner * Vector2(0.375, 0.342)
	var plus_hit := corner * Vector2(0.53, 0.71)
	S.rect($MatchMenu, Rect2(plus - plus_hit * 0.5, plus_hit))
	var tray_width := clampf(minf(size.y * 0.734, size.x * 0.57), 410.0, 576.0)
	var tray := Vector2(tray_width, tray_width * 360.0 / 1560.0)
	S.rect(_menu, Rect2(Vector2(size.x - tray.x + corner.x * 0.022, 0.0), tray))
	var buttons := [$MenuPopup/MatchSettings, $MenuPopup/LeaveMatch, $MenuPopup/UnportedEscape,
		$MenuPopup/UnportedSurrender, $MenuPopup/MatchAuto]
	var centers := [0.171, 0.312, 0.453, 0.591, 0.726]
	var icon := Vector2(tray_width * 0.116, tray_width * 0.116 * 82.0 / 107.0)
	for i in range(buttons.size()):
		var center := tray * Vector2(centers[i], 0.337)
		S.rect(buttons[i], Rect2(center - icon * 0.5, icon))
	var close_hit := tray * Vector2(0.124, 0.59)
	var cross := tray * Vector2(0.874, 0.288)
	S.rect($MenuPopup/CloseMenu, Rect2(cross - close_hit * 0.5, close_hit))


func _sync_tray() -> void:
	if original_pc_menu != null:
		$DismissMenu.hide()
		$MenuPlate.hide()
		$MatchMenu.hide()
		return
	$DismissMenu.visible = _menu.visible
	$MenuPlate.visible = not _menu.visible
	$MatchMenu.visible = not _menu.visible


func _mount_pc_history() -> void:
	_pc_history_blocker = Button.new()
	_pc_history_blocker.name = "DismissPCRecord"
	_pc_history_blocker.flat = true
	_pc_history_blocker.focus_mode = Control.FOCUS_NONE
	_pc_history_blocker.mouse_force_pass_scroll_events = false
	_pc_history_blocker.theme_type_variation = &"Flat"
	_pc_history_blocker.hide()
	U.fit(_pc_history_blocker, self)
	move_child(_pc_history_blocker, _history_panel.get_index())
	_pc_history_blocker.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED
	_pc_history_blocker.pressed.connect(_dismiss_pc_record)
	_history_panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED
	_history_panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	var close_record := S.button("返回", "ClosePCRecord", "button.secondary", Vector2(68, 31), 17)
	_history_panel.add_child(close_record)
	close_record.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	close_record.offset_left = -80
	close_record.offset_right = -12
	close_record.offset_top = 10
	close_record.offset_bottom = 41
	close_record.pressed.connect(_dismiss_pc_record)
	_history.focus_next = _history.get_path_to(close_record)
	_history.focus_previous = _history.focus_next
	close_record.focus_next = close_record.get_path_to(_history)
	close_record.focus_previous = close_record.focus_next
	_history_panel.visibility_changed.connect(_sync_pc_record)


func _mount_original_pc_menu() -> void:
	_sync_tray()
	_mount_pc_history()
	U.fit(original_pc_menu, self)
	original_pc_menu.opened.connect(_pc_menu_opened)
	original_pc_menu.closed.connect(_sync_pc_menu_input)
	original_pc_menu.geometry_changed.connect(_place_pc_deck_button)
	original_pc_menu.picked.connect(_on_pc_menu_action)
	original_pc_menu.sound_requested.connect(func(key: String) -> void: menu_sound_requested.emit(key))
	# Root tree order, not a large Z, also keeps the tray behind the
	# higher-level settings page in the same canvas.
	original_pc_menu.z_index = 0
	if original_pc_result != null:
		move_child(_result, get_child_count() - 1)
	Prefs.live().motion_changed.connect(_apply_pc_menu_motion)
	_apply_pc_menu_motion()


func _place_pc_deck_button() -> void:
	var hit: Rect2 = original_pc_menu.corner_hit_bounds()
	# Use the existing deck slot geometry; only move it if the plus needs room.
	var deck_rect := Rect2(size.x - 171.0, 30.0, 43.0, 52.0)
	deck_rect.position.x = minf(deck_rect.position.x, hit.position.x - deck_rect.size.x - 10.0)
	S.rect($DeckView, deck_rect)


func _apply_pc_menu_motion() -> void:
	original_pc_menu.set_motion(Prefs.live().motion)


func _pc_menu_opened() -> void:
	_sync_pc_menu_input()
	_deck.hide()
	_help.hide()
	_history_panel.hide()
	_clock_handle.cancel_pointer()
	if _round_open():
		_round_shortcuts.hide()


func _pc_modal_open() -> bool:
	return _pc_result_open() or _exit_open or (_pc_history_blocker != null and _pc_history_blocker.visible) \
		or (original_pc_menu != null and original_pc_menu.covers_table)


func _pc_result_open() -> bool:
	return original_pc_result != null and _result.visible


func _sync_pc_menu_input() -> void:
	var blocking := _pc_modal_open()
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if blocking else Control.MOUSE_BEHAVIOR_INHERITED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if blocking or _round_open() else Control.FOCUS_BEHAVIOR_INHERITED
	if original_pc_menu != null:
		var tray_open: bool = original_pc_menu.covers_table and not _pc_result_open()
		original_pc_menu.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED if tray_open else Control.MOUSE_BEHAVIOR_INHERITED
		original_pc_menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED if tray_open else Control.FOCUS_BEHAVIOR_INHERITED
	if original_pc_result != null:
		var result_active := _pc_result_open() and not _exit_open and not _settings_open
		_result.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED if result_active else Control.MOUSE_BEHAVIOR_INHERITED
		_result.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED if result_active else Control.FOCUS_BEHAVIOR_INHERITED
	_schedule_auto()


func _arrange_history(bounds: Rect2) -> void:
	S.rect(_history_panel, bounds)


func _open_history(_opener: Control) -> void:
	_toggle_popup(_history_panel)


func use_original_pc_card_cues() -> bool:
	return false


func _close_tray_with_sound() -> void:
	if _menu.visible:
		menu_sound_requested.emit("label")
		_menu.hide()


func show_battle_events(events: Array[Dictionary], fast: bool) -> void:
	if not _settings_open:
		_battle_fx.present(events, self, fast)


func apply_view(view: Dictionary) -> void:
	var prev: Dictionary = _view.get("decision", {})
	var next: Dictionary = view.get("decision", {})
	var first := _view.is_empty()
	var opening: bool = view.phase == "opening_hand"
	var opening_changed: bool = (_view.get("phase") == "opening_hand") != opening
	if prev.get("request_id", -1) != next.get("request_id", -1):
		_clear_card_selection()
	if first:
		_started_at = Time.get_ticks_msec()
		_duel = view.get("mode_id") in [Duel.ID,Supreme.ID]
		_country = view.get("mode_id") == Country.ID
		_seat_total = mini(view.players.size(), _layout_seats.size())
		for i in range(_layout_seats.size()):
			_layout_seats[i].visible = i < _seat_total
		if _duel:
			$RoleCounts.text = "至尊 1V1 · 三将轮替" if view.mode_id==Supreme.ID else "点将单挑 · 单将"
		elif Army.MODES.has(view.mode_id):
			_sync_role_counts(view.mode_id)
	var seating_changed: bool = _view.get("seating", []) != view.get("seating", [])
	_view = view
	if _skip_wuxie and not _can_skip_wuxie():
		_skip_wuxie = false
		_clock_handle.show_wuxie_skip(false)
	if _round_open():
		_round_shortcuts.set_wuxie_state(_can_skip_wuxie(), _skip_wuxie, _offers_liuli_wuxie())
	if opening_changed:
		if opening:
			_detail.add_theme_constant_override("outline_size", 5)
		else:
			_detail.remove_theme_constant_override("outline_size")
	if first or opening_changed or seating_changed:
		_reflow()
	var own: Dictionary = view.players[0]
	if _country:
		$RoleCounts.text = String(Country.OPTIONS.get(view.get("country_ruleset", Country.CLASSIC), "国战"))
		$Goal.text = "暗置" if String(own.role).is_empty() else "势力：" + Country.camp_label(own.role)
		$HelpPopup/Text.text = "主、副将可以分别明置。\n同势力协力，击败其他势力。"
	else:
		$Goal.text = "击败对手三名登场武将" if view.get("mode_id")==Supreme.ID else "击败对手" if _duel else GOALS.get(own.role, "")
		$HelpPopup/Text.text = "%s\n%s" % [Duel.role_label(own.role) if _duel else C.ROLE_LABEL[own.role], $Goal.text]
	_set_hand_count(int(own.hand_count), maxi(0, int(own.get("hand_limit", own.hp))))
	$DeckView/Remaining.text = str(view.deck_count)
	$SortHand.disabled = false
	$MatchHistory.disabled = false
	$DeckView.disabled = false
	$MatchMenu.disabled = false
	_clock_handle.set_available(view.winner.is_empty())
	$SkillArea.show()
	$MenuPopup/MatchAuto.disabled = bool(view.replay) or not view.winner.is_empty()
	if original_pc_menu != null:
		var can_auto: bool = own.alive and not view.replay and view.winner.is_empty()
		_autoplay = _autoplay and can_auto
		original_pc_menu.bind_capabilities(true, can_auto, _autoplay)
	if not view.winner.is_empty() and _final_time < 0:
		_final_time = Time.get_ticks_msec() - _started_at
	_update_clock()
	_refresh_recent()
	if _history_panel.visible:
		_refresh_history()
	_refresh_interaction()
	_refresh_dynamic()
	if not view.winner.is_empty() and not _result.visible:
		_close_popups()
		_deck.hide()
		if original_pc_result != null:
			var art := {}
			for i in mini(_seat_total, view.players.size()):
				art[int(view.players[i].id)] = _layout_seats[i].settlement_art()
			_result.supply_settlement_art(art)
		_result.present(view)
		if _pc_result_open():
			_restore_pc_focus()
	_sync_hero_minigame(view)
	_schedule_auto()


func refresh_theme() -> void:
	_action_art.clear()
	if _view.is_empty():
		prepare_picker(_preview_role)
	else:
		_refresh_interaction()


func retain_confirm(art: Texture2D) -> void:
	if art != null:
		_action_art["button.confirm"] = art


func _set_hand_count(held: int, limit: int) -> void:
	$OwnCardCount/Number/Held.text = str(held)
	$OwnCardCount/Number/Limit.text = str(limit)


func set_settings_open(open: bool) -> void:
	_settings_open = open
	if open:
		if original_pc_menu != null:
			original_pc_menu.close(false, false)
		_battle_fx.clear()
		_clock_handle.cancel_pointer()
		if _round_open():
			_round_shortcuts.hide()
	_refresh_dynamic()
	_schedule_auto()
	if original_pc_result != null:
		_sync_pc_menu_input()
	if not open:
		_restore_pc_focus()


func _update_clock() -> void:
	if _view.is_empty():
		return
	var t := maxi(0, (_final_time if _final_time >= 0 else Time.get_ticks_msec() - _started_at)) / 1000.0
	var clock := "%02d:%02d" % [floori(t / 60.0), int(t) % 60]
	$RoundClockArt/MinuteHand.rotation = fmod(t, 3600.0) * TAU / 3600.0 + 0.43
	$RoundClockArt/SecondHand.rotation = fmod(t, 60.0) * TAU / 60.0 - 0.43
	_round_clock.text = "%s  第%d轮" % ["录像" if _view.replay else clock, 0 if _view.phase == "opening_hand" else _view.round]


func _round_open() -> bool:
	return _round_shortcuts != null and _round_shortcuts.visible


func _open_round_shortcuts() -> void:
	if _view.is_empty() or _settings_open or _exit_open or not _view.winner.is_empty():
		return
	_close_popups()
	_deck.hide()
	get_viewport().gui_release_focus()
	if _round_shortcuts == null:
		_round_shortcuts = RoundShortcuts.new()
		_round_shortcuts.name = "RoundShortcuts"
		_round_shortcuts.hide()
		add_child(_round_shortcuts)
		set_notify_transform(true)
		_round_shortcuts.picked.connect(_on_shortcut)
		_round_shortcuts.dismiss_requested.connect(_dismiss_round_shortcuts)
		_round_shortcuts.visibility_changed.connect(_sync_round_input)
	_layout_shortcut_layer()
	menu_sound_requested.emit("caidan")
	_round_shortcuts.set_wuxie_state(_can_skip_wuxie(), _skip_wuxie, _offers_liuli_wuxie())
	_round_shortcuts.open(_autoplay, bool(_view.replay))


func _layout_shortcut_layer() -> void:
	if _round_shortcuts == null:
		return
	# The table keeps a logical minimum; menu targets use the actual fitted canvas
	# so a 9:16 view wraps instead of compressing a desktop row into tiny buttons.
	# Include Window stretch when it shrinks the logical UI. Use the same
	# scale for fitting and hit-testing. A 9:20 fit is not 447 physical px.
	var window := get_viewport().get_stretch_transform().get_scale().abs()
	var unit := _canvas_unit() * maxf(0.01, minf(1.0, minf(window.x, window.y)))
	_round_shortcuts.scale = Vector2.ONE / unit
	_round_shortcuts.size = size * unit
	_round_shortcuts.fit_width(size.x * unit)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and _round_open():
		_layout_shortcut_layer()


func _sync_round_input() -> void:
	if _pc_history_blocker != null or original_pc_result != null:
		_sync_pc_menu_input()
	else:
		focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if _round_open() else Control.FOCUS_BEHAVIOR_INHERITED
	_schedule_auto()


func _dismiss_round_shortcuts() -> void:
	if _round_open():
		menu_sound_requested.emit("label")
		_round_shortcuts.hide()


func _on_shortcut(action: String) -> void:
	if action == "wuxie":
		_toggle_wuxie_shortcut()
		return
	menu_sound_requested.emit("xuanzhe")
	# Keep the menu modal beneath restart/leave confirmation so a cancellation returns here.
	if action not in ["restart", "leave"]:
		_round_shortcuts.hide()
	match action:
		"history": _open_history(_clock_handle)
		"auto": _toggle_auto()
		"leave": leave_requested.emit()
		"deck": _open_deck(_clock_handle)
		"options", "sound", "spine", "restart": shortcut_requested.emit(action)


func _toggle_wuxie_shortcut() -> void:
	if not _offers_liuli_wuxie() or not _round_open() or _settings_open or _pc_modal_open() or not _can_skip_wuxie():
		return
	_skip_wuxie = not _skip_wuxie
	_round_shortcuts.set_wuxie_state(true, _skip_wuxie)
	_clock_handle.show_wuxie_skip(_skip_wuxie)
	menu_sound_requested.emit("xuanzhe")
	_round_shortcuts.hide()
	# Like the Liuli shortcut, enabling it in a live prompt takes the
	# ordinary Cancel path immediately. Later prompts use the existing pace.
	if _skip_wuxie and not _autoplay and _try_pass_wuxie():
		return
	_refresh_interaction()
	_schedule_auto()


func _offers_liuli_wuxie() -> bool:
	return true


func _wuxie_pass_id(d: Dictionary) -> String:
	return _counter_pass_id(d) if _skip_wuxie else ""


func _close_popups() -> void:
	if original_pc_menu != null:
		original_pc_menu.close(false, false)
	if _round_open():
		_round_shortcuts.hide()
	for popup in [_help, _menu, _history_panel]:
		popup.hide()


func _toggle_popup(panel: Control) -> void:
	var open := not panel.visible
	_close_popups()
	if open and panel == _menu:
		S.bind(panel)
	panel.visible = open
	if _history_panel.visible and not _view.is_empty():
		_refresh_history()
	_schedule_auto()


func _open_deck(_opener: Control) -> void:
	if not _view.is_empty():
		_close_popups()
		_deck.open()
		_schedule_auto()


func _dismiss_deck() -> void:
	_deck.hide()
	_schedule_auto()


func _toggle_sort() -> void:
	if _view.is_empty():
		return
	_sorted = not _sorted
	var slot := "arena.SortHandActive" if _sorted else "arena.SortHand"
	$SortHand.set_meta("ui_texture", slot)
	$SortHand.texture_normal = S.ui_texture(slot)
	$SortHand.tooltip_text = "取消自动牌序" if _sorted else "按牌序排列手牌"
	_refresh_interaction()


func _toggle_auto() -> void:
	if (_view.is_empty() or _view.replay or not _view.winner.is_empty()
			or (original_pc_menu != null and not _view.players[0].alive)):
		return
	_autoplay = not _autoplay
	$MenuPopup/MatchAuto.modulate = Color(1.2, 1.12, 0.64) if _autoplay else Color.WHITE
	$MenuPopup/MatchAuto.tooltip_text = "取消托管" if _autoplay else "由本机 AI 托管"
	if original_pc_menu != null:
		_clear_card_selection()
		original_pc_menu.bind_capabilities(true, true, _autoplay)
	_menu.hide()
	_refresh_interaction()
	_schedule_auto()


func _unhandled_key_input(event: InputEvent) -> void:
	if not _settings_open and event.is_action_pressed("ui_cancel"):
		if _pc_result_open() and _result.dismiss_showcase():
			get_viewport().set_input_as_handled()
			return
		if original_pc_menu != null and original_pc_menu.covers_table:
			original_pc_menu.dismiss()
		elif _pc_history_blocker != null and _pc_history_blocker.visible:
			_dismiss_pc_record()
		elif _round_open():
			_dismiss_round_shortcuts()
		elif _deck.visible:
			_dismiss_deck()
		elif _menu.visible or _help.visible or _history_panel.visible:
			_close_popups()
		elif not _cancel_selection():
			return
		get_viewport().set_input_as_handled()


func _sync_skill_caption(profile: Dictionary, options: Array) -> void:
	_skill.text = profile.skill_name
	_skill.tooltip_text = NativeSkillText.describe(profile) if profile.has("spell_ids") else String(profile.get("desc", ""))
	var lit := options.any(func(o: Dictionary) -> bool: return String(o.skill) == String(profile.skill))
	var slot := "button.skill_active" if lit else "button.skill"
	var style: Array = _skill.get_meta("chrome_button", [])
	if style.is_empty() or style[0] != slot:
		S.set_button(_skill, slot)
	_skill.visible = true


func _make_skill_variant(label: String, key: String, selected: bool) -> Button:
	var b := S.button(label, "As_" + key,
		"button.skill_active" if selected else "button.skill", Vector2(94, 33), 16)
	S.battle_caption(b, &"BattleSkill")
	return b


func _sync_opening_score(opening: bool) -> void:
	if not opening:
		if _opening_score != null:
			remove_child(_opening_score)
			_opening_score.queue_free()
			_opening_score = null
		return
	if _opening_score == null:
		_opening_score = OPENING_SCORE.instantiate()
		add_child(_opening_score)
		move_child(_opening_score, _prompt.get_index())
	_opening_score.present(_view.hand)
	_place_opening_score()


func _place_opening_score() -> void:
	if _opening_score == null or size.x < 1.0:
		return
	var height := clampf(_hand_card_height() * 0.78, 84.0, 120.0)
	var box := Vector2(height * 394.0 / 438.0, height)
	var gap := height * 0.12
	var free_left := _hand_right_edge() + gap
	var free_right := _hand.get_rect().end.x
	var at := Vector2(size.x * 0.635 - box.x, _hand.get_rect().end.y - box.y - gap * 1.65)
	if free_right - free_left >= box.x:
		at.x = clampf(at.x, free_left, free_right - box.x)
	else:
		at = Vector2((size.x - box.x) * 0.5, maxf(0.0, _prompt.position.y - box.y - gap))
	S.rect(_opening_score, Rect2(at, box))


func _hand_card_height() -> float:
	return float(_hand.card_size.y)


func _hand_right_edge() -> float:
	var last := _hand_tiles().get_child(-1) as Control if _hand_tiles().get_child_count() > 0 else null
	return _hand.position.x + (last.get_rect().end.x if last != null else 0.0)


func _hand_tiles() -> Control:
	return _hand


func _make_hand_tile(card: Dictionary) -> Button:
	var tile := CARD.instantiate() as Button
	_retain_face(tile, String(card.type))
	return tile


func _arrange_hand_tiles() -> void:
	_hand.arrange()


func _retain_face(tile: Control, type: String) -> void:
	if not tile.face_overrides.has(type) and not _face_art.has(type):
		_face_art[type] = preload("res://presentation/liuli/archived_materials.gd").card_face(type)


func _control(label: String, key: String, callback: Callable, primary: bool = false) -> Button:
	var redraw := key == "Action_redraw"
	var slot := "button.redraw" if redraw else ("button.primary" if primary else "button.secondary")
	if redraw and not _action_art.has(slot):
		_action_art[slot] = S.ui_texture(slot)
	var painted: bool = redraw and Prefs.live().ui_theme == "liuli" and _action_art[slot] != null
	var b := S.button("" if painted else label, key, slot, Vector2(168, 56) if redraw else Vector2(140, 42), 21)
	if key == "Action_pass":
		b.icon = S.ui_texture("button.cancel_icon")
		if b.icon != null:
			b.text = ""
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width", 74)
	elif not painted:
		S.battle_caption(b, &"BattleAction")
	if redraw:
		b.tooltip_text = "更换全部起始手牌。手牌分只评价当前牌型，不代表胜率。"
	elif key == "Action_pass" and _view.get("phase") == "opening_hand":
		b.tooltip_text = "取消换牌，保留当前手牌并开始对局"
	_buttons.add_child(b)
	b.pressed.connect(callback)
	return b


func _confirm_button(discard: bool) -> Button:
	var slot := "button.discard" if discard else "button.confirm"
	var caption := "弃牌" if discard else "确定"
	if not _action_art.has(slot):
		_action_art[slot] = S.ui_texture(slot)
	# Liuli already has the word painted into the asset. Only a bare/missing plate needs live text.
	var show_caption: bool = Prefs.live().ui_theme == "decade" or _action_art[slot] == null
	var b := S.button(caption if show_caption else "", "ConfirmAction", slot, Vector2(164, 43), 26)
	if show_caption:
		S.battle_caption(b, &"BattleAction")
	b.tooltip_text = caption
	return b


func _refresh_recent() -> void:
	if _view.events.is_empty():
		return
	var newest := int(_view.events.back().seq)
	if _sequence == newest:
		return
	_sequence = newest
	var events: Array[Dictionary] = []
	for i in range(_view.events.size() - 1, -1, -1):
		var e: Dictionary = _view.events[i]
		if int(e.turn) != int(_view.turn):
			break
		if e.kind in ["use", "respond", "judge"] and e.has("shown"):
			events.push_front(e)
			if events.size() == 5:
				break
	var keys: Array[StringName] = []
	for e in events:
		keys.append(StringName("Played_%d" % int(e.seq)))
	if _recent_keys == keys:
		return
	_recent_keys = keys
	_prune_card_strip(_recent, keys)
	for i in range(events.size()):
		var e := events[i]
		if _recent.has_node(NodePath(keys[i])):
			continue
		var card: Dictionary = e.shown.duplicate()
		if C.CARDS.has(e.get("card", "")):
			card.type = e.card
		var tile := CARD.instantiate()
		_retain_face(tile, String(card.type))
		_recent.add_child(tile)
		tile.setup(card, false, false, false, true)
		tile.name = keys[i]
		var action: String = {"use": "使用", "respond": "打出", "judge": "判定"}.get(e.kind, "")
		var actor := int(e.get("actor", -1))
		var target := int(e.get("target", -1))
		if e.kind == "use" and target >= 0 and target != actor:
			action = "对" + _name(target)
		tile.show_public_action(_name(actor), action)
	_recent.arrange()
	_reset_recent_fade()
	if _recent.get_child_count() > 0 and Prefs.live().motion == "full" and not _view.fast:
		_recent.modulate.a = 0.84
		_recent_tween = create_tween()
		_recent_tween.tween_property(_recent, "modulate:a", 1.0, 0.16)


func _reset_recent_fade() -> void:
	if _recent_tween != null and _recent_tween.is_valid():
		_recent_tween.kill()
	_recent_tween = null
	_recent.modulate.a = 1.0


func _refresh_history() -> void:
	_history.clear()
	_append_public_history()
	_history.scroll_to_line(maxi(0, _history.get_line_count() - 1))
