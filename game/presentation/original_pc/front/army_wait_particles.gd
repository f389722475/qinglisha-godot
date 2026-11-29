extends Node2D
## The three pinned continuous 02 WaitScene particle tracks. No change to the
## preparation gate, clip length, replay route, or seat disclosure.
const Art := preload("res://appearance/local_resources.gd")
const BASE := "original_pc/army_wait_particles/"
const STEP := 1.0 / 60.0

class Spark:
	var origin: Vector2
	var point: Vector2
	var velocity: Vector2
	var life: float
	var elapsed := 0.0
	var start_size: float
	var end_size: float
	var start_alpha: float

class Emitter:
	var pose: Transform2D
	var accumulator := 0.0
	var sparks: Array[Spark] = []

var _texture: Texture2D
var _settings: Dictionary
var _emitters: Array[Emitter] = []
var _rng := RandomNumberGenerator.new()
var _step_remainder := 0.0
var _ticks := 0

func attach(clip: Node2D) -> bool:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(Art.path_for(BASE + "emitters.json")))
	if not raw is Dictionary or raw.get("build") != "4.6.1.0" or raw.get("step_hz") != 60:
		return false
	_texture = Art.get_local(BASE + "lizihuoyan1.png") as Texture2D
	if _texture == null or not raw.get("emitters") is Array or raw.emitters.size() != 3:
		return false
	_settings = raw.get("settings", {})
	if _settings.get("amount") != 20 or _settings.get("duration") != -1:
		return false
	for row: Dictionary in raw.emitters:
		var t: Array = row.canvas
		var emitter := Emitter.new()
		emitter.pose = Transform2D(Vector2(t[0], t[1]), Vector2(t[2], t[3]), Vector2(t[4], t[5]))
		_emitters.append(emitter)
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive
	_rng.randomize()
	name = "NativeWaitParticles"
	clip.add_child(self)
	# The original three adjacent draw slots are after the five rotating
	# cards and before the overlaid glow/stand sprites, not a full-screen FX.
	clip.move_child(self, int(raw.first_sibling))
	return true

func _range(pair: Array) -> float:
	return float(pair[0]) + float(pair[1]) * _rng.randf_range(-1.0, 1.0)

func _color(v: Array) -> Color:
	return Color(v[0], v[1], v[2], v[3])

func _spawn(origin: Vector2) -> Spark:
	var spark := Spark.new()
	spark.origin = origin
	spark.life = maxf(0, _range(_settings.life))
	spark.point = Vector2(0, -float(_settings.position_variance[1]) * _rng.randf_range(-1, 1))
	var heading := -deg_to_rad(_range(_settings.spread))
	spark.velocity = Vector2.from_angle(heading) * _range(_settings.speed)
	spark.start_size = maxf(0.0, _range(_settings.start_size))
	spark.end_size = maxf(0.0, _range(_settings.finish_size))
	spark.start_alpha = clampf(float(_settings.start_color[3])
		+ float(_settings.start_alpha_variance) * _rng.randf_range(-1, 1), 0, 1)
	return spark

func _step() -> void:
	var max_particles := int(_settings.amount)
	var period := float(_settings.life[0]) / max_particles
	for e in _emitters:
		if e.sparks.size() < max_particles:
			e.accumulator += STEP
		var world_origin: Vector2 = global_transform * e.pose.origin
		while e.sparks.size() < max_particles and e.accumulator > period:
			e.sparks.append(_spawn(world_origin))
			e.accumulator -= period
		for i in range(e.sparks.size() - 1, -1, -1):
			var p := e.sparks[i]
			p.elapsed += STEP
			if p.elapsed >= p.life:
				e.sparks.remove_at(i)
			else:
				p.point += p.velocity * STEP
	_ticks += 1

func _process(delta: float) -> void:
	# Keep a 60 Hz simulation independent of 144/165/240 Hz presentation;
	# discard accumulated stalls rather than emitting a burst after a pause.
	_step_remainder += minf(delta, 8.0 * STEP)
	if _step_remainder < STEP:
		return
	while _step_remainder >= STEP:
		_step_remainder -= STEP
		_step()
	queue_redraw()

func _draw() -> void:
	if _texture == null or _emitters.is_empty():
		return
	var start := _color(_settings.start_color)
	var finish := _color(_settings.finish_color)
	for e in _emitters:
		var inverse := (global_transform * e.pose).affine_inverse()
		draw_set_transform_matrix(e.pose)
		for p in e.sparks:
			var fraction := p.elapsed / p.life
			var span := Vector2.ONE * lerpf(p.start_size, p.end_size, fraction)
			# The installed Cocos runtime uses FREE: already emitted sparks
			# keep their origin across a parent move while newer ones follow it.
			var center: Vector2 = inverse * p.origin + p.point
			start.a = p.start_alpha
			draw_texture_rect(_texture, Rect2(center - span * 0.5, span), false, start.lerp(finish, fraction))
