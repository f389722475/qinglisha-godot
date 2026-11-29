extends RefCounted
## PC TanFeng: pick a portrait, then locally open the same request's UISelCardDlg.
## Only the final grouped reply names the target. Remote hand backs are count-only.
const Zone := preload("res://content/pc_skill_zone.gd")
const TITLE := "original_pc/skill_zone_titles/game_skill_tittle_1400.png"
const BACK := "tanfeng_local_zone_back"
const NO_STAMP := Vector2i(-1, -1)

var stamp := NO_STAMP
var peer := -1
var in_zone := false


static func stamp_for(d: Dictionary) -> Vector2i:
	return Vector2i(int(d.get("request_id", -1)), int(d.get("revision", -1)))


func sync(d: Dictionary, manual: bool) -> void:
	var next := stamp_for(d) if manual and not d.get("pc_tanfeng_strip", {}).is_empty() else NO_STAMP
	if next != stamp or (peer >= 0 and _route(d, peer).is_empty()):
		clear()
		stamp = next


func clear() -> void:
	stamp = NO_STAMP
	back_to_portraits()


func active() -> bool:
	return stamp != NO_STAMP


func back_to_portraits() -> void:
	peer = -1
	in_zone = false


func _route(d: Dictionary, seat: int) -> Dictionary:
	if not active() or stamp != stamp_for(d): return {}
	for candidate: Dictionary in d.get("pc_tanfeng_strip", {}).get("targets", []):
		if int(candidate.get("seat", -1)) == seat:
			return candidate
	return {}


func targetable(d: Dictionary, seat: int) -> bool:
	return not in_zone and not _route(d, seat).is_empty()


func toggle_target(d: Dictionary, seat: int) -> bool:
	if not targetable(d, seat): return false
	peer = -1 if peer == seat else seat
	return true


func enter_zone(d: Dictionary) -> bool:
	if in_zone or peer < 0 or _route(d, peer).is_empty(): return false
	in_zone = true
	return true


func zone_decision(d: Dictionary) -> Dictionary:
	if not in_zone: return {}
	var route := _route(d, peer)
	if route.is_empty(): return {}
	var spec: Dictionary = d.pc_tanfeng_strip
	var allowed: Dictionary = spec.flags
	var flags := (Zone.HAND if allowed.get("hand", false) else 0) | (Zone.EQUIP if allowed.get("equip", false) else 0) | (Zone.JUDGE if allowed.get("judge", false) else 0)
	var pick := {"spell": 1400, "target": peer, "title_asset": TITLE, "flags": flags,
		"hand": [], "equip": {}, "judge": [], "tip": String(spec.card_hint),
		"equip_order": [0, 1, 3, 2, 4], "clock": true, "pass": BACK,
		"group": {"min": 1, "max": int(spec.max)}}
	if (flags & Zone.HAND) != 0:
		for i in int(route.get("hand_count", 0)):
			pick.hand.append({"back": i, "id": "h%d" % i})
	for card: Dictionary in route.get("cards", []):
		var item := {"face": card.face, "id": "c%d" % int(card.id)}
		match String(card.zone):
			"hand":
				if (flags & Zone.HAND) != 0: pick.hand.append(item)
			"equip":
				if (flags & Zone.EQUIP) != 0: pick.equip[String(card.slot)] = item
			"judge":
				if (flags & Zone.JUDGE) != 0: pick.judge.append(item)
	var display := d.duplicate()
	display.pc_skill_zone = pick
	return display


func receipt(d: Dictionary, key: String) -> String:
	if not in_zone or not key.begins_with(Zone.GROUP): return ""
	var route := _route(d, peer)
	if route.is_empty(): return ""
	var picks := key.trim_prefix(Zone.GROUP).split(",", false)
	if picks.is_empty() or picks.size() > int(d.pc_tanfeng_strip.max): return ""
	var hidden := 0
	var public_ids := PackedStringArray()
	var seen := {}
	for token: String in picks:
		if seen.has(token) or token.length() < 2 or not token.substr(1).is_valid_int(): return ""
		seen[token] = true
		var id := int(token.substr(1))
		if token.begins_with("h") and id >= 0 and id < int(route.get("hand_count", 0)):
			hidden += 1
		elif token.begins_with("c") and route.cards.any(func(card: Dictionary) -> bool: return int(card.id) == id):
			public_ids.append(str(id))
		else:
			return ""
	return "pc_tanfeng_strip:%d:%d:%s" % [peer, hidden, ",".join(public_ids)]
