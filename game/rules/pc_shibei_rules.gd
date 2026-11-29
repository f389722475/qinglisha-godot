extends RefCounted
## Mode-owned policies; the shared stack still owns physical zones and prompts.
const C := preload("res://content/identity_catalog.gd")
const Gz := preload("res://rules/pc_guozhan_rules.gd")
const GROUP := ["gz_diaohu", "gz_huoshao", "gz_luli", "gz_feast", "gz_chiling"]
const DECISIONS := ["sb_feast", "sb_chiling", "sb_flood", "sb_xie_pay", "sb_mirror", "sb_lianheng", "sb_seal"]


static func fresh_turn() -> Dictionary:
	return {"extra_due": false, "extra_next": false, "end_cleaned": false, "lianheng": false}


static func present_order(sim, origin: int) -> Array[int]:
	var order: Array[int] = []
	var count: int = sim._seat_count
	for i in count:
		var seat := (origin + i) % count
		if sim._present(seat):
			order.append(seat)
	return order


static func seal_active(sim, seat: int) -> bool:
	return (sim._present(seat) and not String(sim._players[seat].role).is_empty()
		and sim._equipment(seat, "treasure") == "gz_yuxi")


static func major_camps(sim) -> Array[String]:
	var mult := {}
	var best := 1
	for p: Dictionary in sim._players:
		var seat := int(p.id)
		if not sim._present(seat) or String(p.role).is_empty():
			continue
		if seal_active(sim, seat):
			var seal: Array[String] = [String(p.role)]
			return seal
		var count := int(mult.get(p.role, 0)) + 1
		mult[p.role] = count
		best = maxi(best, count)
	var result: Array[String] = []
	if best >= 2:
		for camp: String in mult:
			if int(mult[camp]) == best:
				result.append(camp)
	return result


static func prevent_link(sim, seat: int) -> bool:
	if sim._equipment(seat, "armor") != "gz_mingguang":
		return false
	var majors := major_camps(sim)
	return not majors.is_empty() and not majors.has(sim._players[seat].role)


static func fire_armor(sim, f: Dictionary, target: int) -> bool:
	return sim._equipment(target, "armor") == "gz_mingguang" and (
		f.effect in ["gz_huoshao", "huogong"] or (f.effect == "sha" and f.get("nature") == "fire"))


static func reveal_locked(sim, seat: int) -> bool:
	for f: Dictionary in sim._frames:
		if f.get("sb_qinglong", []).has(seat):
			return true
	return false


static func valid_halberd(sim, targets: Array) -> bool:
	var camps := {}
	for seat: int in targets:
		var camp: String = sim._players[seat].role
		if not camp.is_empty():
			if camps.has(camp):
				return false
			camps[camp] = true
	return true


static func _queue_targets(sim, actor: int, order: Array[int]) -> Array[int]:
	if order.size() < 2:
		return []
	var next: int = order[1] # present_order starts at the user
	var first := [next]
	var camp: String = sim._players[next].role
	if order.size() < 4 or camp.is_empty() or camp.begins_with("wild_"):
		return [next]
	for step in [-1, 1]:
		for i in range(1, order.size()):
			var seat: int = order[posmod(1 + step * i, order.size())]
			if sim._players[seat].role != camp:
				break
			if not first.has(seat):
				first.append(seat)
	var targets: Array[int] = []
	for seat: int in order:
		if first.has(seat):
			targets.append(seat)
	return targets


static func _group(sim, opts: Array[Dictionary], id: int, effect: String, target: int, targets: Array) -> void:
	if targets.is_empty():
		return
	var option: Dictionary = sim._opt("use", id, target, effect)
	option.targets = targets
	for seat: int in targets:
		option.id += ":%d" % seat
	opts.append(option)


