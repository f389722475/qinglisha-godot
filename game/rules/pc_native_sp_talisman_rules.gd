extends RefCounted
## PC 4.6.1.0: FaLu, ZhenYi and DianHua. Result overrides are scoped to
## the current judgment, never written back into its physical card.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const SPJudge := preload("res://rules/pc_native_sp_judgment_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "pc_native_sp_talisman"
const ASK := "pc_native_sp_talisman_choice"
const FA := "sp_falu"
const ZHEN := "sp_zhenyi"
const DIAN := "sp_dianhua"
const HEART_JUDGE := "pc_native_sp_zhenyi_damage_judge"
const NAMES := {"spade": "紫微", "club": "后土", "heart": "玉清", "diamond": "勾陈"}


static func _tokens(sim, owner: int) -> Dictionary:
	return sim._players[owner].get("b59_talismans", {})


static func _grant(sim, owner: int, suits: Array) -> void:
	var rows := _tokens(sim, owner)
	var changed: Array = []
	for suit: String in suits:
		if NAMES.has(suit) and not rows.has(suit):
			rows[suit] = true
			changed.append(NAMES[suit])
	if not changed.is_empty():
		sim._players[owner].b59_talismans = rows
		Ledger.skill(sim, owner, FA)
		sim._emit("marks_changed", {"actor": owner, "skill": FA, "added": changed})


static func _spend(sim, owner: int, suit: String) -> void:
	var removed := _tokens(sim, owner).erase(suit)
	assert(removed)
	# The Peach response itself already emits the skill annotation.
	if suit != "club":
		Ledger.skill(sim, owner, ZHEN)
	sim._emit("marks_changed", {"actor": owner, "skill": ZHEN, "removed": [NAMES[suit]]})


static func setup(sim) -> void:
	if sim._v5_state.get("b59_talismans_dealt", false):
		return
	sim._v5_state.b59_talismans_dealt = true
	for seat: int in Ledger.seats(sim, sim._lord):
		if sim._has_skill(seat, FA):
			_grant(sim, seat, NAMES.keys())


static func project(sim, seat: int, state: Dictionary) -> void:
	var rows := _tokens(sim, seat)
	if not rows.is_empty():
		state.talismans = rows.keys().map(func(suit: String) -> String: return NAMES[suit])


static func observe(sim, kind: String, event: Dictionary) -> void:
	if kind != "discard" or not SPJudge.true_discard(event):
		return
	var actor := int(event.get("actor", -1))
	var face: Dictionary = event.get("shown", {})
	if actor >= 0 and int(face.get("id", -1)) in sim._discard and sim._present(actor) and sim._has_skill(actor, FA):
		var pending: Array = sim._v5_state.get("b59_falu_pending", [])
		pending.append([actor, face.get("suit", "")])
		sim._v5_state.b59_falu_pending = pending


static func flush(sim) -> void:
	var pending: Array = sim._v5_state.get("b59_falu_pending", [])
	while not pending.is_empty():
		var row: Array = pending.pop_front()
		if sim._present(int(row[0])):
			_grant(sim, int(row[0]), [row[1]])


static func _new(sim, seat: int, ability: String, stage: String, fields := {}) -> void:
	var f := {"source": seat, "target": -1, "effect": ability, "step": stage}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func judge_result(sim, f: Dictionary, seat: int, id: int) -> bool:
	if id < 0:
		return false
	var cursor := int(f.get("b59_result_cursor", 0))
	while cursor < sim._seat_count:
		var actor: int = sim._seat_offset(sim._active, cursor)
		cursor += 1
		f.b59_result_cursor = cursor
		if sim._present(actor) and sim._has_skill(actor, ZHEN) and _tokens(sim, actor).has("spade"):
			_new(sim, actor, ZHEN, "purple", {"target": seat, "judge": f})
			return true
	return false


static func rescue_options(sim, opts: Array[Dictionary], actor: int, dying: int) -> void:
	if actor != dying or not sim._has_skill(actor, ZHEN) or not _tokens(sim, actor).has("club"):
		return
	for id: int in sim._players[actor].hand:
		if sim._cards[id].type == "tao" or not sim._native_material_allowed(actor, id) or not sim._native_sp_zhenyi_peach_ok(actor, id):
			continue
		opts.append(sim._opt("respond", id, dying, "tao", ZHEN))


static func rescue_commit(sim, actor: int) -> void:
	_spend(sim, actor, "club")


