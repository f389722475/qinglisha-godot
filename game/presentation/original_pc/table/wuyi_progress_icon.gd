extends Node2D
## 1673/925 front portrait badge. Anchor this node at (48, 25) in native frame units.
## Match/seat presentation owns event routing, including the badge's public card library.

signal badge_pressed

const PCSpine := preload("res://appearance/pc_spine36.gd")
const ROOT := PCSpine.WUYI_PROGRESS_ROOT
const STEMS := ["SSHW_MGH_yiji", "SSHW_MGH_erji", "SSHW_MGH_sanji"]
const ATLAS_ANCHORS := [Vector2(2, 2), Vector2(283, 3), Vector2(1138, 2)]
const ICONS_BY_SPELL_INDEX := [1, 3, 2, 4]
const NATIVE_HOLD := 1.0 / 30.0
const DUMMY_REGION_SIZE := 32.0
const UV_EPSILON := 0.001
const SHAPE_EPSILON := 0.00001

var _spine: Node2D
var _animated: Sprite2D
var _static: TextureButton
var _image: Texture2D
var _frame_corner: Vector2
var _atlas_size: Vector2
var _settle_seconds := -1.0
var _clickable := true


func _init() -> void:
	set_process(false)


func play_progress(index: int, animate := true) -> bool:
	clear()
	if index < 1 or index > 4:
		return false
	# Recovery receives the raw stored usedCardCnt. Live notices receive spellIndex.
	var graphic: int = ICONS_BY_SPELL_INDEX[index - 1] if animate else index
	_image = _load_texture(ROOT + "jnmb_szy_icon%d.png" % graphic)
	if _image == null:
		return false
	if not animate:
		_show_static()
		return true
	var tier := mini(index, 3) - 1
	var stem: String = ROOT + STEMS[tier]
	var sheet := _load_texture(stem + ".png")
	if sheet == null:
		clear()
		return false
	_frame_corner = ATLAS_ANCHORS[tier]
	_atlas_size = sheet.get_size()
	_spine = PCSpine.new()
	_animated = Sprite2D.new()
	_animated.texture = _image
	_animated.hide()
	add_child(_spine)
	add_child(_animated)
	_spine.pose_sampled.connect(_sync_authored_anchor)
	if not _spine.open_effect(stem, "play") or not _spine.supports_track_events() or not _animated.visible:
		clear()
		return false
	set_process(true)
	return true


func clear() -> void:
	_remove_motion()
	if is_instance_valid(_static):
		remove_child(_static)
		_static.queue_free()
	_static = null
	_image = null


func set_clickable(value: bool) -> void:
	_clickable = value
	if is_instance_valid(_static):
		_static.mouse_filter = Control.MOUSE_FILTER_STOP if value else Control.MOUSE_FILTER_IGNORE


func is_animating() -> bool:
	return is_instance_valid(_spine)


func _process(delta: float) -> void:
	advance(delta)


func advance(seconds: float) -> void:
	if not is_instance_valid(_spine) or not is_finite(seconds) or seconds < 0.0:
		return
	if _settle_seconds >= 0.0:
		_settle_seconds -= seconds
		if _settle_seconds <= 0.000001:
			_remove_motion()
			_show_static()
			return
	if not _spine.advance(seconds):
		clear()
		return
	for event: Array in _spine.take_track_events():
		# Only the selected track is in this queue; ignore authored non-completion notifications.
		if event[0] == "complete" and _settle_seconds < 0.0:
			_settle_seconds = NATIVE_HOLD


func _remove_motion() -> void:
	set_process(false)
	for node: Node2D in [_spine, _animated]:
		if is_instance_valid(node):
			remove_child(node)
			node.queue_free()
	_spine = null
	_animated = null
	_settle_seconds = -1.0


func _show_static() -> void:
	_static = TextureButton.new()
	_static.focus_mode = Control.FOCUS_NONE
	_static.mouse_filter = Control.MOUSE_FILTER_STOP
	_static.texture_normal = _image
	_static.size = _image.get_size()
	_static.position = -_static.size * 0.5
	_static.pressed.connect(_emit_badge_pressed)
	set_clickable(_clickable)
	add_child(_static)


func _emit_badge_pressed() -> void:
	badge_pressed.emit()


func _sync_authored_anchor(packet: Array, paged: bool) -> void:
	var bounds := _authored_anchor(packet, paged, _frame_corner, _atlas_size)
	_animated.visible = bounds.has_area()
	if _animated.visible:
		_animated.position = bounds.get_center()
		_animated.scale = bounds.size / DUMMY_REGION_SIZE


static func _load_texture(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null


static func _authored_anchor(packet: Array, paged: bool, uv_corner: Vector2, page_size: Vector2) -> Rect2:
	# Only the three pinned jingce assets: their 1x1 transparent "tihuantu" region
	# renders a 32x32 centered, unrotated bone quad. This is NOT a generic Spine slot API.
	var result := Rect2()
	if packet.is_empty() or not paged or page_size.x <= 0.0 or page_size.y <= 0.0:
		return result
	for run: int in range(int(packet[0])):
		var first := 1 + run * 6
		if int(packet[first + 1]) != 0:
			continue
		var vertices: PackedVector2Array = packet[first + 3]
		var uv: PackedVector2Array = packet[first + 4]
		var colors: PackedColorArray = packet[first + 5]
		for start: int in range(uv.size() - 3):
			var initial := uv[start] * page_size - uv_corner
			if initial.x < -UV_EPSILON or initial.y < -UV_EPSILON or initial.x > 1.0 + UV_EPSILON or initial.y > 1.0 + UV_EPSILON:
				continue
			var corners := {}
			for vertex: int in range(start, start + 4):
				var offset := uv[vertex] * page_size - uv_corner
				var rounded := offset.round()
				if offset.distance_to(rounded) > UV_EPSILON or not Rect2(0, 0, 2, 2).has_point(rounded):
					break
				corners[Vector2i(rounded)] = vertex
			if corners.size() != 4:
				continue
			var a: Vector2 = vertices[corners[Vector2i.ZERO]]
			var x: Vector2 = vertices[corners[Vector2i(1, 0)]] - a
			var y: Vector2 = vertices[corners[Vector2i(0, 1)]] - a
			if result.has_area() or x.x <= 0.0 or y.y <= 0.0 or absf(x.y) > SHAPE_EPSILON or absf(y.x) > SHAPE_EPSILON:
				return Rect2()
			if not vertices[corners[Vector2i.ONE]].is_equal_approx(a + x + y):
				return Rect2()
			for vertex: int in corners.values():
				if not colors[vertex].is_equal_approx(Color.WHITE):
					return Rect2()
			result = Rect2(a, Vector2(x.x, y.y))
	return result
