extends Control
## Original PC SettingMenu.createCheckBoxSlider (Lua 711–847, 849–861).
## The caller owns preferences and persistence; setup never emits user signals.

signal level_changed(level: int)
signal enabled_changed(enabled: bool)

const BASE := "res://assets/local/original_pc/front_sound_widgets/"
const FONT_PATH := "res://assets/local/original_pc/player/wenq.ttf"
const TONE := preload("res://presentation/original_pc/corner_tone.gdshader")
const ROW_SIZE := Vector2(610, 57)
const TRACK := Rect2(350, 10.5, 217, 36)
const CHECK_ART_SIZE := Vector2(51, 52) * 0.66
const CHECK_TOUCH_PAD := Vector2(30, 30)
const TEXT_COLOR := Color("#d7c09c")
const FOCUS_COLOR := Color("#d1ae70")

class VolumeSlider extends HSlider:
	const THUMB_HIT_SIZE := Vector2(22, 22) + Vector2(20, 20)

	# Retail buttonTouchOffset widens the thumb target beyond the track.
	func _has_point(point: Vector2) -> bool:
		if not editable:
			return false
		var thumb_hit := Rect2(Vector2(size.x * ratio, size.y / 2.0) - THUMB_HIT_SIZE / 2.0, THUMB_HIT_SIZE)
		return Rect2(Vector2.ZERO, size).has_point(point) or thumb_hit.has_point(point)

var _caption := ""
var _level := 100
var _enabled := true
var _caption_label: Label
var _toggle: Button
var _check: TextureRect
var _toggle_focus: Panel
var _slider: HSlider
var _trough: TextureRect
var _progress: TextureProgressBar
var _disabled_progress: TextureRect
var _slider_focus: Panel
var _gray: ShaderMaterial
var _on: Texture2D
var _off: Texture2D

func setup(caption: String, level: int, enabled: bool) -> void:
	_caption = caption
	_level = clampi(level, 0, 100)
	_enabled = enabled
	if is_node_ready():
		_refresh()

func _ready() -> void:
	custom_minimum_size = ROW_SIZE
	size = ROW_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var frame := NinePatchRect.new()
	frame.name = "RowBackground"
	frame.texture = _art("publicui_setting_btn_bg")
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size = ROW_SIZE
	frame.patch_margin_left = 93
	frame.patch_margin_right = 93
	frame.patch_margin_top = 19
	frame.patch_margin_bottom = 19
	add_child(frame)

	_caption_label = _label("", 25, 206)
	_label("低", 323, 27)
	_label("高", 570, 30)

	_on = _art("checkbtn_selected")
	_off = _art("checkbtn_unselected")
	_toggle = Button.new()
	_toggle.name = "Enabled"
	_toggle.toggle_mode = true
	_toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		_toggle.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(1)
	focus.border_color = FOCUS_COLOR
	_toggle.size = CHECK_ART_SIZE + CHECK_TOUCH_PAD
	_toggle.position = Vector2(240, ROW_SIZE.y / 2.0) - CHECK_TOUCH_PAD / 2.0 - Vector2(0.0, CHECK_ART_SIZE.y / 2.0)
	add_child(_toggle)
	_check = _texture(_toggle, "Checkmark", _off, Rect2(CHECK_TOUCH_PAD / 2.0, CHECK_ART_SIZE))
	_toggle_focus = _focus_ring(_toggle, Rect2(_check.position, CHECK_ART_SIZE).grow(2.0), focus)
	_toggle.focus_entered.connect(_refresh_focus)
	_toggle.focus_exited.connect(_refresh_focus)
	_toggle.toggled.connect(_toggle_changed)

	# These are separate native canvases: the trough is 2 pixels narrower.
	_trough = _texture(self, "Trough", _art("pubui_sound_progressBg"),
		Rect2(TRACK.get_center() - Vector2(109, 8), Vector2(218, 16)))
	_progress = TextureProgressBar.new()
	_progress.name = "Progress"
	_progress.texture_progress = _art("pubui_sound_progress")
	_progress.fill_mode = TextureProgressBar.FILL_LEFT_TO_RIGHT
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.position = Vector2(TRACK.get_center().x - 110, TRACK.get_center().y - 8)
	_progress.size = Vector2(220, 16)
	add_child(_progress)

	_gray = ShaderMaterial.new()
	_gray.shader = TONE
	_gray.set_shader_parameter(&"disabled_tone", true)
	_disabled_progress = _texture(self, "DisabledProgress", _progress.texture_progress,
		Rect2(_progress.position, _progress.size))
	_disabled_progress.material = _gray

	_slider = VolumeSlider.new()
	_slider.name = "Volume"
	_slider.position = TRACK.position
	_slider.size = TRACK.size
	_slider.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_slider.step = 1
	_slider.scrollable = false
	_slider.add_theme_constant_override(&"center_grabber", 1)
	var thumb := _art("pubui_sound_slider")
	for icon: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		if thumb != null:
			_slider.add_theme_icon_override(icon, thumb)
	for state: StringName in [&"slider", &"grabber_area", &"grabber_area_highlight"]:
		_slider.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_child(_slider)
	_slider.value_changed.connect(_slide_changed)
	_slider_focus = _focus_ring(self, TRACK, focus)
	_slider.focus_entered.connect(_refresh_focus)
	_slider.focus_exited.connect(_refresh_focus)
	_refresh()

