extends Control
## One optional rig over the same selected skin's still, never a different skin.
const PC := preload("res://appearance/pc_skin_catalog.gd")
const Motion := preload("res://appearance/motion_library.gd")
const Forms := preload("res://appearance/pc_skill_portraits.gd")
const FormPlayer := preload("res://appearance/pc_skill_spine_portrait.gd")
const Sampled := preload("res://presentation/dynamic_portrait.gd")
const Native := preload("res://presentation/original_pc/table/standard_skin_portrait.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const Prefs := preload("res://application/client_preferences.gd")

var _fallback: TextureRect
var _hero := ""
var _skin := ""
var _rig: Control
var _ticket := 0
var _attempted := false
var _rail: ScrollContainer
var _faction := ""

static func attach(fallback: TextureRect) -> Control:
	var node: Control = load("res://presentation/original_pc/table/skin_motion_preview.gd").new()
	node.name = "SkinMotionPreview"
	node._fallback = fallback
	fallback.add_child(node)
	node.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return node

static func bind_card(fallback: TextureRect, hero: String, skin: String,
		rail: ScrollContainer, faction: String) -> void:
	if not Motion.can_present(hero, skin): return
	var node := attach(fallback)
	node._rail = rail
	node._faction = faction
	rail.get_h_scroll_bar().value_changed.connect(node._scroll_changed)
	rail.resized.connect(node._refresh)
	fallback.item_rect_changed.connect(node._refresh)
	node.present.call_deferred(hero, skin)


func _scroll_changed(_value: float) -> void:
	_refresh.call_deferred()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	visibility_changed.connect(_refresh)
	resized.connect(_place)
	Prefs.live().motion_changed.connect(_refresh)

func present(hero: String, skin: String) -> void:
	if hero == _hero and skin == _skin: return
	_clear()
	_hero = hero
	_skin = skin
	_refresh()

func _wanted() -> bool:
	return is_inside_tree() and is_visible_in_tree() and Prefs.live().motion == "full" \
		and (not is_instance_valid(_rail) or _rail.get_global_rect().intersects(_fallback.get_global_rect()))

func _refresh() -> void:
	if not _wanted():
		_clear()
		return
	if _attempted or not Motion.can_present(_hero, _skin): return
	_attempted = true
	var source := Forms.motion_for(PC.canonical(_hero), _skin)
	if source != null:
		var parts: PackedStringArray = source.parts(0)
		if not parts.is_empty():
			Loads.live().prepare(parts, _mount_form.bind(source, parts.size(), _ticket))
		return
	var path := Motion.clip_path(_hero, _skin)
	if not path.is_empty():
		Loads.live().prepare(PackedStringArray([path]), _mount_sampled.bind(path, _ticket))
	else:
		_mount_standard.call_deferred(_ticket)

func _current(ticket: int) -> bool:
	return _wanted() and ticket == _ticket

func _mount_form(art: Dictionary, source: GDScript, count: int, ticket: int) -> void:
	if not _current(ticket) or art.size() != count: return
	var rig: FormPlayer = source.new()
	if not rig.build(0):
		rig.free()
		return
	_mount(rig)

func _mount_sampled(art: Dictionary, path: String, ticket: int) -> void:
	if not _current(ticket): return
	var clip := Motion.as_clip(art.get(path), _hero, _skin)
	if clip == null: return
	var rig := Sampled.new()
	_mount(rig)
	rig.set_motion(clip)

func _mount_standard(ticket: int) -> void:
	if not _current(ticket): return
	var rig := Native.new()
	if not rig.build(_hero, _skin, _faction):
		rig.free()
		return
	_mount(rig)
	rig.playback_failed.connect(func() -> void:
		if _rig == rig: _fallback.self_modulate.a = 1.0)

func _mount(rig: Control) -> void:
	rig.name = "SelectedSkinMotion"
	_rig = rig
	add_child(rig)
	_place()
	_fallback.self_modulate.a = 0.0

func _place() -> void:
	if not is_instance_valid(_rig): return
	if _rig is FormPlayer:
		var extent := Vector2(FormPlayer.EXTENT)
		var zoom := minf(size.x / extent.x, size.y / extent.y)
		_rig.position = (size - extent * zoom) * 0.5
		_rig.scale = Vector2.ONE * zoom
	else:
		_rig.size = size

func _clear() -> void:
	_ticket += 1
	_attempted = false
	if is_instance_valid(_rig):
		remove_child(_rig)
		_rig.queue_free()
		_rig = null
	if is_instance_valid(_fallback): _fallback.self_modulate.a = 1.0
