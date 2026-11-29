extends RefCounted
## Original SiFeng:364–380 sends an ordered list of seat,count,card IDs.
## The seat list is frozen by the prior request. UI repaint/reset does not
## submit or own legality. The resolver compares against the same authority.
const COMMIT := "pc_sifeng_distribute"
const PREFIX := COMMIT + ":"
const CARDS := 3
const MAX_TARGETS := 3
const MAX_WIRE := 96


static func make(seats: Array, pool: Array) -> Dictionary:
	if seats.is_empty() or seats.size() > MAX_TARGETS or pool.size() != CARDS:
		return {}
	var unique_seats := {}
	for seat: Variant in seats:
		if not seat is int or seat < 0 or seat >= 8 or unique_seats.has(seat):
			return {}
		unique_seats[seat] = true
	var unique_ids := {}
	for id: Variant in pool:
		if not id is int or id < 0 or unique_ids.has(id):
			return {}
		unique_ids[id] = true
	return {"seats": seats.duplicate(), "pool": pool.duplicate()}


static func option_id(seats: Array, queues: Array) -> String:
	if seats.size() != queues.size():
		return ""
	var parts := PackedStringArray()
	for i in seats.size():
		parts.append("%d=%s" % [seats[i], ",".join(queues[i])])
	return PREFIX + ";".join(parts)


static func checked_choice(spec: Dictionary, wire: String) -> Dictionary:
	# No token allocation proportional to untrusted text. Each group belongs
	# to a preselected seat, in the exact upstream order, even when empty.
	if spec.is_empty() or not wire.begins_with(PREFIX) or wire.length() > MAX_WIRE:
		return {}
	var seats: Array = spec.seats
	var pool: Array = spec.pool
	var groups := wire.trim_prefix(PREFIX).split(";")
	if groups.size() != seats.size():
		return {}
	var rows: Array[Dictionary] = []
	var queues: Array[Array] = []
	var spent := {}
	for i in groups.size():
		var fields := groups[i].split("=")
		if fields.size() != 2 or fields[0] != str(seats[i]):
			return {}
		var ids: Array[int] = []
		if not fields[1].is_empty():
			var tokens := fields[1].split(",")
			if tokens.size() > CARDS:
				return {}
			for token in tokens:
				if not token.is_valid_int():
					return {}
				var id := token.to_int()
				if id not in pool or spent.has(id):
					return {}
				spent[id] = true
				ids.append(id)
		rows.append({"seat": seats[i], "cards": ids})
		queues.append(ids)
	if spent.size() != CARDS or wire != option_id(seats, queues):
		return {}
	return {"id": wire, "action": COMMIT, "card": -1, "target": -1, "rows": rows}


static func fallback(spec: Dictionary) -> String:
	# Deterministic local bot/expiry policy, not a retail-server behavior claim.
	# Do not replay individual moves; preserve pool order into the first seat.
	if spec.is_empty():
		return ""
	var queues: Array = [spec.pool.duplicate()]
	for _i in range(1, spec.seats.size()):
		queues.append([])
	return option_id(spec.seats, queues)
