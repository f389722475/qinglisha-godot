extends RefCounted
## Retail identity 1196 / 1236–1237. 1199 uses the shared 界小乔 implementation.
const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_mougong_tianxiang_qingjian"
const ASK := "pc_native_mougong_tianxiang_qingjian_choice"
const PLAY := "pc_native_mougong_tianxiang_qingjian_play"
const TIAN := "mou_tianxiang"
const GANG := "mou_ganglie"
const QING := "mou_qingjian"
const PILE := "mou_qingjian"


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _frame(sim, actor: int, key: String, stage: String, extra := {}) -> void:
	var row := {"source": actor, "target": -1, "effect": key, "step": stage}
	row.merge(extra, true)
	sim._new_frame(FRAME, row)


static func _tian_seats(sim, actor: int, marked: bool) -> Array[int]:
	return Ledger.seats(sim, actor, marked).filter(func(seat: int) -> bool:
		return sim._players[seat].has("b29_tian_suit") == marked)


static func _red_hand(sim, actor: int) -> Array[int]:
	var hand: Array[int] = sim._players[actor].hand
	return hand.filter(func(id: int) -> bool: return C.is_red(Wu.suit(sim, actor, id)))


static func _clear_mark(sim, seat: int) -> void:
	sim._players[seat].erase("b29_tian_suit")
	sim._emit("skill_mark", {"actor": seat, "skill": TIAN, "mark": "天香", "amount": 0})


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, TIAN) or sim._hero_turn.used.has("b29_tian_prepare"):
		return false
	sim._hero_turn.used.b29_tian_prepare = true
	var marked := _tian_seats(sim, actor, true)
	if marked.is_empty():
		return false
	Ledger.skill(sim, actor, TIAN)
	for seat: int in marked:
		_clear_mark(sim, seat)
	sim._draw(actor, marked.size())
	return true


static func damage_window(sim, f: Dictionary, amount: int) -> bool:
	var owner := int(f.target)
	if amount <= 0 or f.get("b29_tian_asked", false) or not sim._present(owner) or not sim._has_skill(owner, TIAN):
		return false
	var candidates := _tian_seats(sim, owner, true)
	if candidates.is_empty():
		return false
	f.b29_tian_asked = true
	f.b29_damage_amount = amount
	f.step = "b29_tian_resume"
	_frame(sim, owner, TIAN, "tian_mark", {"damage": f, "peers": candidates})
	return true


static func _gang_peers(sim, actor: int) -> Array[int]:
	var p: Dictionary = sim._players[actor]
	var enemies: Array = p.get("b29_gang_attackers", [])
	var spent: Array = p.get("b29_gang_used", [])
	return Ledger.seats(sim, actor).filter(func(peer: int) -> bool: return enemies.has(peer) and not spent.has(peer))


static func observe_damage(sim, event: Dictionary) -> void:
	var source := int(event.actor)
	var target := int(event.target)
	if source < 0 or not sim._has_skill(target, GANG, true):
		return
	var p: Dictionary = sim._players[target]
	var ids: Array = p.get("b29_gang_attackers", [])
	if not ids.has(source):
		ids.append(source)
		p.b29_gang_attackers = ids


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, TIAN):
		var p: Dictionary = sim._players[actor]
		var count := int(p.get("b29_tian_uses", 0)) if int(p.get("b29_tian_phase", -1)) == _phase(sim) else 0
		if count < 3 and not _tian_seats(sim, actor, false).is_empty() and not _red_hand(sim, actor).is_empty():
			opts.append(sim._opt(PLAY, -1, -1, TIAN, TIAN))
	if sim._has_skill(actor, GANG) and int(sim._hero_turn.used.get(GANG, -1)) != _phase(sim) and not _gang_peers(sim, actor).is_empty():
		opts.append(sim._opt(PLAY, -1, -1, GANG, GANG))


static func start_play(sim, actor: int, key: String) -> void:
	if key == TIAN:
		_frame(sim, actor, key, "tian_peer")
	else:
		_frame(sim, actor, key, "gang_peer", {"peers": []})


