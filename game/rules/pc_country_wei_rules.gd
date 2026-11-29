extends RefCounted
## Phase and damage hooks for the 4.6.1.0 Model 47 Wei cohort. Frames
## own every multi-step choice; a declined offer does not expose an out-of-play general.

const C := preload("res://content/identity_catalog.gd")
const D := preload("res://content/pc_country_practice.gd")
const FRAME := "wei_skill"
const DAMAGE_SKILLS := ["ganglie", "yiji"]
const DECISIONS := [
	"wei_tuxi", "wei_luoyi", "wei_shensu", "wei_qiangxi_cost", "wei_qiangxi_target",
	"wei_jushou", "wei_jushou_pay", "wei_xiaoguo", "wei_xiaoguo_reply",
	"wei_ganglie", "wei_ganglie_reply", "wei_ganglie_pay", "wei_tiandu",
	"wei_yiji", "wei_yiji_give",
]


static func enabled(sim) -> bool:
	return D.has_wei(sim._practice_ruleset)


static func prepare(sim, actor: int) -> bool:
	sim._wei = {"judge_asked": false, "draw_asked": false, "draw_done": false,
		"play_asked": false, "jushou_asked": false, "end_cursor": 1,
		"draw_less": 0, "luoyi": false, "qiangxi": false, "skip_turn": false}
	if D.has_wei_completion(sim._practice_ruleset):
		sim._wei.qiao_seen = []
		sim._wei.quhu = false
	if not bool(sim._players[actor].wei_turned):
		return false
	sim._players[actor].wei_turned = false
	sim._wei.skip_turn = true
	sim._emit("turn_over", {"actor": actor, "face_down": false, "reason": "turn"})
	sim._emit("turn_skipped", {"actor": actor})
	sim._advance_phase("end")
	return true


static func _open(sim, kind: String, seat: int, opts: Array[Dictionary], f: Dictionary, can_pass := true) -> void:
	if can_pass:
		opts.append(sim._opt("pass"))
	sim._open(kind, seat, opts, f)


static func _invoke(sim, kind: String, seat: int, skill: String, f: Dictionary) -> void:
	_open(sim, kind, seat, [sim._opt("invoke", -1, -1, skill, skill)], f)


static func _frame(sim, actor: int, skill: String, stage: String, extra: Dictionary = {}) -> void:
	var data := {"source": actor, "target": -1, "effect": skill, "step": stage}
	data.merge(extra, true)
	sim._new_frame(FRAME, data)


static func before_sha_skip(sim, actor: int, judge: bool) -> bool:
	var flag := "judge_asked" if judge else "play_asked"
	if sim._wei[flag]:
		return false
	sim._wei[flag] = true
	if not sim._has_skill(actor, "shensu"):
		return false
	_frame(sim, actor, "shensu", "shensu", {"skip": "judge" if judge else "play"})
	return true


static func before_draw(sim, actor: int, amount: int) -> bool:
	if sim._wei.draw_asked:
		return false
	sim._wei.draw_asked = true
	if (amount <= 0 or not sim._has_skill(actor, "tuxi")
			or not sim._players.any(func(p: Dictionary) -> bool:
				return p.id != actor and p.alive and not p.hand.is_empty())):
		return false
	_frame(sim, actor, "tuxi", "tuxi", {"quota": amount, "picked": []})
	return true


static func draw(sim, actor: int, amount: int) -> bool:
	if before_draw(sim, actor, amount):
		return true
	if not sim._wei.draw_done:
		sim._wei.draw_done = true
		sim._draw(actor, maxi(0, amount - int(sim._wei.draw_less)))
		if sim._has_skill(actor, "luoyi") and not sim._owned_cards(actor).is_empty():
			_frame(sim, actor, "luoyi", "luoyi")
			return true
	return false


static func luoyi_damage(sim, f: Dictionary) -> void:
	# Applied to the declared card hit, before armor and before a chain
	# branch inherits the actual damage. Retaliation in another's duel is not yours.
	var source := int(f.source)
	if (sim._wei.luoyi and source == sim._active and source != int(f.target) and not f.has("chain_from")
			and (f.effect == "sha" or (f.effect == "juedou" and int(f.get("wei_card_source", -1)) == source))):
		f.amount = int(f.get("amount", 1)) + 1
		f.wei_luoyi = true


