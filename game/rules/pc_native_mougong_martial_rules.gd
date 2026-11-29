extends RefCounted
## Native PC 1217/1218, 1238/1239 and 1258/1259 (identity parameters).
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "pc_native_mougong_martial"
const ASK := "pc_native_mougong_martial_choice"
const PLAY := "pc_native_mougong_martial_play"
const WU := "mou_wusheng"
const JUE := "mou_yijue"
const XIAN := "mou_xianzhen"
const JIN := "mou_jinjiu"
const YI := "mou_yicong"
const QIAO := "mou_qiaomeng"
const PILE := "mou_hu"


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _play(sim, actor: int) -> bool:
	return sim._active == actor and sim._phase == "play"


static func _frame(sim, actor: int, skill: String, stage: String, target := -1) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": target, "effect": skill, "step": stage})


static func _assigned(sim, actor: int, stamp: String, key: String) -> int:
	var p: Dictionary = sim._players[actor]
	return int(p.get(key, -1)) if _play(sim, actor) and int(p.get(stamp, -1)) == _phase(sim) else -1


static func _wusheng_target(sim, actor: int) -> int:
	return _assigned(sim, actor, "b26_ws_phase", "b26_ws_target")


static func xianzhen_target(sim, actor: int) -> int:
	return _assigned(sim, actor, "b26_xian_phase", "b26_xian_target")


static func _wusheng_peers(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return seat != sim._lord)


static func play_open(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, WU)
			or int(sim._players[actor].get("b26_ws_phase", -1)) == _phase(sim)):
		return false
	sim._players[actor].b26_ws_phase = _phase(sim)
	sim._players[actor].b26_ws_target = -1
	sim._players[actor].b26_ws_casts = 0
	if _wusheng_peers(sim, actor).is_empty():
		return false
	_frame(sim, actor, WU, "ws_target")
	return true


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if not sim._has_skill(actor, XIAN) or int(sim._players[actor].get("b26_xian_phase", -1)) == _phase(sim):
		return
	var hp := int(sim._players[actor].hp)
	for peer: int in Ledger.seats(sim, actor, false):
		if int(sim._players[peer].hp) < hp:
			opts.append(sim._opt(PLAY, -1, peer, XIAN, XIAN))


static func mark_xian(sim, actor: int, peer: int) -> void:
	var p: Dictionary = sim._players[actor]
	p.b26_xian_phase = _phase(sim)
	p.b26_xian_target = peer
	sim._emit("skill", {"actor": actor, "target": peer, "skill": XIAN})


static func sha_marked(sim, actor: int, target: int) -> bool:
	return target >= 0 and _wusheng_target(sim, actor) == target


static func sha_forbidden(sim, actor: int, target: int) -> bool:
	return sha_marked(sim, actor, target) and int(sim._players[actor].get("b26_ws_casts", 0)) >= 3


static func extra_sha(sim, actor: int, target: int) -> bool:
	return sha_marked(sim, actor, target) and not sha_forbidden(sim, actor, target)


static func range_exempt(sim, actor: int, target: int, effect: String) -> bool:
	return target >= 0 and (xianzhen_target(sim, actor) == target or (effect == "sha" and sha_marked(sim, actor, target)))


static func declare_sha(sim, f: Dictionary, target: int) -> void:
	var actor := int(f.source)
	var index := int(f.declare_index)
	if not sha_marked(sim, actor, target) or not sim._present(actor) or not sim._present(target) or int(f.get("b26_ws_notified", -1)) == index:
		return
	f.b26_ws_notified = index
	f.b26_ws_counted_target = target
	sim._emit("skill", {"actor": actor, "target": target, "skill": WU})
	sim._draw(actor, 2)


static func finish_sha(sim, f: Dictionary) -> void:
	if not f.has("b26_ws_counted_target"):
		return
	var actor := int(f.source)
	if sha_marked(sim, actor, int(f.b26_ws_counted_target)):
		var p: Dictionary = sim._players[actor]
		p.b26_ws_casts = int(p.get("b26_ws_casts", 0)) + 1


static func form(sim, actor: int, id: int, effect: String) -> String:
	if effect != "sha":
		return ""
	if sim._cards[id].type == "jiu" and sim._has_skill(actor, JIN):
		return JIN
	return WU if sim._native_is_real_use_hand(actor, id) and sim._has_skill(actor, WU) else ""


static func material_form_allowed(sim, actor: int, id: int, effect: String) -> bool:
	return id < 0 or sim._cards[id].type != "jiu" or effect == "sha" or not sim._has_skill(actor, JIN)


static func wine_allowed(sim, actor: int) -> bool:
	if sim._has_skill(actor, JIN):
		return false
	var active := int(sim._active)
	return active < 0 or active == actor or not sim._present(active) or not sim._has_skill(active, JIN)


