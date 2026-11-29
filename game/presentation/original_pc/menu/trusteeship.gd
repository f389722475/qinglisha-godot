extends Button
## UITrusteeship.lua L85–147: bottom-aligned nine-slice, title art and three dots.
## This widget has no game state, network protocol or turn timer of its own.

const Local := preload("res://appearance/local_resources.gd")
const FONT := preload("res://assets/local/original_pc/player/wenq.ttf")
const FRAME := Vector2(440.0, 190.0)
const CYCLE := 2.2
const FADE := 0.1
const TIP := "点击此区域取消托管"

var available := false
var _elapsed := 0.0
var _dots: Array[TextureRect] = []


func _ready() -> void:
	hide()
	set_process(false)
	var plate := _art("bg")
	var title := _art("txt")
	var dot := _art("dot")
	available = plate != null and title != null and dot != null
	if not available:
		return # The table retains the ordinary cancel button on incomplete installs.

	var panel := StyleBoxTexture.new()
	panel.texture = plate
	for edge in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		panel.set_texture_margin(edge, (plate.get_width() if edge in [SIDE_LEFT, SIDE_RIGHT] else plate.get_height()) / 3.0)
		panel.set_content_margin(edge, 0.0)
	for style in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		add_theme_stylebox_override(style, panel)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Color("#ccb13d")
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(4)
	add_theme_stylebox_override(&"focus", focus)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	mouse_force_pass_scroll_events = false
	accessibility_name = "取消托管"
	accessibility_description = TIP
	size = FRAME

	# Lua coordinates run upward; place by the same center measured from the bottom.
	var headline := _sprite(title, "TrusteeshipTitle", Vector2(FRAME.x * 0.5 - 15.0, FRAME.y * 0.5 - 40.0) - title.get_size() * 0.5)
	for i in 3:
		_dots.append(_sprite(dot, "TrusteeshipDot%d" % (i + 1),
			Vector2(title.get_width() - 11.0 + i * 19.0, title.get_height() - dot.get_height()), headline))
	var tip := Label.new()
	tip.name = "TrusteeshipCaption"
	tip.text = TIP
	tip.mouse_filter = MOUSE_FILTER_IGNORE
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	tip.add_theme_font_override(&"font", FONT)
	tip.add_theme_font_size_override(&"font_size", 22)
	tip.add_theme_color_override(&"font_color", Color("#ccb13d"))
	tip.size = Vector2(FRAME.x, FRAME.y - 10.0)
	add_child(tip)


func arrange(canvas: Vector2) -> void:
	if canvas.x <= 0.0 or canvas.y <= 0.0:
		return
	# Keep the source art and bottom edge, but center the Godot panel and
	# its click target instead of copying the PC's proportional left inset.
	var ratio := minf(1.0, minf(canvas.x / FRAME.x, canvas.y / FRAME.y))
	var drawn := FRAME * ratio
	scale = Vector2.ONE * ratio
	position = Vector2((canvas.x - drawn.x) * 0.5, canvas.y - drawn.y)


func present(active: bool, covered: bool, motion: String) -> void:
	if not available:
		return
	var running := active and not covered and motion == "full"
	if not active:
		_elapsed = 0.0
	visible = active and not covered
	set_process(running)
	if running:
		_update_dots()
	elif motion != "full":
		for dot in _dots:
			dot.modulate.a = 1.0


func _process(delta: float) -> void:
	_elapsed = fposmod(_elapsed + delta, CYCLE)
	_update_dots()


func _update_dots() -> void:
	for i in _dots.size():
		_dots[i].modulate.a = clampf((_elapsed - (i + 1) * 0.2) / FADE, 0.0, 1.0)


func _art(suffix: String) -> Texture2D:
	return Local.get_local("original_pc/menu/game_tuoguan_%s.png" % suffix) as Texture2D


func _sprite(art: Texture2D, node_name: String, at: Vector2, parent: Control = null) -> TextureRect:
	var sprite := TextureRect.new()
	sprite.name = node_name
	sprite.texture = art
	sprite.position = at
	sprite.mouse_filter = MOUSE_FILTER_IGNORE
	(parent if parent != null else self).add_child(sprite)
	return sprite
