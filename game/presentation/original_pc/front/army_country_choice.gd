extends Control
## UISelectCountry, the local Army8 four-faction branch. This is release-gated
## like the original dialog; highlighted art does not mutate the match.
signal confirmed(faction: String)

const Opening := preload("res://rules/army_lord_first.gd")
const Local := preload("res://appearance/local_resources.gd")
const Hud := preload("res://presentation/original_pc/hud/hud_art.gd")
const Art := "original_pc/army_country_select/"
const Backdrop := "original_pc/board_surface/table_19_1.jpg"
const Framework := "original_pc/avatar_cards/"
const ICON_IDS := ["wei", "shu", "wu", "qun"]
const CONTENT_WIDTH := 1000.0 # UIGameBaseDlg:16.
const CONTENT_HEIGHT := 200.0 # UISelectCountry:39–53.
const ICON_STEP := 180.0
const ICON_Y := CONTENT_HEIGHT * 0.5 + 20.0 # bottom-up Cocos y = 80.
const BUTTON_SIZE := Vector2(200, 75) # UIGameBaseDlg:1406,1423.
const TITLE_SIZE := Vector2(208,53)
const CONTENT_TOP := 35.0 # UIGameBaseDlg:547.
const BUTTON_LAYER := 66.0 # UIGameBaseDlg:18,1317.
const BUTTON_TOP := CONTENT_TOP + CONTENT_HEIGHT + 20.0 # UIGameBaseDlg:580.
const TIP_HEIGHT := 40.0 # UIGameBaseDlg:817.
const DIALOG_HEIGHT := 40.0 + 50.0 + CONTENT_HEIGHT + BUTTON_LAYER + TIP_HEIGHT # UIGameBaseDlg:498,531–535.

var _selection := ""
var _highlighted: TextureButton
var _submitted := false
var _panel := Control.new()
var _glow := TextureRect.new()
var _confirm := Button.new()


