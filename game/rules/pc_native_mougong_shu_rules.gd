extends RefCounted
## PC 4.6.1.0: MouXuanHuo 1134, MouEnYuan 1135,
## MouLianHuan 1141 and MouNiePan 1142. Groups carry real card IDs.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_mougong_shu"
const ASK := "pc_native_mougong_shu_choice"
const PLAY := "pc_native_mougong_xuanhuo"
const XUAN := "mou_xuanhuo"
const EN := "mou_enyuan"
const LIAN := "mou_lianhuan"
const NIE := "mou_niepan"
const XUAN_CAP := 5
const EN_THRESHOLD := 3
const EN_RETURN := 3


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _unmarked(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool:
		return not sim._players[seat].has("b11_xuan"))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if (sim._has_skill(actor, XUAN) and int(sim._hero_turn.used.get(XUAN, -1)) != _phase(sim)
			and not _unmarked(sim, actor).is_empty() and not Ledger.he(sim, actor).is_empty()):
		opts.append(sim._opt(PLAY, -1, -1, XUAN, XUAN))


static func start_play(sim, actor: int) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": XUAN, "step": "xuan_gift"})


static func _mark(sim, actor: int, target: int) -> void:
	var serial := int(sim._v5_state.get("b11_xuan_serial", 0)) + 1
	sim._v5_state.b11_xuan_serial = serial
	sim._players[target].b11_xuan = {"owner": actor, "serial": serial, "taken": 0}
	sim._emit("skill_mark", {"actor": actor, "target": target, "skill": XUAN, "mark": "xuan", "amount": 1})


static func _erase(sim, seat: int, skill: String) -> void:
	var mark: Dictionary = sim._players[seat].get("b11_xuan", {})
	if mark.is_empty():
		return
	sim._players[seat].erase("b11_xuan")
	sim._emit("skill_mark", {"actor": mark.owner, "target": seat, "skill": skill, "mark": "xuan", "amount": -1})


static func cleanup(sim, victim: int) -> void:
	for p: Dictionary in sim._players:
		if p.has("b11_xuan") and (int(p.id) == victim or int(p.b11_xuan.owner) == victim):
			_erase(sim, int(p.id), XUAN)


static func observe_gain(sim, receiver: int) -> void:
	# One entry per gain transaction: drawing N cards is not N triggers.
	if sim._phase == "draw" or sim._phase in ["opening_hand", "finished"]:
		return
	var mark: Dictionary = sim._players[receiver].get("b11_xuan", {})
	if mark.is_empty() or int(mark.taken) >= XUAN_CAP or not sim._present(int(mark.owner)) or not sim._has_skill(int(mark.owner), XUAN):
		return
	var queue: Array = sim._v5_state.get("b11_xuan_queue", [])
	queue.append([receiver, int(mark.serial)])
	sim._v5_state.b11_xuan_queue = queue


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b11_xuan_queue", [])
	while not queue.is_empty():
		var entry: Array = queue.pop_front()
		var target := int(entry[0])
		var p: Dictionary = sim._players[target]
		var mark: Dictionary = p.get("b11_xuan", {})
		if (mark.is_empty() or int(entry[1]) != int(mark.serial) or int(mark.taken) == XUAN_CAP
				or not sim._present(target) or p.hand.is_empty()):
			continue
		var owner := int(mark.owner)
		if not sim._present(owner) or not sim._has_skill(owner, XUAN):
			continue
		var id := int(p.hand[sim._rng.pick(p.hand.size())])
		mark.taken += 1
		Ledger.skill(sim, owner, XUAN)
		sim._take(target, id, false)
		sim._gain_hand(owner, id, XUAN)
		sim._emit("skill_taken", {"actor": owner, "target": target, "skill": XUAN, "zone": "hand", "amount": 1})
		CV.after_gain(sim, owner, 1)
		return true
	return false


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, EN):
		return false
	for target: int in Ledger.seats(sim, actor, false):
		var mark: Dictionary = sim._players[target].get("b11_xuan", {})
		if int(mark.get("owner", -1)) != actor:
			continue
		var repays := int(mark.taken) >= EN_THRESHOLD
		Ledger.skill(sim, actor, EN)
		_erase(sim, target, EN)
		sim._new_frame(FRAME, {"source": actor, "target": target, "effect": EN,
			"step": "en_return" if repays else "en_recover",
			"needed": mini(EN_RETURN, Ledger.he(sim, actor).size()), "selected": []})
		if not repays:
			CV.lose_hp(sim, target, 1, EN)
		return true
	return false


static func _give_many(sim, source: int, target: int, cards: Array) -> void:
	var loss := false
	var shown: Array[Dictionary] = []
	for id: int in cards:
		var public: bool = not sim._players[source].hand.has(id)
		if public:
			shown.append(sim._public_card(id))
		loss = sim._take(source, id, public) or loss
	sim._gain_hand_many(target, cards)
	sim._emit("skill_given", {"actor": source, "target": target,
		"skill": EN, "amount": cards.size(), "cards": shown})
	CV.after_gain(sim, target, cards.size())
	if loss:
		sim._heal(source, source, "baiyin")


static func project(p: Dictionary, state: Dictionary) -> void:
	if p.has("b11_xuan"):
		state.xuanhuo = {"source": int(p.b11_xuan.owner), "taken": int(p.b11_xuan.taken)}
	if p.get("b11_lian_level2", false):
		state.lianhuan_level = 2


static func upgraded(sim, actor: int) -> bool:
	return sim._players[actor].get("b11_lian_level2", false) and sim._has_skill(actor, LIAN)


static func allow_chain_use(sim, actor: int) -> bool:
	return int(sim._hero_turn.used.get(LIAN, -1)) != _phase(sim)


