extends RefCounted
## Source UIMoveCardDlg has two ordered rows. Keep visual row order out of
## rules: the upper row means bottom on XunXun, top on normal/Jie GuanXing.
const PREFIX := "pc_deck_order:"
const YUHUA_PREFIX := "pc_yuhua_order:"
const COMMIT := "pc_deck_order"
const GUANXING := 35
const JIE_GUANXING := 686
const XUNXUN := 725
const YUHUA := 1623


static func option_id(top: Array, bottom: Array, spell := 0) -> String:
	if spell == YUHUA:
		# UIMoveCardDlg:679–691. The native FLAG1 payload has counts,
		# top reversed and then bottom left-to-right, not a sentinel.
		var reversed := top.duplicate()
		reversed.reverse()
		return YUHUA_PREFIX + ",".join([top.size(), bottom.size()] + reversed + bottom)
	return PREFIX + ",".join(top) + ":" + ",".join(bottom)


static func matches_key(wire: String) -> bool:
	return wire.begins_with(PREFIX) or wire.begins_with(YUHUA_PREFIX)


static func checked_choice(spec: Dictionary, wire: String) -> Dictionary:
	if spec.is_empty():
		return {}
	var prefix := YUHUA_PREFIX if spec.spell == YUHUA else PREFIX
	if not wire.begins_with(prefix) or wire.length() > prefix.length() + 8 + 13 * spec.ids.size():
		return {}
	var rows := _rows(wire.trim_prefix(prefix), spec.ids.size(), spec.spell == YUHUA)
	if rows.size() != 2:
		return {}
	var top: Array[int] = []
	var bottom: Array[int] = []
	var seen := {}
	for i in 2:
		if rows[i].is_empty():
			continue
		var line := top if i == 0 else bottom
		for token: String in rows[i].split(","):
			if not token.is_valid_int():
				return {}
			var id := int(token)
			if id not in spec.ids or seen.has(id):
				return {}
			seen[id] = true
			line.append(id)
	if seen.size() != spec.ids.size() or top.size() not in range(spec.min_top, spec.max_top + 1) or wire != option_id(top, bottom, spec.spell):
		return {}
	return {"id": wire, "action": COMMIT, "card": -1, "target": -1, "top": top, "bottom": bottom}


static func _rows(data: String, count: int, yuhua: bool) -> PackedStringArray:
	if not yuhua:
		return data.split(":")
	var values := data.split(",")
	if values.size() != count + 2 or not values[0].is_valid_int() or not values[1].is_valid_int():
		return PackedStringArray()
	var top_count := int(values[0])
	if top_count < 0 or top_count > count or int(values[1]) != count - top_count:
		return PackedStringArray()
	var top := values.slice(2, 2 + top_count)
	top.reverse()
	return PackedStringArray([",".join(top), ",".join(values.slice(2 + top_count))])


static func fallback(view: Dictionary) -> String:
	# Room fallback, not based on uncommitted user edits. Preserve the
	# original deck order for normal GuanXing; first two go top for XunXun.
	var ids: Array = view.faces.map(func(face: Dictionary) -> int: return int(face.id))
	var take := int(view.max_top)
	return option_id(ids.slice(0, take), ids.slice(take), view.spell)
