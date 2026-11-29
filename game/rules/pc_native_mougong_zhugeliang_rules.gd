extends RefCounted
## Retail 4.6.1.0: 1201–1204 and the 16015 appearance observer (668 -> 669).
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const FRAME := "pc_native_mougong_zhugeliang"
const ASK := "pc_native_mougong_zhugeliang_choice"
const PLAY := "pc_native_mougong_huoji"
const FIRE := "mou_huoji"
const KAN := "mou_kanpo"
const STAR := "mou_guanxing"
const CITY := "mou_kongcheng"
const PILE := "mou_stars"
const JUDGE := "mou_kongcheng_judge"


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _new(sim, actor: int, rule: String, stage: String, extra: Dictionary = {}) -> void:
	var data := {"source": actor, "target": -1, "effect": rule, "step": stage}
	data.merge(extra, true)
	sim._new_frame(FRAME, data)


static func observe(sim, kind: String, ev: Dictionary) -> void:
	if kind == "damage" and ev.get("nature") == "fire":
		var actor := int(ev.actor)
		if actor < 0 or actor == int(ev.target) or not sim._has_skill(actor, FIRE, true):
			return
		var p: Dictionary = sim._players[actor]
		if p.get("b22_mission", "pending") == "pending":
			p.b22_fire_damage = int(p.get("b22_fire_damage", 0)) + int(ev.amount)
	elif kind == "dying":
		var actor := int(ev.actor)
		var p: Dictionary = sim._players[actor]
		if p.get("b22_mission", "pending") == "pending" and sim._has_skill(actor, FIRE, true):
			p.b22_mission = "failed"
			sim._emit("skill_mission", {"actor": actor, "skill": FIRE, "outcome": "failure"})
	elif kind == "use" and not sim._frames.is_empty():
		var card: Dictionary = sim._frames.back()
		if (card.kind == "card" and int(card.source) == int(ev.actor) and card.effect == ev.card
				and not card.get("delay_resolution", false)):
			var pending := pending_veto(sim, int(ev.actor), String(ev.card))
			if not pending.is_empty():
				card.b22_veto = pending


static func pending_veto(sim, caster: int, card: String) -> Dictionary:
	var observers: Array[int] = []
	for actor: int in Ledger.seats(sim, sim._active):
		if (actor != caster and sim._players[actor].get("b22_kan_marks", []).has(card)
				and sim._has_skill(actor, KAN)):
			observers.append(actor)
	return {} if observers.is_empty() else {"owner": caster, "card": card, "observers": observers, "canceled": false}


static func offer_veto(sim, pending: Dictionary) -> bool:
	if pending.canceled:
		return false
	while not pending.observers.is_empty():
		var actor := int(pending.observers.pop_front())
		if (sim._present(actor) and sim._has_skill(actor, KAN)
				and sim._players[actor].get("b22_kan_marks", []).has(pending.card)):
			_new(sim, actor, KAN, "kan_veto", {"target": int(pending.owner), "pending": pending})
			return true
	return false


static func before_card(sim, card: Dictionary) -> bool:
	var pending: Dictionary = card.get("b22_veto", {})
	if pending.is_empty():
		return false
	if offer_veto(sim, pending):
		return true
	if pending.canceled:
		card.step = "finish"
		card.b22_whole_cancel = true
	card.erase("b22_veto")
	return false


static func skip_skill(p: Dictionary, key: String) -> bool:
	return p.get("b22_mission") == "succeeded" and key in [FIRE, KAN]


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if not sim._has_skill(actor, FIRE) or int(sim._hero_turn.used.get(FIRE, -1)) == _phase(sim):
		return
	for target: int in Ledger.seats(sim, actor, false):
		opts.append(sim._opt(PLAY, -1, target, FIRE, FIRE))


static func start_fire(sim, actor: int, target: int) -> void:
	sim._hero_turn.used[FIRE] = _phase(sim)
	Ledger.skill(sim, actor, FIRE)
	_new(sim, actor, FIRE, "fire_first", {"target": target})


