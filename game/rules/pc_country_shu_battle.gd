extends RefCounted
## Declaration, answer and damage windows for PC Model 47 Shu generals.
## Use the kernel's physical material, real judgments and revision-bound choices.

const D := preload("res://content/pc_country_practice.gd")
const C := preload("res://content/identity_catalog.gd")
const FRAME := "shu_battle"
const JUDGE := "shu_tieqi"
const PINDIAN := ["shu_lieren_first", "shu_lieren_second"]
const DECISIONS := [
	"shu_strike", "shu_tieqi_slot", "shu_tieqi_pay", "shu_longdan_hurt", "shu_longdan_heal",
	"shu_niepan", "shu_kongcheng", "shu_xiangle_reveal", "shu_xiangle_pay",
	"shu_lieren_first", "shu_lieren_second", "shu_lieren_take", "shu_nanman",
]


static func enabled(sim) -> bool:
	return D.has_shu(sim._practice_ruleset)


static func known(sim, seat: int, skill: String) -> bool:
	var p: Dictionary = sim._players[seat]
	for i in 2:
		if (int(p.gz_revealed) & (1 << i)) and skill in D.hero_for(p.gz_pair[i]).skills:
			return true
	return false


static func no_range(sim, actor: int, id: int, skill: String) -> bool:
	return enabled(sim) and sim._cards[id].suit == "diamond" and (skill == "wusheng"
		or (sim._has_skill(actor, "wusheng") and known(sim, actor, "wusheng")))


static func append_conversion(sim, variants: Array, actor: int, id: int) -> void:
	var card: Dictionary = sim._cards[id]
	if not sim._players[actor].hand.has(id):
		return
	if card.type != "tiesuo" and card.suit == "club" and sim._has_skill(actor, "lianhuan"):
		variants.append(["tiesuo", "lianhuan"])
	if card.type != "huogong" and C.is_red(card.suit) and sim._has_skill(actor, "huoji"):
		variants.append(["huogong", "huoji"])


static func _invoke(sim, skill: String, peer := -1) -> Dictionary:
	return sim._opt("invoke", -1, peer, skill, skill)


static func _open(sim, kind: String, seat: int, opts: Array[Dictionary], f: Dictionary, cancel := true) -> void:
	if cancel:
		opts.append(sim._opt("pass"))
	sim._open(kind, seat, opts, f)


# State belongs to a target occurrence, not just a seat: Liuli can make
# a multi-target Sha hit the same seat twice.
static func _hit(f: Dictionary, ordinal: int) -> Dictionary:
	if not f.has("shu_hits"):
		f.shu_hits = {}
	if not f.shu_hits.has(ordinal):
		f.shu_hits[ordinal] = {}
	return f.shu_hits[ordinal]


static func current_hit(f: Dictionary) -> Dictionary:
	return f.get("shu_hits", {}).get(int(f.get("index", 0)) - 1, {})


static func no_answer(f: Dictionary) -> bool:
	var hit := current_hit(f)
	return hit.get("tieqi_no_dodge", false) or hit.get("liegong", false)


static func offer_strike(sim, f: Dictionary, ordinal: int, target: int) -> bool:
	var actor := int(f.source)
	if not sim._present(actor) or not sim._present(target):
		return false
	var hit := _hit(f, ordinal)
	if hit.get("strikes_done", false):
		return false
	var opts: Array[Dictionary] = []
	if not hit.get("tieqi_tried", false) and sim._has_skill(actor, "tieqi") and not (sim._deck.is_empty() and sim._discard.is_empty()):
		opts.append(_invoke(sim, "tieqi", target))
	var p: Dictionary = sim._players[actor]
	var n: int = sim._players[target].hand.size()
	var low := n >= int(p.hp)
	var high: bool = n <= sim._attack_reach(actor, sim._equipment(actor, "weapon"))
	# globleText.lua:2506 defines 乘势 as meeting every branch trigger.
	if actor == sim._active and sim._phase == "play" and not hit.get("liegong_tried", false) and (low or high) and sim._has_skill(actor, "liegong"):
		opts.append(_invoke(sim, "liegong", target))
	if opts.is_empty():
		return false
	f.target = target
	_open(sim, "shu_strike", actor, opts, f)
	if opts.any(func(op: Dictionary) -> bool: return op.skill == "liegong"):
		sim._choice.charged = low and high
	return true


