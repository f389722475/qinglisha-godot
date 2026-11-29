extends RefCounted
## PC 468/469: a timed skill loan, individual equipment slots, and the raid camp.

const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Wake := preload("res://rules/pc_native_divine_awakening_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Re := preload("res://rules/pc_native_restriction_rules.gd")
const Huan := preload("res://rules/pc_huan_skill_pool.gd")
const Denied := preload("res://content/pc_native_duorui_exclusions.gd")
const FRAME := "pc_native_divine_raiders"
const ASK := "pc_native_divine_raiders_choice"
const PLAY := "pc_native_divine_raiders_play"
const DUO := "shen_duorui"
const ZHI := "shen_zhiti"
const PO := "shen_poxi"
const POXI_BATCH := "pc_poxi_batch"
const POXI_BATCH_PREFIX := POXI_BATCH + ":"
const POXI_SUITS := ["heart", "diamond", "club", "spade"]
const YING := "shen_jieying_gan"
const SLOT_NAMES := {"weapon": "武器栏", "armor": "防具栏", "offensive_mount": "-1坐骑栏", "defensive_mount": "+1坐骑栏",
	"treasure": "宝物栏", "combined_mount": "坐骑栏"}
const DUO_SLOTS := ["weapon", "armor", "offensive_mount", "defensive_mount"]
const INITIAL_ONLY := ["shen_tamo", "shen_qixing", "shen_tianzuo"]


static func _frame(sim, actor: int, target: int, key: String, stage: String, fields := {}) -> void:
	var out := {"source": actor, "target": target, "effect": key, "step": stage}
	out.merge(fields, true)
	sim._new_frame(FRAME, out)


static func _loan(sim, actor: int) -> Dictionary:
	return sim._players[actor].get("b43_duo_loan", {})


static func _eligible(sim, target: int) -> Array[String]:
	var p: Dictionary = sim._players[target]
	var profile: Dictionary = sim._hero_profile(p.hero)
	var skills: Array[String] = []
	for key: String in profile.skills:
		if key not in Denied.KEYS and key not in skills and not blocked(sim, target, key):
			skills.append(key)
	return skills


static func _slot_choices(sim, f: Dictionary, actor: int, slots: Array, open: bool) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for key: String in slots:
		if sim._native_area_closed(actor, key) == open:
			var o: Dictionary = sim._opt("raider_slot", -1, actor, key, String(f.effect))
			o.label = ("恢复" if open else "废除") + SLOT_NAMES.get(key, key)
			opts.append(o)
	return opts


static func _threat(sim, actor: int, target: int) -> bool:
	if (actor < 0 or target < 0 or actor == target or not sim._present(actor) or not sim._present(target)
			or not sim._can_recover(target) or not sim._has_skill(actor, ZHI)):
		return false
	var weapon: String = sim._equipment(actor, "weapon")
	return sim._native_divine_reaches(actor, target) or sim._native_attack_contains(actor,target,sim._distance(actor, target) <= sim._attack_reach(actor, weapon))


static func restore_event(sim, actor: int, other: int) -> void:
	if not _threat(sim, actor, other) or _slot_choices(sim, {"effect": ZHI}, actor, sim._equip_slots(), true).is_empty():
		return
	var queue: Array = sim._v5_state.get("b43_restore", [])
	queue.append({"actor": actor, "other": other})
	sim._v5_state.b43_restore = queue


static func observe(sim, kind: String, e: Dictionary) -> void:
	if kind == "pindian":
		var winner := int(e.get("winner", -1))
		if winner >= 0:
			restore_event(sim, winner, int(e.target) if winner == int(e.actor) else int(e.actor))


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b43_restore", [])
	while not queue.is_empty():
		var hit: Dictionary = queue.pop_front()
		var owner := int(hit.actor)
		if _slot_choices(sim, {"effect": ZHI}, owner, sim._equip_slots(), true).is_empty() or not sim._present(owner) or not sim._has_skill(owner, ZHI):
			continue
		_frame(sim, owner, int(hit.other), ZHI, "zhiti_restore")
		return true
	return false


static func after_damage(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	var target := int(f.target)
	if not f.get("b43_restore_seen", false):
		f.b43_restore_seen = true
		restore_event(sim, target, actor)
	if (f.get("b43_duo_seen", false) or actor < 0 or actor == target or actor != sim._active or sim._phase != "play"
			or not sim._present(actor) or not sim._present(target) or not sim._has_skill(actor, DUO) or not _loan(sim, actor).is_empty()):
		return false
	f.b43_duo_seen = true
	var skills := _eligible(sim, target)
	if skills.is_empty() or _slot_choices(sim, {"effect": DUO}, actor, DUO_SLOTS, false).is_empty():
		return false
	_frame(sim, actor, target, DUO, "duorui_slot", {"skills": skills})
	return true


static func blocked(sim, target: int, key: String) -> bool:
	for p: Dictionary in sim._players:
		var loan: Dictionary = p.get("b43_duo_loan", {})
		if int(loan.get("target", -1)) == target and loan.get("removed", "") == key:
			return true
	return false


static func borrowed(sim, actor: int, key: String) -> bool:
	return not key.is_empty() and _loan(sim, actor).get("given", "") == key


static func _acquire(sim, actor: int, key: String) -> String:
	if key not in INITIAL_ONLY and not sim._has_skill(actor, key, true):
		return key
	var subset: Array[String] = []
	for candidate: String in Huan.ORDER:
		if not sim._has_skill(actor, candidate, true):
			subset.append(candidate)
	return "" if subset.is_empty() else subset[sim._rng.pick(subset.size())]


static func _expire(sim, by: int, target: int, why: String) -> void:
	var loan := _loan(sim, by)
	if loan.is_empty() or int(loan.target) != target:
		return
	sim._players[by].erase("b43_duo_loan")
	sim._emit("skill_restored", {"actor": by, "target": target, "skill": DUO, "borrowed": loan.given,
		"restored": loan.removed, "reason": why})


static func death(sim, seat: int) -> void:
	for by in sim._seat_count:
		_expire(sim, by, seat, "death")
		if sim._players[by].get("b43_camp", -1) == seat or by == seat:
			sim._players[by].erase("b43_camp")
	if not _loan(sim, seat).is_empty():
		_expire(sim, seat, int(_loan(sim, seat).target), "owner_death")


static func _camp(sim, seat: int) -> int:
	return int(sim._players[seat].get("b43_camp", -1))


static func camp_bonus(sim, actor: int) -> int:
	return int(_camp(sim, actor) >= 0)


static func hand_limit(sim, actor: int, cap: int) -> int:
	var n := cap + camp_bonus(sim, actor)
	if sim._can_recover(actor):
		for owner: int in Ledger.seats(sim, actor, false):
			if _threat(sim, owner, actor):
				n -= 1
	if actor == sim._active and sim._hero_turn.get("b43_poxi_limit", false):
		n -= 1
	return n


static func _camp_mark(sim, src: int, seat: int, amount: int) -> void:
	sim._emit("skill_mark", {"actor": src, "target": seat, "skill": YING, "mark": "营", "amount": amount})


static func turn_open(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	if (not sim._present(actor) or not sim._has_skill(actor, YING) or p.get("b43_camp_open", -1) == sim._turn):
		return
	p.b43_camp_open = sim._turn
	if sim._players.any(func(peer: Dictionary) -> bool: return peer.alive and peer.has("b43_camp")):
		return
	p.b43_camp = actor
	Ledger.skill(sim, actor, YING)
	_camp_mark(sim, actor, actor, 1)


static func end_phase(sim, actor: int) -> bool:
	if (not sim._present(actor) or _camp(sim, actor) != actor or not sim._has_skill(actor, YING)
			or sim._hero_turn.get("b43_camp_offer", false) or Ledger.seats(sim, actor, false).is_empty()):
		return false
	sim._hero_turn.b43_camp_offer = true
	_frame(sim, actor, -1, YING, "gan_camp_peer")
	return true


static func turn_tail(sim, actor: int) -> void:
	for owner in sim._seat_count:
		_expire(sim, owner, actor, "turn_end")
	var owner := _camp(sim, actor)
	if owner < 0 or owner == actor:
		return
	sim._players[actor].erase("b43_camp")
	_camp_mark(sim, owner, actor, 0)
	if not sim._present(owner) or not sim._present(actor) or not sim._has_skill(owner, YING):
		return
	var received: Array = sim._players[actor].hand.duplicate()
	Ledger.skill(sim, owner, YING)
	sim._native_move_begin()
	for id: int in received:
		sim._take(actor, id)
	sim._gain_hand_many(owner, received, YING)
	sim._native_move_end()
	sim._emit("skill_taken", {"actor": owner, "target": actor, "skill": YING, "amount": received.size()})
	CV.after_gain(sim, owner, received.size())


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, PO) and int(sim._hero_turn.used.get(PO, -1)) != _phase(sim):
		for seat: int in Ledger.seats(sim, actor, false):
			if not sim._players[seat].hand.is_empty():
				opts.append(sim._opt(PLAY, -1, seat, PO, PO))


static func start(sim, actor: int, target: int) -> void:
	sim._hero_turn.used[PO] = _phase(sim)
	sim._emit("skill", {"actor": actor, "target": target, "skill": PO})
	_frame(sim, actor, target, PO, "poxi_pick", {"picked": [], "suits": []})


static func _poxi_rows(sim, f: Dictionary) -> Array[Dictionary]:
	var owner := int(f.source)
	var cards: Array[Dictionary] = []
	for seat: int in [owner, int(f.target)]:
		for id: int in sim._players[seat].hand:
			var suit := Wu.suit(sim, seat, id)
			if suit in POXI_SUITS and suit not in f.suits \
					and (seat != owner or sim._native_sp_discard_allowed(owner, id)):
				cards.append({"id": id, "seat": seat, "suit": suit})
	return cards


static func poxi_edit(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	var owner := int(f.get("source", -1))
	var target := int(f.get("target", -1))
	if not sim._native_109_skill_cast_rules() or d.get("kind") != ASK or d.get("stage") != "poxi_pick" \
			or d.get("effect") != PO or f.get("kind") != FRAME or f.get("step") != "poxi_pick" \
			or f.get("effect") != PO or owner != int(d.get("actor", -1)) or target != int(d.get("target", -1)) \
			or owner == target or not sim._present(owner) or not sim._present(target):
		return {}
	var left: int = 4 - f.picked.size()
	if left < 1:
		return {}
	return {"cards": _poxi_rows(sim, f), "selected": f.picked.duplicate(), "min": left, "max": left,
		"target": target, "can_cancel": true}


static func poxi_id(ids: Array[int]) -> String:
	return POXI_BATCH_PREFIX + ",".join(ids)


static func poxi_receipt(sim, f: Dictionary, d: Dictionary, wire: String) -> Dictionary:
	if not wire.begins_with(POXI_BATCH_PREFIX) or wire.length() > 64:
		return {}
	var spec := poxi_edit(sim, f, d)
	if spec.is_empty():
		return {}
	var tokens := wire.trim_prefix(POXI_BATCH_PREFIX).split(",")
	if tokens.size() != int(spec.min):
		return {}
	var eligible := {}
	for row: Dictionary in spec.cards:
		eligible[int(row.id)] = String(row.suit)
	var cards: Array[int] = []
	var suits := {}
	for token: String in tokens:
		if not token.is_valid_int():
			return {}
		var id := int(token)
		var suit: String = eligible.get(id, "")
		if suit.is_empty() or suits.has(suit):
			return {}
		cards.append(id)
		suits[suit] = true
	if wire != poxi_id(cards):
		return {}
	var option: Dictionary = Ledger.op(sim, f, POXI_BATCH, -1, int(spec.target))
	option.id = wire
	option.materials = cards
	return option


static func _poxi_settle(sim, f: Dictionary, actor: int) -> void:
	var target := int(f.target)
	var paid := 0
	sim._frames.pop_back()
	sim._native_move_begin()
	for id: int in f.picked:
		var from := actor if id in sim._players[actor].hand else target
		paid += int(from == actor)
		sim._discard_held(from, id, PO, false, false, actor)
	sim._native_move_end()
	match paid:
		0:
			Wake.max_hp(sim, actor, -1, PO)
		1:
			sim._hero_turn.b43_poxi_limit = true
			sim._advance_phase("play_end")
		3:
			sim._heal(actor, actor, PO)
		4:
			sim._draw(actor, 4)


static func _loan_commit(sim, actor: int, peer: int, key: String) -> void:
	var skill := _acquire(sim, actor, key)
	sim._players[actor].b43_duo_loan = {"target": peer, "removed": key, "given": skill}
	sim._emit("skill_borrowed", {"actor": actor, "target": peer, "skill": DUO, "given": skill, "disabled": key})


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	var opts: Array[Dictionary] = []
	var optional := true
	match String(f.step):
		"duorui_slot":
			opts = _slot_choices(sim, f, actor, DUO_SLOTS, false)
		"duorui_skill":
			if not sim._present(target):
				sim._frames.pop_back()
				return
			var profile: Dictionary = sim._hero_profile(sim._players[target].hero)
			for key: String in f.skills:
				var opt: Dictionary = sim._opt("duo_skill", -1, target, key, DUO)
				opt.label = "选择「%s」" % String(profile.skill_names[profile.skills.find(key)])
				opts.append(opt)
			optional = false
		"zhiti_restore":
			opts = _slot_choices(sim, f, actor, sim._equip_slots(), true)
			optional = false
		"poxi_pick":
			if f.picked.size() == 4:
				opts.append(Ledger.op(sim, f, "commit"))
			elif sim._native_109_skill_cast_rules():
				for row: Dictionary in _poxi_rows(sim, f):
					opts.append(Ledger.op(sim, f, "select", int(row.id), int(row.seat)))
			else:
				for id: int in sim._players[actor].hand + sim._players[target].hand:
					var from := actor if id in sim._players[actor].hand else target
					if Wu.suit(sim, from, id) not in f.suits:
						opts.append(Ledger.op(sim, f, "select", id, from))
		"gan_camp_peer":
			opts = Ledger._peers(sim, f, Ledger.seats(sim, actor, false))
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty() and f.step == "poxi_pick":
		sim._choice.selected_count = f.picked.size()
		sim._choice.materials = sim._players[target].hand.map(func(id: int) -> Dictionary: return Wu.face(sim, target, id))


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var target := int(f.target)
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"duorui_slot":
			f.step = "duorui_skill"
			Ledger.skill(sim, actor, DUO)
			Re._abolish(sim, actor, [String(op.effective)], DUO)
		"duorui_skill":
			sim._frames.pop_back()
			_loan_commit(sim, actor, target, String(op.effective))
		"zhiti_restore":
			sim._frames.pop_back()
			sim._players[actor].get("v5_closed", []).erase(String(op.effective))
			Ledger.skill(sim, actor, ZHI)
			sim._emit("area_restored", {"actor": actor, "skill": ZHI, "slot": op.effective})
		"poxi_pick":
			if op.action == POXI_BATCH:
				f.picked.append_array(op.materials)
				_poxi_settle(sim, f, actor)
			elif op.action == "commit":
				_poxi_settle(sim, f, actor)
			else:
				var id := int(op.card)
				f.picked.append(id)
				f.suits.append(Wu.suit(sim, int(op.target), id))
		"gan_camp_peer":
			var peer := int(op.target)
			sim._frames.pop_back()
			sim._players[actor].erase("b43_camp")
			sim._players[peer].b43_camp = actor
			Ledger.skill(sim, actor, YING)
			_camp_mark(sim, actor, actor, 0)
			_camp_mark(sim, actor, peer, 1)
