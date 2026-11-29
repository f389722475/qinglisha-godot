extends RefCounted
## PC 365/366/367 and 11004/11005. LianJi owns a real weapon use and one
## following virtual card; track only HP actually lost to that use.
## KuangCai emits a deterministic decision budget; the session owns the clock.

const C := preload("res://content/identity_catalog.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Recon := preload("res://rules/pc_native_sp_recon_rules.gd")
const Phase := preload("res://rules/pc_native_sp_phase_rules.gd")
const Prints := preload("res://content/pc_military_prints.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "pc_native_sp_schemes"
const ASK := "pc_native_sp_schemes_choice"
const PLAY := "pc_native_sp_schemes_play"
const LIAN := "sp_lianji"
const MOU := "sp_moucheng"
const JIN := "sp_jingong"
const KUANG := "sp_kuangcai"
const SHE := "sp_shejian"
const SPECIAL := ["meirenji", "xiaolicangdao"]
const ATTACKS := ["juedou", "huogong", "nanman", "wanjian", "sha"]
const TIMED_REPLIES := ["dodge", "duel", "aoe_sha", "counter", "rescue", "collateral_sha", "fan_change", "swords_choice"]


static func _name(sim, owner: int) -> String:
	return String(sim._hero_profile(sim._players[owner].hero).name)


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _open(sim, owner: int, key: String, state: String, fields := {}) -> void:
	var frame := {"source": owner, "target": -1, "effect": key, "step": state}
	frame.merge(fields, true)
	sim._new_frame(FRAME, frame)


static func _op(sim, f: Dictionary, action: String, label: String, card := -1, peer := -1) -> Dictionary:
	var row := Ledger.op(sim, f, action, card, peer)
	row.label = label
	row.direct_material = card >= 0
	return row


static func _ask(sim, f: Dictionary, owner: int, rows: Array[Dictionary], hint: String, optional := false) -> void:
	Ledger.ask(sim, f, owner, rows, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func _jin_pay(sim, actor: int) -> Array[int]:
	return Ledger.he(sim, actor).filter(func(id: int) -> bool:
		var effect := String(sim._cards[id].type)
		return sim._native_material_allowed(actor, id) and (effect == "sha" or Recon.category(effect) == 2))


static func _jin_reroll(sim, actor: int) -> Array[String]:
	var ordinary: Array[String] = []
	for row: Array in Prints.ROWS:
		var effect := String(row[2])
		if C.definition(effect).get("kind", "") == "trick" and effect != "wuxie" and effect not in ordinary:
			ordinary.append(effect)
	sim._rng.shuffle(ordinary)
	var choices := ordinary.slice(0, 2)
	choices.append(SPECIAL[sim._rng.pick(SPECIAL.size())])
	return choices


static func _jin_options(sim, actor: int, shape: String) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id in _jin_pay(sim, actor):
		for offered: Dictionary in sim._play_options(actor, -1, "", id, false, shape, JIN):
			var row := offered.duplicate()
			row.action = "sp_schemes_jin_use"
			row.skill = JIN
			row.direct_material = true
			var face: Dictionary = sim._cards[id]
			row.label = "%s %d → %s" % [C.card_name(String(face.type)), int(face.rank), C.card_name(shape)]
			var targets: Array[String] = []
			for peer: int in row.get("targets", [int(row.target)]):
				if peer >= 0 and peer != actor:
					targets.append(_name(sim, peer))
			if int(row.get("collateral_victim", -1)) >= 0:
				targets.append(_name(sim, int(row.collateral_victim)))
			if not targets.is_empty():
				row.label += " · " + "、".join(targets)
			opts.append(row)
	return opts


static func lost(sim, actor: int, key: String) -> bool:
	return key == LIAN and bool(sim._players[actor].get("b83_mou", false))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	var used: Dictionary = sim._hero_turn.get("used", {})
	if sim._has_skill(actor, LIAN) and int(used.get(LIAN, -1)) != _epoch(sim) and Ledger.seats(sim, actor, false).size() >= 2:
		opts.append(sim._opt(PLAY, -1, -1, LIAN, LIAN))
	if (sim._has_skill(actor, JIN) and int(used.get(JIN, -1)) != _epoch(sim) and not _jin_pay(sim, actor).is_empty()
			and int(sim._hero_turn.get("b83_jin_all_unusable", -1)) != _epoch(sim)):
		opts.append(sim._opt(PLAY, -1, -1, JIN, JIN))


static func begin_play(sim, actor: int, ability: String) -> void:
	if ability == LIAN:
		_open(sim, actor, LIAN, "lian_first")
	else:
		if int(sim._hero_turn.get("b83_jin_epoch", -1)) != _epoch(sim):
			sim._hero_turn.b83_jin_epoch = _epoch(sim)
			sim._hero_turn.b83_jin_offer = _jin_reroll(sim, actor)
		_open(sim, actor, JIN, "jin_shape", {"shapes": sim._hero_turn.b83_jin_offer.duplicate()})


static func landed(sim, f: Dictionary, hp_loss: int) -> void:
	var actor := int(f.source)
	if actor < 0 or not sim._present(actor):
		return
	sim._players[actor].b83_dealt = sim._turn
	if not sim._frames.is_empty() and sim._frames.size() >= 2 and hp_loss > 0:
		var origin: Dictionary = sim._frames[-2]
		if (origin.kind == "card" and origin.has("b83_lian_owner") and int(origin.source) == actor
				and f.effect == origin.effect):
			var owner := int(origin.b83_lian_owner)
			if sim._present(owner):
				var p: Dictionary = sim._players[owner]
				p.b83_lian_points = int(p.get("b83_lian_points", 0)) + hp_loss
				sim._emit("skill_mark", {"actor": owner, "skill": LIAN, "amount": p.b83_lian_points})


static func after_damage(sim, f: Dictionary) -> void:
	if f.get("b83_awake_scan", false) or int(f.source) < 0:
		return
	f.b83_awake_scan = true
	for owner in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[owner]
		if p.get("b83_mou", false) or int(p.get("b83_lian_points", 0)) <= 2 or not sim._has_skill(owner, MOU):
			continue
		p.b83_mou = true
		p.max_hp += 1
		var skills: Array = p.get("hero_gained", [])
		if JIN not in skills:
			skills.append(JIN)
		p.hero_gained = skills
		if sim._native_succession_hero_rules():
			Ledger.skill(sim, owner, MOU)
		sim._emit("awaken", {"actor": owner, "skill": MOU, "max_hp": p.max_hp})
		sim._heal(owner, owner, MOU)


static func end_tail(sim, actor: int) -> bool:
	if not sim._present(actor):
		return false
	var p: Dictionary = sim._players[actor]
	if int(p.get("b83_jin_use_turn", -1)) != sim._turn:
		return false
	p.erase("b83_jin_use_turn")
	if int(p.get("b83_dealt", -1)) == sim._turn:
		return false
	CV.lose_hp(sim, actor, 1, JIN)
	return true


static func _lian_cast(sim, f: Dictionary) -> void:
	var fighter := int(f.fighter)
	var victim := int(f.target)
	var owner := int(f.source)
	sim._frames.pop_back()
	if not sim._present(fighter) or not sim._present(victim) or sim._native_no_more_uses(fighter) or not Phase.can_use(sim, fighter):
		return
	var names: Array[String] = []
	for effect: String in ATTACKS:
		if not sim._native_target_allowed(fighter, victim, effect):
			continue
		var viable := true
		match effect:
			"sha":
				viable = not sim._native_sha_forbidden(fighter) and sim._sha_in_range(fighter, victim, sim._equipment(fighter, "weapon"))
			"huogong":
				viable = not sim._players[victim].hand.is_empty()
			"juedou":
				viable = not sim._native_blocked_target(victim, effect)
		if viable:
			names.append(effect)
	if names.is_empty():
		return
	var effect := names[sim._rng.pick(names.size())]
	if effect == "sha":
		Gear.begin_sha(sim, fighter, victim, [], LIAN, false, [], false, 0, "", -1, {"b83_lian_owner": owner})
	else:
		sim._native_virtual_trick(fighter, effect, [victim], [], LIAN, -1, 0, owner, {"b83_lian_owner": owner})


static func _weapon(sim, fighter: int) -> void:
	if sim._native_area_closed(fighter, "weapon") or sim._native_no_more_uses(fighter) or not Phase.can_use(sim, fighter):
		return
	var choices: Array = sim._deck.filter(func(id: int) -> bool: return C.definition(String(sim._cards[id].type)).get("kind", "") == "weapon")
	if choices.is_empty():
		return
	var id: int = choices[sim._rng.pick(choices.size())]
	if sim._play_options(fighter, -1, "", id).is_empty():
		return
	sim._deck.erase(id)
	sim._ordering.append(id)
	sim._play_card(fighter, fighter, id, String(sim._cards[id].type), "", -1, false, [], false, true)


static func kuang_open(sim, actor: int) -> bool:
	if not sim._has_skill(actor, KUANG) or int(sim._hero_turn.get("b83_kuang_seen", -1)) == _epoch(sim):
		return false
	sim._hero_turn.b83_kuang_seen = _epoch(sim)
	_open(sim, actor, KUANG, "kuang")
	return true


static func kuang_live(sim, actor: int) -> bool:
	return actor == sim._active and sim._phase == "play" and int(sim._hero_turn.get("b83_kuang_live", -1)) == _epoch(sim)


static func timed(sim, chooser: int, kind: String) -> int:
	if not kuang_live(sim, sim._active):
		return -1
	if kind == "play" and chooser == sim._active:
		return maxi(0, 5 - int(sim._hero_turn.get("b83_kuang_uses", 0)))
	return 5 if kind in TIMED_REPLIES else -1


static func observe(sim, kind: String, event: Dictionary) -> void:
	var actual_use := kind == "use" or (kind == "respond" and String(event.get("card", "")) in ["shan", "tao", "jiu", "wuxie"])
	if not actual_use or int(event.get("actor", -1)) != sim._active or not kuang_live(sim, sim._active):
		return
	var n := int(sim._hero_turn.get("b83_kuang_uses", 0)) + 1
	sim._hero_turn.b83_kuang_uses = n
	if n <= 5:
		sim._hero_turn.b83_kuang_draw_pending = int(sim._hero_turn.get("b83_kuang_draw_pending", 0)) + 1


static func flush(sim) -> bool:
	var pending := int(sim._hero_turn.get("b83_kuang_draw_pending", 0))
	if pending <= 0:
		return false
	sim._hero_turn.b83_kuang_draw_pending = pending - 1
	if sim._present(sim._active):
		Ledger.skill(sim, sim._active, KUANG)
		Recon.draw(sim, sim._active, 1, KUANG)
	return true


static func note_discard(sim, actor: int, suit: String, reason: String, discarder: int) -> void:
	if (sim._phase != "discard" or sim._active != actor or discarder not in [-2, actor]
			or reason in ["death", "replace", "possession", "recast"] or not sim._has_skill(actor, SHE)):
		return
	var epoch := _epoch(sim)
	if int(sim._hero_turn.get("b83_she_epoch", -1)) != epoch:
		sim._hero_turn.b83_she_epoch = epoch
		sim._hero_turn.b83_she_suits = []
	var suits: Array = sim._hero_turn.b83_she_suits
	suits.append(suit)


static func discard_tail(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, SHE) or int(sim._hero_turn.get("b83_she_done", -1)) == _epoch(sim):
		return false
	sim._hero_turn.b83_she_done = _epoch(sim)
	var suits: Array = sim._hero_turn.get("b83_she_suits", []) if int(sim._hero_turn.get("b83_she_epoch", -1)) == _epoch(sim) else []
	if suits.size() < 2 or suits.size() != _unique(suits):
		return false
	var peers := Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool: return not sim._zone_choices(peer, true, actor).is_empty())
	if peers.is_empty():
		return false
	_open(sim, actor, SHE, "she_peer", {"peers": peers})
	return true


static func _unique(suits: Array) -> int:
	var set := {}
	for suit: String in suits:
		set[suit] = true
	return set.size()


static func project(sim, actor: int, state: Dictionary) -> void:
	var p: Dictionary = sim._players[actor]
	if p.has("b83_lian_points"):
		state.lianji_marks = int(p.b83_lian_points)
	if kuang_live(sim, actor):
		state.kuangcai_seconds = timed(sim, actor, "play")


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	if not sim._present(owner):
		sim._frames.pop_back()
		return
	var rows: Array[Dictionary] = []
	match String(f.step):
		"lian_first", "lian_second", "she_peer":
			for peer: int in f.get("peers", Ledger.seats(sim, owner, false)):
				if sim._present(peer) and peer != int(f.get("fighter", -1)):
					rows.append(_op(sim, f, "sp_schemes_peer", _name(sim, peer), -1, peer))
			var label := "连计：选择用牌者" if f.step == "lian_first" else ("连计：选择被用牌者" if f.effect == LIAN else "舌剑")
			_ask(sim, f, owner, rows, label, true)
		"lian_cast":
			_lian_cast(sim, f)
		"jin_shape":
			for shape: String in f.shapes:
				if not _jin_options(sim, owner, shape).is_empty():
					var row := _op(sim, f, "sp_schemes_jin_pick", C.card_name(shape))
					row.shape = shape
					row.id += ":" + shape
					rows.append(row)
			if rows.is_empty():
				sim._hero_turn.b83_jin_all_unusable = _epoch(sim)
			_ask(sim, f, owner, rows, "矜功：从随机的三种锦囊中选一项", true)
		"jin_material":
			rows = _jin_options(sim, owner, String(f.shape))
			_ask(sim, f, owner, rows, "矜功：选择一张装备牌或杀", true)
		"kuang":
			_ask(sim, f, owner, [_op(sim, f, "sp_schemes_kuang", "限时出牌并发动狂才")],
				"狂才：起始出牌及响应均为5秒；每用一牌摸一牌、出牌时间−1秒", true)
		"she_strip":
			var peer := int(f.target)
			for zone: Dictionary in sim._zone_choices(peer, true, owner):
				var label := "暗手牌" if zone.action == "hidden" else C.card_name(String(sim._cards[int(zone.card)].type))
				var row := _op(sim, f, "sp_schemes_she_strip", label, int(zone.card), peer)
				row.zone = zone
				rows.append(row)
			_ask(sim, f, owner, rows, "舌剑：弃置一张牌")


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var peer := int(op.target)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_schemes_peer":
			match String(f.step):
				"lian_first":
					f.fighter = peer
					f.step = "lian_second"
				"lian_second":
					sim._hero_turn.used[LIAN] = _epoch(sim)
					Ledger.skill(sim, actor, LIAN)
					f.target = peer
					f.step = "lian_cast"
					_weapon(sim, int(f.fighter))
				"she_peer":
					Ledger.skill(sim, actor, SHE)
					f.target = peer
					f.step = "she_strip"
		"sp_schemes_jin_pick":
			f.shape = op.shape
			f.step = "jin_material"
		"sp_schemes_jin_use":
			sim._hero_turn.used[JIN] = _epoch(sim)
			sim._players[actor].b83_jin_use_turn = sim._turn
			sim._frames.pop_back()
			sim._play_card(actor, peer, int(op.card), String(op.effective), JIN, int(op.get("collateral_victim", -1)),
				false, op.get("targets", []))
		"sp_schemes_kuang":
			sim._hero_turn.b83_kuang_live = _epoch(sim)
			sim._hero_turn.b83_kuang_uses = 0
			Ledger.skill(sim, actor, KUANG)
			sim._frames.pop_back()
		"sp_schemes_she_strip":
			sim._frames.pop_back()
			sim._remove_zone_card(peer, op.zone, SHE, actor)
