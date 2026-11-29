extends RefCounted
## PC 4.6.1.0: DanLao/JiLei and DuDuan/GongSun.
## Restrictions attach to physical hand materials, not to their view-as form.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Army := preload("res://content/pc_military_identity.gd")
const FRAME := "pc_native_sp_policy"
const ASK := "pc_native_sp_policy_choice"
const DAN := "sp_danlao"
const JI := "sp_jilei"
const DU := "sp_duduan"
const GONG := "sp_gongsun"
const KINDS := {"basic": "基本牌", "trick": "锦囊牌", "equipment": "装备牌"}


static func _new(sim, actor: int, skill: String, phase: String, fields := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": skill, "step": phase, "picked": []}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _kind(sim, id: int) -> String:
	var k := String(C.definition(sim._cards[id].type).get("kind", ""))
	return "trick" if k == "delayed" else "equipment" if k in sim._equip_slots() else k


static func hand_allowed(sim, owner: int, id: int) -> bool:
	if id < 0 or not id in sim._players[owner].hand:
		return true
	var p: Dictionary = sim._players[owner]
	if int(p.get("b70_jilei_turn", -1)) == sim._turn and _kind(sim, id) in p.get("b70_jilei_kinds", []):
		return false
	for pair: Dictionary in sim._v5_state.get("b70_shared_name_locks", []):
		if owner in [int(pair.owner), int(pair.peer)] and String(sim._cards[id].type) == String(pair.card):
			return false
	return true


static func discardables(sim, actor: int, ids: Array) -> Array[int]:
	var result: Array[int] = []
	for id: int in ids:
		if sim._native_sp_discard_allowed(actor, id):
			result.append(id)
	return result


static func turn_open(sim, owner: int) -> void:
	var p: Dictionary = sim._players[owner]
	if int(p.get("b70_opened", -1)) == sim._turn:
		return
	p.b70_opened = sim._turn
	remove_shared(sim, owner)


static func remove_shared(sim, owner: int) -> void:
	if sim._v5_state.has("b70_shared_name_locks"):
		var pairs: Array = sim._v5_state.b70_shared_name_locks
		sim._v5_state.b70_shared_name_locks = pairs.filter(func(pair: Dictionary) -> bool: return int(pair.owner) != owner)


static func _declare_kind(sim, dealer: int, kind: String) -> void:
	var p: Dictionary = sim._players[dealer]
	if int(p.get("b70_jilei_turn", -1)) != sim._turn:
		p.b70_jilei_turn = sim._turn
		p.b70_jilei_kinds = []
	if kind not in p.b70_jilei_kinds:
		p.b70_jilei_kinds.append(kind)


static func after_damage(sim, f: Dictionary) -> bool:
	var actor := int(f.target)
	var dealer := int(f.source)
	if (dealer < 0 or f.get("b70_jilei_seen", false) or not sim._present(dealer)
			or not sim._present(actor) or not sim._has_skill(actor, JI)):
		return false
	f.b70_jilei_seen = true
	_new(sim, actor, JI, "jilei_name", {"target": dealer})
	return true


static func draw_cancel_offer(sim, f: Dictionary) -> bool:
	var targets: Array = f.get("targets", [])
	if targets.size() < 2 or C.definition(f.effect).get("kind", "") not in ["trick", "delayed"]:
		return false
	var seen: Array = f.get("b70_dan_seen", [])
	for seat: int in targets:
		if seat in seen or not sim._present(seat) or not sim._has_skill(seat, DAN):
			continue
		seen.append(seat)
		f.b70_dan_seen = seen
		_new(sim, seat, DAN, "dan_offer", {"card_frame": f})
		return true
	return false


static func skips_target(sim, f: Dictionary, seat: int) -> bool:
	if seat not in f.get("b70_dan_immune", []):
		return false
	sim._emit("card_ineffective", {"actor": f.source, "target": seat, "card": f.effect, "skill": DAN})
	if f.effect == "wugu":
		f.harvest_blocked.append(seat)
	return true


static func du_offer(sim, f: Dictionary, actor: int, position: int) -> bool:
	var dealer := int(f.source)
	var seen: Array = f.get("b70_du_asked", [])
	if (position in seen or not sim._present(dealer) or not sim._present(actor) or not sim._has_skill(actor, DU)
			or int(sim._players[actor].get("b70_du_turn", -1)) == sim._turn or Ledger.he(sim, actor).is_empty()):
		return false
	seen.append(position)
	f.b70_du_asked = seen
	_new(sim, actor, DU, "du_recast", {"target": dealer, "card_frame": f})
	return true


static func play_open(sim, actor: int) -> bool:
	var epoch := int(sim._v5_state.get("b9_phase", 0))
	if (not sim._has_skill(actor, GONG) or int(sim._hero_turn.get("b70_gong_seen", -1)) == epoch
			or Ledger.seats(sim, actor, false).is_empty() or discardables(sim, actor, Ledger.he(sim, actor)).size() < 2):
		return false
	sim._hero_turn.b70_gong_seen = epoch
	_new(sim, actor, GONG, "gong_cost")
	return true


static func _names() -> Array[String]:
	var result: Array[String] = []
	for row: Array in Army.Prints.ROWS:
		var key := String(row[2])
		if key not in result and C.definition(key).get("kind", "") in ["basic", "trick"]:
			result.append(key)
	return result


static func _op(sim, f: Dictionary, action: String, label: String, id := -1, peer := -1) -> Dictionary:
	var row := Ledger.op(sim, f, action, id, peer)
	row.label = label
	return row


static func _card(sim, f: Dictionary, action: String, id: int) -> Dictionary:
	var face: Dictionary = sim._public_card(id)
	var marked: bool = id in f.picked
	var row := _op(sim, f, action,
		"%s%s%s %s" % ["移除 " if marked else "选 ", C.SUITS.get(face.suit, ""), C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))], id)
	row.direct_material = true
	row.selected = marked
	return row


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], optional: bool, hint: String) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	if not sim._present(actor) or (target >= 0 and not sim._present(target)):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"jilei_name":
			for kind: String in KINDS:
				var row := _op(sim, f, "sp_pol_kind", KINDS[kind], -1, target)
				row.kind_name = kind
				row.id += ":" + kind
				opts.append(row)
			_ask(sim, f, actor, opts, true, "鸡肋：声明伤害来源本回合不能用、打出或弃置的手牌类别")
		"dan_offer":
			opts.append(_op(sim, f, "sp_pol_dan", "摸一张牌，此锦囊对你无效"))
			_ask(sim, f, actor, opts, true, "啖酪：是否发动？")
		"du_recast":
			for id: int in Ledger.he(sim, actor):
				opts.append(_card(sim, f, "sp_pol_recast", id))
			_ask(sim, f, actor, opts, true, "度断：可重铸一张牌")
		"du_source":
			opts.append(_op(sim, f, "sp_pol_du_draw", "摸两张牌，并使此杀无效"))
			for id: int in discardables(sim, target, Ledger.he(sim, target)):
				opts.append(_card(sim, f, "sp_pol_du_strip", id))
			_ask(sim, f, target, opts, false, "度断：摸二使杀无效，或弃一张牌使此杀不能被响应")
		"gong_cost":
			for id: int in discardables(sim, actor, Ledger.he(sim, actor)):
				if id in f.picked or f.picked.size() < 2:
					opts.append(_card(sim, f, "sp_pol_pick", id))
			if f.picked.size() == 2:
				opts.append(_op(sim, f, "sp_pol_gong_pay", "确认所选牌"))
			_ask(sim, f, actor, opts, true, "共损：选两张要弃置的牌")
		"gong_peer":
			for seat: int in Ledger.seats(sim, actor, false):
				opts.append(_op(sim, f, "sp_pol_gong_peer", String(sim._hero_profile(sim._players[seat].hero).name), -1, seat))
			_ask(sim, f, actor, opts, true, "共损：选择与你共同受限的角色")
		"gong_name":
			for key: String in _names():
				var row := _op(sim, f, "sp_pol_gong_name", C.card_name(key), -1, target)
				row.id += ":" + key
				row.card_name = key
				opts.append(row)
			_ask(sim, f, actor, opts, true, "共损：声明一种基本牌或普通锦囊牌的牌名")


