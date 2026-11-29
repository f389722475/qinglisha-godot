extends Button
## Native HaoKuaNode: two independent bottom-filled gauges under the face transform.
signal request_tip(bank: Vector2i)
const Form := preload("res://presentation/original_pc/table/shi_weiyan_form.gd")
const Paint := preload("res://presentation/original_pc/hand/hand_art.gd")
const Spine := preload("res://appearance/pc_spine36.gd")
const Prefs := preload("res://application/client_preferences.gd")
const ANCHOR := Vector2(-6, 99)
const SKILL_LOOP := "kuanggu/SS_ShiWeiyanBeiDongSkill"
const GAUGE_CLOSE := "kuanggu/SS_ShiWeiyanSkillJdt"
const MISSION_CUTIN := "zhongao/SS_ShiWeiYanSkill"
const HAO_CUTIN := "haokua/SS_SWY_tongchang"
const RED_EYE := "yinzhan/SS_SWY_zhuangtai1hongyan"

var _bank := Vector2i.ZERO
var _fill := Vector2.ZERO
var _tween: Tween
var _base: Texture2D
var _bar: Texture2D
var _shown := false


func _ready() -> void:
	name = "SourceHaoKuaGauge"
	Paint.replace_native_paint(self)
	_base = Form.art("paiju_shiweiyan_bar_01")
	_bar = Form.art("paiju_shiweiyan_bar_02")
	if _base != null:
		size = _base.get_size()
		position = ANCHOR - size * 0.5
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	accessibility_name = "壮誓剩余用牌数"
	pressed.connect(func() -> void: request_tip.emit(_bank))
	hide()


func present(bank: Variant) -> void:
	if bank == null or _base == null or _bar == null:
		if _tween != null: _tween.kill()
		_shown = false
		hide()
		return
	show()
	var next := Vector2i(bank)
	var goal := Vector2(_to_fraction(next.x), _to_fraction(next.y))
	if _shown and _bank == next and Prefs.live().motion == "full": return
	_bank = next
	if _tween != null: _tween.kill()
	if _shown and Prefs.live().motion == "full" and _fill != goal:
		# HaoKuaNode:100–109 stores the new percentage before the duration
		# comparison. In this build the original takes the 0.3 sec path.
		_tween = create_tween()
		_tween.tween_method(_fraction, _fill, goal, 0.3)
	else:
		_fraction(goal)
	_shown = true


func _fraction(value: Vector2) -> void:
	_fill = value
	queue_redraw()


static func _to_fraction(count: int) -> float:
	return 1.0 if count < 0 else minf(1.0, count / 5.0)


func _draw() -> void:
	if _base == null or _bar == null: return
	draw_texture(_base, Vector2.ZERO)
	for i in 2:
		var tex := _bar.get_size()
		var span := tex.y * _fill[i]
		if span > 0:
			var at := size * 0.5 + Vector2(-2 if i == 0 else 5, 5) - tex * 0.5
			var top := tex.y - span
			draw_texture_rect_region(_bar, Rect2(at + Vector2(0, top), Vector2(tex.x, span)),
				Rect2(0, top, tex.x, span))


class Motion extends Spine:
	var elapsed := 0.0
	var repeating := false

	func start(stem: String, track: String, loop := false) -> bool:
		repeating = loop
		if open_effect(WEIYAN_EFFECT_ROOT + stem, track, loop): return true
		queue_free()
		return false

	func _process(dt: float) -> void:
		if state == null or not is_visible_in_tree(): return
		elapsed += dt
		if not (repeating or elapsed < duration) or not advance(dt):
			hide()
			queue_free()


