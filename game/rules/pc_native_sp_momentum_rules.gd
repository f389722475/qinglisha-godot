extends RefCounted
## PC 4.6.1.0: Xu Rong's rage, Lu Dai's equipment count and
## Zhang Yi's actual use/response history. All random choices use match RNG.
const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const FRAME := "pc_native_sp_momentum"
const ASK := "pc_native_sp_momentum_choice"
const PLAY := "pc_native_sp_momentum_play"
const XH := "sp_xionghuo"
const SJ := "sp_shajue"
const QIN := "sp_qinguo"
const ZHI := "sp_zhiyi"


static func _new(sim, actor: int, ability: String, stage: String, fields := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": ability, "step": stage}
	f.merge(fields, true)
	sim._new_frame(FRAME, f)


static func _rage(sim, owner: int) -> int:
	return int(sim._players[owner].get("b63_rage", 0))


static func _change_rage(sim, owner: int, delta: int) -> void:
	sim._players[owner].b63_rage = _rage(sim, owner) + delta
	sim._emit("marks_changed", {"actor": owner, "skill": XH, "mark": "暴戾", "delta": delta, "count": _rage(sim, owner)})


static func setup(sim) -> void:
	if sim._v5_state.get("b63_initial_rage", false):
		return
	sim._v5_state.b63_initial_rage = true
	for actor: int in Ledger.seats(sim, sim._lord):
		if sim._has_skill(actor, XH):
			_change_rage(sim, actor, 3)


static func _menace(sim, seat: int) -> Dictionary:
	return sim._players[seat].get("b63_menace", {})


static func project(sim, seat: int, state: Dictionary) -> void:
	var count := _rage(sim, seat) + _menace(sim, seat).size()
	if count > 0:
		state.baoli = count


static func _menace_peers(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return not _menace(sim, seat).has(actor))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if _rage(sim, actor) <= 0 or not sim._has_skill(actor, XH) or _menace_peers(sim, actor).is_empty():
		return
	var row: Dictionary = sim._opt(PLAY, -1, -1, XH, XH)
	row.label = "凶镬 · 转交一枚暴戾"
	opts.append(row)


static func begin_play(sim, actor: int) -> void:
	_new(sim, actor, XH, "rage_peer")


static func play_open(sim, actor: int) -> bool:
	var links := _menace(sim, actor)
	for owner: int in Ledger.seats(sim, actor, false):
		if not links.has(owner):
			continue
		links.erase(owner)
		if not sim._has_skill(owner, XH):
			continue
		var outcome: int = sim._rng.pick(3)
		var p: Dictionary = sim._players[actor]
		Ledger.skill(sim, owner, XH)
		sim._emit("random_branch", {"actor": owner, "target": actor, "skill": XH, "branch": outcome})
		match outcome:
			0:
				var vows: Dictionary = p.get("b63_sha_block", {})
				vows[owner] = sim._turn
				p.b63_sha_block = vows
				sim._new_frame("damage", {"source": owner, "target": actor, "effect": XH, "material": -1, "amount": 1, "nature": "fire"})
			1:
				if int(p.get("b63_penalty_turn", -1)) != sim._turn:
					p.b63_penalty_turn = sim._turn
					p.b63_penalty = 0
				p.b63_penalty += 1
				sim._emit("hand_limit_changed", {"actor": actor, "amount": -1, "card": XH})
				CV.lose_hp(sim, actor, 1, XH)
			2:
				var zones: Array[Dictionary] = sim._zone_choices(actor, false, owner)
				var equip := zones.filter(func(row: Dictionary) -> bool: return row.action != "hidden")
				if not sim._players[actor].hand.is_empty():
					sim._snatch_card(owner, actor, sim._opt("hidden", -1, actor), XH)
				if not equip.is_empty() and sim._present(actor) and sim._present(owner):
					sim._snatch_card(owner, actor, equip[sim._rng.pick(equip.size())], XH)
		return true
	return false


static func sha_block(sim, source: int, target: int) -> bool:
	return int(sim._players[source].get("b63_sha_block", {}).get(target, -1)) == sim._turn


static func limit_delta(sim, actor: int) -> int:
	var p: Dictionary = sim._players[actor]
	return -int(p.b63_penalty) if int(p.get("b63_penalty_turn", -1)) == sim._turn else 0


static func boost(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var target := int(f.target)
	if (owner >= 0 and owner != target and sim._present(owner) and sim._has_skill(owner, XH)
			and _menace(sim, target).has(owner) and not f.get("b63_xionghuo_boosted", false)):
		f.b63_xionghuo_boosted = true
		f.amount = int(f.get("amount", 1)) + 1
		Ledger.skill(sim, owner, XH)


static func dying(sim, f: Dictionary) -> void:
	var target := int(f.target)
	if f.get("b63_shajue_seen", false):
		return
	f.b63_shajue_seen = true
	if int(sim._players[target].hp) >= 0:
		return
	var damage: Dictionary = {}
	var top: int = sim._frames.size() - 2
	if top >= 0 and sim._frames[top].kind == "damage" and int(sim._frames[top].target) == target:
		damage = sim._frames[top]
	for actor: int in Ledger.seats(sim, target, false):
		if not sim._has_skill(actor, SJ):
			continue
		Ledger.skill(sim, actor, SJ)
		_change_rage(sim, actor, 1)
		if damage.is_empty():
			continue
		var ids: Array = sim._pending_damage_materials(damage)
		if ids.is_empty():
			continue
		for id: int in ids:
			sim._ordering.erase(id)
			sim._settle_shown_material(id, &"take", actor)
		sim._gain_hand_many(actor, ids, SJ)
		sim._emit("damage_cards_taken", {"actor": actor, "source": f.source, "skill": SJ,
			"materials": ids.map(func(id: int) -> Dictionary: return sim._public_card(id))})
		CV.after_gain(sim, actor, ids.size())


static func cleanup(sim, seat: int) -> void:
	for p: Dictionary in sim._players:
		_menace(sim, int(p.id)).erase(seat)


static func equip_count(sim, actor: int) -> int:
	var p: Dictionary = sim._players[actor]
	var count := 0
	for slot: String in sim._equip_slots():
		count += int(int(p[slot]) >= 0)
	return count


static func equip_changed(sim, actor: int, previous: int) -> void:
	if previous < 0 or not sim._present(actor) or not sim._has_skill(actor, QIN):
		return
	if int(sim._v5_state.get("b58_loss_depth", 0)) > 0:
		var group: Dictionary = sim._v5_state.get("b63_equip_start", {})
		if not group.has(actor):
			group[actor] = previous
			sim._v5_state.b63_equip_start = group
	else:
		_equip_heal(sim, actor, previous)


static func equip_removed(sim, actor: int) -> void:
	if not sim._players[actor].get("b63_replacing_equip", false) and sim._present(actor) and sim._has_skill(actor, QIN):
		equip_changed(sim, actor, equip_count(sim, actor) + 1)


static func end_movement(sim) -> void:
	if int(sim._v5_state.get("b58_loss_depth", 0)) > 0 or not sim._v5_state.has("b63_equip_start"):
		return
	var group: Dictionary = sim._v5_state.b63_equip_start
	sim._v5_state.erase("b63_equip_start")
	for actor: int in group:
		_equip_heal(sim, actor, int(group[actor]))


static func _equip_heal(sim, actor: int, previous: int) -> void:
	var count := equip_count(sim, actor)
	if count != previous and count == int(sim._players[actor].hp) and sim._present(actor) and sim._can_recover(actor):
		# Resolve after the enclosing equip/loss completes to keep zones atomic.
		var queue: Array = sim._v5_state.get("b63_qin_heal", [])
		queue.append(actor)
		sim._v5_state.b63_qin_heal = queue


static func flush(sim) -> void:
	var heals: Array = sim._v5_state.get("b63_qin_heal", [])
	while not heals.is_empty():
		var actor := int(heals.pop_front())
		if sim._present(actor) and sim._has_skill(actor, QIN):
			Ledger.skill(sim, actor, QIN)
			sim._heal(actor, actor, QIN)


static func _sha_peers(sim, actor: int) -> Array[int]:
	if sim._native_no_more_uses(actor) or sim._native_sha_forbidden(actor):
		return []
	var weapon: String = sim._equipment(actor, "weapon")
	return Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return sim._sha_in_range(actor, seat, weapon))


static func equip_used(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	if (actor != sim._active or f.get("b63_qin_offered", false) or not sim._present(actor) or not sim._has_skill(actor, QIN)
			or not C.definition(f.effect).get("kind", "") in sim._equip_slots()):
		return false
	f.b63_qin_offered = true
	if _sha_peers(sim, actor).is_empty():
		return false
	_new(sim, actor, QIN, "qin_sha")
	return true


static func observe(sim, kind: String, event: Dictionary) -> void:
	if kind not in ["use", "respond"]:
		return
	var actor := int(event.get("actor", -1))
	var card := String(event.get("card", ""))
	if actor < 0 or card not in ["sha", "shan", "tao", "jiu"] or not sim._has_skill(actor, ZHI):
		return
	var per_seat: Dictionary = sim._hero_turn.get("b63_basic", {})
	var forms: Dictionary = per_seat.get(actor, {})
	var nature := String(event.get("nature", ""))
	forms[card + ":" + nature] = [card, nature]
	per_seat[actor] = forms
	sim._hero_turn.b63_basic = per_seat


static func end_phase(sim, start: int) -> bool:
	var history: Dictionary = sim._hero_turn.get("b63_basic", {})
	if history.is_empty():
		return false
	var seen: Array = sim._hero_turn.get("b63_zhi_seen", [])
	for actor: int in Ledger.seats(sim, start):
		if not history.has(actor) or actor in seen or not sim._has_skill(actor, ZHI):
			continue
		seen.append(actor)
		sim._hero_turn.b63_zhi_seen = seen
		_new(sim, actor, ZHI, "zhi_end", {"forms": history[actor].values()})
		return true
	return false


static func _op(sim, f: Dictionary, action: String, label: String, target := -1) -> Dictionary:
	var row := Ledger.op(sim, f, action, -1, target)
	row.label = label
	return row


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"rage_peer":
			for seat: int in _menace_peers(sim, actor):
				opts.append(_op(sim, f, "sp_mom_rage", String(sim._hero_profile(sim._players[seat].hero).name), seat))
		"qin_sha":
			for seat: int in _sha_peers(sim, actor):
				opts.append(_op(sim, f, "sp_mom_sha", "视为对其使用普通杀", seat))
		"zhi_end":
			opts.append(_op(sim, f, "sp_mom_draw", "摸一张牌"))
			for form: Array in f.forms:
				var card := String(form[0])
				var nature := String(form[1])
				var peers: Array[int] = []
				if card == "sha":
					peers = _sha_peers(sim, actor)
				elif card != "shan" and sim._native_sp_zhiyi_basic_ok(actor, card):
					peers = [actor]
				for seat: int in peers:
					var row := _op(sim, f, "sp_mom_basic", "视为使用" + C.card_name(card, nature), seat)
					row.id += ":" + card + ":" + nature
					row.effective = card
					row.nature = nature
					opts.append(row)
	Ledger.ask(sim, f, actor, opts, f.step != "zhi_end", ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = "执义：选择摸牌或视为使用本回合用过／打出过的基本牌" if f.step == "zhi_end" else (
			"勤国：是否视为使用一张杀？" if f.step == "qin_sha" else "凶镬：选择没有你的暴戾标记的其他角色")


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	sim._frames.pop_back()
	var target := int(op.target)
	match String(op.action):
		"sp_mom_rage":
			Ledger.skill(sim, actor, XH)
			_change_rage(sim, actor, -1)
			var links := _menace(sim, target)
			links[actor] = true
			sim._players[target].b63_menace = links
			sim._emit("marks_changed", {"actor": target, "source": actor, "skill": XH, "mark": "暴戾", "delta": 1})
		"sp_mom_sha":
			sim._native_mou_virtual_sha(actor, target, QIN, false, "")
		"sp_mom_draw":
			Ledger.skill(sim, actor, ZHI)
			sim._draw(actor, 1)
		"sp_mom_basic":
			if op.effective == "sha":
				sim._native_mou_virtual_sha(actor, target, ZHI, false, String(op.get("nature", "")))
			else:
				sim._native_sp_zhiyi_basic_use(actor, String(op.effective))
