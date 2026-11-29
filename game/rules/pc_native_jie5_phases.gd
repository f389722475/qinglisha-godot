extends RefCounted
## 11175 节钺、11209 将驰、11213 宗室、11198 治严。阶段限次不等于回合限次。
const F := preload("res://rules/pc_native_batch04_choices.gd")
const G := preload("res://rules/pc_native_batch04_gifts.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const FRAME := "b5_jie_phase_choice"
const ASK := "pc_native_yj5_phase_choice"
const PLAY := "pc_native_yj5_phase_play"
const JIE := "jie5_jieyue"
const JIANG := "jie5_jiangchi"
const ZONG := "jie5_zongshi"
const ZHI := "xing5_zhiyan"
const JING := "jie5_jingce"


static func prepare(sim, a: int) -> void:
	var p: Dictionary = sim._players[a]
	if not sim._has_skill(a, ZONG) or p.get("b5_zong_checked", -1) == F.epoch(sim):return
	p.b5_zong_checked = F.epoch(sim)
	if p.hand.size() > int(p.hp):
		p.b5_zong_turn = sim._turn
		L.skill(sim, a, ZONG)


static func unlimited(sim, a: int) -> bool:
	return a == sim._active and a >= 0 and sim._players[a].get("b5_zong_turn", -1) == sim._turn


static func mode(sim, a: int) -> int:
	if a < 0 or a != sim._active or sim._phase != "play":return 0
	var p: Dictionary = sim._players[a]
	return int(p.get("b5_jiang_mode", 0)) if p.get("b5_jiang_epoch", -1) == F.epoch(sim) else 0


static func bars_other(sim, a: int, t: int) -> bool:
	return a >= 0 and t >= 0 and t != a and a == sim._active and sim._phase == "play" and sim._hero_turn.get("b5_zhi_fill", -1) == F.epoch(sim)


static func play_open(sim, a: int) -> bool:
	if not sim._has_skill(a, JIANG) or sim._hero_turn.get("b5_jiang_offer", -1) == F.epoch(sim):return false
	sim._hero_turn.b5_jiang_offer = F.epoch(sim)
	F.start(sim, FRAME, a, JIANG, "stride")
	return true


# Counts physical cards placed in discard because of play/use, not uses, targets, replacements or costs.
static func observe_jing(sim, kind: String, event: Dictionary) -> void:
	if sim._hero_turn.is_empty():return
	var pending: Dictionary = sim._hero_turn.get("b5_jing_pending", {})
	for face: Dictionary in sim._revealed_materials(event):
		var id := int(face.get("id", -1))
		if id < 0:continue
		if id in sim._ordering:
			pending[id] = true
		elif kind == "respond" and id in sim._discard:
			# _respond puts an ordinary Dodge/Duel reply in discard before publishing it.
			sim._hero_turn.b5_jing_total = int(sim._hero_turn.get("b5_jing_total", 0)) + 1
			pending.erase(id)
	if not pending.is_empty():sim._hero_turn.b5_jing_pending = pending

static func leave_ordering(sim, id: int, counted: bool) -> void:
	var pending: Dictionary = sim._hero_turn.get("b5_jing_pending", {})
	if pending.erase(id) and counted:
		sim._hero_turn.b5_jing_total = int(sim._hero_turn.get("b5_jing_total", 0)) + 1

static func end_phase(sim, a: int) -> bool:
	if sim._has_skill(a, JING) and sim._hero_turn.get("b5_jing_offer", -1) != F.epoch(sim):
		sim._hero_turn.b5_jing_offer = F.epoch(sim)
		if int(sim._hero_turn.get("b5_jing_total", 0)) >= int(sim._players[a].hp):
			F.start(sim, FRAME, a, JING, "tally")
			return true
	if not sim._has_skill(a, JIE) or sim._hero_turn.get("b5_jie_offer", -1) == F.epoch(sim):return false
	sim._hero_turn.b5_jie_offer = F.epoch(sim)
	if G.transferable(sim, a).is_empty() or L.seats(sim, a, false).is_empty():return false
	F.start(sim, FRAME, a, JIE, "gift")
	return true


static func _excess(sim, a: int) -> int:
	return maxi(0, sim._players[a].hand.size() - int(sim._players[a].hp))


static func _can_give(sim, a: int) -> bool:
	var n := _excess(sim, a)
	return n > 0 and sim._hero_turn.get("b5_zhi_give", -1) != F.epoch(sim) and G.transferable(sim, a, true).size() >= n and not L.seats(sim, a, false).is_empty()


static func zhiyan_edit(sim, a: int, f: Dictionary, d: Dictionary) -> Dictionary:
	if not sim._native_109_skill_cast_rules() or d.get("kind") != ASK or d.get("effect") != ZHI or d.get("actor") != a:
		return {}
	if f.get("source") != a or f.get("effect") != ZHI or f.get("step") != "excess" \
		or sim._phase != "play" or sim._active != a or not sim._present(a) or not sim._has_skill(a, ZHI) or not _can_give(sim, a):
		return {}
	var count := _excess(sim, a)
	if count != int(f.get("n", -1)):return {}
	# Mode selection is separate from the gift declaration. Only hand cards and
	# one other seat enter the same final receipt; the fill branch is unchanged.
	var hand: Array[int] = []
	hand.assign(G.transferable(sim, a, true))
	return MaterialEdit.make(hand, count, count, L.seats(sim, a, false))


static func append_play(sim, a: int, opts: Array[Dictionary]) -> void:
	if not sim._has_skill(a, ZHI):return
	if sim._hero_turn.get("b5_zhi_fill", -1) != F.epoch(sim) and sim._players[a].hand.size() < int(sim._players[a].max_hp):
		var op := F.root(sim, PLAY, ZHI, "治严：摸至体力上限，本阶段不能对其他角色使用牌")
		op.mode = "fill"
		op.id += ":fill"
		opts.append(op)
	if _can_give(sim, a):
		var op := F.root(sim, PLAY, ZHI, "治严：交给其他角色超出体力值的手牌")
		op.mode = "give"
		op.id += ":give"
		opts.append(op)


static func open(sim, a: int, op: Dictionary) -> void:
	if op.mode == "fill":
		sim._hero_turn.b5_zhi_fill = F.epoch(sim)
		L.skill(sim, a, ZHI)
		sim._draw(a, maxi(0, int(sim._players[a].max_hp) - sim._players[a].hand.size()), [], ZHI)
	else:
		F.start(sim, FRAME, a, ZHI, "excess", {"selected":[], "n":_excess(sim, a)})


static func step(sim, f: Dictionary) -> void:
	var a := int(f.source)
	var t := int(f.get("peer", -1))
	if not sim._present(a) or (t >= 0 and not sim._present(t)):
		F.close(sim)
		return
	var owner := a
	var opts: Array[Dictionary] = []
	var optional := true
	var hint := ""
	match String(f.step):
		"tally":
			opts.append(F.choice(sim, f, "b5_jing_draw", "精策：摸两张牌"))
			hint = "本回合使用或打出的实体牌入弃牌堆数量已达到体力值"
		"stride":
			opts.append(F.choice(sim, f, "b5_stride_draw", "摸一张牌，本阶段不能使用杀"))
			for id: int in F.payables(sim, a):opts.append(F.card_option(sim, f, "b5_stride_pay", id))
			hint = "将驰：摸一张牌，或弃一张牌换取本阶段额外的杀与距离"
		"gift":
			for id: int in G.transferable(sim, a):opts.append(F.card_option(sim, f, "b5_jie_gift", id))
			hint = "节钺：交出一张牌"
		"peer":
			for s: int in L.seats(sim, a, false):opts.append(F.peer_option(sim, f, "b5_phase_peer", s))
			hint = "选择获得牌的其他角色"
		"reply":
			owner = t
			optional = false
			opts.append(F.choice(sim, f, "b5_jie_draw", "令其摸三张牌"))
			opts.append(F.choice(sim, f, "b5_jie_keep", "各保留一张手牌、装备，弃置其余"))
			hint = "节钺：由收牌者选择"
		"keep_hand","keep_equip":
			owner = t
			optional = false
			var hand: bool = f.step == "keep_hand"
			for id: int in L.he(sim, t):
				if (id in sim._players[t].hand) == hand:opts.append(F.card_option(sim, f, "b5_jie_retain", id))
			if opts.is_empty():
				f.step = "keep_equip" if hand else "discard_rest"
				return
			hint = "保留一张手牌" if hand else "保留一张装备"
		"discard_rest":
			F.close(sim)
			sim._native_move_begin(t)
			for id: int in F.payables(sim, t):
				if id not in f.keep:sim._discard_held(t, id, JIE)
			sim._native_move_end()
			return
		"excess":
			for id: int in G.transferable(sim, a, true):
				if id in f.selected or f.selected.size() < int(f.n):
					var op := F.card_option(sim, f, "b5_zhi_select", id)
					op.selected = id in f.selected
					opts.append(op)
			if f.selected.size() == int(f.n):
				for s: int in L.seats(sim, a, false):opts.append(F.peer_option(sim, f, "b5_zhi_give", s))
			hint = "选择恰好超出当前体力的手牌，再选择接收者"
	F.ask(sim, f, owner, opts, optional, ASK, hint)


static func _give_zhiyan(sim, a: int, peer: int, cards: Array) -> void:
	F.close(sim)
	sim._hero_turn.b5_zhi_give = F.epoch(sim)
	L.skill(sim, a, ZHI)
	G.send(sim, a, peer, cards, ZHI)


static func apply(sim, owner: int, op: Dictionary, f: Dictionary) -> void:
	var a := int(f.source)
	var t := int(op.target)
	var id := int(op.card)
	match String(op.action):
		"pass":F.close(sim)
		"b5_jing_draw":
			F.close(sim)
			L.skill(sim, a, JING)
			sim._draw(a, 2, [], JING)
		"b5_stride_draw", "b5_stride_pay":
			var draw: bool = op.action == "b5_stride_draw"
			F.close(sim)
			sim._players[a].b5_jiang_epoch = F.epoch(sim)
			sim._players[a].b5_jiang_mode = 1 if draw else -1
			sim._emit("skill",{"actor":a,"skill":JIANG,"native_sound_time":1 if draw else 2})
			if draw:sim._draw(a, 1, [], JIANG)
			else:sim._discard_held(a, id, JIANG)
		"b5_jie_gift":
			f.price = id
			f.step = "peer"
		"b5_phase_peer":
			f.peer = t
			f.step = "reply"
			L.skill(sim, a, JIE)
			G.send(sim, a, t, [int(f.price)], JIE)
		"b5_jie_draw":
			F.close(sim)
			sim._draw(a, 3, [], JIE)
		"b5_jie_keep":
			f.keep = []
			f.step = "keep_hand"
		"b5_jie_retain":
			f.keep.append(id)
			f.step = "keep_equip" if f.step == "keep_hand" else "discard_rest"
		"b5_zhi_select":
			if id in f.selected:f.selected.erase(id)
			else:f.selected.append(id)
		"b5_zhi_give":
			_give_zhiyan(sim, a, t, f.selected)
		MaterialEdit.COMMIT:
			if f.step == "excess" and f.effect == ZHI:
				_give_zhiyan(sim, a, t, op.materials)
