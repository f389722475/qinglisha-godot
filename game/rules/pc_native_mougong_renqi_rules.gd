extends RefCounted
## PC 4.6.1.0: 谋卢植（1197/1198）、谋黄月英（1214/1215）。
## 任 is a face-down player pile. 奇 follows acquired physical cards, not draw counts.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Disclose := preload("res://rules/pc_native_mougong_disclose_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "pc_native_mougong_renqi"
const ASK := "pc_native_mougong_renqi_choice"
const PLAY := "pc_native_mougong_renqi_play"
const MING := "mou_mingren"
const ZHEN := "mou_zhenliang"
const JI := "mou_jizhi"
const QI := "mou_qicai"
const PILE := "mou_ren"


static func _start(sim, owner: int, key: String, stage: String, extra: Dictionary = {}) -> void:
	var f := {"source": owner, "target": -1, "effect": key, "step": stage}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func setup(sim) -> bool:
	for actor: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[actor]
		if p.get("b15_ming_setup", false) or not sim._has_skill(actor, MING):
			continue
		p.b15_ming_setup = true
		Ledger.skill(sim, actor, MING)
		sim._draw(actor, 2)
		if not p.hand.is_empty():
			_start(sim, actor, MING, "ren_start")
		return true
	return false


static func end_phase(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, MING) or sim._hero_turn.asked.has(MING)
			or Ledger.pile(sim, actor, PILE).is_empty() or sim._players[actor].hand.is_empty()):
		return false
	sim._hero_turn.asked[MING] = true
	_start(sim, actor, MING, "ren_swap")
	return true


static func _ren(sim, actor: int) -> int:
	var pile := Ledger.pile(sim, actor, PILE)
	return int(pile[0]) if not pile.is_empty() else -1


static func _kind(effect: String) -> String:
	var key := String(C.definition(effect).get("kind", ""))
	if key in ["trick", "delayed"]:
		return "trick"
	return "equipment" if key in ["weapon", "armor", "offensive_mount", "defensive_mount", "treasure"] else key


static func _costs(sim, actor: int) -> Array[int]:
	var id := _ren(sim, actor)
	if id < 0:
		return []
	var red := C.is_red(Wu.suit(sim, actor, id))
	return Ledger.he(sim, actor).filter(func(card: int) -> bool: return C.is_red(Wu.suit(sim, actor, card)) == red)


static func _pay_count(sim, actor: int, peer: int) -> int:
	return maxi(1, absi(int(sim._players[actor].hp) - int(sim._players[peer].hp)))


static func _targets(sim, actor: int) -> Array[int]:
	var costs := _costs(sim, actor).size()
	var reach: int = sim._attack_reach(actor, sim._equipment(actor, "weapon"))
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool:
		return sim._native_attack_contains(actor,peer,sim._distance(actor, peer) <= reach) and costs >= _pay_count(sim, actor, peer))


static func _qi_peers(sim, owner: int, id: int) -> Array[int]:
	var slot := String(C.definition(sim._cards[id].type).get("kind", ""))
	if not sim._equip_slots().has(slot):
		return []
	return Ledger.seats(sim, owner, false).filter(func(peer: int) -> bool:
		return not sim._native_area_closed(peer, slot) and int(sim._players[peer].get(slot, -1)) < 0)


static func _qi_cards(sim, actor: int, one := false) -> Array[int]:
	var ids: Array[int] = []
	for pile: Array in [sim._players[actor].hand, sim._discard]:
		for id: int in pile:
			if not _qi_peers(sim, actor, id).is_empty():
				ids.append(id)
				if one:
					return ids
	return ids


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if (sim._has_skill(actor, ZHEN) and not sim._players[actor].get("b15_zhen_yin", false)
			and int(sim._hero_turn.used.get(ZHEN, -1)) != _phase(sim) and not _targets(sim, actor).is_empty()):
		opts.append(sim._opt(PLAY, -1, -1, ZHEN, ZHEN))
	if (sim._has_skill(actor, QI) and int(sim._hero_turn.used.get(QI, -1)) != _phase(sim)
			and not _qi_cards(sim, actor, true).is_empty()):
		opts.append(sim._opt(PLAY, -1, -1, QI, QI))


static func begin_play(sim, actor: int, skill: String) -> void:
	if skill == ZHEN:
		_start(sim, actor, ZHEN, "zhen_peer", {"selected": []})
	else:
		_start(sim, actor, QI, "mou_qi_equip")


