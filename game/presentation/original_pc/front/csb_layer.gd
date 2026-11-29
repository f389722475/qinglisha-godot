extends Node2D
## Native Cocos keyframes, ProjectNode-local clocks and trim-aware sprite anchors. No Lua runs.
const BASE := "res://assets/local/original_pc/front/"
signal frame_marker(label: String)
var _items: Array[Dictionary] = []
var _events: Array = []
var _time := 0.0
var _tick := -1
var _end := 0
var _one_shot := false
var moving := true

func configure(docs: Dictionary, entry: String, once := false) -> void:
	_one_shot = once
	var d: Dictionary = docs[entry]
	_end = int(d.length)
	_events = []
	for t: Dictionary in d.events:
		_events.append_array(t["keys"])
	_attach(docs,entry,self)
	restart()

func _attach(docs: Dictionary, key: String, parent: Node2D) -> void:
	var d: Dictionary = docs[key]
	var nodes := {"": parent}
	var by_path := {}
	for tr: Dictionary in d.tracks:
		if not by_path.has(tr.path): by_path[tr.path] = {}
		by_path[tr.path][tr.kind] = tr["keys"]
	for n: Dictionary in d.nodes:
		if String(n.path).is_empty(): continue
		var path := String(n.path)
		var part: Node2D
		if n.kind == "Sprite":
			var sp := Sprite2D.new()
			sp.centered = false
			sp.offset = -Vector2(n.size[0]*n.anchor[0],n.size[1]*(1.0-n.anchor[1]))
			sp.texture = load(BASE+String(n.texture))
			part = sp
		else:
			part = Node2D.new()
		(nodes[path.get_base_dir()] as Node2D).add_child(part)
		nodes[path] = part
		var tracks: Dictionary = by_path.get(path,{})
		var item := {"node":part,"data":n,"tracks":tracks,"end":int(d.length),"textures":{}}
		for k: Dictionary in tracks.get("TextureFrame",[]):
			if not item.textures.has(k.value): item.textures[k.value] = load(BASE+String(k.value))
		_apply(item,0)
		if not tracks.is_empty(): _items.append(item)
		if n.has("project"): _attach(docs,n.project,part)

func _value(keys: Array, tick: int, current: Variant, step := false) -> Variant:
	if keys.is_empty(): return current
	var a: Dictionary = keys.front()
	for i in range(1,keys.size()):
		var b: Dictionary = keys[i]
		if tick < int(b.frame):
			if step or not a.tween or tick <= int(a.frame): return a.value
			var f := float(tick-int(a.frame))/float(int(b.frame)-int(a.frame))
			var v: Array = []
			for j in a.value.size(): v.append(lerpf(a.value[j],b.value[j],f))
			return v
		a = b
	return a.value

func _apply(item: Dictionary, tick: int) -> void:
	var node: Node2D = item.node
	var n: Dictionary = item.data
	var t: Dictionary = item.tracks
	var p: Array = _value(t.get("PositionFrame",[]),tick,n.position)
	var s: Array = _value(t.get("ScaleFrame",[]),tick,n.scale)
	var r: Array = _value(t.get("RotationSkewFrame",[]),tick,n.rotation)
	var rx := deg_to_rad(r[0]); var ry := deg_to_rad(r[1])
	node.transform = Transform2D(Vector2(cos(ry),sin(ry))*float(s[0]),Vector2(-sin(rx),cos(rx))*float(s[1]),Vector2(p[0],-p[1]))
	var c: Array = _value(t.get("ColorFrame",[]),tick,n.color)
	node.self_modulate = Color8(int(c[0]),int(c[1]),int(c[2]),int(c[3]))
	node.visible = _value(t.get("VisibleFrame",[]),tick,n.visible,true)
	if node is Sprite2D and t.has("TextureFrame"):
		var tx: String = _value(t.TextureFrame,tick,n.texture,true)
		if item.textures.has(tx): (node as Sprite2D).texture = item.textures[tx]

func restart() -> void:
	_time = 0; _tick = -1
	_advance(0)
	set_process(moving)

func _process(delta: float) -> void:
	if moving and is_visible_in_tree(): _advance(delta)

func _advance(delta: float) -> void:
	_time += delta
	var next := floori(_time*60.0+0.000001)
	if _one_shot: next = mini(next,_end)
	if next == _tick: return
	var prev := _tick
	_tick = next
	for it: Dictionary in _items:
		var period := int(it.end)
		var local_tick := (mini(next,period) if _one_shot else (next % period if period > 0 else 0))
		_apply(it, local_tick)
	if _one_shot:
		if next >= _end: set_process(false)
		for ev: Dictionary in _events:
			if prev < int(ev.frame) and int(ev.frame) <= next: frame_marker.emit(ev.value)