static func append_options(sim, opts: Array[Dictionary], actor: int, id: int, effect: String) -> void:
	var order := present_order(sim, actor)
	var own: String = sim._players[actor].role
	match effect:
		"gz_diaohu":
			for i in range(1, order.size()):
				_group(sim, opts, id, effect, order[i], [order[i]])
				for j in range(i + 1, order.size()):
					_group(sim, opts, id, effect, order[i], [order[i], order[j]])
		"gz_huoshao":
			_group(sim, opts, id, effect, actor, _queue_targets(sim, actor, order))
		"gz_chiling":
			_group(sim, opts, id, effect, actor, order.filter(
				func(seat: int) -> bool: return String(sim._players[seat].role).is_empty()))
		"gz_luli":
			opts.append(sim._opt("recast", id, -1, effect))
			var large := major_camps(sim)
			if not large.is_empty():
				var big := order.filter(func(seat: int) -> bool: return large.has(sim._players[seat].role))
				var small := order.filter(func(seat: int) -> bool: return not large.has(sim._players[seat].role))
				_group(sim, opts, id, effect, actor, big)
				_group(sim, opts, id, effect, actor, small)
		"gz_feast":
			if own.is_empty():
				return
			var used := {}
			for other: int in order:
				var camp: String = sim._players[other].role
				if other == actor or camp.is_empty() or camp == own or used.has(camp):
					continue
				used[camp] = true
				_group(sim, opts, id, effect, other, order.filter(
					func(seat: int) -> bool: return seat == actor or sim._players[seat].role == camp))
		"gz_shuiyan":
			for other: int in order:
				if other != actor and not equipment_ids(sim, other).is_empty():
					opts.append(sim._opt("use", id, other, effect))
		"gz_xietianzi":
			if major_camps(sim).has(own):
				opts.append(sim._opt("use", id, actor, effect))
		_:
			opts.append(sim._opt("use", id, actor, effect))


static func equipment_ids(sim, seat: int) -> Array[int]:
	var result: Array[int] = []
	for slot: String in sim._equip_slots():
		var id := int(sim._players[seat][slot])
		if id >= 0:
			result.append(id)
	return result


static func begin_effect(sim, f: Dictionary) -> void:
	var source := int(f.source)
	var target := int(f.target)
	match f.effect:
		"gz_diaohu":
			sim._players[target].sb_away = true
			sim._emit("seat_away", {"actor": source, "target": target, "card": f.effect})
			f.step = "next_target"
		"gz_huoshao":
			f.step = "next_target"
			_damage(sim, f, target, "fire")
		"gz_luli":
			if sim._players[target].linked:
				sim._draw(target, 1)
			else:
				sim._set_linked(target, true, f.effect)
			f.step = "next_target"
		"gz_feast":
			var options: Array[Dictionary] = [sim._opt("sb_draw")]
			if sim._can_recover(target):
				options.append(sim._opt("sb_heal"))
			sim._open("sb_feast", target, options, f)
			sim._choice.amount = f.targets.size() - 1 if source == target else 1
		"gz_chiling":
			var options: Array[Dictionary] = []
			if not reveal_locked(sim, target):
				options.append(sim._opt("sb_show_main"))
				options.append(sim._opt("sb_show_vice"))
			for id: int in sim._owned_cards(target):
				if C.definition(sim._cards[id].type).kind in sim._equip_slots():
					options.append(sim._opt("sb_gear_discard", id))
			options.append(sim._opt("sb_lose_hp"))
			sim._open("sb_chiling", target, options, f)
		"gz_shuiyan":
			if not equipment_ids(sim, target).is_empty():
				var choices: Array[Dictionary] = [sim._opt("sb_strip"), sim._opt("sb_lightning_damage")]
				sim._open("sb_flood", target, choices, f)
			else:
				f.step = "finish"
				_damage(sim, f, target, "thunder")
		"gz_xietianzi":
			f.step = "finish"
			sim._sb.extra_due = true
			sim._advance_phase("discard")


static func _damage(sim, f: Dictionary, target: int, nature: String) -> void:
	sim._new_frame("damage", {"source": int(f.source), "target": target, "material": int(f.material),
		"effect": f.effect, "amount": 1, "nature": nature})


static func start_damage_window(sim, f: Dictionary, target: int, amount: int) -> bool:
	if (f.get("ignore_armor", false) or f.get("sb_mirror_asked", false)
			or sim._equipment(target, "armor") != "gz_huxin" or amount < int(sim._players[target].hp)):
		return false
	f.sb_mirror_asked = true
	var options: Array[Dictionary] = [sim._opt("sb_protect"), sim._opt("pass")]
	sim._open("sb_mirror", target, options, f)
	sim._choice.amount = amount
	return true


static func complete_turn(sim) -> bool:
	if not sim._sb.end_cleaned:
		for p: Dictionary in sim._players:
			if p.sb_away:
				p.sb_away = false
				sim._emit("seat_return", {"target": p.id, "card": "gz_diaohu"})
		sim._sb.end_cleaned = true
	if sim._sb.extra_due:
		sim._sb.extra_due = false
		if sim._present(sim._active):
			var options: Array[Dictionary] = []
			for id: int in sim._owned_cards(sim._active):
				options.append(sim._opt("sb_extra_pay", id))
			if not options.is_empty():
				options.append(sim._opt("pass"))
				sim._open("sb_xie_pay", sim._active, options)
				return true
	return false


