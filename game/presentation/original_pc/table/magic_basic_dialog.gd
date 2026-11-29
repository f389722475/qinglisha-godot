extends Control
## Retail MagicSkillDlg. Default mode edits a local view-as draft. A caller
## can also supply the optional right group and make the dialog mandatory.
signal chosen(key: String, stamp: Vector2i, material_id: int)
signal canceled

const Art := preload("res://presentation/original_pc/table/portrait_art.gd")
const Action := preload("res://presentation/original_pc/hand/decision_button.gd")
const Clock := preload("res://presentation/original_pc/hud/self_timebar.gd")
const Assets := preload("res://appearance/local_resources.gd")
const Tone := preload("res://presentation/original_pc/corner_tone.gdshader")
const Band := preload("res://assets/local/original_pc/avatar_cards/game_skill_tittle_bg.png")
const CancelPlate := preload("res://assets/local/original_pc/avatar_cards/game_skill_btn_cancel.png")
const CancelWord := preload("res://assets/local/original_pc/avatar_cards/game_skill_label_cancel.png")
const DESIGN := Vector2(1334, 750)
const BUTTON := Vector2(146, 71)
const PITCH := Vector2(170, 82)
const TIP_H := 40.0
const ACTION_H := 66.0
const ROWS := [
	["sha", "杀", 1, 0], ["sha:fire", "火杀", 1, 6],
	["shan", "闪", 2, 0], ["sha:thunder", "雷杀", 1, 7],
	["tao", "桃", 3, 0], ["jiu", "酒", 82, 0],
]

var _canvas := Control.new()
var _band := NinePatchRect.new()
var _title: TextureRect
var _cancel: Action
var _hint: Label
var _clock: Clock
var _buttons: Dictionary = {}
var _stamp := Vector2i(-1, -1)
var _material := -1
var _left: Array = []
var _right: Array = []


func _ready() -> void:
	name = "PCMagicBasicDialog"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 35
	add_child(_canvas)
	_canvas.mouse_filter = MOUSE_FILTER_IGNORE
	_band.texture = Band
	_band.patch_margin_left = 659
	_band.patch_margin_right = 674
	_band.patch_margin_top = 72
	_band.patch_margin_bottom = 52
	_band.mouse_filter = MOUSE_FILTER_IGNORE
	_canvas.add_child(_band)
	_title = Art.pic(_canvas, null, Vector2.ZERO)
	for item: Array in ROWS:
		var image := Assets.get_local("original_pc/magic_basic/magic_dlg_btn_%d_%d.png" % [item[2], item[3]]) as Texture2D
		_add_card(String(item[0]), item[1], "Magic_%d_%d" % [item[2], item[3]], image)
	_cancel = Action.new()
	_cancel.name = "MagicCancel"
	_cancel.accessibility_name = "取消"
	_cancel.background_texture = CancelPlate
	_cancel.word_texture = CancelWord
	_cancel.word_centered = true
	Art.mount(_canvas, _cancel, Vector2.ZERO, CancelPlate.get_size())
	_cancel.pressed.connect(cancel)
	_clock = Clock.new()
	_clock.scale.x = 0.8
	_canvas.add_child(_clock)
	# UIGameBaseDlg 830–847: ordinary tip uses 24pt gold and compact glyphs.
	_hint = Art.label(_canvas, "选择视为使用的基本牌", Vector2.ZERO, Vector2(DESIGN.x, TIP_H), 24, Color8(221, 187, 78))
	var font := FontVariation.new()
	font.base_font = _hint.get_theme_font(&"font")
	font.spacing_glyph = -2
	_hint.add_theme_font_override(&"font", font)
	_hint.add_theme_constant_override("outline_size", 0)
	resized.connect(_layout)
	hide()


func _add_card(key: String, caption: String, node_name: String, image: Texture2D) -> void:
	if _buttons.has(key): return
	var button := Art.hit(_canvas, node_name, caption, image, Vector2.ZERO, BUTTON)
	button.stretch_mode = TextureButton.STRETCH_SCALE
	var style := ShaderMaterial.new()
	style.shader = Tone
	button.material = style
	button.button_down.connect(func() -> void: style.set_shader_parameter("pressed_tone", true))
	button.button_up.connect(func() -> void: style.set_shader_parameter("pressed_tone", false))
	button.pressed.connect(_choose.bind(key))
	_buttons[key] = button


