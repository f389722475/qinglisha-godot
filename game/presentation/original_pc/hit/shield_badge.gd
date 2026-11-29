extends Node2D
## UIHpBar 532–689: add play, damage play1, idle play2.
signal compact_changed

const Spine := preload("res://appearance/pc_spine36.gd")
const ICON := preload("res://assets/local/original_pc/character_inspection/game_shield.png")
const NUMBER := preload("res://assets/local/original_pc/player/wenq.ttf")
const TRACK_IDLE := "play2"

var target := 0
var value := 0
var track := ""
var last_event := ""
var _icon: Sprite2D
var _text: Label
var _rig: Spine
var _spine_missing := false
var _configured_motion := false
var _elapsed := 0.0


func _ready() -> void:
	_icon = Sprite2D.new()
	_icon.name = "ShieldBackground"
	_icon.texture = ICON
	add_child(_icon)
	_text = Label.new()
	_text.name = "ShieldNumber"
	_text.add_theme_font_override(&"font", NUMBER)
	_text.add_theme_font_size_override(&"font_size", 24)
	_text.add_theme_color_override(&"font_color", Color8(255,254,254))
	_text.add_theme_color_override(&"font_outline_color", Color8(42,33,0))
	_text.add_theme_constant_override(&"outline_size", 2)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.position = Vector2(-14, -17)
	_text.size = Vector2(32, 32)
	add_child(_text)
	set_process(false)
	hide()


func present(next: int, animate: bool, transition := false) -> void:
	var old_motion := _configured_motion
	_configured_motion = animate
	if next == target:
		if old_motion != animate:
			_set_rest_pose()
		return
	value = target # Finish an interrupted receipt before the next one starts.
	target = next
	if transition and animate:
		var next_track := "play" if next > value else "play1"
		# An entering badge starts at the new count on its authored event;
		# zero is hidden until that cue rather than being shown as armor.
		_set_number(value)
		if _play(next_track, false):
			_set_compact(true)
			return
	_set_rest_pose()


func _set_compact(active: bool) -> void:
	if visible == active:
		return
	visible = active
	compact_changed.emit()


func _set_number(number: int) -> void:
	value = number
	_text.text = str(number)
	_text.visible = number > 0


func _play(key: String, loop: bool) -> bool:
	if _spine_missing:
		return false
	if _rig == null:
		var rig := Spine.new()
		if not rig.open_effect(Spine.SHIELD, key, loop):
			rig.free()
			_spine_missing = true
			return false
		_rig = rig
		add_child(_rig)
		move_child(_rig, _text.get_index())
	elif not _rig.play_track(key, loop):
		return false
	track = key
	last_event = ""
	_elapsed = 0.0
	_rig.show()
	set_process(true)
	_take_keys()
	return true


func _set_rest_pose() -> void:
	_set_number(target)
	if not (_configured_motion and target > 0 and _play(TRACK_IDLE, true)):
		track = ""
		if _rig != null:
			_rig.hide()
		set_process(false)
	_set_compact(target > 0)


func _take_keys() -> bool:
	var completed := false
	for row: Array in _rig.take_track_events():
		if row[0] == "event" and track != TRACK_IDLE:
			last_event = String(row[1])
			_set_number(target)
		elif row[0] == "complete":
			completed = true
	return completed


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_elapsed += delta
	if not _rig.advance(delta):
		_spine_missing = true
		_set_rest_pose()
		return
	var completed := _take_keys()
	if track != TRACK_IDLE and (completed or _elapsed >= _rig.duration):
		_set_rest_pose()
