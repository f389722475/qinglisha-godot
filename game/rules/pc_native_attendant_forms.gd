extends RefCounted
## 张让 1161 / 高望 1187. Options are generated from the same target rules as printed
## cards, preserving distance, quota, collateral victim, multi-targets and response contexts.
const C := preload("res://content/identity_catalog.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Recon := preload("res://rules/pc_native_sp_recon_rules.gd")
const Att := preload("res://rules/pc_native_attendant_skills.gd")
const TAO := "scs_taoluan"
const FIRE := "scs_taoluan_fire"
const THUNDER := "scs_taoluan_thunder"
const MIAO := "scs_miaoyu"
const NAMES := {"heart": "tao", "diamond": "sha", "club": "shan", "spade": "wuxie"}


static func is_tao(skill: String) -> bool:
	return skill in [TAO, FIRE, THUNDER]


static func nature(form: String) -> String:
	return "fire" if form in [FIRE, MIAO] else "thunder" if form == THUNDER else ""


static func variants(sim, actor: int, id: int, out: Array) -> void:
	if not sim._has_skill(actor, TAO) or int(sim._hero_turn.used.get(TAO, -1)) == int(sim._v5_state.get("b9_phase", 0)):
		return
	if sim._native_use_origin(actor, id) != actor or id not in sim._owned_cards(actor):
		return
	for key: String in Recon._pool(sim):
		if key in ["shan", "wuxie", "gz_wuxie"] or C.definition(key).kind not in ["basic","trick"]:
			continue
		out.append([key, TAO])
		if key == "sha" and sim._pc_elemental_sha:
			out.append(["sha", FIRE])
			out.append(["sha", THUNDER])


static func tag_tao_options(out: Array[Dictionary], start: int, form: String) -> void:
	for i in range(out.size() - 1, start - 1, -1):
		if out[i].action != "use":
			out.remove_at(i) # view-as does not grant an extra recast option
			continue
		out[i].skill = form
		out[i].id += ":tl:" + form
		if out[i].effective == "sha":
			out[i].nature = nature(form)


static func commit_tao(sim) -> void:
	sim._hero_turn.used[TAO] = int(sim._v5_state.get("b9_phase", 0))


static func miao_op(op: Dictionary) -> bool:
	return op.get("b89_miao", false)


static func tag_miao(op: Dictionary, ids: Array) -> void:
	op.materials = ids.duplicate()
	op.b89_miao = true
	op.id += ":my:" + str(ids[-1]) # distinct single vs. pair; never trust the UI's cost
	if op.effective == "sha":
		op.nature = "fire"


static func _materials(sim, actor: int, effect: String, using_card: bool) -> Array:
	var all: Array = []
	var result := []
	for id: int in sim._owned_cards(actor):
		if NAMES.get(Wu.suit(sim, actor, id), "") != effect or not sim._native_material_allowed(actor, id, using_card) or not sim._native_divine_pair_material(actor, id, effect):
			continue
		all.append(id)
	for i in all.size():
		result.append([all[i]])
		for j in range(i + 1, all.size()):
			result.append([all[i], all[j]])
	return result


static func append_play(sim, actor: int, ops: Array[Dictionary]) -> void:
	if not sim._has_skill(actor, MIAO):
		return
	if sim._can_recover(actor) and sim._native_peach_usable(actor):
		for ids: Array in _materials(sim, actor, "tao", true):
			var op: Dictionary = sim._opt("use", int(ids[0]), actor, "tao", MIAO)
			tag_miao(op, ids)
			ops.append(op)
	if sim._native_sha_forbidden(actor):
		return
	var p: Dictionary = sim._players[actor]
	for ids: Array in _materials(sim, actor, "sha", true):
		var weapon: String = "" if int(p.weapon) in ids else sim._equipment(actor, "weapon")
		var spent: bool = int(p.offensive_mount) in ids or int(p.get("combined_mount", -1)) in ids
		var free: bool = sim._native_suit_exemption(actor, ids, ids.all(func(id: int) -> bool: return p.hand.has(id))) if sim._native_may_have_suit_exemption(actor) else false
		var quota: bool = not free and sim._sha_used >= sim._standard_sha_limit(actor, weapon) and not sim._native_unlimited_sha(actor) and weapon != "zhuge" and not sim._native_shi_free_count(actor)
		var start := ops.size()
		Gear.play_sha_options(sim, ops, actor, int(ids[0]), MIAO, weapon, spent, quota)
		for i in range(start, ops.size()):
			tag_miao(ops[i], ids)


static func responses(sim, actor: int, effect: String, opts: Array[Dictionary], using_card: bool) -> void:
	if not sim._has_skill(actor, MIAO) or effect not in NAMES.values():
		return
	for ids: Array in _materials(sim, actor, effect, using_card):
		var op: Dictionary = sim._opt("respond", int(ids[0]), -1, effect, MIAO)
		tag_miao(op, ids)
		opts.append(op)


static func _take(sim, actor: int, ids: Array, ordered: bool, effect: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lion := false
	sim._native_move_begin()
	for id: int in ids:
		var face := Wu.face(sim, actor, id)
		out.append(face)
		lion = sim._native_take_for_use(actor, id) or lion
		if ordered:
			sim._ordering.append(id)
		else:
			sim._to_discard(id, String(face.suit), effect != "sha")
	sim._native_move_end()
	if lion:
		sim._heal(actor, actor, "baiyin")
	return out


static func use_miao(sim, actor: int, op: Dictionary, counted: bool) -> void:
	var ids: Array = op.materials
	var target := int(op.target)
	if op.effective == "sha":
		Gear.begin_sha(sim, actor, target, ids, MIAO, counted, op.get("targets", []), false, int(ids.size() == 2), "fire", -1, {"b89_miao": true})
		return
	var hand: bool = ids.all(func(i: int) -> bool: return sim._native_is_real_use_hand(actor, i))
	var first: bool = sim._native_first_suit_use(actor, ids, hand)
	var faces := _take(sim, actor, ids, true, "tao")
	L.skill(sim, actor, MIAO)
	sim._new_frame("card", {"source": actor, "target": target, "effect": "tao", "material": int(ids[0]), "materials": ids.duplicate(), "b89_peach": int(ids.size() == 2), "b7_no_count": first, "hero_played_skill": MIAO})
	sim._emit("use", {"actor": actor, "target": target, "card": "tao", "virtual": true, "materials": faces, "skill_form": MIAO, "native_hand": hand})


static func respond(sim, actor: int, op: Dictionary, target: int, ordered: bool, effect: String) -> void:
	var ids: Array = op.materials
	var hand: bool = ids.all(func(i: int) -> bool: return sim._native_is_real_use_hand(actor, i))
	var faces := _take(sim, actor, ids, ordered, effect)
	L.skill(sim, actor, MIAO)
	var ev := {"actor": actor, "target": target, "card": effect, "virtual": true, "materials": faces, "skill_form": MIAO, "native_hand": hand}
	if effect == "sha":
		ev.nature = "fire"
	sim._emit("respond", ev)
	if ids.size() == 2 and effect in ["wuxie","shan"]:
		Att.queue_black(sim, actor)
