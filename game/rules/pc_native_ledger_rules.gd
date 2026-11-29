extends RefCounted
## Native PC 4.6.1.0: ShenShi, JianXiang, MingRen, ZhenLiang,
## ZhengRong, HongJu, QingCe, KongSheng, LiangYin and QingJianNew.
## Every pile holds original card IDs. Offers do not transfer ownership.

const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Reaction := preload("res://rules/pc_native_reaction_rules.gd")
const FRAME := "pc_hero_ledger"
const ASK := "pc_hero_ledger_choice"
const PLAY := "pc_hero_ledger_play"
const PILES := ["ren", "rong", "kongsheng", "qingjian"]


static func seats(sim, owner: int, include := true) -> Array[int]:
	var result: Array[int] = []
	for offset in range(0 if include else 1, sim._seat_count):
		var seat: int = sim._seat_offset(owner, offset)
		if sim._present(seat):
			result.append(seat)
	return result


static func hand_use_window(sim, actor: int) -> bool:
	# Retail SpellAutoBase checks the private request useType, not whether
	# this particular card currently has a legal target or Sha quota.
	return int(sim._choice.get("actor", -1)) == actor and sim._choice.get("kind", "") in [
		"play", "counter", "dodge", "duel", "aoe_sha", "collateral_sha", "rescue",
	]


static func skill(sim, actor: int, key: String) -> void:
	sim._emit("skill", {"actor": actor, "skill": key})


static func start(sim, actor: int, key: String, fields: Dictionary = {}) -> void:
	var frame := {"source": actor, "target": -1, "effect": key}
	frame.merge(fields, true)
	sim._new_frame(FRAME, frame)


static func op(sim, f: Dictionary, action: String, id := -1, target := -1) -> Dictionary:
	return sim._opt(action, id, target, f.effect, f.effect)


static func ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], optional := false, request := ASK) -> void:
	if optional:
		opts.append(sim._opt("pass"))
	if opts.is_empty():
		sim._frames.pop_back()
	else:
		sim._open(request, actor, opts, f)
		sim._choice.stage = f.step


static func _peers(sim, f: Dictionary, candidates: Array, action := "choose_peer") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for peer: int in candidates:
		if sim._present(peer):
			result.append(op(sim, f, action, -1, peer))
	return result


static func give(sim, source: int, target: int, id: int, skill: String) -> void:
	if sim._native_sp_vehicle_stays(source, id, skill):
		return
	var face_up: bool = not sim._players[source].hand.has(id)
	var lost_lion: bool = sim._take(source, id, face_up)
	sim._gain_hand(target, id)
	var event := {"actor": source, "target": target, "skill": skill, "amount": 1}
	if face_up:
		event.shown = sim._public_card(id)
	sim._emit("skill_given", event)
	CV.after_gain(sim, target, 1)
	if lost_lion:
		sim._heal(source, source, "baiyin")


static func he(sim, seat: int) -> Array[int]:
	var ids: Array[int] = sim._players[seat].hand.duplicate()
	for slot: String in sim._equip_slots():
		var equipped := int(sim._players[seat][slot])
		if equipped >= 0:
			ids.append(equipped)
	return ids


static func _select(sim, f: Dictionary, ids: Array, action := "select") -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id: int in ids:
		opts.append(op(sim, f, action, id))
	return opts


static func pile(sim, seat: int, key: String) -> Array:
	return sim._players[seat].get("v5_piles", {}).get(key, [])


static func _assign(sim, seat: int, key: String, ids: Array) -> void:
	var p: Dictionary = sim._players[seat]
	if not p.has("v5_piles"):
		p.v5_piles = {}
	p.v5_piles[key] = ids
	sim._native_observe_prediction(seat, ids)


static func _enqueue(sim, owner: int, ability: String, mode: String, fields := {}) -> void:
	var queue: Array = sim._v5_state.get("ledger_queue", [])
	var row := {"owner": owner, "ability": ability, "step": mode}
	row.merge(fields, true)
	queue.append(row)
	sim._v5_state.ledger_queue = queue


static func pile_changed(sim, gaining: bool) -> void:
	if not sim._native_v5():
		return
	var ability := "lower" if gaining else "higher"
	for owner: int in seats(sim, sim._active):
		if sim._has_skill(owner, "liangyin"):
			_enqueue(sim, owner, "liangyin", ability)
	sim._native_zhoufei_pile_changed(gaining)


