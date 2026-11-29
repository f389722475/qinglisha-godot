extends RefCounted
## Shared presentation of private, revision-bound choices; decisions always return through the match kernel.
const L := preload("res://rules/pc_native_ledger_rules.gd")
const C := preload("res://content/identity_catalog.gd")
const Cat := preload("res://rules/pc_native_sp_recon_rules.gd")

static func start(sim, frame: String, owner: int, skill: String, stage: String, fields := {}) -> void:
	var row := {"source": owner, "target": -1, "effect": skill, "step": stage}
	row.merge(fields, true)
	sim._new_frame(frame, row)

static func root(sim, play:String, key:String, label:String) -> Dictionary:
	var op:Dictionary=sim._opt(play,-1,-1,key,key)
	op.label=label
	return op

static func choice(sim, f: Dictionary, action: String, label: String, card := -1, target := -1) -> Dictionary:
	var o := L.op(sim, f, action, card, target)
	o.label = label
	return o

static func card_option(sim, f: Dictionary, action: String, id: int) -> Dictionary:
	var face: Dictionary = sim._public_card(id)
	var op := choice(sim, f, action, "%s · %s %s" % [C.card_name(face.type), face.suit, face.rank], id)
	op.shown = face
	return op

static func peer_option(sim, f: Dictionary, action: String, seat: int) -> Dictionary:
	return choice(sim, f, action, String(sim._hero_profile(sim._players[seat].hero).name), -1, seat)

static func ask(sim, f: Dictionary, owner: int, options: Array[Dictionary], optional: bool, kind: String, hint: String) -> void:
	if options.is_empty():
		sim._frames.pop_back()
		return
	L.ask(sim, f, owner, options, optional, kind)
	sim._choice.hint = hint

static func payables(sim, owner: int) -> Array:
	return sim._native_sp_discard_cards(owner, L.he(sim, owner))

static func epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))

static func damage(sim, source: int, target: int, key: String, nature := "") -> void:
	if not sim._present(target):
		return
	var row := {"source": source, "target": target, "effect": key, "material": -1, "amount": 1}
	if not nature.is_empty():
		row.nature = nature
	sim._new_frame("damage", row)

static func random_deck(sim, owner: int, category: int, key: String) -> bool:
	var ids: Array = sim._deck.filter(func(id: int) -> bool: return Cat.category(String(sim._cards[id].type)) == category)
	if ids.is_empty():
		return false
	var id: int = ids[sim._rng.pick(ids.size())]
	sim._deck.erase(id)
	sim._gain_hand(owner, id, key)
	sim._native_sp4_after_gain(owner)
	sim._emit("gain", {"actor": owner, "amount": 1, "skill": key})
	return true

static func is_use(kind: String, event: Dictionary) -> bool:
	# Shan/Peach/Wine/Nullification are used in their response windows. A Sha merely supplied to Duel is not a use.
	return kind == "use" or (kind == "respond" and event.get("card","") in ["shan","tao","jiu","wuxie"])

static func close(sim) -> void:
	sim._frames.pop_back()
