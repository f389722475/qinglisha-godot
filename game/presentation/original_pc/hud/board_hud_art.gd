extends RefCounted
## Shared, locally derived art for the original PC information overlays.

const Atlas := preload("res://assets/local/original_pc/board_hud/board_atlas.gd")
const U := preload("res://presentation/original_pc/layout.gd")
const FONT := preload("res://assets/local/original_pc/player/wenq.ttf")
const INK := Color("#fff0da")
const OUTLINE := Color("#382e25")
const GOLD := Color("#e2c79e")
const MUTED := Color("#b8a58e")
const DIM := Color(0, 0, 0, 120.0 / 255.0)
static var _textures: Dictionary[StringName, AtlasTexture] = {}
static var _overlay_font: FontFile


static func texture(key: StringName) -> AtlasTexture:
	if not _textures.has(key):
		var art := AtlasTexture.new()
		art.atlas = Atlas.TEXTURE
		art.region = Rect2(Atlas.REGIONS[key])
		art.filter_clip = true
		_textures[key] = art
	return _textures[key]


static func seat_portrait(hero: String, visible_art: Texture2D, stock: Texture2D) -> Texture2D:
	var key := StringName("hero_" + hero)
	# A skin override remains the static presentation already chosen by the
	# player. For a stock pose use the actual source close-up, not a chest crop.
	if Atlas.REGIONS.has(key) and visible_art == stock:
		return texture(key)
	if visible_art == null:
		return null
	var crop := AtlasTexture.new()
	crop.atlas = visible_art
	var extent := visible_art.get_size()
	var square := minf(extent.x, extent.y)
	crop.region = Rect2((extent.x - square) * 0.5, 0.0, square, square)
	crop.filter_clip = true
	return crop


static func style(key: StringName, margin := 0.0, tint := Color.WHITE) -> StyleBoxTexture:
	var skin := StyleBoxTexture.new()
	skin.texture = texture(key)
	skin.set_texture_margin_all(margin)
	skin.set_content_margin_all(0)
	skin.modulate_color = tint
	return skin


static func caption(word: String, points: int, ink: Color = INK) -> Label:
	var label := Label.new()
	label.text = word
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override(&"font", FONT)
	label.add_theme_font_size_override(&"font_size", points)
	label.add_theme_color_override(&"font_color", ink)
	return label


static func overlay_font() -> FontFile:
	# Overlay geometry is already specified in rendered pixels. Do not
	# rasterize that same font again at the smaller Window stretch scale.
	if _overlay_font == null:
		_overlay_font = FONT.duplicate() as FontFile
		_overlay_font.oversampling = 1.0
	return _overlay_font


static func overlay_caption(word: String, points: int, ink: Color = INK) -> Label:
	var label := caption(word, points, ink)
	label.add_theme_font_override(&"font", overlay_font())
	return label


static func icon(key: StringName) -> TextureRect:
	var node := TextureRect.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.texture = texture(key)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return node


static func focus_style() -> StyleBoxFlat:
	return U.box(Color.TRANSPARENT, Color("#d4b682cf"), 5)


static func style_close(button: Button) -> void:
	button.text = ""
	button.tooltip_text = "关闭"
	button.accessibility_name = "关闭"
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2.ZERO
	button.remove_meta("chrome_button")
	button.remove_meta("ui_font")
	for key in [&"normal", &"hover", &"pressed", &"disabled"]:
		button.add_theme_stylebox_override(key, StyleBoxEmpty.new())
	button.add_theme_stylebox_override(&"focus", focus_style())
	var mark := icon(&"close")
	U.fit(mark, button)
	mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	mark.offset_left = -11
	mark.offset_right = 11
	mark.offset_top = -11
	mark.offset_bottom = 11
