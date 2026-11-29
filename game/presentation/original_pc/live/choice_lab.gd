extends Control
## A separate identity table for the original PC presentation samples.
## MatchSession owns decisions, AI, event sequencing and the replay file.

signal sha_presented(sequence: int, actor: int)

const C := preload("res://content/identity_catalog.gd")
const U := preload("res://presentation/ui_kit.gd")
const Selection := preload("res://presentation/original_pc/live/local_selection.gd")
const IdentitySeats := preload("res://presentation/original_pc/live/identity_seat_layout.gd")
const Session := preload("res://application/match_session.gd")
const Prefs := preload("res://application/client_preferences.gd")
const CornerButton := preload("res://presentation/original_pc/corner_button.gd")
const PlayerPanel := preload("res://presentation/original_pc/player_panel.gd")
const PlayerScene := preload("res://presentation/original_pc/player_panel.tscn")
const Sha := preload("res://presentation/original_pc/sha/sha_effect.gd")
const ShaScene := preload("res://presentation/original_pc/sha/sha_effect.tscn")
const Card := preload("res://presentation/liuli/card.gd")
const CardScene := preload("res://presentation/liuli/card.tscn")
const SourceRow := preload("res://presentation/original_pc/hand/hand_row.gd")
const SourceAction := preload("res://presentation/original_pc/hand/decision_button.gd")
const PLAYER_IMAGE_CENTER := Vector2(96.5, 141.5)
const SEAT_OUTER_HEIGHT := 310.0 # Includes two lines of seat caption below the supplied panel.
const MIN_EDGE := 18.0
const TILE_SIZE := Vector2(90, 124)
const PORTRAITS := {
	"guanyu": preload("res://assets/local/original_pc/player/portrait_2.png"),
	"zhangfei": preload("res://assets/local/original_pc/player/portrait_3.png"),
	"zhaoyun": preload("res://assets/local/original_pc/live/zhaoyun.png"),
	"huangyueying": preload("res://assets/local/original_pc/live/huangyueying.png"),
	"ganning": preload("res://assets/local/original_pc/live/ganning.png"),
	"caocao": preload("res://assets/local/original_pc/live/caocao.png"),
}
const FACTIONS := {"魏": "wei", "蜀": "shu", "吴": "wu"}
const WINNERS := {"lord": "主忠方获胜", "fan": "反贼方获胜", "nei": "内奸获胜", "draw": "平局"}

@export var auto_start := true
@export var seed_value := 94
@export_enum("guanyu", "caocao", "zhangfei", "zhaoyun", "ganning", "huangyueying") var hero: String = "guanyu"
@export var use_source_seats := false
@export var use_source_hand := false

@onready var session: Session = $Session
@onready var _surface: Control = $Surface
@onready var _table: Control = $Surface/Table
@onready var _actors: Control = $Surface/Table/Actors
@onready var _effects: Node2D = $Surface/Table/Effects
@onready var _corner: CornerButton = $Surface/Corner as CornerButton
@onready var _shade: ColorRect = $Surface/Shade
@onready var _menu: PanelContainer = $Surface/Shade/MenuPanel
@onready var _header: VBoxContainer = $Surface/Table/Header
@onready var _decision_ui: VBoxContainer = $Surface/Table/Decision
@onready var _hand_panel: PanelContainer = $Surface/Table/HandPanel
@onready var _notice: Label = %Notice
@onready var _prompt: Label = %Prompt
@onready var _actions: HBoxContainer = %Actions
@onready var _variants: HBoxContainer = %Variants
@onready var _hand: Control = %Hand

var _view: Dictionary = {}
var _selection := Selection.new()
var _seat_views: Array[Control] = []
var _panels: Array[PlayerPanel] = []
var _target_buttons: Array[Button] = []
var _seat_status: Array[Label] = []
var _sha: Array[Sha] = []
var _tiles: Dictionary = {}
var _equipment_ids: Dictionary = {}
var _epoch := 0
var _new_scope := false
var _last_event := 0
var _corner_ready_at := 0
var _confirm: Button
var _cancel: Button
var _replay_toggle: Button
var _replay_step: Button
var _variant_buttons: Dictionary = {}
var _source_row: SourceRow