func _ready() -> void:
	accessibility_name = "选择国籍"
	var backdrop := TextureRect.new()
	backdrop.name = "CountryTableBackdrop"
	backdrop.mouse_filter = MOUSE_FILTER_IGNORE
	backdrop.texture = Local.get_local(Backdrop)
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_panel)
	_panel.name = "CountryDialog"
	_panel.mouse_filter = MOUSE_FILTER_IGNORE

	# Normal UIGameBaseDlg skin is the retail nine-slice, not the Xi Shang override.
	var backdrop_panel := NinePatchRect.new()
	backdrop_panel.name = "CountryDialogSkin"
	backdrop_panel.texture = Local.get_local(Framework + "game_skill_tittle_bg.png")
	backdrop_panel.mouse_filter = MOUSE_FILTER_IGNORE
	backdrop_panel.patch_margin_left = 659
	backdrop_panel.patch_margin_right = 674
	backdrop_panel.patch_margin_top = 72
	backdrop_panel.patch_margin_bottom = 52
	_panel.add_child(backdrop_panel)
	backdrop_panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	_image("CountryTitle", Art + "game_skill_tittle_xzgj.png",
		Rect2(Vector2(-TITLE_SIZE.x * 0.5, 0), TITLE_SIZE)).set_anchors_preset(PRESET_CENTER_TOP, true)
	_glow.name = "CountryHighlight"
	_glow.texture = Local.get_local(Art + "game_cntybg.png")
	_glow.mouse_filter = MOUSE_FILTER_IGNORE
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glow.size = Vector2(172,162)
	_panel.add_child(_glow)
	_glow.hide()

	var content_left := -CONTENT_WIDTH * 0.5
	for i in Opening.GOD_FACTIONS.size():
		var button := TextureButton.new()
		button.name = "Faction_" + ICON_IDS[i]
		button.accessibility_name = Opening.GOD_FACTIONS[i]
		button.texture_normal = Local.get_local(Art + "game_cnty%d.png" % i)
		button.ignore_texture_size = true
		button.size = Vector2(157,162)
		_panel.add_child(button)
		button.set_anchors_preset(PRESET_CENTER_TOP)
		button.offset_left = content_left + CONTENT_WIDTH * 0.25 + i * ICON_STEP - button.size.x * 0.5
		button.offset_right = button.offset_left + 157.0
		button.position.y = CONTENT_TOP + ICON_Y - button.size.y * 0.5
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.pressed.connect(_select.bind(i, button))

	_confirm.name = "ConfirmCountry"
	_confirm.text = "确定"
	_confirm.add_theme_font_override(&"font", Hud.FONT)
	_confirm.add_theme_font_size_override(&"font_size", 30)
	_confirm.add_theme_color_override(&"font_color", Color8(226,225,217))
	_confirm.add_theme_color_override(&"font_outline_color", Color8(186,101,46))
	_confirm.add_theme_constant_override(&"outline_size", 1)
	_confirm.add_theme_stylebox_override(&"normal", _button_skin(Framework + "game_skill_confirm.png"))
	_confirm.add_theme_stylebox_override(&"hover", _button_skin(Framework + "game_skill_confirm.png"))
	_confirm.add_theme_stylebox_override(&"pressed", _button_skin(Art + "game_skill_confirm_pressed.png"))
	_confirm.add_theme_stylebox_override(&"disabled", _button_skin(Art + "game_skill_confirm_enable.png"))
	_confirm.disabled = true
	_confirm.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_panel.add_child(_confirm)
	_confirm.set_anchors_preset(PRESET_CENTER_TOP)
	_confirm.offset_left = -BUTTON_SIZE.x * 0.5
	_confirm.offset_right = BUTTON_SIZE.x * 0.5
	_confirm.position.y = BUTTON_TOP + (BUTTON_LAYER - BUTTON_SIZE.y) * 0.5
	_confirm.size.y = BUTTON_SIZE.y
	_confirm.pressed.connect(_submit)

	var tip := Label.new()
	tip.name = "CountryChoiceTip"
	tip.text = "神武将，请选择你要变成的势力"
	tip.mouse_filter = MOUSE_FILTER_IGNORE
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var tip_font := FontVariation.new()
	tip_font.base_font = Hud.FONT
	tip_font.spacing_glyph = -2
	tip.add_theme_font_override(&"font", tip_font)
	tip.add_theme_font_size_override(&"font_size", 24)
	tip.add_theme_color_override(&"font_color", Color8(221,187,78))
	_panel.add_child(tip)
	tip.set_anchors_preset(PRESET_TOP_WIDE)
	tip.offset_left = 0.0
	tip.offset_right = 0.0
	tip.offset_top = BUTTON_TOP + BUTTON_LAYER
	tip.offset_bottom = tip.offset_top + TIP_HEIGHT
	resized.connect(_arrange)
	_arrange()


func _image(id: String, path: String, box: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.name = id
	image.texture = Local.get_local(path)
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_panel.add_child(image)
	image.position = box.position
	image.size = box.size
	return image


func _button_skin(path: String) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = Local.get_local(path)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, 12)
	return style


func _arrange() -> void:
	# Cocos display.cy+60 => Godot canvas center minus 60.
	_panel.size = Vector2(size.x, DIALOG_HEIGHT)
	_panel.position = Vector2(0, size.y * 0.5 - 60 - DIALOG_HEIGHT * 0.5)
	_move_highlight()


func _select(index: int, button: TextureButton) -> void:
	if _submitted: return
	_selection = Opening.GOD_FACTIONS[index]
	_highlighted = button
	_move_highlight()
	_glow.show()
	_confirm.disabled = false


func _move_highlight() -> void:
	if _highlighted == null: return
	_glow.position = _highlighted.position + (_highlighted.size - _glow.size) * 0.5


func _submit() -> void:
	if _submitted or _selection.is_empty(): return
	_submitted = true
	_confirm.disabled = true
	confirmed.emit(_selection)
