extends Node2D
## PlayCardUI:219–265,267–283 and 1604–1641. Draw the real skin and
## Spine below the tile's printed rank/suit and accessibility chrome.
const Rig := preload("res://appearance/pc_spine36.gd")
const SIZE := Vector2(136,182)
const PIVOT := Vector2(68,87) # Cocos center +4 on its upward Y axis.
var _art: Texture2D
var _idle: Rig
var _marked: Rig
var _black := false
var _selected := false
var _black_selection := false


func build(style: String, art: Texture2D) -> bool:
	var gold := style == "1001"
	_black = not gold
	_idle = _mount("NativeCardIdle","xunhuanguang" if gold else "SS_heijinka","xunhuanguang" if gold else "play1")
	if _idle == null: return false
	_art = art
	show_behind_parent = true
	visibility_changed.connect(_sync_activity)
	_sync_activity()
	queue_redraw()
	return true


func present_selected(wanted: bool) -> void:
	if wanted == _selected: return
	_selected = wanted
	if _black:
		# Native play1 is an intentionally empty resting pose. Only the
		# selected state runs play2 (PlayCardUI:1305 and 1322).
		_black_selection = _idle.play_track("play2" if wanted else "play1",true) and wanted
		_sync_activity()
		return
	if wanted and _marked == null:
		_marked = _mount("NativeGoldSelected","HJKP_xuanzhong","HJKP_xuanzhong")
	if is_instance_valid(_marked): _marked.visible = wanted


func _mount(id: String, file: String, play: String) -> Rig:
	var rig := Rig.new()
	rig.name = id
	if not rig.open_effect(Rig.CARD_STYLE_ROOT + file, play, true):
		rig.free()
		return null
	rig.position = center("1011" if _black else "1001")
	add_child(rig)
	return rig


func _ready() -> void:
	_sync_activity()


func _sync_activity() -> void:
	set_process(is_visible_in_tree() and _idle != null and (not _black or _selected))


func _process(dt: float) -> void:
	_idle.advance(dt)
	if _marked != null and _marked.visible:
		_marked.advance(dt)


static func center(style: String) -> Vector2:
	return PIVOT if style == "1001" else SIZE * 0.5


static func face_rect(art: Texture2D, style: String) -> Rect2:
	var extent := art.get_size()
	return Rect2(center(style) - extent * 0.5, extent)


func uses_selection_art() -> bool:
	return _selected and (_black_selection if _black else is_instance_valid(_marked) and _marked.visible)


func _draw() -> void:
	if _art != null:
		draw_texture_rect(_art, face_rect(_art, "1011" if _black else "1001"), false)

