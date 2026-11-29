extends RefCounted
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const SkillZone := preload("res://content/pc_skill_zone.gd")
## PC 4.6.1.0 860: configuration 1475–1479. In particular 1475 has NO per-turn/round loss cap.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const AE := preload("res://rules/pc_advanced_equipment_rules.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Loss := preload("res://rules/pc_card_variant_rules.gd")
const Recon := preload("res://rules/pc_native_sp_recon_rules.gd")
const CAI := "sp_caiqiu"
const XI := "sp_xishang"
const GUI := "sp_weizhuang_guidian"
const DONG := "sp_weizhuang_dongjiao"
const XIU := "sp_weizhuang_xiuge"
const STYLES := [GUI, DONG, XIU]
const TITLES := ["桂殿", "东郊", "绣阁"]
const DRESSES := ["桂殿·霓裳", "东郊·纱裙", "绣阁·轻衫"]
const STATS := ["摸牌阶段摸牌数", "出杀次数", "手牌上限", "体力值"]
const SHAPES := {"weapon": "sha", "armor": "shan", "defensive_mount": "tao", "offensive_mount": "jiu"}
const FRAME := "b88_cuifu"
const ASK := "pc_native_cuifu_choice"
const TAKE_PREFIX := "pc_dongjiao_take:"
const TAKE := "pc_dongjiao_take"


static func _row(actor: int, key: String, stage: String, extra := {}) -> Dictionary:
	var row := {"source": actor, "effect": key, "step": stage, "target": -1}
	row.merge(extra, true)
	return row


static func _queue(sim, row: Dictionary) -> void:
	var q: Array = sim._v5_state.get("b88_queue", [])
	q.append(row)
	sim._v5_state.b88_queue = q


static func flush(sim) -> bool:
	var q: Array = sim._v5_state.get("b88_queue", [])
	while not q.is_empty():
		var row: Dictionary = q.pop_front()
		if sim._present(int(row.source)):
			sim._new_frame(FRAME, row)
			return true
	return false


static func setup(sim) -> bool:
	for p: Dictionary in sim._players:
		var seat := int(p.id)
		if sim._present(seat) and sim._has_skill(seat, XI) and not p.has("b88_style"):
			sim._new_frame(FRAME, _row(seat, XI, "dress"))
			return true
	return false


static func _turn_token(sim, actor: int, key: String) -> bool:
	return int(sim._players[actor].get("b88_" + key, -1)) != sim._turn


static func _spend(sim, actor: int, key: String) -> void:
	sim._players[actor]["b88_" + key] = sim._turn


static func _shown(sim, seat: int) -> Array:
	return sim._players[seat].get("b88_shown", [])


static func receive(sim, seat: int, cards: Array) -> void:
	if cards.is_empty() or not sim._has_skill(seat, XI):
		return
	var p: Dictionary = sim._players[seat]
	var shown := _shown(sim, seat)
	var faces: Array = []
	for id: int in cards:
		if id in p.hand and id not in shown:
			shown.append(id)
			faces.append(sim._public_card(id))
	if faces.is_empty():
		return
	p.b88_shown = shown
	sim._form_cue(seat,1476,4)
	sim._emit("reveal_hand_cards", {"actor": seat, "skill": XI, "shown_cards": faces, "amount": faces.size()})
	for owner: int in Ledger.seats(sim, seat):
		if not sim._has_skill(owner, GUI):
			continue
		var q: Dictionary = sim._players[owner]
		var cap: int = sim._seat_count + 1
		var count := int(q.get("b88_reveals", 0)) + faces.size()
		var used := int(q.get("b88_plus_used", 0))
		while count >= cap and used < cap:
			count -= cap
			used += 1
			_queue(sim, _row(owner, GUI, "raise"))
		q.b88_plus_used = used
		q.b88_reveals = count % cap


static func leave(sim, seat: int, id: int) -> void:
	if sim._players[seat].has("b88_shown"):
		sim._players[seat].b88_shown.erase(id)


static func _diversity(sim, seat: int, suits: bool) -> int:
	var seen := {}
	for id: int in _shown(sim, seat):
		if suits:
			seen[Wu.suit(sim, seat, id)] = true
		else:
			seen[Recon.category(String(sim._cards[id].type))] = true
	return seen.size()


