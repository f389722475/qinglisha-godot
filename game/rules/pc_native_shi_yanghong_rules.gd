extends RefCounted
## Native PC bingshi/JianJi.lua and YuanMo.lua (1402/1403).
## Participants commit privately; an aliased secret card has one physical
## destination even if both participants submit its comparison value.

const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Board := preload("res://rules/pc_country_wei_completion_rules.gd")
const Pindian := preload("res://rules/pc_native_pindian.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_shi_yanghong"
const ASK := "pc_native_shi_yanghong_choice"
const PLAY := "pc_native_jianji"
const JIAN := "shi_jianji"
const YUAN := "shi_yuanmo"


static func _start(sim, actor: int, key: String, stage: String, extra := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": key, "step": stage}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func _op(sim, f: Dictionary, action: String, id := -1, target := -1) -> Dictionary:
	return sim._opt(action, id, target, f.effect, f.effect)


static func _compare_peers(sim, owner: int) -> Array[int]:
	return Ledger.seats(sim, owner).filter(func(seat: int) -> bool:
		return not sim._players[seat].hand.is_empty() and not sim._has_skill(seat, "qianjie"))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, JIAN) and not Turn.play_once_used(sim, JIAN) \
			and not sim._players[actor].hand.is_empty() and _compare_peers(sim, actor).size() >= 2:
		opts.append(sim._opt(PLAY, -1, -1, JIAN, JIAN))


static func start_play(sim, actor: int) -> void:
	_start(sim, actor, JIAN, "jian_secret", {"peers": [], "choices": []})


static func _field_moves(sim, owner: int) -> Array[Dictionary]:
	var peers := Ledger.seats(sim, owner)
	var opts: Array[Dictionary] = []
	for i in peers.size():
		for j in range(i + 1, peers.size()):
			for op: Dictionary in Board._moves(sim, peers[i], peers[j], YUAN):
				op.id += ":%d" % int(op.from)
				opts.append(op)
	return opts


static func _used(sim, owner: int) -> int:
	var p: Dictionary = sim._players[owner]
	return int(p.get("b5_yuan_used", 0)) if p.get("b5_yuan_turn", -1) == sim._turn else 0


static func _offer_move(sim, owner: int) -> bool:
	if not sim._present(owner) or not sim._has_skill(owner, YUAN) or _used(sim, owner) >= 2:
		return false
	var opts := _field_moves(sim, owner)
	if opts.is_empty():
		return false
	_start(sim, owner, YUAN, "yuan_move", {"moves": opts})
	return true


static func prepare(sim, owner: int) -> bool:
	if not sim._has_skill(owner, YUAN) or sim._hero_turn.asked.has(YUAN):
		return false
	sim._hero_turn.asked[YUAN] = true
	return _offer_move(sim, owner)


static func after_damage(sim, f: Dictionary) -> bool:
	if f.get("b5_yuan_checked", false):
		return false
	f.b5_yuan_checked = true
	return _offer_move(sim, int(f.target))


static func _reach(sim, seat: int) -> Array[int]:
	var range_now: int = sim._attack_reach(seat, sim._equipment(seat, "weapon"))
	return Ledger.seats(sim, seat, false).filter(func(other: int) -> bool: return sim._native_attack_contains(seat,other,sim._distance(seat, other) <= range_now))


static func _lock_compare(sim, f: Dictionary) -> void:
	var a := int(f.peers[0])
	var b := int(f.peers[1])
	var owner := int(f.source)
	var secret := int(f.secret)
	if sim._native_batch05() and sim.Wang11.bets(sim,f,f.peers,f.choices+[secret]):return
	var from_secret: Array[int] = []
	var moved: Array[int] = []
	for i in 2:
		var id := int(f.choices[i])
		var payer := int(f.peers[i])
		if id == secret:
			from_secret.append(payer)
			payer = owner
		if not moved.has(id):
			sim._take(payer, id, true)
			sim._ordering.append(id)
			moved.append(id)
	if sim._native_batch05():sim.Wang11.pay(sim,f)
	var win := Pindian.public_result(sim, a, b, int(f.choices[0]), int(f.choices[1]), JIAN,
		{"operator": owner, "from_secret": from_secret})
	if sim._native_batch05():sim.Wang11.won(sim,f,[win]);sim.Dong11.movement(sim,true)
	for id: int in moved:
		sim._discard_ordered(id, false)
	if sim._native_batch05():sim.Dong11.movement(sim,false)
	f.winner = win
	f.loser = -1 if win < 0 else (b if win == a else a)
	f.suspects = from_secret.duplicate() if String(sim._cards[secret].type) == "sha" else []
	f.step = "jian_strike"


static func _strike(sim, f: Dictionary) -> void:
	f.step = "jian_penalty"
	var winner := int(f.winner)
	var loser := int(f.loser)
	if winner < 0 or not sim._present(winner) or not sim._present(loser):
		return
	var weapon: String = sim._equipment(winner, "weapon")
	if (sim._native_no_more_uses(winner) or Wu.no_sha(sim, winner)
			or not sim._sha_in_range(winner, loser, weapon, false, false, true)):
		return
	# Granted within the skill, not a regular Play-phase action.
	Gear.begin_sha(sim, winner, loser, [], JIAN, false, [])


static func _penalty(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	while not f.suspects.is_empty():
		var peer := int(f.suspects.pop_front())
		if sim._present(peer):
			sim._new_frame("damage", {"source": owner, "target": peer, "effect": JIAN, "material": -1})
			return
	sim._frames.pop_back()


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if f.step=="b11_jian_locked":_lock_compare(sim,f);return
	var chooser := actor
	var opts: Array[Dictionary] = []
	match String(f.step):
		"jian_secret":
			for id: int in sim._players[actor].hand:
				opts.append(_op(sim, f, "select", id))
			opts.append(sim._opt("pass"))
		"jian_peers":
			for seat: int in _compare_peers(sim, actor):
				if not f.peers.has(seat):
					opts.append(_op(sim, f, "select_peer", -1, seat))
			opts.append(sim._opt("pass"))
		"jian_lock":
			chooser = int(f.peers[f.choices.size()])
			opts.append(_op(sim, f, "lock_secret"))
			for id: int in sim._players[chooser].hand:
				if id != int(f.secret):
					opts.append(_op(sim, f, "lock_compare", id))
		"jian_strike":
			_strike(sim, f)
			return
		"jian_penalty":
			_penalty(sim, f)
			return
		"yuan_move":
			opts.assign(f.moves)
			opts.append(sim._opt("pass"))
		"yuan_draw":
			opts.append(_op(sim, f, "draw", -1, int(f.target)))
			opts.append(sim._opt("pass"))
	sim._open(ASK, chooser, opts, f)
	sim._choice.stage = f.step
	if f.step in ["jian_peers", "jian_lock"]:
		sim._choice.selected_targets = f.peers.duplicate()
	if f.step == "yuan_draw":
		sim._choice.amount = f.amount


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"jian_secret":
			f.secret = int(op.card)
			f.step = "jian_peers"
		"jian_peers":
			f.peers.append(int(op.target))
			if f.peers.size() == 2:
				Turn.mark_play_once(sim, JIAN)
				Ledger.skill(sim, actor, JIAN)
				sim._emit("compare_open", {"actor": actor, "targets": f.peers.duplicate(), "skill": JIAN})
				f.step = "jian_lock"
		"jian_lock":
			f.choices.append(int(f.secret) if op.action == "lock_secret" else int(op.card))
			if f.choices.size() == 2:
				if sim._native_batch05():f.step="b11_jian_locked"
				_lock_compare(sim, f)
		"yuan_move":
			var owner := int(op.from)
			var before := _reach(sim, owner)
			var p: Dictionary = sim._players[actor]
			p.b5_yuan_used = _used(sim, actor) + 1
			p.b5_yuan_turn = sim._turn
			Ledger.skill(sim, actor, YUAN)
			Board._move_field(sim, actor, op)
			var after := _reach(sim, owner)
			var count := mini(5, before.filter(func(seat: int) -> bool: return not after.has(seat)).size())
			if count > 0:
				f.target = owner
				f.amount = count
				f.step = "yuan_draw"
			else:
				sim._frames.pop_back()
		"yuan_draw":
			sim._frames.pop_back()
			sim._draw(int(f.target), int(f.amount))
