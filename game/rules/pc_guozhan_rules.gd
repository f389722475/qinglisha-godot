extends RefCounted
## Classic country card rules. All private looks use seat-scoped decision data.
## Reuse the kernel's physical zones, response stack and damage/peach handling.

const Gz := preload("res://content/pc_guozhan.gd")
const C := preload("res://content/identity_catalog.gd")
const Rel := preload("res://rules/pc_guozhan_relic_rules.gd")
const DECISIONS := ["gz_reveal", "gz_discard", "gz_inspect", "gz_read", "gz_sanjian"]
const CARD_STEPS := ["gz_yiyi_discard", "gz_inspect", "gz_read"]


static func same_camp(a: String, b: String) -> bool:
	return not a.is_empty() and a == b


static func prepare(sim, seat: int) -> void:
	var p: Dictionary = sim._players[seat]
	var options: Array[Dictionary] = []
	var mask := int(p.gz_revealed)
	if not (sim._pc_junwei and C.Junwei.SPECIALS.has(p.gz_pair[0])):
		if not (mask & 1):
			options.append(sim._opt("gz_main"))
		if not (mask & 2):
			options.append(sim._opt("gz_vice"))
	if mask == 0:
		options.append(sim._opt("gz_both"))
	if options.is_empty() or not sim._present(seat) or sim._reveal_locked(seat):
		sim._country_prepare_done()
	else:
		options.append(sim._opt("pass"))
		sim._open("gz_reveal", seat, options)


static func reveal(sim, seat: int, bits: int, death: bool) -> void:
	var p: Dictionary = sim._players[seat]
	var lord: bool = sim._pc_junwei and C.Junwei.SPECIALS.has(p.gz_pair[0])
	if lord:
		bits = 3
	var old := int(p.gz_revealed)
	if old == (old | bits) or (not death and sim._reveal_locked(seat)):
		return
	if old == 0:
		var origin: String = p.gz_origin
		var members := 0
		for other: Dictionary in sim._players:
			if other.id != seat and other.role == origin:
				members += 1
		p.role = "wild_%d" % seat if not lord and (members + 1) * 2 > sim._seat_count else origin
	p.gz_revealed = old | bits
	# State projection already exposes the visible generals. This event cannot leak
	# the unrevealed member of the pair or an original camp behind a wild badge.
	sim._emit("gz_reveal", {"actor": seat, "role": p.role, "mask": p.gz_revealed, "death": death})
	if sim._pcgz:
		sim._practice_revealed(seat, old, death)
		return
	if not death and not sim._gz_first_reveal:
		sim._gz_first_reveal = true
		sim._draw(seat, 2)
	if not death and p.gz_revealed == 3 and bool(p.gz_half):
		if sim._pc_relics:
			Rel.give_fish(sim, seat)
		else:
			sim._draw(seat, 1)


static func project_player(p: Dictionary, state: Dictionary, owned: bool) -> void:
	var mask := int(p.gz_revealed)
	state.hero = p.gz_pair[0] if owned or (mask & 1) else (p.gz_pair[1] if mask & 2 else "")
	state.gz_main = p.gz_pair[0] if owned or (mask & 1) else ""
	state.gz_vice = p.gz_pair[1] if owned or (mask & 2) else ""
	state.gz_revealed = mask
	state.role = p.role


static func player_sex(p: Dictionary) -> int:
	var mask := int(p.gz_revealed)
	if mask == 0:
		return -1
	return int(C.hero_is_female(p.gz_pair[0 if mask & 1 else 1]))


static func death_rewards(sim, source: int, target: int) -> void:
	if source < 0 or not sim._present(source):
		return
	var camp: String = sim._players[source].role
	if camp.is_empty():
		return
	var victim: String = sim._players[target].role
	if same_camp(camp, victim):
		sim._emit("penalty", {"actor": source})
		for id: int in sim._players[source].hand.duplicate():
			sim._discard_held(source, id, "penalty")
		for slot: String in sim._equip_slots():
			sim._discard_equipment(source, slot, "penalty")
	else:
		var count := 1
		for p: Dictionary in sim._players:
			if sim._present(int(p.id)) and p.role == victim:
				count += 1
		sim._emit("reward", {"actor": source, "amount": count})
		sim._draw(source, count)