static func use_chain(sim, actor: int, skill: String) -> void:
	if skill == LIAN and actor == sim._active:
		sim._hero_turn.used[LIAN] = _phase(sim)


static func wide_chains(sim, actor: int, id: int, skill: String, seats: Array[int]) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	var black := not C.is_red(Wu.suit(sim, actor, id))
	var legal := seats.filter(func(seat: int) -> bool: return sim._native_target_allowed(actor, seat, "tiesuo", black))
	for mask in range(1, 1 << legal.size()):
		var targets: Array[int] = []
		for i in legal.size():
			if mask & (1 << i):
				targets.append(int(legal[i]))
		var option: Dictionary = sim._opt("use", id, targets[0], "tiesuo", skill)
		option.targets = targets
		option.b11_wide_chain = true
		option.id += ":chain:%d" % mask
		opts.append(option)
	return opts


static func before_card(sim, f: Dictionary, targets: Array) -> bool:
	if f.step != "start" or f.effect != "tiesuo" or f.get("b11_lian_checked", false) or targets.is_empty():
		return false
	var actor := int(f.source)
	if not sim._present(actor) or not sim._has_skill(actor, LIAN):
		return false
	f.b11_lian_checked = true
	var upgraded_now := upgraded(sim, actor)
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": LIAN, "peers": targets.duplicate(),
		"step": "lian_strip" if upgraded_now else "lian_offer", "cursor": 0})
	if upgraded_now:
		Ledger.skill(sim, actor, LIAN)
	return true


static func rescue(sim, parent: Dictionary) -> bool:
	var actor := int(parent.target)
	if (parent.get("b11_nie_seen", false) or sim._players[actor].get("b11_nie_used", false)
			or not sim._present(actor) or not sim._has_skill(actor, NIE)):
		return false
	parent.b11_nie_seen = true
	sim._new_frame(FRAME, {"source": actor, "target": actor, "effect": NIE, "step": "nie_offer"})
	return true


static func reset_board(sim, target: int, by: String) -> void:
	sim._set_linked(target, false, by)
	var p: Dictionary = sim._players[target]
	if p.get("hero_face_down", false):
		p.hero_face_down = false
		sim._emit("turn_over", {"actor": target, "face_down": false, "reason": by})


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	var opts: Array[Dictionary] = []
	var optional := false
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	match String(f.step):
		"xuan_gift":
			for id: int in Ledger.he(sim, actor):
				opts.append(Ledger.op(sim, f, "select", id))
			optional = true
		"xuan_peer":
			for peer: int in _unmarked(sim, actor):
				opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
			optional = true
		"en_recover":
			sim._frames.pop_back()
			sim._heal(actor, actor, EN)
			return
		"en_return":
			if not sim._present(target):
				sim._frames.pop_back()
				return
			var cards := Ledger.he(sim, actor)
			f.selected = f.selected.filter(func(id: int) -> bool: return cards.has(id))
			var required := mini(int(f.needed), cards.size())
			if f.selected.size() >= required:
				sim._frames.pop_back()
				if required > 0:
					_give_many(sim, actor, target, f.selected)
				return
			for id: int in cards:
				if not f.selected.has(id):
					opts.append(Ledger.op(sim, f, "give", id, target))
		"lian_offer", "nie_offer":
			opts.append(Ledger.op(sim, f, "invoke"))
			optional = true
		"lian_strip":
			while int(f.cursor) < f.peers.size():
				var peer := int(f.peers[f.cursor])
				f.cursor += 1
				if not sim._present(peer) or sim._players[peer].linked or sim._players[peer].hand.is_empty():
					continue
				var ids: Array = sim._players[peer].hand
				sim._discard_held(peer, int(ids[sim._rng.pick(ids.size())]), LIAN, false, false, actor)
				return
			sim._frames.pop_back()
			return
		"nie_restore":
			sim._frames.pop_back()
			sim._draw(actor, 2)
			if int(sim._players[actor].hp) < 2:
				sim._heal(actor, actor, NIE, 2 - int(sim._players[actor].hp))
			reset_board(sim, actor, NIE)
			sim._players[actor].b11_lian_level2 = true
			sim._emit("skill_upgraded", {"actor": actor, "skill": LIAN, "level": 2})
			return
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty() and f.has("selected"):
		sim._choice.selected_cards = f.selected.duplicate()
	if not sim._choice.is_empty() and f.step == "lian_offer":
		sim._choice.targets = f.peers.duplicate()


static func apply(sim, actor: int, option: Dictionary, f: Dictionary) -> void:
	if option.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"xuan_gift":
			f.card = int(option.card)
			f.step = "xuan_peer"
		"xuan_peer":
			var target := int(option.target)
			sim._frames.pop_back()
			sim._hero_turn.used[XUAN] = _phase(sim)
			Ledger.skill(sim, actor, XUAN)
			Ledger.give(sim, actor, target, int(f.card), XUAN)
			_mark(sim, actor, target)
		"en_return":
			f.selected.append(int(option.card))
		"lian_offer":
			f.step = "lian_strip"
			Ledger.skill(sim, actor, LIAN)
			CV.lose_hp(sim, actor, 1, LIAN)
		"nie_offer":
			var p: Dictionary = sim._players[actor]
			p.b11_nie_used = true
			f.step = "nie_restore"
			Ledger.skill(sim, actor, NIE)
			for id: int in Ledger.he(sim, actor):
				# Keep equipment-loss effects; the later recovery still targets 2 HP.
				sim._discard_held(actor, id, NIE)
			for pending: Dictionary in p.judgment.duplicate():
				sim._remove_judgment(actor, int(pending.id), NIE)
