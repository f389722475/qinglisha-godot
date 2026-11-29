extends RefCounted
## PC LuckCard.lua 251–535. A presentation-only grade; never consumes the match RNG.
const Data := preload("res://content/pc_luck_card_data.gd")


static func evaluate(prints: Array[int], character: int, sample: Callable) -> int:
	if prints.is_empty():
		return -1
	var cards: Array = []
	for id in prints:
		var face: Array = Data.PRINTS.get(id, [])
		if face.is_empty():
			return -1 # Never give a partial score for an unknown/virtual hand.
		cards.append(face)
	var profile: Array = Data.CHARACTERS.get(character, [[], [], []])
	var count := cards.size()
	var matches := {}
	for rule_id: int in profile[0] + profile[1]:
		if matches.has(rule_id):
			continue
		var indices: Array[int] = []
		for i in count:
			if rule_id in cards[i][2]:
				indices.append(i)
		matches[rule_id] = indices
	var combo: Array = profile[0]
	if not combo.is_empty() and combo.size() <= count:
		var owner := _empty_owner(count)
		var complete := true
		for slot in combo.size():
			if not _claim(slot, combo, matches, owner, {}):
				complete = false
				break
		if complete:
			return 100

	var key_rules: Array = profile[1]
	var slots: Array[Vector2i] = []
	for key: int in key_rules:
		var params := Data.HIGH if key in profile[2] else Data.COMMON
		for i in matches[key].size():
			slots.append(Vector2i(key, params[mini(i, params.size()-1)]))
	slots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y > b.y)
	var slot_keys: Array = slots.map(func(slot: Vector2i) -> int: return slot.x)
	var owner := _empty_owner(count)
	var weighted := 0
	for i in slots.size():
		if _claim(i, slot_keys, matches, owner, {}):
			weighted += slots[i].y

	# Grade only cards which match no listed key rule, not simply unmatched slots.
	# The original groups by printed SpellId/SubType and uses the first
	# physical print's grade intervals for every occurrence of that group.
	var groups := {}
	for face: Array in cards:
		var is_key := key_rules.any(func(key: int) -> bool: return key in face[2])
		if is_key:
			continue
		if not groups.has(face[0]):
			groups[face[0]] = [face[1], 0]
		groups[face[0]][1] += 1
	var grade := 0
	for group: Array in groups.values():
		var ranges: Array = group[0]
		for repeat in int(group[1]):
			var bounds: Array = ranges[mini(3, repeat)]
			if bounds.is_empty():
				bounds = ranges[0]
			if not bounds.is_empty():
				grade += int(sample.call(bounds[0], bounds[1]))
	return floori(float(weighted)/count+0.5) + grade


static func _empty_owner(count: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(count)
	out.fill(-1)
	return out


static func _claim(slot: int, keys: Array, matches: Dictionary, owner: PackedInt32Array, visited: Dictionary) -> bool:
	for i: int in matches[keys[slot]]:
		if visited.has(i):
			continue
		visited[i] = true
		if owner[i] < 0 or _claim(owner[i], keys, matches, owner, visited):
			owner[i] = slot
			return true
	return false
