extends RefCounted
## Special tricks with a fully specified local effect. Nothing is injected into
## standard decks. The kernel owns material movement, snapshots and decisions.

const C := preload("res://content/identity_catalog.gd")
const S := preload("res://content/pc_special_cards.gd")
const M := preload("res://content/identity_military_deck.gd")
const Gear := preload("res://rules/military_equipment.gd")
const DECISIONS := ["sp_beauty_give", "sp_choose_mark", "sp_respond", "sp_take",
	"sp_give_back", "sp_balance_discard", "sp_balance_give", "sp_blessing"]


static func append_options(sim, opts: Array[Dictionary], actor: int, id: int, effect: String) -> void:
	if effect == "putiantongqing":
		opts.append(sim._opt("use", id, actor, effect))
		return
	if effect == "tiaojiyanmei" and sim._players[actor].hand.has(id):
		opts.append(sim._opt("recast", id, -1, effect))
	var seats: Array[int] = []
	for offset in sim._seat_count:
		var target: int = (actor + offset) % sim._seat_count
		var p: Dictionary = sim._players[target]
		if not p.alive or (actor == target and effect != "tiaojiyanmei"):
			continue
		if effect == "meirenji" and (p.hand.is_empty() or (sim._visible_sex(target) != 0 if sim._native_batch03() else C.hero_is_female(p.hero))):
			continue
		if effect == "mantianguohai" and not sim._can_dismantle(p):
			continue
		if effect == "mantianguohai":
			_pair_option(sim, opts, actor, id, effect, [target])
		elif effect != "tiaojiyanmei":
			opts.append(sim._opt("use", id, target, effect))
		seats.append(target)
	if effect not in S.MULTI_PICK:
		return
	for i in seats.size():
		for j in range(i + 1, seats.size()):
			var left := seats[i]
			var right := seats[j]
			if effect == "tiaojiyanmei" and _declared_count(sim, left, id) == _declared_count(sim, right, id):
				continue
			_pair_option(sim, opts, actor, id, effect, [left, right])


static func _pair_option(sim, opts: Array[Dictionary], actor: int, id: int, effect: String, targets: Array) -> void:
	var option: Dictionary = sim._opt("use", id, actor, effect)
	option.targets = targets
	for seat: int in targets:
		option.id += ":%d" % seat
	opts.append(option)


static func _declared_count(sim, seat: int, id: int) -> int:
	var h: Array = sim._players[seat].hand
	return h.size() - int(h.has(id))


static func prepare_group(sim, f: Dictionary) -> void:
	if f.effect == "tiaojiyanmei":
		var a := int(f.targets[0])
		var b := int(f.targets[1])
		f.sp_high = a if sim._players[a].hand.size() > sim._players[b].hand.size() else b
		f.sp_discard = -1
	elif f.effect == "mantianguohai":
		f.sp_returns = []


