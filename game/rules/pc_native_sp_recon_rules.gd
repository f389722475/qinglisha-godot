extends RefCounted
## PC 4.6.1.0 IDs 1616/1617, 817/818, 11090/11091.
## FuBing, BenYu1617, JiJun, FangTong, LingRen, FuJian client workflows;
## resolve mutations on the original card/damage frames, not on a displayed face.

const C := preload("res://content/identity_catalog.gd")
const Prints := preload("res://content/pc_military_prints.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "pc_native_sp_recon"
const ASK := "pc_native_sp_recon_choice"
const SHE := "sp_shefu"
const BEN := "sp_benyu"
const JUN := "sp_jijun"
const TONG := "sp_fangtong"
const LING := "sp_lingren"
const FU := "sp_fujian"
const JUDGE := "pc_native_sp_jijun_judge"
const AMBUSH := "伏兵"
const SQUARE := "方"
const BORROW := ["jianxiong", "xingshang"]
const TYPES := ["基本牌", "锦囊牌", "装备牌"]
const DAMAGE_TRICKS := ["juedou", "huogong", "nanman", "wanjian", "youdishenru"]


static func _begin(sim, actor: int, key: String, phase: String, fields := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": key, "step": phase}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _ask(sim, f: Dictionary, actor: int, rows: Array[Dictionary], hint: String, optional := false) -> void:
	if rows.is_empty():
		sim._frames.pop_back()
		return
	Ledger.ask(sim, f, actor, rows, optional, ASK)
	sim._choice.hint = hint


static func _op(sim, f: Dictionary, action: String, label: String, id := -1, peer := -1) -> Dictionary:
	var out := Ledger.op(sim, f, action, id, peer)
	out.label = label
	out.direct_material = id >= 0
	return out


static func he(sim, actor: int) -> Array[int]:
	var hand: Array[int] = sim._players[actor].hand.duplicate()
	for slot: String in sim._equip_slots():
		var id := int(sim._players[actor].get(slot, -1))
		if id >= 0:
			hand.append(id)
	return hand


static func draw(sim, actor: int, amount: int, skill: String) -> void:
	var receipt: Array[int] = []
	sim._draw(actor, amount, receipt, skill)


static func _cards(sim, f: Dictionary, ids: Array, action: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: int in ids:
		var card: Dictionary = sim._cards[id]
		out.append(_op(sim, f, action, "%s · %s %d" % [C.definition(card.type).name, card.suit, card.rank], id))
	return out


static func _hero(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).name)


static func _footprint(sim, actor: int) -> Dictionary:
	return sim._players[actor].get("b74_ambush_names", {})


static func _pool(sim) -> Array[String]:
	var out: Array[String] = []
	# The primary military card catalog supplies printed names. Alternate modes
	# add their own actual deck faces, rather than exposing unplayable names.
	for row: Array in Prints.ROWS:
		var id := String(row[2])
		if id not in out and C.definition(id).kind in ["basic", "trick", "delayed"]:
			out.append(id)
	for card: Dictionary in sim._cards:
		var id := String(card.type)
		if id not in out and C.definition(id).kind in ["basic", "trick", "delayed"]:
			out.append(id)
	return out


static func _ambushers(sim, user: int, name: String) -> Array[int]:
	var out: Array[int] = []
	for peer in Ledger.seats(sim, sim._active):
		if peer == user or peer == sim._active or not sim._has_skill(peer, SHE):
			continue
		var id := int(_footprint(sim, peer).get(name, -1))
		if id in Ledger.pile(sim, peer, AMBUSH):
			out.append(peer)
	return out


static func before_card(sim, f: Dictionary) -> bool:
	if f.get("delay_resolution", false):
		return false
	var effect := String(f.effect)
	var user := int(f.source)
	if not f.get("b74_ambush_checked", false):
		f.b74_ambush_checked = true
		var holders := _ambushers(sim, user, effect)
		if not holders.is_empty():
			_begin(sim, int(holders[0]), SHE, "ambush", {"holders": holders, "target": user, "name": effect, "reply": {}})
			return true
	return false


static func reply(sim, actor: int, name: String, fields := {}) -> bool:
	var holders := _ambushers(sim, actor, name)
	if holders.is_empty():
		return false
	var reply_data := {"actor": actor, "name": name}
	reply_data.merge(fields)
	_begin(sim, int(holders[0]), SHE, "ambush", {"holders": holders, "target": actor, "name": name, "reply": reply_data})
	return true


static func _resolve_reply(sim, parent: Dictionary, reply_data: Dictionary, canceled: bool) -> void:
	var actor := int(reply_data.actor)
	match String(reply_data.name):
		"wuxie":
			if canceled or not sim._arm_mou_kanpo_reply(parent, actor, "wuxie", reply_data):
				sim._finish_counter_use(parent, actor, int(reply_data.id), bool(reply_data.marked),
					bool(reply_data.unanswerable), String(reply_data.skill), canceled)
		"shan":
			if canceled:
				sim._fail_card_target(parent)
			else:
				sim._finish_dodge_use(parent, actor)
		"tao":
			if canceled:
				if sim._native_batch05():sim.Forecast20.canceled_response(sim,parent,actor)
				parent.erase("b38_peach")
				parent.erase("b77_rescue_bonus")
			elif not sim._arm_mou_kanpo_reply(parent, actor, "tao"):
				sim._finish_rescue_peach(parent, actor)


static func _finish_ambush(sim, f: Dictionary, canceled: bool) -> void:
	sim._frames.pop_back()
	var parent: Dictionary = sim._frames.back()
	if not f.reply.is_empty():
		_resolve_reply(sim, parent, f.reply, canceled)
	elif canceled:
		parent.b73_all_canceled = SHE


static func declared(sim, f: Dictionary) -> bool:
	if f.get("delay_resolution", false):
		return false
	var actor := int(f.source)
	if actor != sim._active or sim._phase != "play" or not sim._present(actor):
		return false
	if not sim._has_skill(actor, LING) and not sim._has_skill(actor, JUN):
		return false
	var effect := String(f.effect)
	var peers: Array = sim._native_declared_targets(f)
	var category := String(C.definition(effect).kind)
	if (not f.get("b74_jun_checked", false) and actor in peers and sim._has_skill(actor, JUN)
			and (category == "weapon" or category not in sim._equip_slots())):
		f.b74_jun_checked = true
		_begin(sim, actor, JUN, "judge_offer")
		return true
	var epoch := int(sim._v5_state.get("b9_phase", 0))
	if ((effect == "sha" or effect in DAMAGE_TRICKS) and not f.get("b74_ling_checked", false)
			and sim._has_skill(actor, LING) and int(sim._players[actor].get("b74_ling_epoch", -1)) != epoch):
		f.b74_ling_checked = true
		var targets: Array[int] = []
		for peer: int in peers:
			if sim._present(peer) and peer not in targets:
				targets.append(peer)
		if not targets.is_empty():
			_begin(sim, actor, LING, "ling_target", {"peers": targets})
			return true
	return false


static func decorate_damage(f: Dictionary, card: Dictionary) -> void:
	if (int(card.get("b74_ling_hit", -1)) == int(f.target) and f.source == card.source
			and f.get("effect") == card.effect and int(f.get("material", -1)) == int(card.get("material", -1))
			and not f.has("chain_from")):
		f.amount = int(f.get("amount", 1)) + 1


static func turn_open(sim, actor: int) -> void:
	if sim._players[actor].has("b74_ling_borrow") and int(sim._players[actor].b74_ling_borrow) != sim._turn:
		sim._players[actor].erase("b74_ling_borrow")


static func borrowed(sim, actor: int, skill: String, ownership_only: bool) -> bool:
	return not ownership_only and skill in BORROW and sim._players[actor].has("b74_ling_borrow")


static func project(sim, actor: int, seat: int, state: Dictionary) -> void:
	if seat == actor and not _footprint(sim, actor).is_empty():
		var names: Array[String] = []
		for name: String in _footprint(sim, actor):
			names.append(String(C.definition(name).name))
		state.ambush_names = names
	if sim._players[actor].has("b74_ling_borrow"):
		state.lingren_borrow = true


static func after_damage(sim, f: Dictionary) -> bool:
	var actor := int(f.target)
	var source := int(f.source)
	if (f.get("b74_ben_checked", false) or source < 0 or not sim._present(source)
			or not sim._present(actor) or not sim._has_skill(actor, BEN)):
		return false
	f.b74_ben_checked = true
	var us: int = sim._players[actor].hand.size()
	var them: int = sim._players[source].hand.size()
	if us < them:
		_begin(sim, actor, BEN, "ben_draw", {"target": source, "n": mini(5, them - us)})
		return true
	if us > them:
		var cost: Array[int] = sim._native_sp_discard_cards(actor, sim._players[actor].hand)
		if cost.size() >= them + 1:
			_begin(sim, actor, BEN, "ben_cost", {"target": source, "n": them + 1, "chosen": []})
			return true
	return false


static func _reach_sum(sim, ids: Array, needed: int) -> bool:
	if needed < 0 or needed > 36:
		return false
	var have := 1
	for id: int in ids:
		have = (have | (have << int(sim._cards[id].rank))) & ((1 << 37) - 1)
	return bool(have & (1 << needed))


static func end_tail(sim, actor: int) -> bool:
	if not sim._present(actor):
		return false
	var p: Dictionary = sim._players[actor]
	if not sim._hero_turn.get("b74_she", false) and sim._has_skill(actor, SHE):
		sim._hero_turn.b74_she = true
		if not he(sim, actor).is_empty():
			var names: Array[String] = _pool(sim).filter(func(key: String) -> bool: return not _footprint(sim, actor).has(key))
			if not names.is_empty():
				_begin(sim, actor, SHE, "set_name", {"names": names})
				return true
	if not sim._hero_turn.get("b74_tong", false) and sim._has_skill(actor, TONG):
		sim._hero_turn.b74_tong = true
		if (not Ledger.pile(sim, actor, SQUARE).is_empty() and not Ledger.seats(sim, actor, false).is_empty()
				and not sim._native_sp_discard_cards(actor, he(sim, actor)).is_empty()):
			_begin(sim, actor, TONG, "tong_pay")
			return true
	if not sim._hero_turn.get("b74_fu", false) and sim._has_skill(actor, FU):
		sim._hero_turn.b74_fu = true
		var peers := Ledger.seats(sim, actor, false)
		var n: int = p.hand.size()
		for peer in peers:
			n = mini(n, sim._players[peer].hand.size())
		if n > 0 and not peers.is_empty():
			var peer: int = peers[sim._rng.pick(peers.size())]
			var cards: Array = sim._players[peer].hand.duplicate()
			sim._rng.shuffle(cards)
			if sim._native_succession_hero_rules():
				Ledger.skill(sim, actor, FU) # Do not publish the peer or the inspected faces.
			_begin(sim, actor, FU, "fu_view", {"target": peer, "faces": cards.slice(0, n)})
			return true
	return false


static func judged(sim, f: Dictionary, actor: int, face: int, taken: bool) -> void:
	f.step = "done"
	if face < 0:
		return
	sim._emit("judgment", {"actor": actor, "card": JUN, "shown": sim._public_card(face)})
	if not taken:
		sim._to_discard(face)
		if face in sim._discard:
			f.pick = face
			f.step = "judge_take"


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if f.step == "ambush":
		while not f.holders.is_empty():
			var peer: int = f.holders.pop_front()
			var id := int(_footprint(sim, peer).get(f.name, -1))
			if sim._present(peer) and sim._has_skill(peer, SHE) and id in Ledger.pile(sim, peer, AMBUSH):
				f.source = peer
				_ask(sim, f, peer, [_op(sim, f, "sp_recon_ambush", "移去「伏兵」并令此牌无效", id)], "%s使用【%s】" % [_hero(sim, int(f.target)), C.definition(f.name).name], true)
				return
		_finish_ambush(sim, f, false)
		return
	if not sim._present(actor) or f.step == "done":
		sim._frames.pop_back()
		return
	match f.step:
		"set_name":
			var rows: Array[Dictionary] = []
			for name: String in f.names:
				var op := _op(sim, f, "sp_recon_name", String(C.definition(name).name))
				op.declared = name
				rows.append(op)
			_ask(sim, f, actor, rows, "设伏：记录一个尚未设伏的牌名", true)
		"set_card":
			_ask(sim, f, actor, _cards(sim, f, he(sim, actor), "sp_recon_set"), "扣置一张牌作为伏兵", true)
		"ben_draw":
			_ask(sim, f, actor, [_op(sim, f, "sp_recon_draw", "摸%d张牌" % int(f.n))], "贲育", true)
		"ben_cost":
			var rows := _cards(sim, f, sim._native_sp_discard_cards(actor, sim._players[actor].hand), "sp_recon_ben_pick")
			for op in rows:
				op.selected = int(op.card) in f.chosen
				if op.selected:
					op.label = "✓ " + String(op.label)
			if f.chosen.size() >= int(f.n):
				rows.append(_op(sim, f, "sp_recon_ben_commit", "弃置%d张并造成伤害" % f.chosen.size()))
			_ask(sim, f, actor, rows, "贲育：至少弃置%d张手牌" % int(f.n), true)
		"judge_offer":
			_ask(sim, f, actor, [_op(sim, f, "sp_recon_judge", "进行判定")], "集军", true)
		"judge_take":
			_ask(sim, f, actor, _cards(sim, f, [int(f.pick)] if int(f.pick) in sim._discard else [], "sp_recon_square"), "是否将判定牌置为「方」？", true)
		"tong_pay":
			_ask(sim, f, actor, _cards(sim, f, sim._native_sp_discard_cards(actor, he(sim, actor)), "sp_recon_tong_pay"), "方统：弃置一张牌", true)
		"tong_points":
			var options: Array[Dictionary] = []
			var remaining: Array = Ledger.pile(sim, actor, SQUARE).filter(func(id: int) -> bool: return id not in f.chosen)
			for id: int in remaining:
				var rest := remaining.filter(func(other: int) -> bool: return id != other)
				if _reach_sum(sim, rest, int(f.left) - int(sim._cards[id].rank)):
					options.append_array(_cards(sim, f, [id], "sp_recon_tong_add"))
			_ask(sim, f, actor, options, "方统：再选择共%d点的「方」" % int(f.left))
		"tong_target", "ling_target":
			var rows: Array[Dictionary] = []
			for peer: int in f.get("peers", Ledger.seats(sim, actor, false)):
				if sim._present(peer):
					rows.append(_op(sim, f, "sp_recon_peer", _hero(sim, peer), -1, peer))
			_ask(sim, f, actor, rows, "方统：对一名其他角色造成3点雷电伤害" if f.effect == TONG else "凌人：选择此次用牌的一名目标", f.effect == LING)
		"ling_guess":
			var kind: String = TYPES[int(f.category)]
			_ask(sim, f, actor, [_op(sim, f, "sp_recon_yes", "有" + kind), _op(sim, f, "sp_recon_no", "没有" + kind)],
				"%s是否持有%s？" % [_hero(sim, int(f.target)), kind])
		"fu_view":
			_ask(sim, f, actor, [_op(sim, f, "sp_recon_done", "看完")], "伏间：仅你可见的%s手牌" % _hero(sim, int(f.target)))
			sim._choice.materials = f.faces.map(func(id: int) -> Dictionary: return sim._public_card(id))


static func category(card: String) -> int:
	match String(C.definition(card).get("kind", "")):
		"basic": return 0
		"trick", "delayed": return 1
		"weapon", "armor", "offensive_mount", "defensive_mount", "combined_mount", "treasure": return 2
		_: return -1


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var id := int(op.card)
	var peer := int(op.target)
	match String(op.action):
		"pass":
			if f.step != "ambush":
				sim._frames.pop_back()
		"sp_recon_name":
			f.name = op.declared
			f.step = "set_card"
		"sp_recon_set":
			Ledger.skill(sim, actor, SHE)
			var known := _footprint(sim, actor)
			known[f.name] = id
			sim._players[actor].b74_ambush_names = known
			Ledger._park(sim, actor, AMBUSH, [id], actor, SHE)
			sim._frames.pop_back()
		"sp_recon_ambush":
			_footprint(sim, actor).erase(f.name)
			Ledger.pile(sim, actor, AMBUSH).erase(id)
			Ledger.pile_changed(sim, true)
			sim._to_discard(id)
			sim._emit("general_take", {"actor": actor, "skill": SHE, "pile": AMBUSH, "amount": 1,
				"materials": [sim._public_card(id)], "card": f.name, "target": f.target})
			Ledger.skill(sim, actor, SHE)
			_finish_ambush(sim, f, true)
			if sim._present(actor):
				draw(sim, actor, 1, SHE)
		"sp_recon_draw":
			Ledger.skill(sim, actor, BEN)
			draw(sim, actor, int(f.n), BEN)
			sim._frames.pop_back()
		"sp_recon_ben_pick":
			if id in f.chosen:
				f.chosen.erase(id)
			else:
				f.chosen.append(id)
		"sp_recon_ben_commit":
			Ledger.skill(sim, actor, BEN)
			sim._native_move_begin()
			for card: int in f.chosen:
				sim._discard_held(actor, card, BEN)
			sim._native_move_end()
			sim._frames.pop_back()
			if sim._present(int(f.target)):
				sim._new_frame("damage", {"source": actor, "target": int(f.target), "effect": BEN, "material": -1, "amount": 1})
		"sp_recon_judge":
			Ledger.skill(sim, actor, JUN)
			f.step = "done"
			sim._begin_variant_judge(actor, JUDGE)
		"sp_recon_square":
			sim._discard.erase(id)
			var squares := Ledger.pile(sim, actor, SQUARE)
			squares.append(id)
			Ledger._assign(sim, actor, SQUARE, squares)
			Ledger.pile_changed(sim, false)
			sim._emit("general_store", {"actor": actor, "skill": JUN, "pile": SQUARE, "amount": 1, "materials": [sim._public_card(id)]})
			sim._frames.pop_back()
		"sp_recon_tong_pay":
			Ledger.skill(sim, actor, TONG)
			f.left = 36 - int(sim._cards[id].rank)
			sim._discard_held(actor, id, TONG)
			if _reach_sum(sim, Ledger.pile(sim, actor, SQUARE), int(f.left)):
				f.chosen = []
				f.step = "tong_points"
			else:
				sim._frames.pop_back()
		"sp_recon_tong_add":
			f.chosen.append(id)
			f.left -= int(sim._cards[id].rank)
			if int(f.left) == 0:
				var pile := Ledger.pile(sim, actor, SQUARE)
				for card: int in f.chosen:
					pile.erase(card)
					sim._to_discard(card)
				Ledger.pile_changed(sim, true)
				sim._emit("general_take", {"actor": actor, "skill": TONG, "pile": SQUARE, "amount": f.chosen.size()})
				f.step = "tong_target"
		"sp_recon_peer":
			if f.effect == TONG:
				sim._frames.pop_back()
				sim._new_frame("damage", {"source": actor, "target": peer, "effect": TONG, "material": -1, "amount": 3, "nature": "thunder"})
			else:
				Ledger.skill(sim, actor, LING)
				f.target = peer
				f.category = 0
				f.correct = 0
				f.step = "ling_guess"
				sim._players[actor].b74_ling_epoch = int(sim._v5_state.get("b9_phase", 0))
		"sp_recon_yes", "sp_recon_no":
			var has_any: bool = sim._players[int(f.target)].hand.any(func(card: int) -> bool: return category(String(sim._cards[card].type)) == int(f.category))
			f.correct += int(has_any == (op.action == "sp_recon_yes"))
			f.category += 1
			if int(f.category) == TYPES.size():
				sim._frames.pop_back()
				if int(f.correct) >= 1:
					sim._frames.back().b74_ling_hit = int(f.target)
				if int(f.correct) >= 2:
					draw(sim, actor, 2, LING)
				if int(f.correct) == 3:
					sim._players[actor].b74_ling_borrow = sim._turn
				sim._emit("skill_result", {"actor": actor, "target": f.target, "skill": LING, "amount": f.correct})
		"sp_recon_done":
			sim._frames.pop_back()
