extends Control
## Original PC 4.6.1.0: persistent aozhan_huo below the one-shot
## aozhan_touxiang. Only the projection owns the state's lifetime.

signal intro_finished

const Clip := preload("res://presentation/original_pc/tricks/group_trick_clip.gd")
const TriangleGroup := preload("res://presentation/original_pc/tricks/group_trick_effect.gd")
const Assets := preload("res://appearance/local_resources.gd")
const BASE := "original_pc/country_fierce/"
const HINT := "鏖战，你的桃只能当做杀或闪"
const FADE_SECONDS := 0.30

var _fire: Clip
var _intro: Clip
var _fire_slot: TriangleGroup.Slot
var _intro_pivot: Node2D
var _intro_slots: Array[TriangleGroup.Slot] = []
var _additive := CanvasItemMaterial.new()
var _loaded := false
var _active := false
var _moving := false
var _fire_clock := 0.0
var _intro_clock := 0.0
var _fire_tick := -1
var _intro_tick := -1


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	texture_filter = TEXTURE_FILTER_LINEAR
	clip_contents = true
	_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_fire_slot = TriangleGroup.Slot.new()
	_fire_slot.name = "FierceFire"
	_fire_slot.z_index = 2
	add_child(_fire_slot)
	_intro_pivot = Node2D.new()
	_intro_pivot.name = "FierceIntro"
	_intro_pivot.z_index = 10
	add_child(_intro_pivot)
	for _i in 2:
		var slot := TriangleGroup.Slot.new()
		_intro_pivot.add_child(slot)
		_intro_slots.append(slot)
	_intro_pivot.hide()
	hide()
	set_process(false)
	resized.connect(_layout)
	_layout()


func reconcile(active: bool, motion: bool, entry: bool) -> void:
	var new_state := active and not _active
	_active = active
	_moving = active and motion
	if not active:
		cancel_intro()
		hide()
		_fire_tick = -1
		_fire_clock = 0.0
		set_process(false)
		return
	if not _loaded:
		_loaded = true
		_fire = _load_clip("aozhan_huo", 81, 1, false)
		_intro = _load_clip("aozhan_touxiang", 61, 2, true)
	show()
	if new_state:
		# Restored snapshots have no entry fade or transient audio.
		_fire_clock = 0.0 if entry else FADE_SECONDS
		_fire_tick = -1
	if entry and _moving and _intro != null:
		_intro_clock = 0.0
		_intro_tick = -1
		_intro_pivot.show()
		_render_intro()
	elif not _moving:
		cancel_intro()
	_render_fire()
	set_process(_moving or intro_running())


func intro_running() -> bool:
	return _intro_pivot.visible


func cancel_intro() -> void:
	if intro_running():
		_intro_pivot.hide()
		intro_finished.emit()


func _load_clip(stem: String, count: int, runs: int, blank: bool) -> Clip:
	var clip := Assets.get_local(BASE + stem + ".tres") as Clip
	return clip if clip != null and clip.atlas != null and clip.prepare(count, runs, 24, blank) else null


func _layout() -> void:
	var ratio := size / TriangleGroup.DESIGN
	_fire_slot.position = size * 0.5
	_fire_slot.scale = ratio
	_intro_pivot.position = size * 0.5
	_intro_pivot.scale = Vector2.ONE * minf(ratio.x, ratio.y)


func _process(delta: float) -> void:
	if _moving:
		_fire_clock += delta
		_render_fire()
	if intro_running():
		_intro_clock += delta
		if _intro_clock >= _intro.duration():
			cancel_intro()
		else:
			_render_intro()


func _render_fire() -> void:
	if _fire == null:
		return
	# Use the 80 sample intervals; the authored endpoint is not part of
	# the repeated track. A reduced-motion baseline uses an opaque pose.
	var t := fposmod(_fire_clock, _fire.duration()) if _moving else FADE_SECONDS
	var tick := clampi(floori(t * 60.0 + 0.00001), 0, _fire.ticks() - 2)
	_fire_slot.modulate.a = minf(1.0, _fire_clock / FADE_SECONDS) if _moving else 1.0
	if _fire_tick != tick:
		_fire_tick = tick
		_paint([_fire_slot], _fire, tick)


func _render_intro() -> void:
	var tick := clampi(floori(_intro_clock * 60.0), 0, _intro.ticks() - 1)
	if _intro_tick != tick:
		_intro_tick = tick
		_paint(_intro_slots, _intro, tick)


func _paint(slots: Array, clip: Clip, tick: int) -> void:
	var frame := clip.frame(tick)
	for i in slots.size():
		var slot: TriangleGroup.Slot = slots[i]
		slot.visible = i < frame.size()
		if slot.visible:
			slot.page = clip.atlas
			slot.pose = frame[i]
			slot.material = _additive if slot.pose.blend == 1 else null
			slot.queue_redraw()
