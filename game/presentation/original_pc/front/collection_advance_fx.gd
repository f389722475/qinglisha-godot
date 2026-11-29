extends Node2D
## Original AnNiu01.csb: two opposite rotations, an additive radius emitter,
## then the stepped lettering. Only visuals; no owned hero or upgrade state.
const ART := "lobby/collection_advance_fx/"

class Spark:
	var age := 0.0
	var life: float
	var heading: float
	var spin: float
	var size_start: float
	var size_end: float
	var tint_start: Color
	var tint_end: Color


class Orbit extends Node2D:
	var image: Texture2D
	var config: Dictionary
	var sparks: Array[Spark] = []
	var rng := RandomNumberGenerator.new()
	var remainder := 0.0

	func _range(v: Array) -> float:
		return float(v[0]) + float(v[1]) * rng.randf_range(-1.0, 1.0)

	func _color(v: Array) -> Color:
		return Color(_range([v[0][0],v[1][0]]), _range([v[0][1],v[1][1]]),
			_range([v[0][2],v[1][2]]), _range([v[0][3],v[1][3]])).clamp()

	func advance(delta: float) -> void:
		for i in range(sparks.size()-1,-1,-1):
			sparks[i].age += delta
			if sparks[i].age >= sparks[i].life: sparks.remove_at(i)
		var cap: int = config.amount
		if sparks.size() < cap: remainder += delta
		var period: float = float(config.life[0]) / cap
		while sparks.size() < cap and remainder >= period:
			remainder -= period
			var spark := Spark.new()
			spark.life = _range(config.life)
			spark.heading = deg_to_rad(_range(config.angle))
			spark.spin = deg_to_rad(_range(config.degrees_per_second))
			spark.size_start = maxf(0.0,_range(config.sizes[0]))
			spark.size_end = maxf(0.0,_range(config.sizes[1]))
			spark.tint_start = _color(config.colors[0])
			spark.tint_end = _color(config.colors[1])
			sparks.append(spark)
		queue_redraw()

	func _draw() -> void:
		if image == null: return
		for spark: Spark in sparks:
			var t := spark.age / spark.life
			var r := lerpf(config.radius[0],config.radius[1],t)
			var theta := spark.heading + spark.spin*spark.age
			var p := Vector2(-cos(theta),sin(theta))*r
			var extent := Vector2.ONE*lerpf(spark.size_start,spark.size_end,t)
			draw_texture_rect(image,Rect2(p-extent/2,extent),false,spark.tint_start.lerp(spark.tint_end,t))


var _rings: Array[Sprite2D] = []
var _word: Sprite2D
var _orbit: Orbit
var _velocities: Array[float] = []
var _frames: Array = []
var _cache := {}
var _tick := 0.0
var _hz := 60.0
var _end := 360.0
var _motion := false
var _suspended := false


func mount(base: String) -> bool:
	var root := base + ART
	var clip: Variant = JSON.parse_string(FileAccess.get_file_as_string(root+"timeline.json")) 		if FileAccess.file_exists(root+"timeline.json") else null
	if not clip is Dictionary or clip.get("schema")!=1 or clip.get("ticks")!=360:
		return false
	var paths: Array[String] = []
	for row: Dictionary in clip.rings: paths.append(row.texture)
	for row: Array in clip.text_frames: paths.append(row[1])
	paths.append(clip.particle.texture)
	for name: String in paths:
		if _cache.has(name): continue
		if not ResourceLoader.exists(root+name,"Texture2D"): return false
		_cache[name] = load(root+name) as Texture2D
	_frames = clip.text_frames
	_hz = float(clip.hz)
	_end = float(clip.ticks)
	for i in 2:
		var ring := Sprite2D.new()
		ring.name = "AdvanceRing%d" % i
		ring.texture = _cache[clip.rings[i].texture]
		_velocities.append(float(clip.rings[i].rotation_degrees))
		_rings.append(ring)
		add_child(ring)
	_orbit = Orbit.new()
	_orbit.name = "AdvanceOrbit"
	_orbit.config = clip.particle
	_orbit.image = _cache[clip.particle.texture]
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_orbit.material = add
	add_child(_orbit)
	_word = Sprite2D.new()
	_word.name = "AdvanceLettering"
	add_child(_word)
	visibility_changed.connect(_sync_processing)
	set_motion(false)
	return true


func set_motion(enabled: bool) -> void:
	_motion = enabled
	for ring: Sprite2D in _rings: ring.visible = enabled
	_orbit.visible = enabled
	if enabled:
		_apply_frame(_tick)
	else:
		_orbit.sparks.clear()
		_orbit.remainder = 0.0
		_orbit.queue_redraw()
		_word.texture = _cache[_frames.back()[1]] # Rest pose, not an invisible first key.
	_sync_processing()


func suspend(suspended: bool) -> void:
	_suspended = suspended
	_sync_processing()


func _sync_processing() -> void:
	set_process(_motion and not _suspended and is_visible_in_tree())


func _process(delta: float) -> void:
	_tick = fposmod(_tick+delta*_hz,_end)
	_apply_frame(_tick)
	_orbit.advance(delta)


func _apply_frame(tick: float) -> void:
	for i in 2: _rings[i].rotation_degrees = _velocities[i]*tick/_end
	for i in range(_frames.size()-1,-1,-1):
		if tick >= float(_frames[i][0]):
			_word.texture = _cache[_frames[i][1]]
			break
