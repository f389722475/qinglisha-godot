extends Control
## UIZhiNangDlg: spell-name candidates are full QiCe faces, not physical cards.
signal submitted(id: String, request: int, revision: int)

const Art := preload("res://presentation/original_pc/table/portrait_art.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Action := preload("res://presentation/original_pc/hand/decision_button.gd")
const Clock := preload("res://presentation/original_pc/hud/self_timebar.gd")
const Hud := preload("res://presentation/original_pc/hud/hud_art.gd")
const Harvest := preload("res://assets/local/original_pc/harvest/harvest_atlas.gd")
const Band := preload("res://assets/local/original_pc/avatar_cards/game_skill_tittle_bg.png")
const CancelPlate := preload("res://assets/local/original_pc/avatar_cards/game_skill_btn_cancel.png")
const CancelWord := preload("res://assets/local/original_pc/avatar_cards/game_skill_label_cancel.png")
const DESIGN := Vector2(1334, 750)
const GAP := 10.0 # SgsConfig DLG_SPACE_X / Y.
const WELL_H := Tile.FACE.y + 2 * GAP
const CONTENT_H := WELL_H + 30.0
const EXTRA_BUTTON_H := 66.0 # createExtraBtn allocates the empty button layer as well.
const HINT_H := 40.0

var _canvas := Control.new()
var _band := NinePatchRect.new()
var _row := Control.new()
var _well := NinePatchRect.new()
var _title: TextureRect
var _cancel: Action
var _hint := Label.new()
var _clock := Clock.new()
var _cards: Array[Tile] = []
var _stamp := Vector2i(-1, -1)
var _cancel_id := ""
var _pending := false


func _ready() -> void:
	name = "PCZhiNangDialog"
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_canvas.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_band.texture = Band
	_band.patch_margin_left = 659
	_band.patch_margin_right = 674
	_band.patch_margin_top = 72
	_band.patch_margin_bottom = 52
	_band.mouse_filter = MOUSE_FILTER_IGNORE
	_canvas.add_child(_band)
	_title = Art.pic(_canvas, null, Vector2.ZERO)
	_row.mouse_filter = MOUSE_FILTER_IGNORE
	_canvas.add_child(_row)
	_well.name = "ZhiNangSourceWell"
	var well_art := AtlasTexture.new()
	well_art.atlas = Harvest.TEXTURE
	well_art.region = Harvest.REGIONS[&"game_skill_cardbg"]
	_well.texture = well_art
	# display.newScale9Sprite's default thirds on the card well (L44).
	var third := well_art.get_size() / 3.0
	_well.patch_margin_left = roundi(third.x)
	_well.patch_margin_right = roundi(third.x)
	_well.patch_margin_top = roundi(third.y)
	_well.patch_margin_bottom = roundi(third.y)
	_well.mouse_filter = MOUSE_FILTER_IGNORE
	_row.add_child(_well)
	_cancel = Action.new()
	_cancel.name = "ZhiNangCancel"
	_cancel.text = "取消"
	_cancel.accessibility_name = _cancel.text
	_cancel.background_texture = CancelPlate
	_cancel.word_texture = CancelWord
	_cancel.word_centered = true
	_cancel.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	Art.mount(_canvas, _cancel, Vector2.ZERO, CancelPlate.get_size())
	_cancel.pressed.connect(func() -> void: _send(_cancel_id))
	_clock.name = "ZhiNangClock"
	_clock.scale.x = 0.8 # UIGameBaseDlg L704–717 (default UITimeBar art).
	_canvas.add_child(_clock)
	_clock.visibility_changed.connect(_clock_changed)
	_hint.name = "ZhiNangHint"
	_hint.mouse_filter = MOUSE_FILTER_IGNORE
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var font := FontVariation.new()
	font.base_font = Hud.FONT
	font.spacing_glyph = -2
	_hint.add_theme_font_override("font", font)
	_hint.add_theme_font_size_override("font_size", 24)
	_hint.add_theme_color_override("font_color", Color8(221, 187, 78))
	_hint.hide()
	_canvas.add_child(_hint)
	resized.connect(_layout)
	hide()


func present(title: Texture2D, options: Array[Dictionary], cancel_id: String, stamp: Vector2i,
		hint: String = "", clock: Dictionary = {}) -> void:
	if stamp != _stamp:
		_clear()
		_stamp = stamp
		_cancel_id = cancel_id
		_title.texture = title
		_title.size = title.get_size()
		_cancel.visible = not cancel_id.is_empty()
		for option: Dictionary in options:
			var spell := int(option.get("spell", -1))
			var sub_type := int(option.get("sub_type", -1))
			var receipt := String(option.get("id", ""))
			var card := Tile.new()
			if receipt.is_empty() or not card.setup_qice_trick_name(spell, sub_type):
				card.free()
				continue
			card.name = "ZhiNangCard_%d_%d" % [spell, sub_type]
			_well.add_child(card)
			card.pressed.connect(_send.bind(receipt))
			_cards.append(card)
	if _pending:
		return
	_hint.text = hint
	_hint.visible = not hint.is_empty()
	_clock.bind_window(clock)
	if _expired():
		hide()
		return
	show()
	_layout()


func _layout() -> void:
	if _title == null: return
	var factor := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	_canvas.scale = Vector2.ONE * factor
	_canvas.position = (size - DESIGN * factor) * 0.5
	var button_h := EXTRA_BUTTON_H if _cancel.visible else 0.0
	var clock_h := Clock.DESIGN.y if _clock.visible else 0.0
	var height := 50.0 + CONTENT_H + button_h + clock_h + (HINT_H if _hint.visible else 0.0) + 40.0
	var y := (DESIGN.y - height) * 0.5
	var cx := DESIGN.x * 0.5
	var width := _cards.size() * (Tile.FACE.x + GAP) + GAP
	_band.position = Vector2(0, y)
	_band.size = Vector2(DESIGN.x, height)
	_title.position = Vector2(cx - _title.size.x * 0.5, y)
	_row.position = Vector2(cx - width * 0.5, y + 35.0)
	_well.position = Vector2(0, CONTENT_H - 80.0 - WELL_H * 0.5)
	_well.size = Vector2(width, WELL_H)
	for i in _cards.size():
		# UIZhiNangDlg L50–56: the cards are children of cardsBg and
		# have equal insets on all sides, not content-layer coordinates.
		_cards[i].set_slot(Vector2(GAP + i * (Tile.FACE.x + GAP), GAP), Tile.FACE.x, 1.0)
	# Center of extra Cancel at (display.width/2, -btnLayerHeight + 10),
	# measured from the bottom edge of contentbg (UIZhiNangDlg:63–69).
	_cancel.position = Vector2(cx, y + 35.0 + CONTENT_H + EXTRA_BUTTON_H - 10.0) - _cancel.size * 0.5
	# UIGameBaseDlg L588/L605: TOP_CENTER below the content and button layer.
	var clock_top := y + 35.0 + CONTENT_H + 20.0 + button_h
	_clock.position = Vector2(cx - Clock.DESIGN.x * 0.4, clock_top)
	_hint.position = Vector2(0.0, clock_top + clock_h)
	_hint.size = Vector2(DESIGN.x, HINT_H)


func _expired() -> bool:
	return _clock.deadline_ms >= 0 and _clock.duration_ms > 0 and Time.get_ticks_msec() >= _clock.deadline_ms


func _clock_changed() -> void:
	if visible and _expired():
		hide() # Presentation only; MatchSession chooses the expired option.


func _clear() -> void:
	for card: Tile in _cards:
		_well.remove_child(card)
		card.queue_free()
	_cards.clear()
	_pending = false


func dismiss() -> void:
	_stamp = Vector2i(-1, -1)
	_cancel_id = ""
	_clear()
	_clock.bind_window({})
	_hint.hide()
	hide()


func cancel() -> bool:
	if _cancel_id.is_empty() or _pending or not is_visible_in_tree():
		return false
	_send(_cancel_id)
	return true


func _send(id: String) -> void:
	if id.is_empty() or _pending or not is_visible_in_tree() or _expired(): return
	_pending = true
	hide() # PC closes the card chooser BEFORE dispatching the accepted card or cancel.
	submitted.emit(id, _stamp.x, _stamp.y)
