extends RefCounted
const MaterialEdit := preload("res://content/pc_material_edit.gd")
## PC 4.6.1.0: deed/legacy and dying windows. The death dispatcher defers
## identity rewards and victory until related choices are resolved.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Hero := preload("res://content/pc_hero_batch01.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Vital := preload("res://rules/pc_native_reaction_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_sp_legacy"
const ASK := "pc_native_sp_legacy_choice"
const PLAY := "pc_native_sp_legacy_play"
const ZN := "sp_zhengnan"
const XF := "sp_xiefang"
const DX := "sp_dangxian"
const ZM := "sp_zhiman"
const GUO := "sp_guolun"
const SONG := "sp_songsang"
const ZHAN := "sp_zhanji"
const BIAO := "sp_biaozhao"
const YE := "sp_yechou"
const HY := "sp_hongyi"
const QF := "sp_quanfeng"
const REN := "sp_renshi"
const WY := "sp_wuyuan"
const HUA := "sp_huaizi"
const RECORD := "表"
const HONG_JUDGE := "pc_native_sp_hongyi_judge"
const XFER := ["wusheng", DX, ZM]


static func _new(sim, actor: int, ability: String, stage: String, fields := {}) -> void:
	var row := {"source": actor, "effect": ability, "target": -1, "step": stage}
	row.merge(fields, true)
	sim._new_frame(FRAME, row)


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func lost(sim, actor: int, ability: String) -> bool:
	return ability == HY and bool(sim._players[actor].get("b67_qf_replaced", false))


static func distance(sim, source: int) -> int:
	if not sim._has_skill(source, XF):
		return 0
	var n := 0
	for seat: int in Ledger.seats(sim, source):
		if sim._trait_sex(seat)==1:
			n += 1
	return -n


static func early_play(sim, actor: int) -> bool:
	if not sim._has_skill(actor, DX):
		return false
	Ledger.skill(sim, actor, DX)
	sim._hero_turn.b17_play_before_prepare = true
	sim._hero_turn.b17_prepare_pending = true
	sim._advance_phase("play")
	return true


static func drawn(sim, actor: int, origin: String) -> void:
	if (actor == sim._active and sim._phase == "play" and origin != ZHAN and sim._present(actor)
			and sim._has_skill(actor, ZHAN)):
		var q: Array = sim._v5_state.get("b67_zhan_queue", [])
		q.append(actor)
		sim._v5_state.b67_zhan_queue = q


static func note_discard(sim, id: int) -> void:
	if id < 0 or not id in sim._discard:
		return
	var queue: Array = sim._v5_state.get("b67_record_breakage", [])
	for owner: int in Ledger.seats(sim, sim._active):
		var pile := Ledger.pile(sim, owner, RECORD)
		if pile.is_empty() or not sim._has_skill(owner, BIAO):
			continue
		var marker := int(pile[0])
		if int(sim._cards[id].rank) == int(sim._cards[marker].rank) and not [owner, marker] in queue:
			queue.append([owner, marker])
	if not queue.is_empty():
		sim._v5_state.b67_record_breakage = queue


static func _remove_record(sim, actor: int, id: int) -> void:
	Ledger.pile(sim, actor, RECORD).erase(id)
	Ledger.pile_changed(sim, true)
	sim._to_discard(id)
	sim._emit("pile_removed", {"actor": actor, "pile": RECORD, "skill": BIAO, "amount": 1})


static func flush(sim) -> bool:
	var breaks: Array = sim._v5_state.get("b67_record_breakage", [])
	while not breaks.is_empty():
		var row: Array = breaks.pop_front()
		var actor := int(row[0])
		var id := int(row[1])
		if sim._present(actor) and id in Ledger.pile(sim, actor, RECORD):
			Ledger.skill(sim, actor, BIAO)
			_remove_record(sim, actor, id)
			CV.lose_hp(sim, actor, 1, BIAO)
			return true
	var zhan: Array = sim._v5_state.get("b67_zhan_queue", [])
	while not zhan.is_empty():
		var actor := int(zhan.pop_front())
		if sim._present(actor) and sim._has_skill(actor, ZHAN):
			Ledger.skill(sim, actor, ZHAN)
			sim._native_sp_supply_draw(actor, ZHAN)
			return true
	return false


