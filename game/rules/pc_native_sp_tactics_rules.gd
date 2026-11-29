extends RefCounted
## PC 4.6.1.0: JiXu keeps each guess secret until every respondent
## locks in; QingZhong swaps whole hands; WeiJing owns one round token.
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const C := preload("res://content/identity_catalog.gd")
const FRAME := "pc_native_sp_tactics"
const ASK := "pc_native_sp_tactics_choice"
const PLAY := "pc_native_sp_tactics_play"
const JI := "sp_jixu"
const QING := "sp_qingzhong"
const WEI := "sp_weijing"


static func _new(sim, actor: int, key: String, stage: String, extra := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": key, "step": stage}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func wei_ready(sim, actor: int) -> bool:
	return sim._has_skill(actor, WEI) and int(sim._players[actor].get("b64_weijing_round", -1)) != sim._round


static func wei_pay(sim, actor: int) -> void:
	assert(wei_ready(sim, actor))
	sim._players[actor].b64_weijing_round = sim._round


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if (sim._has_skill(actor, JI) and int(sim._hero_turn.used.get(JI, -1)) != _epoch(sim)
			and not Ledger.seats(sim, actor, false).is_empty()):
		var row: Dictionary = sim._opt(PLAY, -1, -1, JI, JI)
		row.label = "击虚 · 选择体力相同的角色猜测"
		opts.append(row)
	if not wei_ready(sim, actor) or sim._native_no_more_uses(actor) or sim._native_sha_forbidden(actor):
		return
	var weapon: String = sim._equipment(actor, "weapon")
	for seat: int in Ledger.seats(sim, actor, false):
		if sim._native_free_sha(actor, seat, weapon) and sim._sha_in_range(actor, seat, weapon):
			var row: Dictionary = sim._opt(PLAY, -1, seat, "sha", WEI)
			row.label = "卫境 · 视为对%s使用普通杀" % _name(sim, seat)
			opts.append(row)


static func begin_play(sim, actor: int, op: Dictionary) -> void:
	if op.skill == WEI:
		sim._native_mou_virtual_sha(actor, int(op.target), WEI, true, "")
	else:
		_new(sim, actor, JI, "ji_peers", {"picked": []})


static func play_open(sim, actor: int) -> bool:
	var epoch := _epoch(sim)
	if (not sim._present(actor) or not sim._has_skill(actor, QING)
			or (sim._deck.is_empty() and sim._discard.is_empty()) or int(sim._hero_turn.get("b64_qing_offer", -1)) == epoch):
		return false
	sim._hero_turn.b64_qing_offer = epoch
	_new(sim, actor, QING, "qing_draw")
	return true


static func wants_play_end(sim, _actor: int) -> bool:
	return sim._hero_turn.has("b64_qing_swapping")


static func play_end(sim, actor: int) -> bool:
	if not wants_play_end(sim, actor):
		return false
	sim._hero_turn.erase("b64_qing_swapping")
	if not sim._present(actor):
		return false
	var peers: Array[int] = []
	var minimum: int = sim._players[actor].hand.size()
	for seat: int in Ledger.seats(sim, actor, false):
		var n: int = sim._players[seat].hand.size()
		if n < minimum:
			minimum = n
			peers.clear()
		if n == minimum:
			peers.append(seat)
	if peers.is_empty():
		return false
	_new(sim, actor, QING, "qing_swap", {"peers": peers})
	return true


static func _swap(sim, actor: int, peer: int) -> void:
	var own: Array = sim._players[actor].hand.duplicate()
	var other: Array = sim._players[peer].hand.duplicate()
	sim._native_move_begin()
	for id: int in own:
		sim._take(actor, id)
	for id: int in other:
		sim._take(peer, id)
	sim._gain_hand_many(actor, other, QING)
	sim._gain_hand_many(peer, own, QING)
	sim._native_move_end()
	sim._emit("hands_swapped", {"actor": actor, "target": peer, "skill": QING, "received": other.size(), "sent": own.size()})
	CV.after_gain(sim, actor, other.size())
	CV.after_gain(sim, peer, own.size())


static func add_sha_targets(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if (f.effect != "sha" or actor != sim._active or sim._phase != "play" or not f.has("sha_targets")
			or int(sim._hero_turn.get("b64_jixu_epoch", -1)) != _epoch(sim)):
		return
	for peer: int in sim._hero_turn.get("b64_jixu_wrong", []):
		if peer not in f.sha_targets and sim._sha_in_range(actor, peer, "", false, false, true):
			f.sha_targets.append(peer)
	if f.sha_targets.size() > 1:
		f.used.targets = f.sha_targets.duplicate()


static func _name(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).name)


static func _op(sim, f: Dictionary, action: String, label: String, target := -1) -> Dictionary:
	var row := Ledger.op(sim, f, action, -1, target)
	row.label = label
	return row


static func _open(sim, f: Dictionary, actor: int, opts: Array[Dictionary], optional: bool, hint: String) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func _resolve_guesses(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var has_sha: bool = sim._players[actor].hand.any(func(card: int) -> bool: return sim._cards[card].type == "sha")
	var wrong: Array[int] = []
	for row: Dictionary in f.guesses:
		row.correct = bool(row.yes) == has_sha
		if not row.correct:
			wrong.append(int(row.seat))
	sim._emit("sp_jixu_reveal", {"actor": actor, "skill": JI, "guesses": f.guesses.duplicate(true), "has_sha": has_sha})
	if wrong.is_empty():
		sim._frames.pop_back()
		sim._apply("play", actor, sim._opt("end"))
	elif has_sha:
		sim._frames.pop_back()
		sim._hero_turn.b64_jixu_epoch = _epoch(sim)
		sim._hero_turn.b64_jixu_wrong = wrong
		sim._draw(actor, wrong.size())
	else:
		f.wrong = wrong
		f.draw = wrong.size()
		f.step = "ji_discards"


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"qing_draw":
			opts.append(_op(sim, f, "sp_tac_qing_draw", "摸两张牌"))
			_open(sim, f, actor, opts, true, "清忠：是否摸两张牌并于本阶段结束时结算换牌？")
		"qing_swap":
			for peer: int in f.peers:
				if sim._present(peer):
					opts.append(_op(sim, f, "sp_tac_qing_swap", "与%s交换手牌" % _name(sim, peer), peer))
			_open(sim, f, actor, opts, false, "清忠：选择手牌数最少的其他角色")
		"ji_peers":
			var baseline := int(sim._players[int(f.picked[0])].hp) if not f.picked.is_empty() else -1
			for peer: int in Ledger.seats(sim, actor, false):
				if f.picked.is_empty() or int(sim._players[peer].hp) == baseline:
					var selected: bool = peer in f.picked
					var row := _op(sim, f, "sp_tac_ji_peer", ("移除 " if selected else "选择 ") + _name(sim, peer), peer)
					row.selected = selected
					opts.append(row)
			if not f.picked.is_empty():
				opts.append(_op(sim, f, "sp_tac_ji_start", "开始猜测"))
			_open(sim, f, actor, opts, true, "击虚：选择至少一名体力值相同的其他角色")
		"ji_guess":
			if f.guesses.size() == f.picked.size():
				_resolve_guesses(sim, f)
				return
			var peer := int(f.picked[f.guesses.size()])
			opts.append(_op(sim, f, "sp_tac_ji_yes", "猜测有杀"))
			opts.append(_op(sim, f, "sp_tac_ji_no", "猜测没有杀"))
			_open(sim, f, peer, opts, false, "击虚：猜测对方手牌中是否有杀（全部确定后再公示）")
		"ji_discards":
			while not f.wrong.is_empty():
				var peer := int(f.wrong[0])
				if sim._present(peer):
					for zone: Dictionary in sim._zone_choices(peer, true, actor):
						var label := "弃置其一张暗手牌" if zone.action == "hidden" else "弃置 " + C.card_name(zone.effective)
						var row := _op(sim, f, "sp_tac_ji_strip", label, peer)
						row.id += ":" + String(zone.id)
						row.zone_op = zone
						opts.append(row)
				if not opts.is_empty():
					_open(sim, f, actor, opts, false, "击虚：依次弃置猜错者的一张牌")
					return
				f.wrong.pop_front()
			sim._frames.pop_back()
			sim._draw(actor, int(f.draw))


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var peer := int(op.target)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_tac_qing_draw":
			sim._frames.pop_back()
			sim._hero_turn.b64_qing_swapping = true
			Ledger.skill(sim, actor, QING)
			sim._draw(actor, 2)
		"sp_tac_qing_swap":
			sim._frames.pop_back()
			_swap(sim, actor, peer)
		"sp_tac_ji_peer":
			if peer in f.picked:
				f.picked.erase(peer)
			else:
				f.picked.append(peer)
		"sp_tac_ji_start":
			sim._hero_turn.used[JI] = _epoch(sim)
			Ledger.skill(sim, actor, JI)
			f.picked = Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return seat in f.picked)
			f.guesses = []
			f.step = "ji_guess"
		"sp_tac_ji_yes", "sp_tac_ji_no":
			f.guesses.append({"seat": actor, "yes": op.action == "sp_tac_ji_yes"})
		"sp_tac_ji_strip":
			f.wrong.pop_front()
			sim._remove_zone_card(peer, op.zone_op, JI, actor)
