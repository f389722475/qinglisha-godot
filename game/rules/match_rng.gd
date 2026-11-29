extends RefCounted
## Fixed integer Park–Miller generator, isolated from UI and AI randomness.

const MODULUS := 2147483647
const STATE_COUNT := MODULUS - 1
var state: int

func _init(seed_value: int) -> void:
	state = 1 + posmod(seed_value - 1, STATE_COUNT)

func pick(count: int) -> int:
	assert(count > 0 and count <= STATE_COUNT)
	var limit := STATE_COUNT - STATE_COUNT % count
	while true:
		state = (state * 48271) % MODULUS
		var value := state - 1
		if value < limit:
			return value % count
	return 0

func shuffle(values: Array) -> void:
	for right in range(values.size() - 1, 0, -1):
		var left := pick(right + 1)
		var value: Variant = values[left]
		values[left] = values[right]
		values[right] = value