static func collect(sim, id: int) -> void:
	if sim._active < 0 or not sim._discard.has(id):
		return
	for seat: int in Ledger.seats(sim, sim._active):
		if not sim._has_skill(seat, QING):
			continue
		var pile := Ledger.pile(sim, seat, PILE)
		if pile.size() >= maxi(1, int(sim._players[seat].hp) - 1):
			continue
		sim._discard.erase(id)
		pile.append(id)
		Ledger._assign(sim, seat, PILE, pile)
		sim._settle_shown_material(id, &"gain", seat)
		sim._emit("skill_pile", {"actor": seat, "skill": QING, "pile": PILE, "shown": sim._public_card(id), "amount": 1})
		return


static func wants_play_end(sim, actor: int) -> bool:
	return sim._present(actor) and sim._has_skill(actor, QING) and not Ledger.pile(sim, actor, PILE).is_empty()


static func at_play_end(sim, actor: int) -> bool:
	if not wants_play_end(sim, actor) or int(sim._hero_turn.used.get("b29_qing_end", -1)) == _phase(sim):
		return false
	sim._hero_turn.used.b29_qing_end = _phase(sim)
	Ledger.skill(sim, actor, QING)
	_frame(sim, actor, QING, "qing_assign", {"allocations": {}, "picked": []})
	return true


static func project(sim, actor: int, state: Dictionary) -> void:
	if sim._players[actor].has("b29_tian_suit"):
		state.tianxiang_suit = sim._players[actor].b29_tian_suit
	if sim._has_skill(actor, GANG, true):
		state.ganglie_targets = _gang_peers(sim, actor)


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	if not sim._present(owner):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	var optional := true
	var actor := owner
	match String(f.step):
		"tian_peer":
			opts = Ledger._peers(sim, f, _tian_seats(sim, owner, false))
		"tian_pay":
			opts = Ledger._select(sim, f, _red_hand(sim, owner))
		"tian_mark":
			for peer: int in f.peers:
				if sim._present(peer) and sim._players[peer].has("b29_tian_suit"):
					var op: Dictionary = Ledger.op(sim, f, "choose_peer", -1, peer)
					op.marker = sim._players[peer].b29_tian_suit
					opts.append(op)
		"tian_repay":
			actor = int(f.target)
			if sim._present(actor):
				opts = Ledger._select(sim, f, Ledger.he(sim, actor).filter(func(id: int) -> bool: return not f.selected.has(id)), "give")
			optional = false
		"gang_peer":
			for peer: int in _gang_peers(sim, owner):
				if not f.peers.has(peer):
					opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
			if not f.peers.is_empty():
				opts.append(Ledger.op(sim, f, "commit"))
		"gang_hit":
			while int(f.cursor) < f.peers.size():
				var peer := int(f.peers[f.cursor])
				f.cursor += 1
				if sim._present(peer):
					sim._new_frame("damage", {"source": owner, "target": peer, "material": -1, "effect": GANG, "amount": 2})
					return
			sim._frames.pop_back()
			return
		"qing_assign":
			opts = Ledger._select(sim, f, Ledger.pile(sim, owner, PILE).filter(func(id: int) -> bool: return not f.picked.has(id)))
			optional = false
		"qing_receiver":
			opts = Ledger._peers(sim, f, Ledger.seats(sim, owner))
			optional = false
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if f.step == "gang_peer":
		sim._choice.selected_count = f.peers.size()


static func _tian_give_batch(sim, f: Dictionary, from_seat: int) -> void:
	var owner := int(f.source)
	var faces: Array[Dictionary] = []
	var lion := false
	sim._frames.pop_back()
	sim._native_move_begin()
	for id: int in f.selected:
		var face_up: bool = not sim._players[from_seat].hand.has(id)
		if face_up:
			faces.append(sim._public_card(id))
		lion = sim._take(from_seat, id, face_up) or lion
	sim._native_move_end()
	sim._gain_hand_many(owner, f.selected, TIAN)
	sim._emit("skill_given", {"actor": from_seat, "target": owner, "skill": TIAN, "amount": f.selected.size(), "cards": faces})
	CV.after_gain(sim, owner, f.selected.size())
	if lion:
		sim._heal(from_seat, from_seat, "baiyin")