static func offer_sha_guard(sim, f: Dictionary) -> bool:
	var hit := _hit(f, int(f.index) - 1)
	if _empty_guard(sim, f, hit):
		return true
	var target := int(f.target)
	if hit.get("xiangle_checked", false) or not sim._has_skill(target, "xiangle"):
		return false
	hit.xiangle_checked = true
	if not known(sim, target, "xiangle"):
		_open(sim, "shu_xiangle_reveal", target, [_invoke(sim, "xiangle")], f)
	else:
		_xiangle_pay(sim, f)
	return true


static func offer_duel_guard(sim, f: Dictionary) -> bool:
	return _empty_guard(sim, f, f)


static func _empty_guard(sim, f: Dictionary, state: Dictionary) -> bool:
	var target := int(f.target)
	if state.get("kongcheng_checked", false) or not sim._players[target].hand.is_empty() or not sim._has_skill(target, "kongcheng"):
		return false
	state.kongcheng_checked = true
	if known(sim, target, "kongcheng"):
		_cancel(sim, f, target, "kongcheng", true)
	else:
		_open(sim, "shu_kongcheng", target, [_invoke(sim, "kongcheng")], f)
	return true


static func _cancel(sim, f: Dictionary, actor: int, skill: String, trigger: bool) -> void:
	if trigger:
		sim._practice_trigger(actor, skill)
	sim._emit("card_ineffective", {"actor": f.source, "target": actor, "card": f.effect, "skill": skill})
	f.step = sim._after_card_target(f)


static func _xiangle_pay(sim, f: Dictionary) -> void:
	var target := int(f.target)
	var actor := int(f.source)
	sim._practice_trigger(target, "xiangle")
	var opts: Array[Dictionary] = []
	for id: int in sim._players[actor].hand:
		if C.definition(sim._cards[id].type).kind == "basic":
			opts.append(sim._opt("discard", id, -1, "sha", "xiangle"))
	if opts.is_empty():
		_cancel(sim, f, target, "xiangle", false)
	else:
		_open(sim, "shu_xiangle_pay", actor, opts, f)


static func finish_judge(sim, f: Dictionary, face: int, taken: bool) -> void:
	if face < 0:
		sim._frames.pop_back()
		return
	f.suit = String(sim._cards[face].suit)
	if not taken:
		sim._discard.append(face)
		sim._settle_shown_material(face, &"discard")
	sim._emit("judge", {"actor": f.source, "target": f.target, "effect": "tieqi", "shown": sim._public_card(face),
		"effective": true, "taken": taken})
	f.step = "tieqi_slot"


static func _seal(sim, f: Dictionary, bit: int) -> void:
	var target := int(f.target)
	var p: Dictionary = sim._players[target]
	p.shu_sealed = int(p.get("shu_sealed", 0)) | bit
	sim._emit("skill_seal", {"actor": f.source, "target": target, "mask": p.shu_sealed, "skill": "tieqi"})


static func clear_seals(sim) -> void:
	for p: Dictionary in sim._players:
		if int(p.get("shu_sealed", 0)) != 0:
			p.erase("shu_sealed")
			sim._emit("skill_unseal", {"actor": p.id, "target": p.id, "skill": "tieqi"})