static func _conceal_when_picking(sim, owner: int, viewer: int) -> bool:
	if owner == viewer or sim._choice.is_empty() or int(sim._choice.get("actor", -1)) != viewer:
		return false
	# These anonymous selection controls must never pair a face with an opponent's clickable card.
	return sim._choice.options.any(func(op: Dictionary) -> bool:
		return op.get("action", "") == "hidden" or op.get("zone_action", "") == "hidden" or op.get("zone_op", {}).get("action") == "hidden")


static func project(sim, actor: int, viewer: int, state: Dictionary) -> void:
	var p: Dictionary = sim._players[actor]
	if p.has("b88_style"):
		state.xishang_form = DRESSES[int(p.b88_style)]
		state.xishang_scene = int(p.b88_style) + 1
	if p.has("b88_stats"):
		state.weizhuang_modifiers = p.b88_stats.duplicate()
	if _shown(sim, actor).is_empty():
		return
	state.faceup_count = _shown(sim, actor).size()
	if not _conceal_when_picking(sim, actor, viewer):
		state.faceup_hand = _shown(sim, actor).map(func(id: int) -> Dictionary: return sim._public_card(id))


static func round_open(sim) -> bool:
	for owner: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[owner]
		if not sim._has_skill(owner, CAI) or int(p.get("b88_cai_round", -1)) == sim._round:
			continue
		p.b88_cai_round = sim._round
		p.b88_names = []
		sim._new_frame(FRAME, _row(owner, CAI, "peek"))
		return true
	return false


static func _suit_gain(sim, seat: int, suit: String) -> void:
	if not sim._present(seat):
		return
	var pool: Array = []
	for pile: Array in [sim._deck, sim._discard]:
		for id: int in pile:
			if String(sim._cards[id].suit) == suit:
				pool.append(id)
	if not pool.is_empty():
		var id: int = pool[sim._rng.pick(pool.size())]
		sim._deck.erase(id)
		sim._discard.erase(id)
		sim._gain_hand(seat, id, XIU)
		sim._emit("gain", {"actor": seat, "amount": 1, "skill": XIU})


static func _penalties(sim, user: int, effect: String) -> void:
	for peer: int in Ledger.seats(sim, user, false):
		var p: Dictionary = sim._players[peer]
		if int(p.get("b88_cai_round", -1)) == sim._round and effect in p.get("b88_names", []) and sim._has_skill(peer, CAI):
			_queue(sim, _row(peer, CAI, "loss"))


static func _hand_or_equip(sim, owner: int, peer: int) -> Array:
	var zones: Array = sim._zone_choices(peer, false, owner)
	return zones.filter(func(op: Dictionary) -> bool: return owner != peer or op.action != "hidden")


static func before_trick(sim, f: Dictionary) -> bool:
	if f.get("b88_trick_seen", false) or f.get("delay_resolution", false) or int(f.get("source", -1)) < 0:
		return false
	var seat := int(f.source)
	if not sim._has_skill(seat, DONG) or not _turn_token(sim, seat, "east_trick") or _diversity(sim, seat, false) < 2 or Recon.category(String(f.effect)) != 1:
		return false
	f.b88_trick_seen = true
	var peers: Array = []
	for peer: int in f.get("b73_final_targets", f.get("targets", [int(f.target)])):
		if peer >= 0 and peer not in peers and sim._present(peer) and not _hand_or_equip(sim, seat, peer).is_empty():
			peers.append(peer)
	if peers.is_empty():
		return false
	sim._new_frame(FRAME, _row(seat, DONG, "trick_peer", {"peers": peers}))
	return true


static func finish(sim, f: Dictionary) -> void:
	if f.get("b88_finish", false) or f.get("delay_resolution", false) or int(f.source) < 0:
		return
	f.b88_finish = true
	var seat := int(f.source)
	_penalties(sim, seat, String(f.effect))
	if f.has("b88_suit"):
		_queue(sim, _row(seat, XIU, "reward_suit", {"suit": f.b88_suit}))
	if not sim._present(seat) or not sim._has_skill(seat, DONG) or not _turn_token(sim, seat, "east_equip") or _diversity(sim, seat, false) < 3 or Recon.category(String(f.effect)) != 2:
		return
	if Ledger.seats(sim, seat).any(func(peer: int) -> bool: return not _shown(sim, peer).is_empty()):
		_queue(sim, _row(seat, DONG, "equip_draw"))