static func on_gain(sim, actor: int) -> void:
	if not sim._native_v5() or sim._phase in ["setup", "opening_hand", "hero_setup", "finished"]:
		return
	var p: Dictionary = sim._players[actor]
	if (not sim._present(actor) or (sim._phase == "draw" and actor == sim._active)
			or p.get("v5_qingjian_used", -1) == sim._turn or p.get("v5_qingjian_pending", false)
			or not sim._has_skill(actor, "qingjian")):
		return
	p.v5_qingjian_pending = true
	_enqueue(sim, actor, "qingjian", "hold")


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("ledger_queue", [])
	while not queue.is_empty():
		var row: Dictionary = queue.pop_front()
		var owner := int(row.owner)
		if not sim._present(owner) or not sim._has_skill(owner, row.ability):
			if row.ability == "qingjian":
				sim._players[owner].erase("v5_qingjian_pending")
			continue
		var data := row.duplicate()
		data.erase("owner")
		data.erase("ability")
		start(sim, owner, row.ability, data)
		return true
	return false


static func _park(sim, owner: int, key: String, ids: Array, original: int, ability: String) -> void:
	var recover := false
	var stored := pile(sim, owner, key)
	for id: int in ids:
		recover = sim._take(original, id, key == "rong") or recover
		stored.append(id)
	_assign(sim, owner, key, stored)
	pile_changed(sim, false)
	var event := {"actor": owner, "source": original, "pile": key, "amount": ids.size(), "skill": ability}
	if key == "rong":
		event.materials = ids.map(func(id: int) -> Dictionary: return sim._public_card(id))
	sim._emit("general_store", event)
	if recover:
		sim._heal(original, original, "baiyin")


static func _redeem(sim, owner: int, key: String, ids: Array, recipient: int) -> void:
	for id: int in ids:
		pile(sim, owner, key).erase(id)
		sim._gain_hand(recipient, id)
	pile_changed(sim, true)
	sim._emit("general_take", {"actor": recipient, "source": owner, "pile": key, "amount": ids.size()})


static func shenshi_marked(sim, seat: int, id: int) -> bool:
	if seat < 0 or seat >= sim._players.size() or id < 0 or id not in sim._players[seat].hand:
		return false
	for row: Dictionary in sim._v5_state.get("shenshi_gifts", []):
		if int(row.to) == seat and int(row.card) == id and int(row.turn) == sim._turn and not row.lost:
			return true
	return false


static func on_loss(sim, owner: int, id: int) -> void:
	if not sim._native_v5():
		return
	var tracked: Array = sim._v5_state.get("shenshi_gifts", [])
	for gift: Dictionary in tracked:
		if gift.to == owner and gift.card == id:
			gift.lost = true


static func cleanup(sim, owner: int) -> void:
	var keys := PILES
	if sim._native_batch02_advanced():
		keys = PILES.duplicate()
		for key: String in sim._players[owner].get("v5_piles", {}):
			if ((sim._native_batch05() and key in [sim.Bells10.PILE,sim.Province9.PILE,sim.Zhou13.PILE]) or key.begins_with("jie_kongsheng:") or (sim._native_batch02_routes() and key == "duanyang")
					or (sim._native_batch02_tactics() and key in ["mou_ren", "mou_stars", "mou_hu", "mou_qingjian", "mou_qian_reserve", "mou_jingce", "zhengjing"])):
				keys.append(key)
	for key: String in keys:
		var cards := pile(sim, owner, key)
		for id: int in cards:
			sim._to_discard(id)
		cards.clear()


static func setup(sim) -> bool:
	for owner: int in seats(sim, sim._active):
		var p: Dictionary = sim._players[owner]
		if not p.get("v5_mingren_setup", false) and sim._has_skill(owner, "mingren"):
			p.v5_mingren_setup = true
			skill(sim, owner, "mingren")
			sim._draw(owner, 1)
			if not p.hand.is_empty():
				start(sim, owner, "mingren", {"step": "initial"})
				return true
	return false