class Tip extends NinePatchRect:
	const Art := preload("res://presentation/original_pc/hud/board_hud_art.gd")
	var lines := Label.new()
	var status_lines: RichTextLabel
	var _stock_anchor := false

	func _ready() -> void:
		name = "SourceHaoKuaPropTip"
		texture = Form.art("lobby_help_bg")
		if texture == null:
			queue_free()
			return
		for side in [SIDE_LEFT, SIDE_RIGHT]: set_patch_margin(side, roundi(texture.get_width() / 3.0))
		for side in [SIDE_TOP, SIDE_BOTTOM]: set_patch_margin(side, roundi(texture.get_height() / 3.0))
		mouse_filter = MOUSE_FILTER_IGNORE
		lines.mouse_filter = MOUSE_FILTER_IGNORE
		lines.add_theme_font_override("font", Art.FONT)
		lines.add_theme_font_size_override("font_size", 24)
		lines.add_theme_color_override("font_color", Color("#e2c79e"))
		lines.add_theme_constant_override("line_spacing", 0)
		lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lines.position = Vector2(48, 30)
		lines.size.x = 400
		add_child(lines)
		z_index = 55
		hide()

	func open_at(points: Vector2i, pointer: Vector2, board: Vector2) -> void:
		open_text(("本阶段使用牌无距离限制且不可被响应" if points.x < 0 else "无距离限制且不可被响应的牌数：%d" % points.x) + "\n" + \
			("本阶段使用牌不计入次数" if points.y < 0 else "不计入次数的牌数：%d" % points.y), pointer, board)

	func open_text(body: String, pointer: Vector2, board: Vector2) -> void:
		if status_lines != null: status_lines.hide()
		lines.show()
		lines.text = body
		_place(lines.get_minimum_size().y, pointer, board, false)

	func open_source_status(groups: Array[Dictionary], pointer: Vector2, board: Vector2) -> void:
		lines.hide()
		if status_lines == null:
			status_lines = RichTextLabel.new()
			status_lines.name = "SourceDetails"
			status_lines.mouse_filter = MOUSE_FILTER_IGNORE
			status_lines.scroll_active = false
			status_lines.fit_content = true
			status_lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			status_lines.add_theme_font_override("normal_font", Art.FONT)
			status_lines.add_theme_font_size_override("normal_font_size", 24)
			status_lines.add_theme_color_override("default_color", Color("#e2c79e"))
			status_lines.add_theme_constant_override("line_separation", 0)
			status_lines.position = Vector2(48, 30)
			status_lines.size = Vector2(400, 1)
			add_child(status_lines)
		status_lines.clear()
		for i in groups.size():
			if i > 0: status_lines.add_text("\n")
			status_lines.push_color(Color("#b5ff90"))
			status_lines.push_outline_color(Color("#382e25"))
			status_lines.push_outline_size(3)
			status_lines.add_text(groups[i].source)
			for _style in 3: status_lines.pop()
			status_lines.add_text("\n" + "\n".join(groups[i].effects))
		status_lines.show()
		status_lines.size.y = status_lines.get_content_height()
		_place(status_lines.size.y, pointer, board, true)

	func _place(body_height: float, pointer: Vector2, board: Vector2, stock_anchor: bool) -> void:
		_stock_anchor = stock_anchor
		size = Vector2(496, 88 + body_height)
		var factor := minf(board.x / 1334.0, board.y / 750.0)
		scale = Vector2.ONE * factor
		var origin := pointer - Vector2(18, 10) * factor
		if origin.y + size.y * factor > board.y: origin.y = pointer.y - size.y * factor + 28 * factor
		if stock_anchor:
			# PropTip:268–277 puts an unadorned status tip on the other side
			# of the actual click if its default right/bottom edge would overflow.
			origin = pointer
			if pointer.x + size.x * factor > board.x: origin.x -= size.x * factor
			if pointer.y + size.y * factor > board.y: origin.y -= size.y * factor
		var bound := (board - size * factor).max(Vector2.ZERO)
		position = origin.clamp(Vector2.ZERO, bound)
		show()

	func _input(event: InputEvent) -> void:
		if visible and ((event is InputEventMouseButton and event.pressed != _stock_anchor)
				or event.is_action_pressed("ui_cancel")):
			hide() # PropTip.swallowEnabled is false.
