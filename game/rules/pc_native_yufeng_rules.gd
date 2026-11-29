extends RefCounted
## Native 12048/12049, shared identity phase/armor/real-card machinery.
const Flight := preload("res://rules/pc_native_yufeng_flight.gd")
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Phases := preload("res://rules/pc_native_mougong_phase_rules.gd")
const Armor := preload("res://rules/pc_native_mougong_daobing_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_yufeng"
const ASK := "pc_native_yufeng_choice"
const BOARD := "pc_native_yufeng_flight_choice"
const PLAY := "pc_native_yufeng_play"
const YU := "mobile_yufeng"
const TIAN := "mobile_tianshu"
const JUDGE := "mobile_yufeng_judge"


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _frame(sim, actor: int, key: String, stage: String, fields := {}) -> void:
	var state := {"source": actor, "target": -1, "effect": key, "step": stage}
	state.merge(fields, true)
	sim._new_frame(FRAME, state)


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, YU) and sim._players[actor].get("b46_yufeng_epoch", -1) != _epoch(sim):
		opts.append(sim._opt(PLAY, -1, -1, YU, YU))


static func play(sim, actor: int) -> void:
	sim._players[actor].b46_yufeng_epoch = _epoch(sim)
	Ledger.skill(sim, actor, YU)
	_frame(sim, actor, YU, "flight")


static func input_option(f: Dictionary, value: String) -> Dictionary:
	if f.kind != FRAME or f.step != "flight":
		return {}
	var result := Flight.resolve(value)
	return {} if result.is_empty() else {"action": "flight_resolve", "card": -1, "result": result}


static func _available_armor(sim) -> int:
	# -2 = cannot be fetched; -1 = not yet in this game. Native has only one
	# physical 太平要术. Guards, stored cards and pending equipment count as in use.
	for face: Dictionary in sim._cards:
		if face.type != Armor.ARMOR:
			continue
		var id := int(face.id)
		return id if id in sim._deck or id in sim._discard or id in sim._removed else -2
	return -1


static func play_open(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, TIAN)
			or sim._players[actor].get("b46_tianshu_epoch", -1) == _epoch(sim)):
		return false
	sim._players[actor].b46_tianshu_epoch = _epoch(sim)
	var id := _available_armor(sim)
	if id == -2 or Ledger.he(sim, actor).is_empty():
		return false
	_frame(sim, actor, TIAN, "book_cost", {"armor": id})
	return true


static func _give_armor(sim, actor: int, target: int) -> void:
	var id := _available_armor(sim)
	if id == -2:
		return
	if id < 0:
		id = sim._new_physical_card(["heart", 3, Armor.ARMOR])
	else:
		sim._deck.erase(id)
		sim._discard.erase(id)
		sim._removed.erase(id)
	sim._gain_hand(target, id, TIAN)
	sim._emit("skill_gain", {"actor": actor, "target": target, "amount": 1,
		"skill": TIAN, "shown": sim._public_card(id)})
	CV.after_gain(sim, target, 1)
	if (sim._present(target) and not sim._native_area_closed(target, "armor")
			and not sim._native_no_more_uses(target) and sim._native_material_allowed(target, id)
			and sim._native_target_allowed(target, target, Armor.ARMOR)):
		sim._play_card(target, target, id, Armor.ARMOR, "", -1, false)


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor) or int(sim._players[actor].get("b46_yufeng_pending", 0)) <= 0:
		return false
	var p: Dictionary = sim._players[actor]
	p.b46_yufeng_pending = int(p.b46_yufeng_pending) - 1
	if int(p.b46_yufeng_pending) == 0:
		p.erase("b46_yufeng_pending")
	_frame(sim, actor, YU, "judgment_wait")
	sim._begin_variant_judge(actor, JUDGE)
	return true


static func judged(sim, actor: int, id: int, taken: bool) -> void:
	sim._frames.pop_back() # controller, after the shared judgment popped itself
	if id < 0:
		return
	var face := Wu.face(sim, actor, id, true)
	var red := C.is_red(face.suit)
	sim._emit("judge", {"actor": actor, "effect": YU, "shown": face, "red": red})
	if not taken:
		sim._to_discard(id, face.suit)
	Phases._add_skips(sim, ["draw"] if red else ["play", "discard"], YU)


