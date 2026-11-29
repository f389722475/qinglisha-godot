extends Control
## app.ui.record.RecordPlayer (non-indexed replay only). This view changes
## no playback state itself; the host owns transport and replay validation.

signal toggle_requested
signal restart_requested
signal speed_requested(speed: float)

const BASE := "res://assets/local/original_pc/replay_player/"
const FONT_PATH := "res://assets/local/original_pc/player/wenq.ttf"
const TONE := preload("res://presentation/original_pc/corner_tone.gdshader")
const ART_SIZE := Vector2(987, 153)
const BUTTON_SIZE := Vector2(122, 122)
const DIAL_Y := ART_SIZE.y / 2.0
const RAIL_X := 367.5
const FIRST_X := 34.0
const DETENT_DX := 129.0
const SPEEDS: Array[float] = [0.5, 1.0, 2.0, 4.0, 8.0]
const SPEED_LABELS: Array[String] = ["0.5", "1", "2", "4", "8"]
const HIDE_DELAY := 5.0
const FADE_DURATION := 0.2
# RecordPlayer:L107 compares checkint(touchTime) > 0.3; framework.functions:L79
# rounds positive seconds via floor(t + 0.5), so the first rejected value is 0.5 s.
const TABLE_HOLD_MS := 500
const TABLE_DRAG_DISTANCE := 10.0

class SpeedSlider extends HSlider:
	# Keep the desktop/keyboard range behavior but hit the full native thumb,
	# including the overhang beyond the first and last scale tick.
	func _has_point(point: Vector2) -> bool:
		var thumb := Rect2(Vector2(size.x * ratio, size.y / 2.0) - Vector2(61, 61), Vector2(122, 122))
		var rail := Rect2(-34.0, size.y / 2.0 - 22.0, size.x + 66.0, 44.0)
		return thumb.has_point(point) or rail.has_point(point)

	func _gui_input(event: InputEvent) -> void:
		if event.is_action_pressed(&"ui_left", true):
			value = roundf(value) - 1.0
			accept_event()
		elif event.is_action_pressed(&"ui_right", true):
			value = roundf(value) + 1.0
			accept_event()

var _restart: TextureButton
var _toggle: TextureButton
var _selector: HSlider
var _number: Label
var _suffix: Label
var _pause_art: Texture2D
var _play_art: Texture2D
var _focus_frame: Panel
var _focus_style: StyleBoxFlat
var _is_playing := false
var _finished := false
var _speed_index := 1
var _dragging := false
var _hide_timer: Timer
var _fade: Tween
var _auto_hide := false
var _keyboard_navigation := false
var _table_press_at := -1
var _table_press_from := Vector2.ZERO

func setup(playing: bool, speed: float, finished := false) -> void:
	_is_playing = playing
	_finished = finished
	var index := SPEEDS.find(speed)
	var valid_index := index if index >= 0 else 1
	if valid_index != _speed_index:
		_speed_index = valid_index
		_dragging = false
	if is_node_ready():
		_refresh()

func relayout(bounds: Rect2) -> void:
	var factor := clampf(bounds.size.x / ART_SIZE.x, 0.0, 1.0)
	if factor <= 0.0:
		return
	scale = Vector2.ONE * factor
	position = Vector2(bounds.get_center().x, bounds.end.y - 135.0) - ART_SIZE * factor / 2.0

