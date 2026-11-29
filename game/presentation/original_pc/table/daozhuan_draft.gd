extends RefCounted
## UI-only selection for one authoritative DaoZhuan decision.
## The material and virtual card are never submitted separately.

const SKILL := "shi_daozhuan"
const ACTION := "pc_native_daozhuan"
const VIRTUAL_CARD_ID := 1073741816
enum Phase { IDLE, MATERIAL, MAGIC, AIM }

var phase := Phase.IDLE
var stamp := Vector2i(-1, -1)
var source_key := ""
var form_key := ""
var target := -1


static func stamp_for(d: Dictionary) -> Vector2i:
	return Vector2i(int(d.get("request_id", -1)), int(d.get("revision", -1)))


func sync(d: Dictionary, manual: bool) -> void:
	if active() and (not manual or stamp != stamp_for(d) or d.get("pc_daozhuan", {}).is_empty()
			or (not source_key.is_empty() and source(d).is_empty())):
		clear()


func open(d: Dictionary) -> bool:
	var spec: Dictionary = d.get("pc_daozhuan", {})
	var request := stamp_for(d)
	if request.x < 0 or request.y < 0 or spec.get("sources", []).is_empty():
		return false
	clear()
	stamp = request
	phase = Phase.MATERIAL
	return true


func clear() -> void:
	phase = Phase.IDLE
	stamp = Vector2i(-1, -1)
	source_key = ""
	form_key = ""
	target = -1


func active() -> bool:
	return phase != Phase.IDLE


func from_own_turn(d: Dictionary) -> bool:
	var spec: Dictionary = d.get("pc_daozhuan", {})
	return not spec.is_empty() and int(spec.actor) == int(spec.turn_seat)


func source(d: Dictionary, key := "") -> Dictionary:
	var exact := source_key if key.is_empty() else key
	if exact.is_empty() or stamp != stamp_for(d):
		return {}
	for row: Dictionary in d.get("pc_daozhuan", {}).get("sources", []):
		if row.key == exact:
			return row
	return {}


func toggle_own(d: Dictionary, card: int) -> bool:
	if phase != Phase.MATERIAL or not from_own_turn(d) or card < 0 or stamp != stamp_for(d):
		return false
	var spec: Dictionary = d.pc_daozhuan
	var key := "%d:c%d" % [int(spec.actor), card]
	if not card in spec.own_ids or source(d, key).is_empty():
		return false
	source_key = "" if source_key == key else key
	return true


func confirm_material(d: Dictionary, key := "") -> bool:
	if phase != Phase.MATERIAL:
		return false
	var chosen := source(d, key)
	if chosen.is_empty() or chosen.get("offers", []).is_empty(): return false
	source_key = chosen.key
	phase = Phase.MAGIC
	return true


static func name_key(offer: Dictionary) -> String:
	var nature := String(offer.get("nature", ""))
	return String(offer.form) if nature.is_empty() else "%s:%s" % [offer.form, nature]


func forms(d: Dictionary) -> Array[String]:
	var keys: Array[String] = []
	for offer: Dictionary in source(d).get("offers", []):
		var key := name_key(offer)
		if not key in keys: keys.append(key)
	return keys


func declare(d: Dictionary, key: String) -> bool:
	if phase != Phase.MAGIC or key not in forms(d):
		return false
	form_key = key
	target = -1
	phase = Phase.AIM
	return true


func targets(d: Dictionary) -> Array[int]:
	var seats: Array[int] = []
	if phase != Phase.AIM:
		return seats
	for offer: Dictionary in source(d).get("offers", []):
		var seat := int(offer.target)
		if name_key(offer) == form_key and not seat in seats:
			seats.append(seat)
	return seats


func needs_portrait(d: Dictionary) -> bool:
	# A normal-play Sha is actively aimed; response windows with an existing
	# cause (e.g. real Shan or fixed collateral Sha) already name the seat.
	return phase == Phase.AIM and ((d.get("kind") == "play" and form_key.get_slice(":", 0) == "sha")
		or targets(d).size() > 1)


func toggle_target(d: Dictionary, seat: int) -> bool:
	if not needs_portrait(d) or not seat in targets(d):
		return false
	target = -1 if target == seat else seat
	return true


func receipt(d: Dictionary) -> String:
	var seats := targets(d)
	if seats.is_empty():
		return ""
	var aim := target if needs_portrait(d) else seats[0]
	for offer: Dictionary in source(d).get("offers", []):
		if name_key(offer) == form_key and int(offer.target) == aim:
			return String(offer.id)
	return ""


func virtual_face() -> Dictionary:
	if phase != Phase.AIM:
		return {}
	var parts := form_key.split(":", true, 1)
	return {"id": VIRTUAL_CARD_ID, "type": parts[0], "nature": parts[1] if parts.size() == 2 else "",
		"suit": "", "rank": 0, "local_virtual_face": true, "skill_virtual_mark": true}
