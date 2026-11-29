extends RefCounted
## Local half of QingDao's SelectedAct -> portrait -> UISelCardDlg path.
## Callers can display a route from the current authority view, never make one up.
enum Phase { BRANCH, PORTRAIT, ZONE, OWN_CARD }
const BACK := "pc_qingdao_local_back"
var phase := Phase.BRANCH
var stamp := Vector2i(-1, -1)
var peer := -1
var card := -1


static func stamp_for(d: Dictionary) -> Vector2i:
	return Vector2i(int(d.get("request_id", -1)), int(d.get("revision", -1)))


func sync(d: Dictionary, allowed: bool) -> void:
	if not allowed or d.get("pc_qingdao", {}).is_empty() or stamp != stamp_for(d) \
			or (peer >= 0 and _route_for(d, peer).is_empty()):
		clear()


func clear() -> void:
	phase = Phase.BRANCH
	stamp = Vector2i(-1, -1)
	peer = -1
	card = -1


func select_strip(d: Dictionary) -> bool:
	var spec: Dictionary = d.get("pc_qingdao", {})
	var next := stamp_for(d)
	if next.x < 0 or next.y < 0 or spec.get("targets", []).is_empty():
		return false
	stamp = next
	phase = Phase.PORTRAIT
	peer = -1
	card = -1
	return true


func _route_for(d: Dictionary, subject: int) -> Dictionary:
	if stamp != stamp_for(d):
		return {}
	for route: Dictionary in d.get("pc_qingdao", {}).get("targets", []):
		if int(route.get("seat", -1)) == subject:
			return route
	return {}


func own_cards(d: Dictionary) -> Array:
	if phase != Phase.OWN_CARD:
		return []
	return _route_for(d, peer).get("own", [])


func own_card(d: Dictionary, id: int, zone := "") -> Dictionary:
	for entry: Dictionary in own_cards(d):
		if int(entry.get("card", -1)) == id and (zone.is_empty() or entry.get("zone") == zone):
			return entry
	return {}


func toggle_card(d: Dictionary, id: int) -> bool:
	if own_card(d, id).is_empty():
		return false
	card = -1 if card == id else id
	return true


func targetable(d: Dictionary, seat: int) -> bool:
	return phase == Phase.PORTRAIT and not _route_for(d, seat).is_empty()


func toggle(d: Dictionary, seat: int) -> bool:
	if not targetable(d, seat):
		return false
	peer = -1 if peer == seat else seat
	return true


func enter_zone(d: Dictionary) -> bool:
	if phase != Phase.PORTRAIT or peer < 0:
		return false
	var route := _route_for(d, peer)
	if not route.get("own", []).is_empty():
		phase = Phase.OWN_CARD
	elif not route.get("zone", {}).is_empty():
		phase = Phase.ZONE
	else:
		return false
	return true


func zone_decision(d: Dictionary) -> Dictionary:
	if phase != Phase.ZONE:
		return {}
	var z: Dictionary = _route_for(d, peer).get("zone", {})
	if z.is_empty():
		return {}
	var display := d.duplicate()
	display.pc_skill_zone = z.duplicate()
	display.pc_skill_zone.pass = BACK
	return display
