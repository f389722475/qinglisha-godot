
extends RefCounted
## v7-only reveal constraints and real move batches. None of the older
## practice records acquire new trigger state or skill-availability rules.

const D := preload("res://content/pc_country_qun.gd")
const S := preload("res://content/pc_country_shu.gd")
const FRAME := "qun_losses"
const DECISIONS := ["qun_sijian", "qun_sijian_pick", "qun_lirang_pay", "qun_lirang_peer"]


static func enabled(sim) -> bool:
	return sim._practice_ruleset == D.RULESET


static func fresh() -> Dictionary:
	return {"turn": {}, "losses": []}


static func reveal_locked(sim, seat: int) -> bool:
	if not enabled(sim) or seat == sim._active or sim._players.is_empty():
		return false
	var p: Dictionary = sim._players[sim._active]
	if not p.alive:
		return false
	for i in 2:
		var bit := 1 << i
		if int(p.gz_revealed) & bit and not disabled(p, bit, "huoshui") and D.HEROES.get(p.gz_pair[i], {}).get("skills", []).has("huoshui"):
			return true
	return false


static func disabled(p: Dictionary, bit: int, skill: String) -> bool:
	return (int(p.get("qun_severed", 0)) & bit) != 0 or (not skill in ["wansha", "weimu", "duanchang", "mingshi", "suishi"] and S.blocked(p, bit, skill))


# Infer only the result of the acting seat choosing to reveal, without
# publishing their camp or using any other face-down seat's allegiance.
static func can_match(sim, actor: int, other: int) -> bool:
	if actor == other or other < 0 or other >= sim._seat_count:
		return false
	var camp: String = sim._players[other].role
	if camp.is_empty():
		return false
	var own: Dictionary = sim._players[actor]
	if not String(own.role).is_empty():
		return own.role == camp
	if camp.begins_with("wild_") or own.gz_origin != camp:
		return false
	var count := 1
	for p: Dictionary in sim._players:
		if p.role == camp:
			count += 1
	return count * 2 <= sim._seat_count


static func peer_options(sim, actor: int, skill: String, self_allowed := false) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for delta: int in range(0 if self_allowed else 1, sim._seat_count):
		var seat: int = (actor + delta) % sim._seat_count
		if sim._present(seat):
			opts.append(sim._opt("qun_target", -1, seat, skill, skill))
	return opts


static func zone_options(sim, target: int, skill: String, judgments := false) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for op: Dictionary in sim._zone_choices(target, judgments):
		op.skill = skill
		op.id += ":" + skill
		opts.append(op)
	return opts


static func discard_pick(sim, target: int, op: Dictionary, ability: String, actor: int) -> int:
	var id := int(op.card)
	if op.action == "remove_judgment":
		sim._remove_judgment(target, id, ability + "_judge")
		return id
	var player: Dictionary = sim._players[target]
	if op.action == "hidden":
		id = int(player.hand[sim._rng.pick(player.hand.size())])
	else:
		id = int(player[String(op.action).trim_prefix("remove_")])
	sim._discard_held(target, id, ability, false, false, actor)
	return id


static func open_cards(sim, kind: String, f: Dictionary, seat: int, candidates: Array,
		minimum: int, maximum: int, optional: bool, public_faces := false) -> void:
	var opts: Array[Dictionary] = []
	for id: int in candidates:
		if f.picked.size() < maximum or id in f.picked:
			var op: Dictionary = sim._opt("select", id, -1, f.effect, f.effect)
			if public_faces:
				op.face = sim._public_card(id)
			opts.append(op)
	if f.picked.size() >= minimum:
		opts.append(sim._opt("qun_commit", -1, -1, f.effect, f.effect))
	if optional:
		opts.append(sim._opt("pass"))
	sim._open(kind, seat, opts, f)
	sim._choice.selected_ids = f.picked.duplicate()
	sim._choice.amount = maximum
	if public_faces:
		sim._choice.materials = candidates.map(func(id: int) -> Dictionary: return sim._public_card(id))


static func toggle(picked: Array, card: int) -> void:
	if card in picked:
		picked.erase(card)
	else:
		picked.append(card)