static func begin_effect(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	f.step = sim._after_card_target(f)
	if not sim._players[target].alive:
		return
	match f.effect:
		"xiaolicangdao":
			var p: Dictionary = sim._players[target]
			sim._draw(target, mini(5, int(p.max_hp) - int(p.hp)))
			_damage(sim, f, actor, target)
		"binglinchengxiax":
			f.sp_reveal = []
			for _i in 4:
				var id: int = sim._pop_draw()
				if id < 0:
					break
				sim._ordering.append(id)
				f.sp_reveal.append(id)
			if not f.sp_reveal.is_empty():
				sim._emit("sp_reveal", {"actor": actor, "target": target, "card": f.effect,
					"materials": f.sp_reveal.map(sim._public_card)})
				f.step = "sp_siege"
		"meirenji":
			f.sp_women = []
			for offset in range(1, sim._seat_count):
				var seat: int = (actor + offset) % sim._seat_count
				if sim._players[seat].alive and (sim._visible_sex(seat) == 1 if sim._native_batch03() else C.hero_is_female(sim._players[seat].hero)):
					f.sp_women.append(seat)
			f.step = "sp_beauty"
		"qizhengxiangsheng":
			var opts: Array[Dictionary] = [sim._opt("sp_unexpected"), sim._opt("sp_orthodox")]
			sim._open("sp_choose_mark", actor, opts, f)
		"mantianguohai":
			_open_take(sim, f, true)
		"tiaojiyanmei":
			if target != f.sp_high:
				sim._draw(target, 1)
			else:
				var opts := _cards(sim, target, "discard", true)
				if not opts.is_empty():
					sim._open("sp_balance_discard", target, opts, f)
		"putiantongqing":
			if sim._can_recover(target):
				var opts: Array[Dictionary] = [sim._opt("sp_heal"), sim._opt("sp_draw")]
				sim._open("sp_blessing", target, opts, f)
			else:
				sim._draw(target, 1)


static func end_group(sim, f: Dictionary) -> void:
	f.step = "finish"
	var actor := int(f.source)
	if not sim._players[actor].alive:
		return
	if f.effect == "mantianguohai":
		f.step = "sp_return"
	elif f.effect == "tiaojiyanmei":
		var id := int(f.sp_discard)
		if id < 0 or not sim._discard.has(id) or sim._players[f.targets[0]].hand.size() != sim._players[f.targets[1]].hand.size():
			return
		var opts: Array[Dictionary] = []
		for p: Dictionary in sim._players:
			if p.alive:
				opts.append(sim._opt("give_to", -1, int(p.id), f.effect))
		opts.append(sim._opt("pass"))
		sim._open("sp_balance_give", actor, opts, f)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	match f.step:
		"sp_siege":
			if sim._players[actor].alive and sim._players[target].alive:
				for id: int in f.sp_reveal:
					if sim._cards[id].type == "sha":
						f.sp_reveal.erase(id)
						Gear.begin_sha(sim, actor, target, [id], "", false, [], true, 0, "", -1, {"m22_siege_ref":f.id} if f.has("m22_xie_owner") else {})
						return
			restore_reveal(sim, f)
			f.step = "finish"
		"sp_beauty":
			var h: Array = sim._players[target].hand
			if sim._players[actor].alive and sim._players[target].alive and not h.is_empty():
				while not f.sp_women.is_empty():
					var seat: int = f.sp_women.pop_front()
					if not sim._players[seat].alive:
						continue
					var id: int = h[sim._rng.pick(h.size())]
					_give(sim, target, seat, id, f.effect)
					var opts := _cards(sim, seat, "select", false)
					sim._open("sp_beauty_give", seat, opts, f)
					return
			f.step = "finish"
			if sim._players[actor].alive and sim._players[target].alive:
				var diff: int = sim._players[actor].hand.size() - h.size()
				if diff != 0:
					_damage(sim, f, actor if diff < 0 else target, target if diff < 0 else actor)
		"sp_qz_answer":
			if sim._native_court_no_reply(f, target):
				answer_qizheng(sim, f, "")
				return
			var opts: Array[Dictionary] = sim._responses(target, "sha", false)
			opts.append_array(sim._responses(target, "shan", false))
			Gear.append_spear(sim, opts, target, false)
			if opts.is_empty():
				answer_qizheng(sim, f, "")
			else:
				opts.append(sim._opt("pass"))
				sim._open("sp_respond", target, opts, f)
		"sp_return":
			while not f.sp_returns.is_empty():
				var seat: int = f.sp_returns.pop_front()
				if not sim._players[seat].alive:
					continue
				var opts := _cards(sim, actor, "select", true)
				if not opts.is_empty():
					f.target = seat
					sim._open("sp_give_back", actor, opts, f)
					return
			f.step = "finish"


static func restore_reveal(sim, f: Dictionary) -> void:
	for i in range(f.sp_reveal.size() - 1, -1, -1):
		var id := int(f.sp_reveal[i])
		if sim._ordering.has(id):
			sim._ordering.erase(id)
			sim._deck.push_front(id)
	f.sp_reveal.clear()


static func answer_qizheng(sim, f: Dictionary, response: String) -> void:
	if response.is_empty():
		sim._native_missed_reply(f, int(f.target))
	var source := int(f.source)
	var target := int(f.target)
	sim._emit("sp_mark", {"actor": source, "target": target, "require": f.sp_mark, "response": response})
	f.step = "finish"
	if f.sp_mark == response:
		return
	if f.sp_mark == "sha":
		_damage(sim, f, source, target)
	elif sim._players[source].alive:
		_open_take(sim, f, false)


static func apply(sim, kind: String, actor: int, op: Dictionary, f: Dictionary) -> void:
	var id := int(op.card)
	match kind:
		"sp_beauty_give":
			_give(sim, actor, int(f.source), id, f.effect)
		"sp_choose_mark":
			f.sp_mark = "sha" if op.action == "sp_unexpected" else "shan"
			f.step = "sp_qz_answer"
		"sp_respond":
			if op.action == "pass":
				answer_qizheng(sim, f, "")
			else:
				sim._respond_option(actor, op, int(f.source))
				answer_qizheng(sim, f, op.effective)
		"sp_take":
			sim._snatch_card(actor, int(f.target), op, f.effect)
			if f.effect == "mantianguohai":
				f.sp_returns.append(int(f.target))
		"sp_give_back":
			_give(sim, actor, int(f.target), id, f.effect)
		"sp_balance_discard":
			sim._discard_held(actor, id, f.effect)
			f.sp_discard = id
		"sp_balance_give":
			if op.action == "give_to":
				var seat := int(op.target)
				var recovered := int(f.sp_discard)
				sim._discard.erase(recovered)
				sim._players[seat].hand.append(recovered)
				if sim._native_batch05():sim._native_b5_hand_gain(seat,[recovered])
				sim._emit("sp_reclaim", {"actor": actor, "target": seat, "card": f.effect,
					"shown": sim._public_card(recovered)})
		"sp_blessing":
			if op.action == "sp_heal":
				sim._heal(int(f.source), actor, f.effect)
			else:
				sim._draw(actor, 1)


static func _open_take(sim, f: Dictionary, judgment: bool) -> void:
	var opts: Array[Dictionary] = sim._zone_choices(int(f.target), judgment)
	if not opts.is_empty():
		sim._open("sp_take", int(f.source), opts, f)


static func _cards(sim, seat: int, action: String, include_gear: bool) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id: int in sim._players[seat].hand:
		opts.append(sim._opt(action, id))
	if include_gear:
		for slot: String in M.SLOTS:
			var id := int(sim._players[seat][slot])
			if id >= 0:
				opts.append(sim._opt(action, id))
	return opts


static func _give(sim, actor: int, to: int, id: int, effect: String) -> void:
	var was_hidden: bool = sim._players[actor].hand.has(id)
	var heal: bool = sim._take(actor, id)
	sim._gain_hand(to, id)
	var event := {"actor": actor, "target": to, "card": effect, "amount": 1}
	if not was_hidden:
		event.shown = sim._public_card(id)
	sim._emit("sp_give", event)
	if heal:
		sim._heal(actor, actor, "baiyin")


static func _damage(sim, f: Dictionary, from: int, to: int) -> void:
	sim._new_frame("damage", {"source": from, "target": to, "material": f.material, "effect": f.effect})
