extends RefCounted
## PC 4.6.1.0 庞德公, SpellData 11013/11014 and PingCai.lua L20–67/L137–258.
const Catalog := preload("res://content/identity_catalog.gd")
const Slots := preload("res://content/identity_military_deck.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Recon := preload("res://rules/pc_native_sp_recon_rules.gd")
const Scratch := preload("res://rules/pc_native_pingcai_scratch.gd")
const PING := "sp_pingcai"
const YIN := "sp_yinshi"
const FRAME := "b84_pingcai"
const PLAY := "pc_native_sp_pingcai_play"
const ASK := "pc_native_sp_pingcai_choice"
const BOARD := "pc_native_pingcai_scratch_choice"
# Original CharacterData cards, not portrait/skin aliases.
const COMPANIONS := [[37, 429, 668, 824], [36, 436, 623, 411, 823], [30014], [186, 304, 822]]
const HINTS := ["造成1点火焰伤害", "令目标进入连环状态", "移动场上的装备", "摸1张牌并回复1点体力"]


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, PING) and int(sim._hero_turn.get("b84_used", -1)) != _epoch(sim):
		opts.append(sim._opt(PLAY, -1, -1, PING, PING))


static func begin(sim, actor: int) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": PING, "step": "treasure", "picks": []})


static func _name(sim, actor: int) -> String:
	return String(sim._hero_profile(sim._players[actor].hero).name)


static func _power(sim, actor: int, treasure: int) -> bool:
	for peer: int in Ledger.seats(sim, actor):
		if int(sim._hero_profile(sim._players[peer].hero).get("native_id", -1)) in COMPANIONS[treasure]:
			return true
	return false


static func _op(sim, f: Dictionary, action: String, label: String, card := -1, peer := -1) -> Dictionary:
	var opt := Ledger.op(sim, f, action, card, peer)
	opt.label = label
	opt.direct_material = card >= 0
	return opt


static func _ask(sim, f: Dictionary, options: Array[Dictionary], hint: String) -> void:
	Ledger.ask(sim, f, int(f.source), options, true, ASK)
	sim._choice.hint = hint


static func input_option(f: Dictionary, trace: String) -> Dictionary:
	if f.kind != FRAME or f.step != "scratch":
		return {}
	if trace == String(f.skip_id):
		return {"action": "pass", "card": -1}
	var removed := Scratch.coverage(trace)
	if removed < 1:
		return {}
	return {"action": "ping_scratch", "card": -1, "coverage": removed}


