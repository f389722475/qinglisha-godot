extends Control
## SelfPlayView.updateZhanLieSignNode, 3098–3159. The frame is a clickable
## status meter, not another skill button or an input to the rules.
signal tip_requested(text: String)
const RULE := preload("res://rules/pc_native_shi_attack_rules.gd")
const Assets := preload("res://appearance/local_resources.gd")
const Gray := preload("res://presentation/original_pc/player_defeat.gdshader")
const ROOT := "original_pc/shi_taishici/hud/"
const ANCHOR_LEFT := 70.0
const SOURCE_SCALE := 0.9

var _frame: Texture2D
var _pips: Array[TextureRect] = []
var _gray := ShaderMaterial.new()
var _art_ready := false
var _held := 0
var _next := 0
var _limit := RULE.ZHANLIE_LIMIT


static func extent(count: int) -> Vector2:
	return Vector2(count * 10 + 20, 40)


func _ready() -> void:
	name = "NativeZhanLieCharge"
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	accessibility_name = "战烈蓄力"
	_gray.shader = Gray
	_gray.set_shader_parameter("defeated", true)
	hide()


func present(data: Dictionary) -> bool:
	if not _art_ready:
		var frame := Assets.get_local(ROOT + "paiju_content_zhanlie.png") as Texture2D
		var pip := Assets.get_local(ROOT + "paiju_icon_zhanlie.png") as Texture2D
		if frame == null or pip == null:
			hide()
			return false
		_frame = frame
		for i in RULE.ZHANLIE_LIMIT:
			var tile := TextureRect.new()
			tile.name = "ZhanLiePip%d" % (i+1)
			tile.texture = pip
			tile.size = pip.get_size()
			tile.position = Vector2(15 + 10*i, 40 - 22) - tile.size * 0.5
			tile.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(tile)
			_pips.append(tile)
		_art_ready = true
	_limit = clampi(int(data.get("limit", RULE.ZHANLIE_LIMIT)), 1, _pips.size())
	size = extent(_limit)
	queue_redraw()
	_held = clampi(int(data.get("marks",0)), 0, _limit)
	_next = clampi(int(data.get("remaining_this_turn",0)), 0, _limit - _held)
	for i in _pips.size():
		var tile := _pips[i]
		tile.visible = i < _limit
		# Native 3148–3156: held = full sprite color, available = 102/255
		# alpha, unavailable = opaque grayscale.
		tile.modulate.a = 102.0 / 255.0 if i >= _held and i < _held + _next else 1.0
		tile.material = null if i < _held + _next else _gray
	accessibility_description = _hint()
	return true


func _draw() -> void:
	if _frame == null:
		return
	# Cocos' default Scale9Sprite keeps the two thirds at native size.
	# At 80×40 its right cap starts at x=24, over the left cap. A
	# NinePatchRect grows to the sum of its margins (112), over the skill name.
	var span := _frame.get_size()
	var third := span.x / 3.0
	var cap := minf(size.x, third)
	var middle := size.x - 2.0 * third
	draw_texture_rect_region(_frame, Rect2(0, 0, cap, size.y), Rect2(0, 0, cap, span.y))
	if middle > 0.0:
		draw_texture_rect_region(_frame, Rect2(third, 0, middle, size.y), Rect2(third, 0, third, span.y))
	draw_texture_rect_region(_frame, Rect2(size.x - cap, 0, cap, size.y),
			Rect2(span.x - cap, 0, cap, span.y))


func _hint() -> String:
	return "已有标记：%d\n本回合还可获得标记：%d\n本回合无法获得标记：%d" % [_held, _next, _limit - _held - _next]


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed and Rect2(Vector2.ZERO, size).has_point(event.position):
			tip_requested.emit(_hint())
		accept_event()
