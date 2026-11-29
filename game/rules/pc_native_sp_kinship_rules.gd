extends RefCounted
## Native PC 4.6.1.0 ChenQing/MoShi, FangHun/FuHan, ShuYongNew/
## XuShen1589/ZhenNanNew. The response and rescue frames keep their owner.

const C := preload("res://content/identity_catalog.gd")
const Hero := preload("res://content/pc_hero_batch01.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Recon := preload("res://rules/pc_native_sp_recon_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_sp_kinship"
const ASK := "pc_native_sp_kinship_choice"
const PLAY := "pc_native_sp_kinship_play"
const CHEN := "sp_chenqing"
const MO := "sp_moshi"
const FANG := "sp_fanghun"
const FU := "sp_fuhan"
const SHU := "sp_shuyong"
const XU := "sp_xushen"
const ZHEN := "sp_zhennan"
const GIFTS := ["wusheng", "sp_dangxian", "sp_zhiman"]
const GIFT_NAMES := ["武圣", "当先", "制蛮"]


static func _name(sim, seat: int) -> String:
	return String(sim._hero_profile(sim._players[seat].hero).name)


static func _new(sim, actor: int, key: String, stage: String, fields := {}) -> void:
	var row := {"source": actor, "target": -1, "effect": key, "step": stage}
	row.merge(fields, true)
	sim._new_frame(FRAME, row)


static func _op(sim, f: Dictionary, act: String, label: String, card := -1, peer := -1) -> Dictionary:
	var result := Ledger.op(sim, f, act, card, peer)
	result.label = label
	result.direct_material = card >= 0
	return result


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], hint: String, optional := false) -> void:
	if opts.is_empty():
		sim._frames.pop_back()
		return
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	sim._choice.hint = hint


static func _card(sim, f: Dictionary, act: String, id: int) -> Dictionary:
	var face: Dictionary = sim._cards[id]
	return _op(sim, f, act, "%s · %s %d" % [C.card_name(String(face.type), String(face.get("nature", ""))), face.suit, face.rank], id)


static func observe(sim, kind: String, event: Dictionary) -> void:
	if kind != "use" and kind != "respond":
		return
	var owner := int(event.get("actor", -1))
	if owner < 0 or not sim._present(owner):
		return
	var card := String(event.get("card", ""))
	if card == "sha" and sim._has_skill(owner, SHU):
		var queue: Array = sim._v5_state.get("b79_shu_pending", [])
		queue.append(owner)
		sim._v5_state.b79_shu_pending = queue
	if (sim._phase == "play" and owner == sim._active and sim._has_skill(owner, MO)
			and (kind == "use" or card in ["shan", "tao", "wuxie"])
			and C.definition(card).get("kind", "") in ["basic", "trick"]):
		var used: Array = sim._hero_turn.get("b79_mo_history", [])
		if used.size() < 2:
			used.append({"type": card, "nature": String(event.get("nature", ""))})
			sim._hero_turn.b79_mo_history = used


static func _shu_peers(sim, actor: int) -> Array[int]:
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool:
		return not sim._zone_choices(peer, true).is_empty())


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b79_shu_pending", [])
	while not queue.is_empty():
		var actor: int = queue.pop_front()
		if sim._present(actor) and sim._has_skill(actor, SHU) and not _shu_peers(sim, actor).is_empty():
			_new(sim, actor, SHU, "shu_peer")
			return true
	return false


static func dying(sim, f: Dictionary) -> bool:
	var victim := int(f.target)
	var seen: Array = f.get("b79_chen_seen", [])
	for actor in Ledger.seats(sim, sim._active):
		if actor in seen or not sim._has_skill(actor, CHEN) or int(sim._players[actor].get("b79_chen_round", -1)) == sim._round:
			continue
		seen.append(actor)
		f.b79_chen_seen = seen
		var peers: Array[int] = Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return seat != victim)
		if not peers.is_empty():
			_new(sim, actor, CHEN, "chen_pick", {"target": victim, "peers": peers})
			return true
	return false


