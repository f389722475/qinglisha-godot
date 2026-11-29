
extends RefCounted
## Standard Qun inside the kernel's card, judgment, damage and dying stack.
const S := preload("res://rules/pc_country_qun_state.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "qun_battle"
const JUDGE := ["qun_leiji", "qun_beige"]
const DECISIONS := ["qun_guidao", "qun_jianchu", "qun_jianchu_pick", "qun_weimu", "qun_mingshi", "qun_leiji",
	"qun_luanji_draw", "qun_beige", "qun_beige_discard", "qun_kuangfu", "qun_kuangfu_pick",
	"qun_wansha", "qun_suishi_draw", "qun_suishi_death", "qun_duanchang"]


static func _open(sim, kind: String, f: Dictionary, seat: int, opts: Array[Dictionary], optional := false) -> void:
	if optional:
		opts.append(sim._opt("pass"))
	sim._open(kind, seat, opts, f)


static func _invoke(sim, skill: String, target: int) -> Array[Dictionary]:
	return [sim._opt("invoke", -1, target, skill, skill)]


static func _new(sim, source: int, target: int, stage: String, skill: String, extra := {}) -> void:
	var f := {"source": source, "target": target, "stage": stage, "effect": skill, "material": -1}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func guidao_options(sim, actor: int, judge: Dictionary) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	for id: int in sim._owned_cards(actor):
		if not C.is_red(Wu.suit(sim, actor, id)):
			opts.append(sim._opt("replace", id, int(judge.target), judge.effect, "guidao"))
	return opts


static func offer_jianchu(sim, f: Dictionary, index: int, target: int) -> bool:
	var source := int(f.source)
	if not sim._has_skill(source, "jianchu") or not sim._present(target) or f.get("qun_jianchu_seen", []).has(index):
		return false
	if not f.has("qun_jianchu_seen"):
		f.qun_jianchu_seen = []
	f.qun_jianchu_seen.append(index)
	if S.zone_options(sim, target, "jianchu", true).is_empty():
		return false
	_new(sim, source, target, "jianchu", "jianchu", {"index": index})
	return true


static func jianchu_no_dodge(f: Dictionary) -> bool:
	return int(f.get("index", 0)) - 1 in f.get("qun_no_dodge", [])


static func weimu_candidate(sim, f: Dictionary, target: int) -> bool:
	if target < 0 or f.get("delay_resolution", false) or not sim._has_skill(target, "weimu"):
		return false
	if C.definition(f.effect).kind not in ["trick", "delayed"]:
		return false
	var cards: Array = f.get("materials", [int(f.material)])
	return not cards.is_empty() and cards.all(func(id: int) -> bool: return id >= 0 and not C.is_red(Wu.suit(sim, int(f.source), id)))


static func offer_weimu(sim, f: Dictionary, target: int) -> bool:
	if f.get("qun_weimu_seen", []).has(target) or not weimu_candidate(sim, f, target):
		return false
	if not f.has("qun_weimu_seen"):
		f.qun_weimu_seen = []
	f.qun_weimu_seen.append(target)
	if sim._practice_skill_known(target, "weimu"):
		_cancel_black(sim, f, target)
	else:
		_new(sim, int(f.source), target, "weimu", "weimu")
	return true


static func _cancel_black(sim, f: Dictionary, target: int) -> void:
	sim._practice_trigger(target, "weimu")
	sim._emit("qun_cancel_target", {"actor": target, "source": f.source, "card": f.effect, "skill": "weimu"})
	if f.has("harvest_blocked"):
		f.harvest_blocked.append(target)
	f.step = sim._after_card_target(f)


static func after_dodge(sim, f: Dictionary) -> bool:
	var actor := int(f.target)
	var source := int(f.source)
	var lightning: bool = sim._has_skill(actor, "leiji") and (not sim._deck.is_empty() or not sim._discard.is_empty())
	var draw: bool = f.get("qun_luanji", false) and S.can_match(sim, actor, source) and not String(sim._players[actor].role).is_empty()
	if not lightning and not draw:
		return false
	f.qun_dodge_resume = f.step
	f.step = "qun_dodge_resume"
	_new(sim, actor, -1, "leiji" if lightning else "luanji_draw", "leiji" if lightning else "luanji",
		{"archer": source, "archery_draw": draw})
	return true


static func _post_dodge(sim, f: Dictionary) -> void:
	if f.archery_draw and sim._present(int(f.source)):
		f.effect = "luanji"
		f.stage = "luanji_draw"
		f.target = int(f.source)
	else:
		sim._frames.pop_back()


static func before_damage(sim, f: Dictionary) -> bool:
	var source := int(f.source)
	var target := int(f.target)
	if source < 0 or int(sim._players[source].gz_revealed) == 3 or not sim._has_skill(target, "mingshi"):
		return false
	if sim._practice_skill_known(target, "mingshi"):
		return _reduce_damage(sim, f, target)
	f.step = "qun_damage_resume"
	_open(sim, "qun_mingshi", f, target, _invoke(sim, "mingshi", target), true)
	return true


static func _reduce_damage(sim, f: Dictionary, target: int) -> bool:
	sim._practice_trigger(target, "mingshi")
	f.amount = maxi(0, int(f.amount) - 1)
	if int(f.amount) == 0:
		sim._emit("damage_prevented", {"actor": f.source, "target": target, "card": f.effect, "reason": "mingshi"})
		sim._frames.pop_back()
		return true
	return false


static func prepare_rescue(sim, f: Dictionary) -> bool:
	if not f.get("qun_suishi_checked", false):
		f.qun_suishi_checked = true
		var source := int(f.source)
		var target := int(f.target)
		var watchers := _suishi(sim, target, source)
		if not watchers.is_empty():
			_new(sim, source, target, "suishi_draw", "suishi", {"watchers": watchers})
			return true
	return false


static func offer_wansha(sim, f: Dictionary) -> bool:
	if f.get("qun_wansha_checked", false):
		return false
	f.qun_wansha_checked = true
	var active: int = sim._active
	if sim._has_skill(active, "wansha"):
		if sim._practice_skill_known(active, "wansha"):
			sim._practice_trigger(active, "wansha")
		else:
			_open(sim, "qun_wansha", f, active, _invoke(sim, "wansha", int(f.target)), true)
			return true
	return false


static func can_peach(sim, seat: int, dying: int) -> bool:
	return seat == sim._active or seat == dying or int(sim._players[seat].hp) <= 0 or (
		not sim._has_skill(sim._active, "wansha") or not sim._practice_skill_known(sim._active, "wansha"))


static func _suishi(sim, subject: int, peer: int) -> Array[int]:
	var result: Array[int] = []
	for offset: int in sim._seat_count:
		var actor: int = (sim._active + offset) % sim._seat_count
		if not sim._has_skill(actor, "suishi") or actor == subject or peer < 0:
			continue
		if actor == peer or S.can_match(sim, actor, peer):
			result.append(actor)
	return result


static func offer_death(sim, source: int, target: int, reason: String) -> bool:
	var watchers := _suishi(sim, target, target)
	var dies: Dictionary = sim._players[target]
	var sever: bool = source >= 0 and source != target and sim._present(source)
	var has_duanchang := false
	if sever:
		for i: int in 2:
			var hero: Dictionary = sim._qun_hero(dies.gz_pair[i])
			if hero.skills.has("duanchang") and not S.disabled(dies, 1 << i, "duanchang"):
				has_duanchang = true
				break
	if not has_duanchang and watchers.is_empty():
		return false
	_new(sim, source, target, "duanchang" if has_duanchang else "suishi_death", "duanchang" if has_duanchang else "suishi",
		{"reason": reason, "watchers": watchers})
	return true


static func after_damage(sim, f: Dictionary) -> bool:
	var target := int(f.target)
	var source := int(f.source)
	if String(f.effect) != "sha" or not sim._present(target) or f.get("qun_post_damage", false):
		return false
	var elegy: Array[int] = []
	for offset: int in sim._seat_count:
		var seat: int = (sim._active + offset) % sim._seat_count
		if sim._has_skill(seat, "beige") and not sim._owned_cards(seat).is_empty():
			elegy.append(seat)
	var axe: bool = f.get("direct_sha", false) and sim._has_skill(source, "kuangfu") and not sim._zone_choices(target, true).is_empty()
	if elegy.is_empty() and not axe:
		return false
	f.qun_post_damage = true
	f.step = "pcgz_damage_after"
	_new(sim, source, target, "beige_scan", "beige", {"elegy": elegy, "axe": axe})
	return true


static func step(sim, f: Dictionary) -> void:
	var source := int(f.source)
	var target := int(f.target)
	var opts: Array[Dictionary] = []
	match String(f.stage):
		"jianchu":
			_open(sim, "qun_jianchu", f, source, _invoke(sim, "jianchu", target), true)
		"jianchu_pick":
			_open(sim, "qun_jianchu_pick", f, source, S.zone_options(sim, target, "jianchu", true))
		"weimu":
			_open(sim, "qun_weimu", f, target, _invoke(sim, "weimu", target), true)
		"leiji":
			_open(sim, "qun_leiji", f, source, S.peer_options(sim, source, "leiji", true), true)
		"leiji_done":
			_post_dodge(sim, f)
		"luanji_draw":
			if sim._present(source):
				_open(sim, "qun_luanji_draw", f, source, _invoke(sim, "luanji", source), true)
			else:
				sim._frames.pop_back()
		"beige_scan":
			while not f.elegy.is_empty() and sim._present(target):
				var singer := int(f.elegy.pop_front())
				if not sim._has_skill(singer, "beige") or (sim._deck.is_empty() and sim._discard.is_empty()):
					continue
				for id: int in sim._owned_cards(singer):
					opts.append(sim._opt("discard", id, target, "beige", "beige"))
				if not opts.is_empty():
					_open(sim, "qun_beige", f, singer, opts, true)
					return
			if f.axe and sim._has_skill(source, "kuangfu") and sim._present(target) and not sim._zone_choices(target, true).is_empty():
				f.effect = "kuangfu"
				f.stage = "kuangfu"
				return
			sim._frames.pop_back()
		"beige_discard":
			S.open_cards(sim, "qun_beige_discard", f, source, sim._owned_cards(source), int(f.amount), int(f.amount), false)
		"kuangfu":
			opts = [sim._opt("qun_take", -1, target, "kuangfu", "kuangfu"), sim._opt("qun_strip", -1, target, "kuangfu", "kuangfu")]
			_open(sim, "qun_kuangfu", f, source, opts, true)
		"kuangfu_pick":
			_open(sim, "qun_kuangfu_pick", f, source, S.zone_options(sim, target, "kuangfu", true))
		"duanchang":
			# A dead owner's two generals have already been exposed. The
			# killer's hidden slot is never named in the public event.
			opts = [sim._opt("qun_main", -1, -1, "duanchang", "duanchang"), sim._opt("qun_vice", -1, -1, "duanchang", "duanchang")]
			_open(sim, "qun_duanchang", f, target, opts)
		"suishi_draw", "suishi_death":
			var dying: bool = f.stage == "suishi_draw"
			while not f.watchers.is_empty():
				var watcher := int(f.watchers.front())
				if not sim._has_skill(watcher, "suishi"):
					f.watchers.pop_front()
					continue
				var visible: bool = sim._practice_skill_known(watcher, "suishi")
				if dying and visible:
					f.watchers.pop_front()
					sim._practice_trigger(watcher, "suishi")
					sim._draw(watcher, 1)
					continue
				opts.clear()
				if dying:
					opts.append(sim._opt("invoke", -1, target, "suishi", "suishi"))
				else:
					opts.append(sim._opt("qun_lose_hp", -1, watcher, "suishi", "suishi"))
					if not sim._players[watcher].hand.is_empty():
						opts.append(sim._opt("qun_discard_all", -1, watcher, "suishi", "suishi"))
				_open(sim, "qun_" + f.stage, f, watcher, opts, not visible)
				return
			sim._frames.pop_back()
			if not dying:
				sim._after_death_skills(source, target, f.reason)


static func finish_judge(sim, f: Dictionary, seat: int, id: int, kind: String, taken: bool) -> void:
	var face := Wu.face(sim, seat, id)
	if id >= 0 and not taken:
		sim._discard.append(id)
	sim._emit("judge", {"actor": seat, "shown": face, "effect": kind.trim_prefix("qun_")})
	if kind == "qun_leiji":
		f.stage = "leiji_done"
		if face.get("suit") == "spade" and sim._present(seat):
			sim._new_frame("damage", {"source": f.source, "target": seat, "effect": "leiji", "material": -1, "nature": "thunder", "amount": 2})
	else:
		f.stage = "beige_scan"
		var source := int(f.source)
		match face.get("suit", ""):
			"heart": sim._heal(seat, seat, "beige")
			"diamond": sim._draw(seat, 2)
			"club":
				if source >= 0 and sim._present(source):
					var amount := mini(2, sim._owned_cards(source).size())
					if amount:
						f.stage = "beige_discard"
						f.picked = []
						f.amount = amount
			"spade":
				if source >= 0 and sim._present(source):
					var p: Dictionary = sim._players[source]
					p.wei_turned = not bool(p.wei_turned)
					sim._emit("turn_over", {"actor": source, "source": seat, "face_down": p.wei_turned, "reason": "beige"})


static func apply(sim, kind: String, actor: int, op: Dictionary, f: Dictionary) -> void:
	var target := int(f.target)
	var action := String(op.action)
	var id := int(op.card)
	var accepted := action != "pass"
	match kind:
		"qun_guidao":
			if accepted:
				var before := int(f.judged)
				var heal: bool = sim._take(actor, id, true)
				sim._ordering.erase(before)
				sim._players[actor].hand.append(before)
				if heal:
					sim._heal(actor, actor, "baiyin")
				sim._ordering.append(id)
				f.judged = id
				sim._practice_trigger(actor, "guidao")
				sim._emit("judge_replaced", {"actor": actor, "target": target, "effect": f.effect,
					"previous": sim._public_card(before), "shown": sim._public_card(id)})
		"qun_jianchu":
			if accepted:
				sim._practice_trigger(actor, "jianchu")
				f.stage = "jianchu_pick"
			else:
				sim._frames.pop_back()
		"qun_jianchu_pick":
			sim._frames.pop_back()
			var attack: Dictionary = sim._frames.back()
			var removed := S.discard_pick(sim, target, op, "jianchu", actor)
			if C.definition(sim._cards[removed].type).kind in sim._equip_slots():
				if not attack.has("qun_no_dodge"):
					attack.qun_no_dodge = []
				attack.qun_no_dodge.append(int(f.index))
			else:
				var gained: Array[Dictionary] = []
				for material: int in attack.materials:
					if sim._ordering.has(material):
						sim._ordering.erase(material)
						sim._players[target].hand.append(material)
						sim._settle_shown_material(material, &"take", target)
						gained.append(sim._public_card(material))
				if not gained.is_empty():
					sim._emit("qun_jianchu_gained", {"actor": actor, "target": target, "skill": "jianchu", "cards": gained})
		"qun_weimu":
			sim._frames.pop_back()
			if accepted:
				_cancel_black(sim, sim._frames.back(), actor)
			elif sim._frames.back().has("targets"):
				# next_target already selected this seat; don't advance
				# again or skip the remaining counter/armor checks.
				sim._frames.back().target_index -= 1
		"qun_mingshi":
			if accepted:
				_reduce_damage(sim, f, target)
		"qun_leiji":
			if accepted:
				f.target = int(op.target)
				sim._practice_trigger(actor, "leiji")
				sim._qun_begin_judge(int(f.target), "qun_leiji")
			else:
				_post_dodge(sim, f)
		"qun_luanji_draw":
			sim._frames.pop_back()
			if accepted:
				sim._emit("qun_luanji_bonus", {"actor": actor, "source": f.archer, "skill": "luanji"})
				sim._draw(actor, 1)
		"qun_beige":
			if accepted:
				sim._practice_trigger(actor, "beige")
				sim._discard_held(actor, id, "beige")
				sim._qun_begin_judge(target, "qun_beige")
		"qun_beige_discard":
			if action == "select":
				S.toggle(f.picked, id)
			else:
				for card: int in f.picked:
					sim._discard_held(actor, card, "beige")
				f.stage = "beige_scan"
		"qun_kuangfu":
			if accepted:
				sim._practice_trigger(actor, "kuangfu")
				f.take = action == "qun_take"
				f.stage = "kuangfu_pick"
			else:
				sim._frames.pop_back()
		"qun_kuangfu_pick":
			sim._frames.pop_back()
			if f.take:
				sim._snatch_card(actor, target, op, "kuangfu")
			else:
				S.discard_pick(sim, target, op, "kuangfu", actor)
		"qun_wansha":
			if accepted:
				sim._practice_trigger(actor, "wansha")
		"qun_suishi_draw", "qun_suishi_death":
			f.watchers.pop_front()
			if accepted:
				sim._practice_trigger(actor, "suishi")
				if kind == "qun_suishi_draw":
					sim._draw(actor, 1)
				elif action == "qun_lose_hp":
					CV.lose_hp(sim, actor, 1, "suishi")
				else:
					for card: int in sim._players[actor].hand.duplicate():
						sim._discard_held(actor, card, "suishi")
		"qun_duanchang":
			var killer := int(f.source)
			var bit := 1 if action == "qun_main" else 2
			var p: Dictionary = sim._players[killer]
			p.qun_severed = int(p.get("qun_severed", 0)) | bit
			sim._emit("skill", {"actor": actor, "target": killer, "skill": "duanchang"})
			sim._emit("qun_sever", {"actor": actor, "target": killer, "skill": "duanchang", "slot": bit})
			f.effect = "suishi"
			f.stage = "suishi_death"
