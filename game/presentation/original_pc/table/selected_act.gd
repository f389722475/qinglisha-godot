extends RefCounted
## Retail SelectedAct's ordinary text buttons (not GameButton's confirm/cancel art).
const Art := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const ROOT := "res://assets/local/original_pc/selected_act/"
const BEISHUI_ROOT := "res://assets/local/original_pc/shi_weiyan/"
const SUIT_NAME := {"heart": "红桃", "diamond": "方块", "spade": "黑桃", "club": "梅花"}
const WIDTH_PADDING := 60
const FONT_SIZE := 30
const HEIGHT := 70
const GAP := 36
const CENTER_FROM_BOTTOM := 187 + HEIGHT


static func matches(d: Dictionary) -> bool:
	if mou_fanjian(d): return true
	return d.get("kind") == "pc_hero_skill" and d.get("effect") == "jie_fanjian" and d.get("native_selected_act", false) \
		and SUIT_NAME.has(d.get("shown", {}).get("suit")) and d.options.size() == 2 \
		and d.options[0].action == "reveal" and d.options[1].action == "lose_hp"


static func mou_fanjian(d: Dictionary) -> bool:
	return d.get("kind") == "pc_native_mougong_disclose_choice" and d.get("effect") == "mou_fanjian" \
		and d.get("stage") == "fan_guess" and d.get("native_selected_act", false) \
		and SUIT_NAME.has(d.get("declared_suit")) and d.options.size() == 3 \
		and d.options[0].action == "guess_same" and d.options[1].action == "guess_different" and d.options[2].action == "fan_flip"


static func caption(d: Dictionary, action: String) -> String:
	match action:
		"guess_same": return "花色是%s" % SUIT_NAME[d.declared_suit]
		"guess_different": return "花色不是%s" % SUIT_NAME[d.declared_suit]
		"fan_flip": return "你翻面,且反间失效"
	return "展示手牌并弃置所有%s牌" % SUIT_NAME[d.shown.suit] if action == "reveal" else "失去1点体力"


static func make_button(word: String, beishui := false) -> Button:
	var b := Button.new()
	b.text = word
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", Art.FONT)
	b.add_theme_font_size_override("font_size", FONT_SIZE)
	for key in ["font_color", "font_hover_color", "font_hover_pressed_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, Color.WHITE)
	b.add_theme_color_override("font_outline_color", Color("#ba652e"))
	b.add_theme_constant_override("outline_size", 1)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var normal := _plate(1)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", normal)
	b.add_theme_stylebox_override("pressed", _plate(2))
	b.add_theme_stylebox_override("disabled", _plate(3))
	b.custom_minimum_size = Vector2(ceilf(Art.FONT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x) + WIDTH_PADDING, HEIGHT)
	if beishui: _paint_beishui(b)
	return b


static func _paint_beishui(b: Button) -> void:
	const STATES := ["normal", "pressed", "disabled"]
	for i in STATES.size():
		var tex := StyleBoxTexture.new()
		tex.texture = load(BEISHUI_ROOT + "pub_btn_d_%03d.png" % (i + 1)) as Texture2D
		for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]: tex.set_content_margin(side, 0)
		b.add_theme_stylebox_override(STATES[i], tex)
		if i == 0: b.add_theme_stylebox_override("hover", tex)
	b.custom_minimum_size = Vector2(150, 74)
	var font := FontVariation.new()
	font.base_font = Art.FONT
	font.spacing_glyph = -3
	b.add_theme_font_override("font", font)
	for key in ["font_color", "font_hover_color", "font_hover_pressed_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, Color("#ffdf8b"))
	b.add_theme_color_override("font_outline_color", Color("#52693e"))
	b.add_theme_constant_override("outline_size", 3)


static func _plate(n: int) -> StyleBoxTexture:
	var patch := StyleBoxTexture.new()
	patch.texture = load(ROOT + "pub_btn_a_%03d.png" % n) as Texture2D
	# CtPushButton uses display.newScale9Sprite without explicit cap insets.
	patch.texture_margin_left = 54
	patch.texture_margin_right = 54
	patch.texture_margin_top = 21
	patch.texture_margin_bottom = 21
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		patch.set_content_margin(side, 0)
	return patch