func _ready() -> void:
	if use_source_hand:
		# SelfPlayView only shows its dedicated self background in challenge
		# mode. Keep the host's spacing without the temporary dark plate.
		var hand_inset := StyleBoxEmpty.new()
		var previous := _hand_panel.get_theme_stylebox(&"panel")
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			hand_inset.set_content_margin(side, previous.get_margin(side))
		_hand_panel.add_theme_stylebox_override(&"panel", hand_inset)
		var scroll := %HandScroll as ScrollContainer
		scroll.remove_child(_hand)
		_hand.queue_free()
		_source_row = SourceRow.new()
		_source_row.name = "Hand"
		scroll.add_child(_source_row)
		_hand = _source_row
		_source_row.owner = self
		_source_row.unique_name_in_owner = true
		var prefs := Prefs.live()
		if prefs != null:
			prefs.motion_changed.connect(_update_hand_motion.bind(prefs))
			_update_hand_motion(prefs)
		_decision_ui.minimum_size_changed.connect(_place_source_decision)
	session.replay_path = "user://original-pc-hand-lab-last-v1.json" if use_source_hand else "user://original-pc-lab-last-v1.json"
	session.changed.connect(_on_view)
	session.presentation_events.connect(_on_events)
	session.storage_error.connect(_show_message)
	_corner.pressed.connect(_toggle_corner)
	%Resume.pressed.connect(_set_menu.bind(false))
	%Restart.pressed.connect(_start_live)
	%Replay.pressed.connect(_start_replay)
	%Leave.pressed.connect(_leave)
	_menu.minimum_size_changed.connect(_arrange_menu)
	for seat in range(4):
		_add_seat(seat)
	resized.connect(_arrange)
	_arrange()
	if auto_start:
		_start_live()
	else:
		_leave()


func _add_seat(seat: int) -> void:
	var frame := Control.new()
	frame.name = "Seat%d" % seat
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_actors.add_child(frame)
	_seat_views.append(frame)

	var avatar := PlayerScene.instantiate() as PlayerPanel
	avatar.name = "PortraitPanel"
	frame.add_child(avatar)
	_panels.append(avatar)

	var hit := Button.new()
	hit.name = "Target"
	hit.z_index = 110
	hit.disabled = true
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.add_theme_stylebox_override("normal", U.box(Color.TRANSPARENT, Color("#b8d9a0"), 9, 0, 2))
	hit.add_theme_stylebox_override("hover", U.box(Color("#e0ecc219"), Color("#f1df9d"), 9, 0, 3))
	hit.add_theme_stylebox_override("pressed", U.box(Color("#ead28422"), Color("#f6d474"), 9, 0, 3))
	hit.position = Vector2(6, 22)
	hit.size = Vector2(180, 240)
	hit.toggle_mode = true
	hit.toggled.connect(func(_pressed: bool) -> void: _pick_target(seat))
	frame.add_child(hit)
	hit.hide()
	_target_buttons.append(hit)

	var caption := U.label("", 19)
	caption.name = "Caption"
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.position = Vector2(0, 262)
	caption.size.x = PlayerPanel.DESIGN_SIZE.x
	frame.add_child(caption)
	_seat_status.append(caption)

	var fx := ShaScene.instantiate() as Sha
	fx.name = "Sha%d" % seat
	_effects.add_child(fx)
	fx.stop_and_hide()
	_sha.append(fx)


