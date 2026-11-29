extends Node2D
## The CSB is played at the source seat, not at the damage recipient.
## This node is a pure effect; neither playback nor its end advances a match.

signal playback_finished

const DESIGN_SIZE := Vector2(1334, 750)
const SOURCE_RATE := 60.0
const LAST_FRAME := 25
const CLIP := &"sha"

@export var clip := CLIP
@onready var _player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	_player.animation_finished.connect(_on_finished)


## center is in the local coordinates of this effect's parent.
## Repositioning on resize never resets the animation clock.
func place_at(center: Vector2, board_size: Vector2) -> bool:
	if not center.is_finite() or not board_size.is_finite() or board_size.x <= 0 or board_size.y <= 0:
		return false
	position = center
	scale = Vector2.ONE * minf(board_size.x / DESIGN_SIZE.x, board_size.y / DESIGN_SIZE.y)
	return true


func play_once() -> void:
	_player.stop()
	_player.play(clip)
	_player.advance(0.0)
	show()


## A scrub, not playback: no end signal, no per-frame logic or sound.
func show_frame(frame: int) -> void:
	var length := _player.get_animation(clip).length
	var safe_frame := clampi(frame, 0, roundi(length * SOURCE_RATE))
	# Serialized key times are float32. Sample inside the wanted source tick
	# so seek does not accidentally sample just before a rounded boundary.
	var time := minf((safe_frame + 0.25) / SOURCE_RATE, length)
	_player.play(clip)
	_player.seek(time, true)
	_player.pause()
	show()


func stop_and_hide() -> void:
	_player.stop()
	hide()


func _on_finished(_animation: StringName) -> void:
	hide()
	playback_finished.emit()