static func end_phase(sim, active: int) -> bool:
	if _shown(sim, active).is_empty():
		return false
	for seat: int in Ledger.seats(sim, active):
		var p: Dictionary = sim._players[seat]
		var epoch := int(sim._v5_state.get("b9_phase", 0))
		if sim._has_skill(seat, GUI) and int(p.get("b88_end", -1)) != epoch:
			p.b88_end = epoch
			sim._new_frame(FRAME, _row(seat, GUI, "lower"))
			return true
	return false


static func stat(sim, seat: int, i: int) -> int:
	return int(sim._players[seat].get("b88_stats", [0, 0, 0])[i]) if sim._has_skill(seat, GUI) else 0


static func basic_bonus(sim, actor: int) -> int:
	if actor < 0 or not sim._has_skill(actor, DONG) or not _turn_token(sim, actor, "east_basic") or _diversity(sim, actor, false) < 1:
		return 0
	_spend(sim, actor, "east_basic")
	if sim._native_form_rules():sim._emit("skill",{"actor":actor,"skill":DONG,"native_sound_time":3})
	else:Ledger.skill(sim, actor, DONG)
	return 1


static func observe(sim, kind: String, e: Dictionary) -> void:
	if kind != "respond" or e.get("card") not in ["shan", "tao", "jiu", "wuxie"]:
		return
	var seat := int(e.get("actor", -1))
	if seat < 0:
		return
	_penalties(sim, seat, String(e.card))
	if e.card == "tao" and not sim._frames.is_empty() and sim._frames.back().kind == "rescue":
		sim._frames.back().b88_peach = basic_bonus(sim, seat)
	elif e.card == "shan":
		# PC uses with a Shan currently carry no numerical HP/damage effect.
		basic_bonus(sim, seat)


static func shape(sim, actor: int, id: int) -> String:
	if not sim._has_skill(actor, XIU) or id not in Ledger.he(sim, actor):
		return ""
	var k := String(C.definition(String(sim._cards[id].type)).get("kind", ""))
	var eff := String(SHAPES.get(k, ""))
	if eff.is_empty() or not _turn_token(sim, actor, "xiu_" + eff):
		return ""
	var show := _diversity(sim, actor, true) == 4
	if show and id not in sim._players[actor].hand:
		return ""
	if not show and (not sim._native_sp_discard_allowed(actor, id) or not AE.payable(sim, actor, id)):
		return ""
	return eff


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if not sim._has_skill(actor, XIU):
		return
	for id: int in Ledger.he(sim, actor):
		var eff := shape(sim, actor, id)
		if eff in ["sha", "tao", "jiu"] and sim._native_material_allowed(actor, id):
			var uses: Array = sim._play_options(actor, -1, "", id, false, eff, XIU)
			for op: Dictionary in uses:
				op.skill = XIU
				op.id += ":xiu"
				op.nature = ""
				if sim._native_play_allowed(actor, op):
					opts.append(op)
					# BiDie_GuiGe:324,351,215 checks the common SHA
					# spell bank, evaluates and transmits the selected subtype.
					if eff == "sha" and sim._native_xiuge_form_rules() and sim._pc_elemental_sha:
						for nature: String in ["fire", "thunder"]:
							var form := op.duplicate()
							form.id += ":" + nature
							form.nature = nature
							if sim._native_play_allowed(actor, form):
								opts.append(form)


static func is_xiuge_reply(decision: Dictionary) -> bool:
	return decision.get("kind") in ["dodge", "rescue"] and decision.get("options", []).any(
		func(op: Dictionary) -> bool: return op.action == "respond" and op.skill == XIU)


static func responses(sim, actor: int, effect: String, opts: Array[Dictionary], using_card: bool) -> void:
	if not using_card or not sim._has_skill(actor, XIU) or effect not in ["sha", "shan", "tao", "jiu"]:
		return
	for id: int in Ledger.he(sim, actor):
		if shape(sim, actor, id) == effect and sim._native_material_allowed(actor, id, true):
			opts.append(sim._opt("respond", id, -1, effect, XIU))