func _arrange() -> void:
	# Available width is consumed by elastic seat gaps and the scrollable hand.
	# Only proportions and component bounds are in logical UI units.
	if size.x < 1.0 or size.y < 1.0:
		return
	var unit := minf(size.x / 900.0, size.y / 720.0)
	_surface.scale = Vector2.ONE * unit
	var bounds := size / unit
	_surface.size = bounds
	var margin := clampf(bounds.x * 0.023, MIN_EDGE, 42.0)
	var board_left := maxf(margin, (bounds.x - 1320.0) * 0.26)
	var board_width := bounds.x - 2.0 * board_left
	var scale_seat := minf(0.80, bounds.y * 0.29 / PlayerPanel.DESIGN_SIZE.y)
	var pw := PlayerPanel.DESIGN_SIZE.x * scale_seat
	var panel_height := SEAT_OUTER_HEIGHT * scale_seat
	var top := maxf(94.0, bounds.y * 0.135)
	var gap := (board_width - 3.0 * pw) / 2.0
	var source_centers := PackedVector2Array()
	if use_source_seats:
		source_centers = IdentitySeats.fit_remote(Rect2(Vector2.ZERO, bounds),
			Vector2(PlayerPanel.DESIGN_SIZE.x, SEAT_OUTER_HEIGHT), PLAYER_IMAGE_CENTER, scale_seat,
			MIN_EDGE, _corner.size.y + 8.0)
	for seat in range(1, 4):
		var frame := _seat_views[seat]
		frame.scale = Vector2.ONE * scale_seat
		if use_source_seats:
			# MatchSession's four-player identity projection is dense and viewer 0.
			frame.position = source_centers[seat - 1] - PLAYER_IMAGE_CENTER * scale_seat
		else:
			frame.position = Vector2(board_left + (seat - 1) * (pw + gap), top + (0.0 if seat == 2 else 15.0))
	var base_y := bounds.y - MIN_EDGE
	var hand_height := SourceRow.PANEL_HEIGHT if use_source_hand else TILE_SIZE.y + 62.0
	var hand_edge := board_left + board_width - pw - 20.0
	_seat_views[0].scale = Vector2.ONE * scale_seat
	_seat_views[0].position = Vector2(board_left + board_width - pw, base_y - panel_height)
	_header.position = Vector2(margin, 19.0)
	_hand_panel.position = Vector2(board_left, base_y - hand_height)
	_hand_panel.size = Vector2(hand_edge - board_left, hand_height)
	if _source_row != null:
		_source_row.reflow()
	# The centered lane may shrink before it encroaches on the local seat.
	var lane_width := minf(670.0, 2.0 * (hand_edge - bounds.x * 0.5))
	var lane_x := (bounds.x - lane_width) * 0.5
	_notice.position = Vector2(lane_x, maxf(top + panel_height + 15.0, _hand_panel.position.y - 145.0))
	_notice.size = Vector2(lane_width, 32)
	_decision_ui.position = Vector2(lane_x, _hand_panel.position.y - 107.0)
	_decision_ui.size.x = lane_width
	if _source_row != null:
		_place_source_decision()
	for seat in range(_sha.size()):
		_place_sha(seat)
	_arrange_menu()


func _place_source_decision() -> void:
	var height := _decision_ui.get_combined_minimum_size().y
	_decision_ui.size.y = height
	_decision_ui.position.y = _hand_panel.position.y - height - 10.0
	_notice.position.y = _decision_ui.position.y - _notice.size.y - 6.0


func _update_hand_motion(prefs: Node) -> void:
	_source_row.lift_seconds = {"full": 0.15, "reduced": 0.08, "off": 0.0}.get(prefs.motion, 0.15)
	_source_row.reflow()


func _arrange_menu() -> void:
	var panel_size := _menu.get_combined_minimum_size()
	_menu.size = panel_size
	_menu.position = (_surface.size - panel_size) * 0.5


func _start_live() -> void:
	_new_scope = true
	if not session.start_live(seed_value, hero):
		_show_message("此武将或种子不能创建身份局。")
	else:
		_set_menu(false)
	_new_scope = false


func _start_replay() -> void:
	# Validation is synchronous and read-only. Keep the existing table on failure.
	_new_scope = true
	var error := session.start_last_replay()
	_new_scope = false
	if error.is_empty():
		_set_menu(false)
		if is_instance_valid(_replay_step):
			_replay_step.grab_focus()
	else:
		_show_message(error)


func _leave() -> void:
	_set_menu(false)
	session.stop()
	_reset_projection()
	%Status.text = "原版 PC · 实局验证"
	_prompt.text = "本地身份验证 · 不连接官服"
	_action("开始试玩", "Start", _start_live, true)
	_action("观看录像", "OpenReplay", _start_replay).disabled = not session.has_replay()


func _reset_projection() -> void:
	_epoch += 1
	_view = {}
	_selection = Selection.new()
	_last_event = 0
	_set_notice("")
	for fx: Sha in _sha:
		fx.stop_and_hide()
	for frame: Control in _seat_views:
		frame.hide()
	U.clear(_hand)
	_tiles.clear()
	_equipment_ids.clear()
	if _source_row != null:
		_source_row.reflow()
		(%HandScroll as ScrollContainer).scroll_horizontal = 0
	%HandCount.text = "手牌"
	_hand_panel.hide()
	_rebuild_actions()


