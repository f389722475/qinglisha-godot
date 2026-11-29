extends Control
## PouQiu(1475) uses the tap-only branch of PC UIMoveCardDlg.
signal submitted(id: String, request: int, revision: int)

const Rules := preload("res://rules/pc_native_cuifu_rules.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const Prefs := preload("res://application/client_preferences.gd")
const MoveArt := preload("res://presentation/original_pc/tricks/move_card_art.gd")
const Header := preload("res://assets/local/original_pc/cuifu_dialog/caiqiu_title.png")
const ConfirmPlate := preload("res://assets/local/original_pc/avatar_cards/game_skill_confirm.png")
const ConfirmWord := preload("res://assets/local/original_pc/avatar_cards/game_skill_label_confirm.png")
const CancelPlate := preload("res://assets/local/original_pc/avatar_cards/game_skill_btn_cancel.png")
const CancelWord := preload("res://assets/local/original_pc/avatar_cards/game_skill_label_cancel.png")
const Clock := preload("res://presentation/original_pc/hud/self_timebar.gd")
const CANVAS := MoveArt.CANVAS
const CONTENT_HEIGHT := MoveArt.CONTENT_HEIGHT
const BAND_HEIGHT := MoveArt.BAND_HEIGHT
const DRAG_THRESHOLD := MoveArt.DRAG_THRESHOLD

var _canvas := Control.new()
var _band := MoveArt.band()
var _title: TextureRect
var _rows := Control.new()
var _confirm: TextureButton
var _cancel: TextureButton
var _hint: Label
var _clock: Clock
var _stamp := Vector2i(-1, -1)
var _pending := false
var _draft: Array[int] = []
var _order: Array[int] = []
var _tiles: Dictionary[int, Tile] = {}
var _cancel_id := ""
var _moving: Tween
var _touched := -1
var _press_at := Vector2.ZERO
var _dragged := false


static func matches(d: Dictionary) -> bool:
	if not Rules.is_caiqiu_pick(d) or not d.get("picked", []).is_empty():
		return false
	return not MaterialEdit.cards(d, "cx_keep").is_empty() and d.options.any(
		func(op: Dictionary) -> bool: return op.action == "cx_done")


func _ready() -> void:
	name = "PCPouQiu1475"
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_canvas.size = CANVAS
	_canvas.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.add_child(_band)
	_title = MoveArt.picture(_canvas, Header)
	_rows.mouse_filter = MOUSE_FILTER_IGNORE
	_canvas.add_child(_rows)
	_confirm = _button("CaiQiuConfirm", ConfirmPlate, ConfirmWord, "确定", _commit.bind(false))
	_cancel = _button("CaiQiuCancel", CancelPlate, CancelWord, "取消", _commit.bind(true))
	_hint = MoveArt.label(_canvas, "你已触发裁裘，可以获得其中任意张牌，并承担负面效果", 24, Color("#e2e1d9"))
	_hint.size = Vector2(CANVAS.x, 40.0)
	_clock = Clock.new()
	_clock.scale.x = 0.8 # UIGameBaseDlg:716 scales the dialog's timebar horizontally.
	_canvas.add_child(_clock)
	resized.connect(_layout)
	hide()


func _button(key: String, plate: Texture2D, word: Texture2D, label: String, action: Callable) -> TextureButton:
	var node := TextureButton.new()
	node.name = key
	node.accessibility_name = label
	node.texture_normal = plate
	node.texture_disabled = plate
	node.size = plate.get_size()
	node.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_canvas.add_child(node)
	var word_node := MoveArt.picture(node, word)
	word_node.position = (node.size - word_node.size) * 0.5
	node.pressed.connect(action)
	return node


func _slots(count: int) -> void:
	var well := MoveArt.well_texture()
	for row in 2:
		var label := MoveArt.picture(_rows, MoveArt.Rail)
		label.position = Vector2(_center(0, row).x - Tile.FACE.x * 0.5 - 30.0, _center(0, row).y) - label.size * 0.5
		var word := MoveArt.label(label, "牌\n堆\n顶" if row == 0 else "获\n得\n牌", 28, Color("#e2e1d9"))
		word.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		for i in count:
			var slot := MoveArt.picture(_rows, well)
			slot.position = _center(i, row) - slot.size * 0.5 - Vector2(0, 3)


func _center(index: int, row: int) -> Vector2:
	# UIMoveCardDlg:104–107,146–179,221–232. x is in the full dialog, y within content.
	return MoveArt.center(index, row, _order.size())


func _layout() -> void:
	var factor := minf(size.x / CANVAS.x, size.y / CANVAS.y)
	_canvas.scale = Vector2.ONE * factor
	_canvas.position = (size - CANVAS * factor) * 0.5
	if _title == null: return
	# Base dialog L495–612: content below 35px tab; controls below content+20.
	var clock_height := Clock.DESIGN.y if _clock.deadline_ms >= 0 else 0.0
	var height := BAND_HEIGHT + clock_height
	var top := (CANVAS.y - height) * 0.5
	_band.position = Vector2(0, top)
	_band.size = Vector2(CANVAS.x, height)
	_title.position = Vector2((CANVAS.x - _title.size.x) * 0.5, top)
	_rows.position = Vector2(0, top + 35)
	var controls := Vector2(CANVAS.x * 0.5, _rows.position.y + CONTENT_HEIGHT + 20.0)
	_confirm.position = controls + Vector2(0, 33) - _confirm.size * 0.5
	_cancel.position = controls + Vector2(200, 33) - _cancel.size * 0.5
	_clock.position = controls + Vector2(-Clock.DESIGN.x * _clock.scale.x * 0.5, 66)
	_hint.position = Vector2(0, controls.y + 66.0 + clock_height)


func show_decision(d: Dictionary, window: Dictionary) -> void:
	if not matches(d):
		_clear()
		hide()
		_clock.bind_window({})
		return
	_clock.bind_window(window)
	show()
	var next := Vector2i(int(d.request_id), int(d.revision))
	if next != _stamp:
		_clear()
		_stamp = next
		var faces: Array[Dictionary] = []
		for op: Dictionary in d.options:
			if op.action == "cx_keep":
				_order.append(int(op.card))
				faces.append(op.shown)
			elif op.action == "cx_done":
				_cancel_id = String(op.id)
		_slots(_order.size())
		for face: Dictionary in faces:
			var id := int(face.id)
			var tile := Tile.new()
			tile.setup(face, true, false)
			tile.name = "CaiQiuCard_%d" % id
			tile.pressed.connect(_toggle.bind(id))
			tile.gui_input.connect(_track_tap.bind(id))
			_rows.add_child(tile)
			_tiles[id] = tile
		_arrange(false)
	_layout()


func _clear() -> void:
	if _moving != null:
		_moving.kill()
		_moving = null
	for n: Node in _rows.get_children():
		_rows.remove_child(n)
		n.queue_free()
	_stamp = Vector2i(-1, -1)
	_cancel_id = ""
	_pending = false
	_touched = -1
	_dragged = false
	_order.clear()
	_draft.clear()
	_tiles.clear()


func _track_tap(event: InputEvent, id: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_touched = id
		_press_at = event.position
		_dragged = false
	elif event is InputEventMouseMotion and _touched == id and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_dragged = _dragged or event.position.distance_to(_press_at) >= DRAG_THRESHOLD


func _toggle(id: int) -> void:
	if _pending or (_touched == id and _dragged): return
	if id in _draft: _draft.erase(id)
	else: _draft.append(id)
	_arrange(Prefs.live().motion == "full")


func _arrange(animated: bool) -> void:
	if _moving != null: _moving.kill()
	_moving = create_tween().set_parallel() if animated else null
	var remaining := _order.filter(func(id: int) -> bool: return id not in _draft)
	for row in 2:
		var line: Array = remaining if row == 0 else _draft
		for i in line.size():
			var tile := _tiles[int(line[i])]
			var at := _center(i, row) - Tile.FACE * 0.5
			if animated:
				# UIMoveCardDlg:959–972 uses 0.3s MoveTo, one pixel left of the well.
				at.x -= 1.0
				_moving.tween_property(tile, ^"position", at, 0.3)
			else:
				tile.set_slot(at, Tile.FACE.x, 1.0)
	_confirm.disabled = _draft.is_empty()
	_confirm.modulate = Color(0.58, 0.58, 0.58) if _confirm.disabled else Color.WHITE


func _commit(cancel: bool) -> void:
	if _pending or not visible or (not cancel and _draft.is_empty()): return
	_pending = true
	var ids := _draft.duplicate()
	ids.reverse() # Native UIMoveCardDlg:666–677 sends 获得牌 right-to-left.
	submitted.emit(_cancel_id if cancel else MaterialEdit.option_id(ids, -1), _stamp.x, _stamp.y)
