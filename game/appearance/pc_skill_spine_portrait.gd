extends TextureRect
## DynamicSkinView type 3: clipped background/figure and a separate attack rig.
signal authored_cue(cue: StringName)
signal authored_shake
signal attack_canceled
const Rig := preload("res://appearance/pc_spine36.gd")
const EXTENT := Vector2i(139, 240)
const STENCIL := "res://assets/local/original_pc/spine36/cuifu/mask.png"
const STENCIL_SHADER := preload("res://appearance/pc_cuifu_stencil.gdshader")
const HEAD_ROOT := "res://assets/local/original_pc/spine36/headframes/skin_dynamic_tittle"
const PACKED := preload("res://appearance/pc_packed_sprite.gdshader")

var form := 0
var surface: SubViewport
var figure: Rig
var backdrop: Rig
var elapsed := 0.0
var figure_track := "DaiJi"
var _figure_one_shot := false
var _special_track := ""
var _figure_path := ""
var _named_skin := ""
var _attack_track := ""
var _attack_zoom := 1.0
var _attack_range := Vector4.ZERO # Original minimum room: top, bottom, left, right.
var _attack: Rig
var _attack_clip: Node2D
var _attack_active := false
var _attack_return: Tween
var _return_offset := Vector2.ZERO


static func available(figure_stem: String, head: String) -> bool:
	return FileAccess.file_exists(figure_stem + ".atlas") and ResourceLoader.exists(STENCIL, "Texture2D") \
			and ResourceLoader.exists(HEAD_ROOT + head + ".png", "Texture2D")


func build(_at: int) -> bool:
	return false


func switch_form(_at: int) -> bool:
	return false


func build_layers(at: int, background_path: String, figure_path: String, head: String,
		offset: Vector2, zoom: float, rotation_degrees: float, skin := "",
		profile := {}) -> bool:
	if surface != null or not available(figure_path, head): return false
	form = at
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = EXPAND_IGNORE_SIZE
	size = Vector2(EXTENT)
	var stencil := ShaderMaterial.new()
	stencil.shader = STENCIL_SHADER
	stencil.set_shader_parameter("stencil", load(STENCIL))
	material = stencil
	surface = SubViewport.new()
	surface.transparent_bg = true
	surface.disable_3d = true
	surface.size = EXTENT * 2
	surface.size_2d_override = EXTENT
	surface.size_2d_override_stretch = true
	surface.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(surface)
	backdrop = _make(background_path, "BeiJing", offset, zoom, rotation_degrees)
	figure = _make(figure_path, "DaiJi", offset, zoom, rotation_degrees, skin)
	if backdrop.state == null or figure.state == null: return false
	_figure_path = figure_path
	_named_skin = skin
	_attack_zoom = profile.get("attack_zoom", zoom)
	_attack_range = profile.get("min_show_range", Vector4.ZERO)
	if figure.supports_track_events():
		_attack_track = profile.get("attack", "")
		_special_track = profile.get("special", "")
		_play_figure_one_shot(profile.get("entry", ""))
	texture = surface.get_texture()
	add_child(make_head_frame(head))
	visibility_changed.connect(_activity)
	_activity()
	return true


static func make_head_frame(head: String) -> Sprite2D:
	var path := HEAD_ROOT + head + ".png"
	var trim := Sprite2D.new()
	trim.name = "PCDynamicHeadFrame"
	trim.texture = load(path) if ResourceLoader.exists(path, "Texture2D") else null
	trim.centered = false
	trim.position = Vector2(EXTENT.x * 0.5 - 12 - 86, -5)
	trim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var frame_paint := ShaderMaterial.new()
	frame_paint.shader = PACKED
	trim.material = frame_paint
	return trim


func _make(path: String, track: String, offset: Vector2, zoom: float, degrees: float, skin := "") -> Rig:
	var rig := Rig.new()
	rig.name = track
	surface.add_child(rig)
	# Clip center plus each child center, then the named skin's offset.
	rig.position = Vector2(EXTENT.x, 0) + offset
	rig.scale = Vector2.ONE * zoom
	rig.rotation = deg_to_rad(degrees)
	if not rig.open_effect(path, track, true, skin): rig.state = null
	return rig


func switch_named_skin(skin: String) -> bool:
	if figure == null or not figure.switch_skin(skin):
		return false
	_named_skin = skin
	if is_instance_valid(_attack) and not _attack.switch_skin(skin):
		cancel_attack()
		_attack.queue_free()
		_attack = null
	return true


