
extends RefCounted
## Round and global listeners for native identity skills. The frame that
## triggered a listener resumes only after its child decisions settle.
const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Judge := preload("res://rules/identity_skill_windows.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Battle := preload("res://rules/pc_native_battle_rules.gd")
const FRAME := "pc_native_reaction"
const ASK := "pc_native_reaction_choice"
const JUDGE := "pc_native_reaction_judge"
const GUIDE := "pc_native_guidao"
const SONG := "pc_native_songwei"
const GIFT := "pc_native_huangtian"


static func _new(sim, owner: int, skill: String, target := -1, state: Dictionary = {}) -> void:
	var fields := {"source": owner, "target": target, "effect": skill}
	fields.merge(state, true)
	sim._new_frame(FRAME, fields)


static func _skill(sim, seat: int, key: String) -> void:
	Battle.skill_event(sim, seat, key)


static func _ask(sim, seat: int, f: Dictionary, opts: Array[Dictionary], optional := false) -> void:
	if optional:
		opts.append(sim._opt("pass"))
	sim._open(ASK, seat, opts, f)
	sim._choice.stage = f.step


static func _op(sim, f: Dictionary, action: String, id := -1, target := -1) -> Dictionary:
	return sim._opt(action, id, target, f.effect, f.effect)


static func _faction(sim, seat: int) -> String:
	return sim._effective_faction(seat)


static func _vital_loss(sim, actor: int, skill: String) -> void:
	var p: Dictionary = sim._players[actor]
	p.max_hp = maxi(0, int(p.max_hp) - 1)
	p.hp = mini(int(p.hp), int(p.max_hp))
	sim._emit("max_hp", {"actor": actor, "target": actor, "amount": -1, "card": skill})
	if p.max_hp == 0:
		sim._kill(-1, actor, "max_hp_zero")


static func _flip(sim, seat: int, skill: String) -> void:
	var p: Dictionary = sim._players[seat]
	p.hero_face_down = not p.get("hero_face_down", false)
	sim._emit("turn_over", {"actor": seat, "face_down": p.hero_face_down, "reason": skill})


static func _draw_possible(sim) -> bool:
	return not sim._deck.is_empty() or not sim._discard.is_empty()


static func awaken(sim, actor: int) -> bool:
	var p: Dictionary = sim._players[actor]
	var upgraded: bool = sim._native_batch02() and sim._has_skill(actor, "jie_hunzi")
	var skill := "jie_hunzi" if upgraded else "hunzi"
	if p.get("hero_hunzi", false) or not sim._has_skill(actor, skill) or not sim._native_awaken_condition(
			actor, skill, int(p.hp) <= 2 if upgraded else int(p.hp) == 1):
		return false
	p.hero_hunzi = true
	_skill(sim, actor, skill)
	_vital_loss(sim, actor, skill)
	if p.alive:
		var gained := ["jie_yingzi" if upgraded else "yingzi", "yinghun"]
		if upgraded:
			var acquired: Array = p.get("hero_gained", [])
			for key: String in gained:
				if not acquired.has(key):
					acquired.append(key)
			p.hero_gained = acquired
		else:
			p.hero_gained = gained
		sim._emit("skill_gained", {"actor": actor, "skills": gained.duplicate(), "reason": skill})
	return true


static func jiang_declared(sim, f: Dictionary, target: int, index: int) -> bool:
	if f.effect != "juedou" and not (f.effect == "sha" and f.get("hero_red_sha", false)):
		return false
	if target < 0 or not sim._present(target) or not _draw_possible(sim):
		return false
	var owner := int(f.source)
	var other := target
	if owner != other and sim._seat_delta(sim._active, other) < sim._seat_delta(sim._active, owner):
		owner = target
		other = int(f.source)
	var mark := int(f.get("hero_jiang_mark", -1))
	if mark != index:
		f.hero_jiang_mark = index
		f.hero_jiang_seen = []
	for seat: int in [owner, other]:
		if sim._present(seat) and sim._has_skill(seat, "jiang") and not f.hero_jiang_seen.has(seat):
			f.hero_jiang_seen.append(seat)
			_new(sim, seat, "jiang", target)
			return true
	return false


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if _faction(sim, actor) != "群":
		return
	if not sim._native_v5() and sim._hero_turn.used.has(GIFT):
		return
	for lord: int in sim._native_lord_seats("huangtian"):
		if lord == actor or lord in sim._hero_turn.used.get("v5_huangtian_targets", []):
			continue
		for id: int in sim._players[actor].hand:
			if sim._cards[id].type in ["shan", "shandian"]:
				opts.append(sim._opt(GIFT, id, lord, sim._cards[id].type, "huangtian"))


static func gift(sim, actor: int, op: Dictionary) -> void:
	var target := int(op.target)
	var id := int(op.card)
	if sim._native_v5():
		var targets: Array = sim._hero_turn.used.get("v5_huangtian_targets", [])
		targets.append(target)
		sim._hero_turn.used.v5_huangtian_targets = targets
	else:
		sim._hero_turn.used[GIFT] = true
	sim._take(actor, id, true)
	sim._gain_hand(target, id)
	_skill(sim, target, "huangtian")
	sim._emit("skill_give", {"actor": actor, "target": target, "skill": "huangtian", "amount": 1})


static func wine_form(sim, actor: int, id: int) -> String:
	if not sim._players[actor].hand.has(id) or Wu.suit(sim, actor, id) != "spade":
		return ""
	if sim._has_skill(actor, "jie_jiuchi"):
		return "jie_jiuchi"
	return "jiuchi" if sim._has_skill(actor, "jiuchi") else ""


static func note_drunk_damage(sim, f: Dictionary) -> void:
	var source := int(f.source)
	if (f.has("wine_boost") and source == sim._active and f.get("direct_sha", false)
			and sim._has_skill(source, "jie_jiuchi")):
		sim._hero_turn.benghuai_sealed = true


static func offer_benghuai(sim, actor: int) -> bool:
	if (not sim._has_skill(actor, "benghuai") or sim._hero_turn.get("benghuai_sealed", false)
			or sim._hero_turn.asked.has("benghuai") or sim._hero_turn.get("turned_skip", false)):
		return false
	var hp := int(sim._players[actor].hp)
	if not sim._players.any(func(p: Dictionary) -> bool: return p.alive and int(p.hp) < hp):
		return false
	sim._hero_turn.asked.benghuai = true
	_skill(sim, actor, "benghuai")
	_new(sim, actor, "benghuai", actor)
	return true


static func offer_fangzhu(sim, damage: Dictionary) -> bool:
	var owner := int(damage.target)
	var skill := "jie_fangzhu" if sim._has_skill(owner, "jie_fangzhu") else "fangzhu"
	if damage.get("hero_fangzhu_asked", false) or not sim._present(owner) or not sim._has_skill(owner, skill):
		return false
	damage.hero_fangzhu_asked = true
	_new(sim, owner, skill, -1, {"count": int(sim._players[owner].max_hp) - int(sim._players[owner].hp)})
	return true


static func after_damage(sim, damage: Dictionary) -> bool:
	var source := int(damage.source)
	var target := int(damage.target)
	if damage.effect == "sha" and sim._present(target):
		var cursor := int(damage.get("hero_beige_cursor", 0))
		while cursor < sim._seat_count:
			var owner: int = sim._seat_offset(int(sim._active), cursor)
			cursor += 1
			damage.hero_beige_cursor = cursor
			var skill := "jie_beige" if sim._has_skill(owner, "jie_beige") else "beige"
			if sim._present(owner) and sim._has_skill(owner, skill) and not sim._owned_cards(owner).is_empty() and _draw_possible(sim):
				_new(sim, owner, skill, target, {"attacker": source, "amount": int(damage.amount)})
				return true
	if sim._native_v5():
		if source < 0 or not sim._present(source) or _faction(sim, source) != "群" or not _draw_possible(sim):
			return false
		var seen: Array = damage.get("v5_baonue_seen", [])
		for owner: int in sim._native_lord_seats("baonue"):
			if owner == source or seen.has(owner):
				continue
			seen.append(owner)
			damage.v5_baonue_seen = seen
			_new(sim, source, "baonue", owner)
			return true
		return false
	var lord := int(sim._lord)
	if (not damage.get("hero_baonue_asked", false) and source >= 0 and lord != source and sim._present(source)
			and sim._present(lord) and sim._has_skill(lord, "baonue") and _faction(sim, source) == "群" and _draw_possible(sim)):
		damage.hero_baonue_asked = true
		_new(sim, source, "baonue", lord)
		return true
	return false


static func note_card(sim, kind: String, event: Dictionary) -> void:
	if kind not in ["respond", "use"] or event.card != "shan":
		return
	var owner := int(event.actor)
	if sim._has_skill(owner, "jie_leiji"):
		sim._hero_pending.append([owner, "jie_leiji"])
	elif sim._has_skill(owner, "leiji"):
		sim._hero_pending.append([owner, "leiji"])


static func queued(sim, actor: int, skill: String) -> bool:
	if skill not in ["leiji", "jie_leiji"] or not sim._present(actor) or not sim._has_skill(actor, skill) or not _draw_possible(sim):
		return false
	_new(sim, actor, skill)
	return true


static func offer_guidao(sim, f: Dictionary, seat: int) -> bool:
	if not sim._present(seat) or not sim._has_skill(seat, "guidao"):
		return false
	# GuiDao.lua:44–72. Only the equipped formation causing this judge is
	# unavailable; a second copy in hand or another retrial owner's armor is valid.
	var source_armor := -1
	if sim._native_armor_retrial_rules() and seat == int(f.target) and f.effect in ["bagua", "pc_lord_bagua", "ec_xiantian_bagua"]:
		if sim._equipment(seat, "armor") in ["bagua", "ec_xiantian_bagua"]:
			source_armor = int(sim._players[seat].armor)
	var opts: Array[Dictionary] = []
	for id: int in sim._owned_cards(seat):
		if id != source_armor and not C.is_red(Wu.suit(sim, seat, id)):
			opts.append(sim._opt("replace", id, int(f.target), f.effect, "guidao"))
	if opts.is_empty():
		return false
	opts.append(sim._opt("pass"))
	sim._open(GUIDE, seat, opts, f)
	sim._choice.shown = Wu.face(sim, int(f.target), int(f.judged), true)
	return true


static func apply_guidao(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		return
	var before := int(f.judged)
	var id := int(op.card)
	var recover: bool = sim._take(actor, id, true)
	sim._ordering.erase(before)
	sim._gain_hand(actor, before)
	sim._ordering.append(id)
	f.judged = id
	if recover:
		sim._heal(actor, actor, "baiyin")
	_skill(sim, actor, "guidao")
	sim._emit("judge_replaced", {"actor": actor, "target": f.target, "effect": f.effect,
		"previous": sim._public_card(before), "shown": Wu.face(sim, int(f.target), id, true), "skill": "guidao"})


static func offer_songwei(sim, f: Dictionary, judge: int, face: int) -> bool:
	if sim._native_v5():
		if face < 0 or not sim._present(judge) or _faction(sim, judge) != "魏" or not _draw_possible(sim) or C.is_red(Wu.suit(sim, judge, face, false, true)):
			return false
		var seen: Array = f.get("v5_songwei_seen", [])
		for owner: int in sim._native_lord_seats("songwei"):
			if owner == judge or seen.has(owner):
				continue
			seen.append(owner)
			f.v5_songwei_seen = seen
			var choices: Array[Dictionary] = [sim._opt("offer_songwei", -1, owner, "songwei", "songwei"), sim._opt("pass")]
			sim._open(SONG, judge, choices, f)
			return true
		return false
	var lord := int(sim._lord)
	if (face < 0 or f.get("hero_songwei_asked", false) or lord == judge or not sim._present(lord)
			or not sim._present(judge) or not sim._has_skill(lord, "songwei") or _faction(sim, judge) != "魏"
			or C.is_red(Wu.suit(sim, judge, face, false, true)) or not _draw_possible(sim)):
		return false
	f.hero_songwei_asked = true
	var opts: Array[Dictionary] = [sim._opt("offer_songwei", -1, lord, "songwei", "songwei"), sim._opt("pass")]
	sim._open(SONG, judge, opts, f)
	return true


static func apply_songwei(sim, op: Dictionary) -> void:
	if op.action == "offer_songwei":
		var lord := int(op.target)
		_skill(sim, lord, "songwei")
		sim._draw(lord, 1)


static func _death_cards(sim, target: int) -> Array[int]:
	var result: Array[int] = []
	result.assign(sim._players[target].hand)
	for slot: String in sim._equip_slots():
		var id := int(sim._players[target][slot])
		if id >= 0:
			result.append(id)
	return result


static func begin_death(sim, source: int, target: int, reason: String) -> bool:
	var sever: bool = source >= 0 and source != target and sim._present(source) and sim._has_skill(target, "duanchang")
	var eligible := false
	for peer: Dictionary in sim._players:
		if peer.alive and (sim._has_skill(int(peer.id), "xingshang") or sim._has_skill(int(peer.id), "jie_xingshang")):
			eligible = true
			break
	if not sever and not eligible:
		return false
	_new(sim, source, "native_death", target, {"reason": reason, "cursor": 0})
	if sever:
		_skill(sim, target, "duanchang")
		var p: Dictionary = sim._players[source]
		p.hero_severed = true
		Battle.cleanup(sim, source)
		sim._emit("skill_severed", {"actor": target, "target": source, "skill": "duanchang"})
		if int(p.hp) <= 0 and not sim._frames.any(func(f: Dictionary) -> bool: return f.kind == "rescue" and int(f.target) == source):
			sim._emit("dying", {"actor": source, "source": -1})
			sim._new_frame("rescue", {"source": -1, "target": source, "cursor": 0, "origin": sim._active})
	return true


static func _death_step(sim, f: Dictionary) -> void:
	var target := int(f.target)
	while int(f.cursor) < sim._seat_count:
		var owner: int = sim._seat_offset(int(sim._active), int(f.cursor))
		f.cursor += 1
		if not sim._present(owner):
			continue
		var skill := "jie_xingshang" if sim._has_skill(owner, "jie_xingshang") else "xingshang"
		if not sim._has_skill(owner, skill):
			continue
		var opts: Array[Dictionary] = []
		if not _death_cards(sim, target).is_empty():
			opts.append(sim._opt("inherit", -1, target, skill, skill))
		if skill == "jie_xingshang" and sim._can_recover(owner):
			opts.append(sim._opt("mourn_heal", -1, owner, skill, skill))
		if not opts.is_empty():
			_ask(sim, owner, f, opts, true)
			sim._choice.effect = skill
			return
	sim._frames.pop_back()
	sim._after_death_skills(int(f.source), target, String(f.reason))


static func _death_apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		return
	var skill := String(op.skill)
	_skill(sim, actor, skill)
	if op.action == "mourn_heal":
		sim._heal(actor, actor, skill)
	else:
		var target := int(f.target)
		var cards := _death_cards(sim, target)
		for id: int in cards:
			sim._take(target, id, true)
			sim._gain_hand(actor, id)
		sim._emit("inherit", {"actor": actor, "target": target, "amount": cards.size(), "skill": skill})


static func step(sim, f: Dictionary) -> void:
	var skill := String(f.effect)
	var owner := int(f.source)
	var target := int(f.target)
	var opts: Array[Dictionary] = []
	match skill:
		"native_death":
			_death_step(sim, f)
		"jiang", "baonue":
			_ask(sim, owner, f, [_op(sim, f, "invoke")], true)
		"benghuai":
			_ask(sim, owner, f, [_op(sim, f, "lose_hp"), _op(sim, f, "lose_max_hp")])
		"leiji", "jie_leiji":
			for p: Dictionary in sim._players:
				if p.alive and (skill == "leiji" or int(p.id) != owner):
					opts.append(_op(sim, f, "thunder_judge", -1, int(p.id)))
			_ask(sim, owner, f, opts, true)
		"beige", "jie_beige":
			if f.step == "strip":
				var seat := int(f.attacker)
				var ids: Array[int] = sim._owned_cards(seat)
				if ids.is_empty() or int(f.get("remaining", 2)) == 0:
					sim._frames.pop_back()
				else:
					for id: int in ids:
						opts.append(_op(sim, f, "discard", id))
					_ask(sim, seat, f, opts)
			else:
				for id: int in sim._owned_cards(owner):
					opts.append(_op(sim, f, "select", id))
				_ask(sim, owner, f, opts, true)
		"fangzhu", "jie_fangzhu":
			if f.step == "pay":
				for id: int in sim._owned_cards(target):
					if not f.selected.has(id):
						opts.append(_op(sim, f, "discard", id))
				_ask(sim, target, f, opts)
			elif f.step == "choose":
				opts.append(_op(sim, f, "flip_draw", -1, target))
				if sim._owned_cards(target).size() >= int(f.count):
					opts.append(_op(sim, f, "discard_hp", -1, target))
				_ask(sim, target, f, opts)
			else:
				for p: Dictionary in sim._players:
					if p.alive and int(p.id) != owner:
						opts.append(_op(sim, f, "banish_target", -1, int(p.id)))
				_ask(sim, owner, f, opts, true)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var action := String(op.action)
	var skill := String(f.effect)
	if skill == "native_death":
		_death_apply(sim, actor, op, f)
		return
	if action == "pass":
		sim._frames.pop_back()
		return
	var target := int(op.target)
	match skill:
		"jiang":
			sim._frames.pop_back()
			_skill(sim, actor, skill)
			sim._draw(actor, 1)
		"benghuai":
			sim._frames.pop_back()
			if action == "lose_max_hp":
				_vital_loss(sim, actor, skill)
			else:
				CV.lose_hp(sim, actor, 1, skill)
		"leiji", "jie_leiji", "baonue":
			_skill(sim, int(f.target) if skill == "baonue" else actor, skill)
			if skill != "baonue":
				f.target = target
			f.step = "judging"
			Judge.begin_judge(sim, actor if skill == "baonue" else target, JUDGE)
		"beige", "jie_beige":
			if f.step == "strip":
				f.remaining = int(f.get("remaining", 2)) - 1
				sim._discard_held(actor, int(op.card), skill)
			else:
				_skill(sim, actor, skill)
				sim._discard_held(actor, int(op.card), skill)
				f.step = "judging"
				Judge.begin_judge(sim, int(f.target), JUDGE)
		"fangzhu", "jie_fangzhu":
			match action:
				"banish_target":
					_skill(sim, actor, skill)
					if skill == "jie_fangzhu":
						f.target = target
						f.step = "choose"
					else:
						sim._frames.pop_back()
						_flip(sim, target, skill)
						sim._draw(target, int(f.count))
				"flip_draw":
					sim._frames.pop_back()
					sim._draw(actor, int(f.count))
					_flip(sim, actor, skill)
				"discard_hp":
					if int(f.count) == 0:
						sim._frames.pop_back()
						CV.lose_hp(sim, actor, 1, skill)
					else:
						f.selected = []
						f.step = "pay"
				"discard":
					f.selected.append(int(op.card))
					if f.selected.size() == int(f.count):
						sim._frames.pop_back()
						for id: int in f.selected:
							sim._discard_held(actor, id, skill)
						CV.lose_hp(sim, actor, 1, skill)


static func judged(sim, f: Dictionary, actor: int, id: int, taken: bool) -> void:
	var skill := String(f.effect)
	if id < 0:
		sim._frames.pop_back()
		return
	var face := Wu.face(sim, actor, id, true)
	var suit := String(face.suit)
	var red := C.is_red(suit)
	if not taken:
		sim._to_discard(id, suit)
	var effective := suit == "spade" or (skill == "jie_leiji" and suit == "club") or skill in ["beige", "jie_beige"]
	sim._emit("judge", {"actor": actor, "shown": face, "effect": skill, "red": red, "effective": effective})
	var owner := int(f.source)
	var target := int(f.target)
	var attacker := int(f.get("attacker", -1))
	if skill in ["beige", "jie_beige"] and suit == "club" and attacker >= 0 and sim._present(attacker):
		f.step = "strip"
		return
	sim._frames.pop_back()
	match skill:
		"baonue":
			if effective and sim._present(target):
				sim._heal(target, target, skill)
		"leiji", "jie_leiji":
			if effective and sim._present(target):
				if suit == "club":
					sim._heal(owner, owner, skill)
				sim._new_frame("damage", {"source": owner, "target": target, "effect": skill,
					"amount": 2 if suit == "spade" else 1, "nature": "thunder", "material": -1})
		"beige", "jie_beige":
			match suit:
				"heart": sim._heal(target, target, skill, int(f.amount) if skill == "jie_beige" else 1)
				"diamond": sim._draw(target, 3 if skill == "jie_beige" else 2)
				"spade":
					if attacker >= 0 and sim._present(attacker):
						_flip(sim, attacker, skill)
