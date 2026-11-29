extends RefCounted
## PC 4.6.1.0: 谋张角 1123–1125 and 12052 (identity 太平要术, not the 国战 cap).
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "pc_native_mougong_daobing"
const ASK := "pc_native_mougong_daobing_choice"
const PLAY := "pc_native_mougong_daobing_play"
const LEI := "mou_leiji"
const GUI := "mou_guidao"
const HUANG := "mou_huangtian"
const ARMOR := "pc_taiping_yaoshu"


static func _marks(sim, actor: int) -> int:
	return int(sim._players[actor].get("b16_daobing", 0))


static func _modify(sim, actor: int, n: int, key: String) -> int:
	var p: Dictionary = sim._players[actor]
	var prev := _marks(sim, actor)
	var now := clampi(prev + n, 0, 8)
	if prev != now:
		p.b16_daobing = now
		if now < prev and actor != sim._active:
			p.b16_daobing_lock = true
		sim._emit("skill_mark", {"actor": actor, "skill": key, "mark": "道兵", "amount": now})
	return now - prev


static func setup(sim) -> void:
	for actor: int in Ledger.seats(sim, sim._active):
		if sim._has_skill(actor, GUI):
			Ledger.skill(sim, actor, GUI)
			_modify(sim, actor, 2, GUI)


static func note_turn(sim, actor: int) -> void:
	sim._players[actor].erase("b16_daobing_lock")


static func prepare(sim, actor: int) -> bool:
	var p: Dictionary = sim._players[actor]
	if (not sim._present(actor) or sim._round != 1 or p.get("b16_huang_granted", false)
			or not sim._native_lord_eligible(actor, HUANG)):
		return false
	p.b16_huang_granted = true
	if sim._native_area_closed(actor, "armor") or sim._cards.any(func(c: Dictionary) -> bool: return c.type == ARMOR):
		return false
	Ledger.skill(sim, actor, HUANG)
	var id: int = sim._new_physical_card(["heart", 3, ARMOR])
	sim._ordering.append(id)
	sim._equip_ordered(actor, id)
	return true


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if _marks(sim, actor) >= 4 and sim._has_skill(actor, LEI) and not Ledger.seats(sim, actor, false).is_empty():
		opts.append(sim._opt(PLAY, -1, -1, LEI, LEI))


static func begin_play(sim, actor: int) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": LEI, "step": "lei_peer"})


static func armor_prevents(sim, f: Dictionary) -> bool:
	var target := int(f.target)
	if (f.get("ignore_armor", false) or String(f.get("nature", "")).is_empty()
			or sim._effect_armor(target) != ARMOR):
		return false
	Ledger.skill(sim, target, ARMOR)
	sim._emit("damage_prevented", {"actor": f.source, "target": target, "card": f.effect, "skill": ARMOR})
	sim._frames.pop_back()
	return true


static func armor_bonus(sim, actor: int) -> int:
	if sim._equipment(actor, "armor") != ARMOR:
		return 0
	var camps := {}
	for player: Dictionary in sim._players:
		var seat := int(player.id)
		if sim._present(seat):
			var faction: String = sim._effective_faction(seat)
			if not faction.is_empty():
				camps[faction] = true
	return maxi(0, camps.size() - 1)


static func armor_loss(sim, actor: int) -> void:
	if not sim._present(actor):
		return
	var pending: Array = sim._v5_state.get("b16_armor_lost", [])
	pending.append(actor)
	sim._v5_state.b16_armor_lost = pending


static func flush(sim) -> bool:
	var pending: Array = sim._v5_state.get("b16_armor_lost", [])
	while not pending.is_empty():
		var actor := int(pending.pop_front())
		if not sim._present(actor):
			continue
		Ledger.skill(sim, actor, ARMOR)
		sim._draw(actor, 2)
		if int(sim._players[actor].hp) > 1:
			CV.lose_hp(sim, actor, 1, ARMOR)
		return true
	sim._v5_state.erase("b16_armor_lost")
	return false


static func offer_prevent(sim, f: Dictionary, amount: int) -> bool:
	var owner := int(f.target)
	if (amount <= 0 or int(f.get("b16_gui_asked", -1)) == owner or not sim._present(owner)
			or _marks(sim, owner) < 2 or not sim._has_skill(owner, GUI)):
		return false
	f.b16_gui_asked = owner
	f.amount = amount
	f.step = "b16_damage_resume"
	sim._new_frame(FRAME, {"source": owner, "target": int(f.source), "effect": GUI, "step": "gui_guard", "hit": f})
	return true


static func on_damage(sim, f: Dictionary) -> void:
	if f.get("b16_daobing_done", false) or int(f.get("amount", 1)) <= 0:
		return
	f.b16_daobing_done = true
	var elemental := not String(f.get("nature", "")).is_empty()
	var source := int(f.source)
	var qun: bool = source >= 0 and source < sim._seat_count and sim._effective_faction(source) == "群"
	for actor: int in Ledger.seats(sim, sim._active):
		if not sim._has_skill(actor, GUI):
			continue
		var p: Dictionary = sim._players[actor]
		if elemental and _marks(sim, actor) < 8 and not p.get("b16_daobing_lock", false):
			Ledger.skill(sim, actor, GUI)
			_modify(sim, actor, 1, GUI)
		if not qun or source == actor or _marks(sim, actor) >= 8 or not sim._native_lord_eligible(actor, HUANG):
			continue
		var count := int(p.get("b16_huang_gains", 0)) if int(p.get("b16_huang_round", -1)) == sim._round else 0
		var give := mini(4 - count, 2)
		if give > 0:
			Ledger.skill(sim, actor, HUANG)
			var awarded := _modify(sim, actor, give, HUANG)
			p.b16_huang_round = sim._round
			p.b16_huang_gains = count + awarded


static func project(p: Dictionary, state: Dictionary) -> void:
	if p.has("b16_daobing"):
		state.daobing = int(p.b16_daobing)
		state.daobing_gain_locked = bool(p.get("b16_daobing_lock", false))


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	if f.step == "lei_peer":
		opts = Ledger._peers(sim, f, Ledger.seats(sim, actor, false))
	else:
		var op := Ledger.op(sim, f, "invoke")
		op.label = "弃置两个道兵防止伤害"
		opts.append(op)
	Ledger.ask(sim, f, actor, opts, true, ASK)
	if f.step == "gui_guard":
		sim._choice.damage_amount = int(f.hit.amount)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	sim._frames.pop_back()
	if op.action == "pass":
		return
	if f.step == "lei_peer":
		Ledger.skill(sim, actor, LEI)
		_modify(sim, actor, -4, LEI)
		sim._new_frame("damage", {"source": actor, "target": int(op.target),
			"effect": LEI, "material": -1, "nature": "thunder", "amount": 1})
	else:
		var hit: Dictionary = sim._frames.pop_back()
		Ledger.skill(sim, actor, GUI)
		_modify(sim, actor, -2, GUI)
		sim._emit("damage_prevented", {"actor": hit.source, "target": actor, "card": hit.effect, "skill": GUI})
