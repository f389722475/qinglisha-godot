extends Button
## Visual only. The host owns navigation, menu state, debouncing and sound.

enum Glyph { BACK, MENU }

# GameTableController.lua:6860–6864, recovered from the local PC package.
const MENU_ROTATE_SECONDS := 0.3
const MENU_OPEN_ANGLE := 45.0

@export var return_texture: Texture2D
@export var menu_texture: Texture2D
@export var glyph := Glyph.BACK:
	set(value):
		if glyph == value:
			return
		glyph = value
		_menu_open = false
		if is_node_ready():
			_update_glyph()

@onready var _icon: Sprite2D = $Icon
@onready var _state_material: ShaderMaterial = material as ShaderMaterial
var _menu_open := false
var _rotation: Tween
var _draw_mode := -1


func _ready() -> void:
	draw.connect(_update_button_state)
	_update_glyph()


func _update_button_state() -> void:
	var state := get_draw_mode()
	if state == _draw_mode:
		return
	_draw_mode = state
	_state_material.set_shader_parameter(&"pressed_tone", state in [DRAW_PRESSED, DRAW_HOVER_PRESSED])
	_state_material.set_shader_parameter(&"disabled_tone", state == DRAW_DISABLED)


func _update_glyph() -> void:
	# The centered Sprite2D keeps the same pivot between rest and 45°.
	# Control pixel-snapping rounded the odd-sized icon's transform differently
	# at those endpoints. Input remains on the native Button.
	_icon.texture = menu_texture if glyph == Glyph.MENU else return_texture
	tooltip_text = "对局菜单" if glyph == Glyph.MENU else "返回"
	_apply_angle(false)


func set_menu_open(open: bool, animated: bool = true) -> void:
	if glyph != Glyph.MENU:
		return
	if _menu_open == open and animated:
		return
	_menu_open = open
	if is_node_ready():
		_apply_angle(animated)


func _apply_angle(animated: bool) -> void:
	if _rotation != null and _rotation.is_valid():
		_rotation.kill()
	var angle := MENU_OPEN_ANGLE if glyph == Glyph.MENU and _menu_open else 0.0
	if animated and not is_equal_approx(_icon.rotation_degrees, angle):
		_rotation = create_tween()
		_rotation.tween_property(_icon, "rotation_degrees", angle, MENU_ROTATE_SECONDS).set_trans(Tween.TRANS_LINEAR)
	else:
		_icon.rotation_degrees = angle
