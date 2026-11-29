extends RefCounted
## Native PC 4.6.1.0, identities 201–205, skill IDs 301–311.
## Death, judgment, damage, HP loss and exposure use the common kernel.

const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Reaction := preload("res://rules/pc_native_reaction_rules.gd")
const Judge := preload("res://rules/identity_skill_windows.gd")
const FRAME := "pc_native_divine"
const ASK := "pc_native_divine_choice"
const PLAY := "pc_native_divine_play"
const SHEN := "shen_wushen"
const HUN := "shen_wuhun"
const LIE := "shen_shelie"
const QIN := "shen_qinyin"
const YE := "shen_yeyan"
const YE_CAST_PREFIX := "pc_yeyan_cast:"
const YE_SUITS := ["heart", "diamond", "club", "spade"]
const XING := "shen_qixing"
const WIND := "shen_kuangfeng"
const FOG := "shen_dawu"
const GUI := "shen_guixin"
const FEI := "shen_feiying"
const STARS := "shen_stars"


static func _frame(sim, owner: int, key: String, stage: String, fields := {}) -> void:
	var out := {"source": owner, "target": -1, "effect": key, "step": stage}
	out.merge(fields, true)
	sim._new_frame(FRAME, out)


static func wushen(sim, actor: int, id: int) -> bool:
	return (sim._has_skill(actor, SHEN) and id >= 0 and id in sim._players[actor].hand
		and Wu.suit(sim, actor, id) == "heart")


static func unlimited_reach(sim, actor: int, id: int) -> bool:
	return id >= 0 and sim._has_skill(actor, SHEN) and Wu.suit(sim, actor, id) == "heart"


static func _top(sim, amount: int) -> Array[int]:
	var ids: Array[int] = []
	for _idx in range(amount):
		var id: int = sim._pop_draw()
		if id < 0:
			break
		ids.append(id)
	return ids


static func _faces(sim, ids: Array) -> Array:
	return ids.map(func(id: int) -> Dictionary: return sim._public_card(id))


static func _exchange(sim, actor: int) -> bool:
	if sim._players[actor].hand.is_empty() or Ledger.pile(sim, actor, STARS).is_empty():
		return false
	_frame(sim, actor, XING, "stars_hand", {"picked": [], "taken": []})
	return true


static func setup(sim) -> bool:
	if sim._v5_state.get("b36_setup_done", false):
		return false
	for actor: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[actor]
		if not p.get("b36_stars_dealt", false) and sim._has_skill(actor, XING):
			p.b36_stars_dealt = true
			var stars := _top(sim, 7)
			Ledger.skill(sim, actor, XING)
			Ledger._assign(sim, actor, STARS, stars)
			_mark(sim, actor, actor, XING, "星", stars.size())
			if _exchange(sim, actor):
				return true
	sim._v5_state.b36_setup_done = true
	return false


static func draw_exit(sim, actor: int) -> bool:
	if sim._hero_turn.get("b36_xing_seen", false) or not sim._present(actor) or not sim._has_skill(actor, XING):
		return false
	sim._hero_turn.b36_xing_seen = true
	sim._hero_turn.v4_draw_done = true
	return _exchange(sim, actor)


static func draw_offer(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, LIE)
			or sim._hero_turn.get("b36_lie_seen", false) or (sim._deck.is_empty() and sim._discard.is_empty())):
		return false
	sim._hero_turn.b36_lie_seen = true
	_frame(sim, actor, LIE, "shelie_offer")
	return true


static func note_discard(sim, actor: int, was_hand: bool) -> void:
	if was_hand and sim._phase == "discard" and actor == sim._active and sim._has_skill(actor, QIN, true):
		sim._hero_turn.b36_qin_count = int(sim._hero_turn.get("b36_qin_count", 0)) + 1


static func discard_end(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, QIN)
			or int(sim._hero_turn.get("b36_qin_count", 0)) < 2 or sim._hero_turn.get("b36_qin_seen", false)):
		return false
	sim._hero_turn.b36_qin_seen = true
	_frame(sim, actor, QIN, "qin_offer")
	return true