static func prepare(sim, owner: int) -> bool:
	var p: Dictionary = sim._players[owner]
	if (not p.get("v5_hongju", false) and sim._has_skill(owner, "hongju")
			and sim._native_awaken_condition(owner, "hongju", pile(sim, owner, "rong").size() >= 3
			and sim._players.any(func(other: Dictionary) -> bool: return not other.alive))):
		p.v5_hongju = true
		skill(sim, owner, "hongju")
		sim._draw(owner, pile(sim, owner, "rong").size())
		start(sim, owner, "hongju", {"pairs": [], "step": "choose_old"})
		return true
	if not sim._hero_turn.get("v5_kongsheng_checked", false) and sim._has_skill(owner, "kongsheng"):
		sim._hero_turn.v5_kongsheng_checked = true
		if not he(sim, owner).is_empty():
			start(sim, owner, "kongsheng", {"step": "hold", "picked": []})
			return true
	return false


static func end_phase(sim, owner: int) -> bool:
	if not sim._present(owner):
		return false
	if not sim._hero_turn.get("v5_mingren_end", false) and sim._has_skill(owner, "mingren"):
		sim._hero_turn.v5_mingren_end = true
		if not pile(sim, owner, "ren").is_empty() and not sim._players[owner].hand.is_empty():
			start(sim, owner, "mingren", {"step": "swap"})
			return true
	if not sim._hero_turn.get("v5_kongsheng_end", false) and not pile(sim, owner, "kongsheng").is_empty():
		sim._hero_turn.v5_kongsheng_end = true
		start(sim, owner, "kongsheng", {"step": "retrieve"})
		return true
	return false


static func turn_end(sim) -> bool:
	var gifts: Array = sim._v5_state.get("shenshi_gifts", [])
	var processed := false
	for row: Dictionary in gifts.duplicate():
		if row.turn != sim._turn:
			continue
		gifts.erase(row)
		processed = true
		if not row.lost and sim._present(int(row.from)):
			var owner := int(row.from)
			sim._draw(owner, maxi(0, 4 - sim._players[owner].hand.size()))
	for owner: int in seats(sim, sim._active):
		var p: Dictionary = sim._players[owner]
		if int(p.get("v5_qingjian_turn", sim._turn)) < sim._turn and not pile(sim, owner, "qingjian").is_empty():
			p.v5_qingjian_turn = sim._turn
			start(sim, owner, "qingjian", {"step": "release", "released": 0})
			return true
	return processed


static func _extreme(sim, candidates: Array[int], high: bool) -> Array[int]:
	var count := -1 if high else 10000
	var result: Array[int] = []
	for peer: int in candidates:
		var n: int = sim._players[peer].hand.size()
		if n == count:
			result.append(peer)
		elif (n > count if high else n < count):
			count = n
			result = [peer]
	return result


static func before_card(sim, f: Dictionary) -> bool:
	if f.get("delay_resolution", false) or f.step not in ["start", "sha_specify"]:
		return false
	var actor := int(f.source)
	var targets: Array = f.get("sha_targets", f.get("targets", [int(f.target)]))
	if not f.get("v5_zr_counted", false):
		f.v5_zr_counted = true
		if (sim._present(actor) and actor == sim._active and sim._phase == "play" and sim._has_skill(actor, "zhengrong")
				and targets.any(func(peer: int) -> bool: return peer != actor and sim._present(peer))):
			var count := int(sim._hero_turn.get("v5_zhengrong", 0)) + 1
			sim._hero_turn.v5_zhengrong = count
			var candidates := seats(sim, actor, false).filter(func(peer: int) -> bool: return not he(sim, peer).is_empty())
			if count % 2 == 0 and not candidates.is_empty():
				skill(sim, actor, "zhengrong")
				start(sim, actor, "zhengrong", {"eligible": candidates})
				return true
	var cursor := int(f.get("v5_jx_cursor", 0))
	while cursor < targets.size():
		var target := int(targets[cursor])
		cursor += 1
		f.v5_jx_cursor = cursor
		if target != actor and sim._present(target) and sim._has_skill(target, "jianxiang"):
			start(sim, target, "jianxiang", {"eligible": _extreme(sim, seats(sim, target), false)})
			return true
	return false


static func finish_card(sim, f: Dictionary) -> bool:
	if f.get("v5_zl_done", false) or f.get("delay_resolution", false):
		return false
	f.v5_zl_done = true
	var actor := int(f.source)
	if actor >= 0 and _zhenliang_echo(sim, actor, f.effect):
		start(sim, actor, "zhenliang", {"step": "echo"})
		return true
	return false


static func on_response(sim, event: Dictionary) -> void:
	var actor := int(event.actor)
	# Wuxie is an actual use: the counter step has already moved or
	# reserved the material before the next decision is pumped.
	if _zhenliang_echo(sim, actor, event.card):
		_enqueue(sim, actor, "zhenliang", "echo")