static func _push_echo(sim, effect: String) -> void:
	var kind := _kind(effect)
	if kind.is_empty():
		return
	var queue: Array = sim._v5_state.get("b15_echo", [])
	for owner: int in Ledger.seats(sim, sim._active, false):
		if not sim._players[owner].get("b15_zhen_yin", false) or not sim._has_skill(owner, ZHEN):
			continue
		var id := _ren(sim, owner)
		if id >= 0 and kind == _kind(sim._cards[id].type):
			queue.append(owner)
	if not queue.is_empty():
		sim._v5_state.b15_echo = queue


static func after_card(sim, f: Dictionary) -> void:
	if not f.get("delay_resolution", false):
		_push_echo(sim, String(f.effect))


static func counters_complete(sim, f: Dictionary) -> void:
	for _i in range(int(f.get("b15_counter_ends", 0))):
		_push_echo(sim, "wuxie")
	f.erase("b15_counter_ends")


static func observe(sim, kind: String, event: Dictionary) -> void:
	if kind not in ["use", "respond"]:
		return
	var effect := String(event.get("card", ""))
	var cast := kind == "use" or effect == "wuxie"
	var actor := int(event.get("actor", -1))
	if cast and actor >= 0 and actor < sim._seat_count and sim._has_skill(actor, JI) and C.definition(effect).get("kind", "") == "trick":
		var receipt: Array[int] = []
		Ledger.skill(sim, actor, JI)
		sim._draw(actor, 1, receipt)
		Disclose.exempt(sim, actor, receipt)
		for id in receipt:
			if Disclose.uncounted(sim, actor, id):
				sim._note_turn_hand_red_tag(actor, id, 1214)
	if kind == "respond":
		# The native counter loop resolves the stacked 无懈 as a group.
		if effect == "wuxie" and not sim._frames.is_empty() and sim._frames.back().step == "counter":
			var frame: Dictionary = sim._frames.back()
			frame.b15_counter_ends = int(frame.get("b15_counter_ends", 0)) + 1
		else:
			_push_echo(sim, effect)


static func gained(sim, seat: int, id: int) -> void:
	var markers: Dictionary = sim._players[seat].get("b15_qi", {})
	if markers.is_empty() or C.definition(sim._cards[id].type).get("kind", "") != "trick":
		return
	var queue: Array = sim._v5_state.get("b15_gain", [])
	for owner: int in Ledger.seats(sim, sim._active):
		if markers.has(owner):
			queue.append({"seat": seat, "id": id, "owner": owner, "epoch": int(markers[owner].epoch)})
	if not queue.is_empty():
		sim._v5_state.b15_gain = queue


static func flush(sim) -> bool:
	var transfers: Array = sim._v5_state.get("b15_gain", [])
	while not transfers.is_empty():
		var entry: Dictionary = transfers.pop_front()
		var owner := int(entry.owner)
		var from := int(entry.seat)
		var id := int(entry.id)
		var markers: Dictionary = sim._players[from].get("b15_qi", {})
		var mark: Dictionary = markers.get(owner, {})
		if (not sim._present(owner) or not sim._has_skill(owner, QI) or not sim._present(from)
				or mark.get("epoch", -1) != entry.epoch or not sim._players[from].hand.has(id)):
			continue
		mark.left = int(mark.left) - 1
		var left := int(mark.left)
		if left == 0:
			markers.erase(owner)
		Ledger.skill(sim, owner, QI)
		Ledger.give(sim, from, owner, id, QI)
		sim._emit("skill_mark", {"actor": from, "source": owner, "skill": QI, "mark": "奇", "amount": left})
		return true
	sim._v5_state.erase("b15_gain")
	var echoes: Array = sim._v5_state.get("b15_echo", [])
	while not echoes.is_empty():
		var owner := int(echoes.pop_front())
		if not sim._present(owner) or not sim._has_skill(owner, ZHEN) or not sim._players[owner].get("b15_zhen_yin", false):
			continue
		_start(sim, owner, ZHEN, "zhen_draw")
		return true
	sim._v5_state.erase("b15_echo")
	return false


static func cleanup(sim, seat: int) -> void:
	for p: Dictionary in sim._players:
		if p.has("b15_qi"):
			p.b15_qi.erase(seat)
	sim._players[seat].erase("b15_qi")


