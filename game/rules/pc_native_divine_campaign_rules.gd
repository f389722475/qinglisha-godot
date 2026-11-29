extends RefCounted
## PC 439/440: compulsory Dragon Rage, chain preservation and stratagem spend.

const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wake := preload("res://rules/pc_native_divine_awakening_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const TargetDraft := preload("res://content/pc_target_draft.gd")
const FRAME := "pc_native_divine_campaign"
const ASK := "pc_native_divine_campaign_choice"
const PLAY := "pc_native_divine_campaign_play"
const LONG := "shen_longnu"
const FIRE := "shen_longnu_fire"
const THUNDER := "shen_longnu_thunder"
const CAMP := "shen_jieying_liu"
const JUN := "shen_junlue"
const CUI := "shen_cuike"
const ZHAN := "shen_zhanhuo"


static func _frame(sim, actor: int, target: int, key: String, stage: String, fields := {}) -> void:
	var out := {"source": actor, "target": target, "effect": key, "step": stage}
	out.merge(fields, true)
	sim._new_frame(FRAME, out)


static func setup(sim) -> void:
	if sim._v5_state.get("b42_init", false):
		return
	sim._v5_state.b42_init = true
	for actor: int in Ledger.seats(sim, sim._active):
		if sim._has_skill(actor, CAMP):
			Ledger.skill(sim, actor, CAMP)
			sim._set_linked(actor, true, CAMP)


static func _phase(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func form(sim, actor: int, id: int) -> String:
	var p: Dictionary = sim._players[actor]
	if id < 0 or not sim._has_skill(actor, LONG) or int(p.get("b42_long_turn", -1)) != sim._turn:
		return ""
	if p.b42_mode == "fire" and id in p.hand and C.is_red(Wu.suit(sim, actor, id)):
		return FIRE
	if p.b42_mode == "thunder" and C.definition(sim._cards[id].type).kind in ["trick", "delayed"] and id in p.hand:
		return THUNDER
	return ""


static func hand_convert_nature(sim, actor: int, id: int) -> String:
	# LongNu:_checkConvertEnable limits the face overlay to own play stage
	# and a local USE/PLAY request. The rule's turn marker is deliberately
	# wider than visual eligibility; reuse the existing material predicate.
	if (actor < 0 or actor >= sim._seat_count or not sim._present(actor)
			or sim._phase != "play" or sim._active != actor or not Ledger.hand_use_window(sim, actor)):
		return ""
	return nature(form(sim, actor, id))


static func nature(skill: String) -> String:
	return "fire" if skill == FIRE else "thunder" if skill == THUNDER else ""


static func unclinch(sim, target: int) -> bool:
	return target >= 0 and sim._has_skill(target, CAMP)


static func linked_bonus(sim, target: int) -> int:
	if not sim._players[target].linked:
		return 0
	var n := 0
	for owner: int in Ledger.seats(sim, target):
		if sim._has_skill(owner, CAMP):
			n += 2
	return n


static func relink(sim, target: int, f: Dictionary) -> void:
	if f.get("nature") in ["fire", "thunder"] and sim._present(target) and unclinch(sim, target):
		sim._set_linked(target, true, CAMP)


static func _marks(sim, actor: int) -> int:
	return int(sim._players[actor].get("b42_jun", 0))


static func _change(sim, actor: int, delta: int, key: String) -> void:
	var p: Dictionary = sim._players[actor]
	p.b42_jun = maxi(0, _marks(sim, actor) + delta)
	sim._emit("skill_mark", {"actor": actor, "skill": key, "mark": "军略", "amount": p.b42_jun}, delta > 0 and key == JUN)


static func committed(sim, source: int, target: int, amount: int) -> void:
	if amount <= 0:
		return
	if source >= 0 and sim._present(source) and sim._has_skill(source, JUN):
		_change(sim, source, amount, JUN)
	if target != source and sim._has_skill(target, JUN):
		_change(sim, target, amount, JUN)


static func play_begin(sim, actor: int) -> bool:
	var p: Dictionary = sim._players[actor]
	if sim._has_skill(actor, LONG) and int(sim._hero_turn.used.get(LONG, -1)) != _phase(sim):
		sim._hero_turn.used[LONG] = _phase(sim)
		p.b42_mode = "fire" if not p.get("b42_next_thunder", false) else "thunder"
		p.b42_next_thunder = not p.get("b42_next_thunder", false)
		p.b42_long_turn = sim._turn
		Ledger.skill(sim, actor, LONG)
		_frame(sim, actor, -1, LONG, "longnu_draw")
		if p.b42_mode == "fire":
			CV.lose_hp(sim, actor, 1, LONG)
		else:
			Wake.max_hp(sim, actor, -1, LONG)
		return true
	if sim._has_skill(actor, CUI) and int(sim._hero_turn.used.get(CUI, -1)) != _phase(sim):
		sim._hero_turn.used[CUI] = _phase(sim)
		var mark := _marks(sim, actor)
		_frame(sim, actor, -1, CUI, "cuike_peer", {"odd": mark % 2 == 1})
		return true
	return false


static func end_phase(sim, actor: int) -> bool:
	if not sim._present(actor) or not sim._has_skill(actor, CAMP) or sim._hero_turn.used.get(CAMP, false):
		return false
	sim._hero_turn.used[CAMP] = true
	var targets := Ledger.seats(sim, actor, false).filter(func(seat: int) -> bool: return not sim._players[seat].linked)
	if targets.is_empty():
		return false
	_frame(sim, actor, -1, CAMP, "liu_camp_peer", {"peers": targets})
	return true


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if (sim._has_skill(actor, ZHAN) and not sim._players[actor].get("b42_zhan_used", false) and _marks(sim, actor) > 0
			and Ledger.seats(sim, actor).any(func(peer: int) -> bool: return sim._players[peer].linked)):
		opts.append(sim._opt(PLAY, -1, -1, ZHAN, ZHAN))


static func play(sim, actor: int) -> void:
	_frame(sim, actor, -1, ZHAN, "zhanhuo_peers", {"peers": [], "count": _marks(sim, actor)})


static func zhan_first(d: Dictionary) -> bool:
	return (d.get("kind") == ASK and d.get("effect") == ZHAN
		and d.get("stage") == "zhanhuo_peers")


static func zhan_second(d: Dictionary) -> bool:
	return (d.get("kind") == ASK and d.get("effect") == ZHAN
		and d.get("stage") == "zhanhuo_fire")


static func zhan_target_draft(sim, f: Dictionary, d: Dictionary) -> Dictionary:
	if (f.get("kind") != FRAME or f.get("step") != d.get("stage")
			or f.get("effect") != ZHAN or f.get("source", -1) != d.get("actor", -2)):
		return {}
	# CGsRoleSpellOptRep takes exactly one of the receipt-supplied seats (132–139).
	if zhan_second(d):
		var fire := TargetDraft.from_options(d, "choose_peer", 1, "请选择其中一名角色，对其造成1点火焰伤害")
		if not fire.is_empty():
			fire.can_cancel = false # ZhanHuo:27–33.
		return fire
	if not zhan_first(d):
		return {}
	var count := mini(int(f.count), _marks(sim, int(d.actor)))
	if count <= 0:
		return {}
	# Retail commits the collected portraits in PubGsCUseSpell (ZhanHuo:115–131).
	return TargetDraft.from_options(d, "choose_peer", count, "请选择至多%d名处于连环状态的角色" % count)


static func _damage(sim, actor: int, target: int, key: String, fire := false) -> void:
	var data := {"source": actor, "target": target, "effect": key, "material": -1, "amount": 1}
	if fire:
		data.nature = "fire"
	sim._new_frame("damage", data)


static func _zhan_commit(sim, f: Dictionary, actor: int) -> void:
	sim._players[actor].b42_zhan_used = true
	_change(sim, actor, -_marks(sim, actor), ZHAN)
	Ledger.skill(sim, actor, ZHAN)
	f.step = "zhanhuo_fire"
	sim._native_move_begin()
	var heals: Array[int] = []
	for peer: int in f.peers:
		for slot: String in sim._equip_slots():
			if sim._discard_equipment(peer, slot, ZHAN, true, actor) and peer not in heals:
				heals.append(peer)
	sim._native_move_end()
	for peer: int in heals:
		sim._heal(peer, peer, "baiyin")


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	var optional := true
	match String(f.step):
		"longnu_draw":
			sim._frames.pop_back()
			if sim._present(actor):
				sim._draw(actor, 1)
			return
		"liu_camp_peer":
			opts = Ledger._peers(sim, f, f.peers)
			optional = false
		"cuike_peer":
			for peer: int in Ledger.seats(sim, actor):
				if f.odd or not sim._players[peer].linked or not sim._zone_choices(peer, true, actor).is_empty():
					opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
			if opts.is_empty():
				f.step = "cuike_big"
				return
		"cuike_strip":
			opts = sim._zone_choices(int(f.target), true, actor)
			if opts.is_empty():
				f.step = "cuike_big"
				return
			optional = false
		"cuike_big":
			if not sim._present(actor) or _marks(sim, actor) <= 7 or Ledger.seats(sim, actor, false).is_empty():
				sim._frames.pop_back()
				return
			opts.append(Ledger.op(sim, f, "invoke"))
		"cuike_blast":
			if f.peers.is_empty():
				sim._frames.pop_back()
				return
			var peer := int(f.peers.pop_front())
			if sim._present(peer):
				_damage(sim, actor, peer, CUI)
			return
		"zhanhuo_peers":
			if f.peers.size() < int(f.count):
				for peer: int in Ledger.seats(sim, actor):
					if sim._players[peer].linked and peer not in f.peers:
						opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
			if not f.peers.is_empty():
				opts.append(Ledger.op(sim, f, "commit"))
		"zhanhuo_fire":
			opts = Ledger._peers(sim, f, f.peers)
			optional = false
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		if f.step == "cuike_peer":
			sim._choice.odd = f.odd
		if f.step == "zhanhuo_peers":
			sim._choice.amount = f.count
			sim._choice.selected_count = f.peers.size()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass" or (op.action == TargetDraft.CANCEL and f.step == "zhanhuo_peers"):
		if f.step == "cuike_peer":
			f.step = "cuike_big"
		else:
			sim._frames.pop_back()
		return
	match String(f.step):
		"liu_camp_peer":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, CAMP)
			sim._set_linked(int(op.target), true, CAMP)
		"cuike_peer":
			Ledger.skill(sim, actor, CUI)
			f.target = int(op.target)
			if f.odd:
				f.step = "cuike_big"
				_damage(sim, actor, int(f.target), CUI)
			else:
				sim._set_linked(int(f.target), true, CUI)
				f.step = "cuike_strip"
		"cuike_strip":
			sim._remove_zone_card(int(f.target), op, CUI, actor)
			f.step = "cuike_big"
		"cuike_big":
			_change(sim, actor, -_marks(sim, actor), CUI)
			Ledger.skill(sim, actor, CUI)
			f.peers = Ledger.seats(sim, actor, false)
			f.step = "cuike_blast"
		"zhanhuo_peers":
			if op.action == TargetDraft.COMMIT:
				f.peers = op.targets.duplicate()
				_zhan_commit(sim, f, actor)
			elif op.action == "commit":
				_zhan_commit(sim, f, actor)
			else:
				f.peers.append(int(op.target))
		"zhanhuo_fire":
			sim._frames.pop_back()
			var target := int(op.targets[0]) if op.action == TargetDraft.COMMIT else int(op.target)
			_damage(sim, actor, target, ZHAN, true)
