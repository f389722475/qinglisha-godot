extends RefCounted
## Additional Wei decision windows for native standard rehearsal v4.
## Offers describe choices; only submitted, revision-bound options mutate zones.

const D := preload("res://content/pc_country_practice.gd")
const FRAME := "wei_completion"
const QUHU := "wei_start_quhu"
const DAMAGE_SKILLS := ["jieming", "fangzhu"]
const DECISIONS := ["wei_qiao_pay", "wei_qiao_hands", "wei_qiao_first", "wei_qiao_second", "wei_qiao_board",
	"wei_quhu_peer", "wei_pindian_first", "wei_pindian_second", "wei_quhu_hit",
	"wei_jieming", "wei_fangzhu", "wei_xingshang"]
const AFTER_SKIP := {"judge": "draw", "play": "discard", "discard": "end"}


static func enabled(sim) -> bool:
	return D.has_wei_completion(sim._practice_ruleset)


static func offer_phase(sim, actor: int, phase: String) -> bool:
	# There are separate offers, not "once per turn". A phase already
	# skipped by Lebu/Bingliang or Shensu never reaches this hook.
	if not enabled(sim) or phase in sim._wei.qiao_seen or not sim._has_skill(actor, "qiaobian"):
		return false
	sim._wei.qiao_seen.append(phase)
	if sim._players[actor].hand.is_empty():
		return false
	_new(sim, actor, "qiaobian", "qiao_pay", {"phase": phase})
	return true


static func append_play(sim, options: Array[Dictionary], actor: int) -> void:
	if not sim._wei.quhu and sim._has_skill(actor, "quhu") and not sim._players[actor].hand.is_empty():
		if sim._players.any(func(p: Dictionary) -> bool: return _can_compare(sim, actor, int(p.id))):
			options.append(sim._opt(QUHU, -1, -1, "quhu", "quhu"))


static func start_quhu(sim, actor: int) -> void:
	_new(sim, actor, "quhu", "quhu_peer")


static func can_damage_skill(sim, seat: int, skill: String) -> bool:
	if not enabled(sim) or not sim._has_skill(seat, skill):
		return false
	if skill == "jieming":
		return not sim._deck.is_empty() or not sim._discard.is_empty()
	return skill == "fangzhu" and sim._players.any(func(p: Dictionary) -> bool: return p.id != seat and p.alive)


static func start_damage_skill(sim, actor: int, skill: String) -> void:
	_new(sim, actor, skill, skill)


static func offer_death(sim, killer: int, victim: int, reason: String) -> bool:
	if _estate_held(sim, victim).is_empty():
		return false
	for offset: int in sim._seat_count:
		var actor: int = (sim._active + offset) % sim._seat_count
		if actor != victim and sim._has_skill(actor, "xingshang"):
			_new(sim, actor, "xingshang", "xingshang", {"target": victim, "killer": killer, "reason": reason})
			return true
	return false


# Reserve only hand and equipment. Neither judgments nor a treasure's cargo
# are owned hand/equipment. If taken to hand, _take handles the treasure loss.
static func _estate_held(sim, victim: int) -> Array[int]:
	var held: Array[int] = sim._players[victim].hand.duplicate()
	for slot: String in sim._equip_slots():
		var id: int = sim._players[victim][slot]
		if id >= 0:
			held.append(id)
	return held


static func project(sim, view: Dictionary, viewer: int) -> void:
	if sim._frames.is_empty():
		return
	var f: Dictionary = sim._frames.back()
	if f.kind == FRAME and f.step in ["pindian_first", "pindian_second"]:
		# Before the initiator commits, nobody else learns which hidden
		# skill was considered. After commitment both faces remain secret.
		if f.step == "pindian_second" or int(f.source) == viewer:
			view.pindian = {"actor": f.source, "target": f.target,
				"locked": f.step == "pindian_second", "skill": "quhu"}