static func _pay(sim, actor: int, id: int, eff: String) -> String:
	var suit := String(Wu.suit(sim, actor, id))
	_spend(sim, actor, "xiu_" + eff)
	var reveal:=_diversity(sim, actor, true)==4
	if sim._native_form_rules():
		# Original four conversion banks are Sha, Shan, Tao, Jiu; showing in
		# place of a discard has its own fifth bank, irrespective of the card.
		var moment:=5 if reveal else int({"sha":1,"shan":2,"tao":3,"jiu":4}[eff])
		sim._emit("skill",{"actor":actor,"skill":XIU,"native_sound_time":moment})
	else:Ledger.skill(sim, actor, XIU)
	if reveal:
		sim._emit("show_card", {"actor": actor, "skill": XIU, "shown": sim._public_card(id)})
	else:
		sim._discard_held(actor, id, XIU)
	return suit


static func use(sim, actor: int, target: int, id: int, eff: String, targets: Array, rescue: bool, nature := "") -> void:
	var suit := _pay(sim, actor, id, eff)
	if eff == "sha":
		Gear.begin_sha(sim, actor, target, [], "", false, targets, false, 0, nature, -1, {"b88_suit": suit, "b88_xiu": true})
	else:
		var f := {"source": actor, "target": target, "effect": eff, "material": -1, "materials": [], "b88_suit": suit, "b7_no_count": true, "hero_played_skill": XIU, "wine_rescue": rescue}
		sim._new_frame("card", f)
		sim._emit("use", {"actor": actor, "target": target, "card": eff, "skill_form": XIU, "virtual": true})


static func respond(sim, actor: int, target: int, id: int, eff: String) -> void:
	var suit := _pay(sim, actor, id, eff)
	sim._emit("respond", {"actor": actor, "target": target, "card": eff, "skill_form": XIU, "virtual": true})
	_queue(sim, _row(actor, XIU, "reward_suit", {"suit": suit}))


static func step(sim, f: Dictionary) -> void:
	var seat := int(f.source)
	var p: Dictionary = sim._players[seat]
	if not sim._present(seat):
		for i in range(f.get("hero_private", []).size() - 1, -1, -1):
			sim._deck.push_front(int(f.hero_private[i]))
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	var optional := false
	match String(f.step):
		"dress":
			for i in STYLES.size():
				var op: Dictionary = sim._opt("cx_dress", -1, -1, STYLES[i], XI)
				op.label = DRESSES[i]
				opts.append(op)
		"peek":
			var tmp: Array = []
			for i in sim._seat_count:
				var id: int = sim._pop_draw()
				if id < 0:
					break
				tmp.append(id)
			f.hero_private = tmp
			f.picked = []
			f.step = "pick"
			if not tmp.is_empty():sim._form_cue(seat,1475,1)
			return
		"pick":
			for id: int in f.hero_private:
				if id not in f.picked:
					var op := Ledger.op(sim, f, "cx_keep", id)
					var face: Dictionary = sim._public_card(id)
					op.shown = face
					op.label = "%s · %s%s" % [C.definition(String(face.type)).get("name", face.type), face.suit, face.rank]
					opts.append(op)
			opts.append(Ledger.op(sim, f, "cx_done"))
		"loss":
			sim._frames.pop_back()
			sim._form_cue(seat,1475,2)
			Loss.lose_hp(sim, seat, 1, CAI)
			return
		"lower", "raise":
			optional = f.step == "lower"
			for i in STATS.size():
				var op: Dictionary = sim._opt("cx_stat", -1, -1, str(i), GUI)
				op.label = STATS[i] + ("－1" if optional else "＋1")
				opts.append(op)
		"trick_peer":
			optional = true
			for peer: int in f.peers:
				if sim._present(peer) and not _hand_or_equip(sim, seat, peer).is_empty():
					var op := Ledger.op(sim, f, "cx_take_from", -1, peer)
					op.label = "获得%s的一张牌" % sim._hero_profile(sim._players[peer].hero).name
					opts.append(op)
		"trick_zone":
			for zone: Dictionary in _hand_or_equip(sim, seat, int(f.target)):
				var op := Ledger.op(sim, f, "cx_take_zone", int(zone.card), int(f.target))
				op.id += ":" + String(zone.action)
				op.zone_action = zone.action
				op.zone_op = zone
				op.label = "随机手牌" if zone.action == "hidden" else String(C.definition(zone.effective).get("name", zone.effective))
				opts.append(op)
		"equip_draw":
			optional = true
			for peer: int in Ledger.seats(sim, seat):
				if not _shown(sim, peer).is_empty():
					var op := Ledger.op(sim, f, "cx_gift_draw", -1, peer)
					op.label = "%s摸两张牌" % sim._hero_profile(sim._players[peer].hero).name
					opts.append(op)
		"reward_suit":
			sim._frames.pop_back()
			_suit_gain(sim, seat, String(f.suit))
			return
		_:
			sim._frames.pop_back()
			return
	if opts.is_empty():
		sim._frames.pop_back()
		return
	Ledger.ask(sim, f, seat, opts, optional, ASK)
	if f.step == "pick":
		sim._choice.picked = f.picked.duplicate()
	sim._choice.hint = {"dress": "袭裳 · 选择本局形象", "pick": "裁裘 · 选择要获得的牌；其余原序留在牌顶", "lower": "桂殿 · 降低一项数值，发动裁裘", "raise": "桂殿 · 提高一项数值", "trick_peer": "东郊 · 选择锦囊的目标", "trick_zone": "东郊 · 获得一张牌", "equip_draw": "东郊 · 选择摸牌角色"}.get(f.step, "")


