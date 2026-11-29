extends RefCounted
## PC 4.6.1.0: BeiZhu, NiLuanNew/XiaoXiNew and GaoYuan/TaoMie943.
## Counterattacks carry their origin and intended victim on the Sha frame.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const SkillZone := preload("res://content/pc_skill_zone.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_sp_raid"
const ASK := "pc_native_sp_raid_choice"
const PLAY := "pc_native_sp_raid_play"
const BEI := "sp_beizhu"
const NI := "sp_niluan"
const XIAO := "sp_xiaoxi"
const JU := "sp_juliao"
const TAO := "sp_taomie"


static func _new(sim, actor: int, ability: String, stage: String, fields := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": ability, "step": stage}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func sha_form(sim, actor: int, id: int) -> String:
	return XIAO if sim._has_skill(actor, XIAO) and Wu.suit(sim, actor, id) in ["spade", "club"] else ""


static func late_use(sim, f: Dictionary) -> void:
	if f.get("b61_targets_seen", false):
		return
	f.b61_targets_seen = true
	var source := int(f.source)
	if source != sim._active or f.get("delay_resolution", false):
		return
	var targets: Array = sim._native_declared_targets(f)
	if targets.any(func(seat: int) -> bool: return seat != source):
		sim._hero_turn.b61_niluan_qualified = true


static func _mark(sim) -> int:
	return int(sim._v5_state.get("b61_taomie", -1))


static func project(sim, seat: int, state: Dictionary) -> void:
	if _mark(sim) == seat:
		state.taomie = true


static func _set_mark(sim, actor: int, seat: int) -> void:
	var prev := _mark(sim)
	sim._v5_state.b61_taomie = seat
	sim._emit("marks_changed", {"actor": actor, "skill": TAO, "target": seat, "previous": prev})


static func cleanup(sim, seat: int) -> void:
	if _mark(sim) == seat:
		_set_mark(sim, -1, -1)


static func reaches(sim, from: int, to: int) -> bool:
	return (from == _mark(sim) and sim._has_skill(to, TAO)) or (to == _mark(sim) and sim._has_skill(from, TAO))


static func distance_delta(sim, to: int) -> int:
	if not sim._has_skill(to, JU):
		return 0
	var factions: Dictionary = {}
	for seat: int in Ledger.seats(sim, to):
		var faction: String = sim._effective_faction(seat)
		if not faction.is_empty():
			factions[faction] = true
	return maxi(0, factions.size() - 1)


static func _bei_peers(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool: return not sim._players[peer].hand.is_empty())


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if not sim._has_skill(actor, BEI) or int(sim._hero_turn.used.get(BEI, -1)) == _epoch(sim):
		return
	var peers := _bei_peers(sim, actor)
	if sim._native_076_skill_cast_rules():
		for peer: int in peers:
			opts.append(sim._opt(PLAY, -1, peer, BEI, BEI))
		return
	if peers.is_empty(): return
	var op: Dictionary = sim._opt(PLAY, -1, -1, BEI, BEI)
	op.label = "备诛 · 观看一名其他角色的手牌"
	opts.append(op)


static func begin_play(sim, actor: int, peer := -1) -> void:
	_new(sim, actor, BEI, "bei_peer")
	if peer >= 0:
		_beizhu_cast(sim, actor, peer, sim._frames.back())


static func _beizhu_cast(sim, actor: int, target: int, f: Dictionary) -> void:
	f.target = target
	sim._hero_turn.used[BEI] = _epoch(sim)
	Ledger.skill(sim, actor, BEI)
	f.seen = sim._players[target].hand.duplicate()
	f.sha = f.seen.filter(func(card: int) -> bool: return sim._cards[card].type == "sha")
	if f.sha.is_empty():
		f.step = "bei_discard"
	else:
		# The retail cast sends one target; the serial attacks are not another reply.
		f.step = "bei_attack" if sim._native_076_skill_cast_rules() else "bei_show"


static func end_phase(sim, target: int) -> bool:
	if (not sim._present(target) or not sim._hero_turn.get("b61_niluan_qualified", false)
			or sim._hero_turn.get("turned_skip", false)):
		return false
	var seen: Array = sim._hero_turn.get("b61_niluan_candidates", [])
	for actor: int in Ledger.seats(sim, target, false):
		if actor in seen or not sim._has_skill(actor, NI) or not sim._native_sp_raid_target_ok(actor, target):
			continue
		seen.append(actor)
		sim._hero_turn.b61_niluan_candidates = seen
		if sim._native_sp_timed_sha_options(actor, target).is_empty():
			continue
		_new(sim, actor, NI, "ni_use", {"target": target})
		return true
	return false


static func card_begun(sim, f: Dictionary) -> void:
	var ctx: Dictionary = sim._v5_state.get("b61_raid_inflight", {})
	if f.effect == "sha" and not ctx.is_empty() and int(f.source) == int(ctx.source) and int(f.target) == int(ctx.target):
		f.b61_raid_meta = ctx.duplicate()
		sim._v5_state.erase("b61_raid_inflight")


static func decorate_damage(f: Dictionary, parent: Dictionary) -> void:
	var meta: Dictionary = parent.get("b61_raid_meta", {})
	if (not meta.is_empty() and f.get("effect") == "sha" and not f.has("chain_from")
			and int(meta.source) == int(f.source) and int(meta.target) == int(f.target)):
		f.b61_raid_meta = meta


static func after_damage(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	var target := int(f.target)
	var meta: Dictionary = f.get("b61_raid_meta", {})
	if not meta.is_empty() and not f.get("b61_raid_settled", false):
		f.b61_raid_settled = true
		if meta.ability == BEI and sim._present(target):
			Ledger.skill(sim, target, BEI)
			sim._draw(target, int(f.get("amount", 1)))
		if meta.ability == NI and source >= 0 and sim._present(source) and sim._present(target) and not sim._zone_choices(target, true, source).is_empty():
			_new(sim, source, NI, "ni_discard", {"target": target})
			return true
	if f.get("b61_taomie_backwater", false) or source < 0 or source == target:
		return false
	var noticed: Array = f.get("b61_taomie_noticed", [])
	for owner: int in Ledger.seats(sim, sim._active):
		if not owner in [source, target] or owner in noticed or not sim._has_skill(owner, TAO):
			continue
		noticed.append(owner)
		f.b61_taomie_noticed = noticed
		var peer := target if owner == source else source
		if sim._present(peer) and _mark(sim) != peer:
			_new(sim, owner, TAO, "tao_mark", {"target": peer})
			return true
	return false


static func before_damage(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	var target := int(f.target)
	if (source < 0 or source == target or _mark(sim) != target or f.get("b61_taomie_asked", false)
			or not sim._present(source) or not sim._present(target) or not sim._has_skill(source, TAO)):
		return false
	f.b61_taomie_asked = true
	_new(sim, source, TAO, "tao_bonus", {"target": target, "damage": f})
	return true


static func _label(sim, id: int) -> String:
	var face: Dictionary = sim._public_card(id)
	return "%s%s %s" % [C.SUITS.get(face.suit, ""), C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))]


static func _op(sim, f: Dictionary, action: String, label: String, id := -1, peer := -1) -> Dictionary:
	var op := Ledger.op(sim, f, action, id, peer)
	op.label = label
	return op


static func _from_zone(sim, f: Dictionary, actor: int, target: int, action: String) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for zone_op: Dictionary in sim._zone_choices(target, true, actor):
		var label := "随机一张暗手牌" if zone_op.action == "hidden" else C.card_name(zone_op.effective)
		var row := _op(sim, f, action, label, int(zone_op.card), target)
		row.id += ":" + String(zone_op.action)
		row.zone_op = zone_op
		opts.append(row)
	return opts


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], optional: bool, hint: String) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func project_beizhu_discard(sim, d: Dictionary, players: Array) -> Dictionary:
	if (not sim._native_076_skill_cast_rules() or d.get("kind") != ASK
			or d.get("effect") != BEI or d.get("stage") != "bei_discard"):
		return {}
	# Only the request owner advances this selection. This function receives
	# its private request; the visible player summaries contain no hand IDs.
	var target: int = d.target
	var pick := {"spell": 11235, "target": target, "flags": SkillZone.HAND | SkillZone.EQUIP,
		"hand": [], "equip": {}, "judge": [], "pass": "", "group": {"min": 1, "max": 1},
		"single_receipt": true, "clock": true, "tip": "弃置%s的一张牌" % sim._hero_profile(sim._players[target].hero).name}
	for op: Dictionary in d.options:
		if op.action == "sp_raid_beihand":
			pick.hand.append({"id": op.id, "face": sim._public_card(op.card)})
		elif op.action == "sp_raid_beizone":
			var slot: String = String(op.zone_op.action).trim_prefix("remove_")
			if players[target].has(slot) and not players[target][slot].is_empty():
				pick.equip[slot] = {"id": op.id, "face": players[target][slot]}
	return pick


