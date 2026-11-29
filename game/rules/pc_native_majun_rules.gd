extends RefCounted
## Original PC JingXie/QiaoSi. Upgrade a print in place; skill payout is
## settled through ordinary obtain/give/discard paths after the real water run.
const Water := preload("res://rules/pc_native_qiaosi_water.gd")
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "pc_native_majun"
const PLAY := "pc_native_majun_play"
const ASK := "pc_native_majun_choice"
const BOARD := "pc_native_qiaosi_water_choice"
const JING := "mobile_jingxie"
const QIAO := "mobile_qiaosi"
const KING := 0
const MERCHANT := 1
const WORKER := 2
const FARMER := 3
const OFFICIAL := 4
const GENERAL := 5
const JING_RENWANG := C.JX_RENWANG
const JING_LION := C.JX_LION
const JING_RATTAN := C.JX_RATTAN
const UPGRADE := {"zhuge": C.Midautumn.CROSSBOW, "bagua": "ec_xiantian_bagua", "renwang": JING_RENWANG,
	"baiyin": JING_LION, "tengjia": JING_RATTAN}


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _frame(sim, actor: int, skill: String, stage: String) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": skill, "step": stage})


static func _held(sim, actor: int, upgrade: bool) -> Array[int]:
	return Ledger.he(sim, actor).filter(func(id: int) -> bool:
		var name := String(sim._cards[id].type)
		return UPGRADE.has(name) if upgrade else C.definition(name).get("kind") == "armor")


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, JING) and not _held(sim, actor, true).is_empty():
		opts.append(sim._opt(PLAY, -1, -1, JING, JING))
	if sim._has_skill(actor, QIAO) and sim._players[actor].get("b48_qiao_epoch", -1) != _epoch(sim):
		opts.append(sim._opt(PLAY, -1, -1, QIAO, QIAO))


static func play(sim, actor: int, key: String) -> void:
	if key == JING:
		_frame(sim, actor, key, "jingxie_upgrade")
	else:
		sim._players[actor].b48_qiao_epoch = _epoch(sim)
		Ledger.skill(sim, actor, QIAO)
		_frame(sim, actor, key, "water")


static func dying(sim, f: Dictionary, actor: int) -> bool:
	if (f.get("b48_jing_asked", false) or not sim._has_skill(actor, JING) or _held(sim, actor, false).is_empty()):
		return false
	f.b48_jing_asked = true
	_frame(sim, actor, JING, "jingxie_recast")
	return true


static func input_option(f: Dictionary, value: String) -> Dictionary:
	if f.kind != FRAME or f.step != "water":
		return {}
	var result := Water.resolve(value)
	return {} if result.is_empty() else {"action": "water_resolve", "card": -1, "water": result}


static func _filter_types(sim, active: Array) -> Array:
	# Retail dialog proves the wheel rules, but not the live service's deck
	# policy. Use the correctly labelled role categories from modern Noname
	# for this local table, never import its unrelated GUI or random result.
	var wants: Array = []
	if KING in active:
		wants.append_array(["trick", "trick"])
	if MERCHANT in active:
		wants.append(["sha", "jiu"] if GENERAL in active or sim._rng.pick(100) >= 66 else "equip")
	if WORKER in active:
		wants.append(["sha"] if sim._rng.pick(100) < 66 else ["jiu"])
	if FARMER in active:
		wants.append(["shan"] if sim._rng.pick(100) < 66 else ["tao"])
	if OFFICIAL in active:
		wants.append(["shan", "tao"] if KING in active or sim._rng.pick(100) >= 66 else "trick")
	if GENERAL in active:
		wants.append_array(["equip", "equip"])
	return wants


static func _valid_reward(name: String, filter: Variant) -> bool:
	if filter is Array:
		return name in filter
	var kind := String(C.definition(name).get("kind", ""))
	if filter == "trick":
		return kind in ["trick", "delayed"]
	return kind in ["weapon", "armor", "offensive_mount", "defensive_mount", "treasure"]


static func _pick_reward(sim, filter: Variant) -> int:
	sim._replenish_deck()
	for id: int in sim._deck:
		if _valid_reward(String(sim._cards[id].type), filter):
			sim._deck.erase(id)
			return id
	return sim._pop_draw()


static func _op(sim, f: Dictionary, action: String, target := -1, id := -1) -> Dictionary:
	return sim._opt(action, id, target, f.effect, f.effect)


static func _card(sim, f: Dictionary, id: int, action: String, prefix: String) -> Dictionary:
	var face: Dictionary = sim._public_card(id)
	var op := _op(sim, f, action, -1, id)
	op.label = "%s%s%s【%s】" % [prefix, C.SUITS.get(face.suit, ""), C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))]
	op.direct_material = true
	return op


static func _ask(sim, f: Dictionary, opts: Array[Dictionary], caption: String) -> void:
	sim._open(ASK, int(f.source), opts, f)
	sim._choice.stage = f.step
	sim._choice.hint = caption