func _set_menu(open: bool) -> void:
	if _shade.visible == open:
		return
	_corner.set_menu_open(open)
	_shade.visible = open
	_table.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if open else Control.MOUSE_BEHAVIOR_INHERITED
	_table.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if open else Control.FOCUS_BEHAVIOR_INHERITED
	if open:
		%MenuMessage.text = ""
		%Replay.disabled = not session.has_replay()
		%Leave.disabled = _view.is_empty()
		%Resume.grab_focus()
	else:
		_corner.grab_focus()


func _toggle_corner() -> void:
	var now := Time.get_ticks_msec()
	if now >= _corner_ready_at:
		_corner_ready_at = now + roundi(1000.0 * CornerButton.MENU_ROTATE_SECONDS)
		_set_menu(not _shade.visible)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel") or event.is_echo():
		return
	if _shade.visible:
		_set_menu(false)
	elif _selection.material >= 0:
		_cancel_selection()
	else:
		return
	get_viewport().set_input_as_handled()


func _on_view(view: Dictionary) -> void:
	if _new_scope:
		_reset_projection()
	var last_context := _context()
	var old_replay := bool(_view.get("replay", false))
	_view = view
	_selection.apply(view.decision)
	%Status.text = "%s  ·  第 %d 轮  ·  %s  ·  牌堆 %d" % [
		"录像" if view.replay else "本地身份", view.round, C.phase_caption(view.phase), view.deck_count]
	_hand_panel.show()
	for player: Dictionary in view.players:
		var seat := int(player.id)
		var profile: Dictionary = C.HEROES[player.hero]
		var equipment: PackedStringArray = []
		for slot in ["weapon", "armor"]:
			if not player[slot].is_empty():
				equipment.append(C.card_name(player[slot].type))
		var info := "你" if seat == 0 else ""
		if player.alive:
			if seat == int(view.active):
				info = "你的回合" if seat == 0 else "当前回合"
			if not equipment.is_empty():
				info += ("\n" if not info.is_empty() else "") + "／".join(equipment)
		else:
			info = ("你 · " if seat == 0 else "") + "已阵亡"
		_seat_status[seat].text = info
		_seat_status[seat].modulate = U.GOLD if seat == int(view.active) and player.alive else U.INK
		var valid := _panels[seat].apply_public_state(player, profile.name, FACTIONS[profile.faction], PORTRAITS[player.hero])
		_seat_views[seat].visible = valid
		_target_buttons[seat].tooltip_text = "选择目标：" + String(profile.name)
	_sync_hand()
	if last_context != _context() or old_replay != bool(view.replay):
		_rebuild_actions()
	_refresh_selection()


func _context() -> Vector3i:
	var d: Dictionary = _selection.decision
	return Vector3i(_epoch, int(d.get("request_id", -1)), int(d.get("revision", -1)))


func _sync_hand() -> void:
	var hand_cards: Array = _view.hand.duplicate()
	_equipment_ids.clear()
	for slot in ["weapon", "armor"]:
		var equipped: Dictionary = _view.players[0][slot]
		if not equipped.is_empty() and _selection.can_pick(int(equipped.id)):
			hand_cards.append(equipped)
			_equipment_ids[int(equipped.id)] = true
	%HandCount.text = "手牌 · %d" % _view.hand.size()
	var surviving := {}
	for i in range(hand_cards.size()):
		var card: Dictionary = hand_cards[i]
		var id := int(card.id)
		surviving[id] = true
		if not _tiles.has(id):
			var tile: Button
			if _source_row != null:
				tile = SourceRow.Tile.new()
			else:
				tile = CardScene.instantiate() as Card
				tile.custom_minimum_size = TILE_SIZE
			_hand.add_child(tile)
			tile.setup(card, _selection.can_pick(id), false, _equipment_ids.has(id), false, bool(_view.replay))
			tile.pressed.connect(_pick_card.bind(id, _epoch))
			_tiles[id] = tile
		var existing: Button = _tiles[id]
		if existing.get_index() != i:
			_hand.move_child(existing, i)
	for id: int in _tiles.keys():
		if not surviving.has(id):
			var tile: Button = _tiles[id]
			_hand.remove_child(tile)
			tile.queue_free()
			_tiles.erase(id)