static func is_caiqiu_pick(d: Dictionary) -> bool:
	return d.get("kind") == ASK and d.get("stage") == "pick"


static func is_guidian_stat(d: Dictionary) -> bool:
	return d.get("kind") == ASK and d.get("effect") == GUI and d.get("stage") in ["lower", "raise"]


static func dongjiao_id(target: int, card: int) -> String:
	return TAKE_PREFIX + "%d:%d" % [target, card]


static func _is_dongjiao_offer(f: Dictionary, d: Dictionary) -> bool:
	return f.get("kind") == FRAME and f.get("effect") == DONG and d.get("kind") == ASK \
		and d.get("effect") == DONG and int(f.source) == int(d.actor) and f.step == d.get("stage")


static func project_dongjiao(sim, f: Dictionary, d: Dictionary, players: Array) -> void:
	if not _is_dongjiao_offer(f, d): return
	if f.step == "equip_draw":
		d.pc_portrait_action = "cx_gift_draw"
		d.pc_reply_clock = true
		d.hint = "你可以发动褽装，令1名有明置牌的角色摸2张牌"
		return
	if f.step != "trick_peer": return
	var targets := {}
	for op: Dictionary in d.options:
		if op.action != "cx_take_from": continue
		var peer := int(op.target)
		var visible: Dictionary = players[peer]
		var zone := {"spell": 1478, "target": peer, "flags": SkillZone.HAND | SkillZone.EQUIP,
			"hand": [], "equip": {}, "judge": [], "pass": "", "clock": true}
		for offer: Dictionary in _hand_or_equip(sim, int(f.source), peer):
			if offer.action == "hidden":
				for i in int(visible.hand_count):
					zone.hand.append({"back": i, "id": dongjiao_id(peer, -1)})
			elif offer.action.begins_with("remove_"):
				var slot := String(offer.action).trim_prefix("remove_")
				var face: Dictionary = visible.get(slot, {})
				if not face.is_empty() and int(face.id) == int(offer.card):
					zone.equip[slot] = {"face": face, "id": dongjiao_id(peer, int(face.id))}
		if not zone.hand.is_empty() or not zone.equip.is_empty():
			targets[peer] = zone
	if targets.is_empty(): return
	d.pc_dongjiao_zones = targets
	d.pc_reply_clock = true
	d.pc_portrait_action = "cx_take_from"
	d.hint = "你可以发动褽装，获得1名目标角色的1张牌"