static func _qing_distribute(sim, f: Dictionary, actor: int) -> void:
	sim._frames.pop_back()
	var pile := Ledger.pile(sim, actor, PILE)
	for peer: int in Ledger.seats(sim, actor):
		var ids: Array = f.allocations.get(peer, [])
		if ids.is_empty():
			continue
		for id: int in ids:
			pile.erase(id)
		sim._gain_hand_many(peer, ids, QING)
		sim._emit("skill_given", {"actor": actor, "target": peer, "skill": QING, "amount": ids.size(),
			"cards": ids.map(func(id: int) -> Dictionary: return sim._public_card(id))})
		CV.after_gain(sim, peer, ids.size())


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"tian_peer":
			f.target = int(op.target)
			f.step = "tian_pay"
		"tian_pay":
			var p: Dictionary = sim._players[actor]
			var target := int(f.target)
			var id := int(op.card)
			var suit := String(Wu.suit(sim, actor, id))
			var count := int(p.get("b29_tian_uses", 0)) if int(p.get("b29_tian_phase", -1)) == _phase(sim) else 0
			p.b29_tian_uses = count + 1
			p.b29_tian_phase = _phase(sim)
			sim._frames.pop_back()
			sim._emit("skill", {"actor": actor, "target": target, "skill": TIAN})
			Ledger.give(sim, actor, target, id, TIAN)
			sim._players[target].b29_tian_suit = suit
			sim._emit("skill_mark", {"actor": target, "source": actor, "skill": TIAN, "mark": "天香", "suit": suit, "amount": 1})
		"tian_mark":
			var peer := int(op.target)
			var suit := String(sim._players[peer].b29_tian_suit)
			_clear_mark(sim, peer)
			sim._emit("skill", {"actor": actor, "target": peer, "skill": TIAN, "suit": suit})
			if suit == "heart":
				var hit: Dictionary = f.damage
				sim._frames.pop_back()
				sim._frames.pop_back()
				sim._emit("damage_prevented", {"actor": hit.source, "target": actor, "card": hit.effect, "skill": TIAN})
				sim._new_frame("damage", {"source": int(hit.source), "target": peer, "material": -1, "effect": TIAN, "amount": 1})
			elif peer == actor or Ledger.he(sim, peer).is_empty():
				sim._frames.pop_back()
			else:
				f.target = peer
				f.step = "tian_repay"
				f.selected = []
				f.required = mini(2, Ledger.he(sim, peer).size())
		"tian_repay":
			f.selected.append(int(op.card))
			if f.selected.size() == int(f.required):
				_tian_give_batch(sim, f, actor)
		"gang_peer":
			if op.action == "choose_peer":
				f.peers.append(int(op.target))
			else:
				var selected: Array = f.peers
				f.peers = Ledger.seats(sim, actor).filter(func(seat: int) -> bool: return selected.has(seat))
				f.cursor = 0
				f.step = "gang_hit"
				sim._hero_turn.used[GANG] = _phase(sim)
				var p: Dictionary = sim._players[actor]
				var spent: Array = p.get("b29_gang_used", [])
				spent.append_array(f.peers)
				p.b29_gang_used = spent
				sim._emit("skill", {"actor": actor, "skill": GANG, "targets": f.peers.duplicate()})
		"qing_assign":
			f.card_id = int(op.card)
			f.step = "qing_receiver"
		"qing_receiver":
			var id := int(f.card_id)
			var peer := int(op.target)
			var batch: Array = f.allocations.get(peer, [])
			batch.append(id)
			f.allocations[peer] = batch
			f.picked.append(id)
			f.step = "qing_assign"
			if f.picked.size() == Ledger.pile(sim, actor, PILE).size():
				_qing_distribute(sim, f, actor)
