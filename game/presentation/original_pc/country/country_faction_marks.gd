extends Control
## Client-only exclusion notes; deliberately not a field on the active view/command/replay.

const Art := preload("res://appearance/local_resources.gd")
const Gray := preload("res://presentation/original_pc/player_defeat.gdshader")
const LOCAL_ART := "original_pc/country_faction_marks/"
const CAMP_KEYS := ["wei", "shu", "wu", "qun"]
const CAMP_LABELS := ["魏", "蜀", "吴", "群"]
const STRIPS := ["blue", "shu", "green", "qun"]
const FRAME := Vector2(175, 233)
const BADGE_AREA := Rect2(0, -10, 43, 47)
const SYMBOLS := [Vector2(72.5, 71.5), Vector2(142.5, 71.5),
	Vector2(72.5, 161.5), Vector2(142.5, 161.5)]
var _panel: TextureRect
var _opener: Button
var _icons: Array[TextureRect] = []
var _crosses: Array[TextureRect] = []
var _strips: Array[TextureRect] = []
var _bits := 0
var _unknown := false
var _live := false
var _allowed := false
var _complete_art := false


func _ready() -> void:
	size = FRAME
	mouse_filter = MOUSE_FILTER_IGNORE
	_opener = _button(self, "OpenFactionMarks", "排除该暗将可能的势力", BADGE_AREA)
	_opener.pressed.connect(_toggle_panel)
	_panel = _texture(self, "FactionMarkPanel", "game_figure_mark_bg")
	_panel.position = (FRAME - _panel.size) / 2
	_panel.mouse_filter = MOUSE_FILTER_STOP
	_panel.z_index = 98
	_complete_art = _panel.texture != null
	for i in CAMP_KEYS.size():
		var center: Vector2 = SYMBOLS[i] - _panel.position
		var layer := _texture(_panel, "Token_" + CAMP_KEYS[i], "game_figure_" + CAMP_KEYS[i])
		layer.position = center - layer.size / 2
		var tone := ShaderMaterial.new()
		tone.shader = Gray
		layer.material = tone
		_icons.append(layer)
		# FigureMarkDlg:200,241, Cocos bottom-left child origin + (31,10).
		var cross := _texture(_panel, "Cross_" + CAMP_KEYS[i], "pubui_chacha")
		cross.position = layer.position + Vector2(31, layer.size.y - 10) - cross.size / 2
		_crosses.append(cross)
		var hit := _button(_panel, "Exclude_" + CAMP_KEYS[i], "排除" + CAMP_LABELS[i] + "势力",
			Rect2(layer.position, layer.size))
		hit.pressed.connect(_toggle_camp.bind(i))
		var strip := _texture(self, "Strip_" + CAMP_KEYS[i], "player_gz_cntry_" + STRIPS[i])
		# Each is a trimmed piece of the same original 45x45 badge, so the
		# expanded sprite must be centered on the badge, not on the strip.
		strip.position = Vector2(BADGE_AREA.size.x / 2 - strip.size.x / 2, BADGE_AREA.position.y)
		strip.z_index = 100
		_strips.append(strip)
		_complete_art = _complete_art and layer.texture != null and cross.texture != null and strip.texture != null
	_close_panel()
	_sync()


func _button(parent: Control, id: String, label: String, area: Rect2) -> Button:
	var hit := Button.new()
	hit.name = id
	hit.accessibility_name = label
	hit.tooltip_text = label
	hit.flat = true
	hit.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled"]:
		hit.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	parent.add_child(hit)
	hit.position = area.position
	hit.size = area.size
	return hit


func _texture(parent: Control, id: String, art: String) -> TextureRect:
	var sprite := TextureRect.new()
	sprite.name = id
	sprite.mouse_filter = MOUSE_FILTER_IGNORE
	sprite.texture = Art.get_local(LOCAL_ART + art + ".png") as Texture2D
	if sprite.texture != null:
		sprite.size = sprite.texture.get_size()
	parent.add_child(sprite)
	return sprite


func observe_seat(unrevealed_peer: bool) -> void:
	_unknown = unrevealed_peer
	if not _unknown:
		_bits = 0
	_sync()


func set_context(live: bool, can_interact: bool) -> void:
	_live = live
	_allowed = can_interact
	if not _live:
		_bits = 0
	_sync()


func reset() -> void:
	_unknown = false
	set_context(false, false)


func _toggle_panel() -> void:
	if not _opener.is_visible_in_tree():
		return
	if _panel.visible:
		_close_panel()
	else:
		_panel.show()
		set_process_input(true)


func _close_panel() -> void:
	_panel.hide()
	set_process_input(false)


func _toggle_camp(index: int) -> void:
	if not _panel.is_visible_in_tree() or not _allowed:
		return
	_bits ^= 1 << index
	_sync()


func _sync() -> void:
	var active := _complete_art and _unknown and _live
	_opener.visible = active and _allowed
	if not _opener.visible:
		_close_panel()
	for i in CAMP_KEYS.size():
		var excluded := (_bits & (1 << i)) != 0
		_strips[i].visible = active and excluded
		_crosses[i].visible = excluded
		(_icons[i].material as ShaderMaterial).set_shader_parameter(&"defeated", excluded)
		var label: String = ("取消排除" if excluded else "排除") + String(CAMP_LABELS[i]) + "势力"
		var hit := _panel.get_node("Exclude_" + CAMP_KEYS[i]) as Button
		hit.accessibility_name = label
		hit.tooltip_text = label


func _input(event: InputEvent) -> void:
	if not _panel.is_visible_in_tree():
		_close_panel()
		return
	if event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed and not event.echo:
		_close_panel()
		_opener.grab_focus()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		# Empty background closes without taking another seat's/card's input.
		if not Rect2(_panel.position, _panel.size).has_point(local) and not BADGE_AREA.has_point(local):
			_close_panel()
