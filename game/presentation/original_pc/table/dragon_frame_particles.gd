extends Node2D
## Cocos gravity emitters mounted by PlayerView:1259–1273. The asset cooker
## preserves ParticleReader positions, authored spread, speed, color and sizes.
const Assets := preload("res://appearance/local_resources.gd")
const ART := "original_pc/five_star/dragon_emitters/"
const STEP := 1.0 / 60.0
static var _source: Dictionary

class Particle:
	var point: Vector2
	var velocity: Vector2
	var life: float
	var age := 0.0
	var width: Vector2
	var spin: Vector2
	var tint: Color
	var fade: Color

class Emitter:
	var offset: Vector2
	var unit: Vector2
	var gravity: Vector2
	var variance: Vector2
	var texture: Texture2D
	var period: float
	var accrued := 0.0
	var data: Dictionary
	var particles: Array[Particle] = []

var _emitters: Array[Emitter] = []
var _carry := 0.0
var _random := RandomNumberGenerator.new()


func configure(variant: String) -> bool:
	if not _emitters.is_empty(): return false
	if _source.is_empty():
		var path := Assets.path_for(ART+"effects.json")
		if path.is_empty(): return false
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not data is Dictionary or not data.has_all(["emitters","mounts"]): return false
		_source = data
	var expected := 5 if variant == "lava" else 10
	var rows: Array = _source.mounts.get(variant,[])
	if rows.size() != expected: return false
	var staged: Array[Emitter] = []
	for row: Dictionary in rows:
		var config: Dictionary = _source.emitters[row.emitter]
		var e := Emitter.new()
		e.data = config
		e.offset = _vec(row.origin)
		e.unit = _vec(row.scale)
		e.variance = _vec(config.variance)
		e.gravity = _vec(config.gravity)
		e.period = float(config.life[0])/int(config.cap)
		e.texture = Assets.get_local(ART+str(config.texture)) as Texture2D
		if e.texture == null: return false
		staged.append(e)
	_emitters = staged
	return true


func _ready() -> void:
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = blend
	_random.randomize()
	visibility_changed.connect(_sync_activity)
	_sync_activity()


func _sync_activity() -> void:
	var active := is_visible_in_tree() and not _emitters.is_empty()
	set_process(active)
	if not active:
		for e: Emitter in _emitters:
			e.accrued = 0.0
			e.particles.clear()
		_carry = 0.0
		queue_redraw()


func _process(delta: float) -> void:
	_carry += minf(delta, STEP*5.0)
	if _carry < STEP: return
	while _carry >= STEP:
		_carry -= STEP
		for e: Emitter in _emitters: _advance(e)
	queue_redraw()


func _advance(e: Emitter) -> void:
	var limit := int(e.data.cap)
	if e.particles.size() < limit: e.accrued += STEP
	while e.accrued >= e.period and e.particles.size() < limit:
		e.accrued -= e.period
		e.particles.append(_spawn(e))
	for i in range(e.particles.size()-1,-1,-1):
		var p := e.particles[i]
		p.age += STEP
		if p.age >= p.life:
			e.particles.remove_at(i)
		else:
			p.velocity += e.gravity*STEP
			p.point += p.velocity*STEP


func _draw() -> void:
	for e: Emitter in _emitters:
		for p: Particle in e.particles:
			var t := clampf(p.age/p.life,0.0,1.0)
			var width := lerpf(p.width.x,p.width.y,t)
			if width <= 0.01: continue
			var size_here := Vector2.ONE*width
			draw_set_transform(e.offset+p.point*e.unit, lerpf(p.spin.x,p.spin.y,t),e.unit)
			draw_texture_rect(e.texture,Rect2(-size_here*0.5,size_here),false,p.tint.lerp(p.fade,t))
	draw_set_transform(Vector2.ZERO)


func _spawn(e: Emitter) -> Particle:
	var p := Particle.new()
	var d := e.data
	p.life = maxf(STEP,_range(d.life))
	p.point = Vector2(_roll(),_roll())*e.variance
	p.velocity = Vector2.from_angle(-deg_to_rad(_range(d.angle)))*_range(d.speed)
	p.width = Vector2(maxf(0,_range(d.start_size)),maxf(0,_range(d.end_size)))
	p.spin = Vector2(deg_to_rad(_range(d.rotation_start)),deg_to_rad(_range(d.rotation_end)))
	p.tint = _color(d.start,d.start_variance)
	p.fade = _color(d.end,d.end_variance)
	return p


func _roll() -> float:
	return _random.randf_range(-1.0,1.0)


func _range(values: Array) -> float:
	return float(values[0])+float(values[1])*_roll()


func _color(a: Array, b: Array) -> Color:
	var color := Color()
	for i in 4: color[i] = clampf(float(a[i])+float(b[i])*_roll(),0.0,1.0)
	return color


static func _vec(values: Array) -> Vector2:
	return Vector2(float(values[0]),float(values[1]))

