extends RefCounted
## Only the card-specific decisions. Native country/response/zone flow stays in the kernel.

const C := preload("res://content/identity_catalog.gd")
const B := C.Buchen
const DECISIONS := ["wh_branch", "wh_self_discard", "wh_source_discard"]


static func append_options(sim, opts: Array[Dictionary], actor: int, id: int, effect: String) -> void:
	opts.append(sim._opt("use", id, actor, effect))


static func begin(sim, f: Dictionary) -> void:
	var target := int(f.target)
	f.erase("wh_paid")
	if not sim._present(int(f.source)) or sim._players[target].hand.is_empty():
		f.step = sim._after_card_target(f)
		return
	var faces: Array[Dictionary] = []
	for id: int in sim._players[target].hand:
		faces.append(sim._public_card(id))
	sim._emit("wh_reveal", {"actor": target, "source": int(f.source), "card": B.WENHE, "materials": faces})
	f.step = "wh_branch"


static func category(sim, id: int) -> String:
	var kind: String = C.definition(sim._cards[id].type).get("kind", "")
	if kind in sim._equip_slots():
		return "equipment"
	return "trick" if kind == "delayed" else kind


static func step(sim, f: Dictionary) -> void:
	var source := int(f.source)
	var target := int(f.target)
	var hand: Array = sim._players[target].hand
	var opts: Array[Dictionary] = []
	if hand.is_empty():
		f.step = sim._after_card_target(f)
		return
	if f.step == "wh_branch":
		opts = [sim._opt("wh_let_discard", -1, target, B.WENHE),
			sim._opt("wh_choose_one", -1, target, B.WENHE)]
	elif f.step == "wh_self_discard":
		var first := int(f.get("wh_paid", -1))
		for id: int in hand:
			if first != -1 and category(sim, first) == category(sim, id):
				continue
			opts.append(sim._opt("discard", id, target, B.WENHE))
	else:
		for id: int in hand:
			var op: Dictionary = sim._opt("discard", id, target, B.WENHE)
			op.shown = sim._public_card(id)
			opts.append(op)
	sim._open(f.step, target if f.step == "wh_self_discard" else source, opts, f)
	sim._choice.wh_qun = sim._players[source].role == "qun" # not the target's hidden origin


static func apply(sim, kind: String, op: Dictionary, f: Dictionary) -> void:
	var source := int(f.source)
	var target := int(f.target)
	if kind == "wh_branch":
		f.step = "wh_self_discard" if op.action == "wh_let_discard" else "wh_source_discard"
		return
	var id := int(op.card)
	var first := int(f.get("wh_paid", -1))
	if kind == "wh_self_discard":
		if first < 0 and sim._players[target].hand.any(func(card: int) -> bool:
				return category(sim, id) != category(sim, card)):
			# Do not remove the first material before the second choice commits.
			f.wh_paid = id
			return
		if first >= 0:
			sim._discard_held(target, first, B.WENHE)
	sim._discard_held(target, id, B.WENHE, false, false, target if kind == "wh_self_discard" else source)
	var player: Dictionary = sim._players[target]
	if sim._players[source].role == "qun" and player.hand.is_empty() and int(player.hp) > 0:
		sim._draw(target, int(player.hp))
	f.erase("wh_paid")
	f.step = sim._after_card_target(f)
