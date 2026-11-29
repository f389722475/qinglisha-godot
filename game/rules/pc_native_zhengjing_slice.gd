extends RefCounted
## PC Fruit_new: rising/rotating book groups, interleaved firecrackers,
## and segment hits. Match authority resolves only recorded drag geometry.
const Rng := preload("res://rules/match_rng.gd")
const HZ := 60
const SECONDS := 17 # shipped GameSpellConfig trial profile; online tiers are not bundled
const END := SECONDS * HZ
const WIDTH := 1280
const HEIGHT := 600
const PREFIX := "zhengjing/"
const MAX_SEGMENTS := 1400
const FIELDS := 5
const COPIES := 4 # per group in GameSpellConfig.lua:86–104
const RADIUS := 54.5
const BOMB_HALF := Vector2(22, 48)

var tick := 0
var terminal := ""
var live: Array[Dictionary] = []
var found: Array[int] = []
var _counts: Array[int] = []
var _schedule: Array[Dictionary] = []
var _next := 0


func _init(seed_value: int, group_count: int) -> void:
	var rng := Rng.new(seed_value)
	var bags: Array[int] = []
	for group in group_count:
		_counts.append(0)
		for i in COPIES:
			bags.append(group)
	rng.shuffle(bags)
	var bombs := mini(3 + rng.pick(2), maxi(0, bags.size() - 1))
	var interval := (SECONDS - 2.0 - float(bombs) - 1.5) / float(bags.size() - bombs + 1)
	var spacing := float(bags.size()) / (bombs + 1)
	var time := 0.5
	var next_bomb := 1
	for i in bags.size():
		if next_bomb <= bombs and i == floori(spacing * next_bomb):
			_make(rng, -1, time + 0.5 - interval)
			time += 1.0 - interval
			next_bomb += 1
		_make(rng, bags[i], time)
		time += interval
	if bags.is_empty():
		terminal = "empty"


func _make(rng, group: int, time: float) -> void:
	var left := 65 + int(rng.pick(WIDTH - 129))
	var vx := (0.3 + float(rng.pick(701)) / 1000.0) * (250.0 if left < WIDTH * 0.5 else -250.0)
	_schedule.append({"group": group, "born": roundi(time * HZ), "start": Vector2(left, HEIGHT),
		"speed": Vector2(vx, -600 - int(rng.pick(101))), "spin": 60 + int(rng.pick(21))})


func _update_items() -> void:
	while _next < _schedule.size() and int(_schedule[_next].born) <= tick:
		live.append(_schedule[_next].duplicate())
		_next += 1
	for i in range(live.size() - 1, -1, -1):
		var item: Dictionary = live[i]
		var t := (tick - int(item.born)) / float(HZ)
		item.at = Vector2(item.start) + Vector2(item.speed) * t + Vector2(0, 300.0 * t * t)
		item.angle = deg_to_rad(float(item.spin) * t)
		if float(item.at.y) > HEIGHT + 55.0 and t > 0.5:
			live.remove_at(i)


func _step() -> void:
	tick += 1
	_update_items()
	if tick >= END or (_next >= _schedule.size() and live.is_empty()):
		terminal = "timeout" if tick >= END else "cleared"


func advance(to_tick: int) -> void:
	while tick < to_tick and terminal.is_empty():
		_step()


