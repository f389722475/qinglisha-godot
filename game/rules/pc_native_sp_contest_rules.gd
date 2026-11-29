extends RefCounted
## PC 4.6.1.0: compare requests, paper exchanges and their forced cards.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")

const FRAME := "pc_native_sp_contest"
const ASK := "pc_native_sp_contest_choice"
const PLAY := "pc_native_sp_contest_play"
const TIAN := "sp_tianming"
const MI := "sp_mizhao"
const GU := "sp_gushe"
const CI := "sp_jici"
const QIAN := "sp_qianya"
const SHUO := "sp_shuomeng"
const KAN := "sp_kannan"
const CHENG := "sp_chengzhao"


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _open(sim, owner: int, skill: String, step_name: String, fields := {}) -> void:
	var f := {"source": owner, "owner": owner, "target": -1, "effect": skill, "step": step_name}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _named(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).name)


static func _op(sim, f: Dictionary, action: String, label: String, id := -1, seat := -1) -> Dictionary:
	var row := Ledger.op(sim, f, action, id, seat)
	row.label = label
	return row


static func _face(sim, id: int) -> String:
	var card: Dictionary = sim._public_card(id)
	return "%s%s %s" % [C.SUITS.get(card.suit, ""), C.RANKS[int(card.rank)], C.card_name(card.type, card.get("nature", ""))]


static func _pick(sim, f: Dictionary, action: String, id: int, picked := false) -> Dictionary:
	var row := _op(sim, f, action, ("取消 " if picked else "选择 ") + _face(sim, id), id)
	row.selected = picked
	row.direct_material = true
	return row


