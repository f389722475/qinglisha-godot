extends RefCounted
## Native controls wearing the Liuli menu's skins, without preferences or game dependencies.

const S := preload("res://presentation/liuli/skin.gd")
const U := preload("res://presentation/ui_kit.gd")
const INK := Color("#fff6e7")
const MUTED := Color("#f2e4cd")
static var _menu_font: FontVariation


static func ink(control: Control, outline := 2) -> void:
	if _menu_font == null:
		_menu_font = FontVariation.new()
		_menu_font.base_font = S.theme_resource().default_font
		_menu_font.variation_embolden = 0.56
	control.add_theme_font_override("font", _menu_font)
	control.add_theme_color_override("font_outline_color", Color("#1a100cd4"))
	control.add_theme_constant_override("outline_size", outline)


static func min_size(control: Control, value: Vector2) -> void:
	control.custom_minimum_size = value
	control.set_meta("menu_minimum", value)


static func scale_controls(root: Node, factor: float) -> void:
	if root is Control:
		if root.has_theme_font_size_override("font_size"):
			if not root.has_meta("menu_font_size"):
				root.set_meta("menu_font_size", root.get_theme_font_size("font_size"))
			var base: int = root.get_meta("menu_font_size")
			var target := roundi(base * factor)
			if root.get_theme_font_size("font_size") != target:
				root.add_theme_font_size_override("font_size", target)
		if root.has_meta("menu_minimum"):
			var minimum: Vector2 = root.get_meta("menu_minimum")
			root.custom_minimum_size = minimum * factor
	for child in root.get_children():
		scale_controls(child, factor)


static func row(body: Control, caption: String) -> HBoxContainer:
	var line := U.hbox(14)
	min_size(line, Vector2(0, 45))
	body.add_child(line)
	var label := S.text(caption, 26, INK)
	ink(label)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(label)
	return line


static func value(body: Control, caption: String, text: String, subdued := false) -> void:
	var line := row(body, caption)
	var label := S.text(text, 24, MUTED if subdued else INK)
	ink(label)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(label)


static func hint(body: Control, caption: String) -> Label:
	var label := S.text(caption, 20, MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ink(label, 3)
	body.add_child(label)
	return label


static func heading(body: Control, caption: String) -> void:
	var label := S.text(caption, 29, INK)
	ink(label)
	body.add_child(label)


static func option(body: Control, caption: String, key: String, min_width := 246.0) -> OptionButton:
	var b := OptionButton.new()
	b.name = key
	min_size(b, Vector2(min_width, 46))
	b.add_theme_font_size_override("font_size", 23)
	b.add_theme_color_override("font_color", INK)
	ink(b)
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", U.box(Color("#402918c0"), Color("#97774a"), 6))
	b.add_theme_stylebox_override("pressed", U.box(Color("#402918e0"), Color("#97774a"), 6))
	b.fit_to_longest_item = false
	b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row(body, caption).add_child(b)
	return b


static func set_choices(b: OptionButton, choices: Dictionary, selected: String) -> void:
	b.clear()
	for id: String in choices:
		b.add_item(choices[id])
		b.set_item_metadata(b.item_count - 1, id)
		if id == selected:
			b.select(b.item_count - 1)
	if b.selected < 0 and b.item_count > 0:
		b.select(0)


static func texture_button(key: String, slot: String) -> TextureButton:
	var b := TextureButton.new()
	b.name = key
	b.set_meta("ui_texture", slot)
	b.texture_normal = S.ui_texture(slot)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


static func toggle(body: Control, caption: String, key: String, callback := Callable()) -> TextureButton:
	var b := texture_button(key, "menu.toggle.off")
	b.texture_pressed = S.ui_texture("menu.toggle.on")
	b.texture_disabled = S.ui_texture("menu.toggle.off")
	min_size(b, Vector2(98, 39))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.toggle_mode = true
	b.disabled = not callback.is_valid()
	if b.disabled:
		b.self_modulate.a = 0.58
		b.tooltip_text = "该选项尚未接入当前原生规则。"
	else:
		b.pressed.connect(callback)
	row(body, caption).add_child(b)
	return b


static func action(body: Control, caption: String, key: String, text: String, callback: Callable) -> Button:
	var b := S.button(text, key, "menu.side", Vector2(160, 52), 22)
	min_size(b, b.custom_minimum_size)
	b.pressed.connect(callback)
	row(body, caption).add_child(b)
	return b


static func slider(body: Control, caption: String, key: String, level: int, callback: Callable) -> HSlider:
	var controls := U.hbox(11)
	row(body, caption).add_child(controls)
	var bar := HSlider.new()
	bar.name = key
	bar.min_value = 0
	bar.max_value = 100
	bar.step = 5
	bar.value = level
	bar.focus_mode = Control.FOCUS_ALL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	min_size(bar, Vector2(192, 37))
	controls.add_child(bar)
	var value := S.text("%d%%" % level, 20, INK)
	min_size(value, Vector2(58, 38))
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ink(value)
	controls.add_child(value)
	bar.value_changed.connect(func(v: float) -> void:
		value.text = "%d%%" % roundi(v)
		callback.call(roundi(v)))
	return bar
