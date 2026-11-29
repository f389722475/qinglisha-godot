extends RefCounted
## Handheld/PC Yongjian card effects. Only entered by the dedicated ruleset.
## Uses the shared request, Wuxie, damage, rescue, judgment and physical-card zones.

const C := preload("res://content/identity_catalog.gd")
const Y := preload("res://content/pc_yongjian.gd")
const M := preload("res://content/identity_military_deck.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Skills := preload("res://rules/identity_skill_windows.gd")
const DECISIONS := ["yj_draw_poison", "yj_bloom_pay", "yj_cure", "yj_take", "yj_return",
	"yj_extort", "yj_stab_pay", "yj_sword"]

static func append_options(sim, result: Array[Dictionary], actor: int, id: int, effect: String) -> void:
	match effect:
		"kaihua":
			if _costs(sim, actor).any(func(candidate: int) -> bool: return candidate != id):
				result.append(sim._opt("use", id, actor, effect))
		"guaguliaodu":
			for p: Dictionary in sim._players:
				if sim._can_recover(int(p.id)):
					result.append(sim._opt("use", id, int(p.id), effect))
		"tuixinzhifu", "chenghuodajie":
			for p: Dictionary in sim._players:
				var seat := int(p.id)
				if not p.alive or seat == actor:
					continue
				if effect == "chenghuodajie" and not p.hand.is_empty():
					result.append(sim._opt("use", id, seat, effect))
				elif (effect == "tuixinzhifu" and sim._can_dismantle(p)
						and (sim._has_qicai(actor) or sim._distance(actor, seat) == 1)):
					result.append(sim._opt("use", id, seat, effect))
		_:
			if Y.CARDS[effect].kind in M.SLOTS:
				result.append(sim._opt("use", id, actor, effect))


static func append_gift(sim, result: Array[Dictionary], actor: int, id: int) -> void:
	if not sim._cards[id].get("gift", false) or not sim._players[actor].hand.has(id):
		return
	for p: Dictionary in sim._players:
		if p.alive and p.id != actor:
			# Use the existing hand selection + target UI, but not the card-use path.
			result.append(sim._opt("use", id, int(p.id), sim._cards[id].type, Y.GIFT))


static func give_marked(sim, actor: int, op: Dictionary) -> void:
	var id := int(op.card)
	var target := int(op.target)
	var effect: String = sim._cards[id].type
	var rejected: bool = sim._equipment(target, "defensive_mount") == "zhanxiang"
	sim._take(actor, id, true)
	sim._emit("yj_gift", {"actor": actor, "target": target, "shown": sim._public_card(id), "rejected": rejected})
	if rejected:
		sim._raw_discard(id)
		if sim._native_batch05() and id in sim._discard:sim.Dong11.entered(sim,id,false,false)
	elif C.definition(effect).kind in M.SLOTS:
		sim._ordering.append(id)
		sim._equip_ordered(target, id)
	else:
		sim._players[target].hand.append(id)
		if sim._native_batch05():sim._native_b5_hand_gain(target,[id])


static func on_equip(sim, actor: int, id: int) -> void:
	if sim._cards[id].type != "qixingbaodao":
		return
	sim._emit("skill", {"actor": actor, "skill": "qixingbaodao"})
	for slot: String in M.SLOTS:
		if int(sim._players[actor][slot]) != id:
			sim._discard_equipment(actor, slot, "qixingbaodao")
	for row: Dictionary in sim._players[actor].judgment.duplicate():
		sim._remove_judgment(actor, int(row.id), "qixingbaodao")


static func begin_effect(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	f.step = "finish"
	if not sim._players[target].alive:
		return
	match f.effect:
		"kaihua":
			f.yj_selected = []
			f.step = "yj_bloom_pay"
		"guaguliaodu":
			sim._heal(actor, target, f.effect)
			var opts: Array[Dictionary] = _hand_costs(sim, target, "du")
			if not opts.is_empty():
				opts.append(sim._opt("pass"))
				sim._open("yj_cure", target, opts, f)
		"tuixinzhifu":
			if sim._players[actor].alive:
				f.yj_count = 0
				f.yj_selected = []
				f.step = "yj_take"
		"chenghuodajie":
			var hand: Array = sim._players[target].hand
			if hand.is_empty() or not sim._players[actor].alive:
				return
			f.yj_face = int(hand[sim._rng.pick(hand.size())])
			sim._emit("yj_extort_show", {"actor": target, "source": actor, "shown": sim._public_card(f.yj_face)})
			var opts: Array[Dictionary] = [sim._opt("yj_give"), sim._opt("yj_take_damage")]
			sim._open("yj_extort", target, opts, f)
			sim._choice.shown = sim._public_card(f.yj_face)


static func card_step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	match f.step:
		"yj_bloom_pay":
			var opts: Array[Dictionary] = []
			for id in _costs(sim, actor):
				if id not in f.yj_selected:
					opts.append(sim._opt("discard", id))
			if not f.yj_selected.is_empty():
				opts.append(sim._opt("yj_done"))
			if not sim._players[actor].alive or opts.is_empty():
				f.step = "finish"
			else:
				sim._open("yj_bloom_pay", actor, opts, f)
				sim._choice.picked = f.yj_selected.duplicate()
		"yj_bloom_draw":
			f.step = "finish"
			if sim._players[actor].alive:
				sim._draw(actor, int(f.yj_count))
		"yj_take":
			var opts: Array[Dictionary] = sim._zone_choices(target, true)
			if not sim._players[actor].alive or not sim._players[target].alive:
				f.step = "finish"
			elif opts.is_empty() or f.yj_count == 2:
				f.step = "yj_return" if f.yj_count else "finish"
			else:
				if f.yj_count:
					opts.append(sim._opt("yj_done"))
				sim._open("yj_take", actor, opts, f)
		"yj_return":
			var opts: Array[Dictionary] = []
			for id: int in sim._players[actor].hand:
				if id not in f.yj_selected:
					opts.append(sim._opt("select", id, target))
			if not sim._players[actor].alive or not sim._players[target].alive or opts.is_empty():
				f.step = "finish"
			else:
				sim._open("yj_return", actor, opts, f)
				sim._choice.remaining = mini(int(f.yj_count), sim._players[actor].hand.size()) - f.yj_selected.size()
				sim._choice.picked = f.yj_selected.duplicate()
		"yj_dodged":
			Gear.dodged(sim, f)


static func apply(sim, kind: String, actor: int, op: Dictionary, f: Dictionary) -> void:
	var id := int(op.card)
	match kind:
		"yj_draw_poison":
			if op.action != "pass":
				_give_hand(sim, actor, int(op.target), int(op.poison), "du", true)
		"yj_bloom_pay":
			if op.action == "discard":
				f.yj_selected.append(id)
			if op.action == "yj_done" or f.yj_selected.size() == 2:
				var extra := false
				for selected: int in f.yj_selected:
					extra = extra or C.definition(sim._cards[selected].type).kind in M.SLOTS
					sim._discard_held(actor, selected, "kaihua")
				f.yj_count = f.yj_selected.size() + int(extra)
				f.step = "yj_bloom_draw"
		"yj_cure":
			if op.action == "discard":
				sim._discard_held(actor, id, "guaguliaodu", false, true)
		"yj_take":
			if op.action == "yj_done":
				f.step = "yj_return"
			else:
				sim._snatch_card(actor, int(f.target), op, "tuixinzhifu")
				f.yj_count += 1
		"yj_return":
			f.yj_selected.append(id)
			if f.yj_selected.size() == mini(int(f.yj_count), sim._players[actor].hand.size()):
				for selected: int in f.yj_selected:
					_give_hand(sim, actor, int(f.target), selected, f.effect)
				f.step = "finish"
		"yj_extort":
			if op.action == "yj_give":
				# A shown face and the later (ordinary, face-down) hand transfer
				# are separate operations. Only marked gift or a public loss shocks.
				_give_hand(sim, actor, int(f.source), int(f.yj_face), f.effect)
			else:
				sim._new_frame("damage", {"source": f.source, "target": actor, "material": f.material, "effect": f.effect})
		"yj_stab_pay":
			if op.action == "pass":
				sim._fail_card_target(f)
			else:
				sim._discard_held(actor, id, "stab")
				f.step = "yj_dodged"
		"yj_sword":
			if op.action == "discard":
				sim._discard_held(actor, id, "yitianjian")
				f.step = "yj_sword_heal"
			else:
				sim._complete_damage(f)


static func queue_draw(sim, actor: int, ids: Array[int]) -> void:
	for id in ids:
		if sim._cards[id].type == "du":
			sim._yj_moves.append({"kind": "offer", "actor": actor, "card": id})


static func queue_public_loss(sim, actor: int, id: int) -> void:
	if sim._players[actor].alive and sim._cards[id].type == "du":
		sim._yj_moves.append({"kind": "poison", "actor": actor, "card": id})


static func move_step(sim, f: Dictionary) -> void:
	if f.moves.is_empty():
		sim._frames.pop_back()
		return
	var row: Dictionary = f.moves.pop_front()
	var actor := int(row.actor)
	if not sim._players[actor].alive:
		return
	var id := int(row.card)
	if row.kind == "poison":
		var amount := 2 if sim._equipment(actor, "armor") == "yinfengyi" else 1
		sim._players[actor].hp -= amount
		sim._emit("hp_lost", {"actor": actor, "amount": amount, "card": "du"})
		if sim._players[actor].hp <= 0:
			sim._emit("dying", {"actor": actor, "source": -1})
			sim._new_frame("rescue", {"source": -1, "target": actor, "cursor": 0, "origin": sim._active})
	elif sim._players[actor].hand.has(id):
		var opts: Array[Dictionary] = []
		for p: Dictionary in sim._players:
			if p.alive and p.id != actor:
				# No material ID in these choices. The offered face is seat-private.
				var option: Dictionary = sim._opt("give_to", -1, int(p.id), "du")
				option.poison = id
				opts.append(option)
		if not opts.is_empty():
			opts.append(sim._opt("pass"))
			sim._open("yj_draw_poison", actor, opts, {"source": actor, "effect": "du"})
			sim._choice.shown = sim._public_card(id)


static func stab_dodged(sim, f: Dictionary) -> bool:
	if f.get("nature", "") != "stab":
		return false
	var target := int(f.target)
	var opts := _hand_costs(sim, target)
	if sim._native_batch03():
		opts = opts.filter(func(op: Dictionary) -> bool: return sim._native_sp_discard_allowed(target, int(op.card)))
		if opts.is_empty() and not sim._players[target].hand.is_empty():
			sim._fail_card_target(f)
			return true
	if opts.is_empty():
		return false
	opts.append(sim._opt("pass"))
	sim._open("yj_stab_pay", target, opts, f)
	return true


static func begin_armor_judge(sim, f: Dictionary) -> void:
	var seat := int(f.target)
	if sim._equipment(seat, "armor") == "nvzhuang" and not C.hero_is_female(sim._players[seat].hero):
		sim._emit("skill", {"actor": seat, "skill": "nvzhuang"})
		Skills.begin_judge(sim, seat, "nvzhuang")


static func resolve_armor_judge(sim, f: Dictionary, actor: int, id: int) -> void:
	var black: bool = id >= 0 and not C.is_red(sim._cards[id].suit)
	if black:
		f.yj_nvzhuang = true
	if id >= 0:
		sim._raw_discard(id)
	sim._emit("judge", {"actor": actor, "effect": "nvzhuang", "shown": sim._public_card(id), "effective": black})


static func add_armor_damage(sim, f: Dictionary, amount: int) -> int:
	var kind: String = C.definition(f.effect).get("kind", "")
	if kind in ["trick", "delayed"] and sim._equipment(int(f.target), "armor") == "yinfengyi":
		sim._emit("skill", {"actor": f.target, "skill": "yinfengyi"})
		return amount + 1
	return amount


static func sword_after_damage(sim, f: Dictionary) -> bool:
	if f.get("yj_checked_sword", false):
		return false
	f.yj_checked_sword = true
	var actor := int(f.source)
	if f.effect != "sha" or actor < 0 or not sim._can_recover(actor) or sim._equipment(actor, "weapon") != "yitianjian":
		return false
	var opts := _hand_costs(sim, actor)
	if opts.is_empty():
		return false
	opts.append(sim._opt("pass"))
	var ctx := {"source": actor, "target": f.target, "effect": "yitianjian"}
	sim._open("yj_sword", actor, opts, ctx)
	return true


static func _give_hand(sim, actor: int, target: int, id: int, reason: String, reveal := false) -> void:
	sim._take(actor, id)
	sim._players[target].hand.append(id)
	if sim._native_batch05():sim._native_b5_hand_gain(target,[id])
	var event := {"actor": actor, "target": target, "reason": reason, "amount": 1}
	if reveal:
		event.shown = sim._public_card(id)
	sim._emit("yj_handover", event)


static func _hand_costs(sim, actor: int, name := "") -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id: int in sim._players[actor].hand:
		if name.is_empty() or name == sim._cards[id].type:
			opts.append(sim._opt("discard", id))
	return opts


static func _costs(sim, actor: int) -> Array[int]:
	var p: Dictionary = sim._players[actor]
	var ids: Array[int] = p.hand.duplicate()
	for slot: String in M.SLOTS:
		if int(p[slot]) >= 0:
			ids.append(int(p[slot]))
	return ids
