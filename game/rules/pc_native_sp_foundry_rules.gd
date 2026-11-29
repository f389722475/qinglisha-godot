extends RefCounted
## 791 张奋 and 822 友徐庶. Generated equipment is not inserted into the deck.
const C := preload("res://content/identity_catalog.gd")
const AE := preload("res://rules/pc_advanced_equipment_rules.gd")
const A := C.Advanced
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const QU := "sp_quchong"
const XUN := "sp_xunjie"
const XIA := "you_xiaxing"
const QI := "you_qihui"
const GONG := "you_gongli_xushu" # not an active effect in shenfen mode
const EQUIP_SPELLS := {"ae_jinji": 1291, "ae_shouyu": 1292}
const JUDGE := "sp_xunjie_red"
const FRAME := "b85_foundry"
const ASK := "pc_native_sp_foundry_choice"
const KINDS := ["basic", "trick", "equip"]
const LABELS := {"basic": "基本", "trick": "锦囊", "equip": "装备"}


static func _marks(sim, seat: int) -> Array:
	var p: Dictionary = sim._players[seat]
	if not p.has("b85_marks"):
		p.b85_marks = []
	return p.b85_marks


static func project(sim, actor: int, state: Dictionary) -> void:
	var p: Dictionary = sim._players[actor]
	if sim._has_skill(actor, QU):
		state.forged_vehicles = int(p.get("ae_built", 0))
		state.forge_points = int(p.get("ae_forge_points", 0))
	if not p.get("b85_marks", []).is_empty():
		state.qihui_marks = p.b85_marks.duplicate()
	if quota_free(sim, actor):
		state.qihui_free_use = true
	var equipment := int(p.weapon)
	if equipment >= 0 and EQUIP_SPELLS.has(sim._cards[equipment].type):
		state.vehicle_spell = EQUIP_SPELLS[sim._cards[equipment].type]


static func quota_free(sim, actor: int) -> bool:
	return actor >= 0 and actor < sim._players.size() and bool(sim._players[actor].get("b85_free", false))


static func bucket(name: String) -> String:
	var kind := String(C.definition(name).get("kind", ""))
	if kind in ["basic", "trick"]:
		return kind
	if kind == "delayed":
		return "trick"
	return "equip" if kind in ["weapon", "armor", "offensive_mount", "defensive_mount", "treasure"] else ""


static func _queue(sim, seat: int, kind: String, id := -1) -> void:
	var pending: Array = sim._v5_state.get("b85_queue", [])
	pending.append({"source": seat, "effect": kind, "target": -1, "step": "marks" if kind == QI else "take", "card": id})
	sim._v5_state.b85_queue = pending


static func observe(sim, kind: String, event: Dictionary) -> void:
	var name := String(event.get("card", ""))
	if kind != "use" and not (kind == "respond" and name in ["shan", "jiu", "tao", "wuxie"]):
		return
	var seat := int(event.get("actor", -1))
	if seat < 0 or seat >= sim._players.size() or not sim._present(seat):
		return
	if quota_free(sim, seat):
		if kind == "use" and not sim._frames.is_empty():
			var f: Dictionary = sim._frames.back()
			if f.kind == "card" and int(f.source) == seat and f.effect == name:
				f.b7_no_count = true
		sim._players[seat].erase("b85_free")
	if not sim._has_skill(seat, QI):
		return
	var category := bucket(name)
	var marks := _marks(sim, seat)
	if category.is_empty() or category in marks:
		return
	marks.append(category)
	Ledger.skill(sim, seat, QI)
	if marks.size() >= 3:
		_queue(sim, seat, QI)


static func setup(sim) -> bool:
	for seat in range(sim._seat_count):
		var p: Dictionary = sim._players[seat]
		if p.get("b85_xia_setup", false) or not sim._present(seat) or not sim._has_skill(seat, XIA):
			continue
		p.b85_xia_setup = true
		var id: int = sim._new_physical_card(["spade", 9, A.XUAN])
		sim._gain_hand(seat, id, XIA)
		Ledger.skill(sim, seat, XIA)
		if not sim._native_area_closed(seat, "weapon") and sim._native_target_allowed(seat, seat, A.XUAN):
			sim._play_card(seat, seat, id, A.XUAN, "")
		return true
	return false


static func note_discard(sim, id: int) -> void:
	if sim._cards[id].type != A.XUAN:
		return
	for seat: int in Ledger.seats(sim, sim._active):
		if sim._has_skill(seat, XIA) and _marks(sim, seat).size() >= 2:
			_queue(sim, seat, XIA, id)