func present(title: Texture2D, enabled: Array[String], stamp: Vector2i, material_id: int, window: Dictionary, settings := {}) -> void:
	_stamp = stamp
	_material = material_id
	_title.texture = title
	_title.size = title.get_size() if title != null else Vector2.ZERO
	_left = settings.get("left", ROWS.map(func(item: Array) -> String: return item[0]))
	_right = settings.get("right", [])
	_cancel.visible = settings.get("can_cancel", true)
	_hint.text = settings.get("hint", "选择视为使用的基本牌")
	_hint.visible = not _hint.text.is_empty()
	var shown := _left.duplicate()
	for item: Array in _right:
		var key := String(item[0])
		if not _buttons.has(key):
			var image := Assets.get_local("original_pc/magic_tricks/magic_dlg_btn_%d_0.png" % int(item[2])) as Texture2D
			_add_card(key, String(item[1]), "Magic_%d_0" % int(item[2]), image)
		shown.append(key)
	for key: String in _buttons:
		var button: TextureButton = _buttons[key]
		button.visible = key in shown
		button.disabled = key not in enabled or button.texture_normal == null
		button.focus_mode = FOCUS_NONE if button.disabled else FOCUS_ALL
		button.mouse_default_cursor_shape = CURSOR_ARROW if button.disabled else CURSOR_POINTING_HAND
		button.material.set_shader_parameter("disabled_tone", button.disabled)
	_clock.bind_window(window)
	show()
	_layout()


func dismiss() -> void:
	_stamp = Vector2i(-1, -1)
	_material = -1
	_clock.bind_window({})
	hide()


func cancel() -> void:
	if is_visible_in_tree() and _cancel.visible: canceled.emit()


func _choose(key: String) -> void:
	if is_visible_in_tree() and not _buttons[key].disabled:
		chosen.emit(key, _stamp, _material)


func _layout() -> void:
	if _title == null: return
	var factor := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	_canvas.scale = Vector2.ONE * factor
	_canvas.position = (size - DESIGN * factor) * 0.5
	var clock_h := Clock.DESIGN.y if _clock.deadline_ms >= 0 else 0.0
	# MagicSkillDlg 507–517: the three-row paths reserve 40 inside
	# content with isShowTips, separately from the actual BaseDlg tip layer.
	var content_h := BUTTON.y + PITCH.y * 2 + TIP_H
	var action_h := ACTION_H if _cancel.visible else 0.0
	var tip_h := TIP_H if _hint.visible else 0.0
	var height := 50.0 + content_h + action_h + clock_h + tip_h + 40.0
	var y := (DESIGN.y - height) * 0.5
	var cx := DESIGN.x * 0.5
	_band.position = Vector2(0, y)
	_band.size = Vector2(DESIGN.x, height)
	_title.position = Vector2(cx - _title.size.x * 0.5, y)
	var columns_left := ceili(_left.size() / 3.0)
	var columns_right := ceili(_right.size() / 3.0)
	# MagicSkillDlg 499–504 keeps even an empty group's negative gutter
	# (−24), which shifts either one-sided palette 12px right.
	var width_left := BUTTON.x + (columns_left - 1) * PITCH.x
	var width_right := BUTTON.x + (columns_right - 1) * PITCH.x
	var gap := 60.0 if columns_left > 0 and columns_right > 0 else 0.0
	var group_x := cx - (width_left + gap + width_right) * 0.5
	var content_top := y + 35.0
	# Convert Cocos's card center and bottom-up Y (517/572–573).
	var group_y := content_top + BUTTON.y * 0.5 - (PITCH.y - BUTTON.y) - 5.0 + 20.0
	if columns_left > 0:
		_layout_group(_left, columns_left, group_x, group_y)
	if columns_right > 0:
		var right_x := group_x + width_left + gap if columns_left > 0 else group_x
		_layout_group(_right.map(func(item: Array) -> String: return item[0]), columns_right, right_x, group_y)
	# UIGameBaseDlg 547/580/588/604–606: layers share one origin.
	var action_top := content_top + content_h + 20.0
	_cancel.position = Vector2(cx + 330.0, action_top + action_h * 0.5) - _cancel.size * 0.5
	var clock_y := action_top + action_h
	_clock.position = Vector2(cx - Clock.DESIGN.x * 0.4, clock_y)
	_hint.position = Vector2(0, clock_y + clock_h)


func _layout_group(keys: Array, columns: int, x: float, y: float) -> void:
	for i in keys.size():
		_buttons[keys[i]].position = Vector2(x + i % columns * PITCH.x, y + floorf(float(i) / columns) * PITCH.y)