static func queue_play_start(sim) -> void:
	if not seal_active(sim, sim._active):
		return
	var actor: int = sim._active
	var options: Array[Dictionary] = []
	for target: int in present_order(sim, actor):
		var p: Dictionary = sim._players[target]
		if target != actor and (not p.hand.is_empty() or int(p.gz_revealed) != 3):
			options.append(sim._opt("sb_look", -1, target, "gz_zhibi", "gz_yuxi"))
	if not options.is_empty():
		sim._new_frame("sb_seal", {"source": actor, "effect": "gz_yuxi", "options": options})


static func append_lianheng(sim, opts: Array[Dictionary], actor: int) -> void:
	if sim._sb.lianheng or not sim._players[actor].hand.any(
			func(id: int) -> bool: return bool(sim._cards[id].get("lianheng", false))):
		return
	var own: String = sim._players[actor].role
	for other: int in present_order(sim, actor):
		if other == actor:
			continue
		var camp: String = sim._players[other].role
		if camp.is_empty() or (not own.is_empty() and camp != own):
			opts.append(sim._opt("sb_lianheng_begin", -1, other))


static func lianheng_step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var options: Array[Dictionary] = []
	if f.picked.size() < 3:
		for id: int in sim._players[actor].hand:
			if sim._cards[id].get("lianheng", false) and not f.picked.has(id):
				options.append(sim._opt("sb_select_marked", id))
	if not f.picked.is_empty():
		options.append(sim._opt("sb_send"))
	options.append(sim._opt("pass"))
	sim._open("sb_lianheng", actor, options, f)
	sim._choice.picked = f.picked.duplicate()


static func apply(sim, kind: String, actor: int, op: Dictionary) -> void:
	if kind == "sb_xie_pay":
		if op.action == "sb_extra_pay":
			sim._discard_held(actor, int(op.card), "gz_xietianzi")
			sim._sb.extra_next = true
			sim._emit("extra_turn", {"actor": actor, "card": "gz_xietianzi"})
		return
	var f: Dictionary = sim._frames.back()
	match kind:
		"sb_feast":
			var self_target := actor == int(f.source)
			var amount: int = f.targets.size() - 1 if self_target else 1
			if op.action == "sb_heal":
				for i in amount:
					if sim._can_recover(actor):
						sim._heal(int(f.source), actor, f.effect)
			else:
				sim._draw(actor, amount)
				if not self_target:
					sim._set_linked(actor, false, f.effect)
			f.step = "next_target"
		"sb_chiling":
			f.step = "next_target"
			match op.action:
				"sb_show_main", "sb_show_vice":
					Gz.reveal(sim, actor, 1 if op.action == "sb_show_main" else 2, false)
					sim._draw(actor, 1)
					Gz.check_end(sim)
				"sb_gear_discard":
					sim._discard_held(actor, int(op.card), f.effect)
				"sb_lose_hp":
					sim._players[actor].hp -= 1
					sim._emit("hp_loss", {"actor": actor, "source": int(f.source), "amount": 1, "card": f.effect})
					if sim._players[actor].hp <= 0:
						sim._emit("dying", {"actor": actor, "source": -1})
						sim._new_frame("rescue", {"source": -1, "target": actor,
							"cursor": 0, "origin": sim._active})
		"sb_flood":
			f.step = "finish"
			if op.action == "sb_strip":
				for id: int in equipment_ids(sim, actor):
					sim._discard_held(actor, id, f.effect)
			else:
				_damage(sim, f, actor, "thunder")
		"sb_mirror":
			if op.action == "sb_protect":
				sim._discard_equipment(actor, "armor", "gz_huxin")
				sim._emit("damage_prevented", {"actor": actor, "source": int(f.source), "amount": f.amount,
					"card": f.effect, "skill": "gz_huxin"})
				sim._frames.pop_back()
			else:
				f.step = "damage_apply"
		"sb_lianheng":
			if op.action == "sb_select_marked":
				f.picked.append(int(op.card))
				return
			if op.action == "sb_send":
				var target := int(f.target)
				for id: int in f.picked:
					sim._take(actor, id)
					sim._players[target].hand.append(id)
				sim._sb.lianheng = true
				sim._emit("lianheng", {"actor": actor, "target": target, "amount": f.picked.size()})
				if not String(sim._players[target].role).is_empty():
					sim._draw(actor, f.picked.size())
			sim._frames.pop_back()
		"sb_seal":
			var target := int(op.target)
			sim._frames.pop_back()
			sim._emit("skill", {"actor": actor, "skill": "gz_yuxi"})
			sim._new_frame("card", {"source": actor, "target": target, "effect": "gz_zhibi", "material": -1})
			sim._emit("use", {"actor": actor, "target": target, "card": "gz_zhibi", "virtual": true})
