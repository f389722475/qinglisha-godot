extends RefCounted
## Shared authored geometry of UIMoveCardDlg at the PC design size.
const CANVAS := Vector2(1334, 750)
const PITCH := Vector2(146, 192)
const CONTENT_HEIGHT := 416.0
const BAND_HEIGHT := 50.0 + CONTENT_HEIGHT + 66.0 + 40.0 + 40.0
const ROW_FIRST := 128.0
const CARD_WIDTH := 136.0
const DRAG_THRESHOLD := 5.0
const Art := preload("res://assets/local/original_pc/harvest/harvest_atlas.gd")
const Band := preload("res://assets/local/original_pc/harvest/wugu_background.png")
const Rail := preload("res://assets/local/original_pc/card_library/game_skill_name_bg.png")
const FontPC := preload("res://assets/local/original_pc/player/wenq.ttf")


static func center(i: int, row: int, count: int) -> Vector2:
	return Vector2((CANVAS.x - PITCH.x * count + CARD_WIDTH) * 0.5 + PITCH.x * i, ROW_FIRST + PITCH.y * row)


static func well_texture() -> AtlasTexture:
	var well := AtlasTexture.new()
	well.atlas = Art.TEXTURE
	well.region = Art.REGIONS[&"game_skill_cardbg"]
	return well


static func picture(parent: Control, texture: Texture2D) -> TextureRect:
	var node := TextureRect.new()
	node.texture = texture
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.size = texture.get_size()
	parent.add_child(node)
	return node


static func label(parent: Control, text: String, point: int, color: Color) -> Label:
	var node := Label.new()
	node.text = text
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_override(&"font", FontPC)
	node.add_theme_font_size_override(&"font_size", point)
	node.add_theme_color_override(&"font_color", color)
	parent.add_child(node)
	return node


static func band() -> NinePatchRect:
	var node := NinePatchRect.new()
	node.texture = Band
	node.patch_margin_left = 659
	node.patch_margin_right = 674
	node.patch_margin_top = 72
	node.patch_margin_bottom = 52
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node
