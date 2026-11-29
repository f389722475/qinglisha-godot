extends Node2D
## Authored Spine 3.6 'play' pose stream, shared by the seat and MVP.
## The external files are local import products; no Spine interpreter in a match.

const Shape := preload("res://presentation/original_pc/tricks/group_trick_clip.gd")
const Assets := preload("res://appearance/local_resources.gd")
const BANK := "original_pc/rank_spine/"
const PROFILES := {&"marshal": 6, &"legend": 4}
const SAMPLES := 199
const STILL_TICK := 28

class Layer extends Node2D:
	var atlas: Texture2D
	var run := {}

	func _draw() -> void:
		if atlas != null and not run.is_empty():
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), run.index, run.xy, run.ink,
				run.uv, PackedInt32Array(), PackedFloat32Array(), atlas.get_rid())

var _pose: Shape
var _layers: Array[Layer] = []
var _clock := 0.0
var _tick := -1
static var _additive: CanvasItemMaterial


static func kind(level: int, bits: Variant) -> StringName:
	# OfficalLevels.exlevel min=9/enable=1; bit 1 wins over bit 2.
	if level >= 9 and bits is int and int(bits) >= 0:
		if (int(bits) & 1) != 0:
			return &"marshal"
		if (int(bits) & 2) != 0:
			return &"legend"
	return &""


static func mount(parent: Node, profile: StringName, animate: bool) -> Node2D:
	if not PROFILES.has(profile):
		return null
	var pose := Assets.get_local(BANK + String(profile) + ".tres") as Shape
	if pose == null or pose.atlas == null or not pose.prepare(SAMPLES, PROFILES[profile], 320, false):
		return null
	var host := new() as Node2D
	host.name = "RankEmblem"
	host._pose = pose
	host.set_meta("rank_kind", profile)
	parent.add_child(host)
	if _additive == null:
		_additive = CanvasItemMaterial.new()
		_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for _i in int(PROFILES[profile]):
		var layer := Layer.new()
		layer.atlas = pose.atlas
		host.add_child(layer)
		host._layers.append(layer)
	if profile == &"legend":
		var star := Assets.get_local("original_pc/seat_rank/pub_light_star.png") as Texture2D
		if star != null:
			for i in 3:
				var node := Sprite2D.new()
				node.texture = star
				node.position = Vector2(-27 + i * 30, 30)
				host.add_child(node)
	host.set_animated(animate)
	return host


func set_animated(enabled: bool) -> void:
	var at := floori(_clock * 60.0) % (SAMPLES - 1)
	_draw_pose(at if enabled else STILL_TICK)
	set_process(enabled)


func _process(delta: float) -> void:
	_clock = fposmod(_clock + delta, _pose.duration())
	_draw_pose(floori(_clock * 60.0))


func _draw_pose(at: int) -> void:
	if at == _tick:
		return
	_tick = at
	var frame := _pose.frame(at)
	for i in _layers.size():
		var layer := _layers[i]
		layer.visible = i < frame.size()
		if not layer.visible:
			continue
		layer.run = frame[i]
		layer.material = _additive if layer.run.blend == 1 else null
		layer.queue_redraw()