static func _can_compare(sim, actor: int, seat: int) -> bool:
	return seat != actor and sim._present(seat) and int(sim._players[seat].hp) > int(sim._players[actor].hp) and not sim._players[seat].hand.is_empty()


static func _quhu_reach(sim, attacker: int) -> Array[int]:
	var targets: Array[int] = []
	var weapon: String = sim._equipment(attacker, "weapon")
	for p: Dictionary in sim._players:
		if sim._sha_in_range(attacker, int(p.id), weapon):
			targets.append(int(p.id))
	return targets


static func _draw_gap(sim, seat: int) -> int:
	var p: Dictionary = sim._players[seat]
	return maxi(0, mini(5, int(p.max_hp)) - int(p.hand.size()))


static func _new(sim, actor: int, skill: String, start: String, extra: Dictionary = {}) -> void:
	var info := {"source": actor, "target": -1, "effect": skill, "step": start}
	info.merge(extra, true)
	sim._new_frame(FRAME, info)


static func _open(sim, f: Dictionary, opts: Array[Dictionary], seat: int, cancel := true) -> void:
	if cancel:
		opts.append(sim._opt("pass"))
	sim._open("wei_" + f.step, seat, opts, f)


static func _hand_targets(sim, actor: int) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for p: Dictionary in sim._players:
		if int(p.id) != actor and sim._present(int(p.id)) and not p.hand.is_empty():
			opts.append(sim._opt("wei_target", -1, int(p.id), "qiaobian", "qiaobian"))
	return opts


# QiaoBian.lua:211–358 tests both directions for a pair. Never treat a
# placement as use or recast; allow an existing Lightning to change seats.
static func _push_moves(sim, moves: Array[Dictionary], left: int, right: int, skill: String) -> void:
	var from: Dictionary = sim._players[left]
	var to: Dictionary = sim._players[right]
	for slot: String in sim._equip_slots():
		var id := int(from[slot])
		if id >= 0 and int(to[slot]) < 0 and not sim._native_area_closed(right, slot):
			var op: Dictionary = sim._opt("wei_move_field", id, right, sim._cards[id].type, skill)
			op.from = left
			op.zone = slot
			moves.append(op)
	for pending: Dictionary in from.judgment:
		var kind: String = sim._pending_effect(pending)
		if not sim._has_judgment(to, kind) and not sim._native_area_closed(right, "judgment"):
			var op: Dictionary = sim._opt("wei_move_field", int(pending.id), right, kind, skill)
			op.from = left
			op.zone = "judgment"
			moves.append(op)


static func _moves(sim, a: int, b: int, skill := "qiaobian") -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	if a != b and sim._present(a) and sim._present(b):
		_push_moves(sim, opts, a, b, skill)
		_push_moves(sim, opts, b, a, skill)
	return opts


