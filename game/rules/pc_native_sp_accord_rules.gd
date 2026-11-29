extends RefCounted
## PC 4.6.1.0: DanQi / NuZhan, ZhengJian / GaoYuan and XueWei / LieChi.
## Public recommendations and owner-only protection are independent links.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const NativeTurn := preload("res://rules/pc_native_turn_rules.gd")
const Vital := preload("res://rules/pc_native_reaction_rules.gd")
const FRAME := "pc_native_sp_accord"
const ASK := "pc_native_sp_accord_choice"
const DAN := "sp_danqi"
const NU := "sp_nuzhan"
const ZHENG := "sp_zhengjian"
const GAO := "sp_gaoyuan"
const XUE := "sp_xuewei"
const LIE := "sp_liechi"
const LIU_BEI := ["刘备", "界刘备", "神刘备", "谋刘备", "起刘备"]


static func _new(sim, actor: int, ability: String, stage: String, fields := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": ability, "step": stage}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _recommendation(sim, owner: int) -> Dictionary:
	return sim._players[owner].get("b60_zhengjian", {})


static func _recommenders(sim, target: int) -> Array[int]:
	return Ledger.seats(sim, sim._active).filter(func(seat: int) -> bool: return int(_recommendation(sim, seat).get("seat", -1)) == target)


static func project(sim, seat: int, state: Dictionary, owned: bool) -> void:
	var labels := _recommenders(sim, seat)
	if not labels.is_empty():
		state.zhengjian_from = labels
	var protected := int(sim._players[seat].get("b60_xuewei_peer", -1))
	if owned and protected >= 0 and sim._present(protected):
		state.xuewei_peer = protected


static func turn_open(sim, owner: int) -> void:
	if int(sim._v5_state.get("b60_turn_open", -1)) == sim._turn:
		return
	sim._v5_state.b60_turn_open = sim._turn
	var rec := _recommendation(sim, owner)
	sim._players[owner].erase("b60_xuewei_peer")
	sim._players[owner].erase("b60_zhengjian")
	var peer := int(rec.get("seat", -1))
	if peer >= 0 and sim._present(peer):
		var amount := mini(int(rec.count), mini(int(sim._players[peer].max_hp), 5))
		if amount > 0:
			Ledger.skill(sim, owner, ZHENG)
			sim._draw(peer, amount)


static func prepare(sim, owner: int) -> bool:
	if not sim._present(owner):
		return false
	var p: Dictionary = sim._players[owner]
	if (sim._has_skill(owner, DAN) and not p.get("awoke_" + DAN, false) and p.hand.size() > int(p.hp)
			and not String(sim._hero_profile(sim._players[sim._lord].hero).name) in LIU_BEI):
		p["awoke_" + DAN] = true
		Ledger.skill(sim, owner, DAN)
		Vital._vital_loss(sim, owner, DAN)
		if sim._present(owner):
			NativeTurn.add_skill(sim, owner, "mashu", DAN)
			NativeTurn.add_skill(sim, owner, NU, DAN)
		return true
	if sim._has_skill(owner, XUE) and not sim._hero_turn.get("b60_xuewei_seen", false) and not Ledger.seats(sim, owner, false).is_empty():
		sim._hero_turn.b60_xuewei_seen = true
		_new(sim, owner, XUE, "guard")
		return true
	return false


static func _converted_kind(sim, actor: int, id: int, form: String) -> String:
	if id < 0 or form.is_empty() or not sim._has_skill(actor, NU) or sim._cards[id].type == "sha":
		return ""
	var kind := String(C.definition(sim._cards[id].type).kind)
	return "equip" if kind in sim._equip_slots() else kind


static func sha_free(sim, actor: int, id: int, form: String) -> bool:
	return _converted_kind(sim, actor, id, form) in ["trick", "delayed"]


static func sha_damage(sim, actor: int, cards: Array, form: String) -> int:
	if cards.size() != 1 or _converted_kind(sim, actor, int(cards[0]), form) != "equip":
		return 0
	Ledger.skill(sim, actor, NU)
	return 1


static func observe(sim, kind: String, event: Dictionary) -> void:
	if kind not in ["use", "respond"]:
		return
	var actor := int(event.get("actor", -1))
	for source: int in _recommenders(sim, actor):
		var rec := _recommendation(sim, source)
		rec.count = int(rec.count) + 1


static func end_phase(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, ZHENG) or sim._hero_turn.get("b60_zhengjian_seen", false)
			or sim._hero_turn.get("turned_skip", false)):
		return false
	sim._hero_turn.b60_zhengjian_seen = true
	_new(sim, actor, ZHENG, "recommend")
	return true


