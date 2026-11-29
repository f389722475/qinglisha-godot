extends Button
## Original GameButton foreground art; the host still owns choice and captions.

const Art := preload("res://presentation/original_pc/hand/hand_art.gd")
const HEIGHT := 44.0
const FONT_SIZE := 22
const PC_TONE := preload("res://presentation/original_pc/corner_tone.gdshader")
static var _disabled_ink: ShaderMaterial

var _back := &"game_btn_bg2"
var _word: StringName
var caption_font: Font = Art.FONT
var fit_caption_to_plate := false
var background_texture: Texture2D
var pressed_texture: Texture2D
var word_texture: Texture2D
var word_centered := false
var leading_texture: Texture2D


# Set paint before entering the tree, where each override would notify
# the inherited theme, invalidate shaping and enqueue container layout.
func _init() -> void:
	Art.replace_native_paint(self)


static func make_dialog_confirm(node_name: String) -> Button:
	# UIGameBaseDlg:createExtraBtn uses the dialog plate and word, not
	# the in-hand GameButton backing.
	var button := new()
	button.name = node_name
	button.background_texture = preload("res://assets/local/original_pc/avatar_cards/game_skill_confirm.png")
	button.word_texture = preload("res://assets/local/original_pc/avatar_cards/game_skill_label_confirm.png")
	button.word_centered = true
	button.accessibility_name = "确定"
	button.custom_minimum_size = button.background_texture.get_size()
	button.disabled = true
	return button


func set_art(major: bool, word: StringName) -> void:
	_back = &"game_btn_bg1" if major else &"game_btn_bg2"
	_word = word
	var nominal := Art.extent(_back)
	var minimum := nominal.x * HEIGHT / nominal.y
	if _word.is_empty():
		minimum = maxf(minimum, Art.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 21.0)
	custom_minimum_size = Vector2(ceilf(minimum), HEIGHT)
	accessibility_name = text
	tooltip_text = text
	queue_redraw()


func _draw() -> void:
	# GameButton.setEnable (PC lines 271–299): GrayFilter on plate and word,
	# not a translucent brown multiplier. Clear the material again when armed.
	if disabled and _disabled_ink == null:
		_disabled_ink = ShaderMaterial.new()
		_disabled_ink.shader = PC_TONE
		_disabled_ink.set_shader_parameter(&"disabled_tone",true)
	var expected := _disabled_ink if disabled else null
	if material != expected: material = expected
	var tint := Color.WHITE
	match get_draw_mode():
		DRAW_PRESSED, DRAW_HOVER_PRESSED: tint = Color(0.82, 0.79, 0.72, 1)
		DRAW_HOVER: tint = Color(1.10, 1.08, 1.01, 1)
	if background_texture == null:
		Art.paint(self, _back, Vector2.ZERO, size, tint)
	else:
		var is_down := get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED]
		draw_texture_rect(pressed_texture if pressed_texture != null and is_down else background_texture, Rect2(Vector2.ZERO, size), false, tint)
	var factor: float = size.y / (background_texture.get_height() if background_texture != null else Art.extent(_back).y)
	var center := size * 0.5 - Vector2(0, 0 if word_centered else 5) * factor
	var inset := 0.0
	if leading_texture != null:
		var extent := leading_texture.get_size() * size.y * 0.69 / leading_texture.get_height()
		inset = extent.x + size.y * 0.21
		draw_texture_rect(leading_texture, Rect2(Vector2(size.y * 0.11, center.y - extent.y * 0.5), extent), false, tint)
	if word_texture != null:
		var art_size := word_texture.get_size() * factor
		draw_texture_rect(word_texture, Rect2(center - art_size * 0.5, art_size), false, tint)
	elif not _word.is_empty():
		var span := Art.extent(_word) * factor
		if span.x > size.x - 6.0:
			span *= (size.x - 6.0) / span.x
		Art.paint(self, _word, center - span * 0.5, span, tint)
	else:
		var points := FONT_SIZE
		if fit_caption_to_plate:
			# Use the drawn plate's proportion; the scaled parent may
			# otherwise make a short label fuzzy inside a large hitbox.
			points = clampi(roundi((size.x - 16.0) / maxf(1.0, text.length())), FONT_SIZE, 31)
		var baseline := center.y + (caption_font.get_ascent(points) - caption_font.get_descent(points)) / 2.0
		draw_string_outline(caption_font, Vector2(inset, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, size.x - inset,
			points, 3, Color("#33251b"))
		draw_string(caption_font, Vector2(inset, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, size.x - inset,
			points, tint * Color("#f3deb1"))
	if has_focus(true):
		draw_rect(Rect2(Vector2(3, 3), size - Vector2(6, 6)), Color("#ffe8a7"), false, 1.8)