func _rebuild_actions() -> void:
	U.clear(_actions)
	U.clear(_variants)
	_variant_buttons.clear()
	_confirm = null
	_cancel = null
	_replay_toggle = null
	_replay_step = null
	if _view.is_empty():
		return
	if _view.replay:
		_replay_toggle = _action("播放", "ReplayToggle", session.toggle_playback, true)
		_replay_step = _action("下一步", "ReplayStep", session.step_playback)
		return
	var context := _context()
	if _selection.options().any(func(op: Dictionary) -> bool: return int(op.card) >= 0):
		_confirm = _action("确定", "Confirm", func() -> void: _submit(context, _selection.confirm_option()), true)
		_cancel = _action("撤销选择", "ClearSelection", _cancel_selection_for.bind(context))
	for op: Dictionary in _selection.options():
		if int(op.card) < 0:
			_action(_action_title(op), String(op.action).capitalize().replace(" ", ""), _submit.bind(context, String(op.id)))


func _action(caption: String, key: String, handler: Callable, primary := false) -> Button:
	var live_source := _source_row != null and not _view.is_empty() and not bool(_view.replay)
	var b: Button = SourceAction.new() if live_source else Button.new()
	b.name = key
	b.text = caption
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(0, 37)
	if primary:
		b.theme_type_variation = &"CommitButton"
	if live_source:
		var word := StringName({
			"Confirm": "game_btn_txt_confirm", "ClearSelection": "game_btn_txt_cancel",
			"End": "game_btn_txt_over", "Redraw": "game_btn_txt_change",
		}.get(key, ""))
		(b as SourceAction).set_art(primary or key == "Redraw", word)
	_actions.add_child(b)
	b.pressed.connect(handler)
	return b


func _pick_card(id: int, epoch: int) -> void:
	if epoch != _epoch or _shade.visible:
		return
	_selection.pick_material(id)
	_refresh_selection()


func _pick_variant(key: String, context: Vector3i) -> void:
	if context != _context() or _shade.visible:
		return
	_selection.pick_variant(key)
	_refresh_selection()


func _pick_target(seat: int) -> void:
	if not _shade.visible:
		_selection.pick_target(seat)
		_refresh_selection()


func _cancel_selection() -> void:
	var card_node: Button = _tiles.get(_selection.material)
	_selection.clear_selection()
	_refresh_selection()
	if is_instance_valid(card_node) and not card_node.disabled:
		card_node.grab_focus()


func _cancel_selection_for(context: Vector3i) -> void:
	if context == _context() and not _shade.visible:
		_cancel_selection()


func _refresh_selection() -> void:
	for i in range(_target_buttons.size()):
		var b := _target_buttons[i]
		var eligible := _selection.can_target(i)
		b.disabled = not eligible
		b.visible = eligible
		b.set_pressed_no_signal(eligible and i == _selection.target)
	if _view.is_empty():
		return
	for id: int in _tiles:
		var tile: Button = _tiles[id]
		tile.set_interaction(_selection.can_pick(id), id == _selection.material, _equipment_ids.has(id), bool(_view.replay))
	if _source_row != null:
		_source_row.reflow()
	var variants := _selection.variants()
	if variants.size() <= 1:
		variants.clear()
	if _variant_buttons.keys() != variants.keys():
		U.clear(_variants)
		_variant_buttons.clear()
		for key: String in variants:
			var op: Dictionary = variants[key]
			var b := Button.new()
			b.name = "As%d" % _variants.get_child_count()
			b.text = C.card_name(op.effective)
			if not String(op.skill).is_empty():
				b.text = _skill_name(op.skill) + " · " + b.text
			b.custom_minimum_size.y = 31
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			_variants.add_child(b)
			b.pressed.connect(_pick_variant.bind(key, _context()))
			_variant_buttons[key] = b
	for key: String in _variant_buttons:
		_variant_buttons[key].theme_type_variation = &"CommitButton" if key == _selection.variant else &""
	_variants.visible = _variants.get_child_count() > 0
	_prompt.text = _prompt_text()
	if is_instance_valid(_confirm):
		_confirm.disabled = _selection.confirm_option().is_empty()
		_confirm.text = {"discard": "确认弃牌", "dodge": "打出闪", "play": "确认出牌"}.get(_selection.decision.kind, "确定")
		if _confirm is SourceAction:
			(_confirm as SourceAction).set_art(true,
				&"game_btn_txt_discard" if _selection.decision.kind == "discard" else &"game_btn_txt_confirm")
		_cancel.disabled = _selection.material < 0
	if is_instance_valid(_replay_step):
		var finished: bool = int(_view.replay_index) >= int(_view.replay_size)
		_replay_step.disabled = finished
		_replay_toggle.disabled = finished
		_replay_toggle.text = "暂停" if _view.playing else "播放"
	if _source_row != null:
		_place_source_decision()


