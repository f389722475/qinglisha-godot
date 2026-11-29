extends RefCounted
## PC 12059–12061 (杜预), 775 (张让). The real chosen card pays once;
## its use/response goes through the ordinary military targeting, resolution and discard lanes.
const F := preload("res://rules/pc_native_batch04_choices.gd")
const L := preload("res://rules/pc_native_ledger_rules.gd")
const Cast := preload("res://rules/pc_native_batch04_cast.gd")
const Gifts := preload("res://rules/pc_native_batch04_gifts.gd")
const T := preload("res://rules/pc_native_turn_rules.gd")
const Cap := preload("res://rules/pc_native_divine_awakening_rules.gd")
const HP := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "b5_native_transform"
const ASK := "pc_native_zhi5_transform_choice"
const PLAY := "pc_native_zhi5_transform_play"
const DEPOT := "zhi_wuku"
const AWAKEN := "zhi_sanchen"
const MIE := "zhi_miewu"
const TAO := "yj5_taoluan"


static func uses(key: String) -> bool:
	return key in [MIE, TAO]


static func ready(sim, a: int, key: String) -> bool:
	if a < 0 or not sim._present(a) or not sim._has_skill(a, key):
		return false
	var p: Dictionary = sim._players[a]
	if key == MIE:
		return int(p.get("b5_depot", 0)) > 0 and p.get("b5_miewu_turn", -1) != sim._turn
	if key == TAO and p.get("b5_taoluan_off", -1) != sim._turn:
		return not sim._players.any(func(o: Dictionary) -> bool: return sim._present(int(o.id)) and o.hp <= 0)
	return false


static func _name_ok(sim, a: int, key: String, card: String) -> bool:
	var kind := String(F.C.definition(card).get("kind", ""))
	if kind not in ["basic", "trick", "delayed"]:
		return false
	return key == MIE or (kind != "delayed" and card not in sim._players[a].get("b5_taoluan_names", []))


static func _material(sim, a: int, id: int, using_card: bool) -> bool:
	return id in Gifts.transferable(sim, a) and sim._native_material_allowed(a, id, using_card)


static func _paid_weapon(sim, a: int, id: int) -> String:
	return "" if id == int(sim._players[a].get("weapon", -1)) else String(sim._equipment(a, "weapon"))


static func _paid_range(sim, a: int, t: int, id: int) -> bool:
	var p: Dictionary = sim._players[a]
	var mount := id in [int(p.get("offensive_mount", -1)), int(p.get("combined_mount", -1))]
	return sim._sha_in_range(a, t, _paid_weapon(sim, a, id), mount) and sim._native_target_allowed(a, t, "sha", not F.C.is_red(Gifts.Wu.suit(sim, a, id)))


static func _opts(sim, a: int, key: String, id: int, card: String) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	if not _name_ok(sim, a, key, card):
		return opts
	if F.C.DELAYED.has(card):
		for t: int in L.seats(sim, a):
			if sim._can_place_judgment(a, sim._players[t], card) and Cast.permitted(sim, a, card, [id], [t], key):
				opts.append(Cast.V._trick_opt(sim, {"effect": key}, card, [t]))
	elif card in ["nanman", "wanjian", "taoyuan", "wugu", "putiantongqing"]:
		var black := not F.C.is_red(Gifts.Wu.suit(sim, a, id))
		var targets := L.seats(sim, a, not F.C.PC_AOE_RESPONSES.has(card)).filter(func(t: int) -> bool: return sim._native_target_allowed(a, t, card, black))
		if (card != "putiantongqing" or sim._supports_special_card(card)) and Cast.permitted(sim, a, card, [id], targets, key):
			opts.append(Cast.V._trick_opt(sim, {"effect": key}, card, targets))
	else:
		opts = Cast.options(sim, a, key, card, [id])
	if card == "sha":
		opts = opts.filter(func(o: Dictionary) -> bool:
			return _paid_range(sim, a, int(o.target), id) and sim._native_free_sha(a, int(o.target), _paid_weapon(sim, a, id)))
	for opt in opts:
		opt.action = "zhi5_form_cast"
	return opts


static func _names(sim, a: int, key: String, id: int) -> Array[String]:
	var result: Array[String] = []
	var scan: Array = Cast.BASIC.duplicate()
	scan.append_array(Cast.names(sim, "trick"))
	if key == MIE:
		scan.append_array(Cast.names(sim, "delayed"))
	for k: String in scan:
		if not _opts(sim, a, key, id, k).is_empty():
			result.append(k)
	return result


static func append_play(sim, a: int, opts: Array[Dictionary]) -> void:
	if sim._native_no_more_uses(a):
		return
	for key: String in [MIE, TAO]:
		if not ready(sim, a, key):
			continue
		for id: int in Gifts.transferable(sim, a):
			if _material(sim, a, id, true) and not _names(sim, a, key, id).is_empty():
				opts.append(F.root(sim, PLAY, key, "灭吴：转化一张牌" if key == MIE else "滔乱：声明未用过的牌名"))
				break


static func responses(sim, a: int, card: String, using_card: bool, sha_target: int, options: Array[Dictionary]) -> void:
	for key: String in [MIE, TAO]:
		if not ready(sim, a, key) or not _name_ok(sim, a, key, card):
			continue
		if using_card and sim._native_no_more_uses(a):
			continue
		for id: int in Gifts.transferable(sim, a):
			if using_card and card == "sha" and sha_target >= 0 and not _paid_range(sim, a, sha_target, id):continue
			if _material(sim, a, id, using_card):
				var op: Dictionary = sim._sha_option("respond", id, -1, key, a) if card == "sha" else sim._opt("respond", id, -1, card, key)
				op.shown = Gifts.Wu.face(sim, a, id)
				op.label = ("灭吴" if key == MIE else "滔乱") + " · " + F.C.card_name(card)
				options.append(op)


