extends RefCounted
## Native PC 4.6.1.0: QingDao 1417 / XiuGeng 1418 / ChenShe 1419.
## The two XiuGeng comparisons use the same pre-draw count.

const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Attack := preload("res://rules/pc_native_shi_zhangyan_rules.gd")
const FRAME := "pc_native_shi_guoyuan"
const ASK := "pc_native_shi_guoyuan_choice"
const QING := "shi_qingdao"
const XIU := "shi_xiugeng"
const CHEN := "shi_chenshe"
const QING_COMMIT := "pc_qingdao"
const QING_PREFIX := QING_COMMIT + ":"
const SkillZone := preload("res://content/pc_skill_zone.gd")
const Equipment := preload("res://rules/pc_advanced_equipment_rules.gd")


static func _start(sim, actor: int, key: String, stage: String, extra := {}) -> void:
	var f := {"source": actor, "effect": key, "step": stage}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func lost(sim, actor: int, skill: String) -> bool:
	return skill == CHEN and sim._players[actor].get("b6_chenshe_lost", false)


static func hand_limit(sim, actor: int, base: int) -> int:
	return base + int(sim._players[actor].get("b6_xiu_limit", 0))


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, XIU) or sim._hero_turn.asked.has(XIU):
		return false
	sim._hero_turn.asked[XIU] = true
	sim._players[actor].b6_xiu_records = {}
	_start(sim, actor, XIU, "xiu_choose", {"selected": []})
	return true


static func draw_begin(sim, actor: int) -> void:
	if sim._hero_turn.asked.has("b6_xiu_draw"):
		return
	sim._hero_turn.asked.b6_xiu_draw = true
	var original: int = sim._players[actor].hand.size()
	for owner: int in Ledger.seats(sim, actor):
		var records: Dictionary = sim._players[owner].get("b6_xiu_records", {})
		if not records.has(actor) or not sim._has_skill(owner, XIU):
			continue
		var recorded := int(records[actor])
		records.erase(actor)
		Ledger.skill(sim, owner, XIU)
		if original >= recorded:
			var p: Dictionary = sim._players[actor]
			p.b6_xiu_limit = int(p.get("b6_xiu_limit", 0)) + 1
			sim._emit("hand_limit_bonus", {"actor": owner, "target": actor, "skill": XIU, "amount": 1})
		if original <= recorded:
			sim._draw(actor, 2)


static func dealt(sim, hit: Dictionary) -> void:
	var victim := int(hit.target)
	if not sim._has_skill(victim, QING):
		return
	var cause := int(hit.parent)
	for n in range(sim._frames.size() - 2, -1, -1):
		var f: Dictionary = sim._frames[n]
		if int(f.id) != cause:
			continue
		if f.kind == "damage" and hit.has("chain_from") and f.effect == hit.effect:
			cause = int(f.parent)
			continue
		if f.kind == "card" and f.effect in Attack.DAMAGE:
			if not f.has("b6_qing_hurt"):
				f.b6_qing_hurt = []
			if not f.b6_qing_hurt.has(victim):
				f.b6_qing_hurt.append(victim)
		break


