extends RefCounted
## UI-side binding and layout helpers. Appearance libraries never manipulate Controls.

const U := preload("res://presentation/ui_kit.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Chrome := preload("res://appearance/ui_theme_library.gd")
const Portraits := preload("res://presentation/liuli/archived_materials.gd")


static func theme_resource() -> Theme:
	return Chrome.theme_resource(Prefs.live().ui_theme)


static func ui_texture(slot: String) -> Texture2D:
	return Chrome.asset(slot, Prefs.live().ui_theme) as Texture2D


static func bind(root: Node) -> void:
	if root is Control:
		if root.has_meta("ui_theme"):
			root.theme = theme_resource()
		if root.has_meta("ui_texture"):
			var texture := ui_texture(root.get_meta("ui_texture"))
			if root is TextureRect:
				root.texture = texture
			elif root is TextureButton:
				root.texture_normal = texture
		if root.has_meta("game_table") and root is TextureRect:
			root.texture = Portraits.tabletop()
		if root.has_meta("ui_font"):
			_bind_font(root, root.get_meta("ui_font"))
		if root is Button and root.has_meta("chrome_button"):
			var style: Array = root.get_meta("chrome_button")
			set_button(root, style[0], style[1])
	for child in root.get_children():
		if child is CanvasItem and not child.visible and child.get_meta("ui_bind_on_show", false):
			continue
		bind(child)


static func _bind_font(control: Control, slot: String) -> void:
	var font := Chrome.asset(slot, Prefs.live().ui_theme) as Font
	if font != null:
		control.add_theme_font_override("font", font)


static func battle_caption(button: Button, variation: StringName) -> void:
	button.theme_type_variation = variation
	button.set_meta("ui_font", &"font.handsha_hud")
	_bind_font(button, "font.handsha_hud")


static func image(slot: String, minimum: Vector2 = Vector2.ZERO, crop := false) -> TextureRect:
	var node := TextureRect.new()
	node.set_meta("ui_texture", slot)
	node.texture = ui_texture(slot)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if crop else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.custom_minimum_size = minimum
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func skin_box(slot: String, tint: Color = Color.WHITE) -> StyleBox:
	var texture := ui_texture(slot)
	if texture == null:
		return U.box(Color("#302820") * tint, Color("#846c45"), 6)
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.modulate_color = tint
	style.set_content_margin_all(3)
	return style


static func set_button(b: Button, slot: String, selected: bool = false) -> void:
	b.set_meta("chrome_button", [slot, selected])
	if b.theme_type_variation.is_empty():
		b.theme_type_variation = &"Flat"
	var tint := Color(1.11, 1.08, 0.92) if selected else Color.WHITE
	b.add_theme_stylebox_override("normal", skin_box(slot, tint))
	b.add_theme_stylebox_override("hover", skin_box(slot, Color(1.12, 1.10, 1.04)))
	b.add_theme_stylebox_override("pressed", skin_box(slot, Color(0.87, 0.79, 0.64)))
	b.add_theme_stylebox_override("disabled", skin_box(slot, Color(0.55, 0.52, 0.49)))


static func button(caption: String, key: String, slot: String, size_hint: Vector2, font_size: int = 21) -> Button:
	var b := Button.new()
	b.name = key
	b.text = caption
	b.custom_minimum_size = size_hint
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", font_size)
	set_button(b, slot)
	return b


static func at(parent: Control, child: Control, bounds: Rect2) -> void:
	parent.add_child(child)
	rect(child, bounds)


static func rect(node: Control, bounds: Rect2) -> void:
	node.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	node.position = bounds.position
	node.size = bounds.size


static func text(value: String, size: int, ink: Color, centered: bool = false) -> Label:
	var label := U.label(value, size, ink)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label