static func before_trick(sim, f: Dictionary) -> bool:
	var caster := int(f.source)
	if caster < 0 or f.get("delay_resolution", false) or C.definition(String(f.effect)).get("kind", "") != "trick":
		return false
	var peers: Array = sim._native_declared_targets(f)
	if peers.size() <= maxi(1, int(sim._players[caster].hp)):
		return false
	var scanned: Array = f.get("b79_zhen_seen", [])
	for owner in Ledger.seats(sim, sim._active):
		if (owner in peers and owner not in scanned and sim._has_skill(owner, ZHEN)
				and not sim._native_sp_discard_cards(owner, Ledger.he(sim, owner)).is_empty()):
			scanned.append(owner)
			f.b79_zhen_seen = scanned
			_new(sim, owner, ZHEN, "zhen_pay")
			return true
	return false


static func heal(sim, helper: int, target: int, amount: int) -> void:
	if helper < 0 or amount <= 0:
		return
	for i in range(sim._frames.size() - 1, 0, -1):
		var rescue: Dictionary = sim._frames[i]
		if rescue.kind != "rescue" or int(rescue.target) != target:
			continue
		var parent: Dictionary = sim._frames[i - 1]
		if parent.kind == FRAME and parent.effect == XU and parent.step == "xu_wait" and int(parent.source) == target:
			if helper not in parent.healers:
				parent.healers.append(helper)
		return


static func rescued(sim, rescue: Dictionary) -> void:
	if sim._frames.size() < 2 or not sim._frames.back() == rescue:
		return
	var parent: Dictionary = sim._frames[-2]
	if parent.kind == FRAME and parent.effect == XU and parent.step == "xu_wait" and int(parent.source) == int(rescue.target):
		parent.step = "xu_award"
		parent.gifts = [0, 1, 2]


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, XU) and not sim._players[actor].get("b79_xu_used", false):
		opts.append(sim._opt(PLAY, -1, -1, XU, XU))


static func begin_play(sim, actor: int) -> void:
	_new(sim, actor, XU, "xu_draw", {"healers": []})


static func _mei(sim, actor: int) -> int:
	return int(sim._players[actor].get("b79_mei", 0))


static func form(sim, actor: int, id: int, effect: String) -> bool:
	return (_mei(sim, actor) > 0 and sim._has_skill(actor, FANG) and id in sim._players[actor].hand
		and ((effect == "sha" and sim._cards[id].type == "shan") or (effect == "shan" and sim._cards[id].type == "sha")))


static func _spend(sim, actor: int) -> bool:
	var n := _mei(sim, actor)
	if n < 1:
		return false
	var p: Dictionary = sim._players[actor]
	p.b79_mei = n - 1
	p.b79_mei_spent = int(p.get("b79_mei_spent", 0)) + 1
	return true


static func mark_sha(sim, frame: Dictionary, skill: String) -> void:
	if skill == FANG:
		frame.b79_fang_draw = _spend(sim, int(frame.source))


static func response_pay(sim, actor: int, skill: String) -> bool:
	return skill == FANG and _spend(sim, actor)


static func response_finish(sim, actor: int, paid: bool) -> void:
	if paid and sim._present(actor):
		Recon.draw(sim, actor, 1, FANG)


static func after_card(sim, f: Dictionary) -> void:
	if f.get("b79_fang_draw", false) and sim._present(int(f.source)):
		Recon.draw(sim, int(f.source), 1, FANG)


static func after_damage(sim, f: Dictionary) -> void:
	if f.get("b79_fang_seen", false) or f.effect != "sha":
		return
	f.b79_fang_seen = true
	var owner := int(f.source)
	if owner >= 0 and sim._present(owner) and sim._has_skill(owner, FANG):
		sim._players[owner].b79_mei = _mei(sim, owner) + 1
		sim._emit("skill_mark", {"actor": owner, "skill": FANG, "amount": _mei(sim, owner)})