static func wine_damage(sim, f: Dictionary, amount: int) -> int:
	if (amount <= 0 or f.effect != "sha" or int(f.get("wine_boost", 0)) <= 0 and not f.get("b26_chain_wine", false)
			or not sim._has_skill(int(f.target), JIN)):
		return amount
	if amount != 1 and not f.get("b26_jin_announced", false):
		f.b26_jin_announced = true
		Ledger.skill(sim, int(f.target), JIN)
	return 1


static func compare_face(sim, opponent: int, face: Dictionary) -> Dictionary:
	if face.type != "jiu" or not sim._has_skill(opponent, JIN):
		return face
	var adjusted := face.duplicate()
	adjusted.printed_rank = int(face.rank)
	adjusted.rank = 1
	return adjusted


static func xian_won(sim, f: Dictionary, target: int) -> void:
	var owner := int(f.source)
	var armor: Array = f.get("b26_xian_ignore", [])
	if not armor.has(target):
		armor.append(target)
	f.b26_xian_ignore = armor
	if f.get("b26_sha_counted", false):
		f.b26_sha_counted = false
		sim._sha_used = maxi(0, int(sim._sha_used) - 1)
	if int(sim._players[owner].get("b26_xian_damage_turn", -1)) != sim._turn and sim._present(target):
		sim._players[owner].b26_xian_damage_turn = sim._turn
		sim._new_frame("damage", {"source": owner, "target": target, "material": -1, "effect": XIAN, "amount": 1})


static func xian_claim(sim, actor: int, id: int) -> void:
	if sim._present(actor) and sim._cards[id].type == "sha" and sim._discard.has(id):
		sim._discard.erase(id)
		sim._gain_hand(actor, id, XIAN)
		sim._emit("skill_gain", {"actor": actor, "skill": XIAN, "amount": 1, "shown": sim._public_card(id)})
		CV.after_gain(sim, actor, 1)


static func prevent_lethal(sim, f: Dictionary, amount: int) -> bool:
	var actor := int(f.source)
	var target := int(f.target)
	if (actor < 0 or actor != sim._active or actor == target or not sim._present(actor)
			or not sim._has_skill(actor, JUE) or amount - int(sim._players[target].get("b4_shield", 0)) < int(sim._players[target].hp)):
		return false
	var p: Dictionary = sim._players[actor]
	var prevented: Dictionary = p.get("b26_jue_prevented", {})
	if prevented.has(target):
		return false
	prevented[target] = sim._turn
	p.b26_jue_prevented = prevented
	sim._emit("skill", {"actor": actor, "target": target, "skill": JUE})
	sim._emit("damage_prevented", {"actor": actor, "target": target, "card": f.effect, "skill": JUE, "amount": amount})
	return true


static func excluded(sim, f: Dictionary, target: int) -> bool:
	if target < 0 or f.get("delay_resolution", false) or int(f.source) < 0:
		return false
	var actor := int(f.source)
	var saved: Dictionary = sim._players[actor].get("b26_jue_prevented", {})
	if int(saved.get(target, -1)) != sim._turn:
		return false
	sim._emit("card_ineffective", {"actor": actor, "target": target, "card": f.effect, "skill": JUE})
	return true


static func round_open(sim) -> bool:
	if int(sim._v5_state.get("b26_yicong_round", -1)) == sim._round:
		return false
	var holders := Ledger.seats(sim, sim._active).filter(func(seat: int) -> bool: return sim._has_skill(seat, YI))
	if holders.is_empty():
		return false
	for seat: int in holders:
		var p: Dictionary = sim._players[seat]
		if int(p.get("b26_yi_offered", -1)) != sim._round:
			p.b26_yi_offered = sim._round
			if int(p.get("charge", 0)) > 0:
				_frame(sim, seat, YI, "yi_charge")
				return true
	sim._v5_state.b26_yicong_round = sim._round
	return false


static func distance_delta(sim, source: int, target: int) -> int:
	var outgoing: Dictionary = sim._players[source]
	var to: Dictionary = sim._players[target]
	return int(int(to.get("b26_yi_round", -1)) == sim._round and to.get("b26_yi_direction") == "defense") \
		- int(int(outgoing.get("b26_yi_round", -1)) == sim._round and outgoing.get("b26_yi_direction") == "offense")


static func is_hu(sim, actor: int, id: int) -> bool:
	return Ledger.pile(sim, actor, PILE).has(id)


static func add_hand(sim, actor: int, ids: Array[int]) -> void:
	if sim._has_skill(actor, YI):
		for id: int in Ledger.pile(sim, actor, PILE):
			if not ids.has(id):
				ids.append(id)


