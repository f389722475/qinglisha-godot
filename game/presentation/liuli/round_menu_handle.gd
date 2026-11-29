extends Button
## The clock floats over the table. Pointer gestures are local to this button;
## keyboard activation still uses BaseButton's ordinary pressed signal.

const Prefs := preload("res://application/client_preferences.gd")
const S := preload("res://presentation/liuli/skin.gd")

const NO_POINTER := -2
const MOUSE_POINTER := -1
const DRAG_PIXELS := 6.0
const IDLE_ALPHA := 0.55
const IDLE_DELAY := 1.35

var _limits := Rect2()
var _default_position := Vector2.ZERO
var _placement: Vector2
var _pointer := NO_POINTER
var _press_at := Vector2.ZERO
var _grip := Vector2.ZERO
var _dragging := false
var _mouse_hover := false
var _skip_wuxie := false
var _fade: Tween
var _idle := Timer.new()

@onready var _plate: Control = get_parent()
@onready var _table: Control = _plate.get_parent()


func _ready() -> void:
	_placement = Prefs.live().round_clock_position
	_idle.one_shot = true
	_idle.wait_time = IDLE_DELAY
	add_child(_idle)
	_idle.timeout.connect(_fade_to.bind(IDLE_ALPHA, 0.24))
	mouse_exited.connect(_on_mouse_exit)
	focus_entered.connect(_sync_activity)
	focus_exited.connect(_sync_activity)
	get_window().focus_exited.connect(cancel_pointer)
	_sync_activity()


func show_wuxie_skip(enabled: bool) -> void:
	_skip_wuxie = enabled
	accessibility_name = "局内快捷菜单" + (" · 不出无懈已开启" if enabled else "")
	tooltip_text = accessibility_name + " · 可拖动 · 右键复位"
	queue_redraw()


func _draw() -> void:
	if _skip_wuxie:
		# Session indicator, not a second button or a change to the clock art.
		var at := size * Vector2(0.80, 0.81)
		draw_circle(at, size.x * 0.113, Color("#322619"), true, -1.0, true)
		draw_circle(at, size.x * 0.077, Color("#f5cf67"), true, -1.0, true)


func arrange(at: Vector2, diameter: float, table_size: Vector2, canvas_unit: float) -> void:
	var pad := minf(6.0 / canvas_unit, maxf(0.0, (minf(table_size.x, table_size.y) - diameter) * 0.5))
	var margin := Vector2.ONE * pad
	_limits = Rect2(margin, (table_size - Vector2.ONE * diameter - margin * 2.0).max(Vector2.ZERO))
	_default_position = _clamp_position(at)
	S.rect(_plate, Rect2(_display_position(), Vector2.ONE * diameter))


func set_available(available: bool) -> void:
	if disabled == (not available):
		return
	disabled = not available
	mouse_filter = Control.MOUSE_FILTER_STOP if available else Control.MOUSE_FILTER_IGNORE
	if available:
		_fade_to(1.0, 0.0)
		_sync_activity()
	else:
		cancel_pointer()


func cancel_pointer() -> void:
	if _pointer == MOUSE_POINTER and has_focus():
		release_focus()
	if _dragging:
		_placement = Prefs.live().round_clock_position
		_plate.position = _display_position()
	_reset_gesture()
	_mouse_hover = false
	_sync_activity()


func _gui_input(event: InputEvent) -> void:
	if disabled or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if event.pressed:
				_begin(MOUSE_POINTER, event.position)
			elif _pointer == MOUSE_POINTER:
				_finish(event.position, event.canceled)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			accept_event()
			if not event.pressed and _pointer == NO_POINTER and Rect2(Vector2.ZERO, size).has_point(event.position):
				_placement = Prefs.DEFAULT_CLOCK_POSITION
				_plate.position = _display_position()
				Prefs.live().choose_round_clock_position(_placement)
				_mouse_hover = false
				_sync_activity()
	elif event is InputEventMouseMotion:
		if _pointer == MOUSE_POINTER:
			_move(_to_viewport(event.position))
			accept_event()
		elif _pointer == NO_POINTER and not _mouse_hover:
			_mouse_hover = true
			_sync_activity()
	elif event is InputEventScreenTouch:
		accept_event()
		if event.pressed:
			_begin(event.index, event.position)
		elif _pointer == event.index:
			_finish(event.position, event.canceled)
	elif event is InputEventScreenDrag and _pointer == event.index:
		accept_event()
		_move(_to_viewport(event.position))


func _begin(pointer: int, local: Vector2) -> void:
	if _pointer != NO_POINTER:
		return
	_pointer = pointer
	_press_at = _to_viewport(local)
	_grip = local / size
	_mouse_hover = pointer == MOUSE_POINTER
	_idle.stop()
	_fade_to(1.0, 0.0)


func _move(cursor: Vector2) -> void:
	if not _dragging:
		var pixels := get_viewport().get_stretch_transform().basis_xform(cursor - _press_at)
		if pixels.length_squared() < DRAG_PIXELS * DRAG_PIXELS:
			return
		_dragging = true
		mouse_default_cursor_shape = Control.CURSOR_DRAG
	# Convert through the current table transform, not a delta in the moving button.
	var at := _table.get_global_transform_with_canvas().affine_inverse() * cursor
	_plate.position = _clamp_position(at - _grip * _plate.size)
	_placement = ((_plate.position - _limits.position) / _limits.size.max(Vector2.ONE)).clamp(Vector2.ZERO, Vector2.ONE)


func _finish(local: Vector2, canceled: bool) -> void:
	if canceled:
		cancel_pointer()
		return
	var by_mouse := _pointer == MOUSE_POINTER
	var cursor := _to_viewport(local)
	_move(cursor)
	var activate := not _dragging and Rect2(Vector2.ZERO, size).has_point(local)
	if _dragging:
		Prefs.live().choose_round_clock_position(_placement)
	_reset_gesture()
	_mouse_hover = by_mouse and _plate.get_global_rect().has_point(cursor)
	# Click focus shouldn't keep an idle pointer-only clock lit indefinitely.
	if by_mouse and has_focus():
		release_focus()
	_sync_activity()
	if activate:
		press()


func _reset_gesture() -> void:
	_pointer = NO_POINTER
	_dragging = false
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _display_position() -> Vector2:
	return _default_position if _placement == Prefs.DEFAULT_CLOCK_POSITION else _limits.position + _limits.size * _placement


func _clamp_position(at: Vector2) -> Vector2:
	return at.clamp(_limits.position, _limits.end)


func _to_viewport(local: Vector2) -> Vector2:
	return get_global_transform_with_canvas() * local


func _on_mouse_exit() -> void:
	_mouse_hover = false
	_sync_activity()


func _sync_activity() -> void:
	# mouse_exited can arrive as a replaced table's Timer child is detached.
	if not is_inside_tree() or not _idle.is_inside_tree():
		return
	if disabled:
		_idle.stop()
		_fade_to(IDLE_ALPHA, 0.0)
	elif _pointer != NO_POINTER or _mouse_hover or has_focus():
		_idle.stop()
		_fade_to(1.0, 0.11)
	else:
		_idle.start()


func _fade_to(alpha: float, duration: float) -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	if is_equal_approx(_plate.modulate.a, alpha):
		return
	if duration <= 0.0:
		_plate.modulate.a = alpha
	else:
		_fade = create_tween()
		_fade.tween_property(_plate, "modulate:a", alpha, duration).set_trans(Tween.TRANS_SINE)