func _ready() -> void:
	set_process_input(false)
	size = ART_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_focus_style = StyleBoxFlat.new()
	_focus_style.draw_center = false
	_focus_style.border_color = Color("#d1ae70")
	_focus_style.set_border_width_all(1)
	_texture("Background", "playrecord_bg", ART_SIZE / 2.0, ART_SIZE)
	_restart = _button("ReplayRestart", "从头播放录像", "playrecord_replay", 80.0)
	_restart.pressed.connect(func() -> void: _maintain_visibility(); restart_requested.emit())
	_texture("Separator", "playrecord_sep", Vector2(165, DIAL_Y), Vector2(19, 160))
	_toggle = _button("ReplayToggle", "播放录像", "playrecord_play", 250.0)
	_toggle.pressed.connect(func() -> void: _maintain_visibility(); toggle_requested.emit())
	_play_art = _toggle.texture_normal
	_pause_art = _art("playrecord_pause")
	_texture("SpeedRail", "playrecord_dotbg", Vector2(RAIL_X + 291, DIAL_Y), Vector2(582, 44))

	_selector = SpeedSlider.new()
	_selector.name = "ReplaySpeed"
	_selector.min_value = 0.0
	_selector.max_value = SPEEDS.size() - 1
	# Mouse drag has a continuous preview; arrow keys step one authored detent.
	_selector.step = 0.0
	_selector.scrollable = false
	_selector.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_selector.position = Vector2(RAIL_X + FIRST_X, DIAL_Y - BUTTON_SIZE.y / 2.0)
	_selector.size = Vector2(DETENT_DX * (SPEEDS.size() - 1), BUTTON_SIZE.y)
	_selector.add_theme_constant_override(&"center_grabber", 1)
	var thumb := _art("playrecord_dot")
	for icon: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		if thumb != null:
			_selector.add_theme_icon_override(icon, thumb)
	for state: StringName in [&"slider", &"grabber_area", &"grabber_area_highlight"]:
		_selector.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_child(_selector)
	_selector.drag_started.connect(_drag_started)
	_selector.drag_ended.connect(_drag_ended)
	_selector.value_changed.connect(_value_changed)
	_selector.focus_entered.connect(_refresh_focus)
	_selector.focus_exited.connect(_refresh_focus)
	var font: Font = load(FONT_PATH) as Font if ResourceLoader.exists(FONT_PATH) else null
	var number_font := font
	if font != null:
		var condensed := FontVariation.new()
		condensed.base_font = font
		condensed.spacing_glyph = -3
		number_font = condensed
	_number = _label("SpeedNumber", "", number_font, HORIZONTAL_ALIGNMENT_RIGHT, 56)
	_suffix = _label("SpeedUnit", "倍", font, HORIZONTAL_ALIGNMENT_LEFT, 36)
	_focus_frame = _focus_ring(self, Rect2(Vector2.ZERO, BUTTON_SIZE + Vector2(4, 4)))

	_hide_timer = Timer.new()
	_hide_timer.one_shot = true
	_hide_timer.wait_time = HIDE_DELAY
	_hide_timer.timeout.connect(_begin_auto_hide)
	add_child(_hide_timer)
	visibility_changed.connect(_cancel_hidden_drag)
	_refresh()

## Original GameTableScene:L263–265 sends blank table input to RecordPlayer:L104–139.
## Receive the table's own GUI input, never the child transport or a modal's input.
func bind_table_gesture(table: Control) -> void:
	table.gui_input.connect(_table_gui_input.bind(table))
	set_process_input(true)
	reveal(true)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		# A press swallowed by a child must not arm the table's next release.
		_table_press_at = -1
		_keyboard_navigation = false
	elif event is InputEventKey and event.pressed:
		_keyboard_navigation = true

func _table_gui_input(event: InputEvent, table: Control) -> void:
	var gate := get_parent() as Control
	if not gate.is_visible_in_tree():
		_table_press_at = -1
		return
	if event is InputEventMouseMotion:
		if _table_press_at >= 0 and _crossed_table_drag(event.position):
			_table_press_at = -1
		return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var on_table := get_viewport().gui_get_hovered_control() == table
	if event.pressed:
		if on_table:
			_table_press_at = Time.get_ticks_msec()
			_table_press_from = event.position
		return
	var elapsed := Time.get_ticks_msec() - _table_press_at
	var valid := on_table and _table_press_at >= 0 and not _crossed_table_drag(event.position) and elapsed < TABLE_HOLD_MS
	_table_press_at = -1
	if valid:
		toggle_controls()

func _crossed_table_drag(at: Vector2) -> bool:
	var offset := (at - _table_press_from).abs()
	return maxf(offset.x, offset.y) >= TABLE_DRAG_DISTANCE

func reveal(auto_hide := false) -> void:
	_auto_hide = auto_hide
	if not is_node_ready():
		return
	if _fade != null and _fade.is_valid():
		_fade.kill()
	show()
	modulate.a = 1.0
	if _auto_hide:
		_hide_timer.start()
	else:
		_hide_timer.stop()

func toggle_controls() -> void:
	if not is_node_ready():
		return
	if visible:
		modulate.a = 1.0
		_fade_out()
	else:
		show()
		_fade = create_tween()
		_fade.tween_property(self, "modulate:a", 1.0, FADE_DURATION)
		if _auto_hide:
			_fade.tween_callback(_hide_timer.start)