static func _field_peers(sim, seat: int) -> Array[int]:
	var peers: Array[int] = []
	for p: Dictionary in sim._players:
		var other := int(p.id)
		if seat != other and not _moves(sim, seat, other).is_empty():
			peers.append(other)
	return peers


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	var opts: Array[Dictionary] = []
	match f.step:
		"qiao_pay":
			for card: int in sim._players[actor].hand:
				opts.append(sim._opt("discard", card, -1, f.effect, f.effect))
			_open(sim, f, opts, actor)
			sim._choice.skip_phase = f.phase
		"qiao_hands":
			opts = _hand_targets(sim, actor)
			if f.picked.size() == 2:
				opts = opts.filter(func(op: Dictionary) -> bool: return op.target in f.picked)
			if not f.picked.is_empty():
				opts.append(sim._opt("wei_qiao_commit", -1, -1, f.effect, f.effect))
			_open(sim, f, opts, actor)
			sim._choice.selected_targets = f.picked.duplicate()
		"qiao_first":
			for p: Dictionary in sim._players:
				if not _field_peers(sim, int(p.id)).is_empty():
					opts.append(sim._opt("wei_target", -1, int(p.id), f.effect, f.effect))
			if opts.is_empty():
				sim._frames.pop_back()
			else:
				_open(sim, f, opts, actor)
		"qiao_second":
			for target: int in _field_peers(sim, peer):
				opts.append(sim._opt("wei_target", -1, target, f.effect, f.effect))
			_open(sim, f, opts, actor)
			sim._choice.selected_targets = [peer]
		"qiao_board":
			_open(sim, f, _moves(sim, peer, int(f.second)), actor)
			sim._choice.field_seats = [peer, int(f.second)]
		"quhu_peer":
			for p: Dictionary in sim._players:
				if _can_compare(sim, actor, int(p.id)):
					opts.append(sim._opt("wei_target", -1, int(p.id), f.effect, f.effect))
			_open(sim, f, opts, actor)
		"pindian_first", "pindian_second":
			var seat := actor if f.step == "pindian_first" else peer
			for card: int in sim._players[seat].hand:
				opts.append(sim._opt("wei_pindian_lock", card, -1, f.effect, f.effect))
			_open(sim, f, opts, seat, seat == actor)
		"quhu_hit":
			for target: int in _quhu_reach(sim, peer):
				opts.append(sim._opt("wei_target", -1, target, f.effect, f.effect))
			if opts.is_empty():
				sim._frames.pop_back()
			else:
				_open(sim, f, opts, actor, false)
		"jieming":
			var draws := {}
			for p: Dictionary in sim._players:
				if sim._present(int(p.id)):
					opts.append(sim._opt("wei_target", -1, int(p.id), f.effect, f.effect))
					draws[int(p.id)] = _draw_gap(sim, int(p.id))
			_open(sim, f, opts, actor)
			sim._choice.draw_counts = draws
		"fangzhu":
			for p: Dictionary in sim._players:
				if int(p.id) != actor and sim._present(int(p.id)):
					opts.append(sim._opt("wei_target", -1, int(p.id), f.effect, f.effect))
			_open(sim, f, opts, actor)
			sim._choice.amount = int(sim._players[actor].max_hp) - int(sim._players[actor].hp)
		"xingshang":
			opts.append(sim._opt("invoke", -1, peer, f.effect, f.effect))
			_open(sim, f, opts, actor)
			sim._choice.amount = _estate_held(sim, peer).size()


static func _skip(sim, f: Dictionary, actor: int, id: int) -> void:
	sim._practice_trigger(actor, "qiaobian")
	sim._discard_held(actor, id, "qiaobian")
	sim._emit("phase_skipped", {"actor": actor, "phase": f.phase, "card": "qiaobian"})
	if f.phase == "draw":
		sim._enter_play_or_discard()
		if not _hand_targets(sim, actor).is_empty():
			f.step = "qiao_hands"
			f.picked = []
			return
	else:
		sim._advance_phase(AFTER_SKIP[f.phase])
		if f.phase == "play":
			f.step = "qiao_first"
			return
	sim._frames.pop_back()


static func _move_field(sim, actor: int, op: Dictionary) -> void:
	var id := int(op.card)
	var origin := int(op.from)
	var dest := int(op.target)
	var face: Dictionary
	var lost_lion := false
	if op.zone == "judgment":
		var entry: Dictionary = sim._detach_judgment(origin, id)
		assert(not entry.is_empty())
		sim._players[dest].judgment.append(entry)
		sim._settle_shown_material(id, &"judge", dest)
		face = sim._judgment_face(id, op.effective)
	else:
		# Like a direct Ox transfer, the object and its cargo stay together.
		if op.zone == "treasure" and sim._ox_cargo.has(id):
			sim._players[origin].treasure = -1
			sim._native_note_card_loss(origin)
			sim._native_sp_board_equip_move(origin, false)
		else:
			lost_lion = sim._take(origin, id)
		sim._players[dest][op.zone] = id
		sim._native_sp_board_equip_move(dest, true)
		sim._settle_shown_material(id, &"equip", dest)
		face = sim._public_card(id)
	sim._emit("wei_field_moved" if op.skill in ["qiaobian", "jie_wei"] else "wu_field_moved",
		{"actor": actor, "source": origin, "target": dest, "zone": op.zone, "skill": op.skill, "shown": face})
	if lost_lion:
		sim._heal(origin, origin, "baiyin")


