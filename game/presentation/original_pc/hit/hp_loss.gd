extends Node2D
## Native redraw of DiaoXue01's two sprite tracks plus a bounded Godot
## particle pass. Particles are presentation only; the live rail is final HP.

const PARTICLE := preload("res://assets/local/original_pc/hit/pip-particle.png")
const PARTICLE_START := 3.0 / 60.0

@onready var _player: AnimationPlayer = $AnimationPlayer
var _emitters: Array[CPUParticles2D] = []
var _clock: Tween


func _ready() -> void:
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var shade := Gradient.new()
	shade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 0, 0.72)])
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	for i in range(2):
		var p := CPUParticles2D.new()
		p.name = "LIZI" if i == 0 else "LIZI_Copy"
		p.emitting = false
		p.texture = PARTICLE
		p.material = blend
		p.amount = 15
		p.one_shot = true
		p.lifetime = 0.6
		p.lifetime_randomness = 1.0 / 3.0
		p.explosiveness = 0.5
		p.local_coords = true
		p.gravity = Vector2(0, -200)
		p.spread = 180.0
		p.initial_velocity_min = 4.9
		p.initial_velocity_max = 5.1
		p.radial_accel_min = -100
		p.radial_accel_max = 200
		p.tangential_accel_min = -50
		p.tangential_accel_max = 150
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = Vector2(8, 8)
		p.scale_amount_min = 0.0
		p.scale_amount_max = 90.0 / 64.0
		p.scale_amount_curve = shrink
		p.color_ramp = shade
		p.rotation_degrees = 20.0 if i == 0 else -10.0
		if i == 1:
			# The second Cocos emitter has reflected XYZ skew. Godot's
			# transform approximates this with a local reflection.
			p.scale = Vector2(0.663, -0.6622)
		add_child(p)
		_emitters.append(p)
	_player.animation_finished.connect(func(_clip: StringName) -> void: stop_and_hide())


func play_once() -> void:
	stop_and_hide()
	show()
	_player.play(&"lost_pip")
	_player.advance(0.0)
	_clock = create_tween()
	_clock.tween_interval(PARTICLE_START)
	_clock.tween_callback(_burst)


func _burst() -> void:
	for emitter in _emitters:
		emitter.restart()
		emitter.emitting = true


func stop_and_hide() -> void:
	if _clock != null:
		_clock.kill()
		_clock = null
	for emitter in _emitters:
		emitter.emitting = false
	_player.stop()
	hide()
