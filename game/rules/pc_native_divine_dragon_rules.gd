extends RefCounted
## Retail 207: 绝境 (316) and 龙魂 (317). A pair is one use/response, not two.

const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Wound := "shen_juejing"
const Dragon := "shen_longhun"
const Fire := "shen_longhun_fire"
const FRAME := "pc_native_divine_dragon"
const ASK := "pc_native_divine_dragon_choice"
const FORMS := {"heart": "tao", "diamond": "sha", "club": "shan", "spade": "wuxie"}


static func form(sim, actor: int, id: int) -> String:
	if sim._has_skill(actor, Dragon):
		return FORMS.get(Wu.suit(sim, actor, id), "")
	return ""


static func skill(effect: String) -> String:
	return Fire if effect == "sha" else Dragon


static func pair(op: Dictionary) -> bool:
	return op.get("b38_pair", false)


static func ids(op: Dictionary) -> Array:
	return op.materials if pair(op) else ([int(op.card)] if int(op.card) >= 0 else [])


static func rescue(sim, f: Dictionary, seat: int, leaving: bool) -> void:
	if not sim._present(seat) or not sim._has_skill(seat, Wound):
		return
	if leaving:
		if not f.get("b38_dying", false):
			return
	elif f.get("b38_dying", false):
		return
	else:
		f.b38_dying = true
	Ledger.skill(sim, seat, Wound)
	sim._draw(seat, 1)


static func _he_for(sim, actor: int, eff: String, using_card: bool) -> Array[int]:
	var out: Array[int] = []
	for id: int in Ledger.he(sim, actor):
		if (form(sim, actor, id) == eff and sim._native_material_allowed(actor, id, using_card)
				and sim._native_divine_pair_material(actor, id, eff)):
			out.append(id)
	return out


static func _pairs(sim, actor: int, eff: String, using_card: bool) -> Array:
	var pool := _he_for(sim, actor, eff, using_card)
	var out := []
	for first in pool.size():
		for second in range(first + 1, pool.size()):
			out.append([pool[first], pool[second]])
	return out


static func _option(sim, action: String, cards: Array, actor: int, target: int, eff: String) -> Dictionary:
	var mode := skill(eff)
	var op: Dictionary = sim._sha_option(action, int(cards[0]), target, mode, actor) if eff == "sha" else sim._opt(action, int(cards[0]), target, eff, mode)
	op.materials = cards.duplicate()
	op.b38_pair = true
	op.id += ":lh:%d" % int(cards[1])
	return op


static func responses(sim, actor: int, effect: String, options: Array[Dictionary], using_card: bool) -> void:
	if effect not in FORMS.values() or not sim._has_skill(actor, Dragon):
		return
	for cards: Array in _pairs(sim, actor, effect, using_card):
		options.append(_option(sim, "respond", cards, actor, -1, effect))


static func append_play(sim, actor: int, options: Array[Dictionary]) -> void:
	if not sim._has_skill(actor, Dragon) or sim._native_no_more_uses(actor):
		return
	if sim._can_recover(actor) and sim._native_peach_usable(actor):
		for cards: Array in _pairs(sim, actor, "tao", true):
			options.append(_option(sim, "use", cards, actor, actor, "tao"))
	if sim._native_sha_forbidden(actor):
		return
	var p: Dictionary = sim._players[actor]
	for cards: Array in _pairs(sim, actor, "sha", true):
		var weapon: String = "" if int(p.weapon) in cards else sim._equipment(actor, "weapon")
		var spend: bool = int(p.offensive_mount) in cards or int(p.get("combined_mount", -1)) in cards
		for peer: int in Ledger.seats(sim, actor, false):
			if sim._native_free_sha(actor, peer, weapon) and sim._sha_in_range(actor,peer,weapon,spend,false,false,0,cards):
				options.append(_option(sim, "use", cards, actor, peer, "sha"))


static func _take_pair(sim, actor: int, cards: Array, ordered: bool) -> Array[Dictionary]:
	var faces: Array[Dictionary] = []
	var recover := false
	sim._native_move_begin()
	for id: int in cards:
		var face: Dictionary = Wu.face(sim, actor, id)
		faces.append(face)
		recover = sim._native_take_for_use(actor, id) or recover
		if ordered:
			sim._ordering.append(id)
		else:
			sim._to_discard(id, face.suit, true)
	sim._native_move_end()
	if recover:
		sim._heal(actor, actor, "baiyin")
	return faces


static func use(sim, actor: int, op: Dictionary, count_sha: bool) -> void:
	var cards := ids(op)
	var target := int(op.target)
	if op.effective == "sha":
		sim._native_dragon_sha(actor, target, cards, count_sha, op.get("targets", []))
		return
	Ledger.skill(sim, actor, Dragon)
	var hand: bool = cards.all(func(id: int) -> bool: return sim._players[actor].hand.has(id))
	sim._native_first_suit_use(actor, cards, hand)
	var faces := _take_pair(sim, actor, cards, true)
	sim._new_frame("card", {"source": actor, "target": target, "effect": "tao", "material": int(cards[0]), "materials": cards, "b38_peach": 1})
	sim._emit("use", {"actor": actor, "target": target, "card": "tao", "virtual": true,
		"materials": faces, "skill_form": Dragon, "native_hand": hand})


static func respond(sim, actor: int, op: Dictionary, target: int, ordered: bool, effect: String) -> void:
	var cards := ids(op)
	var hand: bool = cards.all(func(id: int) -> bool: return sim._players[actor].hand.has(id))
	var faces := _take_pair(sim, actor, cards, ordered)
	Ledger.skill(sim, actor, Dragon)
	var event := {"actor": actor, "target": target, "card": effect, "virtual": true,
		"materials": faces, "skill_form": Dragon, "native_hand": hand}
	if effect == "sha":
		event.nature = "fire"
	sim._emit("respond", event)
	if not C.is_red(faces[0].suit):
		strip(sim, actor)


static func strip(sim, actor: int) -> void:
	var active := int(sim._active)
	if sim._present(active) and not sim._zone_choices(active, true, actor).is_empty():
		sim._new_frame(FRAME, {"source": actor, "target": active, "effect": Dragon, "step": "dragon_strip"})


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	var opts: Array[Dictionary] = sim._zone_choices(target, true, actor) if sim._present(actor) and sim._present(target) else []
	Ledger.ask(sim, f, actor, opts, false, ASK)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	sim._frames.pop_back()
	sim._remove_zone_card(int(f.target), op, Dragon, actor)