static func _op(sim, f: Dictionary, action: String, target := -1, id := -1) -> Dictionary:
	return sim._opt(action, id, target, f.effect, f.effect)


static func _ask(sim, f: Dictionary, opts: Array[Dictionary], prompt: String) -> void:
	sim._open(ASK, int(f.source), opts, f)
	sim._choice.hint = prompt
	sim._choice.stage = f.step


static func _finish_targets(sim, f: Dictionary, actor: int) -> void:
	var keep := maxi(0, int(f.score) - f.chosen.size())
	for target: int in f.chosen:
		var p: Dictionary = sim._players[target]
		p.b46_yufeng_pending = int(p.get("b46_yufeng_pending", 0)) + 1
		sim._emit("skill_mark", {"actor": actor, "target": target, "skill": YU, "mark": "御风", "amount": p.b46_yufeng_pending})
	sim._frames.pop_back()
	sim._draw(actor, keep)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	match f.step:
		"flight":
			opts.append(_op(sim, f, "flight_input"))
			sim._open(BOARD, actor, opts, f)
			sim._choice.minigame = {"type": "yufeng", "course": Flight.Source.ID}
			sim._choice.stage = f.step
			sim._choice.hint = "御风 · 点击或按空格跃升，避开山体，收集星辰"
		"wind_targets":
			for peer: int in Ledger.seats(sim, actor, false):
				if peer not in f.chosen:
					opts.append(_op(sim, f, "choose_peer", peer))
			if f.chosen.size() >= int(f.score) or opts.is_empty():
				_finish_targets(sim, f, actor)
				return
			var done := _op(sim, f, "wind_finish")
			done.label = "结束选择，摸 %d 张牌" % (int(f.score) - f.chosen.size())
			opts.append(done)
			_ask(sim, f, opts, "御风 · 剩余 %d 点可选角色或转为摸牌" % (int(f.score) - f.chosen.size()))
		"book_cost":
			for id: int in Ledger.he(sim, actor):
				var card: Dictionary = sim._public_card(id)
				var op := _op(sim, f, "book_pay", -1, id)
				op.label = "弃置【%s】 %s%s" % [C.card_name(card.type, card.get("nature", "")),
					{"spade": "♠", "club": "♣", "heart": "♥", "diamond": "♦"}.get(card.suit, ""), card.rank]
				op.direct_material = true
				opts.append(op)
			opts.append(sim._opt("pass"))
			_ask(sim, f, opts, "天书 · 可弃置一张牌，令一名角色获得并使用【太平要术】")
		"book_target":
			for peer: int in Ledger.seats(sim, actor):
				opts.append(_op(sim, f, "choose_peer", peer))
			opts.append(sim._opt("pass"))
			_ask(sim, f, opts, "天书 · 选择获得【太平要术】的角色")


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	match f.step:
		"flight":
			var result: Dictionary = op.result
			var score := int(result.score)
			sim._emit("minigame_result", {"actor": actor, "skill": YU, "success": result.success,
				"score": score, "course": result.course, "finish": result.finish, "ticks": result.ticks})
			if not result.success or score == 0:
				sim._frames.pop_back()
				sim._draw(actor, score)
			else:
				f.score = score
				f.chosen = []
				f.step = "wind_targets"
		"wind_targets":
			if op.action == "wind_finish":
				_finish_targets(sim, f, actor)
			else:
				f.chosen.append(int(op.target))
		"book_cost":
			if op.action == "pass":
				sim._frames.pop_back()
			else:
				f.cost = int(op.card)
				f.step = "book_target"
		"book_target":
			sim._frames.pop_back()
			if op.action != "pass" and _available_armor(sim) != -2:
				Ledger.skill(sim, actor, TIAN)
				sim._discard_held(actor, int(f.cost), TIAN)
				_give_armor(sim, actor, int(op.target))
