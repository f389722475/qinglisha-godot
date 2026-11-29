extends Node2D
## PlayerView asks for rescue independently of the strike. Keeping the
## text and mask when motion is disabled preserves the gameplay signal.

const AURA := preload("res://presentation/original_pc/hit/ask_aura.tscn")
const MASK := preload("res://assets/local/original_pc/hit/ask-mask.png")
const TAO := preload("res://assets/local/original_pc/hit/ask-tao.png")
var _aura: Node2D
var _motion := false


func _ready() -> void:
	var dim := Sprite2D.new()
	dim.name = "Mask"
	dim.texture = MASK
	dim.position = Vector2(13, -15)
	add_child(dim)
	_aura = AURA.instantiate()
	_aura.name = "Aura"
	add_child(_aura)
	var plate := Sprite2D.new()
	plate.name = "AskTao"
	plate.texture = TAO
	add_child(plate)


func present(active: bool, animate: bool) -> void:
	visible = active
	var next := active and animate
	if next != _motion:
		_motion = next
		var timeline: AnimationPlayer = _aura.get_node("AnimationPlayer")
		if next:
			timeline.play(&"ask_aura")
			timeline.advance(0.0)
		else:
			timeline.stop()
		_aura.visible = next
