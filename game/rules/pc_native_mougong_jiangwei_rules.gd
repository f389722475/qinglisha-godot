extends RefCounted
## Native PC 1127/1128: 挑衅 targets are committed in one action;
## each answer is a normal Sha-use or an actual hand/equipment transfer.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Reaction := preload("res://rules/pc_native_reaction_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_mougong_jiangwei"
const ASK := "pc_native_mougong_jiangwei_choice"
const PLAY := "pc_native_mougong_tiaoxin"
const TIAO := "mou_tiaoxin"
const ZHI := "mou_zhiji"


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if (sim._has_skill(actor, TIAO) and int(sim._players[actor].get("charge", 0)) > 0
			and int(sim._hero_turn.used.get(TIAO, -1)) != _phase(sim)
			and not Ledger.seats(sim, actor, false).is_empty()):
		opts.append(sim._opt(PLAY, -1, -1, TIAO, TIAO))


static func start(sim, actor: int) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": TIAO, "step": "tx_pick",
		"peers": [], "capacity": int(sim._players[actor].get("charge", 0))})


static func observe(sim, kind: String, event: Dictionary) -> void:
	if kind != "discard" or sim._phase != "discard" or int(event.get("actor", -1)) != sim._active:
		return
	var actor := int(event.actor)
	var p: Dictionary = sim._players[actor]
	if p.has("charge_cap") and int(p.charge) < int(p.charge_cap) and sim._has_skill(actor, TIAO):
		sim._native_mou_charge(actor, 1, TIAO)


static func prepare(sim, actor: int) -> bool:
	var p: Dictionary = sim._players[actor]
	if (not sim._present(actor) or not sim._has_skill(actor, ZHI) or p.get("b23_awakened", false)
			or not sim._native_awaken_condition(actor, ZHI, int(p.get("b23_tiao_targets", 0)) >= 4)):
		return false
	p.b23_awakened = true
	Ledger.skill(sim, actor, ZHI)
	Reaction._vital_loss(sim, actor, ZHI)
	if sim._present(actor) and not Ledger.seats(sim, actor, false).is_empty():
		sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": ZHI, "step": "beifa_pick", "peers": []})
	return true


static func _marks(sim) -> Dictionary:
	return sim._v5_state.get("b23_beifa", {})


static func clear_owner(sim, actor: int) -> void:
	var marks := _marks(sim)
	for seat: int in marks.keys():
		var sources: Array = marks[seat]
		if sources.has(actor):
			sources.erase(actor)
			if sources.is_empty():
				marks.erase(seat)
			sim._emit("skill_mark", {"actor": seat, "source": actor, "skill": ZHI, "mark": "北伐", "amount": sources.size()})
	if marks.is_empty():
		sim._v5_state.erase("b23_beifa")


static func allows(sim, actor: int, target: int) -> bool:
	var owners: Array = _marks(sim).get(actor, [])
	return target == actor or owners.all(func(owner: int) -> bool: return owner == target)


static func cleanup(sim, actor: int) -> void:
	_marks(sim).erase(actor)
	clear_owner(sim, actor)


static func project(sim, actor: int, state: Dictionary) -> void:
	var sources: Array = _marks(sim).get(actor, [])
	if not sources.is_empty():
		state.beifa = sources.duplicate()
	var total := int(sim._players[actor].get("b23_tiao_targets", 0))
	if total > 0:
		state.tiaoxin_targets = total


static func _spear(sim, actor: int) -> Array[int]:
	var ids: Array[int] = sim._native_shared_cards(actor, sim._hand_materials(actor))
	return ids.filter(func(id: int) -> bool: return sim._native_material_allowed(actor, id))