static func family(card: String) -> String:
	var kind: String = C.definition(card).get("kind", "")
	if kind in ["basic", "trick"]:
		return kind
	if kind == "delayed":
		return "trick"
	return "equipment" if kind in ["weapon", "armor", "offensive_mount", "defensive_mount", "combined_mount", "treasure"] else ""


static func _zhenliang_echo(sim, actor: int, effect: String) -> bool:
	var ren := pile(sim, actor, "ren")
	return (actor != sim._active and sim._present(actor) and sim._has_skill(actor, "zhenliang")
		and sim._players[actor].get("v5_zhenliang_yin", false) and not ren.is_empty()
		and not family(effect).is_empty() and family(effect) == family(sim._cards[int(ren[0])].type))


static func on_damage(sim, f: Dictionary) -> bool:
	var owner := int(f.target)
	var other := int(f.source)
	if not sim._present(owner) or not sim._present(other) or owner == other:
		return false
	if (sim._has_skill(owner, "shenshi") and not f.get("v5_shenshi_checked", false)
			and sim._players[owner].get("v5_shenshi_yin", false)):
		f.v5_shenshi_checked = true
		if not he(sim, owner).is_empty():
			start(sim, owner, "shenshi", {"target": other, "step": "review"})
			return true
	return false


static func _zhenliang_cost(sim, owner: int) -> Array:
	var ren := pile(sim, owner, "ren")
	if ren.is_empty():
		return []
	var red := C.is_red(Wu.suit(sim, owner, int(ren[0])))
	return he(sim, owner).filter(func(id: int) -> bool: return red == C.is_red(Wu.suit(sim, owner, id)))


static func field_options(sim, owner: int, ability: String) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	for peer: int in seats(sim, owner):
		for row: Dictionary in sim._zone_choices(peer, true, owner):
			if row.action != "hidden":
				var pick := row.duplicate()
				pick.skill = ability
				pick.id += ":%s:%d" % [ability, peer]
				pick.target = peer
				options.append(pick)
	return options


static func append_play(sim, owner: int, opts: Array[Dictionary]) -> void:
	var p: Dictionary = sim._players[owner]
	if (sim._has_skill(owner, "shenshi") and not p.get("v5_shenshi_yin", false)
			and not sim._hero_turn.used.has("shenshi") and not he(sim, owner).is_empty()):
		var most := _extreme(sim, seats(sim, owner, sim._native_078_skill_cast_rules()), true)
		for target: int in most:
			if target != owner: opts.append(sim._opt(PLAY, -1, target, "shenshi", "shenshi"))
	if sim._has_skill(owner, "zhenliang") and not p.get("v5_zhenliang_yin", false) and not sim._hero_turn.used.has("zhenliang"):
		var costs := _zhenliang_cost(sim, owner)
		for target: int in seats(sim, owner, false):
			var needed := maxi(1, absi(int(p.hp) - int(sim._players[target].hp)))
			if costs.size() >= needed and sim._sha_in_range(owner, target, sim._equipment(owner, "weapon"), false, true):
				opts.append(sim._opt(PLAY, -1, target, "zhenliang", "zhenliang"))
	if sim._has_skill(owner, "qingce") and not pile(sim, owner, "rong").is_empty() and not field_options(sim, owner, "qingce").is_empty():
		opts.append(sim._opt(PLAY, -1, -1, "qingce", "qingce"))


static func shenshi_yang_edit(sim, owner: int, d: Dictionary) -> Dictionary:
	if not sim._native_078_skill_cast_rules() or d.get("kind") != "play" or d.get("actor", -1) != owner:
		return {}
	var legal: Array[int] = []
	legal.assign(he(sim, owner))
	var peers: Array[int] = []
	for option: Dictionary in d.options:
		if option.action == PLAY and option.skill == "shenshi" and int(option.target) >= 0:
			peers.append(int(option.target))
	if peers.is_empty(): return {}
	var spec: Dictionary = sim.MaterialEdit.make(legal, 1, 1, peers)
	if not spec.is_empty():
		spec.hint = "将1张牌交给1名手牌最多的角色，对其造成1点伤害，若他死亡你让1人摸牌到4张"
	return spec