static func _mark(sim, owner: int, target: int, key: String, label: String, count: int) -> void:
	sim._emit("skill_mark", {"actor": owner, "target": target, "skill": key, "mark": label, "amount": count})


static func damage_committed(sim, f: Dictionary, source: int, target: int, count: int) -> void:
	if sim._has_skill(target, GUI):
		f.b36_gui_amount = count
	if source < 0 or source == target or count <= 0 or not sim._present(source) or not sim._has_skill(target, HUN):
		return
	var marks: Dictionary = sim._players[target].get("b36_hun", {})
	marks[source] = int(marks.get(source, 0)) + count
	sim._players[target].b36_hun = marks
	_mark(sim, target, source, HUN, "梦魇", int(marks[source]))


static func _hun_peers(sim, actor: int) -> Array[int]:
	var marks: Dictionary = sim._players[actor].get("b36_hun", {})
	var peers: Array[int] = []
	var high := 0
	for seat: int in Ledger.seats(sim, actor, false):
		var count := int(marks.get(seat, 0))
		if count > high:
			peers.clear()
			high = count
		if count > 0 and count == high:
			peers.append(seat)
	return peers


static func on_death(sim, source: int, target: int, reason: String) -> bool:
	var p: Dictionary = sim._players[target]
	if reason == "possession" or p.get("b36_dead_hun", false) or not sim._has_skill(target, HUN):
		return false
	p.b36_dead_hun = true
	var peers := _hun_peers(sim, target)
	if peers.is_empty():
		return false
	Ledger.skill(sim, target, HUN)
	_frame(sim, target, HUN, "hun_peer", {"killer": source, "reason": reason, "peers": peers})
	return true


static func settling_death(sim) -> bool:
	return sim._frames.any(func(f: Dictionary) -> bool: return f.kind == FRAME and f.effect == HUN)


static func judged(sim, f: Dictionary, target: int, result: int, taken: bool) -> void:
	f.step = "hun_resume"
	if result < 0:
		return
	var face: Dictionary = Wu.face(sim, target, result, true)
	var safe: bool = face.type in ["tao", "taoyuan"]
	sim._emit("judge", {"actor": target, "shown": face, "effect": HUN, "effective": not safe})
	if not taken:
		sim._to_discard(result)
	if not safe and sim._present(target):
		sim._players[target].hp = 0
		sim._kill(-1, target)


static func _gui_peers(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool:
		return not sim._zone_choices(peer, true, actor).is_empty())


static func damage_after(sim, f: Dictionary) -> bool:
	var target := int(f.target)
	var count := int(f.get("b36_gui_amount", 0))
	if (count <= 0 or f.get("b36_gui_seen", false) or not sim._present(target) or not sim._has_skill(target, GUI)
			or _gui_peers(sim, target).is_empty()):
		return false
	f.b36_gui_seen = true
	_frame(sim, target, GUI, "gui_offer", {"left": count, "peers": []})
	return true


static func _gui_take(sim, owner: int, op: Dictionary) -> void:
	var peer := int(op.target)
	var id := int(op.card)
	var lion := false
	if op.action == "hidden":
		var hand: Array = sim._players[peer].hand
		id = int(hand[sim._rng.pick(hand.size())])
		sim._take(peer, id)
	elif op.action == "remove_judgment":
		sim._detach_judgment(peer, id)
	else:
		id = int(sim._players[peer][String(op.action).trim_prefix("remove_")])
		lion = sim._take(peer, id)
	sim._gain_hand(owner, id, GUI)
	var event := {"actor": owner, "target": peer, "skill": GUI, "amount": 1}
	if op.action != "hidden":
		event.shown = sim._public_card(id)
	sim._emit("skill_taken", event)
	CV.after_gain(sim, owner, 1)
	if lion:
		sim._heal(peer, peer, "baiyin")


static func prepare(sim, actor: int) -> void:
	# A turned-over extra turn still reaches its turn boundary.
	if sim._v5_state.get("b36_boundary", -1) == sim._turn:
		return
	sim._v5_state.b36_boundary = sim._turn
	_expire(sim, actor)


