extends RefCounted
## A portrait draft follows the current actor's stage and original tap order.
## UI cannot generate eligibility. The engine rechecks every submitted seat.
const COMMIT := "pc_target_draft"
const PREFIX := COMMIT + ":"
const CANCEL := "pc_target_draft_cancel"


static func handles(id: String) -> bool:
	return id == CANCEL or id.begins_with(PREFIX)


static func from_options(d: Dictionary, action: String, maximum: int, hint: String) -> Dictionary:
	var seats: Array[int] = []
	for op: Dictionary in d.options:
		# Optional decisions keep their historic pass in the authoritative options.
		if op.action == "pass": continue
		var seat := int(op.get("target", -1))
		if op.action != action or seat < 0 or seat in seats:
			return {}
		seats.append(seat)
	var cap := seats.size() if maximum < 0 else maximum
	return {"seats": seats, "min": 1, "max": cap, "can_cancel": true, "hint": hint} if cap > 0 and not seats.is_empty() else {}


static func can_pick(spec: Dictionary, picked: Array[int], seat: int) -> bool:
	if seat in picked:
		return seat in spec.seats
	return seat in spec.seats and picked.size() < int(spec.max) \
		and (not picked.is_empty() or not spec.has("first_seats") or seat in spec.first_seats)


static func option_id(picked: Array[int]) -> String:
	return PREFIX + ",".join(picked)


static func valid(spec: Dictionary, picked: Array[int]) -> bool:
	if spec.is_empty() or picked.size() < int(spec.min) or picked.size() > int(spec.max):
		return false
	if spec.has("first_seats") and (picked.is_empty() or picked[0] not in spec.first_seats):
		return false
	var seen := {}
	for seat: int in picked:
		if seat not in spec.seats or seen.has(seat):
			return false
		seen[seat] = true
	return true


static func checked_choice(spec: Dictionary, id: String) -> Dictionary:
	if id == CANCEL:
		return {"id": id, "action": CANCEL, "card": -1, "target": -1} if spec.get("can_cancel", false) else {}
	if spec.is_empty() or not id.begins_with(PREFIX) or id.length() > PREFIX.length() + int(spec.max) * 4:
		return {}
	var parts := id.trim_prefix(PREFIX).split(",")
	if parts.size() < int(spec.min) or parts.size() > int(spec.max):
		return {}
	var picked: Array[int] = []
	for part in parts:
		if not part.is_valid_int():
			return {}
		picked.append(int(part))
	if not valid(spec, picked) or id != option_id(picked):
		return {}
	return {"id": id, "action": COMMIT, "targets": picked, "card": -1, "target": -1}