static func commit(sim, a: int, key: String, card: String) -> void:
	var p: Dictionary = sim._players[a]
	if key == MIE:
		p.b5_depot = int(p.get("b5_depot", 0)) - 1
		p.b5_miewu_turn = sim._turn
	else:
		var names: Array = p.get("b5_taoluan_names", [])
		if card not in names:
			names.append(card)
		p.b5_taoluan_names = names


static func equip_used(sim, event: Dictionary) -> void:
	# Installation ("equip") can also be a skill move. Only a use of an equipment card qualifies.
	if F.Cat.category(String(event.get("card", ""))) != 2:
		return
	for seat: int in L.seats(sim, sim._active):
		var p: Dictionary = sim._players[seat]
		if sim._has_skill(seat, DEPOT) and int(p.get("b5_depot", 0)) < 3:
			p.b5_depot = int(p.get("b5_depot", 0)) + 1
			sim._emit("skill", {"actor": seat, "skill": DEPOT, "stock": p.b5_depot})


static func end_phase(sim, a: int) -> bool:
	var p: Dictionary = sim._players[a]
	if not sim._has_skill(a, AWAKEN) or p.get("b5_sanchen", false) or int(p.get("b5_depot", 0)) < 3:
		return false
	p.b5_sanchen = true
	L.skill(sim, a, AWAKEN)
	Cap.max_hp(sim, a, 1, AWAKEN)
	sim._heal(a, a, AWAKEN)
	T.add_skill(sim, a, MIE, AWAKEN)
	return true


static func scheduled(sim, a: int, key: String, card: String) -> void:
	if not uses(key):
		return
	var q: Array = sim._v5_state.get("b5_cast_after", [])
	q.append([a, key, card])
	sim._v5_state.b5_cast_after = q


static func flush(sim) -> bool:
	if not sim._v5_state.has("b5_cast_after"):
		return false
	var q: Array = sim._v5_state.b5_cast_after
	if q.is_empty():
		sim._v5_state.erase("b5_cast_after")
		return false
	var row: Array = q.pop_front()
	var a := int(row[0])
	if sim._present(a):
		if row[1] == MIE:
			sim._draw(a, 1, [], MIE)
		elif not L.seats(sim, a, false).is_empty():
			F.start(sim, FRAME, a, TAO, "choose_debtor", {"category": F.Cat.category(String(row[2]))})
	return true


static func open(sim, a: int, key: String) -> void:
	F.start(sim, FRAME, a, key, "material")


static func step(sim, f: Dictionary) -> void:
	var a := int(f.source)
	if not sim._present(a):
		F.close(sim)
		return
	var owner := a
	var opts: Array[Dictionary] = []
	var optional := true
	var hint := ""
	match String(f.step):
		"material":
			for id: int in Gifts.transferable(sim, a):
				if _material(sim, a, id, true) and not _names(sim, a, f.effect, id).is_empty():
					opts.append(F.card_option(sim, f, "zhi5_form_material", id))
			hint = "选择用来转化的牌"
		"name":
			for card in _names(sim, a, f.effect, f.cost):
				var opt := F.choice(sim, f, "zhi5_form_name", F.C.card_name(card))
				opt.card_key = card
				opt.id += ":" + card
				opts.append(opt)
			hint = "选择要使用的牌名"
		"cast":
			opts = _opts(sim, a, f.effect, f.cost, f.card_key)
			hint = "选择这张牌的合法目标"
		"choose_debtor":
			optional = false
			for t: int in L.seats(sim, a, false):
				opts.append(F.peer_option(sim, f, "zhi5_taoluan_debtor", t))
			hint = "滔乱：指定一名其他角色"
		"debt":
			owner = int(f.peer)
			optional = false
			if not sim._present(owner):
				f.step = "choose_debtor"
				return
			for id: int in Gifts.transferable(sim, owner):
				if F.Cat.category(String(sim._cards[id].type)) != int(f.category):
					opts.append(F.card_option(sim, f, "zhi5_taoluan_give", id))
			opts.append(F.choice(sim, f, "zhi5_taoluan_refuse", "不交牌：发动者失去1点体力，本回合滔乱失效"))
			hint = "交给发动者一张类别不同的牌，或拒绝"
	F.ask(sim, f, owner, opts, optional, ASK, hint)


static func apply(sim, owner: int, op: Dictionary, f: Dictionary) -> void:
	var a := int(f.source)
	match String(op.action):
		"pass": F.close(sim)
		"zhi5_form_material":
			f.cost = int(op.card)
			f.step = "name"
		"zhi5_form_name":
			f.card_key = String(op.card_key)
			f.step = "cast"
		"zhi5_form_cast":
			var key := String(f.effect)
			var id := int(f.cost)
			F.close(sim)
			if not ready(sim, a, key) or not _material(sim, a, id, true):
				return
			commit(sim, a, key, String(op.effective))
			L.skill(sim, a, key)
			Cast.cast(sim, a, key, op, [id], false, {"b5_declared_form": key})
		"zhi5_taoluan_debtor":
			f.peer = int(op.target)
			f.step = "debt"
		"zhi5_taoluan_give":
			F.close(sim)
			L.give(sim, owner, a, int(op.card), TAO)
		"zhi5_taoluan_refuse":
			F.close(sim)
			sim._players[a].b5_taoluan_off = sim._turn
			HP.lose_hp(sim, a, 1, TAO)


static func project(sim, a: int, out: Dictionary) -> void:
	var p: Dictionary = sim._players[a]
	if p.has("b5_depot"):
		out.wuku_marks = p.b5_depot
	if p.has("b5_taoluan_names"):
		out.taoluan_names = p.b5_taoluan_names.duplicate()