static func check_end(sim) -> void:
	var sole := ""
	for p: Dictionary in sim._players:
		if not p.alive:
			continue
		var camp: String = p.role
		if camp.is_empty() or (not sole.is_empty() and camp != sole):
			return
		sole = camp
	sim._finish("draw" if sole.is_empty() else sole)


static func targets_for_yiyi(sim, actor: int) -> Array[int]:
	var targets: Array[int] = [actor]
	var camp: String = sim._players[actor].role
	if not camp.is_empty():
		for step in range(1, sim._seat_count):
			var seat := (actor + step) % int(sim._seat_count)
			if sim._present(seat) and same_camp(camp, sim._players[seat].role):
				targets.append(seat)
	return targets


static func append_options(sim, opts: Array[Dictionary], actor: int, id: int, effect: String, skill := "") -> void:
	match effect:
		"gz_yiyi", "gz_sanjian", "gz_wuliu":
			opts.append(sim._opt("use", id, actor, effect, skill))
		"gz_yuanjiao":
			var camp: String = sim._players[actor].role
			if not camp.is_empty():
				for p: Dictionary in sim._players:
					if sim._present(int(p.id)) and not String(p.role).is_empty() and p.role != camp:
						opts.append(sim._opt("use", id, int(p.id), effect))
		"gz_zhibi":
			opts.append(sim._opt("recast", id, -1, effect))
			for p: Dictionary in sim._players:
				if p.id != actor and sim._present(int(p.id)) and (int(p.gz_revealed) != 3 or not p.hand.is_empty()):
					opts.append(sim._opt("use", id, int(p.id), effect))


static func bonus_reach(sim, actor: int) -> int:
	var camp: String = sim._players[actor].role
	var result := 0
	if not camp.is_empty():
		for p: Dictionary in sim._players:
			if p.id != actor and sim._present(int(p.id)) and same_camp(camp, p.role) and sim._equipment(int(p.id), "weapon") == "gz_wuliu":
				result += 1
	return result


static func camp_targets(sim, f: Dictionary) -> Array[int]:
	var camp: String = sim._players[int(f.target)].role
	var targets: Array[int] = []
	if f.has("targets") and f.counters.is_empty() and not camp.is_empty() and not camp.begins_with("wild_"):
		for i in range(int(f.target_index), f.targets.size()):
			var p: Dictionary = sim._players[int(f.targets[i])]
			if sim._present(int(p.id)) and same_camp(p.role, camp):
				targets.append(int(p.id))
	return targets


static func counter_options(sim, f: Dictionary, seat: int, opts: Array[Dictionary]) -> void:
	# A faction choice belongs to the first 国无懈 of that chain. The
	# snapshot excludes anyone still hidden then, even if they reveal later.
	var can_cover := not camp_targets(sim, f).is_empty()
	for id: int in sim._players[seat].hand:
		if sim._cards[id].type == "gz_wuxie":
			opts.append(sim._opt("respond", id, -1, "gz_wuxie"))
			if can_cover:
				opts.append(sim._opt("gz_counter_camp", id, -1, "gz_wuxie"))


static func note_counter(sim, f: Dictionary, op: Dictionary) -> void:
	if op.action == "gz_counter_camp":
		f.gz_counter_targets = camp_targets(sim, f)


static func mark_camp_nullified(f: Dictionary) -> void:
	if f.has("gz_counter_targets"):
		if not f.has("gz_nullified"):
			f.gz_nullified = []
		f.gz_nullified.append_array(f.gz_counter_targets)


static func begin_effect(sim, f: Dictionary) -> void:
	match f.effect:
		"gz_yiyi":
			sim._draw(int(f.target), 2)
			if not f.has("gz_drew"):
				f.gz_drew = []
			f.gz_drew.append(int(f.target))
			f.step = "next_target"
		"gz_yuanjiao":
			sim._draw(int(f.target), 1)
			sim._draw(int(f.source), 3)
			f.step = "finish"
		"gz_zhibi":
			f.step = "gz_inspect"


