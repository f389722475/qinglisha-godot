extends RefCounted
## Native PC 4.6.1.0: JieJie 1454 / QingShi 1455. The reward limit
## is separate from the shared entry. Hand faces are sent only to the chooser.

const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const SkillZone := preload("res://content/pc_skill_zone.gd")
const FRAME := "pc_native_shi_xinxianying"
const ASK := "pc_native_shi_xinxianying_choice"
const PLAY := "pc_native_jiejie"
const JIE := "shi_jiejie"
const QING := "shi_qingshi"
const SUITS := ["spade", "heart", "club", "diamond"]


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._hero_turn.used.has(JIE) or sim._players[actor].hand.is_empty():
		return
	for owner: int in Ledger.seats(sim, actor):
		if sim._has_skill(owner, JIE):
			opts.append(sim._opt(PLAY, -1, owner, JIE, JIE))


static func start_play(sim, actor: int, owner: int) -> void:
	sim._hero_turn.used[JIE] = true
	Ledger.skill(sim, owner, JIE)
	var faces: Array[Dictionary] = []
	var seen: Array[String] = []
	for id: int in sim._players[actor].hand:
		var face := Wu.face(sim, actor, id)
		faces.append(face)
		var suit := String(face.suit)
		if SUITS.has(suit) and not seen.has(suit):
			seen.append(suit)
	sim._new_frame(FRAME, {"source": owner, "target": actor, "effect": JIE, "step": "jie_suit",
		"faces": faces, "distinct": seen.size()})


static func exempt(sim, actor: int, suit: String) -> bool:
	var p: Dictionary = sim._players[actor]
	return p.get("b7_jie_turn", -1) == sim._turn and not suit.is_empty() and p.get("b7_jie_suit", "") == suit


static func _camp(sim, seat: int) -> String:
	var role := String(sim._players[seat].role)
	return "loyal" if role in ["zhu", "zhong"] else role


static func offer_damage(sim, hit: Dictionary) -> bool:
	if hit.get("b7_qing_checked", false):
		return false
	hit.b7_qing_checked = true
	var actor := int(hit.target)
	if not sim._present(actor) or not sim._has_skill(actor, QING):
		return false
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": QING, "step": "qing_peer"})
	return true


static func _pool(sim, suit: String) -> Array[int]:
	var result: Array[int] = []
	for zone: Array in [sim._deck, sim._discard]:
		for id: int in zone:
			if sim._cards[id].suit == suit:
				result.append(id)
	return result


static func _grant(sim, actor: int, id: int) -> void:
	if sim._deck.has(id):
		sim._deck.erase(id)
	else:
		sim._discard.erase(id)
	sim._gain_hand(actor, id)
	sim._emit("skill_gain", {"actor": actor, "skill": JIE, "amount": 1})


static func _resolve_suit(sim, owner: int, f: Dictionary, suit: String) -> void:
	var actor := int(f.target)
	var p: Dictionary = sim._players[actor]
	if f.faces.any(func(face: Dictionary) -> bool: return face.get("suit") == suit):
		p.b7_jie_turn = sim._turn
		p.b7_jie_suit = suit
		for face: Dictionary in f.faces:
			if face.suit != suit and p.hand.has(int(face.id)):
				sim._discard_held(actor, int(face.id), JIE)
	else:
		var pool := _pool(sim, suit)
		if not pool.is_empty():
			var id := int(pool[sim._rng.pick(pool.size())])
			_grant(sim, actor, id)
	sim._emit("skill_choice", {"actor": owner, "target": actor, "skill": JIE, "suit": suit})
	f.erase("faces")
	f.step = "jie_award"


static func _award(sim, owner: int, f: Dictionary) -> void:
	sim._frames.pop_back()
	var actor := int(f.target)
	var p: Dictionary = sim._players[owner]
	if p.get("b7_jie_record_round", -1) != sim._round:
		p.b7_jie_record_round = sim._round
		p.b7_jie_records = {}
		p.b7_jie_rewards = 0
	var greatest := true
	for peer: int in p.b7_jie_records:
		if peer != actor and int(p.b7_jie_records[peer]) >= int(f.distinct):
			greatest = false
	p.b7_jie_records[actor] = maxi(int(p.b7_jie_records.get(actor, 0)), int(f.distinct))
	if greatest and int(p.b7_jie_rewards) < 2 and sim._present(owner) and sim._present(actor) and sim._has_skill(owner, QING):
		p.b7_jie_rewards += 1
		_do_qing(sim, owner, actor)