static func step(sim, f: Dictionary) -> void:
	var opts: Array[Dictionary] = []
	var actor := int(f.source)
	match f.step:
		"jingxie_upgrade", "jingxie_recast":
			var upgrading: bool = f.step == "jingxie_upgrade"
			for id: int in _held(sim, actor, upgrading):
				var op := _card(sim, f, id, "jing_pay", "升级 " if upgrading else "重铸 ")
				if upgrading:
					op.label += " → " + C.card_name(UPGRADE[String(sim._cards[id].type)])
				opts.append(op)
			opts.append(sim._opt("pass"))
			_ask(sim, f, opts, "精械 · 展示并升级所选装备牌" if upgrading else "精械 · 重铸一张防具牌，并将体力回复至 1")
		"water":
			opts.append(_op(sim, f, "water_input"))
			sim._open(BOARD, actor, opts, f)
			sim._choice.stage = f.step
			sim._choice.hint = "巧思 · 转动水阀，水量达到阈值便激活相应人偶"
			sim._choice.minigame = {"type": "qiaosi"}
		"qiao_branch":
			var drop := _op(sim, f, "qiao_discard")
			drop.label = "弃置 %d 张牌" % int(f.amount)
			opts.append(drop)
			if not Ledger.seats(sim, actor, false).is_empty():
				var send := _op(sim, f, "qiao_give")
				send.label = "交给其他角色 %d 张牌" % int(f.amount)
				opts.append(send)
			_ask(sim, f, opts, "巧思 · 以获得的牌数为代价，选择弃置或交给其他角色")
		"qiao_pay":
			var wanted := mini(int(f.amount), Ledger.he(sim, actor).size())
			for id: int in Ledger.he(sim, actor):
				if f.chosen.size() < wanted or id in f.chosen:
					opts.append(_card(sim, f, id, "qiao_pick", "已选 " if id in f.chosen else "选择 "))
			if f.chosen.size() >= wanted:
				var done := _op(sim, f, "qiao_commit")
				done.label = "确定 %d 张牌" % wanted
				opts.append(done)
			_ask(sim, f, opts, "巧思 · 选择 %d 张牌（已选 %d）" % [wanted, f.chosen.size()])
		"qiao_peer":
			for peer: int in Ledger.seats(sim, actor, false):
				opts.append(_op(sim, f, "choose_peer", peer))
			if opts.is_empty():
				f.give = false
				_pay(sim, actor, f, -1)
			else:
				_ask(sim, f, opts, "巧思 · 选择收到这些牌的其他角色")


static func _pay(sim, actor: int, f: Dictionary, receiver: int) -> void:
	sim._frames.pop_back()
	sim._native_move_begin()
	for id: int in f.chosen:
		if id not in Ledger.he(sim, actor):
			continue
		if receiver >= 0 and sim._present(receiver):
			Ledger.give(sim, actor, receiver, id, QIAO)
		else:
			sim._discard_held(actor, id, QIAO)
	sim._native_move_end()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var action := String(op.action)
	var id := int(op.card)
	match f.step:
		"jingxie_upgrade":
			sim._frames.pop_back()
			if action != "pass":
				var from := String(sim._cards[id].type)
				var face: Dictionary = sim._public_card(id)
				sim._cards[id].type = UPGRADE[from]
				Ledger.skill(sim, actor, JING)
				sim._emit("card_upgraded", {"actor": actor, "skill": JING, "previous": face, "shown": sim._public_card(id)})
		"jingxie_recast":
			sim._frames.pop_back()
			if action != "pass":
				Ledger.skill(sim, actor, JING)
				sim._discard_held(actor, id, "recast")
				sim._draw(actor, 1)
				var need := 1 - int(sim._players[actor].hp)
				if need > 0:
					sim._heal(actor, actor, JING, need)
		"water":
			var active: Array = op.water.active
			var rewards: Array[int] = []
			for filter: Variant in _filter_types(sim, active):
				var reward := _pick_reward(sim, filter)
				if reward >= 0:
					rewards.append(reward)
			sim._emit("minigame_result", {"actor": actor, "skill": QIAO, "activated": active, "score": rewards.size(), "ticks": op.water.tick})
			if rewards.is_empty():
				sim._frames.pop_back()
			else:
				sim._emit("cards_revealed", {"actor": actor, "skill": QIAO, "cards": rewards.map(sim._public_card)})
				sim._gain_hand_many(actor, rewards, QIAO)
				f.amount = rewards.size()
				f.step = "qiao_branch"
		"qiao_branch":
			f.give = action == "qiao_give"
			f.chosen = []
			f.step = "qiao_pay"
		"qiao_pay":
			if action == "qiao_commit":
				if f.give:
					f.step = "qiao_peer"
				else:
					_pay(sim, actor, f, -1)
			elif id in f.chosen:
				f.chosen.erase(id)
			else:
				f.chosen.append(id)
		"qiao_peer":
			_pay(sim, actor, f, int(op.target))