static func end(sim, actor: int) -> bool:
	if sim._wei.skip_turn or not sim._present(actor):
		return false
	if not sim._wei.jushou_asked:
		sim._wei.jushou_asked = true
		if sim._has_skill(actor, "jushou"):
			# GuoJuShou's trigger packet supplies a fixed X *before* the
			# player accepts. Count only already public live identities.
			var camps := {}
			for p: Dictionary in sim._players:
				if p.alive and not p.role.is_empty():
					camps[p.role] = true
			_frame(sim, actor, "jushou", "jushou", {"number": camps.size()})
			return true
	while int(sim._wei.end_cursor) < sim._seat_count:
		var seat := (actor + int(sim._wei.end_cursor)) % int(sim._seat_count)
		sim._wei.end_cursor += 1
		if sim._has_skill(seat, "xiaoguo") and _basic_costs(sim, seat).size() > 0:
			_frame(sim, seat, "xiaoguo", "xiaoguo", {"target": actor})
			return true
	return false


static func _basic_costs(sim, seat: int) -> Array:
	return sim._players[seat].hand.filter(func(id: int) -> bool: return C.definition(sim._cards[id].type).kind == "basic")


static func _equip_kind(sim, id: int) -> String:
	var kind := String(C.definition(sim._cards[id].type).kind)
	return kind if kind in sim._equip_slots() else ""


static func _qiangxi_targets(sim, seat: int, material: int) -> Array[int]:
	var weapon: String = sim._equipment(seat, "weapon") if material < 0 or int(sim._players[seat].weapon) != material else ""
	var targets: Array[int] = []
	for p: Dictionary in sim._players:
		var target := int(p.id)
		if sim._sha_in_range(seat, target, weapon):
			targets.append(target)
	return targets


static func append_play(sim, opts: Array[Dictionary], actor: int) -> void:
	if (not sim._wei.qiangxi and sim._has_skill(actor, "qiangxi")
			and not _qiangxi_targets(sim, actor, -1).is_empty()):
		opts.append(sim._opt("wei_start_qiangxi", -1, -1, "qiangxi", "qiangxi"))


static func begin_qiangxi(sim, actor: int) -> void:
	_frame(sim, actor, "qiangxi", "qiangxi_cost")


static func can_damage_skill(sim, f: Dictionary, actor: int, skill: String) -> bool:
	if not enabled(sim) or not sim._has_skill(actor, skill):
		return false
	if skill == "ganglie":
		return int(f.source) >= 0 and sim._present(int(f.source)) and sim._deck.size() + sim._discard.size() > 0
	return skill == "yiji" and sim._deck.size() + sim._discard.size() > 0


static func open_damage_skill(sim, f: Dictionary, actor: int, skill: String) -> void:
	_frame(sim, actor, skill, skill, {"target": int(f.source)})


static func offer_tiandu(sim, judge: Dictionary, face: int) -> bool:
	if (not enabled(sim) or face < 0 or judge.get("wei_tiandu_asked", false)
			or not sim._has_skill(int(judge.target), "tiandu")):
		return false
	judge.wei_tiandu_asked = true
	_invoke(sim, "wei_tiandu", int(judge.target), "tiandu", judge)
	sim._choice.shown = sim._public_card(face)
	return true


static func ganglie_judged(sim, f: Dictionary, face: int, taken: bool) -> void:
	if face >= 0:
		if not taken:
			sim._discard.append(face)
		sim._emit("judge", {"actor": f.source, "shown": sim._public_card(face), "effect": "ganglie",
			"red": C.is_red(sim._cards[face].suit), "effective": sim._cards[face].suit != "heart"})
	f.step = "ganglie_reply" if face >= 0 and sim._cards[face].suit != "heart" and sim._present(int(f.target)) else "finish"