func _box_hits(item: Dictionary, a: Vector2, b: Vector2) -> bool:
	var center := Vector2(item.at)
	var start := (a - center).rotated(-float(item.angle))
	var end := (b - center).rotated(-float(item.angle))
	var lo := -BOMB_HALF
	var hi := BOMB_HALF
	var box := Rect2(lo, BOMB_HALF * 2)
	if box.has_point(start) or box.has_point(end):
		return true
	var corners := [lo, Vector2(hi.x, lo.y), hi, Vector2(lo.x, hi.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(start, end, corners[i], corners[(i + 1) % 4]) != null:
			return true
	return false


func hit(a: Vector2, b: Vector2) -> void:
	if not terminal.is_empty():
		return
	# The client collects overlapping fruits in traversal order, then
	# handles the separately remembered bomb intersected by this stroke.
	var bomb := false
	for i in range(live.size() - 1, -1, -1):
		var item: Dictionary = live[i]
		var group := int(item.group)
		if group < 0:
			bomb = bomb or _box_hits(item, a, b)
			continue
		var center := Vector2(item.at)
		if Geometry2D.get_closest_point_to_segment(center, a, b).distance_squared_to(center) <= RADIUS * RADIUS:
			live.remove_at(i)
			_counts[group] += 1
			if _counts[group] == COPIES:
				found.append(group)
	if bomb:
		terminal = "bomb"
	elif found.size() == _counts.size():
		terminal = "all_groups"


func group_hits() -> Array[int]:
	return _counts.duplicate()


func result() -> Dictionary:
	return {"groups": found.duplicate(), "ticks": tick, "finish": terminal}


static func command(strokes: Array[PackedInt32Array]) -> String:
	if strokes.is_empty():
		return PREFIX
	var raw := PackedByteArray()
	raw.resize(strokes.size() * 10)
	var at := 0
	for row: PackedInt32Array in strokes:
		for field: int in row:
			raw.encode_u16(at, field)
			at += 2
	return PREFIX + Marshalls.raw_to_base64(raw)


static func _valid_payload(encoded: String) -> bool:
	if encoded.length() % 4 != 0:
		return false
	var padding := 2 if encoded.ends_with("==") else (1 if encoded.ends_with("=") else 0)
	var data_end := encoded.length() - padding
	if ((encoded.length() >> 2) * 3 - padding) % 10 != 0:
		return false
	for i in data_end:
		var ch := encoded.unicode_at(i)
		if not (ch >= 65 and ch <= 90 or ch >= 97 and ch <= 122 or ch >= 48 and ch <= 57 or ch in [43, 47]):
			return false
	return true


static func resolve(seed_value: int, groups: int, input: String) -> Dictionary:
	if not input.begins_with(PREFIX) or input.length() > PREFIX.length() + 4 * ceili(MAX_SEGMENTS * 10.0 / 3.0):
		return {}
	var encoded := input.trim_prefix(PREFIX)
	var raw := PackedByteArray()
	if not encoded.is_empty():
		if not _valid_payload(encoded):
			return {}
		raw = Marshalls.base64_to_raw(encoded)
		if raw.is_empty() or raw.size() % 10 != 0 or raw.size() > 10 * MAX_SEGMENTS or Marshalls.raw_to_base64(raw) != encoded:
			return {}
	var game = new(seed_value, groups)
	var last := -1
	var in_tick := 0
	for i in range(0, raw.size(), 10):
		var now := raw.decode_u16(i)
		var ax := raw.decode_u16(i + 2)
		var ay := raw.decode_u16(i + 4)
		var bx := raw.decode_u16(i + 6)
		var by := raw.decode_u16(i + 8)
		if now >= END or now < last or ax >= WIDTH or bx >= WIDTH or ay >= HEIGHT or by >= HEIGHT or (ax == bx and ay == by):
			return {}
		in_tick = in_tick + 1 if last == now else 1
		if in_tick > 4:
			return {}
		last = now
		game.advance(now)
		if not game.terminal.is_empty():
			return {}
		game.hit(Vector2(ax, ay), Vector2(bx, by))
	game.advance(END)
	return game.result()


static func ai_command(seed_value: int, groups: int) -> String:
	var game = new(seed_value, groups)
	var trace: Array[PackedInt32Array] = []
	while game.terminal.is_empty():
		game.advance(game.tick + 1)
		if not game.terminal.is_empty() or game.tick % 9 != 0:
			continue
		for item: Dictionary in game.live:
			if int(item.group) < 0:
				continue
			var at := Vector2i(item.at)
			if at.x <= 34 or at.x >= WIDTH - 34 or at.y <= 110 or at.y >= HEIGHT - 60:
				continue
			var a := Vector2(at - Vector2i(31, 0))
			var b := Vector2(at + Vector2i(31, 0))
			if game.live.any(func(other: Dictionary) -> bool: return int(other.group) < 0 and game._box_hits(other, a, b)):
				continue
			trace.append(PackedInt32Array([game.tick, int(a.x), int(a.y), int(b.x), int(b.y)]))
			game.hit(a, b)
			break
	return command(trace)