static func _fill_hu(sim, actor: int, f: Dictionary, direction: String) -> void:
	var p: Dictionary = sim._players[actor]
	p.b26_yi_round = sim._round
	p.b26_yi_direction = direction
	sim._emit("skill", {"actor": actor, "skill": YI, "direction": direction, "amount": int(f.amount)})
	sim._native_mou_charge(actor, -int(f.amount), YI)
	var hu := Ledger.pile(sim, actor, PILE)
	var wanted: String = "sha" if direction == "offense" else "shan"
	var count := mini(int(f.amount), maxi(0, 4 - hu.size()))
	var placed: Array[Dictionary] = []
	for id: int in sim._deck.duplicate():
		if count <= 0:
			break
		if sim._cards[id].type != wanted:
			continue
		sim._deck.erase(id)
		hu.append(id)
		placed.append(sim._public_card(id))
		count -= 1
	if not placed.is_empty():
		Ledger._assign(sim, actor, PILE, hu)
		sim._emit("skill_pile", {"actor": actor, "skill": YI, "pile": PILE, "cards": placed, "amount": placed.size()})


static func after_damage(sim, f: Dictionary) -> bool:
	if f.get("b26_qiao_checked", false) or f.effect != "sha" or int(f.source) < 0:
		return false
	var actor := int(f.source)
	var target := int(f.target)
	if not sim._present(actor) or not sim._has_skill(actor, QIAO) or not sim._has_skill(actor, YI, true):
		return false
	f.b26_qiao_checked = true
	var p: Dictionary = sim._players[actor]
	if ((not sim._present(target) or sim._zone_choices(target, true, actor).is_empty())
			and int(p.get("charge", 0)) >= int(p.get("charge_cap", 0))):
		return false
	_frame(sim, actor, QIAO, "qiao_mode", target)
	return true


static func project(sim, actor: int, state: Dictionary) -> void:
	var p: Dictionary = sim._players[actor]
	var aim := _wusheng_target(sim, actor)
	var xian := xianzhen_target(sim, actor)
	if aim >= 0:
		state.wusheng_target = aim
		state.wusheng_casts = int(p.b26_ws_casts)
	if xian >= 0:
		state.xianzhen_target = xian
	if int(p.get("b26_yi_round", -1)) == sim._round:
		state.yicong_direction = p.b26_yi_direction


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"ws_target":
			opts = Ledger._peers(sim, f, _wusheng_peers(sim, actor))
		"yi_charge":
			for amount in range(1, int(sim._players[actor].get("charge", 0)) + 1):
				var op: Dictionary = sim._opt("yi_amount", -1, -1, str(amount), YI)
				op.amount = amount
				op.label = "消耗%d点" % amount
				opts.append(op)
		"yi_direction":
			for direction: String in ["offense", "defense"]:
				var op: Dictionary = sim._opt("yi_direction", -1, -1, direction, YI)
				op.label = "进攻：距离－1，置入杀" if direction == "offense" else "防守：来向距离＋1，置入闪"
				opts.append(op)
		"qiao_mode":
			if sim._present(target) and not sim._zone_choices(target, true, actor).is_empty():
				var op: Dictionary = Ledger.op(sim, f, "qiao_discard", -1, target)
				op.label = "弃其一张牌并摸一张牌"
				opts.append(op)
			if int(sim._players[actor].get("charge", 0)) < int(sim._players[actor].get("charge_cap", 0)):
				var op: Dictionary = Ledger.op(sim, f, "qiao_charge")
				op.label = "获得3点蓄力"
				opts.append(op)
		"qiao_pick":
			opts = sim._zone_choices(target, true, actor) if sim._present(target) else []
	Ledger.ask(sim, f, actor, opts, f.step != "qiao_pick", ASK)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"ws_target":
			sim._players[actor].b26_ws_target = int(op.target)
			sim._emit("skill", {"actor": actor, "target": op.target, "skill": WU})
			sim._frames.pop_back()
		"yi_charge":
			f.amount = int(op.amount)
			f.step = "yi_direction"
		"yi_direction":
			_fill_hu(sim, actor, f, String(op.effective))
			sim._frames.pop_back()
		"qiao_mode":
			sim._emit("skill", {"actor": actor, "target": f.target, "skill": QIAO})
			if op.action == "qiao_charge":
				sim._native_mou_charge(actor, 3, QIAO)
				sim._frames.pop_back()
			else:
				f.step = "qiao_pick"
		"qiao_pick":
			sim._frames.pop_back()
			if sim._remove_zone_card(int(f.target), op, QIAO, actor) >= 0:
				sim._draw(actor, 1)