static func _damage(sim, actor: int, seat: int, skill: String) -> void:
	sim._new_frame("damage", {"source": actor, "target": seat, "effect": skill, "material": -1})


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var target := int(f.target)
	var opts: Array[Dictionary] = []
	match f.step:
		"tuxi":
			for p: Dictionary in sim._players:
				if p.id != actor and p.alive and not p.hand.is_empty() and p.id not in f.picked:
					opts.append(sim._opt("wei_target", -1, int(p.id), f.effect, f.effect))
			if not f.picked.is_empty():
				opts.append(sim._opt("wei_commit", -1, -1, f.effect, f.effect))
			_open(sim, "wei_tuxi", actor, opts, f)
			sim._choice.selected_targets = f.picked.duplicate()
			sim._choice.maximum = int(f.quota)
		"luoyi":
			for id: int in sim._owned_cards(actor):
				opts.append(sim._opt("discard", id, -1, f.effect, f.effect))
			_open(sim, "wei_luoyi", actor, opts, f)
		"shensu":
			for p: Dictionary in sim._players:
				if p.id != actor and sim._present(int(p.id)):
					opts.append(sim._opt("wei_target", -1, int(p.id), f.effect, f.effect))
			_open(sim, "wei_shensu", actor, opts, f)
			sim._choice.skip_phase = f.skip
		"qiangxi_cost":
			opts.append(sim._opt("wei_self_damage", -1, -1, f.effect, f.effect))
			for card: int in sim._owned_cards(actor):
				if _equip_kind(sim, card) == "weapon" and not _qiangxi_targets(sim, actor, card).is_empty():
					opts.append(sim._opt("discard", card, -1, f.effect, f.effect))
			_open(sim, "wei_qiangxi_cost", actor, opts, f)
		"qiangxi_target":
			for seat: int in _qiangxi_targets(sim, actor, int(f.cost)):
				opts.append(sim._opt("wei_target", -1, seat, f.effect, f.effect))
			_open(sim, "wei_qiangxi_target", actor, opts, f)
		"qiangxi_hit":
			sim._frames.pop_back()
			if sim._present(target):
				_damage(sim, actor, target, "qiangxi")
		"jushou":
			_invoke(sim, "wei_jushou", actor, "jushou", f)
			sim._choice.amount = f.number
		"jushou_pay":
			for id: int in sim._players[actor].hand:
				var key := "discard" if _equip_kind(sim, id).is_empty() else "wei_equip"
				opts.append(sim._opt(key, id, actor, f.effect, f.effect))
			if opts.is_empty():
				f.step = "jushou_flip"
			else:
				_open(sim, "wei_jushou_pay", actor, opts, f, false)
		"jushou_flip":
			if int(f.number) > 2 and sim._present(actor):
				sim._players[actor].wei_turned = not sim._players[actor].wei_turned
				sim._emit("turn_over", {"actor": actor, "face_down": sim._players[actor].wei_turned, "reason": "jushou"})
			sim._frames.pop_back()
		"xiaoguo":
			for id: int in _basic_costs(sim, actor):
				opts.append(sim._opt("discard", id, -1, f.effect, f.effect))
			_open(sim, "wei_xiaoguo", actor, opts, f)
		"xiaoguo_reply":
			for id: int in sim._owned_cards(target):
				if not _equip_kind(sim, id).is_empty():
					opts.append(sim._opt("discard", id, -1, f.effect, f.effect))
			opts.append(sim._opt("wei_suffer", -1, -1, f.effect, f.effect))
			_open(sim, "wei_xiaoguo_reply", target, opts, f, false)
		"ganglie":
			_invoke(sim, "wei_ganglie", actor, "ganglie", f)
		"ganglie_reply":
			if sim._players[target].hand.size() >= 2:
				opts.append(sim._opt("wei_discard_two", -1, -1, f.effect, f.effect))
			opts.append(sim._opt("wei_suffer", -1, -1, f.effect, f.effect))
			_open(sim, "wei_ganglie_reply", target, opts, f, false)
		"ganglie_pay":
			for id: int in sim._players[target].hand:
				opts.append(sim._opt("discard", id, -1, f.effect, f.effect))
			_open(sim, "wei_ganglie_pay", target, opts, f, false)
			sim._choice.amount = int(f.remaining)
		"yiji":
			_invoke(sim, "wei_yiji", actor, "yiji", f)
		"yiji_give":
			if f.held.is_empty():
				sim._frames.pop_back()
				return
			var materials: Array[Dictionary] = []
			for id: int in f.held:
				materials.append(sim._public_card(id))
				for p: Dictionary in sim._players:
					if p.alive:
						opts.append(sim._opt("wei_give", id, int(p.id), f.effect, f.effect))
			_open(sim, "wei_yiji_give", actor, opts, f, false)
			sim._choice.materials = materials
		_:
			sim._frames.pop_back()


