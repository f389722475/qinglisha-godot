extends Control
## DynamicSkinView:45–59,418–419: native figure/backdrop in a clipped portrait.
## Optional packs are copied from the pinned local PC cache, not downloaded.
const PC := preload("res://appearance/pc_skin_catalog.gd")
const Spine := preload("res://appearance/pc_spine36.gd")
const Profile := preload("res://content/pc_hero_batch01.gd")
const Form := preload("res://appearance/pc_skill_spine_portrait.gd")
const Dressing := preload("res://appearance/pc_cuifu_portrait.gd")
const EXTENT := Vector2(Form.EXTENT)
signal playback_failed
var _canvas: Control
var _surface: SubViewport
var _portrait: TextureRect
var _head: Sprite2D
var _figure: Spine
var _background: Spine
var elapsed := 0.0
var failed := false

func build(hero: String, skin: String, faction := "", fullscreen := false) -> bool:
	var path := PC.standard_pack_path(hero, skin)
	if path.is_empty(): return false
	var cfg := PC.lookup(hero, skin)
	var point: Array = cfg.get("offset", [])
	var zoom := float(cfg.get("scale", 0.0))
	if point.size() != 2 or zoom <= 0.0: return false
	var archive := ZIPReader.new()
	if archive.open(path) != OK: return false
	_canvas = Control.new()
	_surface = SubViewport.new()
	_surface.transparent_bg = true
	_surface.disable_3d = true
	_surface.size = Form.EXTENT * 2
	_surface.size_2d_override = Form.EXTENT
	_surface.size_2d_override_stretch = true
	_surface.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_canvas.add_child(_surface)
	var prefix := path.get_file().get_basename() + "/"
	_background = Spine.new()
	_figure = Spine.new()
	_surface.add_child(_background)
	_surface.add_child(_figure)
	var opened := (_background.open_standard_skin(archive, prefix, "BeiJing", "BeiJing")
		and _figure.open_standard_skin(archive, prefix, "XingXiang", "DaiJi"))
	archive.close()
	if not opened:
		_canvas.free()
		return false
	mouse_filter = MOUSE_FILTER_IGNORE
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	add_child(_canvas)
	_canvas.mouse_filter = MOUSE_FILTER_IGNORE
	_canvas.size = EXTENT
	_portrait = TextureRect.new()
	_portrait.name = "PCDynamicPortraitStencil"
	_portrait.mouse_filter = MOUSE_FILTER_IGNORE
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.size = EXTENT
	_portrait.texture = _surface.get_texture()
	_canvas.add_child(_portrait)
	if not fullscreen:
		var stencil := ShaderMaterial.new()
		stencil.shader = Form.STENCIL_SHADER
		stencil.set_shader_parameter("stencil", load(Form.STENCIL))
		_portrait.material = stencil
		var camp := faction if not faction.is_empty() else str(Profile.profile(PC.canonical(hero)).get("faction", ""))
		_head = Form.make_head_frame(str(Dressing.FRAME_INDEX.get(camp, "0")))
		_canvas.add_child(_head)
	for rig in [_background, _figure]:
		rig.position = Vector2(EXTENT.x + float(point[0]), -float(point[1]))
		rig.scale = Vector2.ONE * zoom
	resized.connect(_place)
	visibility_changed.connect(_activity)
	_place()
	_activity()
	return true

func _place() -> void:
	var fit := minf(size.x/EXTENT.x, size.y/EXTENT.y)
	_canvas.scale = Vector2.ONE * fit
	_canvas.position = (size - EXTENT * fit) * 0.5

func _activity() -> void:
	var playing := not failed and is_visible_in_tree() and is_instance_valid(_figure)
	set_process(playing)
	_surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS if playing else SubViewport.UPDATE_DISABLED

func _process(delta: float) -> void:
	elapsed += delta
	if (_background.duration > 0.0 and not _background.advance(delta)) or not _figure.advance(delta):
		failed = true
		hide()
		playback_failed.emit()
