extends RefCounted
## Native PC 221–223: 使命标记、奇正相生牌池与英霸/覆海/冯河。

const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Judge := preload("res://rules/identity_skill_windows.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Wake := preload("res://rules/pc_native_divine_awakening_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const SkillZone := preload("res://content/pc_skill_zone.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const FRAME := "pc_native_divine_court"
const ASK := "pc_native_divine_court_choice"
const PLAY := "pc_native_divine_court_play"
const DU := "shen_dulie"
const PO := "shen_powei"
const PO_DAMAGE := "pc_powei_damage"
const PO_DAMAGE_PREFIX := PO_DAMAGE + ":"
const PO_GET := "powei_get_card"
const ZHU := "shen_shenzhu"
const TIAN := "shen_tianzuo"
const CE := "shen_lingce"
const DING := "shen_dinghan"
const YING := "shen_yingba"
const FU := "shen_fuhai"
const PING := "shen_pinghe"
const PING_PAY := "pinghe_give"
const QZ := "qizhengxiangsheng"
const WISE := ["wuzhong", "guohe", "wuxie"]


static func _frame(sim, actor: int, target: int, key: String, stage: String, fields := {}) -> void:
	var data := {"source": actor, "target": target, "effect": key, "step": stage}
	data.merge(fields, true)
	sim._new_frame(FRAME, data)


static func _mark(sim, actor: int, peer: int, skill: String, label: String, value: int) -> void:
	sim._emit("skill_mark", {"actor": actor, "target": peer, "skill": skill, "mark": label, "amount": value})


static func setup(sim) -> void:
	if sim._v5_state.get("b40_init", false):
		return
	sim._v5_state.b40_init = true
	for owner: int in Ledger.seats(sim, sim._active):
		if sim._has_skill(owner, PO):
			var p: Dictionary = sim._players[owner]
			p.b40_mission = "pending"
			p.b40_wei = Ledger.seats(sim, owner, false)
			Ledger.skill(sim, owner, PO)
			for seat: int in p.b40_wei:
				_mark(sim, owner, seat, PO, "围", 1)
		if sim._has_skill(owner, TIAN) and not sim._v5_state.get("b40_qizheng", false):
			sim._v5_state.b40_qizheng = true
			Ledger.skill(sim, owner, TIAN)
			for rank in range(2, 10):
				var id: int = sim._new_physical_card(["club" if rank % 2 == 1 else "spade", rank, QZ])
				sim._deck.insert(sim._rng.pick(sim._deck.size() + 1), id)
			sim._emit("deck_added", {"actor": owner, "skill": TIAN, "card": QZ, "amount": 8})


static func boundary(sim, actor: int) -> void:
	if int(sim._v5_state.get("b40_turn", -1)) == sim._turn:
		return
	sim._v5_state.b40_turn = sim._turn
	for owner: int in Ledger.seats(sim, actor):
		var p: Dictionary = sim._players[owner]
		if owner != actor or p.get("b40_mission", "") != "pending":
			continue
		var prior: Array = p.b40_wei
		var marks: Array[int] = []
		for seat: int in prior:
			var peer: int = sim._next_alive(seat)
			if peer == owner:
				peer = sim._next_alive(owner)
			if peer >= 0 and peer != owner and peer not in marks:
				marks.append(peer)
		p.b40_wei = marks
		for seat: int in prior:
			if seat not in marks:
				_mark(sim, owner, seat, PO, "围", 0)
		for seat: int in marks:
			if seat not in prior:
				_mark(sim, owner, seat, PO, "围", 1)
		if owner == actor and marks.is_empty() and sim._has_skill(owner, PO):
			p.b40_mission = "success"
			sim._emit("mission", {"actor": owner, "skill": PO, "success": true})
			Turn.add_skill(sim, owner, ZHU, PO)


static func _mission(target: Dictionary) -> bool:
	return target.get("b40_mission", "") == "pending"


static func turn_open(sim, actor: int) -> bool:
	if not sim._present(actor):
		return false
	var seen: Array = sim._hero_turn.get("b40_wei_seen", [])
	for owner: int in Ledger.seats(sim, actor):
		var p: Dictionary = sim._players[owner]
		if owner in seen or not _mission(p) or actor not in p.b40_wei or not sim._has_skill(owner, PO):
			continue
		seen.append(owner)
		sim._hero_turn.b40_wei_seen = seen
		var victim: Dictionary = sim._players[actor]
		var can_pay: bool = not _powei_costs(sim, owner).is_empty() if sim._native_100_skill_cast_rules() else not p.hand.is_empty()
		if can_pay or (int(victim.hp) <= int(p.hp) and not victim.hand.is_empty()):
			_frame(sim, owner, actor, PO, "powei_branches")
			return true
	if sim._has_skill(actor, DING) and not sim._hero_turn.get("b40_ding_asked", false):
		sim._hero_turn.b40_ding_asked = true
		_frame(sim, actor, actor, DING, "dinghan_edit")
		return true
	return false


static func reaches(sim, actor: int, target: int) -> bool:
	var grant: Dictionary = sim._players[target].get("b40_wei_reach", {})
	return grant.get("actor", -1) == actor and grant.get("turn", -1) == sim._turn


static func _forget_wei(sim, target: int) -> void:
	for p: Dictionary in sim._players:
		var marks: Array = p.get("b40_wei", [])
		if target in marks:
			marks.erase(target)
			_mark(sim, int(p.id), target, PO, "围", 0)


static func damage_committed(sim, target: int) -> void:
	_forget_wei(sim, target)


static func dying(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	if not _mission(p) or not sim._has_skill(actor, PO):
		return
	p.b40_mission = "failure"
	sim._emit("mission", {"actor": actor, "skill": PO, "success": false})
	sim._heal(actor, actor, PO, 1 - int(p.hp))
	for peer: int in p.b40_wei:
		_mark(sim, actor, peer, PO, "围", 0)
	p.b40_wei.clear()
	sim._native_move_begin()
	for slot: String in sim._equip_slots():
		sim._discard_equipment(actor, slot, PO)
	sim._native_move_end()


static func start_du(sim, f: Dictionary, actor: int, target: int) -> bool:
	if not sim._present(target):
		return false
	var index := int(f.get("index", 0))
	if int(f.get("b40_dulie_seen", -1)) == index:
		if int(f.get("b40_dulie_block", -1)) == index:
			f.step = sim._after_card_target(f)
			return true
		return false
	if not sim._has_skill(target, DU) or int(sim._players[actor].hp) <= int(sim._players[target].hp):
		return false
	f.b40_dulie_seen = index
	Ledger.skill(sim, target, DU)
	Judge.begin_judge(sim, target, DU)
	return true


static func judged(sim, f: Dictionary, seat: int, id: int, taken: bool) -> void:
	if id < 0:
		return
	var face: Dictionary = Wu.face(sim, seat, id, true)
	var safe := String(face.suit) == "heart"
	sim._emit("judge", {"actor": seat, "shown": face, "effect": DU, "effective": safe})
	if not taken:
		sim._to_discard(id)
	if safe:
		f.b40_dulie_block = f.index
		sim._emit("card_ineffective", {"actor": f.source, "target": seat, "card": "sha", "skill": DU})


static func shenzhu_end(sim, f: Dictionary) -> bool:
	var owner := int(f.source)
	if (f.effect != "sha" or not f.get("b40_actual_sha", false) or f.get("b40_zhu_done", false)
			or not sim._present(owner) or not sim._has_skill(owner, ZHU)):
		return false
	f.b40_zhu_done = true
	_frame(sim, owner, -1, ZHU, "shenzhu_branch")
	return true


static func shenzhu_bonus(sim, owner: int) -> int:
	var p: Dictionary = sim._players[owner]
	return int(p.get("b40_zhu_bonus", 0)) if int(p.get("b40_zhu_turn", -1)) == sim._turn else 0


static func shenzhu_block(sim, owner: int) -> bool:
	return int(sim._players[owner].get("b40_zhu_stop", -1)) == sim._turn


static func _records(sim, actor: int) -> Array:
	return sim._players[actor].get("b40_dinghan", [])


static func _is_trick(card: String) -> bool:
	return C.definition(card).get("kind", "") in ["trick", "delayed"]


static func cancels(sim, f: Dictionary, target: int) -> bool:
	if target < 0 or f.get("delay_resolution", false) or not sim._present(target) or not _is_trick(String(f.effect)):
		return false
	var card := String(f.effect)
	var key := ""
	if card == QZ and sim._has_skill(target, TIAN):
		key = TIAN
	elif sim._has_skill(target, DING) and card not in _records(sim, target):
		var records := _records(sim, target)
		records.append(card)
		sim._players[target].b40_dinghan = records
		_mark(sim, target, target, DING, card, 1)
		key = DING
	if key.is_empty():
		return false
	Ledger.skill(sim, target, key)
	sim._emit("card_ineffective", {"actor": f.source, "target": target, "card": card, "skill": key})
	return true


static func record_play(sim, kind: String, e: Dictionary) -> void:
	var card := String(e.get("card", ""))
	var face: Dictionary = e.get("shown", {})
	if ((kind != "use" and not (kind == "respond" and card == "wuxie"))
			or e.get("virtual", false) or face.get("type") != card or not _is_trick(card)):
		return
	var actor := int(e.get("actor", -1))
	if actor < 0:
		return
	for owner: int in Ledger.seats(sim, actor):
		if sim._has_skill(owner, CE) and (card == QZ or card in WISE or _records(sim, owner).has(card)):
			Ledger.skill(sim, owner, CE)
			sim._draw(owner, 1)


static func _plain(sim, owner: int, target: int) -> int:
	var records: Dictionary = sim._players[target].get("b40_plain", {})
	return int(records.get(owner, 0))


static func _add_plain(sim, owner: int, target: int) -> void:
	var p: Dictionary = sim._players[target]
	var records: Dictionary = p.get("b40_plain", {})
	records[owner] = int(records.get(owner, 0)) + 1
	p.b40_plain = records
	_mark(sim, owner, target, YING, "平定", int(records[owner]))


static func unlimited(sim, owner: int, target: int) -> bool:
	return target >= 0 and sim._has_skill(owner, YING) and _plain(sim, owner, target) > 0


static func no_reply(sim, f: Dictionary, target: int) -> bool:
	var owner := int(f.get("source", -1))
	return owner >= 0 and owner != target and target >= 0 and sim._has_skill(owner, FU) and _plain(sim, owner, target) > 0


static func declared(sim, f: Dictionary, targets: Array) -> void:
	var owner := int(f.source)
	if owner < 0 or f.get("delay_resolution", false) or not sim._present(owner) or not sim._has_skill(owner, FU):
		return
	var rewarded: Array = f.get("b40_fu_seen", [])
	var p: Dictionary = sim._players[owner]
	if int(p.get("b40_fu_turn", -1)) != sim._turn:
		p.b40_fu_turn = sim._turn
		p.b40_fu_gain = 0
	for seat: int in targets:
		if int(p.b40_fu_gain) >= 2:
			break
		if seat >= 0 and sim._present(seat) and _plain(sim, owner, seat) > 0 and seat not in rewarded:
			rewarded.append(seat)
			p.b40_fu_gain = int(p.b40_fu_gain) + 1
			Ledger.skill(sim, owner, FU)
			sim._draw(owner, 1)
	f.b40_fu_seen = rewarded


static func death(sim, seat: int) -> void:
	_forget_wei(sim, seat)
	var victim: Dictionary = sim._players[seat]
	var records: Dictionary = victim.get("b40_plain", {})
	for owner: int in records.keys():
		var n := int(records[owner])
		if owner != seat and sim._present(owner) and sim._has_skill(owner, FU):
			Ledger.skill(sim, owner, FU)
			Wake.max_hp(sim, owner, n, FU)
			sim._draw(owner, n)
	records.clear()


static func pinghe(sim, f: Dictionary, victim: int) -> bool:
	var source := int(f.source)
	if source < 0 or source == victim or not sim._present(victim) or not sim._has_skill(victim, PING):
		return false
	var p: Dictionary = sim._players[victim]
	if p.hand.is_empty() or int(p.max_hp) <= 1 or Ledger.seats(sim, victim, false).is_empty():
		return false
	sim._frames.pop_back()
	Ledger.skill(sim, victim, PING)
	sim._emit("damage_prevented", {"actor": source, "target": victim, "card": f.effect, "skill": PING})
	Wake.max_hp(sim, victim, -1, PING)
	var stage := PING_PAY if sim._native_105_skill_cast_rules() else "pinghe_card"
	_frame(sim, victim, -1, PING, stage, {"attacker": source})
	return true


static func is_pinghe_pay(d: Dictionary) -> bool:
	return d.get("kind") == ASK and d.get("effect") == PING and d.get("stage") == PING_PAY


static func _pinghe_spec(sim, owner: int) -> Dictionary:
	var targets := Ledger.seats(sim, owner, false)
	if targets.is_empty():
		return {}
	var hand: Array[int] = []
	hand.assign(sim._players[owner].hand)
	var spec := MaterialEdit.make(hand, 1, 1, targets)
	if not spec.is_empty():
		spec.can_cancel = false
	return spec


static func pinghe_edit(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	if not is_pinghe_pay(d) or f.get("effect") != PING or f.get("step") != PING_PAY \
			or int(f.get("source", -1)) != int(d.get("actor", -1)):
		return {}
	return _pinghe_spec(sim, int(f.source))


static func _give_pinghe(sim, f: Dictionary, actor: int, target: int, card: int) -> void:
	sim._frames.pop_back()
	Ledger.give(sim, actor, target, card, PING)
	if sim._has_skill(actor, YING) and sim._present(int(f.attacker)):
		_add_plain(sim, actor, int(f.attacker))


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if not sim._has_skill(actor, YING) or int(sim._hero_turn.used.get(YING, -1)) == _phase(sim):
		return
	for peer: int in Ledger.seats(sim, actor, false):
		if int(sim._players[peer].max_hp) > 1:
			opts.append(sim._opt(PLAY, -1, peer, YING, YING))


static func use(sim, actor: int, target: int) -> void:
	sim._hero_turn.used[YING] = _phase(sim)
	Ledger.skill(sim, actor, YING)
	Wake.max_hp(sim, target, -1, YING, actor)
	_add_plain(sim, actor, target)
	Wake.max_hp(sim, actor, -1, YING)


static func _ding_options(sim, f: Dictionary, owner: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	var names := {}
	var entries := _records(sim, owner)
	for c: Dictionary in sim._cards:
		if _is_trick(String(c.type)):
			names[String(c.type)] = true
	for kind: String in entries:
		names[kind] = true
	for key: String in names:
		var op: Dictionary = sim._opt("dinghan_toggle", -1, owner, key, DING)
		op.label = ("移除" if key in entries else "记录") + "【%s】" % C.card_name(key)
		opts.append(op)
	return opts


static func _mark_reach(sim, owner: int, attacker: int) -> void:
	sim._players[owner].b40_wei_reach = {"actor": attacker, "turn": sim._turn}


static func _powei_costs(sim, actor: int) -> Array[int]:
	var costs: Array[int] = []
	for id: int in sim._players[actor].hand:
		if sim._native_sp_discard_allowed(actor, id):
			costs.append(id)
	return costs


static func powei_damage_id(card: int) -> String:
	return PO_DAMAGE_PREFIX + str(card)


static func _powei_request(frame: Dictionary, choice: Dictionary, stage: String) -> bool:
	return choice.get("kind") == ASK and choice.get("stage") == stage and choice.get("effect") == PO \
		and frame.get("kind") == FRAME and frame.get("step") == stage and frame.get("effect") == PO \
		and choice.get("actor") == frame.get("source") and choice.get("target") == frame.get("target")


static func powei_damage_receipt(sim, frame: Dictionary, choice: Dictionary, wire: String) -> Dictionary:
	if not _powei_request(frame, choice, "powei_branches") or wire.length() > PO_DAMAGE_PREFIX.length() + 10:
		return {}
	var raw := wire.trim_prefix(PO_DAMAGE_PREFIX)
	if not raw.is_valid_int(): return {}
	var card := int(raw)
	var actor := int(choice.actor)
	var target := int(choice.target)
	if wire != powei_damage_id(card) or not sim._present(actor) or not sim._present(target) or card not in _powei_costs(sim, actor):
		return {}
	var op := Ledger.op(sim, frame, PO_DAMAGE, card, target)
	op.id = wire
	return op


static func project_powei(sim, frame: Dictionary, choice: Dictionary, public_players: Array) -> void:
	if not _powei_request(frame, choice, "powei_branches") and not _powei_request(frame, choice, PO_GET):
		return
	var target := int(choice.target)
	var name := String(sim._hero_profile(String(public_players[target].hero)).get("name", "目标角色"))
	choice.pc_reply_clock = true
	if choice.stage == "powei_branches":
		choice.hint = "你可发动【破围】，选择1项发动，本回合视为在%s的攻击范围内" % name
		choice.pc_powei_branches = {"damage_cards": _powei_costs(sim, int(choice.actor)),
			"damage_hint": "你可发动【破围】，弃置1张手牌对%s造成1点伤害" % name}
	else:
		choice.hint = "你发动了【破围】，获得%s的1张手牌" % name
		var route := SkillZone.project(choice, public_players, {}, [1009, ASK, PO_GET, "", SkillZone.HAND])
		if not route.is_empty():
			route.clock = true
			route.tip = choice.hint
			choice.pc_skill_zone = route


static func project_powei_mission(player: Dictionary, public_state: Dictionary) -> void:
	match String(player.get("b40_mission", "")):
		"success": public_state.powei_mission = 1
		"failure": public_state.powei_mission = 2


static func _pay_powei_damage(sim, frame: Dictionary, actor: int, card: int) -> void:
	frame.step = "powei_tail"
	Ledger.skill(sim, actor, PO)
	sim._discard_held(actor, card, PO)
	sim._new_frame("damage", {"source": actor, "target": int(frame.target), "material": -1, "effect": PO, "amount": 1})


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var target := int(f.target)
	var opts: Array[Dictionary] = []
	var optional := true
	match String(f.step):
		"powei_branches":
			if not sim._native_100_skill_cast_rules() and not sim._players[owner].hand.is_empty():
				var pay: Dictionary = Ledger.op(sim, f, "powei_damage", -1, target)
				pay.label = "弃一张手牌，对其造成1点伤害"
				opts.append(pay)
			if int(sim._players[target].hp) <= int(sim._players[owner].hp) and not sim._players[target].hand.is_empty():
				var take: Dictionary = Ledger.op(sim, f, "powei_take", -1, target)
				take.label = "获得其1张手牌" if sim._native_100_skill_cast_rules() else "获得其一张暗手牌"
				opts.append(take)
		PO_GET:
			if not sim._present(owner) or not sim._present(target) or sim._players[target].hand.is_empty():
				sim._frames.pop_back()
				return
			optional = false
			opts.append(Ledger.op(sim, f, "hidden", -1, target))
		"powei_tail":
			sim._frames.pop_back()
			if sim._present(owner):
				_mark_reach(sim, owner, target)
			return
		"powei_card", "pinghe_card":
			opts = Ledger._select(sim, f, sim._players[owner].hand)
			optional = f.step == "powei_card"
		"pinghe_peer":
			opts = Ledger._peers(sim, f, Ledger.seats(sim, owner, false))
			optional = false
		PING_PAY:
			optional = false
			var spec := _pinghe_spec(sim, owner)
			if not spec.is_empty():
				# Mandatory replies store one legal fallback, never a standalone hand or seat command.
				var pick: Array[int] = [int(spec.cards[0])]
				opts.append(MaterialEdit.checked_choice(spec, MaterialEdit.option_id(pick, int(spec.targets[0]))))
		"dinghan_edit":
			opts = _ding_options(sim, f, owner)
		"shenzhu_branch":
			for action: String in ["shenzhu_one", "shenzhu_three"]:
				var op: Dictionary = Ledger.op(sim, f, action)
				op.label = "摸一张，本回合多用一次杀" if action == "shenzhu_one" else "摸三张，本回合不可再使用杀"
				opts.append(op)
			optional = false
	Ledger.ask(sim, f, owner, opts, optional, ASK)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var target := int(f.target)
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"powei_branches":
			if sim._native_100_skill_cast_rules():
				if op.action == PO_DAMAGE:
					_pay_powei_damage(sim, f, actor, int(op.card))
				elif op.action == "powei_take":
					f.step = PO_GET
			elif op.action == "powei_damage":
				f.step = "powei_card"
			else:
				sim._frames.pop_back()
				Ledger.skill(sim, actor, PO)
				_mark_reach(sim, actor, target)
				sim._snatch_card(actor, target, sim._opt("hidden", -1, target), PO)
		PO_GET:
			sim._frames.pop_back()
			Ledger.skill(sim, actor, PO)
			_mark_reach(sim, actor, target)
			sim._snatch_card(actor, target, op, PO)
		"powei_card":
			_pay_powei_damage(sim, f, actor, int(op.card))
		"pinghe_card":
			f.card = int(op.card)
			f.step = "pinghe_peer"
		"pinghe_peer":
			_give_pinghe(sim, f, actor, int(op.target), int(f.card))
		PING_PAY:
			if op.action == MaterialEdit.COMMIT:
				_give_pinghe(sim, f, actor, int(op.target), int(op.materials[0]))
		"dinghan_edit":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, DING)
			var records := _records(sim, actor)
			var card := String(op.effective)
			if card in records:
				records.erase(card)
				_mark(sim, actor, actor, DING, card, 0)
			else:
				records.append(card)
				_mark(sim, actor, actor, DING, card, 1)
			sim._players[actor].b40_dinghan = records
		"shenzhu_branch":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, ZHU)
			var p: Dictionary = sim._players[actor]
			if op.action == "shenzhu_one":
				p.b40_zhu_bonus = shenzhu_bonus(sim, actor) + 1
				p.b40_zhu_turn = sim._turn
				sim._draw(actor, 1)
			else:
				p.b40_zhu_stop = sim._turn
				sim._draw(actor, 3)
