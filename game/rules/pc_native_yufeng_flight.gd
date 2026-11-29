extends RefCounted
## Deterministic local reconstruction of the PC trial course. Only tap times
## enter the resolver; collecting stars and success are calculated here.
const Source := preload("res://content/pc_native_yufeng_course.gd")
const HZ := 60
const SPEED := 200.0
const HEIGHT := 600.0
const WIDTH := 1280.0
const GRAVITY := -500.0
const FLAP_SPEED := 300.0
const START := Vector2(150, 400)
const LAST_TICK := int(Source.RANGE * HZ / SPEED)
const COMMAND_PREFIX := "yufeng/"
const COMMAND_LIMIT := 4096
# PhysicalComponent.lua:79–84 adds (25,0) before .6 * 1.3 * .8 scale.
const BODY := [Vector2(-89, 0), Vector2(-50, 38), Vector2(5, 50),
	Vector2(2, -2), Vector2(-15, -35), Vector2(-80, -75)]
const BODY_SHIFT := Vector2(25, 0)
const BODY_SCALE := 0.6 * 1.3 * 0.8

var tick := 0
var y := float(START.y)
var velocity := 0.0
var terminal := ""
var caught: Array[int] = []
var _course: Array[Dictionary] = []


func _init() -> void:
	for row: Array in Source.ROUTE:
		var cfg: Dictionary = Source.TERRAIN[row[0]]
		var middle := Vector2(float(row[1]), float(row[2]))
		var points := PackedVector2Array()
		for offset: Vector2 in cfg.edges:
			points.append(middle + offset * cfg.scale * 0.9)
		_course.append({"middle": middle, "points": points, "radius": float(cfg.radius)})


func distance() -> float:
	return SPEED * tick / HZ


func scroll() -> float:
	# MapComponent.lua:36–40,89–99: freeze terrain near the right edge,
	# then the flying character traverses the remaining onscreen distance.
	return minf(distance(), WIDTH * 0.8 - 200.0)


func screen_bird_x() -> float:
	return START.x + maxf(0.0, distance() - scroll())


func result() -> Dictionary:
	return {"success": terminal == "arrived", "score": caught.size(), "finish": terminal, "ticks": tick, "course": Source.ID}


func _poly(center: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for offset: Vector2 in BODY:
		points.append(center + (offset + BODY_SHIFT) * BODY_SCALE)
	return points


func _crosses(first: PackedVector2Array, second: PackedVector2Array) -> bool:
	for i in first.size():
		var a := first[i]
		var b := first[(i + 1) % first.size()]
		for j in second.size():
			if Geometry2D.segment_intersects_segment(a, b, second[j], second[(j + 1) % second.size()]) != null:
				return true
	return Geometry2D.is_point_in_polygon(first[0], second) or Geometry2D.is_point_in_polygon(second[0], first)


func _star_hit(first: PackedVector2Array, center: Vector2, radius: float) -> bool:
	if Geometry2D.is_point_in_polygon(center, first):
		return true
	for i in first.size():
		var nearest := Geometry2D.get_closest_point_to_segment(center, first[i], first[(i + 1) % first.size()])
		if nearest.distance_squared_to(center) <= radius * radius:
			return true
	return false


func step(flap: bool) -> void:
	if not terminal.is_empty():
		return
	if flap:
		velocity = FLAP_SPEED
	var dt := 1.0 / HZ
	y += velocity * dt + GRAVITY * dt * dt * 0.5
	velocity += GRAVITY * dt
	tick += 1
	var center := Vector2(START.x + distance(), y)
	var body := _poly(center)
	for point: Vector2 in body:
		if point.y < 0.0 or point.y > HEIGHT:
			terminal = "edge"
			return
	# Decorations (the vines) have no enum and no physics body in the PC.
	for row: Dictionary in _course:
		var middle: Vector2 = row.middle
		if absf(center.x - middle.x) > 330.0:
			continue
		if not row.points.is_empty() and _crosses(body, row.points):
			terminal = "mountain"
			return
	for i in _course.size():
		var row: Dictionary = _course[i]
		if float(row.radius) <= 0.0 or i in caught or absf(center.x - Vector2(row.middle).x) > 100.0:
			continue
		if _star_hit(body, row.middle, float(row.radius)):
			caught.append(i)
	if tick == LAST_TICK:
		terminal = "empty_finish" if caught.is_empty() else "arrived"


static func command(taps: Array[int]) -> String:
	var parts := PackedStringArray()
	for tap: int in taps:
		parts.append(str(tap))
	return COMMAND_PREFIX + ".".join(parts)


static func resolve(value: String) -> Dictionary:
	if not value.begins_with(COMMAND_PREFIX) or value.length() > COMMAND_LIMIT:
		return {}
	var text := value.trim_prefix(COMMAND_PREFIX)
	var taps: Array[int] = []
	if not text.is_empty():
		for word: String in text.split(".", true):
			if word.length() > 3 or not word.is_valid_int():
				return {}
			var tap := int(word)
			if str(tap) != word or tap < 0 or tap >= LAST_TICK or (not taps.is_empty() and taps.back() >= tap):
				return {}
			taps.append(tap)
	var game = new()
	var next := 0
	while game.terminal.is_empty():
		var flap: bool = next < taps.size() and taps[next] == game.tick
		if flap:
			next += 1
		game.step(flap)
	if next != taps.size():
		return {} # cannot supply any input after a collision or finish
	return game.result()


func _aim_height() -> float:
	var world_x := START.x + distance()
	for i in _course.size():
		var row: Dictionary = _course[i]
		if float(row.radius) > 0.0 and i not in caught and absf(Vector2(row.middle).x - world_x) < 225.0 and Vector2(row.middle).x + 35.0 >= world_x:
			return clampf(Vector2(row.middle).y - 75, 92.0, 430.0)
	return 185.0


static func ai_command() -> String:
	var game = new()
	var taps: Array[int] = []
	while game.terminal.is_empty():
		var floor_y: float = game._aim_height()
		var flap: bool = game.y < floor_y and game.velocity < 0.0
		if flap:
			taps.append(game.tick)
		game.step(flap)
	return command(taps)
