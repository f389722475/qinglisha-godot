
extends RefCounted
## Standard Qun proactive skills and the shared private compare protocol.
const State := preload("res://rules/pc_country_qun_state.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "qun_play"
const PLAY := ["qun_chuli", "qun_luanji", "qun_luanwu", "qun_xiongyi", "qun_huoshui", "qun_qingcheng"]
const DECISIONS := ["qun_chuli_targets", "qun_chuli_self", "qun_chuli_pick", "qun_luanji_pay", "qun_luanwu_use",
	"qun_luanwu_spear", "qun_luanwu_aim", "qun_shuangren_peer", "qun_shuangren_first", "qun_shuangren_second", "qun_shuangren_sha",
	"qun_qingcheng_pay", "qun_qingcheng_peer", "qun_qingcheng_slot", "qun_qingcheng_next", "qun_limit_pay"]


static func _new(sim, actor: int, skill: String, stage: String, fields := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": skill, "stage": stage, "picked": []}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	for action: String in PLAY:
		var skill := action.trim_prefix("qun_")
		if not sim._has_skill(actor, skill):
			continue
		var ready := false
		match skill:
			"chuli":
				ready = not sim._qun.turn.get("chuli", false) and not sim._owned_cards(actor).is_empty() and not _chuli_peers(sim, actor, []).is_empty()
			"luanji":
				ready = not sim._qun.turn.get("shuangren_ban", false) and _luanji_cards(sim, actor).size() >= 2
			"luanwu", "xiongyi":
				ready = not sim._players[actor].get("qun_used_" + skill, false)
			"huoshui":
				ready = not sim._practice_skill_known(actor, skill)
			"qingcheng":
				ready = not _black_costs(sim, actor).is_empty() and not _qingcheng_peers(sim, actor, -1).is_empty()
		if ready:
			opts.append(sim._opt(action, -1, -1, skill, skill))


static func allowed_play(sim, actor: int, op: Dictionary) -> bool:
	if not sim._qun.turn.get("shuangren_ban", false) or actor != sim._active:
		return true
	if op.action == "spear":
		return false
	if op.action == "pcgz_bond_peach":
		return true
	if op.action != "use":
		return true
	if op.effective in ["nanman", "wanjian", "wugu", "taoyuan", "gz_yiyi", "tiesuo"]:
		# A group use is normally not a self-only use. The explicit
		# chain target list may be self-only; recast uses a separate action.
		return op.effective == "tiesuo" and op.get("targets", []) == [actor]
	return int(op.target) == actor and not op.has("collateral_victim")


static func start(sim, actor: int, skill: String) -> void:
	match skill:
		"chuli": _new(sim, actor, skill, "chuli_targets", {"targets": []})
		"luanji": _new(sim, actor, skill, "luanji_pay")
		"luanwu":
			sim._players[actor].qun_used_luanwu = true
			sim._practice_trigger(actor, skill)
			_new(sim, actor, skill, "luanwu_scan", {"cursor": 1})
		"xiongyi":
			sim._players[actor].qun_used_xiongyi = true
			sim._practice_trigger(actor, skill)
			_xiongyi(sim, actor)
		"huoshui": sim._practice_trigger(actor, skill)
		"qingcheng": _new(sim, actor, skill, "qingcheng_pay")


static func _xiongyi(sim, actor: int) -> void:
	var count := {}
	for offset: int in sim._seat_count:
		var seat: int = (actor + offset) % sim._seat_count
		if not sim._present(seat):
			continue
		var camp: String = sim._players[seat].role
		if not camp.is_empty():
			count[camp] = int(count.get(camp, 0)) + 1
		if camp == sim._players[actor].role:
			sim._draw(seat, 3)
	var own := int(count.get(sim._players[actor].role, 0))
	if own > 0 and not count.values().any(func(n: int) -> bool: return n < own):
		sim._heal(actor, actor, "xiongyi")


static func _black_costs(sim, actor: int) -> Array[int]:
	var costs: Array[int] = sim._owned_cards(actor)
	return costs.filter(func(id: int) -> bool: return not C.is_red(Wu.suit(sim, actor, id)))


static func _chuli_peers(sim, actor: int, chosen: Array) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for op in State.peer_options(sim, actor, "chuli"):
		var peer := int(op.target)
		var camp: String = sim._players[peer].role
		if peer in chosen:
			opts.append(op)
		elif chosen.size() < 3 and not sim._owned_cards(peer).is_empty() and (camp.is_empty() or not chosen.any(func(n: int) -> bool:
				return sim._players[n].role == camp)):
			opts.append(op)
	return opts


static func _luanji_cards(sim, actor: int) -> Array[int]:
	var hand: Array[int] = sim._players[actor].hand
	return hand.filter(func(id: int) -> bool:
		return not sim._qun.turn.get("luanji_suits", []).has(Wu.suit(sim, actor, id)) and not sim._is_fierce_peach(id))


static func _qingcheng_peers(sim, actor: int, exclude: int) -> Array[Dictionary]:
	return State.peer_options(sim, actor, "qingcheng").filter(func(op: Dictionary) -> bool:
		var seat := int(op.target)
		return seat != exclude and int(sim._players[seat].gz_revealed) == 3)


static func _nearest(sim, actor: int) -> Array[int]:
	var seats: Array[int] = []
	var shortest := 999
	for delta: int in range(1, sim._seat_count):
		var seat: int = (actor + delta) % sim._seat_count
		if not sim._present(seat):
			continue
		var range_to: int = sim._distance(actor, seat)
		if range_to < shortest:
			shortest = range_to
			seats.clear()
		if range_to == shortest:
			seats.append(seat)
	return seats


static func _luanwu_attacks(sim, actor: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	var peers := _nearest(sim, actor)
	if not peers.is_empty() and not Wu.no_sha(sim, actor):
		for material: Dictionary in sim._responses(actor, "sha"):
			for peer in peers:
				var op: Dictionary = sim._sha_option("use_sha", int(material.card), peer, material.skill)
				opts.append(op)
		if sim._equipment(actor, "weapon") == "zhangba" and sim._players[actor].hand.size() >= 2:
			opts.append(sim._opt("qun_spear", -1, -1, "sha", "luanwu"))
	return opts


static func _compare_peers(sim, actor: int) -> Array[Dictionary]:
	return State.peer_options(sim, actor, "shuangren").filter(func(op: Dictionary) -> bool:
		return not sim._players[int(op.target)].hand.is_empty())


static func offer_shuangren(sim, actor: int) -> bool:
	if sim._qun.turn.get("shuangren_checked", false):
		return false
	sim._qun.turn.shuangren_checked = true
	if not sim._players[actor].hand.is_empty() and sim._has_skill(actor, "shuangren") and not _compare_peers(sim, actor).is_empty():
		_new(sim, actor, "shuangren", "shuangren_peer")
		return true
	return false


static func project(sim, view: Dictionary, viewer: int) -> void:
	if sim._frames.is_empty():
		return
	var f: Dictionary = sim._frames.back()
	if f.kind == FRAME and (f.stage == "shuangren_second" or f.stage == "shuangren_first" and int(f.source) == viewer):
		view.pindian = {"actor": f.source, "target": f.target, "locked": f.stage == "shuangren_second", "skill": "shuangren"}


static func _offer(sim, f: Dictionary, seat: int, opts: Array[Dictionary], optional: bool) -> void:
	if optional:
		opts.append(sim._opt("pass"))
	sim._open("qun_" + f.stage, seat, opts, f)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	var skill := String(f.effect)
	var opts: Array[Dictionary] = []
	match String(f.stage):
		"chuli_targets":
			opts = _chuli_peers(sim, actor, f.targets)
			if not f.targets.is_empty():
				opts.append(sim._opt("qun_commit", -1, -1, skill, skill))
			_offer(sim, f, actor, opts, true)
			sim._choice.selected_targets = f.targets.duplicate()
		"chuli_self":
			for id: int in sim._owned_cards(actor):
				opts.append(sim._opt("discard", id, actor, skill, skill))
			_offer(sim, f, actor, opts, true)
		"chuli_advance":
			while not f.pending.is_empty():
				peer = int(f.pending.pop_front())
				if sim._present(peer) and not sim._owned_cards(peer).is_empty():
					f.target = peer
					f.stage = "chuli_pick"
					return
			sim._frames.pop_back()
			for job: Dictionary in f.replaced:
				if bool(job.spade) and sim._present(int(job.seat)):
					sim._draw(int(job.seat), 1)
		"chuli_pick":
			_offer(sim, f, actor, State.zone_options(sim, peer, skill), false)
		"luanji_pay":
			State.open_cards(sim, "qun_luanji_pay", f, actor, _luanji_cards(sim, actor), 2, 2, true)
		"luanwu_scan":
			while int(f.cursor) < sim._seat_count:
				peer = (actor + int(f.cursor)) % sim._seat_count
				f.cursor += 1
				if sim._present(peer):
					f.target = peer
					f.stage = "luanwu_use"
					return
			sim._frames.pop_back()
		"luanwu_use":
			opts = _luanwu_attacks(sim, peer)
			if opts.is_empty():
				f.stage = "luanwu_scan"
				CV.lose_hp(sim, peer, 1, skill)
			else:
				opts.append(sim._opt("qun_lose_hp", -1, peer, skill, skill))
				_offer(sim, f, peer, opts, false)
		"luanwu_spear":
			State.open_cards(sim, "qun_luanwu_spear", f, peer, sim._players[peer].hand, 2, 2, true)
		"luanwu_aim":
			for target in _nearest(sim, peer):
				opts.append(sim._opt("qun_target", -1, target, "sha", "luanwu"))
			_offer(sim, f, peer, opts, true)
		"shuangren_peer":
			_offer(sim, f, actor, _compare_peers(sim, actor), true)
		"shuangren_first", "shuangren_second":
			var first: bool = f.stage == "shuangren_first"
			var seat := actor if first else peer
			for id: int in sim._players[seat].hand:
				opts.append(sim._opt("wei_pindian_lock", id, -1, skill, skill))
			_offer(sim, f, seat, opts, first)
		"shuangren_sha":
			for op: Dictionary in State.peer_options(sim, actor, skill):
				if int(op.target) == peer or State.can_match(sim, int(op.target), peer) and not String(sim._players[int(op.target)].role).is_empty():
					opts.append(op)
			if opts.is_empty():
				sim._frames.pop_back()
			else:
				_offer(sim, f, actor, opts, false)
		"qingcheng_pay":
			for id: int in _black_costs(sim, actor):
				opts.append(sim._opt("discard", id, -1, skill, skill))
			_offer(sim, f, actor, opts, true)
		"qingcheng_peer", "qingcheng_next":
			opts = _qingcheng_peers(sim, actor, int(f.get("excluded", -1)))
			if opts.is_empty():
				sim._frames.pop_back()
			else:
				_offer(sim, f, actor, opts, true)
		"qingcheng_slot":
			_offer(sim, f, actor, _slots(sim, peer, skill), false)
		"limit_pay":
			State.open_cards(sim, "qun_limit_pay", f, actor, sim._players[actor].hand, int(f.amount), int(f.amount), false)
			if int(sim._players[actor].pcgz_marks.gz_fish) > 0:
				sim._choice.options.append(sim._opt("pcgz_fish_keep", -1, actor, "gz_fish", "gz_fish"))


static func _slots(sim, _peer: int, skill: String) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for slot: int in 2:
		opts.append(sim._opt("qun_" + ("main" if slot == 0 else "vice"), -1, -1, skill, skill))
	return opts


static func _cast_luanji(sim, actor: int, cards: Array) -> void:
	var faces: Array[Dictionary] = []
	var suits: Array = sim._qun.turn.get("luanji_suits", [])
	for id: int in cards:
		var face := Wu.face(sim, actor, id)
		if face.suit not in suits:
			suits.append(face.suit)
		faces.append(face)
		sim._take(actor, id, true)
		sim._ordering.append(id)
	sim._qun.turn.luanji_suits = suits
	sim._practice_trigger(actor, "luanji")
	var targets: Array[int] = []
	for delta: int in range(1, sim._seat_count):
		var peer: int = (actor + delta) % sim._seat_count
		if sim._present(peer):
			targets.append(peer)
	sim._new_frame("card", {"source": actor, "target": -1, "effect": "wanjian", "targets": targets, "target_index": 0,
		"material": int(cards[0]), "materials": cards.duplicate(), "pcgz_virtual": true, "qun_luanji": true})
	sim._emit("use", {"actor": actor, "target": -1, "card": "wanjian", "materials": faces, "targets": targets, "virtual": true, "skill_form": "luanji"})


static func _compare(sim, actor: int, f: Dictionary, second: int) -> void:
	var peer := int(f.target)
	var first := int(f.pledge)
	sim._take(actor, first, true)
	sim._take(peer, second, true)
	sim._discard.append(first)
	sim._discard.append(second)
	var won: bool = int(sim._cards[first].rank) > int(sim._cards[second].rank)
	var winner := actor if won else (peer if int(sim._cards[first].rank) < int(sim._cards[second].rank) else -1)
	sim._emit("qun_pindian", {"actor": actor, "target": peer, "skill": "shuangren", "cards": [sim._public_card(first), sim._public_card(second)],
		"winner": winner})
	if won:
		f.stage = "shuangren_sha"
	else:
		sim._qun.turn.shuangren_ban = true
		sim._frames.pop_back()


static func offer_limit(sim, actor: int, amount: int) -> bool:
	if amount < 2 or not sim._has_skill(actor, "lirang"):
		return false
	_new(sim, actor, "lirang", "limit_pay", {"amount": amount})
	return true


static func apply(sim, kind: String, seat: int, op: Dictionary, f: Dictionary) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	var id := int(op.card)
	var target := int(op.target)
	var action := String(op.action)
	if action == "pass":
		if kind in ["qun_luanwu_spear", "qun_luanwu_aim"]:
			f.stage = "luanwu_use"
			f.picked = []
		else:
			sim._frames.pop_back()
		return
	match kind:
		"qun_chuli_targets":
			if action == "qun_commit":
				f.stage = "chuli_self"
			else:
				State.toggle(f.targets, target)
		"qun_chuli_self":
			sim._qun.turn.chuli = true
			sim._practice_trigger(actor, "chuli")
			f.pending = f.targets.duplicate()
			var spade: bool = Wu.suit(sim, actor, id) == "spade"
			sim._discard_held(actor, id, "chuli")
			f.replaced = [{"seat": actor, "spade": spade}]
			f.stage = "chuli_advance"
		"qun_chuli_pick":
			var discarded := State.discard_pick(sim, peer, op, "chuli", actor)
			f.replaced.append({"seat": peer, "spade": Wu.suit(sim, peer, discarded) == "spade"})
			f.stage = "chuli_advance"
		"qun_luanji_pay", "qun_luanwu_spear", "qun_limit_pay":
			if action == "pcgz_fish_keep":
				sim._frames.pop_back()
				sim._practice_spend_fish_limit(actor)
			elif action == "select":
				State.toggle(f.picked, id)
			elif kind == "qun_luanwu_spear":
				f.stage = "luanwu_aim"
			else:
				sim._frames.pop_back()
				if kind == "qun_luanji_pay":
					_cast_luanji(sim, actor, f.picked)
				else:
					for card: int in f.picked:
						sim._discard_held(actor, card, "limit")
		"qun_luanwu_use":
			if action == "qun_spear":
				f.stage = "luanwu_spear"
			else:
				f.stage = "luanwu_scan"
				if action == "qun_lose_hp":
					CV.lose_hp(sim, seat, 1, "luanwu")
				else:
					sim._play_card(seat, target, id, "sha", op.skill, -1, false)
		"qun_luanwu_aim":
			f.stage = "luanwu_scan"
			sim._qun_sha(seat, target, f.picked, "zhangba")
			f.picked = []
		"qun_shuangren_peer":
			f.target = target
			f.stage = "shuangren_first"
		"qun_shuangren_first":
			sim._practice_trigger(actor, "shuangren")
			f.pledge = id
			f.stage = "shuangren_second"
		"qun_shuangren_second":
			_compare(sim, actor, f, id)
		"qun_shuangren_sha":
			sim._frames.pop_back()
			if not Wu.no_sha(sim, actor):
				sim._qun_sha(actor, target, [], "shuangren")
		"qun_qingcheng_pay":
			f.cost = id
			f.stage = "qingcheng_peer"
		"qun_qingcheng_peer":
			sim._practice_trigger(actor, "qingcheng")
			f.again = String(C.definition(sim._cards[int(f.cost)].type).get("kind", "")) in sim._equip_slots()
			sim._discard_held(actor, int(f.cost), "qingcheng")
			f.target = target
			f.excluded = target
			f.stage = "qingcheng_slot"
		"qun_qingcheng_next":
			f.target = target
			f.stage = "qingcheng_slot"
			f.again = false
		"qun_qingcheng_slot":
			var bit := 1 if action == "qun_main" else 2
			var p: Dictionary = sim._players[peer]
			p.gz_revealed = int(p.gz_revealed) & ~bit
			sim._emit("qun_hide", {"actor": actor, "target": peer, "mask": p.gz_revealed, "skill": "qingcheng"})
			if f.again:
				f.stage = "qingcheng_next"
			else:
				sim._frames.pop_back()