static func project(p: Dictionary, state: Dictionary) -> void:
	if p.has("b15_zhen_yin"):
		state.zhenliang_side = "yin" if p.b15_zhen_yin else "yang"
	var marks: Dictionary = p.get("b15_qi", {})
	if not marks.is_empty():
		state.qicai_marks = marks.keys().map(func(owner: int) -> Dictionary:
			return {"owner": owner, "remaining": int(marks[owner].left)})


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	if not sim._present(owner):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	var optional := true
	match String(f.step):
		"ren_start", "ren_swap":
			opts = Ledger._select(sim, f, sim._players[owner].hand)
			optional = f.step != "ren_start"
		"zhen_peer":
			opts = Ledger._peers(sim, f, _targets(sim, owner))
		"zhen_pay":
			for id: int in _costs(sim, owner):
				if not f.selected.has(id):
					opts.append(Ledger.op(sim, f, "select", id))
		"zhen_draw":
			opts = Ledger._peers(sim, f, Ledger.seats(sim, owner))
		"mou_qi_equip":
			for id: int in _qi_cards(sim, owner):
				var op := Ledger.op(sim, f, "select", id)
				if sim._discard.has(id):
					op.public_zone = "discard"
					op.label = "弃牌堆 · %s（%s%s）" % [C.definition(sim._cards[id].type).name,
						Disclose.SUITS.get(sim._cards[id].suit, ""), str(sim._cards[id].rank)]
				opts.append(op)
		"mou_qi_target":
			opts = Ledger._peers(sim, f, _qi_peers(sim, owner, int(f.equipment)))
		_:
			sim._frames.pop_back()
			return
	Ledger.ask(sim, f, owner, opts, optional, ASK)
	if f.step == "zhen_pay" and not sim._choice.is_empty():
		sim._choice.cost_left = int(f.required) - f.selected.size()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	var id := int(op.card)
	var target := int(op.target)
	match String(f.step):
		"ren_start", "ren_swap":
			sim._frames.pop_back()
			var old := _ren(sim, actor)
			if old >= 0:
				Ledger.skill(sim, actor, MING)
			sim._take(actor, id)
			Ledger._assign(sim, actor, PILE, [id])
			sim._emit("skill_store", {"actor": actor, "skill": MING, "pile": PILE, "amount": 1})
			if old >= 0:
				sim._gain_hand(actor, old, MING)
				CV.after_gain(sim, actor, 1)
			else:
				Ledger.pile_changed(sim, true)
		"zhen_peer":
			f.target = target
			f.required = _pay_count(sim, actor, target)
			f.step = "zhen_pay"
		"zhen_pay":
			f.selected.append(id)
			if f.selected.size() < int(f.required):
				return
			sim._frames.pop_back()
			sim._hero_turn.used[ZHEN] = _phase(sim)
			sim._players[actor].b15_zhen_yin = true
			Ledger.skill(sim, actor, ZHEN)
			var lion := false
			for cost: int in f.selected:
				lion = sim._discard_held(actor, cost, ZHEN, true) or lion
			if lion:
				sim._heal(actor, actor, "baiyin")
			sim._new_frame("damage", {"source": actor, "target": int(f.target), "effect": ZHEN, "material": -1, "amount": 1})
		"zhen_draw":
			sim._frames.pop_back()
			sim._players[actor].b15_zhen_yin = false
			Ledger.skill(sim, actor, ZHEN)
			sim._draw(target, 2)
		"mou_qi_equip":
			f.equipment = id
			f.step = "mou_qi_target"
		"mou_qi_target":
			sim._frames.pop_back()
			id = int(f.equipment)
			sim._hero_turn.used[QI] = _phase(sim)
			Ledger.skill(sim, actor, QI)
			if sim._discard.has(id):
				sim._discard.erase(id)
			else:
				if sim._native_sp_vehicle_stays(actor, id, QI):
					return
				sim._take(actor, id, true)
			sim._ordering.append(id)
			sim._equip_ordered(target, id)
			var slot := String(C.definition(sim._cards[id].type).kind)
			if int(sim._players[target][slot]) == id:
				var marks: Dictionary = sim._players[target].get("b15_qi", {})
				marks[actor] = {"left": 3, "epoch": int(f.id)}
				sim._players[target].b15_qi = marks
				sim._emit("skill_mark", {"actor": target, "source": actor, "skill": QI, "mark": "奇", "amount": 3})
