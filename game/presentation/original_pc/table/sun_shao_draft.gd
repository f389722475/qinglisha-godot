extends RefCounted
## The local parts of Sun Shao's stock dialog flow never change game state.
const Ordinances := preload("res://rules/pc_native_zhi_ordinances.gd")
const COUNSEL_BACK := "local_zuici_back"
const DING_TARGET_TIPS := [
	"你已选择摸牌阶段摸牌数+1效果，请选择获得此效果的角色",
	"你已选择手牌上限+2效果，请选择获得此效果的角色",
	"你已选择攻击范围+1效果，请选择获得此效果的角色",
	"你已选择脱离濒死回复1点体力效果，请选择获得此效果的角色",
]

var stamp := Vector2i(-1, -1)
var spec: Dictionary = {}
var stage := ""
var effect := -1
var picked: Array[int] = []
var counsel := false


static func stamp_for(d: Dictionary) -> Vector2i:
	return Vector2i(int(d.get("request_id", -1)), int(d.get("revision", -1)))


func sync(d: Dictionary) -> void:
	var incoming: Dictionary = d.get("pc_sun_shao", {})
	var next := stamp_for(d) if not incoming.is_empty() else Vector2i(-1, -1)
	if next != stamp:
		effect = -1
		picked.clear()
		counsel = false
		stamp = next
	stage = String(incoming.get("stage", ""))
	spec = incoming


func active() -> bool:
	return not stage.is_empty()


func choosing_effect() -> bool:
	return (stage == "dingyi" and effect < 0) or stage == "fubi_grant"


func aiming() -> bool:
	return (stage == "dingyi" and effect >= 0) or stage == "fubi" or (stage == "zuici" and not counsel)


func targetable(seat: int) -> bool:
	return aiming() and seat in spec.get("targets", [])


func toggle(seat: int) -> bool:
	if not targetable(seat): return false
	if seat in picked:
		picked.erase(seat)
	else:
		if stage != "dingyi": picked.clear()
		picked.append(seat)
	return true


func peer() -> int:
	return -1 if picked.is_empty() else picked.front()


func choose_effect(token: String) -> bool:
	if stage != "dingyi" or not choosing_effect(): return false
	for row: Dictionary in spec.rows:
		if token == row.id and not row.disabled:
			effect = int(row.index) - 1
			return true
	return false


func dingyi_wire() -> String:
	return Ordinances.dingyi_id(effect, picked) if stage == "dingyi" and effect >= 0 and not picked.is_empty() else ""


func hint() -> String:
	return DING_TARGET_TIPS[effect] if stage == "dingyi" and effect >= 0 else String(spec.get("hint", ""))


func counsel_rows() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if stage == "zuici" and counsel and peer() >= 0:
		for row: Dictionary in spec.names:
			var card := row.duplicate()
			card.id = Ordinances.zuici_id(peer(), String(row.id))
			result.append(card)
	return result


func branches() -> Dictionary:
	return spec.get("branches", {}).get(peer(), {})


func back() -> bool:
	if stage == "dingyi" and effect >= 0:
		effect = -1
		picked.clear()
		return true
	if stage == "zuici" and counsel:
		counsel = false
		return true
	return false
