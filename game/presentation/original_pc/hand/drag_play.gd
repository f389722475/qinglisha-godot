extends Node2D
## PC UIDragCardLayer.lua:74–90, 172–173, 302–328, 342–515.
## A local pointer preview. Only the table can turn a release into a command.

const Prefs := preload("res://application/client_preferences.gd")
const Spine := preload("res://appearance/pc_spine36.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const UseZone := preload("res://presentation/original_pc/hand/drag_use_zone.gd")
const ART := "res://assets/local/original_pc/spine36/drag_pointer/"
const THRESHOLD := 50.0
const TAIL_SIZE := Vector2(40.0, 60.0)

var card := -1
var stamp := Vector2i(-1, -1)
var anchor := Vector2.ZERO
var press_at := Vector2.ZERO
var end_at := Vector2.ZERO
var dragging := false
var hovered_seat := -1
var unit := 1.0
var _tail: Texture2D
var _static_head: AtlasTexture
var _head: Spine
var source_tile: Tile
var use_zone: UseZone
var use_print: Dictionary = {}


func _ready() -> void:
	hide()
	set_process(false)
	Prefs.live().battle_drag_line_changed.connect(_position_art)
	_tail = load(ART + "weiba_00.png") as Texture2D if ResourceLoader.exists(ART + "weiba_00.png") else null
	if ResourceLoader.exists(ART + "SSZBB_tuoweijiantou.png"):
		_static_head = AtlasTexture.new()
		_static_head.atlas = load(ART + "SSZBB_tuoweijiantou.png") as Texture2D
		_static_head.region = Rect2(2, 381, 78, 86) # atlas: jian_00, unrotated.


func arm(id: int, token: Vector2i, source: Tile, pointer: Vector2, scale_unit: float,
		print_card: Dictionary = {}, board := Vector2.ZERO) -> bool:
	if print_card.is_empty():
		if _tail == null or _static_head == null:
			return false
	else:
		if use_zone == null:
			use_zone = UseZone.new()
			use_zone.name = "NativeDropArea"
			add_child(use_zone)
		if not use_zone.available():
			return false
		use_zone.stage(board, scale_unit)
	use_print = print_card
	card = id
	stamp = token
	source_tile = source
	_sync_anchor()
	press_at = pointer
	end_at = pointer
	unit = maxf(0.01, scale_unit)
	return true


func move_to_zone(pointer: Vector2, animate: bool) -> void:
	if not dragging:
		dragging = true
		use_zone.lift(source_tile, use_print, animate)
		show()
	use_zone.follow(pointer)


func _sync_anchor() -> bool:
	if not is_instance_valid(source_tile):
		return false
	var at := get_global_transform_with_canvas().affine_inverse() * source_tile.drag_face_center()
	if at == anchor:
		return false
	anchor = at
	return true


func crosses_threshold(pointer: Vector2) -> bool:
	var delta := (pointer - press_at).abs()
	return maxf(delta.x, delta.y) > THRESHOLD * unit


func _tip(at: Vector2) -> Vector2:
	return anchor + anchor.direction_to(at) * maxf(anchor.distance_to(at), TAIL_SIZE.y * unit)


func target_rect(at: Vector2) -> Rect2:
	# UIDragCardLayer.lua:655–700: intersect the seat touch region with a
	# 40×40 rect at the Spine node's world position. Cocos' Y points up.
	_sync_anchor()
	var edge := 40.0 * unit
	return get_global_transform_with_canvas() * Rect2(_tip(at) - Vector2(0.0, edge), Vector2(edge, edge))


func move_to(pointer: Vector2, target: int) -> void:
	if card < 0 or (not dragging and not crosses_threshold(pointer)):
		return
	if not dragging:
		dragging = true
		if _head == null:
			_head = Spine.new()
			_head.name = "NativePointerHead"
			add_child(_head)
			if not _head.open(ART + "SSZBB_tuoweijiantou", "play", {}):
				_head.queue_free()
				_head = null
		show()
		set_process(true)
	hovered_seat = target
	end_at = pointer
	_sync_anchor()
	_position_art()


func _position_art() -> void:
	if _head != null:
		var direction := anchor.direction_to(end_at)
		_head.visible = Prefs.live().drag_line
		_head.position = _tip(end_at)
		_head.rotation = direction.angle() + PI * 0.5
		_head.scale = Vector2.ONE * unit
	queue_redraw()


func reset() -> void:
	if not use_print.is_empty():
		use_zone.clear()
	use_print = {}
	card = -1
	source_tile = null
	dragging = false
	hovered_seat = -1
	stamp = Vector2i(-1, -1)
	set_process(false)
	hide()


func _process(delta: float) -> void:
	if _sync_anchor():
		_position_art()
	if _head != null and _head.visible:
		_head.advance(delta)


func _draw() -> void:
	if not dragging or not use_print.is_empty() or not Prefs.live().drag_line:
		return
	var direction := anchor.direction_to(end_at)
	var distance := maxf(anchor.distance_to(end_at) / unit, TAIL_SIZE.y)
	draw_set_transform(anchor, direction.angle() + PI * 0.5, Vector2.ONE * unit)
	# Cocos Scale9Sprite has default thirds. Fixed caps keep the tail
	# from smearing when dragged the length of the table.
	var width := float(_tail.get_width())
	var third := _tail.get_height() / 3.0
	var cap := minf(distance / 3.0, third)
	var top := -distance
	draw_texture_rect_region(_tail, Rect2(-20, top, 40, cap), Rect2(0, 0, width, third))
	draw_texture_rect_region(_tail, Rect2(-20, top + cap, 40, distance - cap * 2), Rect2(0, third, width, third))
	draw_texture_rect_region(_tail, Rect2(-20, -cap, 40, cap), Rect2(0, 2 * third, width, third))
	if _head == null:
		draw_texture_rect(_static_head, Rect2(-39, -distance - 45, 78, 86), false)
