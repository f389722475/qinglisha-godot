
extends RefCounted
## Native card windows: the kernel owns declaration, material movement and
## continuation. A skill never reveals a private hand to an unrelated seat.
const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Battle := preload("res://rules/pc_native_battle_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_card_skill"
const ASK := "pc_native_card_skill_choice"
const PLAY := "pc_native_card_skill_start"


static func _start(sim, owner: int, key: String, extra: Dictionary = {}) -> void:
	var fields := {"source": owner, "target": -1, "effect": key}
	fields.merge(extra, true)
	sim._new_frame(FRAME, fields)


static func _skill(sim, seat: int, key: String) -> void:
	Battle.skill_event(sim, seat, key)


static func _opt(sim, f: Dictionary, action: String, id := -1, target := -1) -> Dictionary:
	return sim._opt(action, id, target, f.effect, f.effect)


static func _ask(sim, actor: int, f: Dictionary, opts: Array[Dictionary], optional := false) -> void:
	if optional:
		opts.append(sim._opt("pass"))
	sim._open(ASK, actor, opts, f)
	sim._choice.stage = f.step


static func _hand_opts(sim, f: Dictionary, actor: int, action := "select") -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id: int in sim._players[actor].hand:
		opts.append(_opt(sim, f, action, id))
	return opts


static func _costs(sim, f: Dictionary, actor: int, action := "discard") -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id: int in sim._owned_cards(actor):
		opts.append(_opt(sim, f, action, id))
	return opts


static func _seats(sim, skip := -1) -> Array[int]:
	var seats: Array[int] = []
	for p: Dictionary in sim._players:
		if p.alive and p.id != skip:
			seats.append(int(p.id))
	return seats


static func _targets(sim, f: Dictionary, seats: Array, action := "card_peer") -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for seat: int in seats:
		opts.append(_opt(sim, f, action, -1, seat))
	return opts


static func _draw_available(sim) -> bool:
	return not sim._deck.is_empty() or not sim._discard.is_empty()


static func _kind(type: String) -> String:
	var kind: String = C.definition(type).get("kind", "")
	if kind in ["basic", "trick", "delayed"]:
		return "trick" if kind == "delayed" else kind
	return "" if kind.is_empty() else "equipment"


static func can_protect(sim, holder: int, discarder: int, slot: String) -> bool:
	return (sim._native_v4() and discarder >= 0 and discarder != holder and slot in ["armor", "treasure"]
		and sim._has_skill(holder, "jie_qicai"))


static func first_unlimited_distance(sim, actor: int) -> bool:
	return (sim._native_v4() and actor == sim._active and sim._phase == "play"
		and sim._has_skill(actor, "wanglie") and int(sim._hero_turn.get("v4_play_cards", 0)) == 0)


static func no_more_uses(sim, actor: int) -> bool:
	return sim._native_v4() and sim._phase == "play" and sim._active == actor and sim._hero_turn.get("v4_wanglie", false)


static func _can_draw_on_use(sim, actor: int) -> bool:
	return sim._has_skill(actor, "jie_jizhi") and _draw_available(sim)


static func record_event(sim, kind: String, event: Dictionary) -> void:
	var actor := int(event.get("actor", -1))
	if kind == "discard" and actor == sim._active and not sim._hero_turn.is_empty():
		sim._hero_turn.v4_self_discarded = true
	if kind == "damage" and actor == sim._active:
		sim._hero_turn.v4_damage_done = true
	if kind in ["use", "respond"]:
		if actor == sim._active and sim._phase == "play" and (kind == "use" or event.get("card") == "wuxie"):
			sim._hero_turn.v4_play_cards = int(sim._hero_turn.get("v4_play_cards", 0)) + 1
		if (actor >= 0 and actor != sim._active and event.get("native_hand", false) and sim._has_skill(actor, "yajiao")):
			sim._hero_pending.append([actor, "yajiao", _kind(String(event.card))])
	if kind == "dying" and actor >= 0:
		for owner: int in _seats(sim):
			if sim._has_skill(owner, "jiyuan"):
				sim._hero_pending.append([owner, "jiyuan", actor])
	if kind == "skill_give" and actor >= 0:
		var receiver := int(event.get("target", -1))
		if receiver >= 0 and receiver != actor and sim._has_skill(actor, "jiyuan"):
			sim._hero_pending.append([actor, "jiyuan", receiver])


static func queued(sim, entry: Array) -> bool:
	var actor := int(entry[0])
	var key := String(entry[1])
	if key not in ["yajiao", "jiyuan", "jie_lianying"] or not sim._present(actor) or not sim._has_skill(actor, key) or not _draw_available(sim):
		return false
	if key == "yajiao":
		_start(sim, actor, key, {"original_kind": entry[2]})
	elif key == "jie_lianying":
		_start(sim, actor, key, {"cap": int(entry[2]), "picked": []})
	elif sim._present(int(entry[2])):
		_start(sim, actor, key, {"target": entry[2]})
	else:
		return false
	return true


static func _fuyin(sim, source: int, target: int, f: Dictionary, index: int) -> bool:
	var p: Dictionary = sim._players[target]
	if not sim._has_skill(target, "fuyin") or p.get("v4_fuyin_seen", -1) == sim._turn:
		return false
	p.v4_fuyin_seen = sim._turn
	if p.hand.size() > sim._players[source].hand.size():
		return false
	_skill(sim, target, "fuyin")
	if index >= 0:
		if not f.has("v4_sha_ignored"):
			f.v4_sha_ignored = []
		f.v4_sha_ignored.append(index)
	else:
		f.step = "finish"
	sim._emit("card_ineffective", {"actor": source, "target": target, "card": f.effect, "skill": "fuyin"})
	return true


static func sha_target(sim, f: Dictionary, target: int) -> void:
	if sim._present(target):
		_fuyin(sim, int(f.source), target, f, int(f.declare_index))


static func before_card(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	if source < 0 or not sim._present(source):
		return false
	var step := String(f.step)
	var effect := String(f.effect)
	var opening: bool = (step == "start" and not f.get("delay_resolution", false)) or step == "sha_define"
	if opening and not f.get("v4_wanglie_checked", false):
		f.v4_wanglie_checked = true
		if source == sim._active and sim._phase == "play" and sim._has_skill(source, "wanglie") and not no_more_uses(sim, source):
			_start(sim, source, "wanglie")
			return true
	if step == "start" and not f.get("delay_resolution", false):
		if not f.get("v4_jizhi_checked", false) and C.definition(effect).get("kind") == "trick":
			f.v4_jizhi_checked = true
			if _can_draw_on_use(sim, source):
				_start(sim, source, "jie_jizhi")
				return true
		if effect == "juedou" and _fuyin(sim, source, int(f.target), f, -1):
			return true
		if _offer_fenwei(sim, f):
			return true
	var declared_sha: bool = step == "sha_next" and f.has("sha_targets") and int(f.index) == 0
	if (declared_sha or step == "start") and not f.get("v4_qizhi_checked", false) and not f.get("delay_resolution", false):
		f.v4_qizhi_checked = true
		if source == sim._active and sim._has_skill(source, "qizhi") and _kind(effect) in ["basic", "trick"]:
			var all: Array = f.get("sha_targets", f.get("targets", [int(f.target)]))
			var available := _seats(sim).filter(func(seat: int) -> bool:
				return not all.has(seat) and not sim._zone_choices(seat, true, source).is_empty())
			if not available.is_empty():
				_start(sim, source, "qizhi", {"eligible": available})
				return true
	return false


static func _offer_fenwei(sim, f: Dictionary) -> bool:
	if f.get("v4_fenwei_offered", false) or not f.has("targets") or f.targets.size() < 2 or _kind(f.effect) != "trick":
		return false
	f.v4_fenwei_offered = true
	for offset in sim._seat_count:
		var seat: int = sim._seat_offset(int(sim._active), offset)
		if sim._present(seat) and sim._has_skill(seat, "fenwei") and not sim._players[seat].get("v4_fenwei_spent", false):
			_start(sim, seat, "fenwei", {"eligible": f.targets.duplicate(), "picked": []})
			return true
	return false


static func offer_trick_effect(sim, f: Dictionary) -> bool:
	var target := int(f.target)
	if target < 0 or f.get("v4_qianxun_offered", false) or not sim._present(target) or not sim._has_skill(target, "jie_qianxun"):
		return false
	if not (f.get("delay_resolution", false) or (int(f.source) != target and C.definition(f.effect).get("kind") == "trick")):
		return false
	if (f.has("targets") and f.targets.size() != 1) or sim._players[target].hand.is_empty():
		return false
	f.v4_qianxun_offered = true
	_start(sim, target, "jie_qianxun")
	return true


static func restore_set_aside(sim) -> void:
	for p: Dictionary in sim._players:
		var ids: Array = p.get("v4_qianxun_cards", [])
		if p.alive and not ids.is_empty():
			sim._gain_hand_many(int(p.id), ids)
			p.erase("v4_qianxun_cards")
			sim._native_pile_changed(true)
			sim._emit("gain", {"actor": p.id, "amount": ids.size(), "skill": "jie_qianxun"})


static func cleanup(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	for id: int in p.get("v4_qianxun_cards", []):
		sim._to_discard(id)
	p.erase("v4_qianxun_cards")


static func after_counter(sim, actor: int) -> bool:
	if _can_draw_on_use(sim, actor):
		_start(sim, actor, "jie_jizhi")
		return true
	if actor == sim._active and sim._phase == "play" and sim._has_skill(actor, "wanglie") and not no_more_uses(sim, actor):
		_start(sim, actor, "wanglie", {"counter_use": true})
		return true
	return false


static func after_damage(sim, damage: Dictionary) -> bool:
	var actor := int(damage.source)
	var target := int(damage.target)
	if (damage.get("v4_liyv_checked", false) or actor < 0 or actor == target or not sim._present(actor)
			or not sim._present(target) or not sim._has_skill(actor, "jie_liyu") or not damage.get("direct_sha", false)
			or damage.has("chain_from") or damage.get("hero_damage_transfer", false)
			or sim._zone_choices(target, true).is_empty()):
		return false
	damage.v4_liyv_checked = true
	_start(sim, actor, "jie_liyu", {"target": target})
	return true


static func offer_end(sim, actor: int) -> bool:
	if not sim._present(actor) or sim._hero_turn.get("turned_skip", false):
		return false
	for key: String in ["jinqu", "zuilun"]:
		if sim._has_skill(actor, key) and not sim._hero_turn.asked.has(key) and _draw_available(sim):
			sim._hero_turn.asked[key] = true
			_start(sim, actor, key)
			return true
	return false


static func hand_limit(sim, actor: int, limit: int) -> int:
	return limit + int(sim._hero_turn.get("v4_jizhi_limit", {}).get(actor, 0))


static func _equip_count(sim, actor: int) -> int:
	var count := 0
	for slot: String in sim._equip_slots():
		count += int(int(sim._players[actor][slot]) >= 0)
	return count


static func _feijun_choices(sim, actor: int, pay := -1) -> Array[Dictionary]:
	var f := {"source": actor, "effect": "feijun"}
	var opts: Array[Dictionary] = []
	var hand: Array = sim._players[actor].hand
	var held := hand.size() - int(hand.has(pay))
	var equips := _equip_count(sim, actor) - int(pay >= 0 and not hand.has(pay))
	for seat: int in _seats(sim, actor):
		if sim._players[seat].hand.size() > held:
			opts.append(_opt(sim, f, "feijun_hand", -1, seat))
		if _equip_count(sim, seat) > equips:
			opts.append(_opt(sim, f, "feijun_equip", -1, seat))
	return opts


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	var p: Dictionary = sim._players[actor]
	var used: Dictionary = sim._hero_turn.used
	if sim._has_skill(actor, "jijie") and not used.has("jijie") and _draw_available(sim):
		opts.append(sim._opt(PLAY, -1, -1, "jijie", "jijie"))
	if sim._has_skill(actor, "jie_jieyin") and not used.has("jie_jieyin"):
		for target: int in _seats(sim, actor):
			if sim._visible_sex(target) != 0:
				continue
			for id: int in sim._owned_cards(actor):
				if p.hand.has(id):
					opts.append(sim._opt(PLAY, id, target, "jie_jieyin", "jie_jieyin"))
				var slot: String = C.definition(sim._cards[id].type).kind
				if slot in sim._equip_slots() and int(sim._players[target][slot]) < 0 and not sim._native_area_closed(target, slot):
					var opt: Dictionary = sim._opt(PLAY, id, target, "jie_jieyin", "jie_jieyin")
					opt.id += ":equip"
					opt.place_equip = true
					opts.append(opt)
	if sim._has_skill(actor, "feijun") and not used.has("feijun"):
		for id: int in sim._owned_cards(actor):
			if not _feijun_choices(sim, actor, id).is_empty():
				opts.append(sim._opt(PLAY, id, -1, "feijun", "feijun"))


static func _finish_marriage(sim, actor: int, target: int) -> void:
	var first_hp := int(sim._players[actor].hp)
	var second_hp := int(sim._players[target].hp)
	if first_hp == second_hp:
		return
	sim._draw(actor if first_hp > second_hp else target, 1)
	var lower := target if first_hp > second_hp else actor
	sim._heal(lower, lower, "jie_jieyin")


static func begin_play(sim, actor: int, op: Dictionary) -> void:
	var id := int(op.card)
	var target := int(op.target)
	var key := String(op.skill)
	sim._hero_turn.used[key] = true
	_skill(sim, actor, key)
	match key:
		"jijie":
			var card: int = sim._pop_bottom()
			if card >= 0:
				_start(sim, actor, key, {"hero_private": [card], "step": "give"})
		"feijun":
			sim._discard_held(actor, id, key)
			_start(sim, actor, key)
		"jie_jieyin":
			if op.get("place_equip", false):
				if sim._native_sp_vehicle_stays(actor, id, key):
					return
				var recover: bool = sim._take(actor, id, true)
				sim._ordering.append(id)
				sim._equip_ordered(target, id)
				if recover:
					sim._heal(actor, actor, "baiyin")
			else:
				sim._discard_held(actor, id, key)
			_finish_marriage(sim, actor, target)


static func _gift_revealed(sim, owner: int, target: int, f: Dictionary) -> void:
	var id := int(f.hero_private.pop_back())
	sim._gain_hand(target, id)
	sim._emit("skill_give", {"actor": owner, "target": target, "skill": f.effect, "amount": 1})
	if f.effect == "yajiao" and f.original_kind != _kind(String(sim._cards[id].type)) and not sim._owned_cards(owner).is_empty():
		f.step = "discard"
	else:
		sim._frames.pop_back()


static func _is_fewest(sim, actor: int) -> bool:
	var held: int = sim._players[actor].hand.size()
	return not sim._players.any(func(p: Dictionary) -> bool: return p.alive and p.hand.size() < held)


static func _zuilun_show(sim, actor: int, f: Dictionary) -> void:
	f.hero_private = Battle._move_top(sim, 3)
	f.top = []
	f.keep = int(sim._hero_turn.get("v4_damage_done", false)) + int(not sim._hero_turn.get("v4_self_discarded", false)) + int(_is_fewest(sim, actor))
	f.penalty = int(f.keep) == 0
	f.keep = mini(int(f.keep), f.hero_private.size())
	f.step = "top" if int(f.keep) == 0 else "keep"


static func _zuilun_finish(sim, f: Dictionary) -> void:
	for i in range(f.top.size() - 1, -1, -1):
		sim._deck.push_front(int(f.top[i]))
	f.top.clear()
	f.hero_private.clear()
	if f.penalty and _seats(sim, int(f.source)).size() > 0:
		f.step = "penalty"
	else:
		sim._frames.pop_back()


static func _feijun_award(sim, owner: int, target: int) -> void:
	var p: Dictionary = sim._players[owner]
	if not p.has("v4_feijun_targets"):
		p.v4_feijun_targets = []
	if not p.v4_feijun_targets.has(target):
		p.v4_feijun_targets.append(target)
		if sim._has_skill(owner, "binglue"):
			_skill(sim, owner, "binglue")
			sim._draw(owner, 2)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	var key := String(f.effect)
	var opts: Array[Dictionary] = []
	match key:
		"wanglie", "jiyuan", "jie_qianxun":
			_ask(sim, actor, f, [_opt(sim, f, "invoke", -1, target)], true)
		"fenwei", "jie_lianying":
			var pool: Array = f.eligible if key == "fenwei" else _seats(sim)
			for seat: int in pool:
				if not f.picked.has(seat) and (key == "fenwei" or f.picked.size() < int(f.cap)):
					opts.append(_opt(sim, f, "card_peer", -1, seat))
			if not f.picked.is_empty():
				opts.append(_opt(sim, f, "commit"))
			_ask(sim, actor, f, opts, true)
		"jie_jizhi":
			if f.step == "limit":
				_ask(sim, actor, f, [_opt(sim, f, "discard_drawn", int(f.drawn))], true)
			else:
				_ask(sim, actor, f, [_opt(sim, f, "invoke")], true)
		"jijie", "yajiao":
			match String(f.step):
				"give":
					_ask(sim, actor, f, _targets(sim, f, _seats(sim), "gift_peek"))
					sim._choice.materials = Battle._show(sim, f.hero_private)
				"discard":
					_ask(sim, actor, f, _costs(sim, f, actor))
				_:
					_ask(sim, actor, f, [_opt(sim, f, "invoke")], true)
		"feijun":
			match String(f.step):
				"hand":
					_ask(sim, target, f, _hand_opts(sim, f, target, "give"))
				"equip":
					for slot: String in sim._equip_slots():
						var id := int(sim._players[target][slot])
						if id >= 0:
							opts.append(_opt(sim, f, "discard", id))
					_ask(sim, target, f, opts)
				_:
					opts = _feijun_choices(sim, actor)
					if opts.is_empty():
						sim._frames.pop_back()
					else:
						_ask(sim, actor, f, opts)
		"jie_liyu":
			if f.step == "duel":
				var seats := _seats(sim, actor).filter(func(peer: int) -> bool:
					return peer != target and not sim._native_blocked_target(peer, "juedou"))
				if seats.is_empty():
					sim._frames.pop_back()
				else:
					_ask(sim, target, f, _targets(sim, f, seats, "forced_duel"))
			else:
				_ask(sim, actor, f, sim._zone_choices(target, true), true)
		"qizhi":
			if f.step == "strip":
				_ask(sim, actor, f, sim._zone_choices(target, true, actor))
			else:
				_ask(sim, actor, f, _targets(sim, f, f.eligible), true)
		"jinqu":
			if f.step == "trim":
				if sim._players[actor].hand.size() <= int(sim._hero_turn.get("v4_qizhi", 0)):
					sim._frames.pop_back()
				else:
					_ask(sim, actor, f, _hand_opts(sim, f, actor, "discard"))
			else:
				_ask(sim, actor, f, [_opt(sim, f, "invoke")], true)
		"zuilun":
			match String(f.step):
				"keep", "top":
					if f.hero_private.is_empty():
						_zuilun_finish(sim, f)
						return
					for id: int in f.hero_private:
						if not f.top.has(id):
							opts.append(_opt(sim, f, "keep_revealed" if f.step == "keep" else "deck_top", id))
					_ask(sim, actor, f, opts)
					sim._choice.materials = Battle._show(sim, f.hero_private)
				"penalty":
					_ask(sim, actor, f, _targets(sim, f, _seats(sim, actor), "lose_together"))
				"lose_peer":
					sim._frames.pop_back()
					if sim._present(target):
						CV.lose_hp(sim, target, 1, key)
				_:
					_ask(sim, actor, f, [_opt(sim, f, "invoke")], true)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var key := String(f.effect)
	var action := String(op.action)
	var id := int(op.card)
	var target := int(op.target)
	var owner := int(f.source)
	if action == "pass":
		sim._frames.pop_back()
		return
	match key:
		"wanglie":
			sim._frames.pop_back()
			var parent: Dictionary = sim._frames.back()
			if f.get("counter_use", false):
				parent.cursor = sim._seat_count
			else:
				parent.v4_no_response = true
			sim._hero_turn.v4_wanglie = true
			_skill(sim, actor, key)
		"jie_jizhi":
			if f.step == "limit":
				sim._discard_held(actor, int(f.drawn), key)
				if not sim._hero_turn.has("v4_jizhi_limit"):
					sim._hero_turn.v4_jizhi_limit = {}
				sim._hero_turn.v4_jizhi_limit[actor] = int(sim._hero_turn.v4_jizhi_limit.get(actor, 0)) + 1
				sim._frames.pop_back()
			else:
				_skill(sim, actor, key)
				var before: int = sim._players[actor].hand.size()
				sim._draw(actor, 1)
				var held: Array = sim._players[actor].hand
				if held.size() > before and _kind(sim._cards[int(held.back())].type) == "basic":
					f.drawn = int(held.back())
					f.step = "limit"
				else:
					sim._frames.pop_back()
		"jiyuan":
			sim._frames.pop_back()
			_skill(sim, actor, key)
			sim._draw(target, 1)
		"jie_qianxun":
			sim._frames.pop_back()
			_skill(sim, actor, key)
			var p: Dictionary = sim._players[actor]
			if not p.has("v4_qianxun_cards"):
				p.v4_qianxun_cards = []
			var moved: Array = p.hand.duplicate()
			for card: int in moved:
				sim._take(actor, card)
				p.v4_qianxun_cards.append(card)
			sim._native_pile_changed(false)
			sim._emit("hero_cards_set_aside", {"actor": actor, "amount": moved.size(), "skill": key})
		"fenwei", "jie_lianying":
			if action == "commit":
				sim._frames.pop_back()
				_skill(sim, actor, key)
				if key == "fenwei":
					sim._players[actor].v4_fenwei_spent = true
					sim._frames.back().v4_null_targets = f.picked
				else:
					for peer: int in f.picked:
						sim._draw(peer, 1)
			else:
				f.picked.append(target)
		"jijie", "yajiao":
			match String(f.step):
				"give":
					_gift_revealed(sim, owner, target, f)
				"discard":
					sim._discard_held(owner, id, key)
					sim._frames.pop_back()
				_:
					_skill(sim, actor, key)
					var shown: int = sim._pop_draw()
					if shown < 0:
						sim._frames.pop_back()
					else:
						f.hero_private = [shown]
						f.step = "give"
						sim._emit("cards_revealed", {"actor": actor, "skill": key, "cards": Battle._show(sim, f.hero_private)})
		"feijun":
			match String(f.step):
				"hand":
					sim._take(actor, id)
					sim._gain_hand(owner, id)
					sim._emit("skill_give", {"actor": actor, "target": owner, "skill": key, "amount": 1})
					sim._frames.pop_back()
					_feijun_award(sim, owner, actor)
				"equip":
					sim._discard_held(actor, id, key)
					sim._frames.pop_back()
					_feijun_award(sim, owner, actor)
				_:
					f.target = target
					f.step = "hand" if action == "feijun_hand" else "equip"
		"jie_liyu":
			var peer := int(f.target)
			if action == "forced_duel":
				sim._frames.pop_back()
				sim._new_frame("card", {"source": owner, "target": target, "effect": "juedou", "material": -1})
				sim._emit("use", {"actor": owner, "target": target, "card": "juedou", "virtual": true,
					"materials": [], "skill_form": key})
			else:
				_skill(sim, actor, key)
				var earned: int = sim._snatch_card(owner, peer, op, key)
				if earned >= 0 and _kind(sim._cards[earned].type) == "equipment":
					f.step = "duel"
				else:
					sim._frames.pop_back()
					sim._draw(peer, 1)
		"qizhi":
			if f.step == "strip":
				sim._frames.pop_back()
				var peer := int(f.target)
				_skill(sim, actor, key)
				sim._hero_turn.v4_qizhi = int(sim._hero_turn.get("v4_qizhi", 0)) + 1
				sim._remove_zone_card(peer, op, key, actor)
				sim._draw(peer, 1)
			else:
				f.target = target
				f.step = "strip"
		"jinqu":
			if f.step == "trim":
				sim._discard_held(actor, id, key)
			else:
				_skill(sim, actor, key)
				sim._draw(actor, 2)
				f.step = "trim"
		"zuilun":
			match action:
				"invoke":
					_skill(sim, actor, key)
					_zuilun_show(sim, actor, f)
				"keep_revealed":
					f.hero_private.erase(id)
					sim._gain_hand(actor, id)
					f.keep -= 1
					if int(f.keep) == 0:
						f.step = "top"
				"deck_top":
					# Keep arranged faces in the same private ownership zone until commit.
					f.top.append(id)
					if f.hero_private.size() == f.top.size():
						_zuilun_finish(sim, f)
				"lose_together":
					f.step = "lose_peer"
					f.target = target
					CV.lose_hp(sim, actor, 1, key)
