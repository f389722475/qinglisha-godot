extends Control
## Source-backed chrome; only availability and action IDs cross the host boundary.
## The table/session, not the artwork, controls settings, history, exits and decisions.

signal opened
signal closed
signal geometry_changed
signal sound_requested(key: String)
signal picked(action: StringName)

const CornerButton := preload("res://presentation/original_pc/menu/tray_corner.gd")
const CORNER := preload("res://presentation/original_pc/menu/tray_corner.tscn")
const Icon := preload("res://presentation/original_pc/menu/menu_icon.gd")
const PLATE := preload("res://assets/local/original_pc/menu/game_menulist_bg.png")
const ITEMS := {
	&"leave": ["退出游戏", preload("res://assets/local/original_pc/menu/igm_btn_leave.png")],
	&"history": ["出牌记录", preload("res://assets/local/original_pc/menu/igm_btn_paiju.png")],
	&"settings": ["设置", preload("res://assets/local/original_pc/menu/igm_btn_set.png")],
	&"auto": ["托管", preload("res://assets/local/original_pc/menu/igm_btn_tuoguan.png")],
}
const CORNER_WIDTH := 114.0
const CORNER_HEIGHT := 134.0
const MIN_BUTTON_PX := 44.0
const SLIDE_SECONDS := 0.3

var corner: CornerButton
var is_open := false
var covers_table: bool:
	get: return is_node_ready() and _outside.visible
var _available := true # The first bind applies the unavailable picker state.
var _outside: Button
var _strip: Control
var _icons: Dictionary = {}
var _animation: Tween
var _slide := 0.0:
	set(value):
		_slide = value
		_position_strip()