static func _do_qing(sim, actor: int, peer: int) -> void:
	Ledger.skill(sim, actor, QING)
	if _camp(sim, actor) == _camp(sim, peer):
		sim._draw(actor, 1)
		sim._draw(peer, 1)
	else:
		sim._new_frame(FRAME, {"source": actor, "target": peer, "effect": QING, "step": "qing_self"})


static func _peer_options(sim, f: Dictionary, actor: int) -> Array[Dictionary]:
	var options: Array[Dictionary] = sim._zone_choices(int(f.target), false, actor)
	for op: Dictionary in options:
		op.skill = QING
		op.id += ":" + QING
	return options


## QingShi:54–82, 183–212 and 233–255. Presentation of the stock
## one-physical-card receipts; no additional command or identity disclosure.
static func project_qingshi(sim, f: Dictionary, d: Dictionary) -> void:
	if f.get("kind") != FRAME or f.get("effect") != QING or d.get("kind") != ASK \
			or int(f.source) != int(d.actor) or f.step != d.get("stage", ""):
		return
	var actor := int(d.actor)
	match String(d.stage):
		"qing_peer":
			var targets: Array[Dictionary] = []
			var pass_wire := ""
			for op: Dictionary in d.options:
				if op.action == "choose_peer" and int(op.target) >= 0:
					targets.append({"seat": int(op.target), "id": op.id})
				elif op.action == "pass":
					pass_wire = op.id
			if targets.is_empty():
				return
			d.pc_qingshi = {"stage": "target", "targets": targets, "pass": pass_wire,
				"hint": "你可以发动清识，选择1名角色，根据你与其阵营异同执行效果"}
		"qing_self":
			var cards: Array[Dictionary] = []
			for op: Dictionary in d.options:
				var id := int(op.card)
				if op.action != "discard" or int(op.target) != actor or id < 0:
					continue
				# Ledger.he only admitted actual payable held cards, and this
				# private projection does not teach the room any hand identities.
				var zone := "hand" if id in sim._players[actor].hand else "equip"
				cards.append({"card": id, "zone": zone, "id": op.id})
			if cards.is_empty():
				return
			d.pc_qingshi = {"stage": "self", "cards": cards, "hint": "请弃置自己的1张牌"}
		_:
			return
	d.hint = d.pc_qingshi.hint
	d.pc_reply_clock = true


static func qingshi_zone(f: Dictionary, d: Dictionary, players: Array) -> Dictionary:
	if f.get("kind") != FRAME or f.get("effect") != QING or d.get("kind") != ASK \
			or f.get("step") != "qing_strip" or int(f.source) != int(d.actor) or int(f.target) != int(d.target):
		return {}
	var zone := SkillZone.project(d, players, {}, [1455, ASK, "qing_strip", "", SkillZone.HAND | SkillZone.EQUIP])
	if not zone.is_empty():
		zone.clock = true
		zone.tip = "请弃置其中的1张牌"
		zone.title_asset = "original_pc/skill_zone_titles/game_skill_tittle_1455.png"
		zone.equip_order = [0, 1, 3, 2, 4]
	return zone


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var options: Array[Dictionary] = []
	match String(f.step):
		"jie_suit":
			for suit: String in SUITS:
				# The chooser can see the submitted hand, not which suits remain in the deck.
				var op := Ledger.op(sim, f, "suit")
				op.suit = suit
				op.id += ":" + suit
				options.append(op)
		"jie_award":
			_award(sim, actor, f)
			return
		"qing_peer":
			for peer: int in Ledger.seats(sim, actor):
				options.append(Ledger.op(sim, f, "choose_peer", -1, peer))
		"qing_self":
			for id: int in Ledger.he(sim, actor):
				options.append(Ledger.op(sim, f, "discard", id, actor))
			if options.is_empty():
				f.step = "qing_strip"
				return
		"qing_strip":
			options = _peer_options(sim, f, actor)
	Ledger.ask(sim, f, actor, options, f.step in ["jie_suit", "qing_peer"], ASK)
	if not sim._choice.is_empty() and f.step == "jie_suit":
		sim._choice.materials = f.faces.duplicate(true)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		if f.step == "jie_suit":
			f.erase("faces")
			f.step = "jie_award"
		else:
			sim._frames.pop_back()
		return
	match String(f.step):
		"jie_suit":
			_resolve_suit(sim, actor, f, String(op.suit))
		"qing_peer":
			sim._frames.pop_back()
			_do_qing(sim, actor, int(op.target))
		"qing_self":
			f.step = "qing_strip"
			sim._discard_held(actor, int(op.card), QING)
		"qing_strip":
			sim._frames.pop_back()
			sim._remove_zone_card(int(f.target), op, QING, actor)
