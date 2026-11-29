
extends RefCounted
const MaterialEdit := preload("res://content/pc_material_edit.gd")
## The native identity versions, not the similarly named Guozhan handlers.
const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Judge := preload("res://rules/identity_skill_windows.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_battle"
const ASK := "pc_native_battle_choice"
const PLAY := "pc_native_battle_start"
const JUDGE := "pc_native_battle_judge"


static func skill_event(sim, actor: int, skill: String) -> void:
	sim._emit("skill", {"actor": actor, "skill": skill})


static func start(sim, actor: int, skill: String, target := -1, state: Dictionary = {}) -> void:
	var fields := {"source": actor, "target": target, "effect": skill}
	fields.merge(state, true)
	sim._new_frame(FRAME, fields)


static func _ask(sim, owner: int, f: Dictionary, opts: Array[Dictionary], optional := false) -> void:
	if optional:
		opts.append(sim._opt("pass"))
	sim._open(ASK, owner, opts, f)
	sim._choice.stage = String(f.step)


static func _op(sim, f: Dictionary, action: String, id := -1, target := -1) -> Dictionary:
	return sim._opt(action, id, target, f.effect, f.effect)


static func _peers(sim, f: Dictionary, action: String, exclude := -1) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for p: Dictionary in sim._players:
		if p.alive and int(p.id) != exclude:
			opts.append(_op(sim, f, action, -1, int(p.id)))
	return opts


static func _costs(sim, f: Dictionary, ids: Array, action: String) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id: int in ids:
		opts.append(_op(sim, f, action, id))
	return opts


static func _can_draw(sim) -> bool:
	return not sim._deck.is_empty() or not sim._discard.is_empty()


static func _move_top(sim, amount: int) -> Array[int]:
	var result: Array[int] = []
	for _n in amount:
		var id: int = sim._pop_draw()
		if id >= 0:
			result.append(id)
	return result


static func _show(sim, ids: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: int in ids:
		out.append(sim._public_card(id))
	return out


static func draw_offer(sim, actor: int) -> bool:
	if sim._hero_turn.asked.has("battle_draw"):
		return false
	for skill: String in ["shuangxiong", "jie_shuangxiong", "zaiqi"]:
		if not sim._has_skill(actor, skill) or not _can_draw(sim):
			continue
		if skill == "zaiqi" and not sim._can_recover(actor):
			continue
		sim._hero_turn.asked.battle_draw = true
		start(sim, actor, skill)
		return true
	return false


static func append_conversion(sim, variants: Array, actor: int, id: int) -> void:
	var skill := String(sim._hero_turn.get("sx_skill", ""))
	if (not skill.is_empty() and sim._has_skill(actor, skill) and sim._players[actor].hand.has(id)
			and C.is_red(Wu.suit(sim, actor, id)) != sim._hero_turn.sx_red):
		variants.append(["juedou", skill])


static func _eligible_volley(sim, actor: int, skill: String, picked := -1) -> Array[int]:
	var eligible: Array[int] = []
	var used: Array = sim._hero_turn.get("lj_suits", [])
	for id: int in sim._players[actor].hand:
		var suit := Wu.suit(sim, actor, id)
		if id == picked or not sim._native_material_allowed(actor, id) or (skill == "jie_luanji" and used.has(suit)):
			continue
		if skill == "luanji":
			if picked >= 0 and suit != Wu.suit(sim, actor, picked):
				continue
			if picked < 0 and not sim._players[actor].hand.any(func(other: int) -> bool:
					return other != id and sim._native_material_allowed(actor, other) and Wu.suit(sim, actor, other) == suit):
				continue
		eligible.append(id)
	return eligible


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	for skill: String in ["luanji", "jie_luanji"]:
		if sim._has_skill(actor, skill) and _eligible_volley(sim, actor, skill).size() >= 2:
			opts.append(sim._opt(PLAY, -1, -1, "wanjian", skill))


static func begin_play(sim, actor: int, op: Dictionary) -> void:
	start(sim, actor, String(op.skill))


static func material_edit(sim, actor: int, f: Dictionary, d: Dictionary) -> Dictionary:
	var skill: String = f.effect
	if skill not in ["luanji", "jie_luanji"] or d.stage != "start" or f.has("first"):
		return {}
	var legal := MaterialEdit.cards(d, "select")
	var spec := MaterialEdit.make(legal, 2, 2)
	if not spec.is_empty():
		var seconds := {}
		for id: int in legal:
			seconds[id] = _eligible_volley(sim, actor, skill, id)
		spec.seconds = seconds
	return spec


static func hand_limit(sim, actor: int, ordinary: int) -> int:
	var p: Dictionary = sim._players[actor]
	if sim._has_skill(actor, "jie_buqu") and not p.get("hero_wounds", []).is_empty():
		ordinary = p.hero_wounds.size()
	if sim._native_lord_eligible(actor, "xueyi"):
		for peer: Dictionary in sim._players:
			if int(peer.id) != actor and peer.alive and sim._effective_faction(int(peer.id)) == "群":
				ordinary += 2
	return ordinary


static func prepare_group(sim, f: Dictionary) -> void:
	if f.effect != "nanman":
		return
	if f.get("hero_nanman_checked", false):
		return
	f.hero_nanman_checked = true
	var source := int(f.source)
	for offset in sim._seat_count:
		var peer: int = sim._seat_offset(int(sim._active), offset)
		if peer != source and sim._present(peer) and sim._has_skill(peer, "huoshou"):
			f.shu_damage_source = peer
			skill_event(sim, peer, "huoshou")
			return


static func block_group_target(sim, f: Dictionary, target: int) -> bool:
	if f.effect != "nanman":
		return false
	var skill := "huoshou" if sim._has_skill(target, "huoshou") else ("juxiang" if sim._has_skill(target, "juxiang") else "")
	if skill.is_empty():
		return false
	skill_event(sim, target, skill)
	sim._emit("card_ineffective", {"actor": f.source, "target": target, "card": f.effect, "skill": skill})
	return true


static func finish_card(sim, f: Dictionary) -> void:
	var source := int(f.source)
	if f.effect == "nanman" and sim._ordering.has(int(f.material)) and sim._cards[int(f.material)].type == "nanman":
		for offset in sim._seat_count:
			var peer: int = sim._seat_offset(int(sim._active), offset)
			if peer != source and sim._present(peer) and sim._has_skill(peer, "juxiang"):
				sim._ordering.erase(int(f.material))
				sim._gain_hand(peer, int(f.material))
				sim._settle_shown_material(int(f.material), &"gain", peer)
				skill_event(sim, peer, "juxiang")
				sim._emit("skill_taken", {"actor": peer, "target": source, "shown": sim._public_card(int(f.material)),
					"skill": "juxiang", "amount": 1})
				break
	if f.get("hero_volley", "") == "jie_luanji" and not f.get("hero_volley_hit", false) and sim._present(source):
		skill_event(sim, source, "jie_luanji")
		sim._draw(source, f.targets.size())
	for id: int in f.get("hero_duel_replies", []):
		sim._discard_ordered(id, false)


static func after_dodge(sim, f: Dictionary) -> void:
	if f.get("hero_volley", "") == "jie_luanji" and int(f.target) != int(f.source) and sim._present(int(f.target)):
		sim._draw(int(f.target), 1)


static func note_hit(sim, damage: Dictionary) -> void:
	var frame_id := int(damage.get("hero_volley_frame", -1))
	if frame_id < 0:
		return
	for f: Dictionary in sim._frames:
		if int(f.id) == frame_id:
			f.hero_volley_hit = true
			return


static func retain_duel_reply(f: Dictionary, actor: int, materials: Array) -> bool:
	if f.get("hero_played_skill") != "jie_shuangxiong" or int(f.source) == actor:
		return false
	if not f.has("hero_duel_replies"):
		f.hero_duel_replies = []
	f.hero_duel_replies.append_array(materials)
	return true


static func offer_damaged(sim, f: Dictionary) -> bool:
	var actor := int(f.target)
	if not sim._present(actor):
		return false
	if int(f.get("hero_duel_source", -1)) == actor and not f.get("hero_sx_asked", false):
		f.hero_sx_asked = true
		var replies: Array = f.get("hero_duel_replies", [])
		if not replies.is_empty() and sim._has_skill(actor, "jie_shuangxiong"):
			start(sim, actor, "jie_shuangxiong", -1, {"step": "claim", "replies": replies})
			return true
	for skill: String in ["jieming", "jie_jieming"]:
		if not sim._has_skill(actor, skill) or not _can_draw(sim):
			continue
		var remaining := int(f.get("hero_jieming_left", f.amount))
		if remaining > 0:
			f.hero_jieming_left = remaining - 1
			start(sim, actor, skill)
			return true
	return false


static func after_discard(sim, actor: int) -> bool:
	var count := int(sim._hero_turn.get("red_to_discard", 0))
	if count <= 0 or sim._hero_turn.asked.has("jie_zaiqi") or not sim._has_skill(actor, "jie_zaiqi"):
		return false
	sim._hero_turn.asked.jie_zaiqi = true
	start(sim, actor, "jie_zaiqi", -1, {"cap": count, "peers": []})
	return true


static func offer_turn_end(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._players[actor].hand.is_empty() or not _can_draw(sim):
		return false
	var cursor := int(sim._hero_turn.get("fenji_cursor", 0))
	while cursor < sim._seat_count:
		var owner: int = sim._seat_offset(actor, cursor)
		cursor += 1
		sim._hero_turn.fenji_cursor = cursor
		if sim._present(owner) and sim._has_skill(owner, "fenji"):
			start(sim, owner, "fenji", actor)
			return true
	return false


static func _buqu_clear(p: Dictionary) -> bool:
	var n: int = p.get("hero_buqu", []).size()
	return n >= 1 - int(p.hp) and p.get("hero_buqu_unique", false)


static func offer_rescue(sim, f: Dictionary) -> bool:
	var actor := int(f.target)
	var p: Dictionary = sim._players[actor]
	if sim._has_skill(actor, "buqu"):
		if _buqu_clear(p):
			sim._emit("buqu_survives", {"actor": actor, "hp": p.hp})
			sim._frames.pop_back()
			return true
		if not f.get("hero_buqu_asked", false) and _can_draw(sim) and p.get("hero_buqu", []).size() < 1 - int(p.hp):
			f.hero_buqu_asked = true
			start(sim, actor, "buqu")
			return true
	if sim._has_skill(actor, "jie_buqu") and not f.get("hero_buqu_asked", false) and _can_draw(sim):
		f.hero_buqu_asked = true
		var id: int = sim._pop_draw()
		if not p.has("hero_wounds"):
			p.hero_wounds = []
		var repeated := _has_rank(sim, p.hero_wounds, id)
		skill_event(sim, actor, "jie_buqu")
		if repeated:
			sim._to_discard(id)
		else:
			p.hero_wounds.append(id)
			sim._native_pile_changed(false)
			sim._heal(actor, actor, "jie_buqu", 1 - int(p.hp))
		sim._emit("buqu_check", {"actor": actor, "skill": "jie_buqu", "shown": sim._public_card(id), "unique": not repeated})
		return true
	return false


static func _has_rank(sim, pile: Array, id: int) -> bool:
	var rank := int(sim._cards[id].rank)
	return pile.any(func(other: int) -> bool: return int(sim._cards[other].rank) == rank)


static func _check_buqu(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	var ranks := {}
	for id: int in p.hero_buqu:
		ranks[int(sim._cards[id].rank)] = true
	p.hero_buqu_unique = ranks.size() == p.hero_buqu.size()


static func on_heal(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	if p.get("hero_buqu", []).size() > maxi(0, 1 - int(p.hp)):
		sim._hero_pending.append([actor, "buqu_trim"])


static func trim(sim, actor: int) -> bool:
	var p: Dictionary = sim._players[actor]
	if p.get("hero_buqu", []).size() <= maxi(0, 1 - int(p.hp)):
		return false
	start(sim, actor, "buqu", -1, {"step": "trim"})
	return true


static func cleanup(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	for key: String in ["hero_buqu", "hero_wounds"]:
		for id: int in p.get(key, []):
			sim._to_discard(id)
		p.erase(key)
	p.erase("hero_buqu_unique")


static func before_damage(sim, damage: Dictionary) -> bool:
	var actor := int(damage.target)
	if damage.get("hero_tianxiang_asked", false) or not sim._has_skill(actor, "tianxiang"):
		return false
	var costs: Array[int] = []
	for id: int in sim._players[actor].hand:
		if Wu.suit(sim, actor, id) == "heart":
			costs.append(id)
	if costs.is_empty():
		return false
	damage.hero_tianxiang_asked = true
	damage.step = "hero_damage_commit"
	start(sim, actor, "tianxiang", -1, {"costs": costs})
	return true


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var target := int(f.target)
	var skill := String(f.effect)
	var opts: Array[Dictionary] = []
	match skill:
		"jieming", "jie_jieming":
			for p: Dictionary in sim._players:
				if p.alive and (skill == "jie_jieming" or p.hand.size() < mini(5, int(p.max_hp))):
					opts.append(_op(sim, f, "replenish", -1, int(p.id)))
			_ask(sim, owner, f, opts, true)
		"shuangxiong", "jie_shuangxiong", "zaiqi":
			match String(f.step):
				"pick":
					_ask(sim, owner, f, _costs(sim, f, f.hero_private, "take_revealed"))
					sim._choice.materials = _show(sim, f.hero_private)
				"claim":
					_ask(sim, owner, f, [_op(sim, f, "gain_replies")], true)
				_:
					_ask(sim, owner, f, [_op(sim, f, "invoke")], true)
		"luanji", "jie_luanji":
			_ask(sim, owner, f, _costs(sim, f, _eligible_volley(sim, owner, skill, int(f.get("first", -1))), "select"), true)
		"jie_zaiqi":
			if f.step == "resolve":
				if f.peers.is_empty():
					sim._frames.pop_back()
					return
				target = int(f.peers[0])
				if not sim._present(target):
					f.peers.pop_front()
					return
				opts.append(_op(sim, f, "zaiqi_draw", -1, target))
				if sim._can_recover(owner):
					opts.append(_op(sim, f, "zaiqi_heal", -1, owner))
				_ask(sim, target, f, opts)
			else:
				opts = _peers(sim, f, "choose_beneficiary").filter(func(o: Dictionary) -> bool: return not f.peers.has(int(o.target)))
				if not f.peers.is_empty():
					opts.append(_op(sim, f, "commit"))
				_ask(sim, owner, f, opts, true)
		"buqu":
			if f.step == "trim":
				_ask(sim, owner, f, _costs(sim, f, sim._players[owner].hero_buqu, "trim_buqu"))
				sim._choice.materials = _show(sim, sim._players[owner].hero_buqu)
			else:
				_ask(sim, owner, f, [_op(sim, f, "invoke")], true)
		"fenji":
			_ask(sim, owner, f, [_op(sim, f, "replenish", -1, target)], true)
		"tianxiang":
			if f.step == "post":
				sim._frames.pop_back()
				if sim._present(target):
					var peer: Dictionary = sim._players[target]
					sim._draw(target, maxi(0, int(peer.max_hp) - int(peer.hp)))
			elif f.step == "target":
				_ask(sim, owner, f, _peers(sim, f, "transfer_damage", owner), true)
			else:
				_ask(sim, owner, f, _costs(sim, f, f.costs, "select"), true)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var skill := String(f.effect)
	var action := String(op.action)
	var id := int(op.card)
	var owner := int(f.source)
	var target := int(op.target)
	if action == "pass":
		sim._frames.pop_back()
		return
	match skill:
		"jieming", "jie_jieming":
			sim._frames.pop_back()
			skill_event(sim, owner, skill)
			var peer: Dictionary = sim._players[target]
			sim._draw(target, 2 if skill == "jie_jieming" else maxi(0, mini(5, int(peer.max_hp)) - peer.hand.size()))
			if skill == "jie_jieming" and peer.hand.size() < int(peer.max_hp):
				sim._draw(owner, 1)
		"shuangxiong", "jie_shuangxiong", "zaiqi":
			_apply_draw(sim, actor, f, action, id)
		"luanji", "jie_luanji":
			if action == MaterialEdit.COMMIT:
				sim._frames.pop_back()
				_volley(sim, actor, op.materials, skill)
			elif f.has("first"):
				sim._frames.pop_back()
				_volley(sim, actor, [int(f.first), id], skill)
			else:
				f.first = id
		"jie_zaiqi":
			match action:
				"choose_beneficiary":
					f.peers.append(target)
				"zaiqi_draw", "zaiqi_heal":
					f.peers.pop_front()
					if action == "zaiqi_draw":
						sim._draw(actor, 1)
					else:
						sim._heal(actor, owner, skill)
				"commit":
					skill_event(sim, owner, skill)
					f.peers.sort_custom(func(a: int, b: int) -> bool:
						return sim._seat_delta(owner, a) < sim._seat_delta(owner, b))
					f.step = "resolve"
			if f.step != "resolve" and (f.peers.size() >= int(f.cap) or f.peers.size() >= sim._players.filter(func(p: Dictionary) -> bool: return p.alive).size()):
				skill_event(sim, owner, skill)
				f.peers.sort_custom(func(a: int, b: int) -> bool:
					return sim._seat_delta(owner, a) < sim._seat_delta(owner, b))
				f.step = "resolve"
		"buqu":
			var p: Dictionary = sim._players[owner]
			if action == "trim_buqu":
				p.hero_buqu.erase(id)
				sim._to_discard(id)
				_check_buqu(sim, owner)
				sim._emit("buqu_removed", {"actor": owner, "shown": sim._public_card(id)})
				if p.hero_buqu.size() <= maxi(0, 1 - int(p.hp)):
					sim._frames.pop_back()
			else:
				sim._frames.pop_back()
				skill_event(sim, owner, skill)
				if not p.has("hero_buqu"):
					p.hero_buqu = []
				var ids := _move_top(sim, maxi(0, 1 - int(p.hp) - p.hero_buqu.size()))
				p.hero_buqu.append_array(ids)
				if not ids.is_empty():
					sim._native_pile_changed(false)
				_check_buqu(sim, owner)
				sim._emit("cards_revealed", {"actor": owner, "skill": skill, "cards": _show(sim, ids)})
		"fenji":
			sim._frames.pop_back()
			skill_event(sim, owner, skill)
			sim._draw(target, 2)
			CV.lose_hp(sim, owner, 1, skill)
		"tianxiang":
			if action == "select":
				f.cost = id
				f.step = "target"
			else:
				sim._frames.pop_back()
				var original: Dictionary = sim._frames.pop_back()
				var transfer := original.duplicate(true)
				for key: String in ["kind", "id", "parent", "linked_hit", "ignore_armor", "hero_tianxiang_asked", "hero_kuanggu", "hero_kuanggu_done"]:
					transfer.erase(key)
				transfer.step = "start"
				transfer.target = target
				transfer.hero_damage_transfer = true
				skill_event(sim, owner, skill)
				sim._discard_held(owner, int(f.cost), skill)
				sim._emit("damage_transfer", {"actor": owner, "source": original.source, "target": target, "amount": int(original.amount), "skill": skill})
				start(sim, owner, skill, target, {"step": "post"})
				sim._new_frame("damage", transfer)


static func _apply_draw(sim, actor: int, f: Dictionary, action: String, id: int) -> void:
	var skill := String(f.effect)
	if action == "gain_replies":
		sim._frames.pop_back()
		skill_event(sim, actor, skill)
		var n := 0
		for material: int in f.replies:
			if sim._ordering.has(material):
				sim._ordering.erase(material)
				sim._gain_hand(actor, material)
				sim._settle_shown_material(material, &"gain", actor)
				n += 1
		sim._emit("gain", {"actor": actor, "skill": skill, "amount": n})
		return
	if action == "take_revealed":
		sim._frames.pop_back()
		_set_sx(sim, skill, _suit_color(sim, actor, id))
		sim._gain_hand(actor, id)
		for other: int in f.hero_private:
			if other != id:
				sim._to_discard(other)
		sim._enter_play_or_discard()
		return
	skill_event(sim, actor, skill)
	match skill:
		"shuangxiong":
			f.step = "judging"
			Judge.begin_judge(sim, actor, JUDGE)
		"jie_shuangxiong":
			f.hero_private = _move_top(sim, 2)
			sim._emit("cards_revealed", {"actor": actor, "skill": skill, "cards": _show(sim, f.hero_private)})
			f.step = "pick"
			if f.hero_private.is_empty():
				sim._frames.pop_back()
				sim._enter_play_or_discard()
		"zaiqi":
			sim._frames.pop_back()
			var p: Dictionary = sim._players[actor]
			var cards := _move_top(sim, int(p.max_hp) - int(p.hp))
			sim._emit("cards_revealed", {"actor": actor, "skill": skill, "cards": _show(sim, cards)})
			var healing := 0
			for card: int in cards:
				if sim._cards[card].suit == "heart":
					sim._to_discard(card)
					healing += 1
				else:
					sim._gain_hand(int(p.id), card)
			if healing > 0:
				sim._heal(actor, actor, skill, healing)
			sim._enter_play_or_discard()


static func _suit_color(sim, actor: int, id: int, judgment := false) -> bool:
	return C.is_red(Wu.suit(sim, actor, id, false, judgment))


static func _set_sx(sim, skill: String, red: bool) -> void:
	sim._hero_turn.sx_red = red
	sim._hero_turn.sx_skill = skill


static func judged(sim, f: Dictionary, actor: int, face: int, taken: bool) -> void:
	sim._frames.pop_back()
	if face >= 0:
		var red := _suit_color(sim, actor, face, true)
		_set_sx(sim, String(f.effect), red)
		sim._emit("judge", {"actor": actor, "shown": Wu.face(sim, actor, face, true), "effect": f.effect, "red": red, "effective": true})
		if not taken:
			sim._gain_hand(actor, face)
	sim._enter_play_or_discard()


static func _volley(sim, actor: int, materials: Array, skill: String) -> void:
	var shown: Array[Dictionary] = []
	var suits: Array = sim._hero_turn.get("lj_suits", [])
	for id: int in materials:
		var face := Wu.face(sim, actor, id)
		shown.append(face)
		if skill == "jie_luanji" and not suits.has(face.suit):
			suits.append(face.suit)
		sim._take(actor, id, true)
		sim._ordering.append(id)
	if skill == "jie_luanji":
		sim._hero_turn.lj_suits = suits
	var targets: Array[int] = []
	for offset in range(1, sim._seat_count):
		var seat: int = sim._seat_offset(actor, offset)
		if sim._present(seat) and sim._native_target_allowed(actor, seat, "wanjian", shown.all(func(face: Dictionary) -> bool: return not C.is_red(face.suit))):
			targets.append(seat)
	skill_event(sim, actor, skill)
	sim._new_frame("card", {"source": actor, "target": -1, "effect": "wanjian", "material": int(materials[0]),
		"targets": targets, "target_index": 0, "materials": materials, "hero_volley": skill})
	sim._emit("use", {"actor": actor, "target": -1, "card": "wanjian", "materials": shown,
		"targets": targets, "virtual": true, "skill_form": skill})