static func project_shenshi(sim, d: Dictionary) -> void:
	if not sim._native_078_skill_cast_rules() or d.get("kind") != ASK or d.get("effect") != "shenshi": return
	var peer := int(d.get("target", -1))
	var who := "其" if peer < 0 else String(sim._hero_profile(sim._players[peer].hero).name)
	match String(d.stage):
		"review":
			d.pc_shenshi_phase = "review"
			d.hint = "你可观看%s手牌并交给其1张牌，若其本阶段未失去此牌则你摸牌" % who
		"inspect":
			d.pc_shenshi_phase = "inspect"
			d.pc_skill_zone = {
				"spell": 151, "target": peer, "flags": 1, "pass": "", "clock": true,
				"tip": "%s的手牌" % who,
				"hand": d.private_read.map(func(face: Dictionary) -> Dictionary:
					return {"face": face, "id": "", "read_only": true}),
			}
		"gift":
			d.pc_shenshi_phase = "gift"
			d.hint = "交给%s1张牌" % who
			var spec: Dictionary = sim.MaterialEdit.make(sim.MaterialEdit.cards(d, "select"), 1, 1)
			spec.can_cancel = false
			spec.hint = d.hint
			d.pc_material_edit = spec
		"death":
			d.pc_portrait_action = "choose_peer"
			d.hint = "选择1名角色，让他将手牌摸至4张"
	if d.has("pc_shenshi_phase") or d.has("pc_portrait_action"):
		d.pc_reply_clock = true


static func _shenshi_strike(sim, owner: int, other: int, id: int, f: Dictionary) -> void:
	skill(sim, owner, "shenshi")
	sim._hero_turn.used.shenshi = true
	sim._players[owner].v5_shenshi_yin = true
	Turn._gift(sim, owner, other, [id], "shenshi")
	f.step = "death"
	sim._new_frame("damage", {"source": owner, "target": other, "effect": "shenshi", "material": -1})


static func begin_play(sim, owner: int, option: Dictionary) -> void:
	var target := int(option.target)
	match String(option.skill):
		"shenshi":
			start(sim, owner, option.skill, {"step": "strike", "target": target})
			if sim._native_078_skill_cast_rules() and int(option.card) >= 0:
				_shenshi_strike(sim, owner, target, int(option.card), sim._frames.back())
		"zhenliang":
			var n := maxi(1, absi(int(sim._players[owner].hp) - int(sim._players[target].hp)))
			start(sim, owner, option.skill, {"step": "pay", "target": target, "count": n, "picked": []})
		"qingce": start(sim, owner, option.skill, {"step": "spend"})


static func _hold(sim, f: Dictionary, ids: Array) -> void:
	var owner := int(f.source)
	var opts := _select(sim, f, ids.filter(func(id: int) -> bool: return not f.picked.has(id)))
	if not f.picked.is_empty():
		opts.append(op(sim, f, "commit"))
	ask(sim, f, owner, opts, true)


