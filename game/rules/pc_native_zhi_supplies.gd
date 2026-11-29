extends RefCounted
## Printed outside stock, not a second practice deck. Cards.lua 400..406; a print already
## anywhere in the match (including discard/removed) cannot be minted again.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const Shi := preload("res://rules/pc_native_shi_rules.gd")
const SIEGE := "binglinchengxiax"
const SALT := "tiaojiyanmei"
const STOCK := {SIEGE: [["club",7],["club",13],["spade",7]], SALT: [["diamond",6],["heart",6],["spade",6],["club",6]]}

static func take(sim, seat: int, key: String, skill: String, with_outside := false) -> bool:
	var pool: Array = []
	for id: int in sim._deck:
		if sim._cards[id].type == key:pool.append(id)
	if with_outside:
		for spec: Array in STOCK.get(key, []):
			var issued := false
			for card: Dictionary in sim._cards:
				if card.type == key and card.suit == spec[0] and int(card.rank) == spec[1]:
					issued = true
					break
			if not issued:pool.append(spec)
	if pool.is_empty():return false
	var pick = pool[sim._rng.pick(pool.size())]
	var id: int
	if pick is Array:
		id = sim._new_physical_card([pick[0],pick[1],key])
	else:
		id = int(pick)
		sim._deck.erase(id)
	sim._gain_hand(seat, id, skill)
	sim._native_sp4_after_gain(seat)
	sim._emit("gain", {"actor":seat,"amount":1,"skill":skill})
	return true

static func names(sim, f: Dictionary, action: String, include_siege := false) -> Array[Dictionary]:
	# Declare a name, not a preview of the contents of the draw pile.
	var opts: Array[Dictionary] = []
	var keys: Array = Shi.COUNSEL.duplicate()
	if include_siege:keys.push_front(SIEGE)
	for key: String in keys:
		var op: Dictionary = sim._opt(action, -1, -1, key, String(f.effect))
		op.label = F.C.card_name(key)
		opts.append(op)
	return opts
