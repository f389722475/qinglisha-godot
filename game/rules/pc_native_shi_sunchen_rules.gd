extends RefCounted
## PC 4.6.1.0: NiGu 1601 / LuLian 1602.
## NiGu collects simultaneous choices privately and spends only on real damage.

const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_shi_sunchen"
const ASK := "pc_native_shi_sunchen_choice"
const PLAY := "pc_native_shi_nigu"
const NI := "shi_nigu"
const LU := "shi_lulian"
const SUITS := ["spade", "heart", "club", "diamond"]


static func _peers(sim, actor: int) -> Array[int]:
	var reach: int = sim._attack_reach(actor, sim._equipment(actor, "weapon"))
	return Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return sim._native_attack_contains(actor,seat,sim._distance(actor, seat) <= reach))


static func _suit(sim, actor: int, card: int) -> String:
	return Wu.suit(sim, actor, card)


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if (sim._has_skill(actor, NI) and not sim._hero_turn.used.has(NI) and not _peers(sim, actor).is_empty()
			and Ledger.he(sim, actor).any(func(id: int) -> bool: return SUITS.has(_suit(sim, actor, id)))):
		opts.append(sim._opt(PLAY, -1, -1, NI, NI))


static func start_play(sim, actor: int) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": NI, "step": "ni_pay", "paid": [], "suits": []})


static func _ask_gifts(sim, actor: int, f: Dictionary) -> void:
	sim._hero_turn.used[NI] = true
	Ledger.skill(sim, actor, NI)
	for id: int in f.paid:
		sim._discard_held(actor, id, NI)
	f.peers = _peers(sim, actor)
	f.waiting = f.peers.duplicate()
	f.gifts = {}
	f.step = "ni_collect"


static func _deliver(sim, actor: int, f: Dictionary) -> void:
	sim._frames.pop_back()
	var refused := 0
	for peer: int in f.peers:
		var id := int(f.gifts.get(peer, -1))
		if id < 0:
			refused += 1
			continue
		var fell: bool = sim._take(peer, id)
		sim._gain_hand(actor, id)
		sim._emit("card_given", {"actor": peer, "target": actor, "amount": 1, "skill": NI})
		if fell:
			sim._heal(peer, peer, "baiyin")
	var p: Dictionary = sim._players[actor]
	p.b8_ni_turn = sim._turn
	p.b8_ni_left = refused
	sim._emit("skill_mark", {"actor": actor, "skill": NI, "amount": refused})


static func boost(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if actor < 0 or not sim._present(actor):
		return
	var p: Dictionary = sim._players[actor]
	if p.get("b8_ni_turn", -1) != sim._turn or int(p.get("b8_ni_left", 0)) <= 0:
		return
	f.b8_ni_boost = true
	f.amount = int(f.get("amount", 1)) + 1


static func damage_landed(sim, f: Dictionary) -> void:
	if not f.get("b8_ni_boost", false):
		return
	var actor := int(f.source)
	var p: Dictionary = sim._players[actor]
	p.b8_ni_left = maxi(0, int(p.get("b8_ni_left", 0)) - 1)
	sim._emit("skill_mark", {"actor": actor, "skill": NI, "amount": p.b8_ni_left})


static func _family(name: String) -> String:
	var kind: String = C.definition(name).get("kind", "")
	if kind in ["trick", "delayed"]:
		return "trick"
	if kind in ["weapon", "armor", "treasure", "offensive_mount", "defensive_mount"]:
		return "equipment"
	return kind


static func _equip_count(sim, actor: int) -> int:
	var count := 0
	for slot: String in sim._equip_slots():
		count += int(int(sim._players[actor].get(slot, -1)) >= 0)
	return count


static func _fire_targets(sim, actor: int) -> Array[int]:
	var seats := Ledger.seats(sim, actor)
	var minimum := 999
	for seat: int in seats:
		minimum = mini(minimum, int(sim._players[seat].hp))
	return seats.filter(func(seat: int) -> bool: return int(sim._players[seat].hp) > minimum)


static func after_card(sim, f: Dictionary, targets: Array) -> void:
	var actor := int(f.source)
	if not f.get("b6_from_hand", false) or not sim._present(actor) or not sim._has_skill(actor, LU):
		return
	var family := _family(String(f.effect))
	if sim._players[actor].hand.any(func(id: int) -> bool: return _family(String(sim._cards[id].type)) == family):
		return
	var hp := int(sim._players[actor].hp)
	var count := _equip_count(sim, actor)
	var link := false
	var draw := false
	for peer: int in targets:
		if not sim._present(peer):
			continue
		link = link or int(sim._players[peer].hp) <= hp
		draw = draw or _equip_count(sim, peer) <= count
	if not link and not draw:
		return
	Ledger.skill(sim, actor, LU)
	if link:
		for peer: int in targets:
			sim._set_linked(peer, true, LU)
	if draw:
		sim._draw(actor, 1)
	if link and draw and not _fire_targets(sim, actor).is_empty():
		sim._emit("rising", {"actor": actor, "skill": LU, "amount": 1})
		sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": LU, "step": "lu_fire"})


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"ni_pay":
			for id: int in Ledger.he(sim, actor):
				var suit := _suit(sim, actor, id)
				if SUITS.has(suit) and suit not in f.suits:
					opts.append(Ledger.op(sim, f, "select", id, actor))
			if not f.paid.is_empty():
				opts.append(Ledger.op(sim, f, "commit"))
			Ledger.ask(sim, f, actor, opts, true, ASK)
			if not sim._choice.is_empty():
				sim._choice.selected_cards = f.paid.duplicate()
		"ni_collect":
			while not f.waiting.is_empty() and Ledger.he(sim, int(f.waiting[0])).is_empty():
				f.waiting.pop_front()
			if f.waiting.is_empty():
				_deliver(sim, actor, f)
				return
			var peer := int(f.waiting[0])
			for id: int in Ledger.he(sim, peer):
				opts.append(Ledger.op(sim, f, "lock_gift", id, actor))
			Ledger.ask(sim, f, peer, opts, true, ASK)
		"lu_fire":
			for peer: int in _fire_targets(sim, actor):
				opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
			Ledger.ask(sim, f, actor, opts, false, ASK)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	match String(f.step):
		"ni_pay":
			if op.action == "pass":
				sim._frames.pop_back()
			elif op.action == "commit":
				_ask_gifts(sim, actor, f)
			else:
				f.paid.append(int(op.card))
				f.suits.append(_suit(sim, actor, int(op.card)))
		"ni_collect":
			f.waiting.pop_front()
			if op.action == "lock_gift":
				f.gifts[actor] = int(op.card)
		"lu_fire":
			sim._frames.pop_back()
			sim._new_frame("damage", {"source": actor, "target": int(op.target), "effect": LU, "material": -1, "nature": "fire"})