static func _expire(sim, owner: int) -> void:
	for p: Dictionary in sim._players:
		var tags: Dictionary = p.get("b36_weather", {})
		for effect: String in [WIND, FOG]:
			var sources: Array = tags.get(effect, [])
			if owner in sources:
				sources.erase(owner)
				_mark(sim, owner, int(p.id), effect, "狂风" if effect == WIND else "大雾", sources.size())


static func project(sim, target: int, view: Dictionary) -> void:
	var nightmare := 0
	for p: Dictionary in sim._players:
		if p.alive:
			nightmare += int(p.get("b36_hun", {}).get(target, 0))
	if nightmare > 0:
		view.nightmare = nightmare
	var weather: Dictionary = sim._players[target].get("b36_weather", {})
	for key: String in [WIND, FOG]:
		if not weather.get(key, []).is_empty():
			view[key] = true


static func cleanup(sim, actor: int) -> void:
	_expire(sim, actor)
	var stars := Ledger.pile(sim, actor, STARS)
	for id: int in stars:
		sim._to_discard(id)
	stars.clear()


static func fog_prevents(sim, f: Dictionary) -> bool:
	return (f.get("nature", "") != "thunder"
		and not sim._players[int(f.target)].get("b36_weather", {}).get(FOG, []).is_empty())


static func wind_adds(sim, f: Dictionary) -> void:
	if f.get("nature", "") == "fire":
		f.amount = int(f.get("amount", 1)) + int(sim._players[int(f.target)].get("b36_weather", {}).get(WIND, []).size())


static func at_end(sim, actor: int) -> bool:
	if not sim._present(actor) or Ledger.pile(sim, actor, STARS).is_empty():
		return false
	for key: String in [WIND, FOG]:
		if sim._has_skill(actor, key) and not sim._hero_turn.used.get(key, false):
			sim._hero_turn.used[key] = true
			_frame(sim, actor, key, "weather_peer", {"picked": {}, "peer": -1})
			return true
	return false


static func _weather_set(sim, f: Dictionary, actor: int) -> void:
	var stars := Ledger.pile(sim, actor, STARS)
	Ledger.skill(sim, actor, String(f.effect))
	for peer: int in f.picked:
		var id := int(f.picked[peer])
		stars.erase(id)
		sim._to_discard(id, "", true)
		var p: Dictionary = sim._players[peer]
		var tags: Dictionary = p.get("b36_weather", {})
		var owners: Array = tags.get(f.effect, [])
		if actor not in owners:
			owners.append(actor)
		tags[f.effect] = owners
		p.b36_weather = tags
		_mark(sim, actor, peer, String(f.effect), "狂风" if f.effect == WIND else "大雾", owners.size())
	_mark(sim, actor, actor, XING, "星", stars.size())
	sim._frames.pop_back()


static func _hand_cost(sim, actor: int, picked: Array) -> Array[int]:
	var used: Array[String] = []
	for id: int in picked:
		used.append(Wu.suit(sim, actor, id))
	var choices: Array[int] = []
	for id: int in sim._players[actor].hand:
		if Wu.suit(sim, actor, id) not in used:
			choices.append(id)
	return choices


static func _has_four(sim, actor: int) -> bool:
	var suits := {}
	for id: int in sim._players[actor].hand:
		suits[Wu.suit(sim, actor, id)] = true
	return suits.size() >= 4


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, YE) and not sim._players[actor].get("b36_yeyan_used", false):
		opts.append(sim._opt(PLAY, -1, -1, YE, YE))


static func yeyan_edit(sim, actor: int, d: Dictionary) -> Dictionary:
	if not sim._native_108_skill_cast_rules() or d.get("kind") != "play" or d.get("actor", -1) != actor \
			or not sim._present(actor) or not sim._has_skill(actor, YE) \
			or sim._players[actor].get("b36_yeyan_used", false):
		return {}
	var offered: bool = d.options.any(func(op: Dictionary) -> bool:
		return op.get("action") == PLAY and op.get("skill") == YE)
	var peers := Ledger.seats(sim, actor)
	if not offered or peers.size() < 2:
		return {}
	var materials: Array[Dictionary] = []
	var suits := {}
	for id: int in sim._players[actor].hand:
		var suit := Wu.suit(sim, actor, id)
		if suit in YE_SUITS:
			materials.append({"id": id, "suit": suit})
			suits[suit] = true
	return {"targets": peers, "max_damage": 3, "materials": materials, "can_concentrate": suits.size() == 4}


