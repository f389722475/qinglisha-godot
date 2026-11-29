extends Control
## UIQiaoBianDlg: compare two public rows. Illegal slots remain visible
## but only an existing option from the current frame can be confirmed.

signal chosen(option: String, request: int, revision: int)

const Art := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Action := preload("res://presentation/original_pc/hand/decision_button.gd")
const Equip := preload("res://content/identity_military_deck.gd")
const WELL := preload("res://assets/local/original_pc/response/card-well.png")
const RAIL := preload("res://assets/local/original_pc/response/vertical-label.png")
const SLOT_LABELS := ["武器", "防具", "−1马", "+1马", "宝物"]
const LEFT := 112.0
const CAPTION := 34.0
const STEP := 126.0
const CARD_H := 157.0
const ROW_H := CARD_H + 12.0
const BUTTON_H := 47.0
const WELL_W := CARD_H * Tile.FACE.x / Tile.FACE.y
const SOURCE_HEIGHT := CAPTION + ROW_H * 2.0 + BUTTON_H + 8.0

var _heading: Label
var _plates: Array[TextureRect] = []
var _names: Array[Label] = []
var _rows: Array = []
var _confirm: Action
var _cancel: Action
var _pass := ""
var _request := -1
var _revision := -1
var _selected := ""
var _slots := 0


func _ready() -> void:
	z_index = 3
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	_heading = _label("MoveCaption", "巧变 · 选择一张场上的牌移至对侧")
	for i: int in 2:
		_plates.append(_image(RAIL))
		_names.append(_label("FieldOwner%d" % i, ""))
	_confirm = Action.new()
	_confirm.set_art(true, &"game_btn_txt_confirm")
	_confirm.name = "MoveFieldConfirm"
	_confirm.text = "确定"
	_confirm.pressed.connect(func() -> void:
		if visible and not _selected.is_empty():
			chosen.emit(_selected, _request, _revision))
	add_child(_confirm)
	_cancel = Action.new()
	_cancel.name = "MoveFieldCancel"
	_cancel.text = "取消"
	_cancel.set_art(false, &"game_btn_txt_cancel")
	_cancel.pressed.connect(func() -> void:
		if visible and not _pass.is_empty():
			chosen.emit(_pass, _request, _revision))
	add_child(_cancel)
	clear()


func _image(texture: Texture2D) -> TextureRect:
	var node := TextureRect.new()
	node.texture = texture
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(node)
	return node


func _label(key: String, text: String) -> Label:
	var label := Art.overlay_caption(text, 23, Color("#f4e7c8"))
	label.add_theme_color_override(&"font_outline_color", Color("#33291e"))
	label.add_theme_constant_override(&"outline_size", 2)
	label.name = key
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(label)
	return label


func clear() -> void:
	for row: Array in _rows:
		for item: Dictionary in row:
			for node: Control in item.nodes:
				remove_child(node)
				node.queue_free()
	_rows.clear()
	_request = -1
	_revision = -1
	_selected = ""
	_pass = ""
	_confirm.disabled = true
	hide()


func present(decision: Dictionary, players: Array, identify: Callable, enabled: bool) -> void:
	_heading.text = ("谋断" if decision.get("effect") == "mouduan" else "巧变") + " · 选择一张场上的牌移至对侧"
	var request := int(decision.request_id)
	var revision := int(decision.revision)
	if _request != request or _revision != revision:
		clear()
		_request = request
		_revision = revision
		_slots = 0
		var routes := {}
		for op: Dictionary in decision.options:
			if op.action == "wei_move_field":
				routes[int(op.card)] = op
			elif op.action == "pass":
				_pass = op.id
		for i: int in 2:
			var seat := int(decision.field_seats[i])
			var p: Dictionary = players[seat]
			_names[i].text = String(identify.call(seat))
			var row: Array[Dictionary] = []
			for j: int in Equip.SLOTS.size():
				row.append(_slot(SLOT_LABELS[j], p[Equip.SLOTS[j]], routes, identify))
			for pending: Dictionary in p.judgment:
				row.append(_slot("判定区", pending.card, routes, identify))
			if p.judgment.is_empty():
				row.append(_slot("判定区", {}, routes, identify))
			_slots = maxi(_slots, row.size())
			_rows.append(row)
	visible = enabled


func _slot(label: String, face: Dictionary, routes: Dictionary, identify: Callable) -> Dictionary:
	var well := _image(WELL)
	var nodes: Array[Control] = [well]
	var entry := {"well": well, "nodes": nodes, "route": ""}
	if face.is_empty():
		var placeholder := _label("EmptySlot", label)
		nodes.append(placeholder)
		entry.caption = placeholder
		return entry
	var route: Dictionary = routes.get(int(face.id), {})
	var tile := Tile.new()
	tile.setup(face, not route.is_empty(), false)
	tile.name = "MoveCard_%d" % int(face.id)
	add_child(tile)
	nodes.append(tile)
	entry.tile = tile
	if not route.is_empty():
		entry.route = route.id
		tile.accessibility_description = "%s → %s" % [label, identify.call(int(route.target))]
		tile.pressed.connect(_select.bind(route.id))
	else:
		tile.tooltip_text = "%s · 对侧相应位置已占用" % tile.accessibility_name
	return entry


func _select(option: String) -> void:
	_selected = "" if option == _selected else option
	_confirm.disabled = _selected.is_empty()
	for row: Array in _rows:
		for item: Dictionary in row:
			if item.has("tile") and not String(item.route).is_empty():
				item.tile.set_interaction(true, item.route == _selected, false)


func arrange(lane: Rect2) -> void:
	if not visible or _rows.is_empty():
		return
	var wide := LEFT + STEP * _slots + 12.0
	var u := maxf(0.0, minf(1.1, minf(lane.size.x / wide, lane.size.y / SOURCE_HEIGHT)))
	size = Vector2(wide, SOURCE_HEIGHT) * u
	position = lane.get_center() - size * 0.5
	_place_label(_heading, Rect2(Vector2.ZERO, Vector2(wide, CAPTION)), u, 29.0)
	for i: int in 2:
		var y := CAPTION + 6.0 + ROW_H * i
		var name_box := Rect2(Vector2(0.0, y), Vector2(LEFT - 14.0, CARD_H))
		_place(_plates[i], name_box, u)
		_place_label(_names[i], name_box, u, 24.0)
		for j: int in _rows[i].size():
			var item: Dictionary = _rows[i][j]
			var box := Rect2(Vector2(LEFT + STEP * j, y), Vector2(WELL_W, CARD_H))
			_place(item.well, box.grow(3.0), u)
			if item.has("tile"):
				item.tile.set_slot(box.position * u, box.size.x * u, CARD_H * u / Tile.FACE.y)
			else:
				_place_label(item.caption, box, u, 22.0)
	# Override the standalone button's art minimum inside this fitted panel.
	var button_at := CAPTION + ROW_H * 2.0
	_confirm.custom_minimum_size = Vector2.ZERO
	_cancel.custom_minimum_size = Vector2.ZERO
	_place(_confirm, Rect2(Vector2(wide * 0.5 - 145.0, button_at), Vector2(136.0, BUTTON_H)), u)
	_place(_cancel, Rect2(Vector2(wide * 0.5 + 9.0, button_at), Vector2(136.0, BUTTON_H)), u)


func _place(c: Control, rect: Rect2, u: float) -> void:
	c.position = rect.position * u
	c.size = rect.size * u


func _place_label(c: Label, rect: Rect2, u: float, points: float) -> void:
	c.add_theme_font_size_override(&"font_size", maxi(1, roundi(points * u)))
	_place(c, rect, u)
