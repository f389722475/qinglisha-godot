extends RefCounted
## Decoder and renderer for baked PC Cocos gravity-emitter poses. Timelines,
## visibility and placement remain with the specific effect.

const Assets := preload("res://appearance/local_resources.gd")
const STRIDE := 7 # x, y, square side, RGBA

static var _cache: Dictionary
static var _quad: QuadMesh
static var _additive: CanvasItemMaterial
var _offsets: PackedInt32Array
var _points: PackedFloat32Array
var _instances: MultiMesh
var _frame := -1
var _axis := 1.0


func make_mesh(path: String, texture: Texture2D, rate: int, capacity: int, bounds: Vector2,
		frames := -1, inverted := false) -> MultiMeshInstance2D:
	if texture == null or rate <= 0 or capacity <= 0:
		return null
	var key := "%s:%d:%d:%d" % [path, rate, capacity, frames]
	if not _cache.has(key):
		var file := Assets.path_for(path)
		if file.is_empty() or not FileAccess.file_exists(file):
			return null
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
		if not data is Dictionary or int(data.get("rate", 0)) != rate or int(data.get("capacity", 0)) != capacity:
			return null
		if not data.get("ticks") is Array or not data.get("vertices") is Array:
			return null
		var offsets := PackedInt32Array(data.ticks)
		var points := PackedFloat32Array(data.vertices)
		if offsets.size() < 2 or offsets[0] != 0 or offsets[-1] * STRIDE != points.size():
			return null
		if frames >= 0 and offsets.size() != frames + 1:
			return null
		for i in range(1, offsets.size()):
			if offsets[i] < offsets[i - 1] or offsets[i] - offsets[i - 1] > capacity:
				return null
		_cache[key] = {"offsets": offsets, "points": points}
	var parsed: Dictionary = _cache[key]
	_offsets = parsed.offsets
	_points = parsed.points
	_axis = -1.0 if inverted else 1.0
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
		_additive = CanvasItemMaterial.new()
		_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_instances = MultiMesh.new()
	_instances.transform_format = MultiMesh.TRANSFORM_2D
	_instances.use_colors = true
	_instances.mesh = _quad
	_instances.instance_count = capacity
	_instances.visible_instance_count = 0
	_instances.custom_aabb = AABB(Vector3(-bounds.x, -bounds.y, -1), Vector3(bounds.x * 2, bounds.y * 2, 2))
	_frame = -1
	var node := MultiMeshInstance2D.new()
	node.texture = texture
	node.material = _additive
	node.multimesh = _instances
	return node


func draw(tick: int) -> void:
	if _instances == null or tick == _frame:
		return
	_frame = tick
	if tick < 0 or tick >= _offsets.size() - 1:
		_instances.visible_instance_count = 0
		return
	var count := _offsets[tick + 1] - _offsets[tick]
	for i in count:
		var at := (_offsets[tick] + i) * STRIDE
		var side := _points[at + 2] * _axis
		_instances.set_instance_transform_2d(i, Transform2D(
			Vector2(side, 0), Vector2(0, side), Vector2(_points[at], _points[at + 1])))
		_instances.set_instance_color(i, Color(_points[at + 3], _points[at + 4], _points[at + 5], _points[at + 6]))
	_instances.visible_instance_count = count
