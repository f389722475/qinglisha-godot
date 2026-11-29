extends "res://presentation/original_pc/minigames/hero_game_shell.gd"
## Six unchanged PC outlet positions, each with its own spin, cooldown and fill.
const Water := preload("res://rules/pc_native_qiaosi_water.gd")
var _water := Water.new()
var _commands: Array[Vector2i] = []
var _buttons: Array[Button] = []
var _elapsed := 0.0
var _running := false
var _dim_doll := _doll_box(false)
var _lit_doll := _doll_box(true)


func _ready() -> void:
	super._ready()
	mount_art("qiaosi", ["baixitu_bg.png", "baixitu_onoff_bar.png", "baixitu_onoff_bg.png", "baixitu_water_bg.png", "baixitu_water_pip.png"])
	for i in Water.NAMES.size():
		var btn := Button.new()
		btn.name = "Valve_%d" % i
		btn.text = "转动"
		btn.position = Vector2(_x(i) - 61.0, 445)
		btn.size = Vector2(122, 51)
		btn.add_theme_font_override("font", Art.FONT)
		btn.add_theme_font_size_override("font_size", 26)
		btn.pressed.connect(_press.bind(i))
		btn.hide()
		field.add_child(btn)
		_buttons.append(btn)
	_caption_update()
	caption.text = "转动水阀放水 · 单路水量达到 800 时激活人偶"
	action.text = "开始百戏图"
	action.pressed.connect(_action_pressed)
	action.grab_focus()
	set_process(false)


func _x(valve: int) -> float:
	return (float(valve) + 0.5) * FIELD.x / Water.NAMES.size()


func _action_pressed() -> void:
	if _water.terminal:
		command_ready.emit(Water.command(_commands))
		return
	_running = true
	caption.hide()
	action.hide()
	for b: Button in _buttons:
		b.show()
	set_process(true)


func _press(valve: int) -> void:
	if _running and _water.press(valve):
		_commands.append(Vector2i(_water.tick, valve))


func _process(delta: float) -> void:
	_elapsed += delta
	_water.advance(mini(Water.END, floori(_elapsed * Water.HZ)))
	_caption_update()
	field.queue_redraw()
	if _water.terminal:
		_running = false
		set_process(false)
		for b: Button in _buttons:
			b.hide()
		caption.text = "水转百戏图结束 · 激活 %d 名人偶" % _water.active.size()
		caption.show()
		action.text = "返回牌桌"
		action.show()
		action.grab_focus()


func _caption_update() -> void:
	stats.text = "水转百戏图　剩余 %.1f 秒　激活 %d / 6" % [(Water.END - _water.tick) / float(Water.HZ), _water.active.size()]
	for i in _buttons.size():
		var active := i in _water.active
		_buttons[i].text = "已激活" if active else ("转动" if _water.can_press(i) else "转动中")
		_buttons[i].disabled = not _water.can_press(i)


func paint(canvas: Control) -> void:
	if not draw_art(canvas, "baixitu_bg.png", Rect2(Vector2.ZERO, FIELD)):
		canvas.draw_rect(Rect2(Vector2.ZERO, FIELD), Color("#562b24"))
	for i in Water.NAMES.size():
		var x := _x(i)
		var act := i in _water.active
		var flow := i not in _water.active and _water.tick < _water.until[i]
		var fraction := float(_water.water[i]) / Water.WATER_LIMIT
		draw_art(canvas, "baixitu_water_bg.png", Rect2(x - 30, 118, 60, 186))
		if draw_art(canvas, "baixitu_onoff_bg.png", Rect2(x - 49, 71, 98, 98)):
			var clock := maxi(0, _water.next_press[i] - Water.COOLDOWN[i])
			var turn := clampf((_water.tick - clock) / float(Water.TURN[i]), 0.0, 1.0)
			canvas.draw_set_transform(Vector2(x, 120), TAU * turn)
			draw_art(canvas, "baixitu_onoff_bar.png", Rect2(-23, -15, 92, 30))
			canvas.draw_set_transform(Vector2.ZERO)
		if flow:
			draw_art(canvas, "baixitu_water_pip.png", Rect2(x - 8, 149, 16, 150))
			var pulse := 163.0 + fposmod(_water.tick * 3.5, 120.0)
			canvas.draw_line(Vector2(x, pulse), Vector2(x, pulse + 23), Color("#90c7e3"), 5.0, true)
		var holder := Rect2(x - 68, 309, 136, 63)
		canvas.draw_style_box(_lit_doll if act else _dim_doll, holder)
		print_at(canvas, Water.NAMES[i], Vector2(x - 17, 350), 35, Color("#fff1a0") if act else Color("#d8af70"))
		canvas.draw_rect(Rect2(x - 69, 380, 138, 10), Color("#201c18"))
		canvas.draw_rect(Rect2(x - 68, 381, 136 * fraction, 8), Color("#b4e174") if act else Color("#65b0c9"))
		print_at(canvas, "%d / 800" % floori(float(_water.water[i]) / Water.HZ), Vector2(x - 42, 416), 20)
	if not _running:
		canvas.draw_rect(Rect2(0, 429, FIELD.x, 171), Color(0.09, 0.045, 0.025, 0.66))


func _doll_box(lit: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.42, 0.39, 0.17, 0.93) if lit else Color(0.19, 0.13, 0.09, 0.89)
	style.set_border_width_all(2)
	style.border_color = Color("#c1a25c")
	style.set_corner_radius_all(7)
	return style