static func after_card(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	if source < 0 or f.effect not in Attack.DAMAGE or f.get("delay_resolution", false):
		return false
	var targets: Array = f.get("sha_targets", f.get("targets", [int(f.target)]))
	var queue: Array[int] = []
	for peer: int in targets:
		if peer >= 0 and source != peer and not queue.has(peer) and sim._present(peer) and sim._has_skill(peer, QING):
			queue.append(peer)
	if queue.is_empty():
		return false
	# Keep the completed frame as immutable data for any later
	# single-target XiaoGe, not as a second owner of its cards.
	_start(sim, source, QING, "qing_next", {"card_frame": f, "queue": queue})
	return true


static func _pool(sim, name: String) -> Array[int]:
	var result: Array[int] = []
	for zone: Array in [sim._deck, sim._discard]:
		for id: int in zone:
			if sim._cards[id].type == name:
				result.append(id)
	return result


static func _take_print(sim, actor: int, name: String) -> void:
	var pool := _pool(sim, name)
	if pool.is_empty():
		return
	var id := int(pool[sim._rng.pick(pool.size())])
	if sim._deck.has(id):
		sim._deck.erase(id)
	else:
		sim._discard.erase(id)
	sim._gain_hand(actor, id)
	sim._emit("skill_gain", {"actor": actor, "skill": QING, "amount": 1, "card": name})


static func _use_options(sim, actor: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id: int in sim._players[actor].hand:
		opts.append_array(sim._play_options(actor, -1, "", id, true))
	return opts


static func _discard_peers(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor).filter(func(seat: int) -> bool: return not sim._zone_choices(seat, true, actor).is_empty())


static func rescue(sim, f: Dictionary, owner: int) -> bool:
	if not sim._has_skill(owner, CHEN) or Ledger.he(sim, owner).is_empty():
		return false
	var victim := int(f.target)
	var source := int(f.source)
	var roles: Array[int] = [owner, victim]
	if source >= 0 and sim._present(source):
		roles.append(source)
	_start(sim, owner, CHEN, "chen_offer", {"roles": roles, "target": victim, "cursor": 0, "suits": []})
	return true


static func _chen_options(sim, f: Dictionary, owner: int, peer: int) -> Array[Dictionary]:
	if peer == owner:
		var own: Array[Dictionary] = []
		for id: int in Ledger.he(sim, peer):
			own.append(Ledger.op(sim, f, "discard", id, peer))
		return own
	return _zone_options(sim, peer, owner, CHEN, false)


static func _zone_options(sim, peer: int, owner: int, skill: String, include_judge: bool) -> Array[Dictionary]:
	var opts: Array[Dictionary] = sim._zone_choices(peer, include_judge, owner)
	for op: Dictionary in opts:
		op.skill = skill
		op.id += ":" + skill
	return opts


## QingDao:268–296: selecting a branch/portrait opens a view, not a
## second skill response. Never put opponent hand IDs into this offer.
static func _qing_live(sim, f: Dictionary, d: Dictionary, actor: int) -> bool:
	return f.get("kind") == FRAME and f.get("step") == "qing_choice" and bool(f.get("hurt", false)) \
		and int(f.get("owner", -1)) == actor and d.get("kind") == ASK and d.get("stage") == "qing_choice" \
		and int(d.get("actor", -1)) == actor and d.get("effect") == QING and sim._present(actor) \
		and sim._has_skill(actor, QING) and d.options.any(func(o: Dictionary) -> bool: return o.action == "strip")


static func _qing_wire(peer: int, token: String) -> String:
	return QING_PREFIX + str(peer) + ":" + token


static func _qing_self_payable(sim, actor: int, id: int) -> bool:
	return id >= 0 and sim._native_sp_discard_allowed(actor, id) and Equipment.payable(sim, actor, id)


static func _qing_offers(sim, actor: int, peer: int) -> Array[Dictionary]:
	var result := _zone_options(sim, peer, actor, QING, true)
	if peer == actor:
		result = result.filter(func(o: Dictionary) -> bool:
			return o.action == "remove_judgment" or (o.action != "hidden" and _qing_self_payable(sim, actor, int(o.card))))
		for card: int in sim._players[actor].hand:
			if _qing_self_payable(sim, actor, card):
				result.push_back({"action": "discard_hand", "card": card, "target": actor})
	for op: Dictionary in result:
		op.id = _qing_wire(peer, "h" if op.action == "hidden" else "c%d" % int(op.card))
	return result


static func project_qing(sim, f: Dictionary, d: Dictionary, public_players: Array) -> void:
	var actor := int(d.actor)
	if not _qing_live(sim, f, d, actor):
		return
	var rows: Array[Dictionary] = []
	for peer: int in _discard_peers(sim, actor):
		var choices := _qing_offers(sim, actor, peer)
		if peer == actor:
			var own_cards: Array[Dictionary] = []
			for o: Dictionary in choices:
				var zone := "hand" if o.action == "discard_hand" else ("judge" if o.action == "remove_judgment" else "equip")
				own_cards.append({"card": o.card, "id": o.id, "zone": zone})
			if not own_cards.is_empty():
				rows.append({"seat": peer, "own": own_cards})
		else:
			var request := {"kind": ASK, "stage": "qing_choice", "effect": QING, "actor": actor, "target": peer, "options": choices}
			var zone := SkillZone.project(request, public_players, {}, [1417, ASK, "qing_choice", "", 7])
			if not zone.is_empty():
				zone.clock = true
				zone.tip = "请弃置一张牌"
				zone.title_asset = "original_pc/skill_zone_titles/game_skill_tittle_1417.png"
				zone.equip_order = [0, 1, 3, 2, 4]
				rows.append({"seat": peer, "zone": zone})
	if rows.is_empty():
		return
	for o: Dictionary in d.options:
		if o.action == "strip":
			d.pc_qingdao = {"strip": o.id, "title": "清蹈", "target_hint": "请选择一名角色", "targets": rows}
			d.pc_reply_clock = true
			return


static func input_qing(sim, f: Dictionary, d: Dictionary, actor: int, wire: String) -> Dictionary:
	if wire.length() > 40 or not wire.begins_with(QING_PREFIX) or not _qing_live(sim, f, d, actor):
		return {}
	var parts := wire.trim_prefix(QING_PREFIX).split(":")
	if parts.size() != 2 or not parts[0].is_valid_int():
		return {}
	var peer := int(parts[0])
	if peer not in _discard_peers(sim, actor):
		return {}
	for op: Dictionary in _qing_offers(sim, actor, peer):
		if op.id == wire:
			return {"id": wire, "action": QING_COMMIT, "target": peer, "card": op.card, "selection": op}
	return {}


static func _close_chen(sim, f: Dictionary, actor: int) -> void:
	sim._frames.pop_back()
	if f.suits.size() != f.roles.size() or f.suits.is_empty() or not f.suits.all(func(suit: String) -> bool: return suit == f.suits[0]):
		return
	var victim := int(f.target)
	var p: Dictionary = sim._players[victim]
	sim._heal(actor, victim, CHEN, int(p.max_hp) - int(p.hp))
	sim._players[actor].b6_chenshe_lost = true
	sim._emit("skill_lost", {"actor": actor, "skills": [CHEN], "reason": CHEN})


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	var optional := true
	match String(f.step):
		"xiu_choose":
			for peer: int in Ledger.seats(sim, actor):
				if not f.selected.has(peer):
					opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
			if not f.selected.is_empty():
				opts.append(Ledger.op(sim, f, "commit"))
		"qing_next":
			while not f.queue.is_empty():
				var peer := int(f.queue.pop_front())
				if not sim._present(peer) or not sim._has_skill(peer, QING):
					continue
				f.owner = peer
				f.hurt = f.card_frame.get("b6_qing_hurt", []).has(peer)
				f.step = "qing_choice"
				return
			sim._frames.pop_back()
			sim._native_route_after_sha(f.card_frame)
			return
		"qing_choice":
			actor = int(f.owner)
			if not _pool(sim, "shan" if f.hurt else "sha").is_empty():
				opts.append(Ledger.op(sim, f, "obtain"))
			if f.hurt:
				var peers := _discard_peers(sim, actor)
				if sim._native_086_skill_cast_rules():
					peers = peers.filter(func(peer: int) -> bool: return not _qing_offers(sim, actor, peer).is_empty())
				if not peers.is_empty():
					opts.append(Ledger.op(sim, f, "strip"))
			else:
				f.grant = _use_options(sim, actor)
				if not f.grant.is_empty():
					opts.append(Ledger.op(sim, f, "use_hand"))
		"qing_peers":
			actor = int(f.owner)
			for peer: int in _discard_peers(sim, actor):
				opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
		"qing_strip":
			actor = int(f.owner)
			opts = _zone_options(sim, int(f.target), actor, QING, true)
		"qing_use":
			actor = int(f.owner)
			opts.assign(f.grant)
		"chen_offer":
			opts.append(Ledger.op(sim, f, "invoke"))
		"chen_pay":
			optional = false
			while int(f.cursor) < f.roles.size():
				var peer := int(f.roles[f.cursor])
				opts = _chen_options(sim, f, actor, peer)
				if not opts.is_empty():
					break
				f.cursor += 1
			if opts.is_empty():
				_close_chen(sim, f, actor)
				return
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if sim._choice.has("stage") and f.step == "xiu_choose":
		sim._choice.selected_targets = f.selected.duplicate()
	if sim._choice.has("stage") and f.step.begins_with("qing"):
		sim._choice.hurt = f.hurt
	if sim._choice.has("stage") and f.step == "chen_pay":
		sim._choice.payer = int(f.roles[f.cursor])
		sim._choice.suits = f.suits.duplicate()


static func _record(sim, actor: int, f: Dictionary) -> void:
	sim._frames.pop_back()
	Ledger.skill(sim, actor, XIU)
	var records: Dictionary = sim._players[actor].b6_xiu_records
	for peer: int in f.selected:
		records[peer] = sim._players[peer].hand.size()
	sim._emit("skill_record", {"actor": actor, "skill": XIU, "records": records.duplicate()})


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		if f.step.begins_with("qing"):
			f.step = "qing_next"
		else:
			sim._frames.pop_back()
		return
	match String(f.step):
		"xiu_choose":
			if op.action == "choose_peer":
				f.selected.append(int(op.target))
			if op.action == "commit" or f.selected.size() >= 2:
				_record(sim, actor, f)
		"qing_choice":
			if op.action == QING_COMMIT:
				f.step = "qing_next"
				Ledger.skill(sim, actor, QING)
				if op.selection.action == "discard_hand":
					sim._discard_held(actor, int(op.card), QING, false, false, actor)
				else:
					sim._remove_zone_card(int(op.target), op.selection, QING, actor)
			elif op.action == "obtain":
				f.step = "qing_next"
				Ledger.skill(sim, actor, QING)
				_take_print(sim, actor, "shan" if f.hurt else "sha")
			else:
				f.step = "qing_peers" if op.action == "strip" else "qing_use"
		"qing_peers":
			f.target = int(op.target)
			f.step = "qing_strip"
		"qing_strip":
			f.step = "qing_next"
			Ledger.skill(sim, actor, QING)
			sim._remove_zone_card(int(f.target), op, QING, actor)
		"qing_use":
			f.step = "qing_next"
			Ledger.skill(sim, actor, QING)
			sim._play_card(actor, int(op.target), int(op.card), String(op.effective), String(op.skill),
				int(op.get("collateral_victim", -1)), false, op.get("targets", []), false, false, true)
		"chen_offer":
			Ledger.skill(sim, actor, CHEN)
			f.step = "chen_pay"
		"chen_pay":
			var peer := int(f.roles[f.cursor])
			var id := int(op.card)
			if peer == actor:
				var suit := String(Wu.suit(sim, peer, id))
				sim._discard_held(peer, id, CHEN)
				f.suits.append(suit)
			elif op.action == "hidden":
				var hand: Array = sim._players[peer].hand
				id = int(hand[sim._rng.pick(hand.size())])
				var suit := String(Wu.suit(sim, peer, id))
				sim._discard_held(peer, id, CHEN, false, false, actor)
				f.suits.append(suit)
			else:
				var slot := String(op.action).trim_prefix("remove_")
				var real_id := int(sim._players[peer].get(slot, -1))
				if real_id >= 0:
					var suit := String(Wu.suit(sim, peer, real_id))
					if sim._remove_zone_card(peer, op, CHEN, actor) == real_id:
						f.suits.append(suit)
			f.cursor += 1
			if f.cursor == f.roles.size():
				_close_chen(sim, f, actor)