static func round_open(sim) -> bool:
	for actor: int in Ledger.seats(sim, sim._active):
		if not sim._has_skill(actor, KAN):
			continue
		var p: Dictionary = sim._players[actor]
		if int(p.get("b22_kan_round", -1)) == sim._round:
			continue
		p.b22_kan_round = sim._round
		p.b22_kan_marks = []
		if int(p.get("b22_kan_total", 0)) < 4:
			_new(sim, actor, KAN, "kan_record", {"chosen": []})
			return true
	return false


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor):
		return false
	var p: Dictionary = sim._players[actor]
	if (p.get("b22_mission", "pending") == "pending" and int(p.get("b22_fire_damage", 0)) >= sim._seat_count
			and sim._has_skill(actor, FIRE)):
		Ledger.skill(sim, actor, FIRE)
		p.b22_mission = "succeeded"
		p.b22_kan_marks = []
		p.b22_success_turn = sim._turn
		sim._emit("skill_removed", {"actor": actor, "skills": [FIRE, KAN], "reason": FIRE})
		Turn.add_skill(sim, actor, STAR, FIRE)
		Turn.add_skill(sim, actor, CITY, FIRE)
		sim._emit("skill_mission", {"actor": actor, "skill": FIRE, "outcome": "success"})
		if p.hero == "pc_hero_668":
			p.b22_portrait = 669
			sim._emit("appearance_state", {"actor": actor, "source_spell_id": 16015, "native_figure": 669})
		return true
	if (not sim._has_skill(actor, STAR) or sim._hero_turn.asked.has(STAR)
			or int(p.get("b22_success_turn", -1)) == sim._turn):
		return false
	sim._hero_turn.asked[STAR] = true
	var pile := Ledger.pile(sim, actor, PILE)
	var amount := maxi(0, 7 - 3 * int(p.get("b22_star_prepares", 0)))
	if amount == 0 and pile.is_empty():
		return false
	Ledger.skill(sim, actor, STAR)
	p.b22_star_prepares = int(p.get("b22_star_prepares", 0)) + 1
	for id: int in pile:
		sim._to_discard(id)
	var fresh: Array[int] = []
	for _i in amount:
		var id: int = sim._pop_draw()
		if id < 0:
			break
		fresh.append(id)
	Ledger._assign(sim, actor, PILE, fresh)
	if not fresh.is_empty():
		_new(sim, actor, STAR, "star_top", {"chosen": [], "in_prepare": true})
	return true


static func at_end(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, STAR) or sim._hero_turn.get("b22_star_top_pre", false)
			or sim._hero_turn.asked.has("b22_star_end") or Ledger.pile(sim, actor, PILE).is_empty()):
		return false
	sim._hero_turn.asked.b22_star_end = true
	_new(sim, actor, STAR, "star_top", {"chosen": [], "in_prepare": false})
	return true


static func add_hand(sim, actor: int, ids: Array[int]) -> void:
	if sim._has_skill(actor, STAR):
		ids.append_array(Ledger.pile(sim, actor, PILE))


static func is_star(sim, actor: int, id: int) -> bool:
	return Ledger.pile(sim, actor, PILE).has(id)


static func damage_window(sim, f: Dictionary, amount: int) -> bool:
	var actor := int(f.target)
	if (amount <= 0 or f.get("b22_city_target", -1) == actor
			or not sim._has_skill(actor, CITY) or not sim._has_skill(actor, STAR)):
		return false
	f.b22_city_target = actor
	f.amount = amount
	f.step = "b22_city_resume"
	Ledger.skill(sim, actor, CITY)
	if Ledger.pile(sim, actor, PILE).is_empty():
		f.amount = amount + 1
	else:
		sim._begin_variant_judge(actor, JUDGE)
	return true


static func judged(sim, hit: Dictionary, actor: int, id: int, taken: bool) -> void:
	if id < 0:
		return
	var stars := Ledger.pile(sim, actor, PILE).size()
	var protects := int(sim._cards[id].rank) <= stars
	if not taken:
		sim._to_discard(id)
	sim._emit("judge", {"actor": actor, "effect": CITY, "shown": sim._public_card(id), "stars": stars, "success": protects})
	if protects:
		hit.amount = maxi(0, int(hit.amount) - 1)


