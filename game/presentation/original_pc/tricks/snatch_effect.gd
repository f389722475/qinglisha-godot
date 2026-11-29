extends Node2D
## GameAnimLogic.lua:504–563: throw the source rope, reveal the sheep, pull it back.
## The animation clock belongs only to presentation; a choice never waits for it.

const ROOT := "res://assets/local/original_pc/snatch/"
const MASK := preload(ROOT + "rope.png")
const SHEEP := preload(ROOT + "sheep.tscn")
const SPEED := 1000.0
const INSET := 50.0
const MIN_LENGTH := 10.0

var _rope: Sprite2D
var _sheep: Node2D
var _phase := 0
var _shown_length := MIN_LENGTH
var _length := MIN_LENGTH
var _unit := 1.0
var _tail := -1
var _origin := Vector2.ZERO
var _target := Vector2.ZERO
var _angle := 0.0


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR
	_rope = Sprite2D.new()
	_rope.name = "ThrowRope"
	_rope.centered = false
	_rope.texture = MASK
	_rope.region_enabled = true
	_rope.region_filter_clip_enabled = true
	add_child(_rope)
	_sheep = SHEEP.instantiate()
	add_child(_sheep)
	_sheep.playback_finished.connect(_reveal_finished)
	stop()


func offer(event: Dictionary, origin: Vector2, target: Vector2, unit: float) -> void:
	if int(event.seq) <= _tail or origin == target or unit <= 0.0:
		return
	_tail = int(event.seq)
	stop()
	_origin = origin
	_target = target
	_unit = unit
	_length = maxf(MIN_LENGTH, origin.distance_to(target) / unit - INSET)
	_angle = (target - origin).angle() + PI * 0.5
	_shown_length = MIN_LENGTH
	_rope.rotation = _angle
	_rope.scale = Vector2.ONE * _unit
	_sheep.rotation = _angle
	_sheep.scale = Vector2.ONE * _unit
	_phase = 1
	_place_rope()
	show()
	set_process(true)


func _process(delta: float) -> void:
	if _phase == 1:
		_shown_length = minf(_shown_length + SPEED * delta, _length)
		_place_rope()
		if _shown_length >= _length:
			_phase = 2
			_sheep.position = _target
			_sheep.clip = &"yangchuxian"
			_sheep.play_once()
	elif _phase == 3:
		_shown_length -= SPEED * delta
		if _shown_length < MIN_LENGTH:
			stop()
			return
		_place_rope()
		_sheep.position = _origin.lerp(_target, _shown_length / _length)


func _place_rope() -> void:
	_rope.region_rect = Rect2(0.0, 0.0, 80.0, minf(_shown_length, MASK.get_height()))
	_rope.offset = Vector2(-40.0, -_rope.region_rect.size.y)
	_rope.position = _origin


func _reveal_finished() -> void:
	if _phase != 2:
		return
	_phase = 3
	# The travel clip has an unchanged sheep pose and is authored as a
	# loop. The rope lifetime, not a clip callback, owns its visibility.
	_sheep.clip = &"yang"
	_sheep.show_frame(0)


func stop() -> void:
	_phase = 0
	hide()
	set_process(false)
	if _sheep != null:
		_sheep.stop_and_hide()


func reset() -> void:
	stop()
	_tail = -1