static func note_hand_empty(sim, seat: int) -> void:
	if enabled(sim) and sim._players[seat].hand.is_empty() and sim._has_skill(seat, "sijian"):
		sim._qun.losses.append({"effect": "sijian", "source": seat, "cards": []})


static func note_discard(sim, seat: int, card: int, reason: String) -> void:
	if not enabled(sim) or reason in ["death", "replace", "recast", "possession"] or not sim._has_skill(seat, "lirang"):
		return
	var jobs: Array = sim._qun.losses
	# A simultaneous loss may be recorded card by card by the existing
	# movement helpers (e.g. Jiangchi costs), before any new decision.
	if not jobs.is_empty():
		var last: Dictionary = jobs.back()
		if last.effect == "lirang" and int(last.source) == seat and last.reason == reason:
			last.cards.append(card)
			return
	jobs.append({"effect": "lirang", "source": seat, "reason": reason, "cards": [card]})


static func flush(sim) -> void:
	if not enabled(sim) or sim._qun.losses.is_empty():
		return
	if not sim._frames.is_empty():
		var f: Dictionary = sim._frames.back()
		if f.kind == "card" and f.step in ["sha_fan", "sha_announce"]:
			return
	var jobs: Array = sim._qun.losses
	sim._qun.losses = []
	sim._new_frame(FRAME, {"jobs": jobs, "job": {}, "picked": [], "stage": "", "effect": "", "source": -1, "target": -1})


static func step(sim, f: Dictionary) -> void:
	while true:
		if f.job.is_empty():
			if f.jobs.is_empty():
				sim._frames.pop_back()
				return
			f.job = f.jobs.pop_front()
			f.erase("lirang_committed")
			f.effect = f.job.effect
			f.source = f.job.source
			f.target = -1
			f.picked = []
			f.stage = "offer"
		var actor := int(f.source)
		var skill := String(f.effect)
		if not sim._has_skill(actor, skill):
			f.job = {}
			continue
		var opts: Array[Dictionary]
		if skill == "sijian":
			if f.stage == "offer":
				opts = peer_options(sim, actor, skill).filter(func(o: Dictionary) -> bool:
					return not sim._zone_choices(int(o.target), true).is_empty())
				if not opts.is_empty():
					opts.append(sim._opt("pass"))
					sim._open("qun_sijian", actor, opts, f)
					return
			else:
				opts = zone_options(sim, int(f.target), skill, true)
				if not opts.is_empty():
					sim._open("qun_sijian_pick", actor, opts, f)
					return
		else:
			var left: Array = f.job.cards.filter(func(id: int) -> bool: return sim._discard.has(id))
			if not left.is_empty():
				opts = peer_options(sim, actor, skill)
				if not opts.is_empty():
					if f.stage == "offer":
						open_cards(sim, "qun_lirang_pay", f, actor, left, 1, left.size(), true, true)
					else:
						opts.append(sim._opt("pass"))
						sim._open("qun_lirang_peer", actor, opts, f)
					return
		f.job = {}


static func apply(sim, kind: String, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		f.job = {}
		return
	match kind:
		"qun_sijian":
			f.target = int(op.target)
			f.stage = "pick"
			sim._practice_trigger(actor, "sijian")
		"qun_sijian_pick":
			discard_pick(sim, int(f.target), op, "sijian", actor)
			f.job = {}
		"qun_lirang_pay":
			if op.action == "select":
				toggle(f.picked, int(op.card))
			else:
				f.stage = "give"
		"qun_lirang_peer":
			var target := int(op.target)
			if not f.get("lirang_committed", false):
				sim._practice_trigger(actor, "lirang")
			f.lirang_committed = true
			var shown: Array[Dictionary] = []
			for id: int in f.picked:
				f.job.cards.erase(id)
				if sim._discard.has(id):
					sim._discard.erase(id)
					sim._players[target].hand.append(id)
					shown.append(sim._public_card(id))
			sim._emit("qun_lirang_given", {"actor": actor, "target": target, "skill": "lirang", "cards": shown, "amount": shown.size()})
			if f.job.cards.is_empty():
				f.job = {}
				f.erase("lirang_committed")
			else:
				f.picked = []
				f.stage = "offer"
