extends RefCounted
## Shared private edit projection. No cards, targets or effects originate
## from the UI: the kernel provides the allowed IDs and checks the final
## receipt again. Draft clicks need not change the authoritative request.
const COMMIT := "pc_material_commit"
const PREFIX := COMMIT + ":"

static func cards(d: Dictionary, action: String) -> Array[int]:
	var legal: Array[int] = []
	for op: Dictionary in d.options:
		if op.action == action and int(op.card) >= 0 and not legal.has(int(op.card)):
			legal.append(int(op.card))
	return legal


static func make(legal: Array[int], minimum: int, maximum: int, peers: Array[int] = []) -> Dictionary:
	if maximum < minimum or legal.size() < minimum:
		return {}
	return {"cards": legal, "min": minimum, "max": mini(maximum, legal.size()), "targets": peers}


static func _draft_valid(spec: Dictionary, picked: Array[int]) -> bool:
	if picked.size() > int(spec.max):
		return false
	var seen := {}
	var groups: Dictionary = spec.get("distinct_groups", {})
	var picked_groups := {}
	for id in picked:
		if id not in spec.cards or seen.has(id):
			return false
		seen[id] = true
		if spec.has("distinct_groups"):
			if not groups.has(id) or picked_groups.has(groups[id]):
				return false
			picked_groups[groups[id]] = true
	if picked.size() == 2 and spec.has("seconds"):
		return picked[1] in spec.seconds.get(picked[0], [])
	return true


static func point_sum(spec: Dictionary, picked: Array[int]) -> int:
	var sum := 0
	for id in picked:
		sum += int(spec.ranks.get(id, 0))
	return sum


static func can_add(spec: Dictionary, picked: Array[int], id: int) -> bool:
	if id in picked:
		return true # selected cards can always be undone
	var draft := picked.duplicate()
	draft.append(id)
	if not _draft_valid(spec, draft):
		return false
	if spec.has("seconds") and draft.size() == 1 and spec.seconds.get(id, []).is_empty():
		return false
	if not spec.has("ranks"):
		return true
	# Only 13 possible positive residual totals, even with a large hand.
	var remaining := 13 - point_sum(spec, draft)
	if remaining < 0:
		return false
	var possible := 1
	for other: int in spec.cards:
		if other not in draft:
			possible |= possible << int(spec.ranks[other])
			possible &= 16383
	return (possible & (1 << remaining)) != 0


static func pair_key(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))


static func allows_target(spec: Dictionary, picked: Array[int], seat: int) -> bool:
	if seat not in spec.targets:
		return false
	if spec.has("pair_targets"):
		return picked.size() == 2 and seat in spec.pair_targets.get(pair_key(picked[0], picked[1]), [])
	return not spec.get("targets_after_material", false) or picked.size() >= int(spec.min)


static func can_submit(spec: Dictionary, picked: Array[int], seat: int) -> bool:
	return picked.size() >= int(spec.min) and _draft_valid(spec, picked) \
		and (seat == -1 if spec.targets.is_empty() else allows_target(spec, picked, seat)) \
		and (not spec.has("exact_by_target") or picked.size() == int(spec.exact_by_target.get(seat, -1))) \
		and (not spec.has("ranks") or point_sum(spec, picked) == 13)


static func option_id(picked: Array[int], seat: int) -> String:
	return "%s%d:%s" % [PREFIX, seat, ",".join(picked)]


static func checked_choice(spec: Dictionary, wire: String) -> Dictionary:
	if spec.is_empty() or not wire.begins_with(PREFIX):
		return {}
	# Bound tokenization using the actual maximum accepted in this request.
	if wire.length() > PREFIX.length() + 12 * (1 + int(spec.max)):
		return {}
	var fields := wire.trim_prefix(PREFIX).split(":")
	if fields.size() != 2 or not fields[0].is_valid_int():
		return {}
	var seat := int(fields[0])
	var picked: Array[int] = []
	var ids := PackedStringArray() if fields[1].is_empty() and spec.get("allow_empty", false) else fields[1].split(",")
	if ids.size() > int(spec.max):
		return {}
	for token in ids:
		if not token.is_valid_int():
			return {}
		picked.append(int(token))
	if not can_submit(spec, picked, seat) or wire != option_id(picked, seat):
		return {}
	return {"id": wire, "action": COMMIT, "materials": picked, "card": -1, "target": seat}
