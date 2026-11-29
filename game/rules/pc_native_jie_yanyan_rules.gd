extends RefCounted
## Retail 1612. A conversion's own-seat route and the third global
## occurrence are distinct; the glossary's 乘势 needs both on that event.
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Restrict := preload("res://rules/pc_native_restriction_rules.gd")
const FRAME := "pc_native_jie_yanyan"
const ASK := "pc_native_jie_yanyan_choice"
const FACTION := "pc_native_faction_choice"
const SKILL := "jie_juzhan"


static func setup(sim) -> bool:
	for p: Dictionary in sim._players:
		var profile: Dictionary = sim._hero_profile(p.hero)
		if p.has("initial_faction") or not profile.has("faction_choices"):
			continue
		var actor := int(p.id)
		var opts: Array[Dictionary] = []
		for faction: String in profile.faction_choices:
			var op: Dictionary = sim._opt("set_faction", -1, actor, faction)
			op.faction = faction
			opts.append(op)
		sim._open(FACTION, actor, opts, {"source": actor, "target": actor, "effect": "initial_faction"})
		return true
	return false


static func set_faction(sim, actor: int, op: Dictionary) -> void:
	var p: Dictionary = sim._players[actor]
	p.initial_faction = op.faction
	if sim._has_skill(actor, SKILL):
		p.b3_yanyan_yin = op.faction == "蜀"
		p.b3_yanyan_count = 0
	sim._emit("faction_chosen", {"actor": actor, "faction": op.faction})


static func _takeable(sim, actor: int, seat: int) -> Array[Dictionary]:
	return sim._zone_choices(seat, false).filter(func(op: Dictionary) -> bool:
		return actor != seat or op.action != "hidden")


static func _counter(sim, owner: int) -> bool:
	var p: Dictionary = sim._players[owner]
	var old := int(p.get("b3_yanyan_count", 0))
	p.b3_yanyan_count = mini(3, old + 1)
	return old == 2


static func _start(sim, owner: int, fields: Dictionary) -> void:
	var f := {"source": owner, "target": -1, "effect": SKILL}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func offer_yin(sim, card: Dictionary) -> bool:
	if not card.has("b3_yin_roster"):
		card.b3_yin_roster = Ledger.seats(sim, sim._active).filter(func(owner: int) -> bool:
			return sim._has_skill(owner, SKILL) and sim._players[owner].get("b3_yanyan_yin", false))
	var source := int(card.source)
	while not card.b3_yin_roster.is_empty():
		var owner := int(card.b3_yin_roster.pop_front())
		var third := _counter(sim, owner)
		var own := owner == source
		if not own and not third:
			continue
		var peers: Array = []
		for target: int in card.sha_targets:
			if sim._present(target) and not peers.has(target) and not _takeable(sim, owner, target).is_empty():
				peers.append(target)
		if peers.is_empty():
			continue
		_start(sim, owner, {"step": "yin", "peers": peers, "picked": [], "rising": own and third})
		return true
	return false


static func offer_yang(sim, card: Dictionary, target: int) -> bool:
	var index := int(card.declare_index)
	if int(card.get("b3_yang_index", -1)) != index:
		card.b3_yang_index = index
		card.b3_yang_roster = Ledger.seats(sim, sim._active).filter(func(owner: int) -> bool:
			return sim._has_skill(owner, SKILL) and not sim._players[owner].get("b3_yanyan_yin", false))
	while not card.b3_yang_roster.is_empty():
		var owner := int(card.b3_yang_roster.pop_front())
		if not sim._present(target):
			continue
		var third := _counter(sim, owner)
		var own := owner == target
		if own or third:
			_start(sim, owner, {"step": "yang", "target": int(card.source), "rising": own and third})
			return true
	return false


static func _activate(sim, actor: int, f: Dictionary) -> void:
	var p: Dictionary = sim._players[actor]
	p.b3_yanyan_yin = not p.get("b3_yanyan_yin", false)
	p.b3_yanyan_count = 0
	Ledger.skill(sim, actor, SKILL)
	if f.rising:
		p.b3_yanyan_extra_sha = int(p.get("b3_yanyan_extra_sha", 0)) + 1
		var card: Dictionary = sim._frames[-2]
		card.b3_yanyan_recover = actor
		sim._emit("rising", {"actor": actor, "skill": SKILL, "amount": 1, "extra_sha": p.b3_yanyan_extra_sha})


static func finish_sha(sim, card: Dictionary) -> void:
	var seat := int(card.get("b3_yanyan_recover", -1))
	if seat < 0 or not sim._present(seat):
		return
	card.erase("b3_yanyan_recover")
	var ids: Array = card.materials.filter(func(id: int) -> bool: return sim._ordering.has(id))
	if ids.is_empty():
		return
	for id: int in ids:
		sim._ordering.erase(id)
		sim._settle_shown_material(id, &"take", seat)
	sim._gain_hand_many(seat, ids)
	sim._emit("gain", {"actor": seat, "amount": ids.size(), "skill": SKILL})


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"yang":
			opts = [sim._opt("invoke", -1, int(f.target), SKILL, SKILL), sim._opt("pass")]
		"yin":
			for peer: int in f.peers:
				if not f.picked.has(peer):
					opts.append(sim._opt("select_target", -1, peer, SKILL, SKILL))
			if not f.picked.is_empty():
				opts.append(sim._opt("commit", -1, -1, SKILL, SKILL))
			opts.append(sim._opt("pass"))
		"take":
			while not f.picked.is_empty():
				var peer := int(f.picked[0])
				if sim._present(peer):
					opts = _takeable(sim, actor, peer)
				if not opts.is_empty():
					f.target = peer
					break
				f.picked.pop_front()
	if opts.is_empty():
		sim._frames.pop_back()
		return
	sim._open(ASK, actor, opts, f)
	sim._choice.stage = f.step
	sim._choice.rising = f.rising


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var action := String(op.action)
	if action == "pass":
		sim._frames.pop_back()
		return
	if f.step == "yang":
		_activate(sim, actor, f)
		sim._frames.pop_back()
		var other := int(f.target)
		sim._draw(actor, 1)
		sim._draw(other, 1)
		Restrict._pair_lock(sim, other, actor, SKILL)
	elif f.step == "yin":
		if action == "select_target":
			f.picked.append(int(op.target))
		else:
			_activate(sim, actor, f)
			f.step = "take"
	else:
		var target := int(f.picked.pop_front())
		sim._snatch_card(actor, target, op, SKILL)
		Restrict._pair_lock(sim, actor, target, SKILL)
