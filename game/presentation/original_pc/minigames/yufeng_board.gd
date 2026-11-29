extends Control
## The flight window feeds taps to the same fixed-tick model as the match.
## The score shown here is a preview; the authoritative kernel replays the taps.
signal command_ready(value: String)

const Flight := preload("res://rules/pc_native_yufeng_flight.gd")
const Art := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const AREA := Vector2(Flight.WIDTH, Flight.HEIGHT)
const ROOT := "res://assets/local/original_pc/yufeng/"

class Surface extends Control:
	var host: Control
	func _draw() -> void:
		host.paint(self)

var _field: Surface
var _chip: Label
var _caption: Label
var _action: Button
var _game := Flight.new()
var _flaps: Array[int] = []
var _assets: Dictionary = {}
var _accum := 0.0
var _running := false
var _queued := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 60
	mouse_filter = Control.MOUSE_FILTER_STOP
	var blocker := ColorRect.new()
	blocker.color = Color(0.05, 0.04, 0.04, 0.79)
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(blocker)
	blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_field = Surface.new()
	_field.host = self
	_field.name = "FlightSurface"
	_field.size = AREA
	_field.clip_contents = true
	_field.mouse_filter = Control.MOUSE_FILTER_STOP
	_field.gui_input.connect(_play_input)
	add_child(_field)
	_chip = _label(Rect2(36, 16, 610, 48), 27)
	_caption = _label(Rect2(185, 412, 910, 54), 28)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.text = "点击或按空格乘风跃升，收集星辰，避开山体"
	_action = Button.new()
	_action.name = "FlightAction"
	_action.text = "开始御风"
	_action.position = Vector2(540, 484)
	_action.size = Vector2(200, 65)
	_action.add_theme_font_override("font", Art.FONT)
	_action.add_theme_font_size_override("font_size", 29)
	_action.pressed.connect(_action_pressed)
	_field.add_child(_action)
	resized.connect(_layout)
	_layout()
	_load_art()
	_update_hud()
	_action.grab_focus()
	set_process(false)


func _label(rect: Rect2, points: int) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", Art.FONT)
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", Color("#fff0ca"))
	label.add_theme_color_override("font_outline_color", Color("#1a150e"))
	label.add_theme_constant_override("outline_size", 5)
	_field.add_child(label)
	return label


func _layout() -> void:
	var fit := maxf(0.05, minf((size.x - 24.0) / AREA.x, (size.y - 24.0) / AREA.y))
	_field.position = (size - AREA * fit) * 0.5
	_field.scale = Vector2(fit, fit)


func _load_art() -> void:
	var names: Array[String] = ["yufeng_bg1.jpg", "yufeng_bg2.jpg", "fb_nanhua.png", "fb_niao.png", "fb_win_bg.png", "fb_fail_bg.png"]
	for row: Dictionary in Flight.Source.TERRAIN.values():
		names.append(String(row.picture))
	for file: String in names:
		var path := ROOT + file
		var texture: Texture2D
		if ResourceLoader.exists(path):
			texture = load(path) as Texture2D
		elif FileAccess.file_exists(path):
			var image := Image.load_from_file(path)
			if image != null and not image.is_empty():
				texture = ImageTexture.create_from_image(image)
		if texture != null:
			_assets[file] = texture
	_field.queue_redraw()


func _action_pressed() -> void:
	if not _game.terminal.is_empty():
		command_ready.emit(Flight.command(_flaps))
		return
	if _running:
		return
	_running = true
	_action.hide()
	_caption.hide()
	set_process(true)


func _play_input(event: InputEvent) -> void:
	if not _running:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_queued = true
		_field.accept_event()
	elif event is InputEventScreenTouch and not event.pressed:
		_queued = true
		_field.accept_event()


func _input(event: InputEvent) -> void:
	if _running and event is InputEventKey and event.physical_keycode == KEY_SPACE:
		if not event.pressed:
			_queued = true
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_accum += delta
	var dt := 1.0 / Flight.HZ
	while _accum >= dt and _game.terminal.is_empty():
		_accum -= dt
		if _queued:
			_flaps.append(_game.tick)
		_game.step(_queued)
		_queued = false
	_update_hud()
	_field.queue_redraw()
	if _game.terminal.is_empty():
		return
	_running = false
	set_process(false)
	_caption.text = ("抵达终点 · 获得 %d 星" if _game.terminal == "arrived" else "飞行未达成 · 已获得 %d 星") % _game.caught.size()
	_caption.show()
	_action.text = "返回牌桌"
	_action.show()
	_action.grab_focus()


func _update_hud() -> void:
	_chip.text = "御风　星辰 %d/3　%.1f 秒" % [_game.caught.size(), maxf(0.0, (float(Flight.LAST_TICK) - _game.tick) / Flight.HZ)]


func _tex_at(canvas: Control, file: String, point: Vector2, factor: Vector2) -> bool:
	var tex: Texture2D = _assets.get(file)
	if tex == null:
		return false
	var bounds := tex.get_size() * factor
	canvas.draw_texture_rect(tex, Rect2(point - bounds * 0.5, bounds), false)
	return true


func paint(canvas: Control) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, AREA), Color("#293d49"))
	var pan := minf(_game.distance(), Flight.WIDTH * 0.8 - 200.0) * 0.5
	for i in 3:
		var left := AREA.x * i - fposmod(pan, AREA.x)
		var tex: Texture2D = _assets.get("yufeng_bg%d.jpg" % (i % 2 + 1))
		if tex != null:
			canvas.draw_texture_rect(tex, Rect2(Vector2(left, 0), AREA), false)
	for i in Flight.Source.ROUTE.size():
		var row: Array = Flight.Source.ROUTE[i]
		if i in _game.caught:
			continue
		var data: Dictionary = Flight.Source.TERRAIN[row[0]]
		var at := Vector2(float(row[1]) - _game.scroll(), AREA.y - float(row[2]))
		if at.x < -330 or at.x > AREA.x + 330:
			continue
		if not _tex_at(canvas, String(data.picture), at, data.scale):
			if float(data.radius) > 0.0:
				canvas.draw_circle(at, float(data.radius), Color("#ffca55"))
			elif not data.edges.is_empty():
				var vertices := PackedVector2Array()
				for point: Vector2 in data.edges:
					vertices.append(at + Vector2(point.x, -point.y) * data.scale * 0.9)
				vertices.append(vertices[0])
				canvas.draw_polyline(vertices, Color("#8c8f80"), 5.0, true)
	var bird := Vector2(_game.screen_bird_x(), AREA.y - _game.y)
	if (not _tex_at(canvas, "fb_nanhua.png", bird, Vector2(0.6, 0.6))
			and not _tex_at(canvas, "fb_niao.png", bird, Vector2(0.6, 0.6))):
		canvas.draw_circle(bird, 23.0, Color("#f2d590"))
	canvas.draw_rect(Rect2(20, 12, 398, 57), Color(0.04, 0.04, 0.06, 0.67))
	if not _game.terminal.is_empty():
		canvas.draw_rect(Rect2(0, 355, AREA.x, 245), Color(0.06, 0.04, 0.03, 0.73))