static func flush(sim) -> bool:
	var pending: Array = sim._v5_state.get("b85_queue", [])
	while not pending.is_empty():
		var item: Dictionary = pending.pop_front()
		var actor := int(item.source)
		if not sim._present(actor) or not sim._has_skill(actor, String(item.effect)):
			continue
		if item.effect == XIA and (item.card not in sim._discard or _marks(sim, actor).size() < 2):
			continue
		if item.effect == QI and _marks(sim, actor).size() < 3:
			continue
		sim._new_frame(FRAME, item)
		return true
	return false


static func foundry(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, QU):
		return false
	var epoch := int(sim._v5_state.get("b9_phase", 0))
	if int(sim._hero_turn.get("b85_foundry_epoch", -1)) == epoch:
		return false
	sim._hero_turn.b85_foundry_epoch = epoch
	AE.begin_foundry(sim, actor, true)
	return not sim._choice.is_empty()


static func before_damage(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	var peer := int(f.target)
	if (source < 0 or not sim._present(source) or not sim._has_skill(peer, XUN)
			or int(sim._players[source].hp) <= int(sim._players[peer].hp) or f.get("b85_xun_seen", false)):
		return false
	f.b85_xun_seen = true
	for seat: int in Ledger.seats(sim, peer):
		var id := int(sim._players[seat].weapon)
		if id >= 0 and int(sim._cards[id].get("b85_maker", -1)) == peer:
			return false
	if sim._deck.is_empty() and sim._discard.is_empty():
		return false
	Ledger.skill(sim, peer, XUN)
	sim._begin_variant_judge(peer, JUDGE)
	return true


static func judged(sim, f: Dictionary, actor: int, id: int, taken: bool) -> void:
	if id < 0:
		return
	var face := Wu.face(sim, actor, id, true)
	sim._emit("judge", {"actor": actor, "effect": XUN, "shown": face})
	if C.is_red(String(face.suit)):
		f.b80_jie_points = maxi(0, int(f.b80_jie_points) - 1)
		f.b85_preventer = XUN
	if not taken:
		sim._to_discard(id, String(face.suit), true)


static func _option(sim, f: Dictionary, action: String, label: String, suffix := "") -> Dictionary:
	var op: Dictionary = Ledger.op(sim, f, action)
	op.label = label
	if not suffix.is_empty():
		op.id += ":" + suffix
		op.mark = suffix
	return op


static func step(sim, f: Dictionary) -> void:
	var seat := int(f.source)
	if not sim._present(seat) or (f.effect == XIA and f.card not in sim._discard):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	var hint := ""
	match f.step:
		"take":
			opts.append(_option(sim, f, "pay_xia", "移除两项启诲，取回玄剑"))
			opts.append(sim._opt("pass"))
			hint = "侠行 · 是否从弃牌堆取回玄剑？"
		"marks":
			var marks := _marks(sim, seat)
			if marks.size() < 2:
				sim._frames.pop_back()
				return
			for spare: String in (marks if marks.size() > 2 else ["none"]):
				opts.append(_option(sim, f, "pay_marks", "全部移除" if spare == "none" else "保留%s标记" % LABELS[spare], spare))
			hint = "选择移除两项启诲标记"
		"benefit":
			if sim._can_recover(seat):
				opts.append(_option(sim, f, "qi_heal", "回复1点体力"))
			opts.append(_option(sim, f, "qi_draw", "摸两张牌"))
			opts.append(_option(sim, f, "qi_free", "下一张牌无次数限制且不计次数"))
			hint = "启诲 · 选择一项"
	Ledger.ask(sim, f, seat, opts, false, ASK)
	sim._choice.hint = hint


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	match String(op.action):
		"pay_xia":
			f.step = "marks"
		"pay_marks":
			var marks := _marks(sim, actor)
			for key: String in marks.duplicate():
				if key != op.mark:
					marks.erase(key)
			if f.effect == XIA:
				sim._frames.pop_back()
				Ledger.skill(sim, actor, XIA)
				sim._discard.erase(int(f.card))
				sim._gain_hand(actor, int(f.card), XIA)
			else:
				f.step = "benefit"
		_:
			sim._frames.pop_back()
			if op.action == "qi_draw":
				var drawn: Array[int] = []
				sim._draw(actor, 2, drawn, QI)
			elif op.action == "qi_heal":
				sim._heal(actor, actor, QI)
			elif op.action == "qi_free":
				sim._players[actor].b85_free = true
