extends Control
## One input-transparent presenter for the ordinary PC full-table SpellEffect.
## No authority over accepted choices, target states or replay cursors.

signal started(sequence: int, card: StringName, duration: float)

const Clip := preload("res://presentation/original_pc/tricks/group_trick_clip.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const BASE := "res://assets/local/original_pc/group_tricks/"
const EXPECTED_TICKS := {&"nanman": 81, &"wanjian": 91}
const MOUYI_TICKS := {&"play1":123,&"play2":121,&"play3":125,&"play4":121}
const DESIGN := Vector2(1334.0, 750.0)

class Slot extends Node2D:
	var page: Texture2D
	var pose := {}

	func _draw() -> void:
		if page != null and not pose.is_empty():
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), pose.index, pose.xy,
				pose.ink, pose.uv, PackedInt32Array(), PackedFloat32Array(), page.get_rid())

var _pivot: Node2D
var _slots: Array[Slot] = []
var _additive := CanvasItemMaterial.new()
var _assets := {}
var _clip: Clip
var _atlas: Texture2D
var _card: StringName
var _pending: StringName
var _generation := 0
var _tail := -1
var _observed_revision := 0
var _requested_revision := 0
var _seq := -1
var _tick := -1
var _clock := 0.0
var _prepared := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	focus_mode = FOCUS_NONE
	clip_contents = true
	texture_filter = TEXTURE_FILTER_LINEAR
	_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	set_process(false)
	resized.connect(_layout)


func prepare() -> void:
	if _prepared:
		return
	_prepared = true
	var paths := PackedStringArray()
	for card: StringName in EXPECTED_TICKS:
		paths.append(_path(card))
	Loads.live().prepare(paths, _cache)


func observe(revision: int) -> void:
	if revision < _observed_revision:
		reset()
	_observed_revision = revision
	if not _pending.is_empty() and revision != _requested_revision:
		# A late load must not pop into a more recent action.
		stop()


func offer(event: Dictionary) -> void:
	var card := StringName(event.get("card", ""))
	var seq := int(event.get("seq", -1))
	if event.get("kind") != "use" or not event.has("shown") or not EXPECTED_TICKS.has(card) or seq <= _tail:
		return
	_offer_key(card,seq)

func offer_wurong(event:Dictionary)->void:
	var key:=StringName(event.get("native_clip",""))
	var seq:=int(event.get("seq",-1))
	if event.get("kind")!="strategy_result" or event.get("native_spell_id")!=1186 or not MOUYI_TICKS.has(key) or seq<=_tail:return
	_offer_key(key,seq)

func _offer_key(card:StringName,seq:int)->void:
	_tail = seq
	stop()
	_pending = card
	_seq = seq
	_requested_revision = _observed_revision
	if _start_if_ready():
		return
	var paths := PackedStringArray([_path(card)])
	Loads.live().prepare(paths, _deliver.bind(_generation))


func stop() -> void:
	_generation += 1
	_pending = &""
	_card = &""
	_seq = -1
	_clip = null
	_atlas = null
	_tick = -1
	set_process(false)
	if _pivot != null:
		_pivot.hide()
	for slot in _slots:
		slot.page = null
		slot.pose = {}
		slot.hide()
		slot.queue_redraw()


func reset() -> void:
	stop()
	_tail = -1
	_observed_revision = 0


func _cache(resources: Dictionary) -> void:
	for path: String in resources:
		_assets[path] = resources[path]


func _deliver(resources: Dictionary, generation: int) -> void:
	if is_inside_tree():
		_cache(resources)
		if generation == _generation and not _pending.is_empty():
			_start_if_ready()


func _start_if_ready() -> bool:
	var key := _pending
	var clip := _assets.get(_path(key)) as Clip
	var atlas := clip.atlas if clip != null else null
	if clip == null or atlas == null:
		return false
	if MOUYI_TICKS.has(key):
		if not clip.prepare(MOUYI_TICKS[key],4,101,false,true):return false
	elif not clip.prepare(EXPECTED_TICKS[key]):
		return false
	_pending = &""
	_card = key
	_clip = clip
	_atlas = atlas
	_clock = 0.0
	if _pivot == null:
		_pivot = Node2D.new()
		add_child(_pivot)
		for _i in Clip.MAX_RUNS:
			var slot := Slot.new()
			_pivot.add_child(slot)
			_slots.append(slot)
	_layout()
	_pivot.show()
	_seek(0)
	set_process(true)
	started.emit(_seq, _card, _clip.duration())
	return true


func _layout() -> void:
	if _pivot != null:
		_pivot.position = size * 0.5
		_pivot.scale = Vector2.ONE * maxf(0.01, minf(size.x / DESIGN.x, size.y / DESIGN.y))


func _process(delta: float) -> void:
	_clock += delta
	if _clock >= _clip.duration():
		stop()
		return
	_seek(floori(_clock * 60.0))


func _seek(tick: int) -> void:
	if _tick == tick:
		return
	_tick = tick
	var frame := _clip.frame(tick)
	for i in _slots.size():
		var slot := _slots[i]
		slot.visible = i < frame.size()
		if not slot.visible:
			continue
		slot.pose = frame[i]
		slot.page = _atlas
		slot.material = _additive if slot.pose.blend == 1 else null
		slot.queue_redraw()


static func _path(card: StringName) -> String:
	if MOUYI_TICKS.has(card):return "res://assets/local/original_pc/wurong_spine/"+String(card)+"_poses.tres"
	return BASE + String(card) + "_poses.tres"