static func _shu_pool(sim) -> Array[String]:
	var seen: Array = sim._v5_state.get("b79_fuhan_seen_heroes", [])
	for p: Dictionary in sim._players:
		if String(p.hero) not in seen:
			seen.append(String(p.hero))
	sim._v5_state.b79_fuhan_seen_heroes = seen
	var out: Array[String] = []
	var roster: Array = Hero.roster(sim._native_hero_revision) if sim._native_succession_hero_rules() else Hero.roster()
	for id: String in roster:
		if id not in seen and Hero.profile(id).faction == "蜀":
			out.append(id)
	return out


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, FU):
		return false
	var p: Dictionary = sim._players[actor]
	if p.get("b79_fu_used", false) or sim._hero_turn.get("b79_fu_seen", false):
		return false
	if _mei(sim, actor) + int(p.get("b79_mei_spent", 0)) <= 0:
		return false
	sim._hero_turn.b79_fu_seen = true
	if _shu_pool(sim).is_empty():
		return false
	_new(sim, actor, FU, "fu_offer")
	return true


static func _replace(sim, actor: int, hero: String) -> void:
	var p: Dictionary = sim._players[actor]
	var old := String(p.hero)
	var max_hp := mini(sim._seat_count, _mei(sim, actor) + int(p.get("b79_mei_spent", 0)))
	p.b79_fu_used = true
	p.b79_mei = 0
	p.b79_mei_spent = 0
	if sim._native_succession_hero_rules():
		# Attribute the public cast to the outgoing hero, even when the renderer
		# only receives the post-replacement board in this same command.
		sim._emit("skill", {"actor": actor, "skill": FU, "native_skill_hero": old})
	p.hero = hero
	p.erase("initial_faction")
	p.max_hp = max_hp
	p.hp = mini(int(p.hp), max_hp)
	var seen: Array = sim._v5_state.b79_fuhan_seen_heroes
	seen.append(hero)
	if not sim._native_succession_hero_rules():
		Ledger.skill(sim, actor, FU)
	sim._emit("hero_replaced", {"actor": actor, "old": old, "hero": hero, "skill": FU, "max_hp": max_hp})
	var lowest := true
	for other in Ledger.seats(sim, actor, false):
		if int(sim._players[other].hp) < int(p.hp):
			lowest = false
			break
	if lowest:
		sim._heal(actor, actor, FU)


static func end_tail(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, MO) or sim._hero_turn.get("b79_mo_offered", false)
			or sim._hero_turn.get("b79_mo_history", []).is_empty() or sim._players[actor].hand.is_empty()):
		return false
	sim._hero_turn.b79_mo_offered = true
	_new(sim, actor, MO, "mo_play", {"history": sim._hero_turn.b79_mo_history.duplicate(true), "index": 0})
	return true


static func copy_nature(form_key: String) -> String:
	if form_key == MO + "_fire":
		return "fire"
	return "thunder" if form_key == MO + "_thunder" else ""


static func _copy_ops(sim, actor: int, f: Dictionary) -> Array[Dictionary]:
	var copy: Dictionary = f.history[int(f.index)]
	var shape := MO if String(copy.nature).is_empty() else MO + "_" + String(copy.nature)
	var rows: Array[Dictionary] = []
	for id: int in sim._players[actor].hand:
		for raw: Dictionary in sim._play_options(actor, -1, "", id, false, String(copy.type), shape):
			var row := raw.duplicate()
			row.action = "sp_kin_mo_use"
			row.skill = shape
			row.direct_material = true
			var label := String(_card(sim, f, "", id).label)
			var names: Array[String] = []
			for peer: int in row.get("targets", [int(row.target)]):
				if peer >= 0 and peer != actor:
					names.append(_name(sim, peer))
			if row.has("collateral_victim"):
				names.append(_name(sim, int(row.collateral_victim)))
			row.label = "%s → %s" % [label, C.card_name(String(copy.type), String(copy.nature))]
			if not names.is_empty():
				row.label += " · " + "、".join(names)
			rows.append(row)
	return rows


