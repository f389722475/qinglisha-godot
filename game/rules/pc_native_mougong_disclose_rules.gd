extends RefCounted
## PC 4.6.1.0: 谋周瑜英姿/反间（1103/1104）、谋甄姬洛神（1113）。
## Face-down commitments are never put in the reply decision or public event stream.
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Reaction := preload("res://rules/pc_native_reaction_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_mougong_disclose"
const ASK := "pc_native_mougong_disclose_choice"
const PLAY := "pc_native_mougong_disclose_play"
const DECLARE := "pc_native_mou_fanjian_declare"
const YING := "mou_yingzi"
const FAN := "mou_fanjian"
const LUO := "mou_luoshen"
const SUITS := {"spade": "♠ 黑桃", "heart": "♥ 红桃", "club": "♣ 梅花", "diamond": "♦ 方块"}


static func luoshen_anchor_hint(sim, actor: int) -> String:
	# 原版从触发动作带入待展示的下家人数；不把发起者算作展示者。
	var downstream := mini(ceili(float(Ledger.seats(sim, actor).size()) / 2.0), Ledger.seats(sim, actor, false).size()) - 1
	return "你可选择一名角色和其下家%d名角色展示牌，为黑你获得，否则弃置" % maxi(0, downstream)


static func draw_bonus(sim, actor: int) -> int:
	if not sim._has_skill(actor, YING):
		return 0
	var p: Dictionary = sim._players[actor]
	var equipped: bool = sim._equip_slots().any(func(slot: String) -> bool: return int(p.get(slot, -1)) >= 0)
	var n := int(p.hand.size() >= 2) + int(int(p.hp) >= 2) + int(equipped)
	if n > 0:
		sim._hero_turn.b13_yingzi = n
		Ledger.skill(sim, actor, YING)
	return n


static func cap_bonus(sim, actor: int) -> int:
	if actor != sim._active or sim._hero_turn.get("turn", -1) != sim._turn:
		return 0
	var n := int(sim._hero_turn.get("b13_yingzi", 0))
	for id: int in sim._hero_turn.get("b13_uncounted", []):
		if sim._players[actor].hand.has(id) and not sim._hero_turn.luoshen_cards.has(id):
			n += 1
	return n


static func uncounted(sim, actor: int, id: int) -> bool:
	return actor == sim._active and sim._hero_turn.get("b13_uncounted", []).has(id)


static func exempt(sim, actor: int, ids: Array[int]) -> void:
	if actor != sim._active or sim._hero_turn.get("turn", -1) != sim._turn:
		return
	var cards: Array = sim._hero_turn.get("b13_uncounted", [])
	for id: int in ids:
		if sim._players[actor].hand.has(id) and not cards.has(id):
			cards.append(id)
	sim._hero_turn.b13_uncounted = cards


static func forget_card(sim, actor: int, id: int) -> void:
	if actor == sim._active and sim._hero_turn.has("b13_uncounted"):
		sim._hero_turn.b13_uncounted.erase(id)


static func _fanjian_cards(sim, actor: int) -> Array:
	var used: Array = sim._hero_turn.get("b13_fan_suits", [])
	return sim._players[actor].hand.filter(func(id: int) -> bool: return not used.has(Wu.suit(sim, actor, id)))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if not sim._has_skill(actor, FAN) or sim._hero_turn.get("b13_fan_locked", false):
		return
	var hand := _fanjian_cards(sim, actor)
	var peers := Ledger.seats(sim, actor, false)
	if hand.is_empty() or peers.is_empty(): return
	if not sim._native_mou_fanjian_declaration():
		opts.append(sim._opt(PLAY, -1, -1, FAN, FAN))
		return
	# 1104 sends exactly one declaration with these three inputs, never an intermediate hand transfer.
	for peer: int in peers:
		if not sim._native_target_allowed(actor, peer, FAN): continue
		for id: int in hand:
			for suit: String in SUITS:
				var op: Dictionary = sim._opt(DECLARE, id, peer, FAN, FAN)
				op.declared_suit = suit
				op.id += ":" + suit
				opts.append(op)


static func begin_play(sim, actor: int) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": FAN, "step": "fan_peer"})


static func declare(sim, actor: int, op: Dictionary) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": int(op.target), "effect": FAN, "step": "fan_guess"})
	_commit_fanjian(sim, sim._frames.back(), int(op.card), String(op.declared_suit))


static func _commit_fanjian(sim, f: Dictionary, id: int, claim: String) -> void:
	var owner := int(f.source)
	f.commit_suit = Wu.suit(sim, owner, id)
	f.claim = claim
	# The accepted material stays in a private zone. For new matches add
	# the publicly visible spent-suit marker only after the recipient answers.
	if not sim._native_mou_fanjian_declaration():
		_spend_suit(sim, f.commit_suit)
	sim._take(owner, id)
	f.hero_private = [id]
	f.step = "fan_guess"
	Ledger.skill(sim, owner, FAN)
	sim._emit("skill_declare", {"actor": owner, "target": int(f.target), "skill": FAN, "suit": claim})


static func _spend_suit(sim, suit: String) -> void:
	var suits: Array = sim._hero_turn.get("b13_fan_suits", [])
	suits.append(suit)
	sim._hero_turn.b13_fan_suits = suits


static func project_fanjian(sim, seat: int, state: Dictionary) -> void:
	if seat != sim._active: return
	var spent: Array = sim._hero_turn.get("b13_fan_suits", [])
	if not spent.is_empty(): state.mou_fanjian_spent = spent.duplicate()


static func blocked(sim, seat: int) -> bool:
	return seat == sim._active and bool(sim._hero_turn.get("b13_fan_locked", false))


static func prepare(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, LUO) or sim._hero_turn.asked.has(LUO)
			or Ledger.seats(sim, actor, false).is_empty()):
		return false
	sim._hero_turn.asked[LUO] = true
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": LUO, "step": "luo_anchor"})
	return true


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	if not sim._present(owner):
		for id: int in f.get("hero_private", []):
			sim._to_discard(id)
		sim._frames.pop_back()
		return
	var peer := int(f.target)
	var opts: Array[Dictionary] = []
	var chooser := owner
	var optional := false
	match String(f.step):
		"fan_peer":
			opts = Ledger._peers(sim, f, Ledger.seats(sim, owner, false))
			optional = true
		"fan_commit":
			for id: int in _fanjian_cards(sim, owner):
				opts.append(Ledger.op(sim, f, "select", id))
			optional = true
		"fan_claim":
			for suit: String in SUITS:
				var opt: Dictionary = sim._opt("declare_suit", -1, -1, suit, FAN)
				opt.label = "声明%s" % SUITS[suit]
				opts.append(opt)
			optional = true
		"fan_guess":
			if not sim._present(peer):
				for id: int in f.hero_private:
					sim._gain_hand(owner, id)
				sim._frames.pop_back()
				return
			chooser = peer
			for item: Array in [["guess_same", "相同"], ["guess_different", "不同"], ["fan_flip", "翻面"]]:
				var opt := Ledger.op(sim, f, item[0])
				opt.label = item[1]
				opts.append(opt)
		"luo_anchor":
			opts = Ledger._peers(sim, f, Ledger.seats(sim, owner, not sim._native_mou_luoshen_anchor()))
			optional = true
		"luo_reveal":
			while not f.peers.is_empty():
				peer = int(f.peers.front())
				if sim._present(peer) and not sim._players[peer].hand.is_empty():
					break
				f.peers.pop_front()
			if f.peers.is_empty():
				sim._frames.pop_back()
				return
			chooser = peer
			f.target = peer
			for id: int in sim._players[peer].hand:
				opts.append(Ledger.op(sim, f, "select", id))
		_:
			sim._frames.pop_back()
			return
	Ledger.ask(sim, f, chooser, opts, optional, ASK)
	if not sim._choice.is_empty() and f.step == "fan_guess":
		sim._choice.declared_suit = f.claim
		if sim._native_mou_fanjian_declaration():
			sim._choice.native_selected_act = true


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	var owner := int(f.source)
	var peer := int(f.target)
	var id := int(op.card)
	match String(f.step):
		"fan_peer":
			f.target = int(op.target)
			f.step = "fan_commit"
		"fan_commit":
			f.commit = id
			f.step = "fan_claim"
		"fan_claim":
			_commit_fanjian(sim, f, int(f.commit), String(op.effective))
		"fan_guess":
			var flipped: bool = op.action == "fan_flip"
			var correct: bool = not flipped and ((op.action == "guess_same") == (f.claim == f.commit_suit))
			if flipped:
				Reaction._flip(sim, peer, FAN)
			if flipped or correct:
				sim._hero_turn.b13_fan_locked = true
			if sim._native_mou_fanjian_declaration():
				_spend_suit(sim, f.commit_suit)
			id = int(f.hero_private.pop_back())
			var face: Dictionary = Wu.revealed_face(sim, owner, id) if sim._native_mou_fanjian_declaration() else sim._public_card(id)
			sim._emit("skill_reveal", {"actor": owner, "target": peer, "skill": FAN, "shown": face})
			sim._gain_hand(peer, id, FAN)
			sim._emit("skill_given", {"actor": owner, "target": peer, "skill": FAN, "amount": 1, "shown": face})
			CV.after_gain(sim, peer, 1)
			sim._frames.pop_back()
			if not flipped and not correct:
				CV.lose_hp(sim, peer, 1, FAN)
		"luo_anchor":
			var seats := Ledger.seats(sim, int(op.target))
			var count := ceili(float(seats.size()) / 2.0)
			seats.erase(owner)
			f.peers = seats.slice(0, count)
			f.step = "luo_reveal"
			Ledger.skill(sim, owner, LUO)
		"luo_reveal":
			f.peers.pop_front()
			var shown:=Wu.revealed_face(sim,actor,id)
			sim._emit("skill_reveal", {"actor": actor, "target": owner, "skill": LUO, "shown":shown})
			if shown.suit in ["spade", "club"]:
				Ledger.give(sim, actor, owner, id, LUO)
				exempt(sim, owner, [id])
				sim._note_turn_hand_red_tag(owner, id, 1113)
			elif shown.suit in ["heart", "diamond"]:
				sim._discard_held(actor, id, LUO, false, false, actor)
