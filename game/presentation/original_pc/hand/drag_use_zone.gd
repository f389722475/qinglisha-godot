extends Node2D
## DragCardLightView:32–77,114–142; UIDragCardLayer:612–653,701–711.
## Owns no input/choices. The real hand tile stays mounted while its print is
## lifted into this input-transparent world layer outside the hand clip.

const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const ART := "res://assets/local/original_pc/spine36/drag_pointer/"
const DESIGN := Vector2(1334, 750)
const EXTENT := Vector2(861, 245)
const COCOS_Y := 36.0
const DRAG_SCALE := 1.2
const PRINT_NODE_EXTENT := Vector2(10, 10) # PlayCardUI:153, after initUI.

var _idle: NinePatchRect
var _hot: NinePatchRect
var _source: Tile
var _face: Tile
var _grow: Tween
var _unit := 1.0
var _pointer := Vector2.ZERO
var drop_area := Rect2()
var in_area := false


func _ready() -> void:
	_idle = _panel("DropAreaIdle", "dc_rect_area.png")
	_hot = _panel("DropAreaLit", "dc_rect_area_light.png")
	hide()


func _panel(label: String, file: String) -> NinePatchRect:
	var node := NinePatchRect.new()
	node.name = label
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.texture = load(ART + file) as Texture2D if ResourceLoader.exists(ART + file) else null
	if node.texture != null:
		var third := Vector2i(node.texture.get_size() / 3.0)
		node.patch_margin_left = third.x
		node.patch_margin_right = third.x
		node.patch_margin_top = third.y
		node.patch_margin_bottom = third.y
	add_child(node)
	return node


func available() -> bool:
	return _idle.texture != null and _hot.texture != null


func stage(board: Vector2, logical_unit: float) -> void:
	_unit = maxf(logical_unit, 0.01)
	var extent := EXTENT * (board / DESIGN).min(Vector2.ONE)
	drop_area = Rect2(board * 0.5 + Vector2(0, COCOS_Y * _unit) - extent * 0.5, extent)
	for patch: NinePatchRect in [_idle, _hot]:
		patch.position = drop_area.position
		patch.scale = Vector2.ONE * _unit
		patch.size = extent / _unit


func lift(tile: Tile, print_card: Dictionary, animate: bool) -> void:
	_source = tile
	_source.set_drag_detached(true)
	_face = Tile.new()
	_face.name = "DetachedHandPrint"
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.focus_mode = Control.FOCUS_NONE
	_face.setup(print_card, false, false, false, true)
	_face.match_hand_style = _source.match_hand_style
	add_child(_face)
	_face.set_slot(Vector2.ZERO, Tile.FACE.x * _unit, _unit)
	_face.scale = Vector2.ONE * (_source._unit / _unit)
	if animate:
		_grow = create_tween()
		_grow.tween_method(_resize_face, _face.scale.x, DRAG_SCALE, 0.15)
	else:
		_face.scale = Vector2.ONE * DRAG_SCALE
	show()


func _resize_face(value: float) -> void:
	_face.scale = Vector2.ONE * value
	_face.position = painted_rect(_pointer).position


func painted_rect(pointer: Vector2) -> Rect2:
	var extent := Tile.FACE * _unit * (_face.scale if is_instance_valid(_face) else Vector2.ONE * DRAG_SCALE)
	# PlayCardUI:1555 sets the Cocos node at the pointer. Its lower-left
	# anchor grows upward in Cocos, so translate to a Godot top-left.
	return Rect2(pointer - Vector2(0, extent.y), extent)


func accepts(pointer: Vector2) -> bool:
	# UIDragCardLayer:708 uses the node's getContentSize, not the 136x182
	# child image nor its temporary 1.2x draw scale.
	var extent := PRINT_NODE_EXTENT * _unit
	return drop_area.intersects(Rect2(pointer - Vector2(0, extent.y), extent))


func follow(pointer: Vector2) -> void:
	_pointer = pointer
	in_area = accepts(pointer)
	_hot.visible = in_area
	_idle.visible = not in_area
	if is_instance_valid(_face):
		_face.position = painted_rect(pointer).position


func clear() -> void:
	if _grow != null and _grow.is_valid():
		_grow.kill()
	_grow = null
	if is_instance_valid(_source):
		_source.set_drag_detached(false)
	_source = null
	if is_instance_valid(_face):
		_face.hide()
		_face.queue_free()
	_face = null
	in_area = false
	hide()