static func _tieqi_finish(sim, f: Dictionary, paid: bool) -> void:
	sim._frames.pop_back()
	var card: Dictionary = sim._frames.back()
	var hit := _hit(card, int(f.ordinal))
	hit.tieqi_no_dodge = not paid
	sim._emit("shu_shan_gate", {"actor": f.source, "target": f.target, "paid": paid, "suit": f.suit, "skill": "tieqi"})


static func stage_dodge(sim, f: Dictionary) -> bool:
	var offense: bool = f.get("shu_longdan_cast", false) and sim._present(int(f.source))
	var defense: bool = f.get("shu_longdan_guard", false) and sim._present(int(f.target))
	if not offense and not defense:
		return false
	f.step = "shu_dodge_done"
	# Resolve from the current turn seat in play order, not dictionary order.
	var prompts := []
	if offense:
		prompts.append({"seat": f.source, "step": "longdan_hurt"})
	if defense:
		prompts.append({"seat": f.target, "step": "longdan_heal"})
	var origin: int = sim._active
	var n: int = sim._seat_count
	prompts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return posmod(int(a.seat) - origin, n) < posmod(int(b.seat) - origin, n))
	prompts.reverse()
	for item: Dictionary in prompts:
		sim._new_frame(FRAME, {"source": item.seat, "target": f.target if item.step == "longdan_hurt" else f.source,
			"effect": "longdan", "step": item.step})
	return true


static func offer_rebirth(sim, f: Dictionary) -> bool:
	var seat := int(f.target)
	if f.get("shu_niepan_asked", false) or sim._players[seat].get("shu_revived", false) or not sim._has_skill(seat, "niepan"):
		return false
	f.shu_niepan_asked = true
	_open(sim, "shu_niepan", seat, [_invoke(sim, "niepan")], f)
	return true


static func _rebirth(sim, seat: int) -> void:
	var p: Dictionary = sim._players[seat]
	p.shu_revived = true
	sim._practice_trigger(seat, "niepan")
	# All zones at once; armor-loss promises still use the existing rules.
	for id: int in sim._owned_cards(seat):
		sim._discard_held(seat, id, "niepan")
	for pending: Dictionary in p.judgment.duplicate():
		sim._remove_judgment(seat, int(pending.id), "niepan")
	sim._set_linked(seat, false, "niepan")
	if p.wei_turned:
		p.wei_turned = false
		sim._emit("turn_over", {"actor": seat, "face_down": false, "reason": "niepan"})
	sim._draw(seat, 3)
	var restored := mini(int(p.max_hp), 3)
	var amount := restored - int(p.hp)
	if amount > 0:
		p.hp = restored
		sim._emit("heal", {"actor": seat, "target": seat, "amount": amount, "card": "niepan"})


static func prepare_nanman(sim, f: Dictionary) -> bool:
	if f.effect != "nanman":
		return false
	var cursor := int(f.get("shu_huoshou_cursor", 0))
	while cursor < sim._seat_count:
		var seat: int = (sim._active + cursor) % sim._seat_count
		cursor += 1
		f.shu_huoshou_cursor = cursor
		if seat == int(f.source) or not sim._has_skill(seat, "huoshou"):
			continue
		if known(sim, seat, "huoshou"):
			_huoshou(sim, f, seat)
		else:
			_open(sim, "shu_nanman", seat, [_invoke(sim, "huoshou")], f)
		return true
	return false


static func _huoshou(sim, f: Dictionary, actor: int) -> void:
	f.shu_damage_source = actor
	sim._practice_trigger(actor, "huoshou")
	sim._emit("shu_damage_source", {"actor": actor, "source": f.source, "card": "nanman"})


static func nanman_guard(sim, f: Dictionary) -> bool:
	if f.effect != "nanman":
		return false
	var target := int(f.target)
	for skill in ["huoshou", "juxiang"]:
		if not sim._has_skill(target, skill):
			continue
		if known(sim, target, skill):
			_cancel(sim, f, target, skill, true)
		else:
			_open(sim, "shu_nanman", target, [_invoke(sim, skill)], f)
		return true
	return false


