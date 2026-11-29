extends Control
## Responsive playback of pre-sampled portrait geometry. No per-frame scene rebuilding.

const Clip := preload("res://appearance/motion_clip.gd")

class DrawRun extends Node2D:
	var _atlas: Texture2D
	var _layout: Dictionary
	var _sample: Dictionary

	func assign(atlas: Texture2D, layout: Dictionary, sample: Dictionary, blend: CanvasItemMaterial) -> void:
		_atlas = atlas
		_layout = layout
		_sample = sample
		if material != blend:
			material = blend
		show()
		queue_redraw()

	func _draw() -> void:
		if _atlas != null:
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _layout.triangles,
				_sample.points, _sample.colors, _layout.uv, PackedInt32Array(), PackedFloat32Array(), _atlas.get_rid())

## Collection viewer fits all authored artwork, not the cropped battle thumbnail.
var full_art_view := false
var _reference := Vector2.ZERO
var _art_bounds := Rect2()
var _clip: Clip
var _layers: Array[Node2D] = []
var _indices := PackedInt32Array()
var _clock := 0.0
var _playback_enabled := true
var _additive := CanvasItemMaterial.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	resized.connect(_place_layers)
	visibility_changed.connect(_update_activity)
	_update_activity()


func set_motion(clip: Clip) -> void:
	if clip == _clip:
		return
	for layer in _layers:
		remove_child(layer)
		layer.queue_free()
	_layers.clear()
	_clip = clip
	_clock = 0.0
	if _clip != null:
		if full_art_view: _measure_art()
		for track in _clip.tracks:
			var layer := Node2D.new()
			layer.name = "Track" + str(_layers.size())
			add_child(layer)
			_layers.append(layer)
			for i in range(int(track.max_runs)):
				var run := DrawRun.new()
				run.name = "Run%d" % i
				layer.add_child(run)
	_indices.resize(_layers.size())
	_indices.fill(-1)
	_place_layers()
	_sample()
	_update_activity()


func set_playback_enabled(enabled: bool) -> void:
	_playback_enabled = enabled
	_update_activity()


func _update_activity() -> void:
	set_process(_playback_enabled and _clip != null and is_visible_in_tree())


func _place_layers() -> void:
	if _clip == null:
		return
	var full := full_art_view and _art_bounds.has_area()
	var ratio := minf(size.x/_art_bounds.size.x,size.y/_art_bounds.size.y) if full else 0.0
	for i in range(_layers.size()):
		var track: Dictionary = _clip.tracks[i]
		if full:
			_layers[i].position = size*0.5 + (_reference*(track.anchor as Vector2)-_art_bounds.get_center())*ratio
			_layers[i].scale = Vector2.ONE * ratio * float(track.scale)
		else:
			_layers[i].position = size * (track.anchor as Vector2)
			_layers[i].scale = Vector2.ONE * size.y / _clip.reference_height * float(track.scale)


func _measure_art() -> void:
	_reference = Vector2(139.0/240.0,1.0)*_clip.reference_height
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for track: Dictionary in _clip.tracks:
		var anchor: Vector2 = _reference*(track.anchor as Vector2)
		var factor := float(track.scale)
		for frame: Array in track.frames:
			for run: Dictionary in frame:
				for xy: Vector2 in run.points:
					var p := anchor+xy*factor
					lo = lo.min(p)
					hi = hi.max(p)
	_art_bounds = Rect2(lo,hi-lo) if lo.is_finite() and hi.is_finite() else Rect2()


func _process(delta: float) -> void:
	_clock += delta
	_sample()


func _sample() -> void:
	for i in range(_layers.size()):
		var track: Dictionary = _clip.tracks[i]
		var count: int = track.frames.size()
		var time := fposmod(_clock, float(track.duration))
		var index := clampi(floori(time * count / float(track.duration)), 0, count - 1)
		if _indices[i] == index:
			continue
		_indices[i] = index
		var frame: Array = track.frames[index]
		var layer := _layers[i]
		for slot in range(layer.get_child_count()):
			var run := layer.get_child(slot) as DrawRun
			if slot >= frame.size():
				run.hide()
				continue
			var pose: Dictionary = frame[slot]
			var layout: Dictionary = track.layouts[pose.layout]
			var atlas:Texture2D=track.pages[int(layout.page)] if track.has("pages") else track.atlas
			run.assign(atlas, layout, pose, _additive if layout.blend == 1 else null)
