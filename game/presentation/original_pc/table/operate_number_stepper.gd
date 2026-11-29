extends NinePatchRect
## Original PC GameButton CHOOSE_TYPE_NUM, shared by the skills using it.
signal nudge(delta: int)

const Art := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const Action := preload("res://presentation/original_pc/hand/decision_button.gd")
const Tone := preload("res://presentation/original_pc/corner_tone.gdshader")
# These previously-imported files are the generic OperateTip/GameButton art.
const ROOT := "res://assets/local/original_pc/shi_weiyan/"
const DESIGN := Vector2(1334, 750)
const ORIGIN := Vector2(175, 468)

var decrease_name := "DecreaseAmount"
var increase_name := "IncreaseAmount"
var number_name := "NumberAmount"
var quantity_name := "蓄力点"
var _minus: TextureButton
var _plus: TextureButton
var _number: Label
var _gray: ShaderMaterial


static func art(name: String) -> Texture2D:
	var path := ROOT + name + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null


static func make_action(tag: String, major: bool) -> Action:
	var b := Action.new()
	b.name = tag
	b.text = "确定" if major else "取消"
	var word := "game_btn_txt_" + ("confirm" if major else "cancel")
	b.set_art(major, StringName(word))
	b.background_texture = art("game_btn_bg1" if major else "game_btn_bg2")
	b.word_texture = art(word)
	b.word_centered = true
	var extent := b.background_texture.get_size()
	b.size = extent
	b.position = Vector2(DESIGN.x * 0.5 + (-42 if major else 235) - extent.x * 0.5, DESIGN.y - 250 - extent.y)
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	return b


func _ready() -> void:
	# GameButton.lua:206–230; OperateTip.lua:145 attaches the right center.
	texture = art("game_btn_bg2")
	for side in [SIDE_LEFT, SIDE_RIGHT]: set_patch_margin(side, 53)
	for side in [SIDE_TOP, SIDE_BOTTOM]: set_patch_margin(side, 25)
	position = ORIGIN
	size = Vector2(197, 64)
	mouse_filter = MOUSE_FILTER_IGNORE
	_gray = ShaderMaterial.new()
	_gray.shader = Tone
	_gray.set_shader_parameter("disabled_tone", true)
	_minus = _adjust(decrease_name, "game_choose_dec", 10.0, -1)
	_plus = _adjust(increase_name, "game_choose_add", 60.0, 1)
	var well := TextureRect.new()
	well.texture = art("game_choose_label_bg")
	well.position = Vector2(116, 6.5)
	well.size = Vector2(46, 37)
	well.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(well)
	_number = Label.new()
	_number.name = number_name
	var font := FontVariation.new()
	font.base_font = Art.FONT
	font.spacing_glyph = -3
	_number.add_theme_font_override("font", font)
	_number.add_theme_font_size_override("font_size", 32)
	_number.add_theme_color_override("font_color", Color("#edce66"))
	_number.add_theme_color_override("font_outline_color", Color("#425431"))
	_number.add_theme_constant_override("outline_size", 2)
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_number.mouse_filter = MOUSE_FILTER_IGNORE
	well.add_child(_number)
	_number.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _adjust(tag: String, file: String, x: float, delta: int) -> TextureButton:
	var b := TextureButton.new()
	b.name = tag
	b.texture_normal = art(file)
	b.position = Vector2(x, (64 - b.texture_normal.get_height()) * 0.5 - 5)
	b.size = b.texture_normal.get_size()
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.accessibility_name = ("减少" if delta < 0 else "增加") + quantity_name
	add_child(b)
	b.pressed.connect(func() -> void: nudge.emit(delta))
	return b


func set_quantity_name(value: String) -> void:
	quantity_name = value
	if _minus != null: _minus.accessibility_name = "减少" + value
	if _plus != null: _plus.accessibility_name = "增加" + value


func display_value(value: int, minimum: int, maximum: int, locked := false) -> void:
	_number.text = str(value)
	_minus.disabled = locked or value <= minimum
	_plus.disabled = locked or value >= maximum
	_minus.material = _gray if _minus.disabled else null
	_plus.material = _gray if _plus.disabled else null