static func _hong_links(sim, owner: int) -> Array:
	return sim._players[owner].get("b67_hong_targets", [])


static func turn_open(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	if int(p.get("b67_opened", -1)) == sim._turn:
		return
	p.b67_opened = sim._turn
	p.erase("b67_hong_targets")
	var curses: Array = sim._v5_state.get("b67_death_curses", [])
	sim._v5_state.b67_death_curses = curses.filter(func(item: Dictionary) -> bool: return int(item.peer) != actor)


static func prepare(sim, owner: int) -> bool:
	var pile := Ledger.pile(sim, owner, RECORD)
	if not sim._present(owner) or not sim._has_skill(owner, BIAO) or pile.is_empty():
		return false
	Ledger.skill(sim, owner, BIAO)
	_remove_record(sim, owner, int(pile[0]))
	_new(sim, owner, BIAO, "biao_reward")
	return true


static func offer_end(sim, owner: int) -> bool:
	if (not sim._present(owner) or not sim._has_skill(owner, BIAO) or not Ledger.pile(sim, owner, RECORD).is_empty()
			or sim._hero_turn.get("b67_biao_seen", false) or sim._hero_turn.get("turned_skip", false) or Ledger.he(sim, owner).is_empty()):
		return false
	sim._hero_turn.b67_biao_seen = true
	_new(sim, owner, BIAO, "biao_store")
	return true


static func end_tail(sim) -> bool:
	for row: Dictionary in sim._v5_state.get("b67_death_curses", []):
		var peer := int(row.peer)
		if sim._present(peer) and int(row.last) != sim._turn:
			row.last = sim._turn
			Ledger.skill(sim, int(row.owner), YE)
			CV.lose_hp(sim, peer, 1, YE)
			return true
	return false


static func _play_peers(sim, owner: int, key: String) -> Array[int]:
	return Ledger.seats(sim, owner, false).filter(func(seat: int) -> bool:
		if key == GUO:
			return not sim._players[seat].hand.is_empty()
		return key != HY or seat not in _hong_links(sim, owner))


static func _sha(sim, owner: int) -> Array:
	return sim._players[owner].hand.filter(func(id: int) -> bool: return sim._cards[id].type == "sha")


static func append_play(sim, owner: int, opts: Array[Dictionary]) -> void:
	for key: String in [GUO, HY, WY]:
		if not sim._has_skill(owner, key) or int(sim._hero_turn.used.get(key, -1)) == _epoch(sim) or _play_peers(sim, owner, key).is_empty():
			continue
		if key == WY and _sha(sim, owner).is_empty():
			continue
		var op: Dictionary = sim._opt(PLAY, -1, -1, key, key)
		op.label = "过论 · 展示对方一张手牌" if key == GUO else "弘仪 · 指定一名其他角色" if key == HY else "武缘 · 送出一张杀"
		opts.append(op)


static func begin_play(sim, owner: int, key: String) -> void:
	_new(sim, owner, key, "wy_card" if key == WY else "play_peer")


static func damage_source(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	if actor < 0 or f.get("b60_guarded", false) or f.get("b67_hong_prevented", false):
		return false
	var cursor := int(f.get("b67_hong_cursor", 0))
	while cursor < sim._seat_count:
		var owner: int = sim._seat_offset(sim._active, cursor)
		cursor += 1
		f.b67_hong_cursor = cursor
		if sim._present(owner) and sim._has_skill(owner, HY) and actor in _hong_links(sim, owner):
			Ledger.skill(sim, owner, HY)
			sim._begin_variant_judge(actor, HONG_JUDGE)
			return true
	return false


static func hong_judged(sim, f: Dictionary, actor: int, id: int, taken: bool) -> void:
	if id < 0:
		return
	var card := Wu.face(sim, actor, id, true)
	sim._emit("judge", {"actor": actor, "effect": HY, "shown": card})
	if not taken:
		sim._to_discard(id, String(card.suit), true)
	if C.is_red(String(card.suit)):
		if sim._present(int(f.target)):
			sim._draw(int(f.target), 1)
	else:
		f.amount = int(f.get("amount", 1)) - 1
		if int(f.amount) <= 0:
			f.b67_hong_prevented = true


static func prevent(sim, f: Dictionary, amount: int) -> bool:
	if amount <= 0:
		return false
	var source := int(f.source)
	var target := int(f.target)
	var p: Dictionary = sim._players[target]
	if f.effect == "sha" and int(p.hp) < int(p.max_hp) and sim._has_skill(target, REN):
		Ledger.skill(sim, target, REN)
		sim._emit("damage_prevented", {"actor": source, "target": target, "amount": amount, "skill": REN})
		var cards: Array = sim._pending_damage_materials(f)
		sim._frames.pop_back()
		for id: int in cards:
			sim._ordering.erase(id)
			sim._settle_shown_material(id, &"take", target)
		if not cards.is_empty():
			sim._gain_hand_many(target, cards, REN)
			CV.after_gain(sim, target, cards.size())
		Vital._vital_loss(sim, target, REN)
		return true
	if (source >= 0 and source != target and sim._present(source) and not f.get("b67_zhiman_seen", false)
			and sim._has_skill(source, ZM)):
		f.b67_zhiman_seen = true
		_new(sim, source, ZM, "mercy", {"target": target, "damage": f})
		return true
	return false


static func dying(sim, f: Dictionary) -> bool:
	var seat := int(f.target)
	if not sim._has_skill(seat, QF) or sim._players[seat].get("b67_quanfeng_spent", false) or f.get("b67_qf_dying_seen", false):
		return false
	f.b67_qf_dying_seen = true
	_new(sim, seat, QF, "self_rescue")
	return true


static func reset_death(sim, target: int) -> void:
	sim._players[target].erase("b67_death_seen")


static func death(sim, source: int, target: int, reason: String) -> bool:
	if reason == "possession" or sim._players[target].get("b67_death_seen", false):
		return false
	sim._players[target].b67_death_seen = true
	var jobs: Array[Array] = []
	for actor: int in Ledger.seats(sim, sim._active):
		if sim._has_skill(actor, ZN):
			jobs.append([actor, ZN, "zheng_draw"])
		if sim._has_skill(actor, SONG) and not sim._players[actor].get("b67_song_spent", false):
			jobs.append([actor, SONG, "song_end"])
		if sim._has_skill(actor, QF) and not sim._players[actor].get("b67_quanfeng_spent", false):
			jobs.append([actor, QF, "copy_dead"])
	if sim._has_skill(target, YE) and not _curse_peers(sim).is_empty():
		jobs.push_front([target, YE, "death_mark"])
	if jobs.is_empty():
		return false
	_new(sim, source, YE, "death_dispatch", {"target": target, "jobs": jobs, "reason": reason})
	return true


static func _curse_peers(sim) -> Array[int]:
	return Ledger.seats(sim, sim._active).filter(func(seat: int) -> bool:
		return int(sim._players[seat].max_hp) - int(sim._players[seat].hp) > 1)


static func _grant_max(sim, actor: int, count: int, ability: String) -> void:
	sim._players[actor].max_hp += count
	sim._emit("max_hp", {"actor": actor, "target": actor, "amount": count, "card": ability})


static func _name(sim, actor: int) -> String:
	return String(sim._hero_profile(sim._players[actor].hero).name)


static func _op(sim, f: Dictionary, action: String, label: String, id: int = -1, peer: int = -1) -> Dictionary:
	var row := Ledger.op(sim, f, action, id, peer)
	row.label = label
	return row


static func _card(sim, f: Dictionary, action: String, id: int) -> Dictionary:
	var face: Dictionary = sim._public_card(id)
	var row := _op(sim, f, action, "%s%s %s" % [C.SUITS.get(face.suit, ""), C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))], id)
	row.direct_material = true
	return row


