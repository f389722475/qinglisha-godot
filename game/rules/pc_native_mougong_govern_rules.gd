extends RefCounted
const MaterialEdit := preload("res://content/pc_material_edit.gd")
## PC 4.6.1.0: 谋曹操（1079–1081）、谋孙权（1463、1464、1002）。
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Disclose := preload("res://rules/pc_native_mougong_disclose_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Shi := preload("res://rules/pc_native_shi_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_mougong_govern"
const ASK := "pc_native_mougong_govern_choice"
const PLAY := "pc_native_mougong_govern_play"
const JIAN := "mou_jianxiong"
const QING := "mou_qingzheng"
const HU := "mou_hujia"
const ZHI := "mou_zhiheng"
const TONG := "mou_tongye"
const JIU := "mou_jiuyuan"


static func _start(sim, owner: int, key: String, step_name: String, more: Dictionary = {}) -> void:
	var data := {"source": owner, "target": -1, "effect": key, "step": step_name}
	data.merge(more, true)
	sim._new_frame(FRAME, data)


static func _zhi_mark(sim, owner: int) -> int:
	return int(sim._players[owner].get("b14_zhishi", 0))


static func _set_zhi(sim, owner: int, value: int, key: String) -> void:
	sim._players[owner].b14_zhishi = value
	sim._emit("skill_mark", {"actor": owner, "skill": key, "mark": "治世", "amount": value})


static func setup(sim) -> bool:
	for owner: int in Ledger.seats(sim, sim._active):
		if not sim._has_skill(owner, JIAN) or sim._players[owner].has("b14_zhishi"):
			continue
		sim._players[owner].b14_zhishi = 0
		_start(sim, owner, JIAN, "jian_initial")
		return true
	return false


static func _own_suits(sim, actor: int) -> Dictionary:
	var by_suit := {}
	for id: int in sim._players[actor].hand:
		var suit := Wu.suit(sim, actor, id)
		if not by_suit.has(suit):
			by_suit[suit] = []
		by_suit[suit].append(id)
	return by_suit


static func _qing_peers(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(i: int) -> bool: return not sim._players[i].hand.is_empty())


static func play_open(sim, actor: int) -> bool:
	if not sim._has_skill(actor, QING):
		return false
	var phase := int(sim._v5_state.get("b9_phase", 0))
	if int(sim._hero_turn.get("b14_qing_asked", -1)) == phase:
		return false
	sim._hero_turn.b14_qing_asked = phase
	var required := maxi(1, 3 - _zhi_mark(sim, actor))
	if _own_suits(sim, actor).size() < required or _qing_peers(sim, actor).is_empty():
		return false
	_start(sim, actor, QING, "qing_suit", {"selected": [], "required": required})
	return true


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	var phase := int(sim._v5_state.get("b9_phase", 0))
	if sim._has_skill(actor, ZHI) and int(sim._hero_turn.used.get(ZHI, -1)) != phase and not Ledger.he(sim, actor).is_empty():
		opts.append(sim._opt(PLAY, -1, -1, ZHI, ZHI))


static func begin_play(sim, actor: int) -> void:
	_start(sim, actor, ZHI, "zhi_cards", {"selected": []})


static func material_edit(f: Dictionary, d: Dictionary) -> Dictionary:
	if f.effect != ZHI or d.stage != "zhi_cards" or not f.selected.is_empty():
		return {}
	var legal := MaterialEdit.cards(d, "select")
	return MaterialEdit.make(legal, 1, legal.size())


static func _zones(sim, actor: int) -> Array[int]:
	var p: Dictionary = sim._players[actor]
	var eq := 0
	for slot: String in sim._equip_slots():
		eq += int(int(p.get(slot, -1)) >= 0)
	return [p.hand.size(), eq, p.get("judgment", []).size()]


static func _same_zones(sim, actor: int) -> int:
	var z := _zones(sim, actor)
	if z[0] == z[1] and z[1] == z[2]:
		return 3
	return 2 if z[0] == z[1] or z[1] == z[2] or z[0] == z[2] else 0


static func turn_end(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, TONG) or sim._hero_turn.asked.has(TONG):
		return false
	sim._hero_turn.asked[TONG] = true
	var mine := _zones(sim, actor)
	var matched := [false, false, false]
	for seat: int in Ledger.seats(sim, actor, false):
		var theirs := _zones(sim, seat)
		for i in range(3):
			matched[i] = matched[i] or mine[i] == theirs[i]
	if matched.has(false):
		return false
	var p: Dictionary = sim._players[actor]
	var history: Array = p.get("b14_tong_names", [])
	var pool := Shi._pool(sim, func(id: int) -> bool: return not history.has(sim._cards[id].type), true)
	if pool.is_empty():
		return false
	var id: int = pool[sim._rng.pick(pool.size())]
	Shi._pull(sim, id)
	history.append(sim._cards[id].type)
	p.b14_tong_names = history
	Ledger.skill(sim, actor, TONG)
	sim._gain_hand(actor, id, TONG)
	sim._emit("skill_gain", {"actor": actor, "skill": TONG, "amount": 1, "shown": sim._public_card(id)})
	CV.after_gain(sim, actor, 1)
	return true


static func peach_bonus(sim, actor: int, target: int) -> int:
	return int(actor != target and sim._present(actor) and sim._effective_faction(actor) == "吴"
		and sim._present(target) and sim._native_lord_eligible(target, JIU))


static func note_peach(sim, kind: String, event: Dictionary) -> void:
	if kind not in ["use", "respond"] or event.get("card", "") != "tao":
		return
	var actor := int(event.get("actor", -1))
	if actor < 0 or actor >= sim._seat_count or not sim._present(actor) or sim._effective_faction(actor) != "吴":
		return
	for lord: int in sim._native_lord_seats(JIU):
		if lord == actor:
			continue
		Ledger.skill(sim, lord, JIU)
		sim._draw(lord, 1)


static func damage_in(sim, hit: Dictionary) -> bool:
	var owner := int(hit.target)
	if (hit.get("b14_hu_seen", false) or not sim._present(owner) or not sim._native_lord_eligible(owner, HU)
			or int(sim._players[owner].get("b14_hu_round", -1)) == sim._round):
		return false
	hit.b14_hu_seen = true
	var peers := _hu_peers(sim, owner)
	if peers.is_empty():
		return false
	_start(sim, owner, HU, "hu_redirect", {"hit": hit})
	return true


static func _hu_peers(sim, owner: int) -> Array[int]:
	return Ledger.seats(sim, owner, false).filter(func(i: int) -> bool: return sim._effective_faction(i) == "魏")


static func after_damage(sim, hit: Dictionary) -> bool:
	var owner := int(hit.target)
	if hit.get("b14_jian_seen", false) or not sim._has_skill(owner, JIAN):
		return false
	hit.b14_jian_seen = true
	if (sim._pending_damage_materials(hit).is_empty() and _zhi_mark(sim, owner) == 0
			and sim._deck.is_empty() and sim._discard.is_empty()):
		return false
	_start(sim, owner, JIAN, "jian_after", {"hit": hit})
	return true


static func project(p: Dictionary, state: Dictionary) -> void:
	if p.has("b14_zhishi"):
		state.b14_zhishi = int(p.b14_zhishi)


static func _option(sim, f: Dictionary, action: String, value: String, label: String) -> Dictionary:
	var op: Dictionary = sim._opt(action, -1, -1, value, f.effect)
	op.label = label
	return op


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	if not sim._present(owner):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	var optional := false
	match String(f.step):
		"jian_initial":
			for n in [0, 1, 2]:
				opts.append(_option(sim, f, "choose_count", str(n), "获得%d个治世标记" % n))
		"jian_after":
			opts.append(_option(sim, f, "invoke", JIAN, "发动奸雄"))
			optional = true
		"jian_remove":
			if _zhi_mark(sim, owner) <= 0:
				sim._frames.pop_back()
				return
			opts.append(_option(sim, f, "invoke", JIAN, "弃置一个治世标记"))
			optional = true
		"qing_suit", "qing_other_suit":
			var other: bool = f.step == "qing_other_suit"
			var picked := int(f.target) if other else owner
			if not sim._present(picked) or sim._players[picked].hand.is_empty():
				f.step = "qing_mark"
				return
			var by_suit := _own_suits(sim, picked)
			for suit: String in by_suit:
				if not f.selected.has(suit) or other:
					var count: int = by_suit[suit].size()
					var op := _option(sim, f, "choose_suit", suit, "%s · %d张" % [Disclose.SUITS.get(suit, suit), count])
					op.count = count
					if other:
						var faces := PackedStringArray()
						for id: int in by_suit[suit]:
							var face := Wu.face(sim, picked, id)
							faces.append("%s%s【%s】" % [Disclose.SUITS.get(face.suit, ""),
								C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))])
						op.private_preview = "\n".join(faces)
					opts.append(op)
			optional = not other
		"qing_peer":
			opts = Ledger._peers(sim, f, _qing_peers(sim, owner))
			optional = true
		"qing_mark":
			if not sim._has_skill(owner, JIAN) or _zhi_mark(sim, owner) >= 2:
				sim._frames.pop_back()
				return
			opts.append(_option(sim, f, "invoke", QING, "获得一个治世标记"))
			optional = true
		"hu_redirect":
			opts = Ledger._peers(sim, f, _hu_peers(sim, owner))
			optional = true
		"zhi_cards":
			for id: int in Ledger.he(sim, owner):
				if not f.selected.has(id):
					opts.append(Ledger.op(sim, f, "select", id))
			if not f.selected.is_empty():
				opts.append(_option(sim, f, "finish", ZHI, "弃置%d张并制衡" % f.selected.size()))
			optional = true
		_:
			sim._frames.pop_back()
			return
	Ledger.ask(sim, f, owner, opts, optional, ASK)
	if f.step == "qing_other_suit" and not sim._choice.is_empty():
		# _choice is projected only to its actor; nothing in the public events reveals this hand.
		sim._choice.shown = sim._players[int(f.target)].hand.map(func(id: int) -> Dictionary: return Wu.face(sim, int(f.target), id))
		sim._choice.limit = int(f.paid)
	if f.step in ["qing_suit", "zhi_cards"] and not sim._choice.is_empty():
		sim._choice.selected_count = f.selected.size()


