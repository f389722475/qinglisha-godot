extends RefCounted
## Native PC: ZhenLue/JianShu/YongDi and TuShe/LiMu. Counter immunity
## does not disable the actual Dodge/Sha response to an area-effect trick.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Hero := preload("res://content/pc_hero_batch01.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_sp_edict"
const ASK := "pc_native_sp_edict_choice"
const PLAY := "pc_native_sp_edict_play"
const ZHEN := "sp_zhenlue"
const JIAN := "sp_jianshu"
const YONG := "sp_yongdi"
const TU := "sp_tushe"
const LI := "sp_limu"


static func _new(sim, actor: int, key: String, stage: String, extra := {}) -> void:
	var f := {"source": actor, "effect": key, "step": stage, "target": -1, "picked": []}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func rejects_delayed(sim, target: int, card: String) -> bool:
	return target >= 0 and C.definition(card).get("kind", "") == "delayed" and sim._has_skill(target, ZHEN)


static func counters_forbidden(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	return (actor >= 0 and C.definition(f.effect).get("kind", "") == "trick"
		and not f.get("delay_resolution", false) and sim._has_skill(actor, ZHEN))


static func _in_reach(sim, actor: int, peer: int) -> bool:
	return actor != peer and peer >= 0 and sim._present(peer) and sim._native_attack_contains(actor,peer,sim._distance(actor, peer) <= sim._attack_reach(actor, sim._equipment(actor, "weapon")))


static func li_reach(sim, actor: int, peer: int) -> bool:
	return (actor >= 0 and actor == sim._active and sim._phase == "play" and not sim._players[actor].judgment.is_empty()
		and sim._has_skill(actor, LI) and _in_reach(sim, actor, peer))


static func card_started(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	var status := String(f.step)
	if f.get("b72_tushe_seen", false) or f.get("delay_resolution", false) or actor < 0 or not sim._present(actor) or not sim._has_skill(actor, TU):
		return false
	if (status != "start" and not (status == "sha_next" and int(f.get("index", 1)) == 0)) or C.definition(f.effect).get("kind", "") in sim._equip_slots():
		return false
	f.b72_tushe_seen = true
	var hand: Array = sim._players[actor].hand
	if hand.any(func(id: int) -> bool: return C.definition(sim._cards[id].type).get("kind", "") == "basic"):
		return false
	var targets: Dictionary = {}
	for peer: int in sim._native_declared_targets(f):
		if peer >= 0 and sim._present(peer) and sim._native_target_allowed(actor, peer, String(f.effect), bool(f.get("black", false))):
			targets[peer] = true
	if targets.is_empty():
		return false
	_new(sim, actor, TU, "tushe", {"count": targets.size()})
	return true


static func after_card(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if f.get("hero_played_skill", "") == LI and not f.get("delay_resolution", false) and sim._present(actor):
		sim._heal(actor, actor, LI)


static func _black(sim, actor: int) -> Array:
	return sim._players[actor].hand.filter(func(id: int) -> bool: return not C.is_red(Wu.suit(sim, actor, id)))


static func _opponents(sim, actor: int, receiver: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool:
		return (seat != receiver and _in_reach(sim, seat, receiver) and not sim._players[seat].hand.is_empty()
			and not sim._has_skill(seat, "qianjie")))


static func _receivers(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return not _opponents(sim, actor, seat).is_empty())


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	var p: Dictionary = sim._players[actor]
	if sim._has_skill(actor, JIAN) and not p.get("b72_jianshu_used", false) and not _black(sim, actor).is_empty() and not _receivers(sim, actor).is_empty():
		var row: Dictionary = sim._opt(PLAY, -1, -1, JIAN, JIAN)
		row.label = "间书 · 赠一张黑色手牌并指定两人拼点"
		opts.append(row)
	if sim._has_skill(actor, LI) and not sim._has_judgment(p, "lebu") and not sim._native_area_closed(actor, "judgment"):
		for id: int in Ledger.he(sim, actor):
			if Wu.suit(sim, actor, id) == "diamond" and sim._native_material_allowed(actor, id):
				opts.append(sim._opt("use", id, actor, "lebu", LI))


static func begin_play(sim, actor: int) -> void:
	_new(sim, actor, JIAN, "jian_cost")


static func _men(sim, owner: int) -> Array[int]:
	return Ledger.seats(sim, owner, false).filter(func(seat: int) -> bool:
		return sim._trait_sex(seat)==0)


static func after_damage(sim, f: Dictionary) -> bool:
	var owner := int(f.target)
	if (not sim._present(owner) or not sim._has_skill(owner, YONG) or sim._players[owner].get("b72_yongdi_used", false)
			or f.get("b72_yongdi_seen", false) or _men(sim, owner).is_empty()):
		return false
	f.b72_yongdi_seen = true
	_new(sim, owner, YONG, "yongdi")
	return true


static func compared(sim, f: Dictionary, winner: int) -> void:
	if f.effect != JIAN:
		return
	var contestants := [int(f.source), int(f.target)]
	if winner < 0:
		for peer: int in contestants:
			_new(sim, peer, JIAN, "jian_lose")
	else:
		var loser := int(f.target) if winner == int(f.source) else int(f.source)
		_new(sim, loser, JIAN, "jian_lose")
		if sim._present(winner):
			_new(sim, winner, JIAN, "jian_strip")


static func _op(sim, f: Dictionary, action: String, label: String, id := -1, peer := -1) -> Dictionary:
	var row := Ledger.op(sim, f, action, id, peer)
	row.label = label
	return row


static func _card(sim, f: Dictionary, action: String, id: int) -> Dictionary:
	var face: Dictionary = sim._public_card(id)
	var row := _op(sim, f, action, "%s%s %s" % [C.SUITS.get(face.suit, ""), C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))], id)
	row.direct_material = true
	row.selected = id in f.picked
	return row


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], optional: bool, prompt: String) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = prompt


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	match String(f.step):
		"jian_lose":
			sim._frames.pop_back()
			CV.lose_hp(sim, actor, 1, JIAN)
		"jian_cost":
			for id: int in _black(sim, actor):
				opts.append(_card(sim, f, "sp_ed_jian_id", id))
			_ask(sim, f, actor, opts, true, "间书：选择一张黑色手牌")
		"yongdi", "jian_receiver", "jian_opponent":
			var peers := _men(sim, actor) if f.step == "yongdi" else _receivers(sim, actor) if f.step == "jian_receiver" else _opponents(sim, actor, int(f.target))
			for peer: int in peers:
				var label: String = sim._hero_profile(sim._players[peer].hero).name
				opts.append(_op(sim, f, "sp_ed_peer", label, -1, peer))
			_ask(sim, f, actor, opts, true, "选择技能目标")
		"jian_strip":
			var ids: Array = sim._native_sp_discard_cards(actor, Ledger.he(sim, actor))
			var count := mini(2, ids.size())
			if count == 0:
				sim._frames.pop_back()
				return
			for id: int in ids:
				if id in f.picked or f.picked.size() < count:
					opts.append(_card(sim, f, "sp_ed_toggle", id))
			if f.picked.size() == count:
				opts.append(_op(sim, f, "sp_ed_commit", "弃置所选牌"))
			_ask(sim, f, actor, opts, false, "间书：拼点胜者须弃置%d张牌" % count)
		"tushe":
			opts.append(_op(sim, f, "sp_ed_tushe", "摸%d张牌" % int(f.count)))
			_ask(sim, f, actor, opts, true, "图射：无基本手牌，可按此牌的目标数摸牌")


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var id := int(op.card)
	var peer := int(op.target)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_ed_jian_id":
			f.card = id
			f.step = "jian_receiver"
		"sp_ed_peer":
			match String(f.step):
				"yongdi":
					sim._frames.pop_back()
					sim._players[actor].b72_yongdi_used = true
					Ledger.skill(sim, actor, YONG)
					var p: Dictionary = sim._players[peer]
					p.max_hp += 1
					sim._emit("max_hp", {"actor": actor, "target": peer, "card": YONG, "amount": 1})
					if p.role != "zhu":
						var profile: Dictionary = sim._hero_profile(p.hero)
						var grants: Array = p.get("b45_lord_grants", [])
						var added: Array[String] = []
						for key: String in profile.skills:
							if key in Hero.LORD and not key in grants:
								grants.append(key)
								added.append(key)
						if not added.is_empty():
							p.b45_lord_grants = grants
							sim._emit("skill_gained", {"actor": peer, "skills": added, "reason": YONG})
				"jian_receiver":
					f.target = peer
					f.step = "jian_opponent"
				"jian_opponent":
					sim._frames.pop_back()
					sim._players[actor].b72_jianshu_used = true
					Ledger.skill(sim, actor, JIAN)
					Ledger.give(sim, actor, int(f.target), int(f.card), JIAN)
					sim._native_sp_compare_start(actor, int(f.target), peer, JIAN)
		"sp_ed_toggle":
			if id in f.picked:
				f.picked.erase(id)
			else:
				f.picked.append(id)
		"sp_ed_commit":
			sim._frames.pop_back()
			sim._native_move_begin()
			for card: int in f.picked:
				sim._discard_held(actor, card, JIAN)
			sim._native_move_end()
		"sp_ed_tushe":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, TU)
			sim._draw(actor, int(f.count))
