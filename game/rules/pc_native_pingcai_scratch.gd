extends RefCounted
## Offline scratch interaction. PC SpellData establishes the scratch gate but
## shipped match Lua only covers treasure selection and the result targets.
## The density/threshold and local timeout therefore belong to this adapter.
const NAMES := ["卧龙", "凤雏", "水镜", "玄剑"]
const SIZE := Vector2i(48, 28)
const TILES := Vector2i(24, 14)
const GOAL := 276
const SECONDS := 12
const LIMIT := 480
const PREFIX := "pingcai:"


static func command(strokes: PackedStringArray) -> String:
	return PREFIX + ";".join(strokes)


static func mark(cleared: Dictionary, from: Vector2i, to: Vector2i) -> void:
	var distance := maxi(absi(to.x - from.x), absi(to.y - from.y))
	for i in range(distance + 1):
		var p := Vector2(from).lerp(Vector2(to), float(i) / maxi(1, distance))
		for y in range(maxi(0, floori((p.y - 5) / 2)), mini(TILES.y, ceili((p.y + 5) / 2))):
			for x in range(maxi(0, floori((p.x - 5) / 2)), mini(TILES.x, ceili((p.x + 5) / 2))):
				var center := Vector2(x * 2 + 1, y * 2 + 1)
				if p.distance_squared_to(center) <= 25.0:
					cleared[y * TILES.x + x] = true


static func coverage(value: String) -> int:
	if not value.begins_with(PREFIX) or value.length() > PREFIX.length() + LIMIT * 6:
		return -1
	var parts := value.trim_prefix(PREFIX).split(";", true, LIMIT)
	if parts.is_empty() or parts.size() > LIMIT:
		return -1
	var cleared := {}
	var previous := Vector2i(-1, -1)
	for part: String in parts:
		if part == "/":
			if previous.x < 0:
				return -1
			previous = Vector2i(-1, -1)
			continue
		var pair := part.split(",", true, 2)
		if pair.size() != 2:
			return -1
		for n: String in pair:
			if n.is_empty() or n.length() > 2 or not n.is_valid_int() or n.begins_with("+") or n.begins_with("-"):
				return -1
		var point := Vector2i(int(pair[0]), int(pair[1]))
		if point.x >= SIZE.x or point.y >= SIZE.y:
			return -1
		mark(cleared, point if previous.x < 0 else previous, point)
		previous = point
	return cleared.size()


static func ai_command() -> String:
	var lines := PackedStringArray()
	for i in range(4):
		var y := mini(27, 3 + i * 7)
		var left := "1,%d" % y
		var right := "46,%d" % y
		lines.append_array(PackedStringArray([left, right] if i % 2 == 0 else [right, left]))
	return command(lines)
