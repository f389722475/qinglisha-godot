extends RefCounted

const ROOT := "res://assets/local/"
const INK := Color("#e9e4d5")
const SUB := Color("#aebbb2")
const GOLD := Color("#efcc86")
const JADE := Color("#97d1bb")
const ERROR := Color("#e9a393")
const LINE := Color("#435850")
const BODY := Color("#10201fe6")
const DEEP := Color("#101b1bef")

static var _cache: Dictionary = {}

static func asset(relative: String) -> Resource:
	if not _cache.has(relative):
		var path := ROOT + relative
		_cache[relative] = load(path) if ResourceLoader.exists(path) else null
	return _cache[relative]


static func base_theme() -> Theme:
	var result := Theme.new()
	result.default_font = asset("font/main.ttf") as Font
	result.default_font_size = 16
	result.set_color("font_color", "Label", INK)
	result.set_color("font_color", "RichTextLabel", SUB)
	result.set_color("font_color", "LineEdit", INK)
	result.set_color("font_placeholder_color", "LineEdit", SUB)
	result.set_stylebox("normal", "LineEdit", box(Color("#132423"), LINE, 6, 11))
	result.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, JADE, 6, 9, 2))
	result.set_stylebox("panel", "PanelContainer", box(BODY, LINE, 12))
	return result


static func box(
	bg: Color, edge: Color = Color.TRANSPARENT, radius: int = 8, inset: int = 0, weight: int = 1
) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = bg
	result.border_color = edge
	result.set_corner_radius_all(radius)
	result.set_border_width_all(weight)
	result.content_margin_left = inset
	result.content_margin_right = inset
	result.content_margin_top = inset
	result.content_margin_bottom = inset
	return result


static func button(label: String, key: String, primary: bool = false) -> Button:
	var b := Button.new()
	b.name = key
	b.text = label
	b.custom_minimum_size.y = 38
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	style_button(b, primary)
	return b


static func handkill_button(caption: String, key: String, dimensions: Vector2, variation: StringName,
		glyph: Texture2D = null, glyph_width: int = 0) -> Button:
	var b := Button.new()
	b.name = key
	b.theme_type_variation = variation
	b.text = caption if glyph == null else ""
	b.custom_minimum_size = dimensions
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if glyph != null:
		b.icon = glyph
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", glyph_width)
		b.tooltip_text = caption
	return b


static func style_button(b: Button, primary: bool = false, active: bool = false) -> void:
	var bg := Color("#d6b16c") if primary else Color("#203733")
	var hot := Color("#efd197") if primary else Color("#2e4a43")
	var edge := Color("#f0d298") if primary else LINE
	var ink := Color("#211b12") if primary else INK
	if active and not primary:
		bg = Color("#2d4c41")
		edge = GOLD
	b.add_theme_stylebox_override("normal", box(bg, edge, 8, 10))
	b.add_theme_stylebox_override("hover", box(hot, GOLD if active else edge, 8, 10))
	b.add_theme_stylebox_override("pressed", box(bg.darkened(0.20), edge, 8, 10))
	b.add_theme_stylebox_override("disabled", box(Color("#172523"), Color("#293935"), 8, 10))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, JADE, 8, 8, 2))
	b.add_theme_color_override("font_color", ink)
	b.add_theme_color_override("font_hover_color", ink)
	b.add_theme_color_override("font_pressed_color", ink)
	b.add_theme_color_override("font_focus_color", ink)
	b.add_theme_color_override("font_disabled_color", Color("#83928b"))


static func label(text: String, size: int = 16, ink: Color = INK) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", ink)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func texture(path: String, minimum: Vector2 = Vector2.ZERO, crop: bool = false) -> TextureRect:
	var node := TextureRect.new()
	node.texture = asset(path) as Texture2D
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if crop else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.custom_minimum_size = minimum
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func margins(h: int, v: int) -> MarginContainer:
	var node := MarginContainer.new()
	node.add_theme_constant_override("margin_left", h)
	node.add_theme_constant_override("margin_right", h)
	node.add_theme_constant_override("margin_top", v)
	node.add_theme_constant_override("margin_bottom", v)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func vbox(gap: int) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.add_theme_constant_override("separation", gap)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func hbox(gap: int) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.add_theme_constant_override("separation", gap)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func fit(node: Control, parent: Control) -> void:
	parent.add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


static func role_color(role: String) -> Color:
	match role:
		"zhu": return GOLD
		"zhong": return JADE
		"fan": return ERROR
		"nei": return Color("#c8addc")
	return SUB

