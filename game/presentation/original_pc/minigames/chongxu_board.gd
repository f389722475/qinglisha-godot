extends "res://presentation/original_pc/minigames/hero_game_shell.gd"
## Fixed-tick logical field; only reflow its projection. The match validates the direction tape, never a claimed score.
signal cue(key: String)
const Game := preload("res://rules/pc_native_chongxu_game.gd")
const BOX := Rect2(185, 42, 910, 530)
const SPATH := "res://assets/local/original_pc/chongxu/sprites.json"
var state := Game.start()
var meta: Dictionary = {}
var tape: Array = []
var direction := 0
var last_direction := 0
var pointer := -1
var active := false
var finished := false
var accum := 0.0
var run_from := 0
var pose := "daiji"


func _ready() -> void:
	super()
	mount_art("chongxu", ["board.jpg", "daiji.png", "walk.png", "play.png", "play3.png", "play5.png", "arrow_normal.png", "arrow_pressed.png", "score_bg.png"])
	if FileAccess.file_exists(SPATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SPATH))
		if parsed is Dictionary:
			meta = parsed
	field.gui_input.connect(_point)
	stats.text = "冲虚 · 集灵"
	caption.text = "左右移动，接住莲花，避开雷球"
	action.text = "开始集灵"
	action.pressed.connect(_begin)


func _begin() -> void:
	if active or finished:
		return
	active = true
	action.hide()
	caption.hide()
	stats.text = "集灵  0 / 5"


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		direction = 0
		pointer = -1


func _point(e: InputEvent) -> void:
	if not active:
		return
	if e is InputEventScreenTouch:
		if e.pressed and pointer < 0:
			pointer = e.index
			direction = -1 if e.position.x < FIELD.x * 0.5 else 1
		elif not e.pressed and pointer == e.index:
			pointer = -1
			direction = 0
	elif e is InputEventScreenDrag and e.index == pointer:
		direction = -1 if e.position.x < FIELD.x * 0.5 else 1
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION:
		direction = (-1 if e.position.x < FIELD.x * 0.5 else 1) if e.pressed else 0
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION:
		direction = -1 if e.position.x < FIELD.x * 0.5 else 1
	else:
		return
	field.accept_event()


func _input(e: InputEvent) -> void:
	# Release is also caught outside the field so a dragged-out finger/mouse cannot leave a direction latched.
	if active and ((e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and pointer < 0) or (e is InputEventScreenTouch and not e.pressed and e.index == pointer)):
		direction = 0
		pointer = -1


func _process(delta: float) -> void:
	if not active:
		return
	var d := direction
	var l := Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)
	var r := Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)
	if l or r:
		d = int(r) - int(l)
	accum += delta
	while accum >= float(Game.DT_MS) / 1000.0 and not state.done:
		accum -= float(Game.DT_MS) / 1000.0
		if d != last_direction:
			tape.append([state.tick, d])
			last_direction = d
		var now_pose := "daiji" if d == 0 else "walk"
		if now_pose != pose:
			pose = now_pose
			run_from = int(state.tick)
		var old := int(state.score)
		var contacts := int(state.contacts)
		Game.advance(state, d)
		if contacts != int(state.contacts):
			cue.emit("cx_gain" if int(state.score) > old else "cx_loss")
		stats.text = "集灵  %d / 5" % int(state.score)
	field.queue_redraw()
	if state.done:
		active = false
		finished = true
		command_ready.emit(Game.encode(tape))


func _sprite(c: Control, key: String, at: Vector2, ticks: int, face := 1) -> void:
	if not meta.has(key) or not textures.has(key + ".png"):
		return
	var a: Dictionary = meta[key]
	var n := int(floor(float(ticks * Game.DT_MS) * int(a.frames) / (1000.0 * float(a.duration)))) % int(a.frames)
	var cell := Vector2(a.size[0], a.size[1])
	var pivot := Vector2(a.pivot[0], a.pivot[1])
	var src := Rect2(Vector2(n % int(a.columns), floori(float(n) / int(a.columns))) * cell, cell)
	c.draw_set_transform(at, 0, Vector2(float(face), 1))
	c.draw_texture_rect_region(textures[key + ".png"], Rect2(-pivot, cell), src)
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


func _arrow(c: Control, at: Vector2, face: int) -> void:
	c.draw_set_transform(at, 0, Vector2(float(face), 1))
	draw_art(c, "arrow_pressed.png" if direction == face and active else "arrow_normal.png", Rect2(-36, -36, 72, 72))
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


func paint(c: Control) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, FIELD), Color("#241b26"))
	draw_art(c, "board.jpg", Rect2(86, 10, 1108, 574))
	draw_art(c, "score_bg.png", Rect2(12, 8, 220, 54))
	var base := BOX.position + Vector2(0, BOX.size.y)
	for item: Dictionary in state.items:
		var key: String = ["", "play3", "play", "play5"][int(item.kind)]
		_sprite(c, key, base + Vector2(item.x, -float(item.y) / 1000.0), int(state.tick) - int(item.born))
	_sprite(c, pose, base + Vector2(float(state.x) / 1000.0, 0), int(state.tick) - run_from, int(state.face))
	_arrow(c, Vector2(90, 521), -1)
	_arrow(c, Vector2(1190, 521), 1)