static func checked_dongjiao(sim, f: Dictionary, d: Dictionary, id: String) -> Dictionary:
	if not _is_dongjiao_offer(f, d) or f.step != "trick_peer" or id.length() > 48: return {}
	var parts := id.trim_prefix(TAKE_PREFIX).split(":")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int(): return {}
	var peer := int(parts[0])
	var card := int(parts[1])
	if card < -1 or dongjiao_id(peer, card) != id or not f.peers.has(peer) or not sim._present(peer):
		return {}
	if not d.options.any(func(op: Dictionary) -> bool: return op.action == "cx_take_from" and int(op.target) == peer):
		return {}
	for zone: Dictionary in _hand_or_equip(sim, int(f.source), peer):
		if (card < 0 and zone.action == "hidden") or (card >= 0 and zone.action.begins_with("remove_") and int(zone.card) == card):
			return {"id": id, "action": TAKE, "card": card, "target": peer, "zone_op": zone}
	return {}


static func caiqiu_material_edit(f: Dictionary, d: Dictionary) -> Dictionary:
	if f.get("kind") != FRAME or f.get("effect") not in [CAI, GUI] or not is_caiqiu_pick(d) or not f.picked.is_empty():
		return {}
	var legal := MaterialEdit.cards(d, "cx_keep")
	return MaterialEdit.make(legal, 1, legal.size())


static func apply(sim, seat: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == MaterialEdit.COMMIT:
		# The visual draft selected no cards in the kernel. Keep the older replay
		# commands and route this one atomic choice through the same settlement.
		f.picked = op.materials
		apply(sim, seat, {"action": "cx_done"}, f)
		return
	var p: Dictionary = sim._players[seat]
	match String(op.action):
		"cx_dress":
			var style := STYLES.find(String(op.effective))
			p.b88_style = style
			var gained: Array = p.get("hero_gained", [])
			if STYLES[style] not in gained:
				gained.append(STYLES[style])
			p.hero_gained = gained
			sim._frames.pop_back()
			sim._form_cue(seat,1476,style+1)
			sim._emit("gain_skill", {"actor": seat, "skill": STYLES[style], "native_id": 1477 + style})
		"cx_keep":
			f.picked.append(int(op.card))
		"cx_done":
			var hand: Array = f.picked.duplicate()
			for i in range(f.hero_private.size() - 1, -1, -1):
				if f.hero_private[i] not in hand:
					sim._deck.push_front(int(f.hero_private[i]))
			f.hero_private.clear()
			sim._frames.pop_back()
			var names: Array = p.get("b88_names", [])
			for id: int in hand:
				var name := String(sim._cards[id].type)
				if name not in names:
					names.append(name)
			p.b88_names = names
			if not hand.is_empty():
				sim._gain_hand_many(seat, hand, CAI)
				sim._emit("gain", {"actor": seat, "amount": hand.size(), "skill": CAI})
		"cx_stat":
			var sign := -1 if f.step == "lower" else 1
			sim._form_cue(seat,1477,1 if sign<0 else 2)
			if sign < 0:
				f.step = "peek"
			else:
				sim._frames.pop_back()
			var stat_index := int(op.effective)
			if stat_index == 3:
				if sign < 0:
					Loss.lose_hp(sim, seat, 1, GUI)
				else:
					sim._heal(seat, seat, GUI)
			else:
				var adjustments: Array = p.get("b88_stats", [0, 0, 0])
				adjustments[stat_index] = int(adjustments[stat_index]) + sign
				p.b88_stats = adjustments
		"cx_take_from":
			_spend(sim, seat, "east_trick")
			f.target = int(op.target)
			f.step = "trick_zone"
		"cx_take_zone":
			sim._frames.pop_back()
			sim._form_cue(seat,1478,2)
			sim._snatch_card(seat, int(f.target), op.zone_op, DONG)
		TAKE:
			# The native window keeps its target local. This is exactly the
			# old target-commit plus zone-commit settlement, in one command.
			_spend(sim, seat, "east_trick")
			f.target = int(op.target)
			apply(sim, seat, {"action": "cx_take_zone", "zone_op": op.zone_op}, f)
		"cx_gift_draw":
			_spend(sim, seat, "east_equip")
			sim._frames.pop_back()
			sim._form_cue(seat,1478,1)
			sim._draw(int(op.target), 2)
		_:
			sim._frames.pop_back()
