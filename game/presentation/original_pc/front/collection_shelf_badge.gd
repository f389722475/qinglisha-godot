extends Node2D
## The original shishi (loop) and dongtai (one shot) badge clocks, with
## stock additive emitter positions and independent reduced-motion state.
const ART := "lobby/skin_shelf_chrome/"
static var _index: Dictionary = {}
static var _loaded := false

class Sparks extends Node2D:
	var _texture: Texture2D
	var _spec: Dictionary
	var _debt := 0.0
	var _items: Array[Dictionary] = []

	func _enter_tree() -> void:
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add

	func setup(folder: String, params: Dictionary) -> void:
		_spec = params
		_texture = load(folder+params.texture) as Texture2D

	func _sample(pair: Array) -> float:
		return float(pair[0])+float(pair[1])*randf_range(-1.0,1.0)

	func _tint(pair: Array) -> Color:
		var c: Array = pair[0]
		var v: Array = pair[1]
		return Color(_sample([c[0],v[0]]),_sample([c[1],v[1]]),
			_sample([c[2],v[2]]),_sample([c[3],v[3]])).clamp()

	func advance(delta: float) -> void:
		if not _texture: return
		for i in range(_items.size()-1,-1,-1):
			var p := _items[i]
			p.age += delta
			if p.age >= p.life: _items.remove_at(i)
		var limit := int(_spec.amount)
		var step := float(_spec.life[0])/limit
		_debt = minf(_debt + delta,step*limit)
		while _items.size()<limit and _debt>=step:
			_debt -= step
			var v: Array = _spec.pos_var
			var angle := -deg_to_rad(_sample(_spec.angle))
			_items.append({"age":0.0,"life":_sample(_spec.life),
				"pos":Vector2(_sample([0,v[0]]),_sample([0,v[1]])),
				"vel":Vector2.from_angle(angle)*_sample(_spec.speed),
				"s0":maxf(0,_sample(_spec.size[0])),"s1":maxf(0,_sample(_spec.size[1])),
				"r0":_sample(_spec.rot[0]),"r1":_sample(_spec.rot[1]),
				"c0":_tint(_spec.color[0]),"c1":_tint(_spec.color[1])})
		queue_redraw()

	func clear() -> void:
		_items.clear()
		_debt = 0.0
		queue_redraw()

	func _draw() -> void:
		if not _texture: return
		var gravity := Vector2(_spec.gravity[0],_spec.gravity[1])
		for p in _items:
			var age := float(p.age)
			var t := age/float(p.life)
			var size := Vector2.ONE*lerpf(p.s0,p.s1,t)
			var color: Color = p.c0.lerp(p.c1,t)
			draw_set_transform(p.pos+p.vel*age+gravity*age*age*0.5,deg_to_rad(lerpf(p.r0,p.r1,t)))
			draw_texture_rect(_texture,Rect2(-size/2,size),false,color)


var _folder: String
var _clip: Dictionary
var _loop := false
var _nodes: Array[Node2D] = []
var _emitters: Array[Sparks] = []
var _textures: Dictionary = {}
var _tick := 0.0
var _active := false


static func index(base: String) -> Dictionary:
	if _loaded: return _index
	_loaded = true
	var path := base+ART+"index.json"
	if FileAccess.file_exists(path):
		var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if doc is Dictionary and int(doc.get("schema",0))==1: _index = doc
	return _index


func mount(base: String, kind: String, repeats: bool) -> bool:
	var doc := index(base)
	_clip = doc.get("clips",{}).get(kind,{})
	_folder = base+ART
	_loop = repeats
	if _clip.is_empty(): return false
	for spec: Dictionary in _clip.nodes:
		var node: Node2D
		if spec.kind=="Particle":
			node = _particles(doc.particles[spec.file])
		else:
			var spr := Sprite2D.new()
			var inputs: Array = [spec.file]
			for key: Array in spec.textures: inputs.append(key[1])
			for path: String in inputs:
				if not _textures.has(path): _textures[path]=load(_folder+path) as Texture2D
			node = spr
			add_child(node)
		node.position = Vector2(spec.position[0],spec.position[1])
		_nodes.append(node)
	_draw_frame(0.0)
	set_process(false)
	return true


func add_festival_particles(base: String) -> void:
	_folder = base+ART
	var params: Dictionary = index(base).get("particles",{}).get("skinFestivalParticle.plist",{})
	if not params.is_empty(): _particles(params)
	set_process(false)


func _particles(params: Dictionary) -> Sparks:
	var emitter := Sparks.new()
	emitter.setup(_folder,params)
	add_child(emitter)
	_emitters.append(emitter)
	return emitter


func set_active(active: bool) -> void:
	if _active==active: return
	_active = active
	set_process(active)
	for emitter: Sparks in _emitters:
		emitter.visible = active
		if not active: emitter.clear()
	if not _clip.is_empty() and not active:
		_draw_frame(float(_clip.duration))
	elif active and _tick==0.0 and not _clip.is_empty():
		_draw_frame(0.0)


func _process(delta: float) -> void:
	if not _clip.is_empty():
		var last := float(_clip.duration)
		_tick = fposmod(_tick+delta*60.0,last) if _loop else minf(_tick+delta*60.0,last)
		_draw_frame(_tick)
	for emitter: Sparks in _emitters: emitter.advance(delta)


func _draw_frame(tick: float) -> void:
	for i in _nodes.size():
		var spr := _nodes[i] as Sprite2D
		if not spr: continue
		var spec: Dictionary = _clip.nodes[i]
		var file: String = spec.file
		for key: Array in spec.textures:
			if tick < float(key[0]): break
			file = key[1]
		var a := float(spec.opacity)
		var keys: Array = spec.colors
		if not keys.is_empty():
			a = float(keys[0][1])
			if tick >= float(keys[-1][0]):
				a = float(keys[-1][1])
			elif tick > float(keys[0][0]):
				a = lerpf(float(keys[0][1]),float(keys[1][1]),inverse_lerp(float(keys[0][0]),float(keys[1][0]),tick))
		spr.texture = _textures[file]
		spr.self_modulate.a = a/255.0