static func yeyan_id(plan: Dictionary, cards: Array[int]) -> String:
	var seats := plan.keys()
	seats.sort()
	var targets := PackedStringArray()
	for seat: int in seats:
		targets.append("%d=%d" % [seat, int(plan[seat])])
	return "%s%s:%s" % [YE_CAST_PREFIX, ",".join(targets), ",".join(cards)]


static func yeyan_receipt(sim, actor: int, d: Dictionary, wire: String) -> Dictionary:
	if not wire.begins_with(YE_CAST_PREFIX) or wire.length() > 100:
		return {}
	var spec := yeyan_edit(sim, actor, d)
	if spec.is_empty():
		return {}
	var fields := wire.trim_prefix(YE_CAST_PREFIX).split(":")
	if fields.size() != 2 or fields[0].is_empty():
		return {}
	var plan := {}
	var total := 0
	var concentrated := false
	for token: String in fields[0].split(","):
		var pair := token.split("=")
		if pair.size() != 2 or not pair[0].is_valid_int() or not pair[1].is_valid_int():
			return {}
		var seat := int(pair[0])
		var points := int(pair[1])
		if seat not in spec.targets or plan.has(seat) or points < 1 or points > 3:
			return {}
		total += points
		if total > int(spec.max_damage):
			return {}
		plan[seat] = points
		concentrated = concentrated or points > 1
	var cards: Array[int] = []
	if concentrated:
		var ids := fields[1].split(",")
		if not spec.can_concentrate or ids.size() != 4:
			return {}
		var allowed := {}
		for each: Dictionary in spec.materials:
			allowed[int(each.id)] = String(each.suit)
		var paid := {}
		for token: String in ids:
			if not token.is_valid_int():
				return {}
			var id := int(token)
			var suit: String = allowed.get(id, "")
			if suit.is_empty() or paid.has(suit):
				return {}
			cards.append(id)
			paid[suit] = true
	elif not fields[1].is_empty():
		return {}
	if wire != yeyan_id(plan, cards):
		return {}
	var option: Dictionary = sim._opt(PLAY, -1, -1, YE, YE)
	option.id = wire
	option.plan = plan
	option.materials = cards
	return option


static func start_yeyan(sim, actor: int, option := {}) -> void:
	# Keep the existing game's optional multi-step window and replay IDs. The
	# authority can also accept a complete plan directly from the play phase.
	var plan: Dictionary = option.get("plan", {})
	if plan.is_empty():
		_frame(sim, actor, YE, "yeyan_peer", {"plan": {}, "remaining": 3, "ring": [], "picked": []})
		return
	_frame(sim, actor, YE, "yeyan_settle", {
		"plan": plan, "ring": [], "picked": option.get("materials", []),
	})
	_start_yeyan(sim, sim._frames.back(), actor)


static func _fire(sim, actor: int, target: int, amount: int) -> void:
	sim._new_frame("damage", {"source": actor, "target": target, "material": -1,
		"effect": YE, "amount": amount, "nature": "fire"})


static func _start_yeyan(sim, f: Dictionary, actor: int) -> void:
	sim._players[actor].b36_yeyan_used = true
	f.step = "yeyan_settle"
	f.ring = Ledger.seats(sim, sim._active).filter(func(peer: int) -> bool: return f.plan.has(peer))
	Ledger.skill(sim, actor, YE)
	if f.plan.values().any(func(n: int) -> bool: return n >= 2):
		sim._native_move_begin()
		for id: int in f.picked:
			sim._discard_held(actor, id, YE)
		sim._native_move_end()
		CV.lose_hp(sim, actor, 3, YE)


