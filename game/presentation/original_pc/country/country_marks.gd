extends Control
## Presentation only. Gains serialize center -> seat; counters reconcile from
## the projection, so seeking, skipping or canceling a clip cannot change them.

signal grant_started(sequence: int, seat: int, key: StringName)

const Art := preload("res://presentation/original_pc/country/country_mark_art.gd")
const CountryArt := preload("res://presentation/original_pc/country/country_art.gd")
const Clip := preload("res://presentation/original_pc/tricks/group_trick_clip.gd")
const TriangleGroup := preload("res://presentation/original_pc/tricks/group_trick_effect.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const MAX_QUEUE := 16
const MAX_ICONS := 12
# The original queue's next-item delay runs in parallel with the flight.
const FLY := 0.20

var _resources := {}
var _loading := true
var _pivot: Node2D
var _slots: Array[TriangleGroup.Slot] = []
var _additive := CanvasItemMaterial.new()
var _flyout: Sprite2D
var _waiting: Array[Dictionary] = []
var _active := {}
var _clip: Clip
var _elapsed := 0.0
var _tick := -1
var _tail := -1
var _last_projection := -1
var _owners := {}
var _origins := {}
var _units := {}


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	texture_filter = TEXTURE_FILTER_LINEAR
	z_index = 2
	_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_pivot = Node2D.new()
	add_child(_pivot)
	_pivot.hide()
	_flyout = Sprite2D.new()
	add_child(_flyout)
	_flyout.hide()
	resized.connect(_fit_pivot)
	_fit_pivot()
	set_process(false)
	var paths := PackedStringArray()
	for key: StringName in Art.INFO:
		paths.append(Art.clip_path(key))
		paths.append(Art.small_path(key))
	Loads.live().prepare(paths, _receive)


func _receive(resources: Dictionary) -> void:
	if not is_inside_tree():
		return
	_resources = resources
	_loading = false
	queue_redraw()


func _fit_pivot() -> void:
	_pivot.position = size * 0.5
	_pivot.scale = Vector2.ONE * minf(size.x / TriangleGroup.DESIGN.x, size.y / TriangleGroup.DESIGN.y)


func position_rails(origins: Dictionary, units: Dictionary) -> void:
	if origins != _origins or units != _units:
		_origins = origins
		_units = units
		queue_redraw()


func reconcile(players: Array, tail: int) -> void:
	if tail < _last_projection:
		reset()
	_last_projection = tail
	var counts := {}
	for player: Dictionary in players:
		if player.alive:
			var marks: Dictionary = player.get("gz_marks", {})
			if marks.values().any(func(amount: int) -> bool: return amount > 0):
				counts[int(player.id)] = marks
	if counts != _owners:
		_owners = counts
		queue_redraw()


func offer(events: Array[Dictionary], seats: int) -> void:
	for event in events:
		if not Art.event_matches(event, seats, 1) or int(event.seq) <= _tail:
			continue
		_tail = int(event.seq)
		if _waiting.size() < MAX_QUEUE:
			_waiting.append({"seq": _tail, "seat": int(event.actor), "key": StringName(event.mark)})
	if not _waiting.is_empty():
		set_process(true)
		queue_redraw()
		if _active.is_empty() and not _loading:
			_start_next()


func reset() -> void:
	stop()
	_tail = -1
	_last_projection = -1
	_owners.clear()
	queue_redraw()


func stop() -> void:
	_waiting.clear()
	_close_active()
	set_process(false)


func _close_active() -> void:
	_active = {}
	_clip = null
	_tick = -1
	_elapsed = 0.0
	_pivot.hide()
	_flyout.hide()
	_flyout.texture = null
	for slot in _slots:
		slot.hide()
		slot.page = null
		slot.pose = {}
		slot.queue_redraw()
	queue_redraw()


func _start_next() -> void:
	while not _waiting.is_empty():
		var entry: Dictionary = _waiting.pop_front()
		var key: StringName = entry.key
		var clip := _resources.get(Art.clip_path(key)) as Clip
		# A broken/missing optional effect cannot hide the owned icon or hold the queue.
		if clip == null or clip.atlas == null or not clip.prepare(Art.TICKS, int(Art.INFO[key][2]), 96, false):
			continue
		_clip = clip
		_active = entry
		_elapsed = 0.0
		_flyout.texture = CountryArt.mark(String(key))
		_pivot.show()
		_seek(0)
		queue_redraw()
		grant_started.emit(int(entry.seq), int(entry.seat), key)
		return
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	if _loading:
		return
	if _active.is_empty():
		_start_next()
		return
	_elapsed += delta
	var into := _elapsed - _clip.duration()
	if into >= FLY:
		_close_active()
		_start_next()
	elif into >= 0.0:
		_pivot.hide()
		_move_icon(into / FLY)
	else:
		_seek(floori(_elapsed * 60.0))


func _seek(tick: int) -> void:
	if tick == _tick:
		return
	_tick = tick
	var frame := _clip.frame(tick)
	while _slots.size() < frame.size():
		var slot := TriangleGroup.Slot.new()
		_pivot.add_child(slot)
		_slots.append(slot)
	for i in _slots.size():
		var slot := _slots[i]
		slot.visible = i < frame.size()
		if slot.visible:
			slot.page = _clip.atlas
			slot.pose = frame[i]
			slot.material = _additive if slot.pose.blend == 1 else null
			slot.queue_redraw()


func _concealed(seat: int, key: StringName) -> int:
	var count := int(not _active.is_empty() and _active.seat == seat and _active.key == key)
	for entry in _waiting:
		count += int(entry.seat == seat and entry.key == key)
	return count


func _move_icon(t: float) -> void:
	var seat := int(_active.seat)
	if _flyout.texture == null or not _origins.has(seat):
		return
	var key: StringName = _active.key
	var index := 0
	for candidate: StringName in Art.INFO:
		var owned: int = _owners.get(seat, {}).get(String(candidate), 0)
		var visible_count := maxi(0, owned - _concealed(seat, candidate))
		index += visible_count
		if candidate == key:
			break
	var at := _icon_rect(seat, mini(index, MAX_ICONS - 1), Vector2(30, 34)).get_center()
	var source_unit := _pivot.scale.x
	var target_unit := float(_units[seat]) * (30.0 / 40.0)
	_flyout.position = _pivot.position.lerp(at, t)
	_flyout.scale = Vector2.ONE * lerpf(source_unit, target_unit, t)
	_flyout.show()


func _icon_rect(seat: int, index: int, art_size: Vector2) -> Rect2:
	var unit := float(_units[seat])
	var stride := Vector2((index % 3) * 30.0, -floorf(index / 3.0) * 30.0) * unit
	return Rect2(_origins[seat] + stride, art_size * unit)


func _draw() -> void:
	for seat: int in _owners:
		if not _origins.has(seat):
			continue
		var counts: Dictionary = _owners[seat]
		var index := 0
		for key: StringName in Art.INFO:
			var icon := _resources.get(Art.small_path(key)) as Texture2D
			if icon == null:
				continue
			var count := clampi(int(counts.get(String(key), 0)) - _concealed(seat, key), 0, MAX_ICONS - index)
			for i in count:
				draw_texture_rect(icon, _icon_rect(seat, index, icon.get_size()), false)
				index += 1