func _begin_auto_hide() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	# Clicking a Godot button also assigns focus; only active keyboard
	# navigation (or a held slider) keeps the toolbar open past the deadline.
	if _dragging or (_keyboard_navigation and is_instance_valid(focus) and is_ancestor_of(focus)):
		_hide_timer.start()
		return
	_fade_out()

func _fade_out() -> void:
	_hide_timer.stop()
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 0.0, FADE_DURATION)
	_fade.tween_callback(hide)

func _maintain_visibility() -> void:
	reveal(_auto_hide)

func _cancel_hidden_drag() -> void:
	if not is_visible_in_tree():
		_table_press_at = -1
		if _dragging:
			_dragging = false
			_refresh()

func _refresh() -> void:
	_toggle.texture_normal = _pause_art if _is_playing else _play_art
	_toggle.accessibility_name = "暂停录像" if _is_playing else "播放录像"
	_toggle.tooltip_text = _toggle.accessibility_name
	_toggle.disabled = _finished
	var toggle_tone := _toggle.material as ShaderMaterial
	toggle_tone.set_shader_parameter(&"disabled_tone", _finished)
	if not _dragging:
		_selector.set_value_no_signal(_speed_index)
	_update_speed_label(roundi(_selector.value), _selector.value)

func _drag_started() -> void:
	_dragging = true
	_maintain_visibility()

func _drag_ended(_changed: bool) -> void:
	if not _dragging:
		return
	_dragging = false
	_maintain_visibility()
	var index := roundi(_selector.value)
	_selector.set_value_no_signal(index)
	_update_speed_label(index, index)
	_commit_speed(index)

func _value_changed(value: float) -> void:
	var index := clampi(roundi(value), 0, SPEEDS.size() - 1)
	if _dragging:
		_update_speed_label(index, value)
		return
	_selector.set_value_no_signal(index)
	_update_speed_label(index, index)
	_commit_speed(index)

func _commit_speed(index: int) -> void:
	if index == _speed_index:
		return
	_speed_index = index
	_maintain_visibility()
	speed_requested.emit(SPEEDS[index])

func _update_speed_label(index: int, thumb_index: float) -> void:
	var x := RAIL_X + FIRST_X + DETENT_DX * thumb_index
	_number.text = SPEED_LABELS[index]
	_number.add_theme_font_size_override(&"font_size", 36 if index == 0 else 56)
	_number.position = Vector2(x - 72.5, 0.0)
	_suffix.position = Vector2(x - 0.5, 3.0)
	_selector.accessibility_name = "录像速度：" + SPEED_LABELS[index] + "倍"
	_focus_frame.position = Vector2(x, DIAL_Y) - _focus_frame.size / 2.0
	_refresh_focus()

func _refresh_focus() -> void:
	if _focus_frame != null:
		_focus_frame.visible = _selector.has_focus()

func _label(id: String, words: String, font: Font, alignment: HorizontalAlignment, font_size: int) -> Label:
	var label := Label.new()
	label.name = id
	label.text = words
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font != null:
		label.add_theme_font_override(&"font", font)
	label.add_theme_color_override(&"font_color", Color.BLACK)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.size = Vector2(72, ART_SIZE.y)
	add_child(label)
	return label

func _focus_ring(parent: Control, rect: Rect2) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(&"panel", _focus_style)
	panel.position = rect.position
	panel.size = rect.size
	panel.hide()
	parent.add_child(panel)
	return panel

func _button(id: String, desc: String, path: String, x: float) -> TextureButton:
	var b := TextureButton.new()
	b.name = id
	b.texture_normal = _art(path)
	b.position = Vector2(x, DIAL_Y) - BUTTON_SIZE / 2.0
	b.size = BUTTON_SIZE
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.accessibility_name = desc
	b.tooltip_text = desc
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var mat := ShaderMaterial.new()
	mat.shader = TONE
	b.material = mat
	b.button_down.connect(func() -> void: mat.set_shader_parameter(&"pressed_tone", true))
	b.button_up.connect(func() -> void: mat.set_shader_parameter(&"pressed_tone", false))
	add_child(b)
	var ring := _focus_ring(b, Rect2(Vector2.ZERO, BUTTON_SIZE))
	b.focus_entered.connect(ring.show)
	b.focus_exited.connect(ring.hide)
	return b

func _texture(id: String, path: String, center: Vector2, extent: Vector2) -> void:
	var art := TextureRect.new()
	art.name = id
	art.texture = _art(path)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.position = center - extent / 2.0
	art.size = extent
	add_child(art)

func _art(id: String) -> Texture2D:
	var path := BASE + id + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null
