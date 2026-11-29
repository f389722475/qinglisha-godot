extends "res://presentation/original_pc/minigames/hero_game_shell.gd"
## Slice inputs are time/position records. Visual card faces come from the same
## local original-PC atlas as the hand; no image identifies a physical card.
const Slice := preload("res://rules/pc_native_zhengjing_slice.gd")
const C := preload("res://content/identity_catalog.gd")
const Hand := preload("res://presentation/original_pc/hand/hand_art.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")

var _seed := 1
var _books: Array[Dictionary] = []
var _icons: Array[Texture2D] = []
var _game: Slice
var _trace: Array[PackedInt32Array] = []
var _running := false
var _drag := false
var _previous := Vector2i.ZERO
var _last_input_tick := -1
var _in_tick := 0
var _elapsed := 0.0


func configure(spec: Dictionary) -> void:
	_seed = int(spec.seed)
	_books.assign(spec.books)


func _ready() -> void:
	super._ready()
	_game = Slice.new(_seed, _books.size())
	field.gui_input.connect(_gesture)
	for face: Dictionary in _books:
		var spell := int(Tile.SPELLS.get(face.type, Tile.M.RETAIL_ART.get(face.type, Tile.Y.RETAIL_ART.get(face.type, C.Special.ART.get(face.type, 0)))))
		_icons.append(Hand.frame_texture(StringName("card_texture_%d" % spell)))
	mount_art("zhengjing", ["zj_bg.png", "zj_bomb.png", "zj_fruit_bg.png", "zj_bar.png", "zj_bar_bg.png", "zj_item_bg.png"])
	_update_caption()
	caption.text = "按住鼠标或滑动切书，集齐每种四卷即可获得相应的牌"
	action.text = "开始整经"
	action.pressed.connect(_action_pressed)
	action.grab_focus()
	set_process(false)


func _action_pressed() -> void:
	if not _game.terminal.is_empty():
		command_ready.emit(Slice.command(_trace))
		return
	if _running:
		return
	_running = true
	caption.hide()
	action.hide()
	set_process(true)


func _point(pos: Vector2) -> Vector2i:
	return Vector2i(clampi(roundi(pos.x), 0, Slice.WIDTH - 1), clampi(roundi(pos.y), 0, Slice.HEIGHT - 1))


func _gesture(event: InputEvent) -> void:
	if not _running or not _game.terminal.is_empty():
		return
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) or event is InputEventScreenTouch:
		_drag = event.pressed
		_previous = _point(event.position)
		field.accept_event()
	elif _drag and (event is InputEventMouseMotion or event is InputEventScreenDrag):
		var point := _point(event.position)
		if point == _previous or _trace.size() >= Slice.MAX_SEGMENTS:
			return
		if _last_input_tick != _game.tick:
			_last_input_tick = _game.tick
			_in_tick = 0
		if _in_tick >= 4:
			return
		_in_tick += 1
		_trace.append(PackedInt32Array([_game.tick, _previous.x, _previous.y, point.x, point.y]))
		_game.hit(Vector2(_previous), Vector2(point))
		_previous = point
		field.accept_event()


func _process(delta: float) -> void:
	_elapsed += delta
	_game.advance(mini(Slice.END, floori(_elapsed * Slice.HZ)))
	_update_caption()
	field.queue_redraw()
	if not _game.terminal.is_empty():
		_running = false
		_drag = false
		set_process(false)
		caption.text = ("触及爆竹" if _game.terminal == "bomb" else "整经结束") + " · 获得 %d 张牌" % _game.found.size()
		caption.show()
		action.text = "返回牌桌"
		action.show()
		action.grab_focus()


func _update_caption() -> void:
	stats.text = "整经　剩余 %.1f 秒　集齐四卷获得牌 · 避开爆竹" % maxf(0.0, (Slice.END - _game.tick) / float(Slice.HZ))


func _book(canvas: Control, group: int, at: Vector2, angle: float) -> void:
	var face: Dictionary = _books[group]
	canvas.draw_set_transform(at, angle)
	if not draw_art(canvas, "zj_fruit_bg.png", Rect2(-54.5, -51.5, 109, 103)):
		canvas.draw_circle(Vector2.ZERO, Slice.RADIUS, Color("#6d3626"))
	var art := _icons[group]
	if art != null:
		canvas.draw_texture_rect(art, Rect2(-31, -29, 62, 54), false)
	var name := C.card_name(face.type, face.get("nature", ""))
	var length := Art.FONT.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	print_at(canvas, name, Vector2(-length * 0.5, 31), 17)
	canvas.draw_set_transform(Vector2.ZERO)


func paint(canvas: Control) -> void:
	if _game == null:
		return
	if not draw_art(canvas, "zj_bg.png", Rect2(Vector2.ZERO, FIELD)):
		canvas.draw_rect(Rect2(Vector2.ZERO, FIELD), Color("#433225"))
	var counts := _game.group_hits()
	var stride := minf(205.0, FIELD.x / float(maxi(1, _books.size())))
	for i in _books.size():
		var at := Vector2((FIELD.x - stride * _books.size()) * 0.5 + stride * i, 70.0)
		draw_art(canvas, "zj_item_bg.png", Rect2(at, Vector2(stride - 8, 55)))
		var face: Dictionary = _books[i]
		var name := C.card_name(face.type, face.get("nature", ""))
		print_at(canvas, "%s　%d/%d" % [name, counts[i], Slice.COPIES], at + Vector2(10, 25), 20)
		var rail := Rect2(at + Vector2(10, 36), Vector2(stride - 29, 5))
		draw_art(canvas, "zj_bar_bg.png", rail)
		rail.size.x *= float(counts[i]) / Slice.COPIES
		if rail.size.x > 0.0:
			draw_art(canvas, "zj_bar.png", rail)
	for item: Dictionary in _game.live:
		if int(item.group) >= 0:
			_book(canvas, int(item.group), item.at, float(item.angle))
		else:
			canvas.draw_set_transform(item.at, float(item.angle))
			if not draw_art(canvas, "zj_bomb.png", Rect2(-Slice.BOMB_HALF, Slice.BOMB_HALF * 2)):
				canvas.draw_rect(Rect2(-Slice.BOMB_HALF, Slice.BOMB_HALF * 2), Color("#ce331a"))
			canvas.draw_set_transform(Vector2.ZERO)
	for i in range(_trace.size() - 1, maxi(-1, _trace.size() - 9), -1):
		var stroke: PackedInt32Array = _trace[i]
		var alpha := 1.0 - (_game.tick - stroke[0]) / 10.0
		if alpha > 0:
			canvas.draw_line(Vector2(stroke[1], stroke[2]), Vector2(stroke[3], stroke[4]), Color(1.0, 0.87, 0.62, alpha), 5.0, true)
	if not _running:
		canvas.draw_rect(Rect2(0, 391, FIELD.x, 209), Color(0.07, 0.045, 0.024, 0.72))
