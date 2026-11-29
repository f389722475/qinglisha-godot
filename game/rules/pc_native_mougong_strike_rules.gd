extends RefCounted
## Retail 1388/1389 and 1538/1539. Use physical responses and physical zones.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Phases := preload("res://rules/pc_native_mougong_phase_rules.gd")
const FRAME := "pc_native_mougong_strike"
const ASK := "pc_native_mougong_strike_choice"
const WU := "mou_wushuang"
const LI := "mou_liyu"
const ZHEN := "mou_zhenxi"
const YANG := "mou_yangshi"


static func _frame(sim, actor: int, skill: String, stage: String, fields := {}) -> void:
	var data := {"source": actor, "target": -1, "effect": skill, "step": stage}
	data.merge(fields, true)
	sim._new_frame(FRAME, data)


static func observe_response(sim, event: Dictionary) -> void:
	if sim._frames.is_empty() or event.get("card") not in ["sha", "shan"]:
		return
	var f: Dictionary = sim._frames.back()
	if f.kind != "card" or f.effect not in ["sha", "juedou"]:
		return
	var actor := int(event.get("actor", -1))
	if f.effect == "sha":
		if event.card != "shan" or int(f.target) != actor or not sim._has_skill(int(f.source), WU):
			return
	else:
		# Some virtual responses swap the two duel seats before emitting the receipt.
		var duelist := int(f.get("duelist", -1))
		var other := int(f.get("other", -1))
		if (event.card != "sha" or duelist < 0 or other < 0 or actor not in [duelist, other]
				or not (sim._has_skill(duelist, WU) or sim._has_skill(other, WU))):
			return
	var answered: Array = f.get("b34_answered", [])
	if not answered.has(actor):
		answered.append(actor)
	f.b34_answered = answered


static func classify_hit(sim, card: Dictionary, hit: Dictionary) -> void:
	var source := int(hit.source)
	if source >= 0 and sim._has_skill(source, WU) and int(hit.target) not in card.get("b34_answered", []):
		hit.b34_wu_unanswered = true