static func end_nanman(sim, f: Dictionary) -> bool:
	var id := int(f.material)
	if f.effect != "nanman" or not sim._ordering.has(id):
		return false
	var cursor := int(f.get("shu_juxiang_cursor", 0))
	while cursor < sim._seat_count:
		var seat: int = (sim._active + cursor) % sim._seat_count
		cursor += 1
		f.shu_juxiang_cursor = cursor
		if seat == int(f.source) or not sim._has_skill(seat, "juxiang"):
			continue
		if known(sim, seat, "juxiang"):
			_juxiang(sim, seat, id)
		else:
			_open(sim, "shu_nanman", seat, [_invoke(sim, "juxiang")], f)
		return true
	return false


static func _juxiang(sim, actor: int, id: int) -> void:
	sim._practice_trigger(actor, "juxiang")
	sim._ordering.erase(id)
	sim._players[actor].hand.append(id)
	sim._settle_shown_material(id, &"take", actor)
	sim._emit("skill_taken", {"actor": actor, "skill": "juxiang", "amount": 1, "zone": "stack", "shown": sim._public_card(id)})


static func offer_lieren(sim, damage: Dictionary) -> bool:
	var actor := int(damage.source)
	var target := int(damage.target)
	if (not damage.get("direct_sha", false) or damage.get("shu_lieren_checked", false)
			or actor == target or not sim._present(target) or not sim._has_skill(actor, "lieren")):
		return false
	damage.shu_lieren_checked = true
	if sim._players[actor].hand.is_empty() or sim._players[target].hand.is_empty():
		return false
	sim._new_frame(FRAME, {"source": actor, "target": target, "effect": "lieren", "step": "lieren_first"})
	return true


static func project(sim, view: Dictionary, viewer: int) -> void:
	if sim._frames.is_empty():
		return
	var f: Dictionary = sim._frames.back()
	if f.kind == FRAME and (f.step == "lieren_second" or (f.step == "lieren_first" and viewer == int(f.source))):
		view.pindian = {"actor": f.source, "target": f.target, "skill": "lieren", "locked": f.step == "lieren_second"}


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var peer := int(f.target)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"tieqi_slot":
			var bits := int(sim._players[peer].gz_revealed)
			if bits == 3:
				for bit in [1, 2]:
					var op: Dictionary = sim._opt("shu_seal_slot", -1, peer, "tieqi", "tieqi")
					op.slot = bit
					op.id += ":%d" % bit
					opts.append(op)
				_open(sim, "shu_tieqi_slot", actor, opts, f, false)
			else:
				if bits != 0:
					_seal(sim, f, bits)
				f.step = "tieqi_pay"
		"tieqi_pay":
			for id: int in sim._owned_cards(peer):
				if sim._cards[id].suit == f.suit:
					opts.append(sim._opt("discard", id, -1, "tieqi", "tieqi"))
			if opts.is_empty():
				_tieqi_finish(sim, f, false)
			else:
				_open(sim, "shu_tieqi_pay", peer, opts, f)
				sim._choice.suit = f.suit
		"longdan_hurt", "longdan_heal":
			if sim._present(actor):
				# GuoLongDan.lua:127–143. The damage selector only excludes
				# the original Sha target. The heal selector additionally excludes the skill owner.
				for next in sim._seat_count:
					if next != peer and sim._present(next) and (f.step != "longdan_heal" or (next != actor and sim._can_recover(next))):
						opts.append(sim._opt("shu_target", -1, next, "longdan", "longdan"))
			if opts.is_empty():
				sim._frames.pop_back()
			else:
				_open(sim, "shu_" + f.step, actor, opts, f)
		"lieren_first", "lieren_second":
			var seat := actor if f.step == "lieren_first" else peer
			for id: int in sim._players[seat].hand:
				opts.append(sim._opt("wei_pindian_lock", id, -1, "lieren", "lieren"))
			_open(sim, "shu_" + f.step, seat, opts, f, seat == actor)
		"lieren_take":
			opts = sim._zone_choices(peer, false)
			if opts.is_empty():
				sim._frames.pop_back()
			else:
				_open(sim, "shu_lieren_take", actor, opts, f, false)


