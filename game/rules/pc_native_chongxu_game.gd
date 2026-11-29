extends RefCounted
## Native PC 4.6.1.0: ChongXuCfg.getTryPlayInfo, GameCore, RoleComponent and DropItem.
## The online service's parameter generator is not in config5. Pin the supplied offline trial, not a guessed seed.
const DT_MS := 17
const TARGET := 5
const WIDTH := 910
const HEIGHT := 530
const LIMIT := 1100
const PREFIX := "cx:"
const SPEED := [0, 160, 180, 250]
# [type, spawn time in milliseconds, x]; original order before the client's reverse scan.
const DROPS := [[1, 500, 800], [2, 4000, 250], [1, 7000, 700], [2, 9000, 350], [2, 11000, 600], [1, 13000, 200], [3, 1200, 660], [3, 2600, 450], [3, 3000, 900], [3, 4200, 350], [3, 4000, 150], [3, 6800, 50], [3, 7400, 250], [3, 7800, 850], [3, 8200, 500], [3, 9200, 450], [3, 10000, 300], [3, 10400, 100], [3, 11000, 450], [3, 11400, 680], [3, 13000, 700], [3, 13200, 130], [3, 14000, 400]]


static func start() -> Dictionary:
	return {"tick": 0, "x": 455000, "direction": 0, "face": 1, "score": 0, "done": false, "items": [], "contacts": 0}


static func advance(s: Dictionary, direction: int) -> void:
	if s.done:
		return
	s.tick += 1
	s.direction = clampi(direction, -1, 1)
	if s.direction != 0:
		s.face = s.direction
		s.x = clampi(int(s.x) + int(s.direction) * 400 * DT_MS, 0, WIDTH * 1000)
	var role_width := 40 if int(s.direction) == 0 else 60
	var role_height := 180 if int(s.direction) == 0 else 170
	var px := float(s.x) / 1000.0
	var body := Rect2(px - role_width * 0.5, 0, role_width, role_height)
	var lotus := Rect2(px + 65 * int(s.face) - 25, 148 - 25, 50, 50)
	var now := int(s.tick) * DT_MS
	for i in range(DROPS.size() - 1, -1, -1):
		var row: Array = DROPS[i]
		if int(row[1]) <= now and int(row[1]) > now - DT_MS:
			s.items.append({"id": i, "kind": row[0], "x": row[2], "y": HEIGHT * 1000, "born": s.tick})
	# Iterate the client's item list in insertion order; do not floor to whole logical pixels.
	var remaining: Array = []
	for item: Dictionary in s.items:
		var kind := int(item.kind)
		var w := 40 if kind == 3 else 60
		var posy := float(item.y) * 0.001
		var box := Rect2(float(item.x) - w * 0.5, posy - 20 + (0 if kind == 3 else 10), w, 40)
		if box.intersects(body, true) or box.intersects(lotus, true):
			s.score = clampi(int(s.score) + (-1 if kind == 3 else 1), 0, TARGET)
			s.contacts += 1
			if s.score >= TARGET:
				s.done = true
				break
		elif item.y > 0:
			item.y -= int(SPEED[kind]) * DT_MS
			remaining.append(item)
	s.items = remaining
	if now >= 14000 and s.items.is_empty() or int(s.tick) >= LIMIT:
		s.done = true


static func encode(tape: Array) -> String:
	var records := PackedStringArray()
	for change: Array in tape:
		records.append("%d=%d" % [int(change[0]), int(change[1])])
	return PREFIX + ",".join(records)


static func score(command: String) -> int:
	if not command.begins_with(PREFIX) or command.length() > LIMIT * 8:
		return -1
	var body := command.trim_prefix(PREFIX)
	var tape := {}
	var last := -1
	var last_dir := 0
	if not body.is_empty():
		var parts := body.split(",", true, LIMIT)
		if parts.size() > LIMIT:
			return -1
		for p: String in parts:
			var kv := p.split("=", true, 2)
			if kv.size() != 2 or not kv[0].is_valid_int() or kv[1] not in ["-1", "0", "1"]:
				return -1
			var t := int(kv[0])
			var d := int(kv[1])
			if str(t) != kv[0] or t <= last or t < 0 or t >= LIMIT or d == last_dir:
				return -1
			tape[t] = d
			last = t
			last_dir = d
	var state := start()
	var direction := 0
	while not state.done:
		direction = int(tape.get(int(state.tick), direction))
		advance(state, direction)
	return -1 if last >= int(state.tick) else int(state.score)


static func ai_command() -> String:
	var s := start()
	var tape: Array = []
	var previous := 0
	while not s.done:
		var px := float(s.x) * 0.001
		var arrival := INF
		var dest := px
		var danger := INF
		for item: Dictionary in s.items:
			var k := int(item.kind)
			var left := (float(item.y) * 0.001 - 165.0) / int(SPEED[k])
			if k != 3 and left >= -0.8 and left < arrival:
				arrival = left
				dest = float(item.x)
			if k == 3 and left >= -0.65 and left <= 0.4 and absf(float(item.x) - px) < 115:
				danger = float(item.x)
		if danger != INF:
			dest = clampf(danger + (130.0 if px >= danger else -130.0), 0, WIDTH)
		var direction := 0 if absf(dest - px) < 8.0 else 1 if dest > px else -1
		if direction != previous:
			tape.append([s.tick, direction])
			previous = direction
		advance(s, direction)
	return encode(tape)