static func project(sim, actor: int, state: Dictionary) -> void:
	if _mei(sim, actor) > 0:
		state.meiying = _mei(sim, actor)


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	if not sim._present(owner):
		sim._frames.pop_back()
		return
	var rows: Array[Dictionary] = []
	match String(f.step):
		"chen_pick":
			for peer: int in f.peers:
				if sim._present(peer):
					rows.append(_op(sim, f, "sp_kin_chen_peer", _name(sim, peer), -1, peer))
			_ask(sim, f, owner, rows, "陈情：令另一名角色摸四弃四", true)
		"chen_pay":
			var peer := int(f.helper)
			var rest: int = 4 - f.tossed.size()
			if sim._present(peer) and rest > 0:
				for card: int in sim._native_sp_discard_cards(peer, Ledger.he(sim, peer)):
					rows.append(_card(sim, f, "sp_kin_chen_throw", card))
			if rows.is_empty():
				sim._frames.pop_back()
				if f.tossed.size() == 4 and f.suits.size() == 4 and int(sim._players[int(f.target)].hp) <= 0:
					var victim := int(f.target)
					if sim._present(peer) and sim._present(victim):
						sim._new_frame("card", {"source": peer, "target": victim, "effect": "tao", "material": -1})
						sim._emit("use", {"actor": peer, "target": victim, "card": "tao", "virtual": true, "materials": [], "skill_form": CHEN})
			else:
				_ask(sim, f, peer, rows, "陈情：还需弃置%d张牌" % rest)
		"mo_play":
			if int(f.index) >= f.history.size():
				sim._frames.pop_back()
				return
			rows = _copy_ops(sim, owner, f)
			if rows.is_empty():
				f.index += 1
				return
			_ask(sim, f, owner, rows, "默识：复制出牌阶段使用的第%d张基本牌或普通锦囊" % (int(f.index) + 1), true)
		"fu_offer":
			_ask(sim, f, owner, [_op(sim, f, "sp_kin_fu_begin", "观看五名未登场蜀将")], "是否发动限定技扶汉？", true)
		"fu_choose":
			for hero: String in f.heroes:
				var row := _op(sim, f, "sp_kin_fu_set", String(Hero.profile(hero).name))
				row.hero = hero
				row.id += ":" + hero
				rows.append(row)
			_ask(sim, f, owner, rows, "扶汉：选择替换的武将")
		"shu_peer":
			for peer in _shu_peers(sim, owner):
				rows.append(_op(sim, f, "sp_kin_shu_peer", _name(sim, peer), -1, peer))
			_ask(sim, f, owner, rows, "姝勇：获得另一名角色区域里的一张牌", true)
		"shu_take":
			var peer := int(f.target)
			var choices: Array[Dictionary] = sim._zone_choices(peer, true)
			for zone in choices:
				var label := "暗手牌" if zone.action == "hidden" else C.card_name(String(sim._cards[int(zone.card)].type))
				var row := _op(sim, f, "sp_kin_shu_take", label, int(zone.card), peer)
				row.zone = zone
				rows.append(row)
			_ask(sim, f, owner, rows, "姝勇：选择要取得的牌")
		"zhen_pay":
			for id: int in sim._native_sp_discard_cards(owner, Ledger.he(sim, owner)):
				rows.append(_card(sim, f, "sp_kin_zhen_pay", id))
			_ask(sim, f, owner, rows, "镇南：弃一张牌再造成一点伤害", true)
		"zhen_hit":
			for peer in Ledger.seats(sim, owner):
				rows.append(_op(sim, f, "sp_kin_zhen_hit", _name(sim, peer), -1, peer))
			_ask(sim, f, owner, rows, "镇南：选择受伤害的角色")
		"xu_draw":
			for n in range(1, 4):
				var row := _op(sim, f, "sp_kin_xu_begin", "摸%d张牌并失去%d点体力" % [n, n])
				row.count = n
				row.id += ":%d" % n
				rows.append(row)
			_ask(sim, f, owner, rows, "许身", true)
		"xu_award":
			for n: int in f.gifts:
				for peer: int in f.healers:
					if sim._present(peer):
						var row := _op(sim, f, "sp_kin_xu_gift", "%s → %s" % [GIFT_NAMES[n], _name(sim, peer)], -1, peer)
						row.index = n
						row.id += ":%d" % n
						rows.append(row)
			_ask(sim, f, owner, rows, "许身：向本次濒死中令你回复过体力的角色分配技能", true)
		_:
			sim._frames.pop_back()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var id := int(op.card)
	var peer := int(op.target)
	var p: Dictionary = sim._players[actor]
	match String(op.action):
		"pass":
			if f.step == "mo_play":
				f.index += 1
			else:
				sim._frames.pop_back()
		"sp_kin_chen_peer":
			p.b79_chen_round = sim._round
			f.helper = peer
			f.step = "chen_pay"
			f.tossed = []
			f.suits = {}
			Ledger.skill(sim, actor, CHEN)
			Recon.draw(sim, peer, 4, CHEN)
		"sp_kin_chen_throw":
			var suit := Wu.suit(sim, actor, id)
			f.tossed.append(id)
			f.suits[suit] = true
			sim._discard_held(actor, id, CHEN)
		"sp_kin_mo_use":
			f.index += 1
			sim._play_card(actor, peer, id, String(op.effective), String(op.skill),
				int(op.get("collateral_victim", -1)), false, op.get("targets", []))
		"sp_kin_fu_begin":
			var pool := _shu_pool(sim)
			sim._rng.shuffle(pool)
			f.heroes = pool.slice(0, 5)
			f.step = "fu_choose"
		"sp_kin_fu_set":
			sim._frames.pop_back()
			_replace(sim, actor, String(op.hero))
		"sp_kin_shu_peer":
			f.target = peer
			f.step = "shu_take"
		"sp_kin_shu_take":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, SHU)
			var took: int = sim._snatch_card(actor, peer, op.zone, SHU)
			if took >= 0:
				if int(p.get("b79_shu_round", -1)) != sim._round:
					p.b79_shu_round = sim._round
					p.b79_shu_count = {}
				p.b79_shu_count[peer] = int(p.b79_shu_count.get(peer, 0)) + 1
				if int(p.b79_shu_count[peer]) > 1 and sim._present(peer):
					Recon.draw(sim, peer, 1, SHU)
		"sp_kin_zhen_pay":
			f.step = "zhen_hit"
			Ledger.skill(sim, actor, ZHEN)
			sim._discard_held(actor, id, ZHEN)
		"sp_kin_zhen_hit":
			sim._frames.pop_back()
			sim._new_frame("damage", {"source": actor, "target": peer, "material": -1, "effect": ZHEN, "amount": 1})
		"sp_kin_xu_begin":
			p.b79_xu_used = true
			f.step = "xu_wait"
			Ledger.skill(sim, actor, XU)
			Recon.draw(sim, actor, int(op.count), XU)
			CV.lose_hp(sim, actor, int(op.count), XU)
		"sp_kin_xu_gift":
			var n := int(op.index)
			f.gifts.erase(n)
			var gift := String(GIFTS[n])
			if sim._has_skill(peer, gift, true):
				Recon.draw(sim, peer, 3, XU)
			else:
				var other: Dictionary = sim._players[peer]
				var owned: Array = other.get("hero_gained", [])
				owned.append(gift)
				other.hero_gained = owned
				sim._emit("skill_granted", {"actor": actor, "target": peer, "skill": gift, "source_skill": XU})