static func project(p: Dictionary, state: Dictionary, owned: bool) -> void:
	if p.has("b22_fire_damage"):
		state.huoji_damage = int(p.b22_fire_damage)
	if p.has("b22_mission"):
		state.huoji_mission = p.b22_mission
	if p.has("b22_kan_marks"):
		state.kanpo_count = p.b22_kan_marks.size()
		if owned:
			state.kanpo_names = p.b22_kan_marks.duplicate()
	if p.has("b22_portrait"):
		state.native_portrait_variant = int(p.b22_portrait)
		state.lost_skills = state.get("lost_skills", []) + [FIRE, KAN]


static func _fire_damage(sim, owner: int, peer: int) -> void:
	if sim._present(peer):
		sim._new_frame("damage", {"source": owner, "target": peer, "effect": FIRE, "material": -1,
			"nature": "fire", "amount": 1})


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"fire_first":
			f.step = "fire_faction"
			_fire_damage(sim, actor, int(f.target))
			return
		"fire_faction":
			var faction: String = sim._effective_faction(int(f.target))
			f.peers = Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool:
				return seat != int(f.target) and sim._effective_faction(seat) == faction)
			f.step = "fire_next"
			return
		"fire_next":
			if f.peers.is_empty():
				sim._frames.pop_back()
			else:
				_fire_damage(sim, actor, int(f.peers.pop_front()))
			return
		"kan_record":
			var p: Dictionary = sim._players[actor]
			var limit := 4 - int(p.get("b22_kan_total", 0))
			if f.chosen.size() < limit:
				var last: Array = p.get("b22_kan_previous", [])
				for key: String in C.CARDS:
					if C.definition(key).kind in ["basic", "trick", "delayed"] and not last.has(key):
						var opt: Dictionary = sim._opt("kan_name", -1, -1, key, KAN)
						opt.label = "记录【%s】" % C.card_name(key)
						opts.append(opt)
			if not f.chosen.is_empty():
				var commit := Ledger.op(sim, f, "commit")
				commit.label = "确认记录%d个牌名" % f.chosen.size()
				opts.append(commit)
			Ledger.ask(sim, f, actor, opts, true, ASK)
			sim._choice.record_left = limit - f.chosen.size()
		"kan_veto":
			var opt := Ledger.op(sim, f, "invoke")
			opt.label = "移除记录，令此牌无效"
			opts.append(opt)
			Ledger.ask(sim, f, actor, opts, true, ASK)
			sim._choice.played_card = String(f.pending.card)
		"star_top":
			for id: int in Ledger.pile(sim, actor, PILE):
				if not f.chosen.has(id):
					opts.append(Ledger.op(sim, f, "select", id))
			if not f.chosen.is_empty():
				var commit := Ledger.op(sim, f, "commit")
				commit.label = "将%d张星牌置于堆顶" % f.chosen.size()
				opts.append(commit)
			Ledger.ask(sim, f, actor, opts, true, ASK)
			sim._choice.selected_count = f.chosen.size()
		_:
			sim._frames.pop_back()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	var p: Dictionary = sim._players[actor]
	match String(f.step):
		"kan_record":
			if op.action == "commit":
				sim._frames.pop_back()
				p.b22_kan_previous = f.chosen.duplicate()
				p.b22_kan_marks = f.chosen.duplicate()
				p.b22_kan_total = int(p.get("b22_kan_total", 0)) + f.chosen.size()
				Ledger.skill(sim, actor, KAN)
				sim._emit("skill_mark", {"actor": actor, "skill": KAN, "mark": "看破", "amount": f.chosen.size()})
			else:
				f.chosen.append(String(op.effective))
		"kan_veto":
			sim._frames.pop_back()
			p.b22_kan_marks.erase(String(f.pending.card))
			f.pending.canceled = true
			Ledger.skill(sim, actor, KAN)
			sim._emit("skill_card_nullified", {"actor": actor, "target": int(f.pending.owner), "skill": KAN, "card": f.pending.card})
			sim._draw(actor, 1)
		"star_top":
			if op.action == "commit":
				sim._frames.pop_back()
				var pile := Ledger.pile(sim, actor, PILE)
				for i in range(f.chosen.size() - 1, -1, -1):
					var id := int(f.chosen[i])
					pile.erase(id)
					sim._deck.push_front(id)
				if f.in_prepare:
					sim._hero_turn.b22_star_top_pre = true
				sim._emit("skill_put_top", {"actor": actor, "skill": STAR, "amount": f.chosen.size()})
			else:
				f.chosen.append(int(op.card))