static func _equip_candidates(sim, owner: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id: int in pile(sim, owner, "kongsheng"):
		var slot: String = C.definition(sim._cards[id].type).get("kind", "")
		if slot in sim._equip_slots() and not sim._native_area_closed(owner, slot):
			opts.append(sim._opt("pile_equip", id, owner, sim._cards[id].type, "kongsheng"))
	return opts


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var other := int(f.target)
	var p: Dictionary = sim._players[owner]
	var opts: Array[Dictionary] = []
	match String(f.effect):
		"jianxiang":
			ask(sim, f, owner, _peers(sim, f, f.eligible), true)
		"shenshi":
			match String(f.step):
				"strike", "gift":
					var historical_gift: bool = f.step == "gift" and not sim._native_078_skill_cast_rules()
					ask(sim, f, owner, _select(sim, f, he(sim, owner)), f.step == "strike" or historical_gift)
					if historical_gift:
						sim._choice.private_read = sim._players[other].hand.map(func(id: int) -> Dictionary:
							return Wu.face(sim, other, id))
				"inspect":
					# FLAG2 is a timed read-only view in the original. This one
					# internal continuation belongs to the offline room, not a gift.
					ask(sim, f, owner, [op(sim, f, "shen_read_done")])
					sim._choice.private_read_owner = other
					sim._choice.private_read = sim._players[other].hand.map(func(id: int) -> Dictionary:
						return Wu.face(sim, other, id))
				"review": ask(sim, f, owner, [op(sim, f, "invoke", -1, other)], true)
				"death":
					if not sim._players[other].alive:
						ask(sim, f, owner, _peers(sim, f, seats(sim, owner)), true)
					else:
						sim._frames.pop_back()
		"mingren":
			ask(sim, f, owner, _select(sim, f, p.hand), f.step != "initial")
		"zhenliang":
			if f.step == "echo":
				ask(sim, f, owner, _peers(sim, f, seats(sim, owner)), true)
			else:
				var cost := _zhenliang_cost(sim, owner).filter(func(id: int) -> bool: return not f.picked.has(id))
				ask(sim, f, owner, _select(sim, f, cost), true)
				sim._choice.remaining = int(f.count) - f.picked.size()
		"zhengrong":
			ask(sim, f, owner, _peers(sim, f, f.eligible))
		"hongju":
			if f.step == "choose_old":
				opts = _select(sim, f, pile(sim, owner, "rong").filter(func(id: int) -> bool:
					return not f.pairs.any(func(pair: Array) -> bool: return int(pair[0]) == id)), "old_rong")
				opts.append(op(sim, f, "commit"))
				ask(sim, f, owner, opts)
				sim._choice.shown = pile(sim, owner, "rong").map(func(id: int) -> Dictionary: return sim._public_card(id))
			else:
				opts = _select(sim, f, p.hand.filter(func(id: int) -> bool:
					return not f.pairs.any(func(pair: Array) -> bool: return int(pair[1]) == id)))
				opts.append(op(sim, f, "back"))
				ask(sim, f, owner, opts)
		"qingce":
			if f.step == "spend":
				ask(sim, f, owner, _select(sim, f, pile(sim, owner, "rong")), true)
				sim._choice.shown = pile(sim, owner, "rong").map(func(id: int) -> Dictionary: return sim._public_card(id))
			else:
				ask(sim, f, owner, field_options(sim, owner, "qingce"))
		"kongsheng":
			if f.step == "hold":
				_hold(sim, f, he(sim, owner))
			else:
				opts = _equip_candidates(sim, owner)
				if opts.is_empty():
					sim._frames.pop_back()
					var cards := pile(sim, owner, "kongsheng").duplicate()
					if not cards.is_empty():
						_redeem(sim, owner, "kongsheng", cards, owner)
				else:
					ask(sim, f, owner, opts)
					sim._choice.shown = pile(sim, owner, "kongsheng").map(func(id: int) -> Dictionary: return sim._public_card(id))
		"qingjian":
			if f.step == "hold":
				if not f.has("picked"):
					f.picked = []
				_hold(sim, f, p.hand)
			else:
				var others := seats(sim, owner, false)
				var stored := pile(sim, owner, "qingjian")
				if others.is_empty() or stored.is_empty():
					sim._frames.pop_back()
					if not stored.is_empty():
						_redeem(sim, owner, "qingjian", stored.duplicate(), owner)
					if int(f.released) > 1:
						sim._draw(owner, 1)
				elif f.step == "recipient":
					ask(sim, f, owner, _peers(sim, f, others))
				else:
					ask(sim, f, owner, _select(sim, f, stored))
					sim._choice.shown = stored.map(func(id: int) -> Dictionary: return sim._public_card(id))
		"liangyin":
			if f.step == "strip":
				ask(sim, f, other, _select(sim, f, he(sim, other), "discard"))
			else:
				var n: int = p.hand.size()
				var eligible := seats(sim, owner, false).filter(func(peer: int) -> bool:
					var count: int = sim._players[peer].hand.size()
					return count > n if f.step == "higher" else count < n and not he(sim, peer).is_empty())
				if eligible.is_empty():
					sim._frames.pop_back()
				else:
					ask(sim, f, owner, _peers(sim, f, eligible), true)


static func _finish_hongju(sim, owner: int, f: Dictionary) -> void:
	sim._frames.pop_back()
	var store := pile(sim, owner, "rong")
	for pair: Array in f.pairs:
		var received := int(pair[0])
		var kept := int(pair[1])
		store[store.find(received)] = kept
		sim._take(owner, kept, true)
		sim._gain_hand(owner, received)
	if not f.pairs.is_empty():
		pile_changed(sim, true)
		pile_changed(sim, false)
		sim._emit("general_swap", {"actor": owner, "pile": "rong", "amount": f.pairs.size()})
	Reaction._vital_loss(sim, owner, "hongju")
	if sim._present(owner):
		Turn.add_skill(sim, owner, "qingce", "hongju")


static func apply(sim, actor: int, choice: Dictionary, f: Dictionary) -> void:
	var action := String(choice.action)
	var key := String(f.effect)
	var owner := int(f.source)
	var other := int(f.target)
	var target := int(choice.target)
	var id := int(choice.card)
	var p: Dictionary = sim._players[owner]
	if action == "pass":
		if key == "qingjian":
			p.erase("v5_qingjian_pending")
		sim._frames.pop_back()
		return
	match key:
		"jianxiang":
			sim._frames.pop_back()
			skill(sim, owner, key)
			sim._draw(target, 1)
		"shenshi":
			match String(f.step):
				"review":
					f.step = "inspect" if sim._native_078_skill_cast_rules() else "gift"
					sim._emit("skill_inspect", {"actor": owner, "target": other, "skill": key, "amount": sim._players[other].hand.size()})
				"inspect":
					f.step = "gift"
				"gift":
					sim._frames.pop_back()
					skill(sim, owner, key)
					p.v5_shenshi_yin = false
					Turn._gift(sim, owner, other, [id], key)
					var rows: Array = sim._v5_state.get("shenshi_gifts", [])
					rows.append({"from": owner, "to": other, "card": id, "turn": sim._turn, "lost": false})
					sim._v5_state.shenshi_gifts = rows
				"strike":
					_shenshi_strike(sim, owner, other, id, f)
				"death":
					sim._frames.pop_back()
					sim._draw(target, maxi(0, 4 - sim._players[target].hand.size()))
		"mingren":
			sim._frames.pop_back()
			if f.step == "swap":
				skill(sim, owner, key)
				var former := int(pile(sim, owner, "ren")[0])
				_park(sim, owner, "ren", [id], owner, key)
				_redeem(sim, owner, "ren", [former], owner)
			else:
				_park(sim, owner, "ren", [id], owner, key)
		"zhenliang":
			if f.step == "echo":
				sim._frames.pop_back()
				skill(sim, owner, key)
				p.v5_zhenliang_yin = false
				sim._draw(target, 1)
			else:
				f.picked.append(id)
				if f.picked.size() == int(f.count):
					sim._frames.pop_back()
					skill(sim, owner, key)
					p.v5_zhenliang_yin = true
					sim._hero_turn.used.zhenliang = true
					for cost: int in f.picked:
						sim._discard_held(owner, cost, key)
					sim._new_frame("damage", {"source": owner, "target": other, "effect": key, "material": -1})
		"zhengrong":
			sim._frames.pop_back()
			var ids := he(sim, target)
			_park(sim, owner, "rong", [ids[sim._rng.pick(ids.size())]], target, key)
		"hongju":
			match action:
				"commit": _finish_hongju(sim, owner, f)
				"back": f.step = "choose_old"
				"old_rong":
					f.old_rong = id
					f.step = "choose_new"
				_:
					f.pairs.append([f.old_rong, id])
					f.step = "choose_old"
		"qingce":
			if f.step == "spend":
				skill(sim, owner, key)
				pile(sim, owner, "rong").erase(id)
				sim._to_discard(id)
				sim._emit("general_discard", {"actor": owner, "pile": "rong", "shown": sim._public_card(id)})
				f.step = "strip"
			else:
				sim._frames.pop_back()
				sim._remove_zone_card(target, choice, key, owner)
		"kongsheng", "qingjian":
			if f.step == "hold":
				if action == "select":
					f.picked.append(id)
				else:
					sim._frames.pop_back()
					skill(sim, owner, key)
					_park(sim, owner, key, f.picked, owner, key)
					if key == "qingjian":
						p.erase("v5_qingjian_pending")
						p.v5_qingjian_used = sim._turn
						p.v5_qingjian_turn = sim._turn
			elif key == "kongsheng":
				pile(sim, owner, key).erase(id)
				sim._native_use_pile_equipment(owner, id)
			elif f.step == "recipient":
				_redeem(sim, owner, key, [int(f.release_card)], target)
				f.released += 1
				f.step = "release"
			else:
				f.release_card = id
				f.step = "recipient"
		"liangyin":
			if f.step == "strip":
				sim._frames.pop_back()
				sim._discard_held(actor, id, key)
			else:
				skill(sim, owner, key)
				if f.step == "higher":
					sim._frames.pop_back()
					sim._draw(target, 1)
				else:
					f.target = target
					f.step = "strip"