static func _star_swap(sim, f: Dictionary, actor: int) -> void:
	var stars := Ledger.pile(sim, actor, STARS)
	sim._native_move_begin()
	for id: int in f.picked:
		sim._take(actor, id)
		stars.append(id)
	for id: int in f.taken:
		stars.erase(id)
	sim._native_observe_prediction(actor, f.picked)
	sim._gain_hand_many(actor, f.taken, XING)
	sim._native_move_end()
	sim._emit("skill_swap", {"actor": actor, "skill": XING, "amount": f.taken.size()})
	CV.after_gain(sim, actor, f.taken.size())
	sim._frames.pop_back()


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var opts: Array[Dictionary] = []
	var optional := true
	var shown: Array = []
	match String(f.step):
		"hun_peer":
			if f.peers.size() == 1:
				_choose_hun(sim, f, int(f.peers[0]))
				return
			opts = Ledger._peers(sim, f, f.peers)
			optional = false
		"hun_resume":
			sim._frames.pop_back()
			sim._after_death_skills(int(f.killer), owner, String(f.reason))
			return
		"gui_offer":
			if int(f.left) <= 0 or not sim._present(owner) or _gui_peers(sim, owner).is_empty():
				sim._frames.pop_back()
				return
			opts.append(Ledger.op(sim, f, "invoke"))
		"gui_cards":
			while not f.peers.is_empty():
				var peer := int(f.peers[0])
				if sim._present(peer):
					opts = sim._zone_choices(peer, true, owner)
					if not opts.is_empty():
						f.target = peer
						break
				f.peers.pop_front()
			if opts.is_empty():
				f.target = -1
				f.step = "gui_offer"
				Reaction._flip(sim, owner, GUI)
				return
			optional = false
		"shelie_offer":
			opts.append(Ledger.op(sim, f, "invoke"))
		"shelie_pick":
			if f.suits.size() == f.available_suits.size():
				_settle_lie(sim, f, owner)
				return
			for id: int in f.hero_private:
				if Wu.suit(sim, owner, id) not in f.suits:
					opts.append(Ledger.op(sim, f, "select", id))
			optional = false
			shown = _faces(sim, f.hero_private)
		"qin_offer":
			for action: String in ["qin_heal", "qin_loss"]:
				var op: Dictionary = Ledger.op(sim, f, action)
				op.label = "所有角色各回复1点体力" if action == "qin_heal" else "所有角色各失去1点体力"
				opts.append(op)
		"qin_settle", "yeyan_settle":
			if f.ring.is_empty():
				sim._frames.pop_back()
				return
			var peer := int(f.ring.pop_front())
			if sim._present(peer):
				if f.effect == YE:
					_fire(sim, owner, peer, int(f.plan[peer]))
				elif f.heal:
					sim._heal(owner, peer, QIN)
				else:
					CV.lose_hp(sim, peer, 1, QIN)
			return
		"yeyan_peer":
			if int(f.remaining) > 0:
				opts = Ledger._peers(sim, f, Ledger.seats(sim, owner).filter(func(peer: int) -> bool: return not f.plan.has(peer)))
			if not f.plan.is_empty():
				opts.append(Ledger.op(sim, f, "commit"))
		"yeyan_amount":
			for amount in range(1, int(f.remaining) + 1 if _has_four(sim, owner) else 2):
				var op: Dictionary = sim._opt("yeyan_amount", -1, int(f.target), str(amount), YE)
				op.amount = amount
				op.label = "分配%d点火焰伤害" % amount
				opts.append(op)
			optional = false
		"yeyan_cost":
			if f.picked.size() < 4:
				opts = Ledger._select(sim, f, _hand_cost(sim, owner, f.picked))
			else:
				opts.append(Ledger.op(sim, f, "commit"))
		"stars_hand":
			if f.picked.size() < Ledger.pile(sim, owner, STARS).size():
				opts = Ledger._select(sim, f, sim._players[owner].hand.filter(func(id: int) -> bool: return id not in f.picked))
			if not f.picked.is_empty():
				opts.append(Ledger.op(sim, f, "commit"))
		"stars_pile":
			var stars := Ledger.pile(sim, owner, STARS)
			opts = Ledger._select(sim, f, stars.filter(func(id: int) -> bool: return id not in f.taken))
			shown = _faces(sim, stars)
			optional = false
		"weather_peer":
			if f.picked.size() < Ledger.pile(sim, owner, STARS).size():
				opts = Ledger._peers(sim, f, Ledger.seats(sim, owner).filter(func(peer: int) -> bool: return not f.picked.has(peer)))
			if not f.picked.is_empty():
				opts.append(Ledger.op(sim, f, "commit"))
		"weather_star":
			var stars := Ledger.pile(sim, owner, STARS)
			opts = Ledger._select(sim, f, stars.filter(func(id: int) -> bool: return id not in f.picked.values()))
			shown = _faces(sim, stars)
			optional = false
	Ledger.ask(sim, f, owner, opts, optional, ASK)
	if not sim._choice.is_empty():
		if not shown.is_empty():
			sim._choice.materials = shown
		if f.step == "stars_pile":
			sim._choice.amount = f.picked.size()
			sim._choice.selected_count = f.taken.size()
		elif f.has("picked"):
			sim._choice.selected_count = f.picked.size()
		if f.has("remaining"):
			sim._choice.amount = int(f.remaining)


