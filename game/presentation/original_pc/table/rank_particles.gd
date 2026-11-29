extends MultiMeshInstance2D
## Read one cooked Cocos emitter pose. One batch per authored Particle
## node, with its position, scale and visibility driven by the CSB clip.

static var _additive: CanvasItemMaterial
static var _quad: QuadMesh

@export var capacity := 0
@export var start_color := Color.WHITE
@export var end_color := Color.WHITE
@export var frame_offsets: PackedInt32Array
@export var values: PackedFloat32Array
@export var tick := 0:
	set(value):
		tick = value
		if multimesh != null:
			_upload()


func _ready() -> void:
	if (capacity not in [30, 50] or frame_offsets.size() != 82
			or frame_offsets[0] != 0 or frame_offsets[-1] * 4 != values.size()):
		return
	if _additive == null:
		_additive = CanvasItemMaterial.new()
		_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
	material = _additive
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_2D
	instances.use_colors = true
	instances.mesh = _quad
	instances.instance_count = capacity
	instances.visible_instance_count = 0
	instances.custom_aabb = AABB(Vector3(-100, -100, -1), Vector3(200, 200, 2))
	multimesh = instances
	_upload()


func _upload() -> void:
	if tick < 0 or tick >= frame_offsets.size() - 1:
		multimesh.visible_instance_count = 0
		return
	var start := frame_offsets[tick]
	var stop := frame_offsets[tick + 1]
	var count := stop - start
	if start < 0 or stop * 4 > values.size() or count < 0 or count > capacity:
		multimesh.visible_instance_count = 0
		return
	# Use the public per-instance API rather than its renderer-dependent
	# buffer layout (Compatibility and Forward+ pack colors differently).
	for i in count:
		var at := (start + i) * 4
		var width := values[at + 2]
		multimesh.set_instance_transform_2d(i, Transform2D(Vector2(width, 0), Vector2(0, width),
			Vector2(values[at], values[at + 1])))
		multimesh.set_instance_color(i, start_color.lerp(end_color, values[at + 3]))
	multimesh.visible_instance_count = count