static func end_yiyi(f: Dictionary) -> void:
	f.gz_discard_index = 0
	f.gz_left = 2
	f.step = "gz_yiyi_discard"


static func step(sim, f: Dictionary) -> void:
	match f.step:
		"gz_yiyi_discard":
			var drew: Array = f.get("gz_drew", [])
			while int(f.gz_discard_index) < drew.size():
				var seat := int(drew[f.gz_discard_index])
				var options: Array[Dictionary] = []
				if int(f.gz_left) > 0 and sim._present(seat):
					for id: int in sim._owned_cards(seat):
						options.append(sim._opt("discard", id, -1, "gz_yiyi"))
				if not options.is_empty():
					f.target = seat
					sim._open("gz_discard", seat, options, f)
					return
				f.gz_discard_index += 1
				f.gz_left = 2
			f.step = "finish"
		"gz_inspect":
			var target: Dictionary = sim._players[int(f.target)]
			var options: Array[Dictionary] = []
			if sim._present(int(f.target)):
				if not target.hand.is_empty():
					options.append(sim._opt("gz_look_hand", -1, int(f.target)))
				if not (int(target.gz_revealed) & 1):
					options.append(sim._opt("gz_look_main", -1, int(f.target)))
				if not (int(target.gz_revealed) & 2):
					options.append(sim._opt("gz_look_vice", -1, int(f.target)))
			if options.is_empty():
				f.step = "finish"
			else:
				sim._open("gz_inspect", int(f.source), options, f)
		"gz_read":
			var options: Array[Dictionary] = [sim._opt("gz_ack")]
			sim._open("gz_read", int(f.source), options, f)
			sim._choice.intel = f.gz_seen.duplicate(true)


static func offer_sanjian(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	var target := int(f.target)
	if (source < 0 or f.effect != "sha" or f.has("chain_from") or f.get("gz_asked", false)
			or not sim._present(source) or not sim._present(target)
			or sim._equipment(source, "weapon") != "gz_sanjian"):
		return false
	var options: Array[Dictionary] = []
	for p: Dictionary in sim._players:
		var seat := int(p.id)
		if sim._present(seat) and seat != target and sim._distance(target, seat) == 1:
			for id: int in sim._players[source].hand:
				options.append(sim._opt("gz_cut", id, seat, "gz_sanjian"))
	if options.is_empty():
		return false
	f.gz_asked = true
	f.step = "gz_sanjian_done"
	options.append(sim._opt("pass"))
	sim._open("gz_sanjian", source, options, f)
	return true


static func apply(sim, kind: String, actor: int, op: Dictionary) -> void:
	if kind == "gz_reveal":
		var bits := int({"gz_main": 1, "gz_vice": 2, "gz_both": 3}.get(op.action, 0))
		if bits:
			reveal(sim, actor, bits, false)
			check_end(sim)
		if not sim.finished():
			sim._country_prepare_done()
		return
	var f: Dictionary = sim._frames.back()
	match kind:
		"gz_discard":
			sim._discard_held(actor, int(op.card), "gz_yiyi")
			f.gz_left -= 1
		"gz_inspect":
			var p: Dictionary = sim._players[int(f.target)]
			var seen := {"target": int(f.target), "action": String(op.action)}
			if op.action == "gz_look_hand":
				var cards: Array[Dictionary] = []
				for id: int in p.hand:
					cards.append(sim._public_card(id))
				seen.cards = cards
			else:
				seen.hero = p.gz_pair[0 if op.action == "gz_look_main" else 1]
			f.gz_seen = seen
			f.step = "gz_read"
		"gz_read":
			f.erase("gz_seen")
			f.step = "finish"
		"gz_sanjian":
			if op.action == "gz_cut":
				sim._discard_held(actor, int(op.card), "gz_sanjian")
				sim._emit("skill", {"actor": actor, "skill": "gz_sanjian", "target": int(op.target)})
				sim._new_frame("damage", {"source": actor, "target": int(op.target),
					"effect": "gz_sanjian", "material": -1, "amount": 1})