static func _ask(sim, f: Dictionary, seat: int, opts: Array[Dictionary], optional: bool, title: String) -> void:
	Ledger.ask(sim, f, seat, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = title


static func _state(sim, key: String) -> Dictionary:
	var row: Dictionary = sim._hero_turn.used.get(key, {})
	if int(row.get("epoch", -1)) == _epoch(sim):
		return row
	return {"epoch": _epoch(sim), "count": 0, "bonus": 0, "peers": [], "won": false}


static func _peers(sim, owner: int, except := -1) -> Array[int]:
	return Ledger.seats(sim, owner, false).filter(func(peer: int) -> bool:
		return peer != except and not sim._players[peer].hand.is_empty() and not sim._has_skill(peer, "qianjie"))


static func _compare_peers(sim, owner: int) -> Array[int]:
	return [] if sim._players[owner].hand.is_empty() else _peers(sim, owner)


static func _mi_receivers(sim, owner: int) -> Array[int]:
	if sim._players[owner].hand.is_empty():
		return []
	return Ledger.seats(sim, owner, false).filter(func(peer: int) -> bool: return not _peers(sim, peer, owner).is_empty())


static func append_play(sim, actor: int, result: Array[Dictionary]) -> void:
	if sim._players[actor].hand.is_empty():
		return
	if sim._has_skill(actor, MI) and int(_state(sim, MI).count) == 0 and not _mi_receivers(sim, actor).is_empty():
		var start: Dictionary = sim._opt(PLAY, -1, -1, MI, MI)
		start.label = "密诏 · 交出手牌，令两人拼点"
		result.append(start)
	if sim._has_skill(actor, GU):
		var n := _state(sim, GU)
		if int(n.count) < 1 + int(n.bonus) and not _compare_peers(sim, actor).is_empty():
			var start: Dictionary = sim._opt(PLAY, -1, -1, GU, GU)
			start.label = "鼓舌 · 至多与三名角色同时拼点"
			result.append(start)
	if sim._has_skill(actor, KAN):
		var n := _state(sim, KAN)
		if not n.won and int(n.count) < int(sim._players[actor].hp):
			for peer: int in _compare_peers(sim, actor):
				if peer not in n.peers:
					result.append(sim._opt(PLAY, -1, peer, KAN, KAN))


static func begin_play(sim, actor: int, op: Dictionary) -> void:
	match String(op.skill):
		MI: _open(sim, actor, MI, "mi_receiver")
		GU: _open(sim, actor, GU, "gu_peers", {"picked": []})
		KAN:
			var n := _state(sim, KAN)
			n.count = int(n.count) + 1
			n.peers.append(int(op.target))
			sim._hero_turn.used[KAN] = n
			Ledger.skill(sim, actor, KAN)
			sim._native_sp_compare_start(actor, actor, int(op.target), KAN)


static func wants_play_end(sim, actor: int) -> bool:
	return sim._present(actor) and sim._has_skill(actor, SHUO) and not _compare_peers(sim, actor).is_empty()


static func play_end(sim, actor: int) -> bool:
	if sim._hero_turn.get("b53_shuo", -1) == _epoch(sim) or not wants_play_end(sim, actor):
		return false
	sim._hero_turn.b53_shuo = _epoch(sim)
	_open(sim, actor, SHUO, "compare_target")
	return true


static func gain_hand(sim, actor: int, count: int) -> void:
	if count <= 0 or sim._phase in ["setup", "opening_hand", "hero_setup", "finished"]:
		return
	var p: Dictionary = sim._players[actor]
	p.b53_got_hand = (int(p.get("b53_got_hand", 0)) if int(p.get("b53_got_turn", -1)) == sim._turn else 0) + count
	p.b53_got_turn = sim._turn


static func offer_end(sim, actor: int) -> bool:
	var cursor := int(sim._hero_turn.get("b53_cheng_cursor", 0))
	while cursor < sim._seat_count:
		var seat: int = sim._seat_offset(actor, cursor)
		cursor += 1
		sim._hero_turn.b53_cheng_cursor = cursor
		var p: Dictionary = sim._players[seat]
		if (sim._present(seat) and sim._has_skill(seat, CHENG) and int(p.get("b53_got_turn", -1)) == sim._turn
				and int(p.get("b53_got_hand", 0)) >= 2 and not _compare_peers(sim, seat).is_empty()):
			_open(sim, seat, CHENG, "compare_target")
			return true
	return false


static func take_sha_bonus(sim, actor: int) -> int:
	var p: Dictionary = sim._players[actor]
	var amount := int(p.get("b53_kannan_sha", 0))
	if amount > 0:
		p.erase("b53_kannan_sha")
	return amount


static func _forced_sha(sim, actor: int, target: int, skill: String, ignore_armor: bool) -> void:
	if (not sim._present(actor) or not sim._present(target) or not sim._native_target_allowed(actor, target, "sha")
			or sim._native_blocked_target(target, "sha") or sim._native_sha_forbidden(actor)):
		return
	sim._native_sp_contest_sha(actor, target, skill, ignore_armor)


static func compare_resolved(sim, f: Dictionary, winner: int) -> void:
	var source := int(f.source)
	var target := int(f.target)
	var owner := int(f.b53_invoker)
	match String(f.effect):
		MI:
			if winner >= 0:
				_forced_sha(sim, winner, target if winner == source else source, MI, false)
		SHUO:
			if winner == source and sim._present(source) and sim._native_target_allowed(source, source, "wuzhong"):
				sim._native_virtual_trick(source, "wuzhong", [source], [], SHUO, -1, 0, owner)
			elif winner != source and sim._present(target) and sim._present(source) and sim._native_target_allowed(target, source, "guohe") and not sim._zone_choices(source, true, target).is_empty():
				sim._native_virtual_trick(target, "guohe", [source], [], SHUO, -1, 0, owner)
		KAN:
			if winner >= 0 and sim._present(winner):
				var p: Dictionary = sim._players[winner]
				p.b53_kannan_sha = int(p.get("b53_kannan_sha", 0)) + 1
			if winner == source:
				var n := _state(sim, KAN)
				n.won = true
				sim._hero_turn.used[KAN] = n
		CHENG:
			if winner == source:
				_forced_sha(sim, source, target, CHENG, true)


static func sha_target(sim, f: Dictionary, target: int) -> bool:
	if not sim._present(target) or not sim._has_skill(target, TIAN):
		return false
	var index := int(f.get("declare_index", 0))
	var seen: Array = f.get("b53_tian_seen", [])
	if seen.has(index):
		return false
	seen.append(index)
	f.b53_tian_seen = seen
	_open(sim, target, TIAN, "tian_offer", {"first": true, "picked": []})
	return true


static func before_trick(sim, f: Dictionary) -> bool:
	if f.get("delay_resolution", false) or C.definition(f.effect).get("kind", "") not in ["trick", "delayed"]:
		return false
	# Hook before next_target advances; declared order and every original
	# target occurrence are retained by the parent frame.
	var peer := -1
	var index := -1
	if f.step == "start" and not f.has("targets"):
		peer = int(f.target)
		index = 0
	elif f.step == "next_target" and int(f.target_index) < f.targets.size():
		index = int(f.target_index)
		peer = int(f.targets[index])
	if peer < 0 or not sim._present(peer) or not sim._has_skill(peer, QIAN) or sim._players[peer].hand.is_empty() or Ledger.seats(sim, peer, false).is_empty():
		return false
	var seen: Array = f.get("b53_qian_seen", [])
	if seen.has(index):
		return false
	seen.append(index)
	f.b53_qian_seen = seen
	_open(sim, peer, QIAN, "qian_pick", {"picked": []})
	return true


static func _give_hand(sim, owner: int, receiver: int, ids: Array, key: String) -> void:
	sim._native_move_begin()
	for id: int in ids:
		sim._take(owner, id)
	sim._gain_hand_many(receiver, ids, key)
	sim._native_move_end()
	sim._emit("skill_given", {"actor": owner, "target": receiver, "skill": key, "amount": ids.size()})


static func _tian_done(sim, f: Dictionary, actor: int) -> void:
	sim._native_move_begin()
	for id: int in f.picked:
		sim._discard_held(actor, id, TIAN)
	sim._native_move_end()
	if sim._present(actor):
		sim._draw(actor, 2)
	if f.first:
		var tied := false
		var maximum := -2
		var high := -1
		for seat: int in Ledger.seats(sim, actor):
			var hp := int(sim._players[seat].hp)
			if hp > maximum:
				tied = false
				maximum = hp
				high = seat
			elif hp == maximum:
				tied = true
		if not tied and high >= 0 and high != actor:
			f.first = false
			f.picked = []
			f.source = high
			f.step = "tian_offer"
			return
	sim._frames.pop_back()


static func _gu_reveal(sim, f: Dictionary) -> void:
	var deck := [int(f.source)]
	deck.append_array(f.peers)
	if sim._native_batch05() and sim.Wang11.bets(sim,f,deck,f.locked.values()):return
	sim._native_move_begin()
	var faces: Array[Dictionary] = []
	for seat: int in deck:
		var id := int(f.locked[seat])
		sim._take(seat, id, true)
		sim._ordering.append(id)
		faces.append(sim._public_card(id))
	sim._native_move_end()
	if sim._native_batch05():sim.Wang11.pay(sim,f)
	sim._emit("compare_reveal", {"actor": f.source, "skill": GU, "players": deck, "cards": faces})
	f.step = "gu_jici"
	f.cursor = 0
	f.bonus = 0
	f.penalties = []


static func _gu_penalties(sim, f: Dictionary) -> void:
	# One comparison result is paid before computing the next pair's
	# loser queue. All ranks/cards were already committed before this.
	while f.penalties.is_empty() and int(f.cursor) < f.peers.size():
		var other := int(f.peers[int(f.cursor)])
		f.cursor += 1
		var owner := int(f.source)
		var winner: int = sim._native_sp_compare_public(owner, other, int(f.locked[owner]), int(f.locked[other]), GU, int(f.bonus))
		if f.has("b11_predictions") and winner>=0:
			if not f.has("b11_winners"):f.b11_winners=[]
			if winner not in f.b11_winners:f.b11_winners.append(winner)
		if winner != owner and sim._present(owner):
			var p: Dictionary = sim._players[owner]
			p.b53_gushe = int(p.get("b53_gushe", 0)) + 1
			sim._emit("skill_mark", {"actor": owner, "skill": GU, "mark": "饶舌", "amount": p.b53_gushe})
			if int(p.b53_gushe) >= 7:
				sim._kill(-1, owner, GU)
				if sim.finished():
					return
			else:
				f.penalties.append(owner)
		if winner != other and sim._present(other):
			f.penalties.append(other)
	if f.penalties.is_empty():
		if sim._native_batch05():sim.Wang11.won(sim,f,f.get("b11_winners",[]));sim.Dong11.movement(sim,true)
		for id: int in f.locked.values():
			sim._discard_ordered(id, false)
		if sim._native_batch05():sim.Dong11.movement(sim,false)
		sim._frames.pop_back()


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	if f.step=="b11_gu_locked":_gu_reveal(sim,f);return
	# Revealed group comparisons stay in the ordering zone until paid,
	# including the exceptional case where the seventh 舌 kills the owner.
	if not sim._present(owner) and f.step != "gu_penalty":
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"tian_offer":
			opts.append(_op(sim, f, "sp_cmp_tian", "换两张牌" if Ledger.he(sim, owner).size() >= 2 else "直接摸两张牌"))
			_ask(sim, f, owner, opts, true, "天命：弃置两张牌再摸两张；不到两张时直接摸")
		"tian_discard":
			for id: int in Ledger.he(sim, owner):
				if f.picked.size() < 2 or id in f.picked:
					opts.append(_pick(sim, f, "sp_cmp_pick", id, id in f.picked))
			if f.picked.size() == 2:
				opts.append(_op(sim, f, "sp_cmp_commit", "弃置这两张牌"))
			_ask(sim, f, owner, opts, false, "天命：选择两张要弃置的牌")
		"mi_receiver":
			for peer: int in _mi_receivers(sim, owner):
				opts.append(_op(sim, f, "sp_cmp_mi_recv", _named(sim, peer), -1, peer))
			_ask(sim, f, owner, opts, true, "密诏：先选获得你全部手牌的角色")
		"mi_rival":
			for peer: int in _peers(sim, int(f.receiver), owner):
				opts.append(_op(sim, f, "sp_cmp_mi_rival", _named(sim, peer), -1, peer))
			_ask(sim, f, owner, opts, false, "密诏：选择与其拼点的另一名角色")
		"compare_target":
			for peer: int in _compare_peers(sim, owner):
				opts.append(_op(sim, f, "sp_cmp_target", _named(sim, peer), -1, peer))
			_ask(sim, f, owner, opts, true, "说盟：可与一名角色拼点" if f.effect == SHUO else "承诏：可拼点，胜者用无视防具的杀")
		"qian_pick":
			for id: int in sim._players[owner].hand:
				opts.append(_pick(sim, f, "sp_cmp_pick", id, id in f.picked))
			if not f.picked.is_empty():
				opts.append(_op(sim, f, "sp_cmp_commit", "确认 %d 张手牌" % f.picked.size()))
			_ask(sim, f, owner, opts, true, "谦雅：选任意张手牌")
		"qian_gift":
			for peer: int in Ledger.seats(sim, owner, false):
				opts.append(_op(sim, f, "sp_cmp_qian_give", _named(sim, peer), -1, peer))
			_ask(sim, f, owner, opts, true, "谦雅：将所选牌交给一名其他角色")
		"gu_peers":
			for peer: int in _compare_peers(sim, owner):
				var selected: bool = peer in f.picked
				if f.picked.size() < 3 or selected:
					var row := _op(sim, f, "sp_cmp_gu_pick", ("取消 " if selected else "选择 ") + _named(sim, peer), -1, peer)
					row.selected = selected
					opts.append(row)
			if not f.picked.is_empty():
				opts.append(_op(sim, f, "sp_cmp_commit", "与 %d 名角色拼点" % f.picked.size()))
			_ask(sim, f, owner, opts, true, "鼓舌：选择1至3名角色")
		"gu_lock":
			var seat := owner if int(f.cursor) == 0 else int(f.peers[int(f.cursor) - 1])
			for id: int in sim._players[seat].hand:
				opts.append(_pick(sim, f, "sp_cmp_gu_lock", id))
			_ask(sim, f, seat, opts, false, "鼓舌：秘密选一张手牌；全部选毕后一起亮牌")
		"gu_jici":
			var tongue := int(sim._players[owner].get("b53_gushe", 0))
			var rank := int(sim._public_card(int(f.locked[owner])).rank)
			if rank <= tongue and sim._has_skill(owner, CI):
				if rank < tongue:
					opts.append(_op(sim, f, "sp_cmp_ci_rank", "令拼点牌点数+%d" % tongue))
				else:
					opts.append(_op(sim, f, "sp_cmp_ci_extra", "本回合鼓舌次数上限+1"))
				_ask(sim, f, owner, opts, true, "激词：你的牌点数 %d，「饶舌」%d" % [rank, tongue])
			else:
				f.step = "gu_penalty"
		"gu_penalty":
			_gu_penalties(sim, f)
			if f.penalties.is_empty() or sim.finished():
				return
			var seat := int(f.penalties[0])
			for id: int in Ledger.he(sim, seat):
				opts.append(_pick(sim, f, "sp_cmp_gu_discard", id))
			if sim._present(owner):
				opts.append(_op(sim, f, "sp_cmp_gu_draw", "令%s摸一张牌" % _named(sim, owner), -1, owner))
			if opts.is_empty():
				f.penalties.pop_front()
			else:
				_ask(sim, f, seat, opts, false, "鼓舌：未赢者弃置一张牌，或令发起人摸一张")


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var id := int(op.card)
	var target := int(op.target)
	match String(op.action):
		"pass":
			if f.step == "gu_jici":
				f.step = "gu_penalty"
			else:
				sim._frames.pop_back()
		"sp_cmp_pick", "sp_cmp_gu_pick":
			var pick := id if op.action == "sp_cmp_pick" else target
			if pick in f.picked:
				f.picked.erase(pick)
			else:
				f.picked.append(pick)
		"sp_cmp_tian":
			if f.first:
				Ledger.skill(sim, actor, TIAN)
			if Ledger.he(sim, actor).size() < 2:
				_tian_done(sim, f, actor)
			else:
				f.step = "tian_discard"
		"sp_cmp_commit":
			match String(f.step):
				"tian_discard": _tian_done(sim, f, actor)
				"qian_pick": f.step = "qian_gift"
				"gu_peers":
					var n := _state(sim, GU)
					n.count = int(n.count) + 1
					sim._hero_turn.used[GU] = n
					f.peers = Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool: return peer in f.picked)
					f.locked = {}
					f.cursor = 0
					f.step = "gu_lock"
					Ledger.skill(sim, actor, GU)
		"sp_cmp_mi_recv":
			var n := _state(sim, MI)
			n.count = 1
			sim._hero_turn.used[MI] = n
			Ledger.skill(sim, actor, MI)
			f.receiver = target
			_give_hand(sim, actor, target, sim._players[actor].hand.duplicate(), MI)
			f.step = "mi_rival"
		"sp_cmp_mi_rival":
			sim._frames.pop_back()
			sim._native_sp_compare_start(actor, int(f.receiver), target, MI)
		"sp_cmp_target":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, f.effect)
			sim._native_sp_compare_start(actor, actor, target, f.effect)
		"sp_cmp_qian_give":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, QIAN)
			_give_hand(sim, actor, target, f.picked, QIAN)
		"sp_cmp_gu_lock":
			f.locked[actor] = id
			f.cursor += 1
			if int(f.cursor) > f.peers.size():
				if sim._native_batch05():f.step="b11_gu_locked"
				_gu_reveal(sim, f)
		"sp_cmp_ci_rank", "sp_cmp_ci_extra":
			Ledger.skill(sim, actor, CI)
			if op.action == "sp_cmp_ci_rank":
				f.bonus = int(sim._players[actor].get("b53_gushe", 0))
			else:
				var n := _state(sim, GU)
				n.bonus = int(n.bonus) + 1
				sim._hero_turn.used[GU] = n
			f.step = "gu_penalty"
		"sp_cmp_gu_discard", "sp_cmp_gu_draw":
			f.penalties.pop_front()
			if op.action == "sp_cmp_gu_discard":
				sim._discard_held(actor, id, GU)
			elif sim._present(int(f.source)):
				sim._draw(int(f.source), 1)
