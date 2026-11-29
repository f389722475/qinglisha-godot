extends Sprite2D
## GameAnimEffect 1494–1503: the retail LifeBreak frame atlas, not a damage slash.
const STRIP := preload("res://assets/local/original_pc/hit/life-break-strip.png")
const DESIGN_SIZE := Vector2(1334.0, 750.0)
const FPS := 30.0
var _elapsed := 0.0


func _ready() -> void:
	texture = STRIP
	hframes = 10
	stop_and_hide()


func place_at(center: Vector2, board_size: Vector2) -> void:
	position = center
	scale = Vector2.ONE * minf(board_size.x / DESIGN_SIZE.x, board_size.y / DESIGN_SIZE.y)


func play_once() -> void:
	_elapsed = 0.0
	frame = 0
	show()
	set_process(true)


func stop_and_hide() -> void:
	hide()
	set_process(false)


func _process(delta: float) -> void:
	_elapsed += delta
	var index := int(_elapsed * FPS)
	if index >= hframes:
		stop_and_hide()
	else:
		frame = index