static func boost_damage(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not f.get("b34_wu_unanswered", false) or actor < 0 or not sim._present(actor) or not sim._has_skill(actor, WU):
		return
	var p: Dictionary = sim._players[actor]
	if int(p.get("b34_wu_turn", -1)) == sim._turn:
		return
	p.b34_wu_turn = sim._turn
	f.amount = int(f.get("amount", 1)) + 1
	Ledger.skill(sim, actor, WU)


static func borrowed_wu(player: Dictionary) -> bool:
	return player.has("b34_l_wu")


static func turn_tail(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	if p.has("b34_l_wu") and int(p.b34_l_wu) < sim._turn:
		p.erase("b34_l_wu")
		sim._emit("skill_mark", {"actor": actor, "skill": LI, "mark": "无双", "amount": 0})


static func range_bonus(sim, actor: int) -> int:
	return int(sim._players[actor].get("b34_yang_range", 0)) if sim._has_skill(actor, YANG) else 0


static func _yangshi(sim, target: int) -> void:
	var weapon: String = sim._equipment(target, "weapon")
	var reach: int = sim._attack_reach(target, weapon)
	Ledger.skill(sim, target, YANG)
	if Ledger.seats(sim, target, false).all(func(peer: int) -> bool: return sim._native_attack_contains(target,peer,sim._distance(target, peer) <= reach)):
		for id: int in sim._deck.duplicate():
			if sim._cards[id].type == "sha":
				sim._deck.erase(id)
				sim._gain_hand(target, id, YANG)
				sim._emit("skill_gain", {"actor": target, "skill": YANG, "shown": sim._public_card(id), "amount": 1})
				CV.after_gain(sim, target, 1)
				return
	else:
		var p: Dictionary = sim._players[target]
		p.b34_yang_range = int(p.get("b34_yang_range", 0)) + 1
		sim._emit("skill_mark", {"actor": target, "skill": YANG, "mark": "攻击范围", "amount": p.b34_yang_range})


static func after_damage(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	var target := int(f.target)
	if not f.get("b34_yang_checked", false) and sim._present(target) and sim._has_skill(target, YANG):
		f.b34_yang_checked = true
		_yangshi(sim, target)
	if f.get("b34_li_checked", false) or f.effect != "sha" or actor < 0 or actor == target or not sim._present(actor) or not sim._present(target):
		return false
	if not sim._has_skill(actor, LI) or sim._zone_choices(target, true, actor).is_empty():
		return false
	f.b34_li_checked = true
	_frame(sim, actor, LI, "li_pick", {"target": target, "amount": int(f.get("amount", 1)), "picked": []})
	return true


static func on_sha_target(sim, f: Dictionary, target: int) -> bool:
	var actor := int(f.source)
	var p: Dictionary = sim._players[actor]
	var idx := int(f.declare_index)
	if (not sim._present(actor) or not sim._present(target) or not sim._has_skill(actor, ZHEN)
			or int(p.get("b34_zhen_turn", -1)) == sim._turn or int(f.get("b34_zhen_idx", -1)) == idx):
		return false
	var can_move := not Phases.field_options(sim, ZHEN, target).is_empty()
	if not can_move and sim._players[target].hand.is_empty():
		return false
	f.b34_zhen_idx = idx
	_frame(sim, actor, ZHEN, "zhen_mode", {"target": target, "amount": int(sim._distance(actor, target))})
	return true


static func _choice_id(sim, op: Dictionary) -> int:
	match op.action:
		"hidden": return -1
		"remove_judgment": return int(op.card)
	return int(sim._players[int(op.target)][String(op.action).trim_prefix("remove_")])


static func _li_options(sim, f: Dictionary, actor: int) -> Array[Dictionary]:
	var picked: Array = f.picked
	var opts: Array[Dictionary] = []
	if picked.size() < int(f.amount):
		for op: Dictionary in sim._zone_choices(int(f.target), true, actor):
			var id := _choice_id(sim, op)
			if id >= 0 and id in picked:
				continue
			if id < 0 and not sim._players[int(f.target)].hand.any(func(card: int) -> bool: return not picked.has(card)):
				continue
			if op.action == "hidden":
				op.label = "获得一张暗手牌"
			elif id >= 0:
				op.label = "获得【%s】" % C.card_name(String(op.effective))
				op.field_card = id
				op.card = -1
			opts.append(op)
	if not picked.is_empty():
		opts.append(Ledger.op(sim, f, "commit"))
	return opts


static func _card_classes(sim, ids: Array) -> Dictionary:
	var classes := {}
	for id: int in ids:
		var kind := String(C.definition(sim._cards[id].type).get("kind", ""))
		if not kind.is_empty():
			classes["trick" if kind in ["trick", "delayed"] else "basic" if kind == "basic" else "equip"] = true
	return classes


static func _duel_peers(sim, actor: int, original: int) -> Array[int]:
	if sim._native_no_more_uses(actor):
		return []
	return Ledger.seats(sim, actor, false).filter(func(target: int) -> bool:
		return target != original and sim._native_target_allowed(actor, target, "juedou"))


static func _li_take(sim, f: Dictionary, actor: int) -> void:
	var target := int(f.target)
	var ids: Array = f.picked
	var lion := false
	sim._native_move_begin()
	for id: int in ids:
		if sim._detach_judgment(target, id).is_empty():
			lion = sim._take(target, id) or lion
	sim._native_move_end()
	sim._gain_hand_many(actor, ids, LI)
	sim._emit("skill_taken", {"actor": actor, "target": target, "skill": LI, "amount": ids.size()})
	CV.after_gain(sim, actor, ids.size())
	if lion:
		sim._heal(target, target, "baiyin")
	var receipt: Array[int] = []
	sim._draw(target, ids.size(), receipt)
	if _card_classes(sim, ids + receipt).size() == 3:
		f.step = "li_choice"
	else:
		sim._frames.pop_back()


static func _zhen_move(sim, f: Dictionary) -> void:
	if not Phases.field_options(sim, ZHEN, int(f.target)).is_empty():
		f.step = "zhen_move"
	else:
		sim._frames.pop_back()


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var target := int(f.target)
	if not sim._present(owner) or not sim._present(target):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	var chooser := owner
	var optional := true
	match String(f.step):
		"li_pick":
			opts = _li_options(sim, f, owner)
		"li_choice":
			chooser = target
			optional = false
			if not _duel_peers(sim, owner, target).is_empty():
				var duel: Dictionary = Ledger.op(sim, f, "li_duel")
				duel.label = "指定另一名角色，让吕布对其使用决斗"
				opts.append(duel)
			if not sim._has_skill(target, "wushuang", true):
				var acquire: Dictionary = Ledger.op(sim, f, "li_acquire")
				acquire.label = "获得无双，直到自己下个回合结束"
				opts.append(acquire)
		"li_peer":
			chooser = target
			opts = Ledger._peers(sim, f, _duel_peers(sim, owner, target))
			optional = false
		"zhen_mode":
			var hand: bool = not sim._players[target].hand.is_empty()
			var movable := not Phases.field_options(sim, ZHEN, target).is_empty()
			var hp := int(sim._players[target].hp)
			var backwater: bool = hp > int(sim._players[owner].hp) or Ledger.seats(sim, owner).all(func(seat: int) -> bool: return int(sim._players[seat].hp) <= hp)
			for mode: String in ["drop", "move", "both"]:
				if (mode == "drop" and not hand) or (mode == "move" and not movable) or (mode == "both" and not (backwater and hand and movable)):
					continue
				var op: Dictionary = sim._opt("zhen_mode", -1, target, mode, ZHEN)
				op.label = {"drop": "弃其至多%d张手牌" % int(f.amount), "move": "移动其场上一张牌", "both": "背水：执行两项"}[mode]
				opts.append(op)
		"zhen_drop":
			var count := mini(int(f.amount), int(sim._players[target].hand.size()))
			for n in range(0, count + 1):
				var op: Dictionary = sim._opt("zhen_drop", -1, target, str(n), ZHEN)
				op.amount = n
				op.label = "弃置%d张暗手牌" % n
				opts.append(op)
			optional = false
		"zhen_move":
			opts = Phases.field_options(sim, ZHEN, target)
			optional = false
	Ledger.ask(sim, f, chooser, opts, optional, ASK)
	if not sim._choice.is_empty() and f.step == "li_pick":
		sim._choice.selected_count = f.picked.size()
		sim._choice.amount = f.amount


static func _li_select(sim, f: Dictionary, op: Dictionary) -> void:
	if op.action == "hidden":
		var hand: Array = sim._players[int(f.target)].hand.filter(func(id: int) -> bool: return not f.picked.has(id))
		f.picked.append(int(hand[sim._rng.pick(hand.size())]))
	else:
		f.picked.append(int(op.field_card))


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"li_pick":
			if op.action == "pc_zone_group":
				for choice: Dictionary in op.zone_choices:
					_li_select(sim, f, choice)
				Ledger.skill(sim, actor, LI)
				_li_take(sim, f, actor)
			elif op.action == "commit":
				Ledger.skill(sim, actor, LI)
				_li_take(sim, f, actor)
			else:
				_li_select(sim, f, op)
		"li_choice":
			if op.action == "li_duel":
				f.step = "li_peer"
			else:
				sim._players[actor].b34_l_wu = sim._turn
				sim._frames.pop_back()
				sim._emit("skill_mark", {"actor": actor, "skill": LI, "mark": "无双", "amount": 1, "native_spell_id": 66})
		"li_peer":
			sim._frames.pop_back()
			sim._native_virtual_trick(int(f.source), "juedou", [int(op.target)], [], LI, -1, 0, int(f.source))
		"zhen_mode":
			sim._players[actor].b34_zhen_turn = sim._turn
			sim._emit("skill", {"actor": actor, "target": f.target, "skill": ZHEN})
			f.mode = String(op.effective)
			if f.mode == "move":
				_zhen_move(sim, f)
			else:
				f.step = "zhen_drop"
		"zhen_drop":
			var target := int(f.target)
			sim._native_move_begin()
			for _i in range(int(op.amount)):
				var hand: Array = sim._players[target].hand
				if hand.is_empty():
					break
				sim._discard_held(target, int(hand[sim._rng.pick(hand.size())]), ZHEN, false, false, actor)
			sim._native_move_end()
			if f.mode == "both":
				_zhen_move(sim, f)
			else:
				sim._frames.pop_back()
		"zhen_move":
			sim._frames.pop_back()
			Phases.commit_field(sim, actor, op)