var _strip_rest := Vector2.ZERO
var _seconds := SLIDE_SECONDS
var _corner_hit := Rect2()
var _alive_actions: Array[StringName] = []
var _auto := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	z_index = 180
	_outside = Button.new()
	_outside.name = "DismissOriginalPCMenu"
	_outside.flat = true
	_outside.focus_mode = Control.FOCUS_NONE
	_outside.mouse_force_pass_scroll_events = false
	_outside.hide()
	add_child(_outside)
	_outside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for key in [&"normal", &"pressed", &"hover", &"hover_pressed", &"disabled", &"focus"]:
		_outside.add_theme_stylebox_override(key, Icon.EMPTY)
	_outside.pressed.connect(_dismiss_with_sound)

	_strip = Panel.new()
	_strip.name = "OriginalPCMenuStrip"
	_strip.mouse_filter = Control.MOUSE_FILTER_STOP
	_strip.mouse_force_pass_scroll_events = false
	_strip.hide()
	add_child(_strip)
	var box := StyleBoxTexture.new()
	box.texture = PLATE
	box.set_texture_margin(SIDE_LEFT, 8)
	box.set_texture_margin(SIDE_RIGHT, 8)
	box.modulate_color = Color(1, 1, 1, 0.5)
	(_strip as Panel).add_theme_stylebox_override(&"panel", box)

	for id: StringName in ITEMS:
		var b := Icon.new()
		b.name = "PC_" + String(id)
		b.picture = ITEMS[id][1]
		b.tooltip_text = ITEMS[id][0]
		b.accessibility_name = b.tooltip_text
		_strip.add_child(b)
		b.pressed.connect(_choose.bind(id))
		_icons[id] = b

	corner = CORNER.instantiate() as CornerButton
	corner.name = "OriginalPCPlus"
	add_child(corner)
	corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	corner.size = Vector2(214, CORNER_HEIGHT)
	for key in [&"normal", &"pressed", &"hover", &"hover_pressed", &"disabled"]:
		corner.add_theme_stylebox_override(key, Icon.EMPTY)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Color("#ffe49b")
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(8)
	focus.set_expand_margin(SIDE_LEFT, -34.0)
	focus.set_expand_margin(SIDE_RIGHT, -109.0)
	focus.set_expand_margin(SIDE_TOP, -20.0)
	focus.set_expand_margin(SIDE_BOTTOM, -43.0)
	corner.add_theme_stylebox_override(&"focus", focus)
	corner.pressed.connect(_toggle)

	resized.connect(arrange)
	get_window().size_changed.connect(arrange)
	set_notify_transform(true)
	bind_capabilities(false, false, false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_node_ready():
		arrange()


func bind_capabilities(available: bool, allow_auto: bool, auto_active: bool) -> void:
	var can_show_auto := available and allow_auto
	var effective_auto := auto_active and can_show_auto
	if _available == available and _auto == effective_auto and _icons[&"auto"].visible == can_show_auto:
		return
	_available = available
	_auto = effective_auto
	_alive_actions.clear()
	if available:
		_alive_actions.assign([&"leave", &"history", &"settings"])
	if can_show_auto:
		_alive_actions.append(&"auto")
	for id: StringName in _icons:
		_icons[id].visible = id in _alive_actions
	var auto_button := _icons[&"auto"] as Icon
	auto_button.active = _auto
	auto_button.tooltip_text = "取消托管" if _auto else "由本机 AI 托管"
	auto_button.accessibility_name = auto_button.tooltip_text
	corner.disabled = not available
	if not available:
		close(false, false)
	else:
		_update_tab_chain()
	arrange()


func set_motion(mode: String) -> void:
	_seconds = {"full": SLIDE_SECONDS, "reduced": 0.12, "off": 0.0}.get(mode, SLIDE_SECONDS)
	if _seconds == 0.0:
		_slide_to(1.0 if is_open else 0.0, false)
		corner.set_menu_open(is_open, false)


func arrange() -> void:
	if corner == null or size.x < 1.0 or size.y < 1.0:
		return
	# Measure the fitted surface, not the monitor resolution or the 1280px design size.
	var pixels := (get_viewport().get_stretch_transform() * get_global_transform()).get_scale().abs()
	var local_to_px := maxf(0.01, pixels.x)
	var corner_w := clampf(size.y * 0.158, 87.0, CORNER_WIDTH)
	var unit := maxf(corner_w / CORNER_WIDTH, MIN_BUTTON_PX / (70.0 * local_to_px))
	unit = minf(unit, size.x / (CORNER_WIDTH * 2.0))
	corner.scale = Vector2.ONE * unit
	corner.position = Vector2(size.x - CORNER_WIDTH * unit, 0)
	_corner_hit = Rect2(corner.position + CornerButton.HIT.position * unit, CornerButton.HIT.size * unit)
	# Left-to-right order follows the retail slots. Size from the 107px source
	# icon, then wrap based on usable width rather than on a fixed item count.
	var n := maxi(1, _alive_actions.size())
	var edge := clampf(size.x * 0.017, 12.0, 27.0)
	var gap := clampf(corner_w * 0.139, 10.0, 18.0)
	var right := corner.position.x + 24.0 * unit
	var cell := Icon.CELL * maxf(clampf(corner_w / CORNER_WIDTH, 0.75, 1.0),
		MIN_BUTTON_PX / (Icon.CELL.y * local_to_px))
	# Stop the rightmost icon clear of the close target regardless of wrapping.
	var available := maxf(cell.x, right - edge * 2.0)
	var columns := clampi(floori((available + gap) / (cell.x + gap)), 1, n)
	var rows := ceili(float(n) / columns)
	var row_gap := gap * 0.5
	_strip.size = Vector2(minf(size.x, columns * cell.x + (columns - 1) * gap + edge * 2.0
		+ size.x - right), rows * cell.y + (rows - 1) * row_gap + edge * 1.55)
	_strip_rest = Vector2(size.x - _strip.size.x, 0)
	var i := 0
	for id: StringName in _alive_actions:
		var b: Button = _icons[id]
		b.position = Vector2(edge + (i % columns) * (cell.x + gap),
			edge * 0.65 + floorf(i / float(columns)) * (cell.y + row_gap))
		b.size = cell
		i += 1
	_position_strip()
	geometry_changed.emit()


func corner_hit_bounds() -> Rect2:
	return _corner_hit


func open() -> void:
	if not _available or is_open or not is_visible_in_tree() or not corner.is_visible_in_tree():
		return
	is_open = true
	_outside.show()
	_strip.show()
	corner.set_menu_open(true, _seconds > 0.0)
	corner.tooltip_text = "关闭对局菜单"
	corner.accessibility_name = corner.tooltip_text
	_slide_to(1.0, true)
	opened.emit()
	_update_tab_chain()
	# Mouse activation already focuses the plus. Restore implicit focus only
	# when opened programmatically; do not paint a keyboard ring for a click.
	if not corner.has_focus():
		corner.grab_focus()
	sound_requested.emit("caidan")


func close(restore_focus := true, animate := true) -> void:
	if not is_open:
		if not animate:
			_slide_to(0.0, false)
			corner.set_menu_open(false, false)
		return
	is_open = false
	corner.set_menu_open(false, animate and _seconds > 0.0)
	corner.tooltip_text = "对局菜单"
	corner.accessibility_name = corner.tooltip_text
	_update_tab_chain()
	_slide_to(0.0, animate)
	if restore_focus:
		corner.grab_focus()


func dismiss() -> void:
	_dismiss_with_sound()


func _toggle() -> void:
	if is_open:
		_dismiss_with_sound()
	else:
		open()


func _dismiss_with_sound() -> void:
	if is_open:
		sound_requested.emit("label")
		close()


func _choose(id: StringName) -> void:
	if not is_open or id not in _alive_actions:
		return
	sound_requested.emit("xuanzhe")
	close(false, false)
	picked.emit(id)


func _position_strip() -> void:
	if _strip != null:
		_strip.position = _strip_rest + Vector2(1.0 - _slide, 0.0) * _strip.size.x


func _slide_to(target: float, animate: bool) -> void:
	if _animation != null:
		_animation.kill()
		_animation = null
	_strip.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if target == 0 else Control.MOUSE_BEHAVIOR_INHERITED
	var duration := _seconds * absf(target - _slide) if animate else 0.0
	if duration <= 0.0:
		_slide = target
		_after_slide()
	else:
		_animation = create_tween()
		_animation.tween_property(self, ^"_slide", target, duration)
		_animation.tween_callback(_after_slide)


func _after_slide() -> void:
	_animation = null
	if not is_open:
		var was_covered := _outside.visible
		_strip.hide()
		_outside.hide()
		if was_covered:
			closed.emit()


func _update_tab_chain() -> void:
	if corner == null:
		return
	var order: Array[Control] = [corner]
	for id: StringName in _alive_actions:
		order.append(_icons[id])
	for i in range(order.size()):
		var b := order[i]
		b.focus_next = b.get_path_to(order[(i + 1) % order.size()]) if is_open else NodePath()
		b.focus_previous = b.get_path_to(order[posmod(i - 1, order.size())]) if is_open else NodePath()
		if b != corner:
			b.focus_mode = Control.FOCUS_ALL if is_open else Control.FOCUS_NONE
