extends Control
## Owner-only UIMoveCardDlg, with a two-row draft and one explicit receipt.
signal submitted(id: String, request: int, revision: int)

const Art := preload("res://presentation/original_pc/tricks/move_card_art.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Btn := preload("res://presentation/original_pc/hand/decision_button.gd")
const Clock := preload("res://presentation/original_pc/hud/self_timebar.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Assets := preload("res://appearance/local_resources.gd")
const Contract := preload("res://content/pc_deck_order.gd")

var _canvas := Control.new()
var _band := Art.band()
var _title := TextureRect.new()
var _rows := Control.new()
var _clock := Clock.new()
var _confirm: Button
var _hint: Label
var _stamp := Vector2i(-1, -1)
var _spec: Dictionary = {}
var _cards: Dictionary[int, Tile] = {}
var _lines: Array[Array] = [[], []]
var _drag := -1
var _drag_start := Vector2.ZERO
var _drag_origin := Vector2.ZERO
var _dragged := false
var _sent := false
var _tween: Tween


func _ready() -> void:
	name = "PCDeckOrder"
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_canvas.size = Art.CANVAS
	_canvas.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.add_child(_band)
	_title.mouse_filter = MOUSE_FILTER_IGNORE
	_canvas.add_child(_title)
	_rows.mouse_filter = MOUSE_FILTER_IGNORE
	_canvas.add_child(_rows)
	_confirm = Btn.make_dialog_confirm("DeckOrderConfirm")
	_confirm.pressed.connect(_commit)
	_canvas.add_child(_confirm)
	_hint = Art.label(_canvas, "", 24, Color("#e2e1d9"))
	_hint.size = Vector2(Art.CANVAS.x, 40)
	_clock.scale.x = 0.8
	_canvas.add_child(_clock)
	resized.connect(_layout)
	hide()


func present(decision: Dictionary, clock: Dictionary) -> void:
	var spec: Dictionary = decision.get("pc_deck_order", {})
	if spec.is_empty():
		if not _spec.is_empty(): _clear()
		_clock.bind_window({})
		hide()
		return
	_clock.bind_window(clock)
	var revision := Vector2i(int(decision.request_id), int(decision.revision))
	if _stamp != revision:
		_clear()
		_spec = spec
		_stamp = revision
		_title.texture = Assets.get_local("original_pc/move_card_titles/game_skill_tittle_%d.png" % int(spec.spell)) as Texture2D
		if _title.texture != null: _title.size = _title.texture.get_size()
		_hint.text = ""
		# UIMoveCardDlg:254–266. Other stages use a supplied dlgTips.
		if int(spec.spell) == Contract.GUANXING:
			_hint.text = "将这些牌任意置于牌堆顶或牌堆底（左侧靠上，右侧靠下）"
		elif int(spec.spell) == Contract.JIE_GUANXING and not spec.end_phase:
			_hint.text = "全放牌堆底结束阶段可再来一次"
		elif int(spec.spell) == Contract.YUHUA:
			_hint.text = "你已触发羽化，观看并任意操作牌堆顶的%d张牌" % spec.faces.size() # YuHua1623:52–53.
		_build_rows()
		_arrange(false)
	show()
	_layout()


func _xun() -> bool:
	return int(_spec.get("spell", 0)) == Contract.XUNXUN


func _clear() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_cards.clear()
	_lines = [[], []]
	_spec = {}
	_drag = -1
	_dragged = false
	_sent = false
	_stamp = Vector2i(-1, -1)


func _build_rows() -> void:
	var count: int = _spec.faces.size()
	var well := Art.well_texture()
	var labels := ["牌\n堆\n底", "牌\n堆\n顶"] if _xun() else ["牌\n堆\n顶", "牌\n堆\n底"]
	for row in 2:
		var center := Art.center(0, row, count)
		var rail := Art.picture(_rows, Art.Rail)
		rail.position = center - Vector2(Tile.FACE.x * 0.5 + 30.0, 0) - rail.size * 0.5
		var text := Art.label(rail, labels[row], 28, Color("#e2e1d9"))
		text.name = "DeckRowName%d" % row
		text.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		for i in _capacity(row):
			var slot := Art.picture(_rows, well)
			slot.name = "DeckWell_%d_%d" % [row, i]
			slot.position = Art.center(i, row, count) - slot.size * 0.5 - Vector2(0, 3)
	for face: Dictionary in _spec.faces:
		var id := int(face.id)
		var tile := Tile.new()
		tile.setup(face, true, false)
		tile.name = "DeckOrderCard_%d" % id
		tile.gui_input.connect(_begin_drag.bind(id))
		_rows.add_child(tile)
		_cards[id] = tile
		_lines[0].append(id)


func _capacity(row: int) -> int:
	return 2 if _xun() and row == 1 else _spec.faces.size()


func _layout() -> void:
	var scale_fit := minf(size.x / Art.CANVAS.x, size.y / Art.CANVAS.y)
	_canvas.scale = Vector2.ONE * scale_fit
	_canvas.position = (size - Art.CANVAS * scale_fit) * 0.5
	var clock_h := Clock.DESIGN.y if _clock.deadline_ms >= 0 else 0.0
	var height := Art.BAND_HEIGHT + clock_h
	var top := (Art.CANVAS.y - height) * 0.5
	_band.position = Vector2(0, top)
	_band.size = Vector2(Art.CANVAS.x, height)
	_title.position = Vector2((Art.CANVAS.x - _title.size.x) * 0.5, top)
	_rows.position = Vector2(0, top + 35)
	var controls := Vector2(Art.CANVAS.x * 0.5, _rows.position.y + Art.CONTENT_HEIGHT + 20.0)
	var extent: Vector2 = _confirm.custom_minimum_size
	_confirm.position = controls + Vector2(0, 33) - extent * 0.5
	_clock.position = controls + Vector2(-Clock.DESIGN.x * _clock.scale.x * 0.5, 66)
	_hint.position = Vector2(0, controls.y + 66.0 + clock_h)


func _begin_drag(event: InputEvent, id: int) -> void:
	if _sent or not visible or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	if _tween != null:
		_tween.kill()
		_tween = null
	_drag = id
	_dragged = false
	_drag_origin = _cards[id].position
	_drag_start = _rows.get_global_transform_with_canvas().affine_inverse() * (_cards[id].get_global_transform_with_canvas() * event.position)
	_cards[id].z_index = 10


func _input(event: InputEvent) -> void:
	if _drag < 0 or not visible:
		return
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var local: Vector2 = _rows.get_global_transform_with_canvas().affine_inverse() * event.position
		var delta := local - _drag_start
		_dragged = _dragged or maxf(absf(delta.x), absf(delta.y)) >= Art.DRAG_THRESHOLD
		if _dragged:
			_cards[_drag].position = _drag_origin + delta
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var local: Vector2 = _rows.get_global_transform_with_canvas().affine_inverse() * event.position
		var id := _drag
		var old := 0 if id in _lines[0] else 1
		var candidate := _drop_slot(_drag_origin + (local - _drag_start) + Tile.FACE * 0.5)
		if _dragged and candidate.x >= 0:
			_move(id, old, candidate.x, candidate.y, _xun())
		elif not _dragged:
			# UISelCardDlg counterpart UIMoveCardDlg:913–946:
			# a tap appends at the far end of the opposite visual row.
			_move(id, old, 1 - old, _lines[1 - old].size())
		_drag = -1
		_arrange(Prefs.live().motion == "full")


func _drop_slot(point: Vector2) -> Vector2i:
	var row := roundi((point.y - Art.ROW_FIRST) / Art.PITCH.y)
	if row not in [0, 1]:
		return Vector2i(-1, -1)
	var first := Art.center(0, row, _spec.faces.size())
	var col := roundi((point.x - first.x) / Art.PITCH.x)
	var center := Art.center(col, row, _spec.faces.size())
	if col < 0 or col >= _capacity(row) or not Rect2(center - Tile.FACE * 0.5, Tile.FACE).has_point(point):
		return Vector2i(-1, -1)
	return Vector2i(row, col)


func _move(id: int, from: int, to: int, index: int, can_swap := false) -> void:
	# XunXun permits a drag-swap onto an occupied well even when its
	# two-card row is full. A tap into a full row has no destination.
	if can_swap and index < _lines[to].size():
		var at: int = _lines[from].find(id)
		_lines[from][at] = _lines[to][index]
		_lines[to][index] = id
		return
	if from != to and _lines[to].size() >= _capacity(to):
		return
	_lines[from].erase(id)
	_lines[to].insert(clampi(index, 0, _lines[to].size()), id)


func _arrange(animated: bool) -> void:
	if _tween != null: _tween.kill()
	_tween = create_tween().set_parallel() if animated else null
	for row in 2:
		for i in _lines[row].size():
			var tile := _cards[int(_lines[row][i])]
			tile.z_index = 0
			var at := Art.center(i, row, _spec.faces.size()) - Tile.FACE * 0.5
			if _tween != null:
				_tween.tween_property(tile, ^"position", at, 0.3)
			else:
				tile.set_slot(at, Tile.FACE.x, 1.0)
	_confirm.disabled = _sent or (_xun() and _lines[1].size() != 2)


func _commit() -> void:
	if not visible or _sent or _confirm.disabled or _drag >= 0:
		return
	_sent = true
	_confirm.disabled = true
	var top := 1 if _xun() else 0
	submitted.emit(Contract.option_id(_lines[top], _lines[1 - top], _spec.spell), _stamp.x, _stamp.y)