static func _discard(sim, actor: int, cards: Array, key: String, discarder: int) -> bool:
	var lion := false
	for id: int in cards:
		lion = sim._discard_held(actor, id, key, true, false, discarder) or lion
	return lion


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"jian_initial":
			sim._frames.pop_back()
			var n := int(op.effective)
			if n > 0:
				Ledger.skill(sim, actor, JIAN)
				_set_zhi(sim, actor, n, JIAN)
		"jian_after":
			var n := _zhi_mark(sim, actor)
			Ledger.skill(sim, actor, JIAN)
			for id: int in sim._pending_damage_materials(f.hit):
				sim._ordering.erase(id)
				sim._gain_hand(actor, id, JIAN)
				sim._emit("skill_gain", {"actor": actor, "skill": JIAN, "amount": 1, "shown": sim._public_card(id)})
				CV.after_gain(sim, actor, 1)
			sim._draw(actor, maxi(0, 1 - n))
			f.step = "jian_remove"
		"jian_remove":
			sim._frames.pop_back()
			_set_zhi(sim, actor, _zhi_mark(sim, actor) - 1, JIAN)
		"qing_suit":
			f.selected.append(String(op.effective))
			if f.selected.size() == int(f.required):
				f.step = "qing_peer"
		"qing_peer":
			f.target = int(op.target)
			var by_suit := _own_suits(sim, actor)
			var cards: Array[int] = []
			for suit: String in f.selected:
				cards.append_array(by_suit.get(suit, []))
			f.paid = cards.size()
			f.step = "qing_other_suit"
			Ledger.skill(sim, actor, QING)
			_discard(sim, actor, cards, QING, actor)
		"qing_other_suit":
			var peer := int(f.target)
			var cards: Array = _own_suits(sim, peer).get(String(op.effective), [])
			f.step = "qing_mark"
			_discard(sim, peer, cards, QING, actor)
			if cards.size() < int(f.paid):
				sim._new_frame("damage", {"source": actor, "target": peer, "amount": 1, "effect": QING, "material": -1})
		"qing_mark":
			sim._frames.pop_back()
			_set_zhi(sim, actor, _zhi_mark(sim, actor) + 1, QING)
		"hu_redirect":
			sim._frames.pop_back()
			var hit: Dictionary = sim._frames.pop_back()
			var peer := int(op.target)
			var transfer := hit.duplicate(true)
			for key: String in ["kind", "id", "parent", "ignore_armor", "linked_hit"]:
				transfer.erase(key)
			transfer.step = "start"
			transfer.target = peer
			transfer.hero_damage_transfer = true
			sim._players[actor].b14_hu_round = sim._round
			Ledger.skill(sim, actor, HU)
			sim._emit("damage_transfer", {"actor": actor, "source": int(hit.source), "target": peer, "amount": int(hit.get("amount", 1)), "skill": HU})
			sim._new_frame("damage", transfer)
		"zhi_cards":
			if op.action == "select":
				f.selected.append(int(op.card))
				return
			if op.action == MaterialEdit.COMMIT:
				f.selected = op.materials
			sim._frames.pop_back()
			sim._hero_turn.used[ZHI] = int(sim._v5_state.get("b9_phase", 0))
			Ledger.skill(sim, actor, ZHI)
			var lion := _discard(sim, actor, f.selected, ZHI, actor)
			var n: int = f.selected.size() + _same_zones(sim, actor)
			if lion:
				sim._heal(actor, actor, "baiyin")
			sim._draw(actor, n)
