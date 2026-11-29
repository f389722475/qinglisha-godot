extends RefCounted
## PC 4.6.1.0, SpellData 1615 and config5 shanjia1615.
## Losing an actual equipped card changes the price; discarding an equipment
## print straight from the hand does not. No virtual print enters a card zone.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "pc_native_shanjia"
const PLAY := "pc_native_shanjia_play"
const ASK := "pc_native_shanjia_choice"
const SKILL := "mobile_shanjia_1615"
const LOST := "b49_shanjia_equip_lost"
const WIDE := "b49_shanjia_range"


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func cost(player: Dictionary) -> int:
	return maxi(0, 3 - int(player.get(LOST, 0)))


static func equip_lost(sim, owner: int) -> void:
	var p: Dictionary = sim._players[owner]
	var previous := cost(p)
	# Keep the per-game history even if the player does not yet own an
	# acquired or copied skill. Three is enough for this price.
	if previous > 0:
		p[LOST] = int(p.get(LOST, 0)) + 1
		if sim._present(owner) and sim._has_skill(owner, SKILL, true):
			sim._emit("skill_mark", {"actor": owner, "skill": SKILL, "mark": "缮甲需弃", "amount": cost(p)})


static func no_distance(sim, actor: int) -> bool:
	return actor == sim._active and sim._phase in ["play", "play_end"] and int(sim._hero_turn.used.get(WIDE, -1)) == _epoch(sim)


static func append_play(sim, actor: int, choices: Array[Dictionary]) -> void:
	if not sim._has_skill(actor, SKILL) or int(sim._hero_turn.used.get(SKILL, -1)) == _epoch(sim):
		return
	var op: Dictionary = sim._opt(PLAY, -1, -1, SKILL, SKILL)
	op.label = "缮甲 · 摸三张，弃 %d 张" % cost(sim._players[actor])
	choices.append(op)


static func start(sim, actor: int) -> void:
	sim._hero_turn.used[SKILL] = _epoch(sim)
	Ledger.skill(sim, actor, SKILL)
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": SKILL, "step": "pay",
		"cost": cost(sim._players[actor]), "chosen": [], "basic": false, "trick": false})
	sim._draw(actor, 3)


static func project(sim, actor: int, state: Dictionary) -> void:
	if sim._has_skill(actor, SKILL, true):
		state.shanjia = {"cost": cost(sim._players[actor]), "no_distance": no_distance(sim, actor)}


static func _pay(sim, actor: int, f: Dictionary) -> void:
	# Card moves happen as a single cost. Nested loss reactions follow them.
	f.step = "reward"
	sim._native_move_begin()
	for id: int in f.chosen:
		var kind := String(C.definition(sim._cards[id].type).get("kind", ""))
		f.basic = f.basic or kind == "basic"
		f.trick = f.trick or kind in ["trick", "delayed"]
		sim._discard_held(actor, id, SKILL)
	sim._native_move_end()


static func _targets(sim, actor: int) -> Array[int]:
	if sim._native_no_more_uses(actor) or sim._native_sha_forbidden(actor):
		return []
	var weapon: String = sim._equipment(actor, "weapon")
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool:
		return sim._sha_in_range(actor, peer, weapon))


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	var options: Array[Dictionary] = []
	if f.step == "pay":
		var pool := Ledger.he(sim, actor)
		var required := mini(int(f.cost), pool.size())
		if required == 0:
			f.step = "reward"
			return
		for id: int in pool:
			var picked: bool = id in f.chosen
			if not picked and f.chosen.size() >= required:
				continue
			var op := Ledger.op(sim, f, "shanjia_pay", id)
			var face: Dictionary = sim._public_card(id)
			op.label = "%s%s%s【%s】" % ["已选 " if picked else "选择 ", C.SUITS.get(face.suit, ""),
				C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))]
			op.direct_material = true
			op.selected = picked
			options.append(op)
		if f.chosen.size() == required:
			var done := Ledger.op(sim, f, "commit")
			done.label = "弃置 %d 张牌" % required
			options.append(done)
		Ledger.ask(sim, f, actor, options, false, ASK)
		sim._choice.hint = "缮甲：弃置 %d 张牌（已选 %d）" % [required, f.chosen.size()]
		return

	if f.step == "reward":
		if not f.trick:
			sim._hero_turn.used[WIDE] = _epoch(sim)
			sim._emit("skill_mark", {"actor": actor, "skill": SKILL, "mark": "无视距离", "amount": 1})
		if f.basic or _targets(sim, actor).is_empty():
			sim._frames.pop_back()
			return
		f.step = "sha"
	for peer: int in _targets(sim, actor):
		var op := Ledger.op(sim, f, "shanjia_sha", -1, peer)
		op.effective = "sha"
		op.label = "对%s使用普通【杀】" % String(sim._hero_profile(sim._players[peer].hero).name)
		options.append(op)
	Ledger.ask(sim, f, actor, options, true, ASK)
	sim._choice.hint = "缮甲：可以视为使用一张不计次数且不受次数限制的普通【杀】"


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	match String(op.action):
		"shanjia_pay":
			var id := int(op.card)
			if id in f.chosen:
				f.chosen.erase(id)
			else:
				f.chosen.append(id)
		"commit":
			_pay(sim, actor, f)
		"shanjia_sha":
			sim._frames.pop_back()
			sim._native_mou_virtual_sha(actor, int(op.target), SKILL, false, "")
		"pass":
			sim._frames.pop_back()
