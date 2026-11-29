extends Control
## Source switch view: centered art nodes with independent touch rectangles, not miniature table seats.
signal focus_requested(seat: int)

const SanJun := preload("res://content/pc_event_cards.gd")
const Catalog := preload("res://content/identity_catalog.gd")
const Ink := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const ROOT := "res://assets/local/original_pc/sanjun_switch/"
const NORMAL := preload(ROOT + "game_sj_cbg_normal.png")
const SELECT := preload(ROOT + "game_sj_cbg_select.png")
const LIGHT := preload(ROOT + "game_sj_cbg_light.png")
const DEAD := preload(ROOT + "game_1v1_deadmask.png")
const GRAY := preload("res://presentation/original_pc/player_defeat.gdshader")
# CharacterData, ExType 1; only these heroes occur in the current local roster.
const ICONS := {
	"caocao": preload(ROOT + "icon_caocao.png"), "guanyu": preload(ROOT + "icon_guanyu.png"),
	"zhangfei": preload(ROOT + "icon_zhangfei.png"), "zhaoyun": preload(ROOT + "icon_zhaoyun.png"),
	"ganning": preload(ROOT + "icon_ganning.png"), "huangyueying": preload(ROOT + "icon_huangyueying.png"),
	"simayi": preload(ROOT + "icon_simayi.png"), "daqiao": preload(ROOT + "icon_daqiao.png"),
}
const FALLBACK := preload(ROOT + "icon_fallback.png")
const SIZE := Vector2(146, 120)
const PITCH := 94.0
const TOUCH_TOP := 40.0 # L216: [−height/2+20, …] in Cocos Y-up coordinates.
const TOUCH_HEIGHT := 140.0
const ROLE_COLOR := Color8(255, 205, 165)
const DEAD_ROLE_COLOR := Color8(227, 225, 223)
const LABELS := ["主\n帅", "上\n前\n锋", "下\n前\n锋"]

var _normal: Dictionary[int, TextureRect] = {}
var _selected: Dictionary[int, TextureRect] = {}
var _lights: Dictionary[int, TextureRect] = {}
var _portraits: Dictionary[int, TextureRect] = {}
var _names: Dictionary[int, Label] = {}
var _roles: Dictionary[int, Label] = {}
var _dead: Dictionary[int, TextureRect] = {}
var _alive: Dictionary[int, bool] = {}
var _gray := ShaderMaterial.new()
var _focused := -1
var _armed := -1
var _pulse: Tween
var _waiting := -1
var _animated := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_gray.shader = GRAY
	_gray.set_shader_parameter("defeated", true)
	size = Vector2(SIZE.x, 2 * PITCH + TOUCH_TOP + SIZE.y)
	for i in SanJun.LOCAL_SWITCH_SEATS.size():
		var seat: int = SanJun.LOCAL_SWITCH_SEATS[i]
		var tile := Control.new()
		tile.name = "SwitchEntry_%d" % seat
		tile.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(tile)
		tile.position = Vector2(0, TOUCH_TOP + PITCH * i)
		tile.size = SIZE
		var center := SIZE * 0.5
		_normal[seat] = _sprite(NORMAL, center, tile)
		_selected[seat] = _sprite(SELECT, center, tile)
		_selected[seat].hide()
		var role := Ink.caption(LABELS[i], 24, ROLE_COLOR)
		role.add_theme_constant_override(&"outline_size", 0)
		_caption(tile, role, Rect2(center + Vector2(-58, -52), Vector2(32, 84)))
		_roles[seat] = role

		# L99–105: icon and its name box are children of the same .8-scale node.
		var avatar := Control.new()
		avatar.mouse_filter = MOUSE_FILTER_IGNORE
		tile.add_child(avatar)
		avatar.position = center + Vector2(12, -8)
		avatar.scale = Vector2.ONE * 0.8
		_portraits[seat] = _sprite(FALLBACK, Vector2.ZERO, avatar)
		var shade := ColorRect.new()
		shade.color = Color(0, 0, 0, 0.7)
		shade.mouse_filter = MOUSE_FILTER_IGNORE
		avatar.add_child(shade)
		shade.position = Vector2(-44, 24)
		shade.size = Vector2(88, 20)
		var caption := Ink.caption("", 20, Color.WHITE)
		caption.add_theme_constant_override(&"outline_size", 0)
		_caption(shade, caption, Rect2(-4, 0, 88, 20))
		_names[seat] = caption

		_lights[seat] = _sprite(LIGHT, center, tile)
		_lights[seat].hide()
		_dead[seat] = _sprite(DEAD, avatar.position, tile, 0.5)
		_dead[seat].hide()