func _submit(context: Vector3i, option: String) -> bool:
	if context != _context() or context.y < 0 or _shade.visible or option.is_empty():
		return false
	return session.local_choice(context.y, context.z, option)


func _prompt_text() -> String:
	if _view.replay:
		var end := " · " + String(WINNERS.get(_view.winner, "")) if not _view.winner.is_empty() else ""
		return "录像回放  %d / %d%s" % [_view.replay_index, _view.replay_size, end]
	if not _view.winner.is_empty():
		return String(WINNERS[_view.winner])
	var d := _selection.decision
	if d.is_empty():
		return _seat_name(int(_view.waiting_for)) + "思考中…"
	match d.kind:
		"play":
			if _selection.needs_target():
				return "请选择高亮目标" if _selection.target < 0 else "对 %s 使用【%s】" % [
					_seat_name(_selection.target), C.card_name(_selection.variants()[_selection.variant].effective)]
			return "请出牌"
		"dodge": return "%s 对你使用【杀】，请出【闪】" % _seat_name(d.source)
		"discard": return "请选择要弃置的手牌"
		"duel": return "决斗：请打出【杀】"
		"rescue": return "%s 濒死，是否用【桃】救援？" % _seat_name(d.target)
		"counter": return "是否用【无懈可击】%s【%s】？" % ["恢复" if d.negated else "抵消", C.card_name(d.effect)]
		"dismantle": return "请选择 %s 的一张牌弃置" % _seat_name(d.target)
		"jianxiong", "jizhi": return "是否发动【%s】？" % _skill_name(d.kind)
	return "请选择"


func _action_title(op: Dictionary) -> String:
	match op.action:
		"end": return "结束出牌"
		"redraw": return "换牌"
		"pass": return "不发动" if _selection.decision.kind in ["jianxiong", "jizhi"] else "不响应"
		"invoke": return "发动" + _skill_name(_selection.decision.kind)
		"armor": return "发动八卦阵"
		"hidden": return "弃置暗手牌"
		"remove_weapon", "remove_armor": return "弃置" + C.card_name(op.effective)
	return String(op.action)


func _seat_name(seat: int) -> String:
	return C.hero_name(_view.players[seat].hero) if seat >= 0 and seat < _view.players.size() else "系统"


func _skill_name(skill: String) -> String:
	for id: String in C.HERO_ORDER:
		if C.HEROES[id].skill == skill:
			return String(C.HEROES[id].skill_name)
	return skill


func _place_sha(seat: int) -> void:
	var frame := _seat_views[seat]
	var at := frame.position + PLAYER_IMAGE_CENTER * frame.scale
	# The surface's transform scales both the panel and FX; use its logical extent.
	_sha[seat].place_at(at, _surface.size)


func _on_events(events: Array[Dictionary], _published_view: Dictionary) -> void:
	for event: Dictionary in events:
		var seq := int(event.seq)
		if seq <= _last_event:
			continue
		_last_event = seq
		var actor := int(event.get("actor", -1))
		match event.kind:
			"use":
				var target := int(event.target)
				var who := _seat_name(actor) if target == actor else "%s 对 %s" % [_seat_name(actor), _seat_name(target)]
				_set_notice("%s 使用【%s】" % [who, C.card_name(event.card)])
				if event.card == "sha" and actor >= 0 and actor < _sha.size():
					_place_sha(actor)
					_sha[actor].play_once()
					sha_presented.emit(seq, actor)
			"respond":
				_set_notice("%s 打出【%s】" % [_seat_name(actor), C.card_name(event.card)])
			"damage":
				var shown := "【%s】命中 · " % C.card_name(event.card) if event.card == "sha" else ""
				_set_notice("%s%s 受到 %d 点伤害" % [shown, _seat_name(int(event.target)), event.amount])
			"heal":
				_set_notice("%s 回复 %d 点体力" % [_seat_name(int(event.target)), event.amount])


func _set_notice(message: String) -> void:
	_notice.text = message
	_notice.visible = not message.is_empty()


func _show_message(message: String) -> void:
	if _shade.visible:
		%MenuMessage.text = message
	else:
		_set_notice(message)