static func _open(sim, f: Dictionary, actor: int, opts: Array[Dictionary], may_pass: bool, hint: String) -> void:
	Ledger.ask(sim, f, actor, opts, may_pass, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func _mercy_opts(sim, f: Dictionary) -> Array[Dictionary]:
	var target := int(f.target)
	var result: Array[Dictionary] = []
	for zone: Dictionary in sim._zone_choices(target, true, int(f.source)):
		if zone.action != "hidden":
			var row := _op(sim, f, "sp_leg_mercy", "防止伤害，获得" + C.card_name(zone.effective), int(zone.card), target)
			row.id += ":" + String(zone.id)
			row.zone_op = zone
			result.append(row)
	if result.is_empty():
		result.append(_op(sim, f, "sp_leg_mercy", "防止伤害（无牌可获得）", -1, target))
	return result


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	if f.step == "death_dispatch":
		while not f.jobs.is_empty():
			var row: Array = f.jobs.pop_front()
			if row[1] == YE or sim._present(int(row[0])):
				_new(sim, int(row[0]), String(row[1]), String(row[2]), {"dead": target})
				return
		sim._frames.pop_back()
		sim._after_death_skills(actor, target, String(f.reason))
		return
	if (not sim._present(actor) and f.step != "death_mark") or (target >= 0 and not sim._present(target)):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"biao_store", "wy_card", "guo_trade":
			var cards := _sha(sim, actor) if f.step == "wy_card" else Ledger.he(sim, actor)
			var action := "sp_leg_biao_store" if f.step == "biao_store" else "sp_leg_wy_id" if f.step == "wy_card" else "sp_leg_trade"
			for id: int in cards:
				opts.append(_card(sim, f, action, id))
			_open(sim, f, actor, opts, true, "选择技能所需的牌")
			if f.step == "guo_trade" and not sim._choice.is_empty():
				sim._choice.shown = sim._public_card(int(f.card))
		"biao_reward", "death_mark", "play_peer":
			var seats := _curse_peers(sim) if f.step == "death_mark" else Ledger.seats(sim, actor) if f.step == "biao_reward" else _play_peers(sim, actor, String(f.effect))
			for peer: int in seats:
				opts.append(_op(sim, f, "sp_leg_peer", _name(sim, peer), -1, peer))
			_open(sim, f, actor, opts, f.step != "biao_reward", "选择技能目标")
		"mercy":
			_open(sim, f, actor, _mercy_opts(sim, f), true, "制蛮：是否防止对其造成的伤害？")
		"zheng_draw", "song_end", "copy_dead", "self_rescue":
			var labels := {"zheng_draw": "摸三张并获取一项技能", "song_end": "发动限定技「送丧」", "copy_dead": "追思 " + _name(sim, int(f.get("dead", actor))), "self_rescue": "劝封 · 加2点体力上限并回复4点"}
			opts.append(_op(sim, f, "sp_leg_invoke", labels[f.step]))
			_open(sim, f, actor, opts, true, "是否发动？")
		"zheng_skill":
			for ability: String in XFER:
				if not sim._has_skill(actor, ability, true):
					var names := {"wusheng": "武圣", DX: "当先", ZM: "制蛮"}
					var row := _op(sim, f, "sp_leg_inherit", names[ability])
					row.ability = ability
					row.id += ":" + ability
					opts.append(row)
			_open(sim, f, actor, opts, false, "征南：获得一项技能")


static func _swap_card(sim, actor: int, peer: int, give: int, take: int) -> void:
	if take not in sim._players[peer].hand:
		return
	sim._native_move_begin()
	var recover: bool = sim._take(actor, give, true)
	sim._take(peer, take, true)
	sim._gain_hand(actor, take, GUO)
	sim._gain_hand(peer, give, GUO)
	sim._native_move_end()
	sim._emit("cards_swapped", {"actor": actor, "target": peer, "skill": GUO, "materials": [sim._public_card(give), sim._public_card(take)]})
	if recover:
		sim._heal(actor, actor, "baiyin")
	var a := int(sim._cards[give].rank)
	var b := int(sim._cards[take].rank)
	if a != b:
		sim._draw(actor if a < b else peer, 1)


static func material_edit(sim, actor: int, f: Dictionary, d: Dictionary) -> Dictionary:
	if f.effect != WY or d.stage != "wy_card":
		return {}
	var peers := _play_peers(sim, actor, WY)
	return MaterialEdit.make(MaterialEdit.cards(d, "sp_leg_wy_id"), 1, 1, peers) if not peers.is_empty() else {}


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == MaterialEdit.COMMIT:
		f.card = int(op.materials[0])
		f.step = "play_peer"
		var joint := op.duplicate()
		joint.action = "sp_leg_peer"
		apply(sim, actor, joint, f)
		return
	var key := String(f.effect)
	var id := int(op.card)
	var peer := int(op.target)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_leg_biao_store":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, key)
			Ledger._park(sim, actor, RECORD, [id], actor, key)
		"sp_leg_peer":
			if f.step == "biao_reward":
				sim._frames.pop_back()
				sim._heal(actor, peer, key)
				sim._draw(peer, 3)
			elif f.step == "death_mark":
				sim._frames.pop_back()
				Ledger.skill(sim, actor, YE)
				var rows: Array = sim._v5_state.get("b67_death_curses", [])
				rows.append({"owner": actor, "peer": peer, "last": -1})
				sim._v5_state.b67_death_curses = rows
			else:
				sim._hero_turn.used[key] = _epoch(sim)
				Ledger.skill(sim, actor, key)
				match key:
					HY:
						sim._frames.pop_back()
						var links := _hong_links(sim, actor)
						links.append(peer)
						sim._players[actor].b67_hong_targets = links
						sim._emit("marks_changed", {"actor": peer, "source": actor, "skill": HY})
					WY:
						sim._frames.pop_back()
						id = int(f.card)
						var red := C.is_red(Wu.suit(sim, actor, id))
						var elemental: bool = not String(sim._cards[id].get("nature", "")).is_empty()
						Ledger.give(sim, actor, peer, id, WY)
						sim._heal(actor, actor, WY)
						if red:
							sim._heal(actor, peer, WY)
						sim._draw(peer, 2 if elemental else 1)
					GUO:
						var hand: Array = sim._players[peer].hand
						f.card = int(hand[sim._rng.pick(hand.size())])
						f.target = peer
						f.step = "guo_trade"
						sim._emit("hand_revealed", {"actor": peer, "source": actor, "skill": GUO, "shown": sim._public_card(int(f.card))})
		"sp_leg_wy_id":
			f.card = id
			f.step = "play_peer"
		"sp_leg_trade":
			sim._frames.pop_back()
			_swap_card(sim, actor, int(f.target), id, int(f.card))
		"sp_leg_mercy":
			sim._frames.pop_back()
			sim._frames.pop_back()
			Ledger.skill(sim, actor, ZM)
			sim._emit("damage_prevented", {"actor": actor, "target": peer, "skill": ZM, "amount": f.damage.get("amount", 1)})
			if op.has("zone_op"):
				sim._snatch_card(actor, peer, op.zone_op, ZM)
		"sp_leg_inherit":
			sim._frames.pop_back()
			Turn.add_skill(sim, actor, String(op.ability), ZN)
		"sp_leg_invoke":
			Ledger.skill(sim, actor, key)
			match String(f.step):
				"zheng_draw":
					f.step = "zheng_skill"
					sim._draw(actor, 3)
				"song_end":
					sim._frames.pop_back()
					sim._players[actor].b67_song_spent = true
					if sim._can_recover(actor):
						sim._heal(actor, actor, SONG)
					else:
						_grant_max(sim, actor, 1, SONG)
					Turn.add_skill(sim, actor, ZHAN, SONG)
				"self_rescue", "copy_dead":
					sim._frames.pop_back()
					sim._players[actor].b67_quanfeng_spent = true
					if f.step == "self_rescue":
						_grant_max(sim, actor, 2, QF)
						sim._heal(actor, actor, QF, 4)
					else:
						sim._players[actor].b67_qf_replaced = true
						sim._emit("skill_lost", {"actor": actor, "skill": HY, "reason": QF})
						var info: Dictionary = sim._hero_profile(sim._players[int(f.dead)].hero)
						for ability: String in info.skills:
							if ability not in Hero.LORD and not sim._has_skill(actor, ability, true):
								Turn.add_skill(sim, actor, ability, QF)
						_grant_max(sim, actor, 1, QF)
						sim._heal(actor, actor, QF)