static func project_beizhu_award(sim, d: Dictionary) -> void:
	if d.get("kind") == ASK and d.get("effect") == BEI and d.get("stage") == "bei_award":
		d.pc_beizhu_award = true
		d.pc_reply_clock = true
		d.hint = "是否令%s摸1张杀" % sim._hero_profile(sim._players[int(d.target)].hero).name


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	if not sim._present(actor) or (target >= 0 and not sim._present(target)):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"bei_peer":
			for peer: int in _bei_peers(sim, actor):
				opts.append(_op(sim, f, "sp_raid_beipeer", String(sim._hero_profile(sim._players[peer].hero).name), -1, peer))
			_ask(sim, f, actor, opts, true, "备诛：选择有手牌的其他角色")
		"bei_show":
			var names: Array[String] = []
			for id: int in f.seen:
				names.append(_label(sim, id))
			opts.append(_op(sim, f, "sp_raid_begins", "确定 · 对你依次使用其中的杀"))
			_ask(sim, f, actor, opts, false, "备诛：仅你可见 · " + "、".join(names))
		"bei_attack":
			var hand: Array = sim._players[target].hand
			while not f.sha.is_empty():
				var id := int(f.sha.pop_front())
				if id in hand and sim._native_sp_force_sha_ok(target, actor, id):
					sim._native_sp_raid_sha(target, actor, sim._sha_option("respond", id, actor, ""), BEI)
					return
			sim._frames.pop_back()
		"bei_discard":
			# The hand is already known to the initiator; never put these IDs in a public event.
			for id: int in sim._players[target].hand:
				opts.append(_op(sim, f, "sp_raid_beihand", _label(sim, id), id, target))
			opts.append_array(_from_zone(sim, f, actor, target, "sp_raid_beizone").filter(func(op: Dictionary) -> bool:
				return op.zone_op.action != "hidden" and (not sim._native_076_skill_cast_rules() or op.zone_op.action != "remove_judgment")))
			_ask(sim, f, actor, opts, false, "备诛：没有杀，弃置其一张牌")
		"bei_award":
			if not sim._deck.any(func(id: int) -> bool: return sim._cards[id].type == "sha"):
				sim._frames.pop_back()
				return
			opts.append(_op(sim, f, "sp_raid_beiaward", "令其从牌堆获得一张杀", -1, target))
			_ask(sim, f, actor, opts, true, "备诛：是否令其获得一张杀？")
		"ni_use":
			opts = sim._native_sp_timed_sha_options(actor, target)
			for op: Dictionary in opts:
				op.action = "sp_raid_niuse"
			_ask(sim, f, actor, opts, true, "逆乱：可无距离限制地使用一张杀")
		"ni_discard":
			_ask(sim, f, actor, _from_zone(sim, f, actor, target, "sp_raid_nipay"), false, "逆乱：弃置受伤角色一张牌")
		"tao_mark":
			opts.append(_op(sim, f, "sp_raid_mark", "令该角色获得「讨灭」", -1, target))
			_ask(sim, f, actor, opts, true, "讨灭：是否转移标记？")
		"tao_bonus":
			opts.append(_op(sim, f, "sp_raid_plus", "令此伤害+1", -1, target))
			if not sim._zone_choices(target, true, actor).is_empty():
				opts.append(_op(sim, f, "sp_raid_take", "获得其一张牌", -1, target))
				opts.append(_op(sim, f, "sp_raid_backwater", "背水 · 移去标记，执行两项", -1, target))
			_ask(sim, f, actor, opts, false, "讨灭：选择本次伤害的附加效果")
		"tao_take":
			_ask(sim, f, actor, _from_zone(sim, f, actor, target, "sp_raid_snatch"), false, "讨灭：获得其区域内的一张牌")
		"tao_gift":
			for peer: int in Ledger.seats(sim, actor, false):
				opts.append(_op(sim, f, "sp_raid_gift", "交给 " + String(sim._hero_profile(sim._players[peer].hero).name), int(f.card), peer))
			_ask(sim, f, actor, opts, true, "讨灭：是否将获得的牌交给另一名角色？")


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var target := int(f.target)
	var id := int(op.card)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_raid_beipeer":
			_beizhu_cast(sim, actor, int(op.target), f)
		"sp_raid_begins":
			f.step = "bei_attack"
		"sp_raid_beihand", "sp_raid_beizone":
			f.step = "bei_award"
			if op.action == "sp_raid_beihand":
				sim._discard_held(target, id, BEI, false, false, actor)
			else:
				sim._remove_zone_card(target, op.zone_op, BEI, actor)
		"sp_raid_beiaward":
			sim._frames.pop_back()
			var ids: Array = sim._deck.filter(func(card: int) -> bool: return sim._cards[card].type == "sha")
			if not ids.is_empty():
				var obtained := int(ids[sim._rng.pick(ids.size())])
				sim._deck.erase(obtained)
				sim._gain_hand(target, obtained, BEI)
				CV.after_gain(sim, target, 1)
		"sp_raid_niuse":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, NI)
			sim._native_sp_raid_sha(actor, target, op, NI)
		"sp_raid_nipay":
			sim._frames.pop_back()
			sim._remove_zone_card(target, op.zone_op, NI, actor)
		"sp_raid_mark":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, TAO)
			_set_mark(sim, actor, target)
		"sp_raid_plus", "sp_raid_take", "sp_raid_backwater":
			Ledger.skill(sim, actor, TAO)
			if op.action != "sp_raid_take":
				f.damage.amount = int(f.damage.get("amount", 1)) + 1
			if op.action == "sp_raid_backwater":
				f.damage.b61_taomie_backwater = true
				_set_mark(sim, actor, -1)
			if op.action == "sp_raid_plus":
				sim._frames.pop_back()
			else:
				f.step = "tao_take"
		"sp_raid_snatch":
			var card: int = sim._snatch_card(actor, target, op.zone_op, TAO)
			if card < 0 or not card in sim._players[actor].hand:
				sim._frames.pop_back()
			else:
				f.card = card
				f.step = "tao_gift"
		"sp_raid_gift":
			sim._frames.pop_back()
			if id in sim._players[actor].hand:
				Ledger.give(sim, actor, int(op.target), id, TAO)
