extends "res://presentation/original_pc/minigames/hero_game_shell.gd"
## A responsive local scratch surface; the match validates the actual input
## trace. Native texture/timing assets are not substituted with another build.
const Scratch := preload("res://rules/pc_native_pingcai_scratch.gd")
const PLATE := Rect2(329, 86, 622, 322)
const COLORS := [Color("#794138"), Color("#7b5736"), Color("#3b6770"), Color("#4d6554")]
var _treasure := 0
var _skip := ""
var _trace := PackedStringArray()
var _cleared := {}
var _last := Vector2i(-1, -1)
var _pressed := false
var _locked := false
var _born := 0


func configure(data: Dictionary) -> void:
	_treasure = int(data.treasure)
	_skip = String(data.skip_id)


func _ready() -> void:
	super._ready()
	caption.text = "按住并移动指针，擦去宝物表面的灰尘"
	action.text = "放弃评才"
	action.pressed.connect(_submit.bind(_skip))
	field.gui_input.connect(_handle)
	_born = Time.get_ticks_msec()
	_process(0.0)


func _submit(trace: String) -> void:
	if not _locked:
		_locked = true
		set_process(false)
		command_ready.emit(trace)


func _handle(event: InputEvent) -> void:
	if _locked:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed = PLATE.has_point(event.position)
			if _pressed:
				_sample(event.position)
		else:
			_lift()
			_pressed = false
		field.accept_event()
	elif event is InputEventMouseMotion and _pressed:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_sample(event.position)
		else:
			_lift()
			_pressed = false


func _lift() -> void:
	if _last.x >= 0 and _trace.size() < Scratch.LIMIT:
		_trace.append("/")
	_last = Vector2i(-1, -1)


func _sample(at: Vector2) -> void:
	if not PLATE.has_point(at):
		_lift()
		return
	if _trace.size() >= Scratch.LIMIT:
		return
	var p := Vector2i((at - PLATE.position) / PLATE.size * Vector2(Scratch.SIZE))
	if p == _last:
		return
	Scratch.mark(_cleared, p if _last.x < 0 else _last, p)
	_last = p
	_trace.append("%d,%d" % [p.x, p.y])
	field.queue_redraw()
	if _cleared.size() >= Scratch.GOAL:
		_submit(Scratch.command(_trace))


func _process(_delta: float) -> void:
	var left := maxf(0.0, Scratch.SECONDS - (Time.get_ticks_msec() - _born) / 1000.0)
	stats.text = "评才 · %s　　剩余 %.1f 秒　　擦拭 %d%%" % [
		Scratch.NAMES[_treasure], left, roundi(100.0 * _cleared.size() / (Scratch.TILES.x * Scratch.TILES.y))]


func paint(canvas: Control) -> void:
	canvas.draw_rect(PLATE.grow(6), Color("#1e1611"))
	canvas.draw_rect(PLATE, COLORS[_treasure])
	canvas.draw_rect(PLATE.grow(-16), Color("#dec387"), false, 2.0)
	var center := PLATE.get_center()
	canvas.draw_arc(center, 125.0, 0.0, TAU, 60, Color("#d5bb80"), 3.0, true)
	canvas.draw_arc(center, 112.0, 0.0, TAU, 60, Color("#b29052"), 2.0, true)
	print_at(canvas, Scratch.NAMES[_treasure], center + Vector2(-84, 23), 82)
	var cell := PLATE.size / Vector2(Scratch.TILES)
	for y in Scratch.TILES.y:
		for x in Scratch.TILES.x:
			var index := y * Scratch.TILES.x + x
			if not _cleared.has(index):
				var tone := 0.20 + 0.04 * float(posmod(x * 197 + y * 31 + x * y * 43, 7))
				canvas.draw_rect(Rect2(PLATE.position + Vector2(x, y) * cell, cell + Vector2(0.5, 0.5)),
					Color(tone, tone * 0.92, tone * 0.79, 1.0))
	canvas.draw_rect(PLATE, Color("#b79861"), false, 3.0)