static func before_damage(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	if (f.get("b59_zhenyi_offer", false) or source < 0 or not sim._present(source)
			or not sim._has_skill(source, ZHEN) or not _tokens(sim, source).has("heart")):
		return false
	f.b59_zhenyi_offer = true
	_new(sim, source, ZHEN, "scarlet", {"target": f.target, "damage": f})
	return true


static func damage_judged(sim, f: Dictionary, actor: int, id: int, taken: bool) -> void:
	if id >= 0:
		var face := Wu.face(sim, actor, id, true)
		sim._emit("judge", {"actor": actor, "effect": ZHEN, "shown": face})
		if not C.is_red(String(face.suit)):
			f.damage.amount = int(f.damage.get("amount", 1)) + 1
		if not taken:
			sim._to_discard(id, String(face.suit), true)
	sim._frames.pop_back()


static func after_damage(sim, f: Dictionary) -> bool:
	var target := int(f.target)
	if (f.get("b59_gouchen_offer", false) or not f.get("nature", "") in ["fire", "thunder", "ice"]
			or not sim._present(target) or not sim._has_skill(target, ZHEN) or not _tokens(sim, target).has("diamond")):
		return false
	f.b59_gouchen_offer = true
	_new(sim, target, ZHEN, "gold")
	return true


static func _bucket(sim, id: int) -> String:
	var kind: String = C.definition(sim._cards[id].type).kind
	return "trick" if kind == "delayed" else "equip" if kind in sim._equip_slots() else kind


static func _gouchen(sim, actor: int) -> void:
	var gained: Array[int] = []
	for kind: String in ["basic", "trick", "equip"]:
		var ids: Array[int] = []
		for id: int in sim._deck:
			if _bucket(sim, id) == kind:
				ids.append(id)
		for id: int in sim._discard:
			if _bucket(sim, id) == kind:
				ids.append(id)
		if not ids.is_empty():
			sim._rng.shuffle(ids)
			var id := ids[0]
			if sim._deck.has(id):
				sim._deck.erase(id)
			else:
				sim._discard.erase(id)
			gained.append(id)
	sim._gain_hand_many(actor, gained, ZHEN)
	CV.after_gain(sim, actor, gained.size())


static func offer_dian(sim, actor: int) -> bool:
	var epoch := int(sim._v5_state.get("b9_phase", 0))
	if (not sim._present(actor) or not sim._has_skill(actor, DIAN) or _tokens(sim, actor).is_empty()
			or (sim._deck.is_empty() and sim._discard.is_empty()) or int(sim._hero_turn.get("b59_dian_epoch", -1)) == epoch):
		return false
	sim._hero_turn.b59_dian_epoch = epoch
	_new(sim, actor, DIAN, "dian_offer")
	return true


static func _reorder(sim, f: Dictionary) -> void:
	var chosen: Array = f.get("sorted", [])
	chosen.append_array(f.remaining)
	for i in range(chosen.size() - 1, -1, -1):
		var id := int(chosen[i])
		sim._ordering.erase(id)
		sim._deck.push_front(id)
	sim._emit("deck_adjusted", {"actor": f.source, "skill": DIAN, "top": chosen.size(), "bottom": 0})
	sim._frames.pop_back()


static func _op(sim, f: Dictionary, action: String, label: String, id := -1) -> Dictionary:
	var row := Ledger.op(sim, f, action, id, int(f.target))
	row.label = label
	return row


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		if f.has("remaining"):
			_reorder(sim, f)
		else:
			sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	var hint := ""
	match String(f.step):
		"purple":
			opts.append(_op(sim, f, "sp_zhen_spade", "紫微 · 判定结果改为黑桃5"))
			opts.append(_op(sim, f, "sp_zhen_heart", "紫微 · 判定结果改为红桃5"))
			hint = "真仪：是否消耗紫微来改判？"
		"scarlet":
			opts.append(_op(sim, f, "sp_zhen_scarlet", "玉清 · 判定为黑色时伤害+1"))
			hint = "真仪：是否消耗玉清？"
		"gold":
			opts.append(_op(sim, f, "sp_zhen_gold", "勾陈 · 从牌堆或弃牌堆取得各类牌"))
			hint = "真仪：是否消耗勾陈？"
		"dian_offer":
			opts.append(_op(sim, f, "sp_dian_view", "观看并排列牌堆顶牌"))
			hint = "点化：是否观看牌堆顶的 %d 张牌？" % _tokens(sim, actor).size()
		"dian_sort":
			for id: int in f.remaining:
				var face: Dictionary = sim._public_card(id)
				var label := "%s%s %s" % [C.SUITS.get(face.suit, ""), C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))]
				opts.append(_op(sim, f, "sp_dian_sort", label, id))
			opts.append(_op(sim, f, "sp_dian_finish", "确定，剩余牌保持原顺序"))
			hint = "点化：按从牌堆顶开始的顺序选择（已选 %d 张）" % f.sorted.size()
	Ledger.ask(sim, f, actor, opts, f.step != "dian_sort", ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint
		if f.has("judge"):
			sim._choice.shown = Wu.face(sim, int(f.target), int(f.judge.judged), true)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_zhen_spade", "sp_zhen_heart":
			_spend(sim, actor, "spade")
			f.judge.b59_result_rank = 5
			f.judge.b59_result_suit = "spade" if op.action == "sp_zhen_spade" else "heart"
			sim._frames.pop_back()
			sim._emit("judge_result_changed", {"actor": actor, "target": f.target, "skill": ZHEN,
				"effect": f.judge.effect, "shown": Wu.face(sim, int(f.target), int(f.judge.judged), true)})
		"sp_zhen_scarlet":
			_spend(sim, actor, "heart")
			f.step = "scarlet_judge"
			sim._begin_variant_judge(actor, HEART_JUDGE)
		"sp_zhen_gold":
			sim._frames.pop_back()
			_spend(sim, actor, "diamond")
			_gouchen(sim, actor)
		"sp_dian_view":
			Ledger.skill(sim, actor, DIAN)
			f.remaining = []
			f.sorted = []
			for i in range(_tokens(sim, actor).size()):
				var id: int = sim._pop_draw()
				if id < 0:
					break
				sim._ordering.append(id)
				f.remaining.append(id)
			f.step = "dian_sort"
		"sp_dian_sort":
			var id := int(op.card)
			f.remaining.erase(id)
			f.sorted.append(id)
			if f.remaining.is_empty():
				_reorder(sim, f)
		"sp_dian_finish":
			_reorder(sim, f)
