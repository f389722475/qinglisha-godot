extends RefCounted
## Native PC 4.6.1.0 (1449/1450). Physical discard entry, declared
## effective suit, the ordinary usage quota and skill damage stay distinct.

const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_shi_sunjun"
const ASK := "pc_native_shi_sunjun_choice"
const PLAY := "pc_native_xiongtu"
const XIONG := "shi_xiongtu"
const XIAN := "shi_xianshuai"
const SUITS := ["spade", "heart", "club", "diamond"]


static func material_suit(sim, actor: int, ids: Array) -> String:
	if ids.is_empty():
		return ""
	var suit := String(Wu.suit(sim, actor, int(ids[0])))
	if not SUITS.has(suit):
		return ""
	return suit if ids.all(func(id: int) -> bool: return String(Wu.suit(sim, actor, id)) == suit) else ""


static func first_suit(sim, actor: int, ids: Array, from_hand: bool) -> bool:
	if actor != sim._active or not from_hand or not sim._has_skill(actor, XIAN):
		return false
	var suit := material_suit(sim, actor, ids)
	return not suit.is_empty() and not sim._hero_turn.get("b7_used_suits", []).has(suit)


static func note_use(sim, kind: String, row: Dictionary) -> void:
	var actor := int(row.get("actor", -1))
	if actor != sim._active or not row.get("native_hand", false) or not sim._has_skill(actor, XIAN):
		return
	if kind == "respond" and row.get("card") not in ["shan", "tao", "jiu", "wuxie"]:
		return
	var faces: Array = [row.shown] if row.has("shown") else row.get("materials", [])
	if faces.is_empty():
		return
	var suit := String(faces[0].get("suit", ""))
	if not SUITS.has(suit) or not faces.all(func(card: Dictionary) -> bool: return card.get("suit") == suit):
		return
	var used: Array = sim._hero_turn.get("b7_used_suits", [])
	if not used.has(suit):
		used.append(suit)
		sim._hero_turn.b7_used_suits = used
		Ledger.skill(sim, actor, XIAN)


static func discard_suit(sim, suit: String) -> void:
	if not SUITS.has(suit) or not sim._has_skill(sim._active, XIONG):
		return
	var suits: Array = sim._hero_turn.get("b7_discard_suits", [])
	if not suits.has(suit):
		suits.append(suit)
		sim._hero_turn.b7_discard_suits = suits


static func after_damage(sim, hit: Dictionary) -> void:
	var actor := int(hit.source)
	if actor != sim._active or not sim._present(actor) or hit.effect == XIONG \
			or not sim._has_skill(actor, XIONG) or int(sim._hero_turn.get("b7_xiong_uses", 0)) < 1 \
			or sim._hero_turn.get("b7_xiong_more", false):
		return
	sim._hero_turn.b7_xiong_more = true
	Ledger.skill(sim, actor, XIONG)
	sim._draw(actor, 1)


static func _peers(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool: return not sim._players[peer].hand.is_empty())


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, XIONG) and int(sim._hero_turn.get("b7_xiong_uses", 0)) < (2 if sim._hero_turn.get("b7_xiong_more", false) else 1) \
			and not _peers(sim, actor).is_empty():
		opts.append(sim._opt(PLAY, -1, -1, XIONG, XIONG))


static func start_play(sim, actor: int) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": XIONG, "step": "xiong_peer"})


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"xiong_peer":
			for peer: int in _peers(sim, actor):
				opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
		"xiong_pick":
			for slot: int in f.backs.size():
				var op := Ledger.op(sim, f, "reveal_back", -1, int(f.target))
				op.slot = slot
				op.id += ":%d" % slot
				opts.append(op)
		"xiong_choice":
			if sim._players[int(f.target)].hand.has(int(f.shown_id)):
				opts.append(Ledger.op(sim, f, "strip_shown", int(f.shown_id), int(f.target)))
			if Ledger.he(sim, actor).size() >= int(f.cost):
				var op := Ledger.op(sim, f, "damage_pay", -1, int(f.target))
				op.amount = f.cost
				opts.append(op)
		"xiong_pay":
			for id: int in Ledger.he(sim, actor):
				if not f.paid.has(id):
					opts.append(Ledger.op(sim, f, "select", id, actor))
	Ledger.ask(sim, f, actor, opts, f.step in ["xiong_peer", "xiong_pick", "xiong_pay"], ASK)
	if not sim._choice.is_empty() and f.step in ["xiong_choice", "xiong_pay"]:
		sim._choice.amount = f.cost
		sim._choice.shown = sim._public_card(int(f.shown_id))
		sim._choice.selected_cards = f.get("paid", []).duplicate()


static func _hurt(sim, actor: int, f: Dictionary) -> void:
	sim._frames.pop_back()
	for id: int in f.get("paid", []):
		sim._discard_held(actor, id, XIONG)
	if sim._present(int(f.target)):
		sim._new_frame("damage", {"source": actor, "target": int(f.target), "effect": XIONG, "material": -1})


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		match String(f.step):
			"xiong_pick":
				f.erase("backs")
				f.target = -1
				f.step = "xiong_peer"
			"xiong_pay":
				f.erase("paid")
				f.step = "xiong_choice"
			_:
				sim._frames.pop_back()
		return
	match String(f.step):
		"xiong_peer":
			f.target = int(op.target)
			# XiongTu.lua:181–202 picks a concealed hand slot before committing the spell.
			f.backs = sim._players[f.target].hand.duplicate()
			sim._rng.shuffle(f.backs)
			f.step = "xiong_pick"
		"xiong_pick":
			f.shown_id = int(f.backs[int(op.slot)])
			f.erase("backs")
			f.cost = 4 - sim._hero_turn.get("b7_discard_suits", []).size()
			sim._hero_turn.b7_xiong_uses = int(sim._hero_turn.get("b7_xiong_uses", 0)) + 1
			Ledger.skill(sim, actor, XIONG)
			sim._emit("cards_revealed", {"actor": actor, "target": f.target, "skill": XIONG, "cards": [sim._public_card(int(f.shown_id))]})
			f.step = "xiong_choice"
		"xiong_choice":
			if op.action == "strip_shown":
				sim._frames.pop_back()
				sim._discard_held(int(f.target), int(f.shown_id), XIONG, false, false, actor)
			elif int(f.cost) == 0:
				_hurt(sim, actor, f)
			else:
				f.paid = []
				f.step = "xiong_pay"
		"xiong_pay":
			f.paid.append(int(op.card))
			if f.paid.size() == int(f.cost):
				_hurt(sim, actor, f)
