extends Button

const Ink := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const DIGITS := preload("res://assets/local/original_pc/hud/cardstack.fnt")
const ART_SIZE := Vector2(53, 77)

var remaining: Label
var _label: Label
var _stack: TextureRect
var _look_font: FontVariation


func _ready() -> void:
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	tooltip_text = "查看公开牌堆数量和本模式固定牌表，不显示暗牌"
	accessibility_name = "查看牌堆"
	for key in [&"normal", &"hover", &"pressed", &"disabled"]:
		add_theme_stylebox_override(key, StyleBoxEmpty.new())
	add_theme_stylebox_override(&"focus", Ink.focus_style())
	_stack = Ink.icon(&"card_stack")
	add_child(_stack)
	var bitmap := FontVariation.new()
	bitmap.base_font = DIGITS
	bitmap.spacing_glyph = -4 # TableInfo.lua:1866
	remaining = Ink.caption("", 27)
	remaining.name = "Remaining"
	remaining.add_theme_font_override(&"font", bitmap)
	remaining.add_theme_color_override(&"font_color", Color.WHITE)
	add_child(remaining)
	_label = Ink.caption("查看", 23, Color("#e5d273"))
	_look_font = FontVariation.new()
	_look_font.base_font = Ink.FONT
	_label.add_theme_font_override(&"font", _look_font)
	_label.add_theme_color_override(&"font_outline_color", Color("#360f08"))
	add_child(_label)
	mouse_entered.connect(func() -> void: _stack.modulate = Color(1.11, 1.07, 1.0))
	mouse_exited.connect(func() -> void: _stack.modulate = Color.WHITE)


func arrange(slot: Rect2, art_unit: float) -> void:
	position = slot.position
	size = slot.size
	var left := (size.x - ART_SIZE.x * art_unit) * 0.5
	_stack.position = Vector2(left, 0)
	_stack.size = Vector2(53, 67) * art_unit
	remaining.add_theme_font_size_override(&"font_size", roundi(27 * art_unit))
	remaining.position = Vector2(0, 27 * art_unit)
	remaining.size = Vector2(size.x, 27 * art_unit)
	_label.add_theme_font_size_override(&"font_size", roundi(23 * art_unit))
	_look_font.spacing_glyph = roundi(-3.0 * art_unit) # TableInfo:1841
	_label.add_theme_constant_override(&"outline_size", maxi(1, roundi(3 * art_unit)))
	_label.position = Vector2(0, 53 * art_unit)
	_label.size = Vector2(size.x, 24 * art_unit)
