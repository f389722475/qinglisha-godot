extends RefCounted
## Own only executable skill IDs, separate from portrait defaults, equipment and
## temporary buffs. The full server-side skill offer/weight table is not present.

const M := preload("res://content/pc_midautumn_cards.gd")
# Ordered by the native SpellId so seeded picks cannot depend on Dictionary iteration.
const ORDER := ["wusheng", "paoxiao", "longdan", "jizhi", "qicai", "jianxiong",
	"fankui", "guicai", "qixi", "guose", "liuli"]
const CATALOG := {
	"wusheng": [33, "武圣"], "paoxiao": [34, "咆哮"], "longdan": [37, "龙胆"],
	"jizhi": [39, "集智"], "qicai": [40, "奇才"], "jianxiong": [42, "奸雄"],
	"fankui": [47, "反馈"], "guicai": [48, "鬼才"], "qixi": [57, "奇袭"],
	"guose": [60, "国色"], "liuli": [61, "流离"],
}
const CAP := 3


static func loadout(input: Variant) -> Array:
	if not input is Array or input.size() != M.SEATS:
		return []
	var result: Array = []
	for seat: Variant in input:
		if not seat is Array or seat.size() > CAP:
			return []
		var plans: Array[String] = []
		for skill: Variant in seat:
			if not skill is String or not CATALOG.has(skill) or plans.has(skill):
				return []
			plans.append(skill)
		result.append(plans)
	return result


static func initialize(sim, p: Dictionary, plan: Array) -> void:
	# When no authored harness loadout is supplied, seed one implemented
	# skill per participant. This is not the server's starter-skill shop.
	p.ma_skills = [ORDER[sim._rng.pick(ORDER.size())]] if plan.is_empty() else plan[int(p.id)].duplicate()


static func project(p: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in p.ma_skills:
		out.append({"id": id, "spell": CATALOG[id][0], "name": CATALOG[id][1]})
	return out


static func can_target(sim, actor: int, target: int, effect: String) -> bool:
	if not sim._present(target) or (effect == M.DROP_SKILL and actor == target):
		return false
	var p: Dictionary = sim._players[target]
	return not p.ma_npc and not p.ma_skills.is_empty()


static func append_options(sim, options: Array[Dictionary], actor: int, id: int, effect: String) -> void:
	for target in range(sim._seat_count):
		if can_target(sim, actor, target, effect):
			options.append(sim._opt("use", id, target, effect))
	# Native clients send destCount=0 for recast even when no target is legal.
	options.append(sim._opt("recast", id, -1, effect))


static func resolve(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	var effect := String(f.effect)
	if not can_target(sim, actor, target, effect):
		return
	var owned: Array = sim._players[target].ma_skills
	var index: int = sim._rng.pick(owned.size())
	var lost := String(owned[index])
	var gained := ""
	if effect == M.SWAP_SKILL:
		var alternatives: Array = ORDER.filter(func(k: String) -> bool: return not owned.has(k))
		gained = alternatives[int(sim._rng.pick(alternatives.size()))]
		owned[index] = gained
	else:
		owned.remove_at(index)
	sim._emit("ma_skill_change", {"actor": actor, "target": target, "card": effect,
		"lost": lost, "lost_spell": CATALOG[lost][0], "gained": gained,
		"gained_spell": 0 if gained.is_empty() else CATALOG[gained][0]})