func _sprite(tex: Texture2D, center: Vector2, parent: Control, factor := 1.0) -> TextureRect:
	var node := TextureRect.new()
	node.texture = tex
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(node)
	node.size = tex.get_size() * factor
	node.position = center - node.size * 0.5
	return node


func _caption(parent: Control, label: Label, at: Rect2) -> void:
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	label.position = at.position
	label.size = at.size


func arrange(canvas: Vector2, unit: float) -> void:
	scale = Vector2.ONE * unit
	# L34: center=(GameTableLeft + 70, cy + (3-i)*94 + 48).
	position = Vector2((70.0 - SIZE.x * 0.5) * unit,
		canvas.y * 0.5 - (2 * PITCH + 48.0 + SIZE.y * 0.5 + TOUCH_TOP) * unit)


func hit_rect(seat: int) -> Rect2:
	var row := SanJun.LOCAL_SWITCH_SEATS.find(seat)
	return Rect2(0, PITCH * row, SIZE.x, TOUCH_HEIGHT) if row >= 0 else Rect2()


func _seat_under(point: Vector2) -> int:
	# Overlap is intentional. Lua iterates in display order and skips dead seats.
	for seat: int in SanJun.LOCAL_SWITCH_SEATS:
		if _alive.get(seat, false) and hit_rect(seat).has_point(point):
			return seat
	return -1


func _has_point(point: Vector2) -> bool:
	return _seat_under(point) >= 0


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if event.pressed:
		_armed = _seat_under(event.position)
		if _armed >= 0:
			accept_event()
	elif _armed >= 0:
		var seat := _armed
		_armed = -1
		accept_event()
		if seat != _focused and _alive.get(seat, false) and hit_rect(seat).has_point(event.position):
			focus_requested.emit(seat)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
		_armed = -1


func present(view: Dictionary, available: bool, animate: bool) -> void:
	visible = available
	if not available:
		_show_pending(-1, false)
		return
	_focused = int(view.viewer)
	for seat in _normal:
		var data: Dictionary = view.players[seat]
		var alive := bool(data.alive)
		_alive[seat] = alive
		_portraits[seat].texture = ICONS.get(data.hero, FALLBACK)
		_names[seat].text = Catalog.player_name(data)
		_normal[seat].visible = _focused != seat or not alive
		_selected[seat].visible = _focused == seat and alive
		_normal[seat].material = null if alive else _gray
		_portraits[seat].material = null if alive else _gray
		_roles[seat].add_theme_color_override(&"font_color", ROLE_COLOR if alive else DEAD_ROLE_COLOR)
		_dead[seat].visible = not alive
	if not _alive.get(_armed, false):
		_armed = -1
	var waiting := int(view.get("yuanshou_pending", -1))
	_show_pending(waiting if waiting != _focused and _alive.get(waiting, false) else -1, animate)


func _show_pending(seat: int, animate: bool) -> void:
	if _waiting == seat and _animated == animate:
		return
	_waiting = seat
	_animated = animate
	if _pulse != null:
		_pulse.kill()
		_pulse = null
	for id in _lights:
		_lights[id].visible = id == seat
		_lights[id].modulate.a = 1.0
	if seat >= 0 and animate:
		_pulse = create_tween().set_loops()
		_pulse.tween_property(_lights[seat], ^"modulate:a", 0.5, 0.5)
		_pulse.tween_property(_lights[seat], ^"modulate:a", 1.0, 0.5)