static func _choose_hun(sim, f: Dictionary, target: int) -> void:
	f.target = target
	f.step = "hun_resume"
	Judge.begin_judge(sim, target, HUN)


static func _settle_lie(sim, f: Dictionary, actor: int) -> void:
	sim._frames.pop_back()
	for id: int in f.hero_private:
		if id not in f.picked:
			sim._to_discard(id, "", true)
	sim._gain_hand_many(actor, f.picked, LIE)
	sim._emit("gain", {"actor": actor, "skill": LIE, "amount": f.picked.size()})
	CV.after_gain(sim, actor, f.picked.size())
	sim._hero_turn.v4_draw_done = true


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var action := String(op.action)
	if action == "pass":
		if f.step == "gui_offer":
			f.left = int(f.left) - 1
		else:
			sim._frames.pop_back()
		return
	match String(f.step):
		"hun_peer":
			_choose_hun(sim, f, int(op.target))
		"gui_offer":
			Ledger.skill(sim, actor, GUI)
			f.left = int(f.left) - 1
			f.peers = _gui_peers(sim, actor)
			f.step = "gui_cards"
		"gui_cards":
			_gui_take(sim, actor, op)
			f.peers.pop_front()
		"shelie_offer":
			Ledger.skill(sim, actor, LIE)
			f.hero_private = _top(sim, 5)
			f.available_suits = {}
			for id: int in f.hero_private:
				f.available_suits[Wu.suit(sim, actor, id)] = true
			f.suits = []
			f.picked = []
			f.step = "shelie_pick"
			sim._emit("cards_revealed", {"actor": actor, "skill": LIE, "cards": _faces(sim, f.hero_private)})
		"shelie_pick":
			f.picked.append(int(op.card))
			f.suits.append(Wu.suit(sim, actor, int(op.card)))
		"qin_offer":
			Ledger.skill(sim, actor, QIN)
			f.ring = Ledger.seats(sim, sim._active)
			f.heal = action == "qin_heal"
			f.step = "qin_settle"
		"yeyan_peer":
			if action == "commit":
				if f.plan.values().any(func(n: int) -> bool: return n >= 2):
					f.step = "yeyan_cost"
				else:
					_start_yeyan(sim, f, actor)
			else:
				f.target = int(op.target)
				f.step = "yeyan_amount"
		"yeyan_amount":
			f.plan[int(f.target)] = int(op.amount)
			f.remaining = int(f.remaining) - int(op.amount)
			f.target = -1
			f.step = "yeyan_peer"
		"yeyan_cost":
			if action == "select":
				f.picked.append(int(op.card))
			else:
				_start_yeyan(sim, f, actor)
		"stars_hand":
			if action == "select":
				f.picked.append(int(op.card))
			else:
				Ledger.skill(sim, actor, XING)
				f.step = "stars_pile"
		"stars_pile":
			f.taken.append(int(op.card))
			if f.taken.size() == f.picked.size():
				_star_swap(sim, f, actor)
		"weather_peer":
			if action == "commit":
				_weather_set(sim, f, actor)
			else:
				f.peer = int(op.target)
				f.step = "weather_star"
		"weather_star":
			f.picked[int(f.peer)] = int(op.card)
			if f.effect == WIND:
				_weather_set(sim, f, actor)
			else:
				f.step = "weather_peer"
