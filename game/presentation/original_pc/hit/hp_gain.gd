extends "res://presentation/original_pc/sha/sha_effect.gd"
## JiaXue01's sprite tracks are imported on their source tick. Its random
## radius-mode emitter is approximated with a bounded additive CPU emitter.

const PARTICLE := preload("res://assets/local/original_pc/recover/JiaxueLizi01.png")
var _sparkles: CPUParticles2D


func _ready() -> void:
	super._ready()
	_sparkles = CPUParticles2D.new()
	_sparkles.name = "RecoverParticles"
	_sparkles.emitting = false
	_sparkles.one_shot = true
	_sparkles.local_coords = true
	_sparkles.amount = 22
	_sparkles.lifetime = 0.4
	_sparkles.texture = PARTICLE
	_sparkles.gravity = Vector2.ZERO
	_sparkles.spread = 180.0
	_sparkles.initial_velocity_min = 70
	_sparkles.initial_velocity_max = 90
	_sparkles.radial_accel_min = -220
	_sparkles.radial_accel_max = -110
	_sparkles.angular_velocity_min = 191
	_sparkles.angular_velocity_max = 191
	_sparkles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_sparkles.emission_rect_extents = Vector2(10, 10)
	_sparkles.scale_amount_min = 0.0
	_sparkles.scale_amount_max = 30.0 / 32.0
	var tone := Gradient.new()
	tone.colors = PackedColorArray([Color(0, 1, 0, 0.75), Color(0.35, 1, 0.365, 0)])
	_sparkles.color_ramp = tone
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_sparkles.material = blend
	# Source emitter sits between the outer flashes and the central swirls.
	add_child(_sparkles)
	move_child(_sparkles, $ssuo1.get_index())


func play_once() -> void:
	super.play_once()
	_sparkles.restart()
	_sparkles.emitting = true


func stop_and_hide() -> void:
	_sparkles.emitting = false
	super.stop_and_hide()


func _on_finished(animation: StringName) -> void:
	_sparkles.emitting = false
	super._on_finished(animation)
