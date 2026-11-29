extends RefCounted
## PC 4.6.1.0: LianZhu/XiaHui, TanBei/SiDao and QianChong/ShangJian.
## Target privileges are phase-scoped; a handed-over card stays locked until
## that holder actually loses HP. Losing shield is not losing HP.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Field := preload("res://rules/pc_native_sp_field_rules.gd")
const Ward := preload("res://rules/pc_native_sp_ward_rules.gd")
const FRAME := "pc_native_sp_links"
const ASK := "pc_native_sp_links_choice"
const PLAY := "pc_native_sp_links_play"
const LIAN := "sp_lianzhu"
const XIA := "sp_xiahui"
const TAN := "sp_tanbei"
const SI := "sp_sidao"
const QIAN := "sp_qianchong"
const JIAN := "sp_shangjian"
const MING := "sp_mingzhe"
const KINDS := {"basic": "基本牌", "trick": "锦囊牌", "equipment": "装备牌"}


static func _new(sim, actor: int, key: String, stage: String, data := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": key, "step": stage}
	f.merge(data, true)
	sim._new_frame(FRAME, f)


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _kind(sim, card: String) -> String:
	var key := String(C.definition(card).get("kind", ""))
	return "trick" if key == "delayed" else "equipment" if key in sim._equip_slots() else key


static func _uniform(sim, actor: int) -> String:
	var equips := Ward._equips(sim, actor)
	if equips.is_empty():
		return ""
	var first := C.is_red(Wu.suit(sim, actor, equips[0]))
	for id: int in equips:
		if C.is_red(Wu.suit(sim, actor, id)) != first:
			return ""
	return "red" if first else "black"


static func provides(sim, actor: int, key: String, ownership_only: bool) -> bool:
	if ownership_only or key not in ["weimu", MING] or not sim._has_skill(actor, QIAN):
		return false
	return _uniform(sim, actor) == ("red" if key == MING else "black")


static func project(sim, actor: int, state: Dictionary) -> void:
	var skills: Array = state.get("gained_skills", []).duplicate()
	for key: String in ["weimu", MING]:
		if provides(sim, actor, key, false) and key not in skills:
			skills.append(key)
	if not skills.is_empty():
		state.gained_skills = skills


static func _lian(sim, owner: int) -> Dictionary:
	if owner != sim._active or sim._phase != "play":
		return {}
	var mark: Dictionary = sim._players[owner].get("b71_lian", {})
	return mark if int(mark.get("epoch", -1)) == _epoch(sim) else {}


static func _owns(sim, actor: int, id: int) -> bool:
	return id >= 0 and actor >= 0 and actor < sim._seat_count and sim._present(actor) and id in Ledger.he(sim, actor)


static func _tan(sim, owner: int) -> Dictionary:
	var mark: Dictionary = sim._players[owner].get("b71_tan", {})
	return mark if int(mark.get("epoch", -1)) == _epoch(sim) else {}


static func target_allowed(sim, actor: int, peer: int) -> bool:
	if actor < 0 or actor != sim._active or sim._phase != "play":
		return true
	var mark := _tan(sim, actor)
	return mark.is_empty() or not mark.exclude or int(mark.seat) != peer


static func unrestricted(sim, actor: int, peer: int, card: String) -> bool:
	if actor < 0 or actor != sim._active or sim._phase != "play":
		return false
	var p: Dictionary = sim._players[actor]
	if int(p.get("b71_qian_epoch", -1)) == _epoch(sim) and p.get("b71_qian_kind") == _kind(sim, card):
		return true
	var tan := _tan(sim, actor)
	if not tan.is_empty() and not tan.exclude and int(tan.seat) == peer:
		return true
	var lian := _lian(sim, actor)
	return peer != actor and not lian.is_empty() and _owns(sim, peer, int(lian.card))


static func _lock(sim, actor: int, id: int) -> void:
	var p: Dictionary = sim._players[actor]
	var ids: Array = p.get("b71_xia_cards", [])
	if id not in ids:
		ids.append(id)
		p.b71_xia_cards = ids
		p.b71_xia_hp = int(p.hp)


static func forget_origin(sim, id: int) -> void:
	var traces: Dictionary = sim._v5_state.get("b71_black_origins", {})
	traces.erase(id)


static func take(sim, owner: int, id: int) -> void:
	forget_origin(sim, id)
	var marked: Array = sim._players[owner].get("b71_xia_cards", [])
	marked.erase(id)
	if not sim._present(owner) or not sim._has_skill(owner, XIA) or not _owns(sim, owner, id):
		return
	if not C.is_red(Wu.suit(sim, owner, id)):
		var traces: Dictionary = sim._v5_state.get("b71_black_origins", {})
		traces[id] = owner
		sim._v5_state.b71_black_origins = traces


static func gained(sim, actor: int, ids: Array) -> void:
	var traces: Dictionary = sim._v5_state.get("b71_black_origins", {})
	var source := int(sim._active)
	var mark := _lian(sim, source) if source >= 0 else {}
	for id: int in ids:
		if traces.has(id):
			var origin := int(traces[id])
			traces.erase(id)
			if origin != actor and sim._present(origin) and sim._has_skill(origin, XIA):
				_lock(sim, actor, id)
		if actor != source and not mark.is_empty() and id == int(mark.card) and sim._present(source):
			if sim._has_skill(source, XIA):
				_lock(sim, actor, id)
			var q: Array = sim._v5_state.get("b71_lian_queue", [])
			q.append([source, actor, id, _epoch(sim)])
			sim._v5_state.b71_lian_queue = q


static func hand_allowed(sim, actor: int, id: int) -> bool:
	return id < 0 or id not in sim._players[actor].hand or id not in sim._players[actor].get("b71_xia_cards", [])


static func exempt(sim, actor: int, id: int) -> bool:
	return sim._has_skill(actor, XIA) and not C.is_red(Wu.suit(sim, actor, id))


static func limit_bonus(sim, actor: int) -> int:
	if not sim._has_skill(actor, XIA):
		return 0
	return sim._players[actor].hand.filter(func(id: int) -> bool:
		return exempt(sim, actor, id) and not sim._native_sp_prior_limit_exempt(actor, id)).size()


static func life_event(sim, kind: String, event: Dictionary) -> void:
	if kind not in ["damage", "hp_loss", "heal", "max_hp"]:
		return
	var peer := int(event.get("target", -1))
	if peer < 0:
		return
	var p: Dictionary = sim._players[peer]
	if not p.has("b71_xia_hp"):
		return
	if int(p.hp) < int(p.b71_xia_hp):
		p.erase("b71_xia_cards")
		p.erase("b71_xia_hp")
	else:
		p.b71_xia_hp = int(p.hp)


static func note_loss(sim, actor: int, ids: Array) -> void:
	if not sim._has_skill(actor, JIAN):
		return
	var p: Dictionary = sim._players[actor]
	if int(p.get("b71_jian_turn", -1)) != sim._turn:
		p.b71_jian_turn = sim._turn
		p.b71_jian_count = 0
	p.b71_jian_count += ids.size()


static func end_phase(sim) -> bool:
	for actor: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[actor]
		if not sim._has_skill(actor, JIAN) or int(p.get("b71_jian_turn", -1)) != sim._turn or int(p.get("b71_jian_seen", -1)) == sim._turn:
			continue
		p.b71_jian_seen = sim._turn
		var n := int(p.b71_jian_count)
		if n > 0 and n <= int(p.hp):
			Ledger.skill(sim, actor, JIAN)
			sim._draw(actor, n)
			return true
	return false


static func play_open(sim, actor: int) -> bool:
	var p: Dictionary = sim._players[actor]
	if (not sim._has_skill(actor, QIAN) or not _uniform(sim, actor).is_empty()
			or int(p.get("b71_qian_seen", -1)) == _epoch(sim)):
		return false
	p.b71_qian_seen = _epoch(sim)
	_new(sim, actor, QIAN, "qian_kind")
	return true


static func _side_valid(sim, actor: int, peer: int) -> bool:
	return (sim._present(peer) and not sim._zone_choices(peer, true, actor).is_empty()
		and sim._native_target_allowed(actor, peer, "shunshou") and sim._native_virtual_snatch_reach(actor, peer))


static func card_begun(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if actor != sim._active or sim._phase != "play" or f.get("delay_resolution", false) or not sim._has_skill(actor, SI):
		return
	var prior: Array = sim._hero_turn.get("b71_si_targets", []) if int(sim._hero_turn.get("b71_si_epoch", -1)) == _epoch(sim) else []
	var now: Array = sim._native_declared_targets(f).filter(func(seat: int) -> bool: return seat != actor)
	sim._hero_turn.b71_si_targets = now.duplicate()
	sim._hero_turn.b71_si_epoch = _epoch(sim)
	f.b71_si_peers = now.filter(func(peer: int) -> bool: return peer in prior)


static func _side_costs(sim, actor: int) -> Array:
	return sim._players[actor].hand.filter(func(id: int) -> bool: return sim._native_material_allowed(actor, id))


static func after_card(sim, f: Dictionary) -> void:
	if not f.has("b71_si_peers"):
		return
	var actor := int(f.source)
	if actor != sim._active or sim._phase != "play" or not sim._present(actor) or sim._native_no_more_uses(actor):
		return
	if int(sim._hero_turn.used.get(SI, -1)) == _epoch(sim) or _side_costs(sim, actor).is_empty():
		return
	var peers: Array = f.b71_si_peers.filter(func(seat: int) -> bool: return _side_valid(sim, actor, seat))
	if not peers.is_empty():
		_new(sim, actor, SI, "si_card", {"peers": peers})


static func after_damage(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	var peer := int(f.target)
	var mark := _lian(sim, actor) if actor >= 0 else {}
	if (mark.is_empty() or f.get("b71_link_claim", false) or not sim._has_skill(actor, LIAN)
			or not _owns(sim, peer, int(mark.card))):
		return false
	f.b71_link_claim = true
	_new(sim, actor, LIAN, "lian_claim", {"target": peer, "card": int(mark.card)})
	return true


static func flush(sim) -> bool:
	var q: Array = sim._v5_state.get("b71_lian_queue", [])
	while not q.is_empty():
		var row: Array = q.pop_front()
		var actor := int(row[0])
		var peer := int(row[1])
		var id := int(row[2])
		if sim._present(actor) and _owns(sim, peer, id) and int(row[3]) == _epoch(sim):
			_new(sim, actor, LIAN, "lian_reply", {"target": peer, "card": id})
			return true
	return false


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if Ledger.seats(sim, actor, false).is_empty():
		return
	for key: String in [TAN, LIAN]:
		if not sim._has_skill(actor, key) or int(sim._hero_turn.used.get(key, -1)) == _epoch(sim):
			continue
		if key == LIAN and Ledger.he(sim, actor).is_empty():
			continue
		var row: Dictionary = sim._opt(PLAY, -1, -1, key, key)
		row.label = "贪狈 · 指定一名其他角色" if key == TAN else "连诛 · 展示并赠予一张牌"
		opts.append(row)


static func begin_play(sim, actor: int, key: String) -> void:
	_new(sim, actor, key, "lian_card" if key == LIAN else "peer")


static func _preceding(sim, actor: int) -> int:
	for i in range(1, sim._seat_count):
		var prior: int = sim._seat_offset(actor, -i)
		if sim._present(prior):
			return prior
	return -1


static func _op(sim, f: Dictionary, action: String, label: String, id := -1, peer := -1) -> Dictionary:
	var op := Ledger.op(sim, f, action, id, peer)
	op.label = label
	return op


static func _card(sim, f: Dictionary, action: String, id: int) -> Dictionary:
	var face: Dictionary = sim._public_card(id)
	var row := _op(sim, f, action, "%s%s %s" % [C.SUITS.get(face.suit, ""), C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))], id)
	row.direct_material = true
	return row


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], optional: bool, hint: String) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	if not sim._present(actor) or (peer >= 0 and not sim._present(peer)):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"peer", "si_peer":
			var peers: Array = Ledger.seats(sim, actor, false) if f.step == "peer" else f.peers
			for seat: int in peers:
				opts.append(_op(sim, f, "sp_link_peer", String(sim._hero_profile(sim._players[seat].hero).name), -1, seat))
			_ask(sim, f, actor, opts, true, "选择要指定的其他角色")
		"lian_card", "si_card":
			var cards: Array = Ledger.he(sim, actor) if f.step == "lian_card" else _side_costs(sim, actor)
			for id: int in cards:
				opts.append(_card(sim, f, "sp_link_card", id))
			_ask(sim, f, actor, opts, true, "选择用牌所需的实体牌")
		"lian_reply":
			for id: int in Ledger.he(sim, peer):
				if id != int(f.card):
					opts.append(_card(sim, f, "sp_link_lian_return", id))
			opts.append(_op(sim, f, "sp_link_lian_draw", "令发动者摸两张牌"))
			_ask(sim, f, peer, opts, false, "连诛：交给发动者另一张牌，并将连诛牌交给你的上家；或令其摸二")
		"lian_claim":
			opts.append(_op(sim, f, "sp_link_claim", "取回「连诛」标记的牌", -1, peer))
			_ask(sim, f, actor, opts, true, "连诛：是否获得此牌？")
		"tan_reply":
			if not sim._zone_choices(peer, true, actor).is_empty():
				opts.append(_op(sim, f, "sp_link_tan_exclude", "其随机获你一张牌，但此阶段不能对你用牌"))
			opts.append(_op(sim, f, "sp_link_tan_free", "其对你用牌没有距离和次数限制"))
			_ask(sim, f, peer, opts, false, "贪狈：选择本阶段的效果")
		"qian_kind":
			for key: String in KINDS:
				var row := _op(sim, f, "sp_link_qian", KINDS[key])
				row.category = key
				row.id += ":" + key
				opts.append(row)
			_ask(sim, f, actor, opts, false, "谦冲：选择本阶段无距离和次数限制的牌类")


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var owner := int(f.source)
	var peer := int(f.target)
	var id := int(op.card)
	var key := String(f.effect)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_link_card":
			f.card = id
			f.step = "si_peer" if key == SI else "peer"
		"sp_link_peer":
			peer = int(op.target)
			sim._hero_turn.used[key] = _epoch(sim)
			Ledger.skill(sim, owner, key)
			match key:
				TAN:
					f.target = peer
					f.step = "tan_reply"
				LIAN:
					sim._frames.pop_back()
					id = int(f.card)
					sim._players[owner].b71_lian = {"epoch": _epoch(sim), "card": id}
					sim._emit("card_revealed", {"actor": actor, "skill": LIAN, "shown": sim._public_card(id)})
					Ledger.give(sim, owner, peer, id, LIAN)
				SI:
					sim._frames.pop_back()
					sim._play_card(actor, peer, int(f.card), "shunshou", SI)
		"sp_link_lian_return":
			sim._frames.pop_back()
			var prior := _preceding(sim, peer)
			Ledger.give(sim, peer, owner, id, LIAN)
			if prior >= 0 and _owns(sim, peer, int(f.card)):
				Ledger.give(sim, peer, prior, int(f.card), LIAN)
		"sp_link_lian_draw":
			sim._frames.pop_back()
			sim._draw(owner, 2)
		"sp_link_claim":
			sim._frames.pop_back()
			Ledger.skill(sim, owner, LIAN)
			Ledger.give(sim, peer, owner, int(f.card), LIAN)
		"sp_link_tan_exclude", "sp_link_tan_free":
			sim._frames.pop_back()
			var exclusion: bool = op.action == "sp_link_tan_exclude"
			sim._players[owner].b71_tan = {"epoch": _epoch(sim), "seat": peer, "exclude": exclusion}
			if exclusion:
				var zone := Field._weighted_zone(sim, owner, peer)
				if not zone.is_empty():
					sim._snatch_card(owner, peer, zone, TAN)
		"sp_link_qian":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, QIAN)
			sim._players[actor].b71_qian_epoch = _epoch(sim)
			sim._players[actor].b71_qian_kind = String(op.category)