static func _reply_options(sim, f: Dictionary, actor: int, owner: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	if (not sim._native_sha_forbidden(actor) and not sim._native_no_more_uses(actor)
			and not sim._native_blocked_target(owner, "sha") and sim._native_target_allowed(actor, owner, "sha")):
		for reply: Dictionary in sim._responses(actor, "sha", true, owner):
			var id := int(reply.card)
			if id >= 0 and not sim._native_target_allowed(actor, owner, "sha", not C.is_red(Wu.suit(sim, actor, id))):
				continue
			var op := reply.duplicate(true)
			op.target = owner
			op.label = "无距离限制：对发动者使用【杀】"
			opts.append(op)
		if sim._equipment(actor, "weapon") == "zhangba" and _spear(sim, actor).size() >= 2:
			var op := Ledger.op(sim, f, "tx_spear", -1, owner)
			op.label = "以丈八蛇矛使用【杀】"
			opts.append(op)
		sim._native_append_mou_tiaoxin_loan(opts, actor, owner, f)
	if not Ledger.he(sim, actor).is_empty():
		var opt := Ledger.op(sim, f, "tx_give", -1, owner)
		opt.label = "交给发动者一张牌"
		opts.append(opt)
	return opts


static func _finish_targets(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	sim._frames.pop_back()
	if sim._players[owner].has("charge_cap"):
		sim._native_mou_charge(owner, -f.peers.size(), TIAO)


static func attack_committed(f: Dictionary) -> void:
	f.cursor += 1
	f.step = "tx_reply"


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var actor := owner
	var opts: Array[Dictionary] = []
	var optional := false
	match String(f.step):
		"tx_pick", "beifa_pick":
			var pick_limit: int = f.get("capacity", sim._seat_count)
			if f.peers.size() < pick_limit:
				var peers := Ledger.seats(sim, owner, false).filter(func(i: int) -> bool: return not f.peers.has(i))
				opts = Ledger._peers(sim, f, peers)
			if not f.peers.is_empty():
				var op := Ledger.op(sim, f, "commit")
				op.label = "已选%d名，确认" % f.peers.size()
				opts.append(op)
			optional = f.step == "tx_pick"
		"tx_reply":
			if not sim._present(owner):
				_finish_targets(sim, f)
				return
			while int(f.cursor) < f.peers.size():
				actor = int(f.peers[int(f.cursor)])
				if sim._present(actor):
					opts = _reply_options(sim, f, actor, owner)
					if not opts.is_empty():
						break
				f.cursor += 1
			if int(f.cursor) == f.peers.size():
				_finish_targets(sim, f)
				return
			f.target = actor
		"tx_material":
			actor = int(f.target)
			for id: int in Ledger.he(sim, actor):
				opts.append(Ledger.op(sim, f, "give", id, owner))
		"tx_spear_cards":
			actor = int(f.target)
			for id: int in _spear(sim, actor):
				if not f.materials.has(id):
					opts.append(Ledger.op(sim, f, "select", id, owner))
		_:
			sim._frames.pop_back()
			return
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty() and f.step in ["tx_pick", "beifa_pick"]:
		sim._choice.selected_count = f.peers.size()
		sim._choice.pick_limit = int(f.get("capacity", 0))


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	var owner := int(f.source)
	match String(f.step):
		"tx_pick", "beifa_pick":
			if op.action == "choose_peer":
				f.peers.append(int(op.target))
				return
			if f.step == "beifa_pick":
				sim._frames.pop_back()
				var marks := _marks(sim)
				for seat: int in f.peers:
					var sources: Array = marks.get(seat, [])
					if not sources.has(owner):
						sources.append(owner)
					marks[seat] = sources
					sim._emit("skill_mark", {"actor": seat, "source": owner, "skill": ZHI, "mark": "北伐", "amount": sources.size()})
				sim._v5_state.b23_beifa = marks
				return
			sim._hero_turn.used[TIAO] = _phase(sim)
			var p: Dictionary = sim._players[owner]
			p.b23_tiao_targets = int(p.get("b23_tiao_targets", 0)) + f.peers.size()
			f.peers = Ledger.seats(sim, owner, false).filter(func(i: int) -> bool: return f.peers.has(i))
			f.cursor = 0
			f.step = "tx_reply"
			Ledger.skill(sim, owner, TIAO)
		"tx_reply":
			if op.action == "tx_give":
				f.step = "tx_material"
			elif op.action == "tx_spear":
				f.materials = []
				f.step = "tx_spear_cards"
			else:
				sim._native_mou_tiaoxin_sha(actor, owner, op.get("materials", [int(op.card)]), String(op.skill),
					-1, String(op.get("nature", "")))
		"tx_material":
			attack_committed(f)
			Ledger.give(sim, actor, owner, int(op.card), TIAO)
		"tx_spear_cards":
			f.materials.append(int(op.card))
			if f.materials.size() == 2:
				sim._native_mou_tiaoxin_sha(actor, owner, f.materials, "zhangba")
