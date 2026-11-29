extends RefCounted
## BaiXiTuOpDlg.lua and SgsConfig.lua:2025–2032. One successful priming
## per doll. The controller accepts timestamped valve presses, not rewards.
const HZ := 60
const END := 10 * HZ
const PREFIX := "qiaosi/"
const LIMIT := 540
const NAMES := ["君", "商", "工", "农", "官", "将"]
const FLOW := [185, 270, 450, 450, 230, 170]
const TURN := [60, 90, 180, 180, 90, 60]
const COOLDOWN := [60, 60, 180, 180, 60, 60]
const WATER_LIMIT := 800 * HZ
const MIN_DELAY := 4
const MAX_BURST := 5

var tick := 0
var terminal := false
var active: Array[int] = []
var water: Array[int] = [0, 0, 0, 0, 0, 0] # water * HZ, no fractional drift
var until: Array[int] = [0, 0, 0, 0, 0, 0]
var next_press: Array[int] = [0, 0, 0, 0, 0, 0]
var _wave_at := -1
var _wave_count := 0
var _pressed_tick := -MIN_DELAY - 1


func can_press(valve: int) -> bool:
	if terminal or valve < 0 or valve >= NAMES.size() or tick < next_press[valve] or valve in active:
		return false
	return _wave_at < 0 or tick - _wave_at > MIN_DELAY * MAX_BURST or _wave_count < MAX_BURST or tick - _pressed_tick > MIN_DELAY


func press(valve: int) -> bool:
	if not can_press(valve):
		return false
	if _wave_at < 0 or tick - _wave_at > MIN_DELAY * MAX_BURST:
		_wave_at = tick
		_wave_count = 0
	_wave_count += 1
	_pressed_tick = tick
	next_press[valve] = tick + int(COOLDOWN[valve])
	until[valve] = maxi(tick, until[valve]) + int(TURN[valve])
	return true


func advance(to_tick: int) -> void:
	while tick < to_tick and not terminal:
		for valve in NAMES.size():
			if tick >= until[valve] or valve in active:
				continue
			water[valve] = mini(WATER_LIMIT, water[valve] + int(FLOW[valve]))
			if water[valve] >= WATER_LIMIT:
				active.append(valve)
		tick += 1
		terminal = tick >= END or active.size() == NAMES.size()


static func command(presses: Array[Vector2i]) -> String:
	var data := PackedStringArray()
	for point: Vector2i in presses:
		data.append("%d-%d" % [point.x, point.y])
	return PREFIX + ".".join(data)


static func resolve(input: String) -> Dictionary:
	if not input.begins_with(PREFIX) or input.length() > LIMIT:
		return {}
	var tail := input.trim_prefix(PREFIX)
	var game = new()
	if not tail.is_empty():
		for row: String in tail.split(".", true):
			var item := row.split("-", true)
			if item.size() != 2 or item[0].length() > 3 or item[1].length() != 1 or not item[0].is_valid_int() or not item[1].is_valid_int():
				return {}
			var when := int(item[0])
			var lane := int(item[1])
			if when < game.tick or when >= END or "%d-%d" % [when, lane] != row:
				return {}
			game.advance(when)
			if not game.press(lane):
				return {}
	game.advance(END)
	return {"active": game.active.duplicate(), "tick": game.tick}


static func ai_command() -> String:
	var trace: Array[Vector2i] = []
	var game = new()
	while not game.terminal:
		for valve in NAMES.size():
			# A controller chooses where to channel water and pays the same
			# cooldown/duration as a manual press; no award is scripted.
			if game.tick <= END - 12 and game.press(valve):
				trace.append(Vector2i(game.tick, valve))
		game.advance(game.tick + 1)
	return command(trace)