func _refresh() -> void:
	_caption_label.text = _caption
	_toggle.accessibility_name = _caption + "开关"
	_toggle.set_pressed_no_signal(_enabled)
	_slider.accessibility_name = _caption + "音量"
	_slider.set_value_no_signal(_level)
	_progress.value = _level
	_apply_enabled()

func _apply_enabled() -> void:
	_check.texture = _on if _enabled else _off
	_trough.visible = _enabled
	_progress.visible = _enabled
	_disabled_progress.visible = not _enabled
	_slider.editable = _enabled
	_slider.mouse_filter = Control.MOUSE_FILTER_STOP if _enabled else Control.MOUSE_FILTER_IGNORE
	_slider.focus_mode = Control.FOCUS_ALL if _enabled else Control.FOCUS_NONE
	_slider.material = null if _enabled else _gray
	_refresh_focus()

func _toggle_changed(enabled: bool) -> void:
	if enabled == _enabled:
		return
	_enabled = enabled
	_apply_enabled()
	enabled_changed.emit(_enabled)

func _slide_changed(value: float) -> void:
	var next := clampi(roundi(value), 0, 100)
	if not _enabled or next == _level:
		return
	_level = next
	_progress.value = _level
	level_changed.emit(_level)

func _refresh_focus() -> void:
	_toggle_focus.visible = _toggle.has_focus()
	_slider_focus.visible = _enabled and _slider.has_focus()

func _focus_ring(parent: Control, rect: Rect2, style: StyleBox) -> Panel:
	var panel := Panel.new()
	panel.name = "FocusRing"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(&"panel", style)
	panel.position = rect.position
	panel.size = rect.size
	parent.add_child(panel)
	return panel

func _label(text: String, x: float, width: float) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_font_size_override(&"font_size", 24)
	label.add_theme_color_override(&"font_color", TEXT_COLOR)
	if ResourceLoader.exists(FONT_PATH):
		label.add_theme_font_override(&"font", load(FONT_PATH) as Font)
	add_child(label)
	label.position = Vector2(x, 0)
	label.size = Vector2(width, ROW_SIZE.y)
	return label

func _texture(parent: Control, id: String, art: Texture2D, rect: Rect2) -> TextureRect:
	var layer := TextureRect.new()
	layer.name = id
	layer.texture = art
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(layer)
	layer.position = rect.position
	layer.size = rect.size
	return layer

func _art(id: String) -> Texture2D:
	var path := BASE + id + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null