static func apply(sim, kind: String, actor: int, op: Dictionary, f: Dictionary) -> void:
	var used: bool = op.action != "pass"
	var id := int(op.card)
	match kind:
		"shu_strike":
			var ordinal := int(f.declare_index)
			var hit := _hit(f, ordinal)
			if not used:
				hit.strikes_done = true
			elif op.skill == "tieqi":
				hit.tieqi_tried = true
				sim._practice_trigger(actor, "tieqi")
				sim._new_frame(FRAME, {"source": actor, "target": f.target, "ordinal": ordinal, "effect": "tieqi"})
				sim._begin_variant_judge(actor, JUDGE)
			else:
				hit.liegong_tried = true
				hit.liegong = true
				var p: Dictionary = sim._players[actor]
				var n: int = sim._players[int(f.target)].hand.size()
				hit.liegong_bonus = n >= int(p.hp) and n <= sim._attack_reach(actor, sim._equipment(actor, "weapon"))
				sim._practice_trigger(actor, "liegong")
				sim._emit("shu_shan_gate", {"actor": actor, "target": f.target, "paid": false, "skill": "liegong", "bonus": hit.liegong_bonus})
		"shu_tieqi_slot":
			_seal(sim, f, int(op.slot))
			f.step = "tieqi_pay"
		"shu_tieqi_pay":
			if used:
				sim._discard_held(actor, id, "tieqi")
			_tieqi_finish(sim, f, used)
		"shu_longdan_hurt", "shu_longdan_heal":
			sim._frames.pop_back()
			if used:
				var next := int(op.target)
				sim._emit("shu_longdan_followup", {"actor": actor, "target": next, "heal": kind == "shu_longdan_heal"})
				if kind == "shu_longdan_heal":
					sim._heal(actor, next, "longdan")
				else:
					sim._new_frame("damage", {"source": actor, "target": next, "effect": "longdan", "material": -1})
		"shu_niepan":
			if used:
				_rebirth(sim, actor)
		"shu_kongcheng":
			if used:
				_cancel(sim, f, actor, "kongcheng", true)
		"shu_xiangle_reveal":
			if used:
				_xiangle_pay(sim, f)
		"shu_xiangle_pay":
			if used:
				sim._discard_held(actor, id, "xiangle")
			else:
				_cancel(sim, f, int(f.target), "xiangle", false)
		"shu_nanman":
			if f.step == "next_target":
				if used:
					_cancel(sim, f, actor, String(op.skill), true)
				else:
					sim._begin_counter(f)
			elif used:
				if f.step == "finish":
					_juxiang(sim, actor, int(f.material))
				else:
					_huoshou(sim, f, actor)
		"shu_lieren_first":
			if not used:
				sim._frames.pop_back()
			else:
				sim._practice_trigger(actor, "lieren")
				f.first = id
				f.step = "lieren_second"
		"shu_lieren_second":
			var first := int(f.first)
			var source := int(f.source)
			sim._take(source, first)
			sim._take(actor, id)
			sim._discard.append_array([first, id])
			var high := int(sim._cards[first].rank)
			var low := int(sim._cards[id].rank)
			var winner := source if high > low else (actor if low > high else -1)
			sim._emit("shu_pindian", {"actor": source, "target": actor, "skill": "lieren", "winner": winner,
				"cards": [sim._public_card(first), sim._public_card(id)]})
			if winner == source:
				f.step = "lieren_take"
			else:
				sim._frames.pop_back()
		"shu_lieren_take":
			sim._snatch_card(actor, int(f.target), op, "lieren")
			sim._frames.pop_back()