static func _compare(sim, f: Dictionary, second: int) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	var first := int(f.first)
	# Remove both together. No early discard or hand count change; normal
	# public view never contains the first locked card or the rival options.
	sim._take(actor, first)
	sim._take(peer, second)
	sim._discard.append_array([first, second])
	var rank_a := int(sim._cards[first].rank)
	var rank_b := int(sim._cards[second].rank)
	var winner := actor if rank_a > rank_b else (peer if rank_b > rank_a else -1)
	sim._emit("wei_pindian", {"actor": actor, "target": peer, "skill": "quhu", "winner": winner,
		"cards": [sim._public_card(first), sim._public_card(second)]})
	if winner == actor:
		f.step = "quhu_hit"
	else:
		sim._frames.pop_back()
		_damage(sim, peer, actor)


static func _damage(sim, source: int, target: int) -> void:
	sim._new_frame("damage", {"source": source, "target": target, "effect": "quhu", "material": -1})


static func _claim(sim, actor: int, victim: int) -> void:
	var hand_count: int = sim._players[victim].hand.size()
	var equipment: Array[Dictionary] = []
	var held := _estate_held(sim, victim)
	sim._practice_trigger(actor, "xingshang")
	for i: int in held.size():
		var id := held[i]
		sim._take(victim, id)
		sim._players[actor].hand.append(id)
		if i >= hand_count:
			equipment.append(sim._public_card(id))
	sim._emit("wei_estate_taken", {"actor": actor, "target": victim, "skill": "xingshang",
		"amount": held.size(), "hand_count": hand_count, "equipment": equipment})


static func apply(sim, kind: String, seat: int, op: Dictionary, f: Dictionary) -> void:
	var take: bool = op.action != "pass"
	var target := int(op.target)
	if kind == "wei_xingshang":
		if take:
			_claim(sim, seat, int(f.target))
		sim._frames.pop_back()
		sim._finish_death(int(f.killer), int(f.target), String(f.reason))
		return
	if not take:
		sim._frames.pop_back()
		return
	match kind:
		"wei_qiao_pay":
			_skip(sim, f, seat, int(op.card))
		"wei_qiao_hands":
			if op.action == "wei_qiao_commit":
				for other: int in f.picked:
					sim._snatch_card(seat, other, {"action": "hidden", "card": -1}, "qiaobian")
				sim._frames.pop_back()
			elif f.picked.has(target):
				f.picked.erase(target)
			else:
				f.picked.append(target)
		"wei_qiao_first":
			f.target = target
			f.step = "qiao_second"
		"wei_qiao_second":
			f.second = target
			f.step = "qiao_board"
		"wei_qiao_board":
			_move_field(sim, seat, op)
			sim._frames.pop_back()
		"wei_quhu_peer":
			f.target = target
			f.step = "pindian_first"
		"wei_pindian_first":
			sim._practice_trigger(seat, "quhu")
			sim._wei.quhu = true
			f.first = int(op.card)
			f.step = "pindian_second"
		"wei_pindian_second":
			_compare(sim, f, int(op.card))
		"wei_quhu_hit":
			sim._frames.pop_back()
			_damage(sim, int(f.target), target)
		"wei_jieming":
			sim._practice_trigger(seat, "jieming")
			sim._draw(target, _draw_gap(sim, target))
			sim._frames.pop_back()
		"wei_fangzhu":
			sim._practice_trigger(seat, "fangzhu")
			var p: Dictionary = sim._players[target]
			p.wei_turned = not bool(p.wei_turned)
			sim._emit("turn_over", {"actor": target, "source": seat, "face_down": p.wei_turned, "reason": "fangzhu"})
			sim._draw(target, int(sim._players[seat].max_hp) - int(sim._players[seat].hp))
			sim._frames.pop_back()