static func redirect_options(sim, owner: int, f: Dictionary) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	if not sim._has_skill(owner, GAO):
		return opts
	var sender := int(f.source)
	for peer: int in Ledger.seats(sim, owner, false):
		if peer == sender or _recommenders(sim, peer).is_empty() or not sim._native_target_allowed(sender, peer, "sha", bool(f.get("black", false))):
			continue
		if sim._has_skill(peer, "kongcheng") and sim._players[peer].hand.is_empty():
			continue
		for id: int in sim._native_sp_discard_cards(owner, Ledger.he(sim, owner)):
			opts.append(sim._opt("redirect", id, peer, "sha", GAO))
	return opts


static func protect(sim, f: Dictionary, amount: int) -> bool:
	if amount <= 0:
		return false
	var protected := int(f.target)
	for owner: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[owner]
		if int(p.get("b60_xuewei_peer", -1)) != protected or not sim._has_skill(owner, XUE):
			continue
		p.erase("b60_xuewei_peer")
		var from := int(f.source)
		var nature := String(f.get("nature", ""))
		Ledger.skill(sim, owner, XUE)
		sim._emit("damage_prevented", {"actor": from, "target": protected, "amount": amount, "skill": XUE})
		sim._frames.pop_back()
		_new(sim, owner, XUE, "retaliate", {"target": from, "amount": amount, "nature": nature})
		var moved := {"source": from, "target": owner, "effect": f.effect, "material": int(f.material),
			"amount": amount, "nature": nature, "hero_damage_transfer": true, "b60_guarded": true}
		if f.has("materials"):
			moved.materials = f.materials.duplicate()
		if f.has("chain_from"):
			moved.chain_from = f.chain_from
		sim._new_frame("damage", moved)
		return true
	return false


static func dying(sim, f: Dictionary) -> bool:
	var target := int(f.target)
	var from := int(f.source)
	if (f.get("b60_lie_seen", false) or from < 0 or not sim._present(from)
			or not sim._has_skill(target, LIE) or Ledger.he(sim, from).is_empty()):
		return false
	f.b60_lie_seen = true
	Ledger.skill(sim, target, LIE)
	_new(sim, target, LIE, "discard", {"target": from})
	return true


static func _op(sim, f: Dictionary, action: String, label: String, id := -1, peer := -1) -> Dictionary:
	var op := Ledger.op(sim, f, action, id, peer)
	op.label = label
	return op


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var target := int(f.target)
	var opts: Array[Dictionary] = []
	if not sim._present(owner):
		sim._frames.pop_back()
		return
	match String(f.step):
		"retaliate":
			sim._frames.pop_back()
			if target >= 0 and sim._present(target):
				sim._new_frame("damage", {"source": owner, "target": target, "effect": XUE, "material": -1,
					"amount": int(f.amount), "nature": String(f.nature), "b60_guarded": true})
		"discard":
			if not sim._present(target):
				sim._frames.pop_back()
				return
			for id: int in sim._native_sp_discard_cards(target, Ledger.he(sim, target)):
				var face: Dictionary = sim._public_card(id)
				var row := _op(sim, f, "sp_acc_lie", C.card_name(face.type, face.get("nature", "")), id)
				row.direct_material = true
				opts.append(row)
			Ledger.ask(sim, f, target, opts, false, ASK)
			if not sim._choice.is_empty():
				sim._choice.hint = "烈斥：弃置一张牌"
		"guard", "recommend":
			for peer: int in Ledger.seats(sim, owner, f.step == "recommend"):
				opts.append(_op(sim, f, "sp_acc_peer", String(sim._hero_profile(sim._players[peer].hero).name), -1, peer))
			Ledger.ask(sim, f, owner, opts, f.step == "guard", ASK)
			if not sim._choice.is_empty():
				sim._choice.hint = "血卫：选择一名其他角色（仅自己可见）" if f.step == "guard" else "诤荐：选择一名角色获得标记"


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	sim._frames.pop_back()
	match String(op.action):
		"sp_acc_peer":
			var peer := int(op.target)
			if f.effect == XUE:
				sim._players[actor].b60_xuewei_peer = peer
				# Do not put the target of the private mark into a public event.
				Ledger.skill(sim, actor, XUE)
			else:
				sim._players[actor].b60_zhengjian = {"seat": peer, "count": 0}
				sim._emit("skill", {"actor": actor, "target": peer, "skill": ZHENG})
		"sp_acc_lie":
			sim._discard_held(actor, int(op.card), LIE)