# Source bounds checks are against the full table, not the portrait stencil.
static func attack_origin(anchor: Vector2, room: Rect2, need: Vector4) -> Vector2:
	if need == Vector4.ZERO:
		return anchor
	var local := anchor - room.position
	if local.x < need.z:
		local.x = need.z
	elif room.size.x - local.x < need.w:
		local.x = room.size.x - need.w
	if room.size.y - local.y < need.y:
		local.y = room.size.y - need.y
	elif local.y < need.x:
		local.y = need.x
	return local + room.position


func attach_attack_clip(layer: Control) -> void:
	if _attack_track.is_empty() or not is_instance_valid(layer) or is_instance_valid(_attack_clip):
		return
	# As in DynamicSkinView:505–516, register the clip at face creation.
	# Visibility changes on attack, not its sibling order among other faces.
	_attack_clip = Node2D.new()
	_attack_clip.name = "DynamicSkinClip"
	layer.add_child(_attack_clip)


func play_attack(layer: Control, anchor: Vector2, offset: Vector2, unit: float) -> bool:
	if _attack_track.is_empty() or _attack_active or not is_visible_in_tree():
		return false
	attach_attack_clip(layer)
	if not is_instance_valid(_attack_clip):
		return false
	if not is_instance_valid(_attack):
		_attack = Rig.new()
		_attack.name = "PCDynamicSkinAttack"
		_attack.hide()
		_attack_clip.add_child(_attack)
		if not _attack.open_effect(_figure_path, _attack_track, false, _named_skin):
			_attack.queue_free()
			_attack = null
			return false
	elif not _attack.play_track(_attack_track, false):
		return false
	_attack.scale = Vector2.ONE * (_attack_zoom * unit)
	_attack.position = attack_origin(anchor + offset, Rect2(Vector2.ZERO, layer.size), _attack_range * unit)
	_attack_active = true
	_return_to_idle() # Native resets DaiJi before hiding the body (DynamicSkinView:1210).
	figure.hide()
	_attack.show()
	_return_offset = offset
	_consume_attack()
	return true


func play_special() -> bool:
	# DynamicSkinView:1317–1355: a body-only one-shot from a skill announcement.
	if _attack_active or not is_visible_in_tree():
		return false
	return _play_figure_one_shot(_special_track)


func _play_figure_one_shot(track: String) -> bool:
	if track.is_empty() or not figure.play_track(track, false):
		return false
	_figure_one_shot = true
	figure_track = track
	return true


func cancel_attack() -> void:
	if not _attack_active:
		return
	_finish_attack()
	attack_canceled.emit()


func _finish_attack() -> void:
	_attack_active = false
	_attack.hide()
	if _attack_return != null:
		_attack_return.kill()
		_attack_return = null
	figure.show()
	_return_to_idle()


func _return_to_idle() -> void:
	_figure_one_shot = false
	figure.play_track("DaiJi", true)
	figure_track = "DaiJi"


func _consume_attack() -> void:
	for event: Array in _attack.take_track_events():
		if event[0] == "complete":
			_finish_attack()
			return
		match event[1]:
			"PlayAudio":
				if not String(event[5]).is_empty():
					authored_cue.emit(StringName(event[5]))
			"ShakeScreen":
				# Keep the original exact name (85102's ShakeScree is not this event).
				authored_shake.emit()
			"GuiWei":
				# MoveBy over .25s from DynamicSkinView:1249, not the event's float field.
				if _attack_return != null: _attack_return.kill()
				_attack_return = create_tween()
				_attack_return.tween_property(_attack, ^"position", _attack.position - _return_offset, 0.25)
			"ZheZhao":
				_attack.hide()
				figure.show()


func _activity() -> void:
	var shown := is_visible_in_tree()
	if not shown:
		cancel_attack()
	surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS if shown else SubViewport.UPDATE_DISABLED
	set_process(shown)


func _exit_tree() -> void:
	if _attack_return != null:
		_attack_return.kill()
		_attack_return = null
	if is_instance_valid(_attack_clip):
		_attack_clip.hide()
		_attack_clip.queue_free()
	_attack_clip = null
	_attack = null
	_attack_active = false


func _process(dt: float) -> void:
	if not (backdrop.advance(dt) and figure.advance(dt)):
		hide()
		return
	elapsed += dt
	if _figure_one_shot:
		for event: Array in figure.take_track_events():
			if event[0] == "complete":
				_return_to_idle()
				break
	if _attack_active:
		if _attack.advance(dt):
			_consume_attack()
		else:
			cancel_attack()