static func _tuxi_commit(sim, actor: int, f: Dictionary) -> void:
	if not f.picked.is_empty():
		sim._practice_trigger(actor, "tuxi")
		sim._wei.draw_less = f.picked.size()
		for target: int in f.picked:
			sim._snatch_card(actor, target, {"action": "hidden", "card": -1}, "tuxi")
	sim._frames.pop_back()


static func apply(sim, kind: String, seat: int, op: Dictionary, f: Dictionary) -> void:
	var id := int(op.card)
	var target := int(f.target)
	var actor := int(f.source)
	if kind == "wei_tiandu":
		if op.action == "invoke":
			var face := int(f.judged)
			sim._practice_trigger(seat, "tiandu")
			sim._ordering.erase(face)
			sim._players[seat].hand.append(face)
			f.wei_tiandu_taken = true
			sim._emit("gain", {"actor": seat, "skill": "tiandu", "amount": 1})
		return
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match kind:
		"wei_tuxi":
			if op.action == "wei_target":
				f.picked.append(int(op.target))
			if op.action == "wei_commit" or f.picked.size() >= int(f.quota):
				_tuxi_commit(sim, seat, f)
		"wei_luoyi":
			sim._practice_trigger(seat, "luoyi")
			sim._discard_held(seat, id, "luoyi")
			sim._wei.luoyi = true
			sim._frames.pop_back()
		"wei_shensu":
			sim._activate_practice_skill(seat, "shensu")
			sim._frames.pop_back()
			var skipped: Array = ["judge", "draw"] if f.skip == "judge" else ["play"]
			for phase: String in skipped:
				sim._emit("phase_skipped", {"actor": seat, "phase": phase, "card": "shensu"})
			sim._advance_phase("play" if f.skip == "judge" else "discard")
			sim._wei_virtual_sha(seat, int(op.target), "shensu")
		"wei_qiangxi_cost":
			f.cost = id
			f.step = "qiangxi_target"
		"wei_qiangxi_target":
			sim._practice_trigger(seat, "qiangxi")
			sim._wei.qiangxi = true
			f.target = int(op.target)
			f.step = "qiangxi_hit"
			if int(f.cost) < 0:
				_damage(sim, seat, seat, "qiangxi")
			else:
				sim._discard_held(seat, int(f.cost), "qiangxi")
		"wei_jushou":
			sim._practice_trigger(seat, "jushou")
			sim._draw(seat, int(f.number))
			f.step = "jushou_pay"
		"wei_jushou_pay":
			f.step = "jushou_flip"
			if op.action == "wei_equip":
				sim._play_card(seat, seat, id, sim._cards[id].type, "")
			else:
				sim._discard_held(seat, id, "jushou")
		"wei_xiaoguo":
			sim._practice_trigger(seat, "xiaoguo")
			sim._discard_held(seat, id, "xiaoguo")
			f.step = "xiaoguo_reply"
		"wei_xiaoguo_reply":
			sim._frames.pop_back()
			if id >= 0:
				sim._discard_held(seat, id, "xiaoguo")
				sim._draw(actor, 1)
			else:
				_damage(sim, actor, target, "xiaoguo")
		"wei_ganglie":
			sim._practice_trigger(seat, "ganglie")
			f.step = "ganglie_wait"
			sim._wei_start_judge(seat)
		"wei_ganglie_reply":
			if op.action == "wei_discard_two":
				f.step = "ganglie_pay"
				f.remaining = 2
			else:
				sim._frames.pop_back()
				_damage(sim, actor, target, "ganglie")
		"wei_ganglie_pay":
			sim._discard_held(seat, id, "ganglie")
			f.remaining -= 1
			if int(f.remaining) == 0:
				sim._frames.pop_back()
		"wei_yiji":
			sim._practice_trigger(seat, "yiji")
			f.held = []
			for _i in 2:
				var material: int = sim._pop_draw()
				if material >= 0:
					if not D.has_shu(sim._practice_ruleset):
						sim._ordering.append(material)
					f.held.append(material)
			if D.has_shu(sim._practice_ruleset):
				f.shu_private = f.held
			f.step = "yiji_give"
		"wei_yiji_give":
			f.held.erase(id)
			sim._ordering.erase(id)
			# Neither private top-deck card is a public material.
			sim._shu_give(seat, int(op.target), [id], "yiji")
