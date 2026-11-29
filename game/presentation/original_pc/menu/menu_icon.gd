extends Button
## Retail makeButton: center the UNTRIMMED 107x82 word/icon over the 86x87 disc.

const DISC := preload("res://assets/local/original_pc/menu/igm_btn_bg.png")
const EMPTY := preload("res://presentation/original_pc/hand/no_button_style.tres")
const CELL := Vector2(107, 87)
var picture: Texture2D
var active := false:
	set(value):
		if active != value:
			active = value
			queue_redraw()


func _ready() -> void:
	for key in [&"normal", &"pressed", &"hover", &"hover_pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(key, EMPTY)
	mouse_force_pass_scroll_events = false
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _draw() -> void:
	var unit := minf(size.x / CELL.x, size.y / CELL.y)
	var tint := Color.WHITE
	match get_draw_mode():
		DRAW_HOVER: tint = Color(1.12, 1.10, 1.04)
		DRAW_PRESSED, DRAW_HOVER_PRESSED: tint = Color(0.82, 0.78, 0.68)
		DRAW_DISABLED: tint = Color(0.58, 0.55, 0.50)
	for art: Texture2D in [DISC, picture]:
		var span := art.get_size() * unit
		draw_texture_rect(art, Rect2((size - span) * 0.5, span), false, tint)
	if has_focus(true) or active:
		var ink := Color("#fff1ac") if has_focus(true) else Color("#d9a852")
		draw_arc(size * 0.5, DISC.get_width() * unit * 0.47, 0.0, TAU, 48, ink, maxf(1.0, unit * 2.0), true)