static func _move_options(sim, f: Dictionary, sender: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	var peers := Ledger.seats(sim, int(f.source))
	for peer: int in peers:
		if peer == sender:
			continue
		for slot: String in Slots.SLOTS:
			var id := int(sim._players[sender].get(slot, -1))
			if (id < 0 or (not f.strong and slot != "armor") or int(sim._players[peer].get(slot, -1)) >= 0
					or sim._native_area_closed(peer, slot) or String(Catalog.definition(sim._cards[id].type).kind) != slot):
				continue
			var label := "%s → %s" % [Catalog.card_name(sim._cards[id].type), _name(sim, peer)]
			var op := _op(sim, f, "ping_move", label, id, peer)
			op.slot = slot
			opts.append(op)
	return opts


static func _move(sim, f: Dictionary, op: Dictionary) -> void:
	var peer := int(op.target)
	var sender := int(f.sender)
	var id := int(op.card)
	var slot := String(op.slot)
	sim._frames.pop_back()
	if sim._native_sp_vehicle_stays(sender, id, PING):
		return
	sim._native_move_begin()
	var lion: bool = sim._take(sender, id, true)
	if int(sim._players[sender].get(slot, -1)) == id:
		sim._native_move_end()
		return # a different effect can prevent this move
	sim._ordering.append(id)
	sim._equip_ordered(peer, id)
	sim._native_move_end()
	sim._emit("board_move", {"actor": int(f.source), "source": sender, "target": peer, "skill": PING, "card": String(sim._cards[id].type)})
	if lion:
		sim._heal(sender, sender, "baiyin")


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match f.step:
		"treasure":
			for i in range(Scratch.NAMES.size()):
				var op := _op(sim, f, "ping_treasure", "%s · %s" % [Scratch.NAMES[i], HINTS[i]], i)
				op.direct_material = false
				op.card = -1
				op.treasure = i
				opts.append(op)
			_ask(sim, f, opts, "评才 · 选择一件宝物")
		"scratch":
			var pass_opt: Dictionary = sim._opt("pass")
			f.skip_id = pass_opt.id
			opts.append(pass_opt)
			sim._open(BOARD, actor, opts, f)
			sim._choice.stage = f.step
			sim._choice.hint = "评才 · 擦拭宝物"
			sim._choice.decision_seconds = Scratch.SECONDS
			sim._choice.minigame = {"type": "pingcai", "treasure": f.treasure, "skip_id": pass_opt.id}
		"target":
			var kind := int(f.treasure)
			var limit := 1 + int(f.strong) if kind == 0 else 3 + int(f.strong) if kind == 1 else 1
			if f.picks.size() < limit:
				for peer: int in Ledger.seats(sim, actor):
					if peer not in f.picks and (kind != 1 or not sim._players[peer].linked):
						var op := _op(sim, f, "ping_pick", _name(sim, peer), -1, peer)
						op.treasure = kind
						opts.append(op)
			if not f.picks.is_empty():
				opts.append(_op(sim, f, "ping_resolve", "确定（%d 名）" % f.picks.size()))
			_ask(sim, f, opts, "评才 · %s · %s（至多 %d 名）" % [Scratch.NAMES[kind], HINTS[kind], limit])
		"fire":
			while not f.picks.is_empty():
				var peer: int = f.picks.pop_front()
				if sim._present(peer):
					sim._new_frame("damage", {"source": actor, "target": peer, "material": -1,
						"effect": PING, "amount": 1, "nature": "fire"})
					return
			sim._frames.pop_back()
		"fledgling":
			for peer: int in f.picks:
				if sim._present(peer):
					sim._set_linked(peer, true, PING)
			sim._frames.pop_back()
		"mirror_source":
			for peer: int in Ledger.seats(sim, actor):
				if not _move_options(sim, f, peer).is_empty():
					opts.append(_op(sim, f, "ping_sender", _name(sim, peer), -1, peer))
			_ask(sim, f, opts, "评才 · 水镜 · 选择装备来源")
		"mirror_move":
			_ask(sim, f, _move_options(sim, f, int(f.sender)), "评才 · 水镜 · 选择装备及接收者")
		"sword_draw":
			f.step = "sword_heal"
			if sim._present(int(f.picks[0])):
				Recon.draw(sim, int(f.picks[0]), 1, PING)
		"sword_heal":
			f.step = "sword_tail"
			if sim._present(int(f.picks[0])):
				sim._heal(actor, int(f.picks[0]), PING)
		"sword_tail":
			sim._frames.pop_back()
			if f.strong:
				Recon.draw(sim, actor, 1, PING)
		_:
			sim._frames.pop_back()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	match String(op.action):
		"ping_treasure":
			sim._hero_turn.b84_used = _epoch(sim)
			Ledger.skill(sim, actor, PING)
			f.treasure = int(op.treasure)
			f.step = "scratch"
		"ping_scratch":
			if op.coverage < Scratch.GOAL:
				sim._frames.pop_back()
				return
			f.strong = _power(sim, actor, int(f.treasure))
			f.step = "mirror_source" if int(f.treasure) == 2 else "target"
		"ping_pick":
			f.picks.append(int(op.target))
			if int(f.treasure) == 3:
				f.step = "sword_draw"
			elif int(f.treasure) == 0 and f.picks.size() >= 1 + int(f.strong):
				f.step = "fire"
			elif int(f.treasure) == 1 and f.picks.size() >= 3 + int(f.strong):
				f.step = "fledgling"
		"ping_resolve":
			f.step = "fire" if int(f.treasure) == 0 else "fledgling"
		"ping_sender":
			f.sender = int(op.target)
			f.step = "mirror_move"
		"ping_move":
			_move(sim, f, op)
		_:
			sim._frames.pop_back()