static func _recast(sim, actor: int, id: int, key: String) -> void:
	var recover: bool = sim._take(actor, id, true)
	sim._to_discard(id)
	if recover:
		sim._heal(actor, actor, "baiyin")
	sim._emit("recast", {"actor": actor, "skill": key, "card": sim._cards[id].type, "shown": sim._public_card(id)})
	sim._draw(actor, 1)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var id := int(op.card)
	var peer := int(f.target)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_pol_kind":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, JI)
			_declare_kind(sim, peer, String(op.kind_name))
			sim._emit("card_restriction", {"actor": actor, "target": peer, "skill": JI, "category": op.kind_name})
		"sp_pol_dan":
			sim._frames.pop_back()
			var immune: Array = f.card_frame.get("b70_dan_immune", [])
			immune.append(actor)
			f.card_frame.b70_dan_immune = immune
			Ledger.skill(sim, actor, DAN)
			sim._draw(actor, 1)
		"sp_pol_recast":
			f.step = "du_source"
			sim._players[actor].b70_du_turn = sim._turn
			Ledger.skill(sim, actor, DU)
			_recast(sim, actor, id, DU)
		"sp_pol_du_draw", "sp_pol_du_strip":
			sim._frames.pop_back()
			if op.action == "sp_pol_du_draw":
				f.card_frame.b70_du_canceled = true
				sim._draw(actor, 2)
				sim._emit("card_ineffective", {"actor": actor, "target": f.source, "card": "sha", "skill": DU, "whole_card": true})
			else:
				f.card_frame.v4_no_response = true
				sim._discard_held(actor, id, DU)
		"sp_pol_pick":
			if id in f.picked:
				f.picked.erase(id)
			else:
				f.picked.append(id)
		"sp_pol_gong_pay":
			f.step = "gong_peer"
		"sp_pol_gong_peer":
			f.target = int(op.target)
			f.step = "gong_name"
		"sp_pol_gong_name":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, GONG)
			sim._native_move_begin()
			for cost: int in f.picked:
				sim._discard_held(actor, cost, GONG)
			sim._native_move_end()
			var locks: Array = sim._v5_state.get("b70_shared_name_locks", [])
			locks.append({"owner": actor, "peer": peer, "card": String(op.card_name)})
			sim._v5_state.b70_shared_name_locks = locks
			sim._emit("card_restriction", {"actor": actor, "target": peer, "skill": GONG, "card": op.card_name})
