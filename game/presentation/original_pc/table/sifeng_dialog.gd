extends Control
## UISiFengDlg: a local drag draft over the actual three physical faces.
signal submitted(id: String, request: int, revision: int)

const Art := preload("res://presentation/original_pc/tricks/move_card_art.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const ButtonArt := preload("res://presentation/original_pc/hand/decision_button.gd")
const Clock := preload("res://presentation/original_pc/hud/self_timebar.gd")
const Assets := preload("res://appearance/local_resources.gd")
const Contract := preload("res://content/pc_sifeng_distribution.gd")
const Prefs := preload("res://application/client_preferences.gd")
const PATH := "original_pc/sifeng_dialog/"
const CONTENT_WIDTH := 1200.0 # UIGameBaseDlg L16 and UISiFengDlg L38: 1000 + 200.
const CONTENT_HEIGHT := 436.0 # 2*182 + 2*10 + 52.
const CONTENT_AT := Vector2(67, 35)
const BAND_HEIGHT := 50.0 + CONTENT_HEIGHT + 66.0 + 40.0 + 40.0
const OWNER_INK := Color8(226, 225, 217)
const EMPTY := Vector2i(-1, -1)

var _canvas := Control.new()
var _band := Art.band()
var _content := Control.new()
var _rows := Control.new()
var _tiles := Control.new()
var _clock := Clock.new()
var _confirm: Button
var _reset_button: TextureButton
var _tip: Label
var _stamp := EMPTY
var _spec: Dictionary = {}
var _clock_window: Dictionary = {}
var _boxes: Array[Rect2] = []
var _lanes: Array[Array] = []
var _cards: Dictionary[int, Tile] = {}
var _drag := -1
var _grab := Vector2.ZERO
var _origin := Vector2.ZERO
var _moved := false
var _sent := false
var _slide: Tween


func _ready() -> void:
	name = "PCSiFeng1642"
	z_index = 33
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_canvas.size = Art.CANVAS
	_canvas.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.add_child(_band)
	_canvas.add_child(_content)
	_content.position = CONTENT_AT
	_content.mouse_filter = MOUSE_FILTER_IGNORE
	_content.add_child(_rows)
	_content.add_child(_tiles)
	_rows.mouse_filter = MOUSE_FILTER_IGNORE
	_tiles.mouse_filter = MOUSE_FILTER_IGNORE
	var title := Art.picture(_canvas, _art("game_skill_tittle_1642"))
	title.name = "SiFengTitle"
	title.position.x = (Art.CANVAS.x - title.size.x) * 0.5
	var controls := Vector2(Art.CANVAS.x * 0.5, CONTENT_AT.y + CONTENT_HEIGHT + 20.0 + 33.0)
	_confirm = ButtonArt.make_dialog_confirm("SiFengConfirm")
	_confirm.size = _confirm.custom_minimum_size
	_confirm.position = controls - _confirm.size * 0.5
	_confirm.pressed.connect(_commit)
	_canvas.add_child(_confirm)
	_reset_button = TextureButton.new()
	_reset_button.name = "SiFengReset"
	_reset_button.accessibility_name = "重新分配"
	_reset_button.texture_normal = _art("jnmb_sf_btn_cxfp")
	_reset_button.size = _reset_button.texture_normal.get_size()
	_reset_button.position = controls - Vector2(220, 0) - _reset_button.size * 0.5
	_reset_button.pressed.connect(_reset)
	_canvas.add_child(_reset_button)
	_clock.name = "SiFengClock"
	_clock.scale.x = 0.8
	_clock.position = controls + Vector2(-Clock.DESIGN.x * 0.4, 33)
	_canvas.add_child(_clock)
	# SiFeng L125/L243 + UIGameBaseDlg L604–606, L817, L830–847:
	# tips have their own 40-px row just beneath the dialogue clock.
	_tip = Art.label(_canvas, "", 24, Color8(221, 187, 78))
	_tip.name = "SiFengDialogTip"
	var font := FontVariation.new()
	font.base_font = Art.FontPC
	font.spacing_glyph = -2
	_tip.add_theme_font_override("font", font)
	_tip.size = Vector2(Art.CANVAS.x, 40)
	resized.connect(_layout)
	hide()
	set_process(false)


func present(d: Dictionary, names: PackedStringArray, clock: Dictionary, uncovered: bool) -> void:
	var spec: Dictionary = d.get("pc_sifeng_distribution", {})
	if spec.is_empty():
		if not _spec.is_empty(): _clear()
		_clock.bind_window({})
		hide()
		set_process(false)
		return
	var next := Vector2i(int(d.request_id), int(d.revision))
	if _stamp != next:
		_clear()
		_stamp = next
		_spec = spec
		_build(names)
		_reset(false)
	if not uncovered and _drag >= 0:
		_release_drag()
		_arrange(false)
	_clock_window = clock
	_tip.text = d.get("hint", "")
	_clock.bind_window(clock if uncovered else {})
	visible = uncovered and not _elapsed()
	set_process(visible and bool(_clock_window.has("deadline_ms")))
	_layout()


func _layout() -> void:
	var factor := minf(size.x / Art.CANVAS.x, size.y / Art.CANVAS.y)
	# Only the band and its content share this origin; the full-screen input
	# receiver intentionally keeps the table blocked until the reply ends.
	var clock_height := Clock.DESIGN.y if _clock.visible else 0.0
	var extent := Vector2(Art.CANVAS.x, BAND_HEIGHT + clock_height)
	_tip.position = Vector2(0, _clock.position.y + clock_height)
	_band.size = extent
	_canvas.scale = Vector2.ONE * factor
	_canvas.position = (size - extent * factor) * 0.5


func _elapsed() -> bool:
	return _clock_window.has("deadline_ms") and Time.get_ticks_msec() >= int(_clock_window.deadline_ms)


func _process(_delta: float) -> void:
	if _elapsed():
		_release_drag()
		_clock.bind_window({})
		hide()
		set_process(false)


func _clear() -> void:
	if _slide != null:
		_slide.kill()
		_slide = null
	for parent: Control in [_rows, _tiles]:
		for item: Node in parent.get_children():
			parent.remove_child(item)
			item.queue_free()
	_cards.clear()
	_boxes.clear()
	_lanes.clear()
	_spec = {}
	_clock_window = {}
	_stamp = EMPTY
	_drag = -1
	_sent = false


func _build(names: PackedStringArray) -> void:
	# UISiFengDlg L44–89: upper well minus 460, lower wells allotted by
	# selected targets (10 px gap, a 60 px name rail, 200..360 px well).
	var top := Rect2(250, 51, CONTENT_WIDTH - 460, Tile.FACE.y)
	_boxes.append(top)
	_well(top, 0)
	_rail("牌\n堆\n顶", Vector2(187, top.get_center().y), "jnmb_sf_tishi1", 0)
	var count: int = _spec.seats.size()
	var width := clampf((CONTENT_WIDTH - 10.0 * (count - 1)) / count - 60.0, 200, 360)
	var left := (CONTENT_WIDTH - (width + 60.0) * count - 10.0 * (count - 1)) * 0.5
	for i in count:
		var x := left + i * (width + 70.0)
		var box := Rect2(x + 60, top.position.y + Art.PITCH.y, width, Tile.FACE.y)
		_boxes.append(box)
		_well(box, i + 1)
		_rail(_vertical(names[i] if i < names.size() else "玩家%d" % (i + 1)),
			Vector2(x, box.get_center().y), "jnmb_sf_di2", i + 1)
		var tip := Art.label(_rows, "拖动牌堆顶的牌\n     进行分配", 24, Color8(142, 134, 116))
		tip.name = "SiFengQueueHint%d" % (i + 1)
		tip.position = box.position
		tip.size = box.size
	for face: Dictionary in _spec.faces:
		var id := int(face.id)
		var tile := Tile.new()
		tile.name = "SiFengCard_%d" % id
		tile.setup(face, true, false)
		_tiles.add_child(tile)
		tile.gui_input.connect(_begin_drag.bind(id))
		_cards[id] = tile


func _well(rect: Rect2, lane: int) -> void:
	var well := NinePatchRect.new()
	well.name = "SiFengLane%d" % lane
	well.texture = _art("jnmb_sf_di1")
	well.mouse_filter = MOUSE_FILTER_IGNORE
	well.position = rect.position
	well.size = rect.size
	# The original Lua call supplies no cap insets; its native engine
	# divides the 260×140 source into thirds by default. Godot uses ints.
	well.patch_margin_left = 87
	well.patch_margin_right = 87
	well.patch_margin_top = 47
	well.patch_margin_bottom = 47
	_rows.add_child(well)


func _rail(value: String, left_center: Vector2, art: String, lane: int) -> void:
	var rail := Art.picture(_rows, _art(art))
	rail.name = "SiFengNameRail%d" % lane
	rail.position = left_center - Vector2(0, rail.size.y * 0.5)
	var face := Art.label(rail, value, 30, OWNER_INK)
	face.name = "SiFengName%d" % lane
	face.add_theme_constant_override("line_spacing", -4)
	face.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _vertical(value: String) -> String:
	var parts := PackedStringArray()
	for glyph: String in value: parts.append(glyph)
	return "\n".join(parts)


func _art(name_at: String) -> Texture2D:
	return Assets.get_local(PATH + name_at + ".png") as Texture2D


func _reset(animate := true) -> void:
	if _sent or _drag >= 0: return
	_lanes.clear()
	_lanes.append(_spec.pool.duplicate())
	for _i in _spec.seats.size(): _lanes.append([])
	_arrange(animate and Prefs.live().motion == "full")


func _begin_drag(event: InputEvent, id: int) -> void:
	if (not visible or _sent or _elapsed() or _drag >= 0 or not event is InputEventMouseButton
			or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed):
		return
	if _slide != null:
		_slide.kill()
		_slide = null
	_drag = id
	_origin = _cards[id].position
	_grab = _tiles.get_global_transform_with_canvas().affine_inverse() * (_cards[id].get_global_transform_with_canvas() * event.position)
	_moved = false
	_cards[id].set_interaction(true, true, false)
	_cards[id].z_index = Contract.CARDS + 1
	_tiles.move_child(_cards[id], -1)


func _input(event: InputEvent) -> void:
	if _drag < 0 or not visible: return
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var delta: Vector2 = (_tiles.get_global_transform_with_canvas().affine_inverse() * event.position) - _grab
		_moved = _moved or maxf(absf(delta.x), absf(delta.y)) >= Art.DRAG_THRESHOLD
		if _moved: _cards[_drag].position = _origin + delta
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var point: Vector2 = _cards[_drag].position + Tile.FACE * 0.5 # SiFeng L279 checks the moved face, not the release pointer.
		if _moved and not _elapsed(): _drop(_drag, point)
		_release_drag()
		_arrange(Prefs.live().motion == "full")
		get_viewport().set_input_as_handled()


func _release_drag() -> void:
	if _cards.has(_drag):
		_cards[_drag].set_interaction(true, false, false)
	_drag = -1


func _drop(id: int, point: Vector2) -> void:
	for lane in _boxes.size():
		if not _boxes[lane].has_point(point):
			continue
		for source: Array in _lanes:
			source.erase(id)
		if lane == 0:
			_lanes[0].append(id)
			_lanes[0].sort_custom(func(a: int, b: int) -> bool: return _spec.pool.find(a) < _spec.pool.find(b))
		else:
			# Native inserts at the first remaining card center to the right.
			var pos := 0
			for i in _lanes[lane].size():
				if point.x < _slot(lane, i, 20).x + Tile.FACE.x * 0.5: break
				pos += 1
			_lanes[lane].insert(pos, id)
		return


func _slot(lane: int, index: int, inset: float) -> Vector2:
	var rect := _boxes[lane]
	var step := minf(Tile.FACE.x, (rect.size.x - Tile.FACE.x - 2 * inset) / maxi(_lanes[lane].size() - 1, 1))
	return rect.position + Vector2(inset + step * index, 0)


func _arrange(animated: bool) -> void:
	if _slide != null: _slide.kill()
	_slide = create_tween().set_parallel() if animated else null
	for lane in _lanes.size():
		for i in _lanes[lane].size():
			var tile := _cards[int(_lanes[lane][i])]
			tile.z_index = i
			_tiles.move_child(tile, -1)
			var at := _slot(lane, i, 5)
			if _slide == null: tile.set_slot(at, Tile.FACE.x, 1.0)
			else: _slide.tween_property(tile, ^"position", at, 0.3)
	_confirm.disabled = _sent or not _lanes[0].is_empty()
	_reset_button.disabled = _sent


func _commit() -> void:
	if not visible or _sent or _drag >= 0 or _elapsed() or _confirm.disabled:
		return
	var id := Contract.option_id(_spec.seats, _lanes.slice(1))
	if Contract.checked_choice(_spec, id).is_empty(): return
	_sent = true
	_confirm.disabled = true
	_reset_button.disabled = true
	submitted.emit(id, _stamp.x, _stamp.y)
