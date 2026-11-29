extends RefCounted
## The SP vital-stat/phase group. The replay seed owns random damage, and
## stored cards use the ordinary physical zones, not display-only counters.
const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Awake := preload("res://rules/pc_native_divine_awakening_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const Life := preload("res://rules/pc_card_variant_rules.gd")

const FRAME := "pc_native_sp_vitals"
const ASK := "pc_native_sp_vitals_choice"
const CAN := "sp_canshi"
const HAI := "sp_chouhai"
const GUI := "sp_guiming"
const KUN := "sp_kunfen_255"
const KUN_UP := "sp_kunfen_256"
const LIANG := "sp_fengliang"
const RAN := "sp_ranshang"
const HAN := "sp_hanyong"
const TUI := "sp_tuifeng"
const LANG := "sp_langxi"
const YI := "sp_yisuan"
const BURN := "b52_ran"
const EDGE := "锋"


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _start(sim, seat: int, skill: String, which: String, extra: Dictionary = {}) -> void:
	var data := {"source": seat, "target": -1, "effect": skill, "step": which}
	data.merge(extra, true)
	sim._new_frame(FRAME, data)


static func _label(sim, peer: int) -> String:
	return String(sim._hero_profile(sim._players[peer].hero).name)


static func _choice(sim, f: Dictionary, action: String, caption: String, id := -1, target := -1) -> Dictionary:
	var option := Ledger.op(sim, f, action, id, target)
	option.label = caption
	return option


static func _card_option(sim, f: Dictionary, action: String, id: int, caption: String) -> Dictionary:
	var face: Dictionary = sim._public_card(id)
	var op := _choice(sim, f, action, "%s %s%s【%s】" % [caption, C.SUITS.get(face.suit, ""),
		C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))], id)
	op.direct_material = true
	return op


static func _ask(sim, f: Dictionary, actor: int, opts: Array[Dictionary], hint: String, optional := false) -> void:
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if not sim._choice.is_empty():
		sim._choice.hint = hint


static func lost_skill(sim, actor: int, skill: String) -> bool:
	return skill == KUN and sim._players[actor].get("awoke_sp_fengliang", false)


static func awake(sim, owner: int) -> bool:
	var p: Dictionary = sim._players[owner]
	if (not sim._present(owner) or p.get("awoke_sp_fengliang", false) or not sim._has_skill(owner, LIANG)
			or not Awake.condition(sim, owner, LIANG, int(p.hp) <= 0)):
		return false
	p.awoke_sp_fengliang = true
	Ledger.skill(sim, owner, LIANG)
	Awake.max_hp(sim, owner, -1, LIANG)
	if not sim._present(owner):
		return true
	sim._heal(owner, owner, LIANG, maxi(0, 2 - int(p.hp)))
	Turn.add_skill(sim, owner, "tiaoxin", LIANG)
	Turn.add_skill(sim, owner, KUN_UP, LIANG)
	return true


static func _gain_burn(sim, actor: int, amount: int, factor: String) -> void:
	var p: Dictionary = sim._players[actor]
	p[BURN] = int(p.get(BURN, 0)) + amount
	sim._emit("skill_mark", {"actor": actor, "skill": factor, "mark": "燃", "amount": int(p[BURN])})


static func project(sim, actor: int, state: Dictionary) -> void:
	var p: Dictionary = sim._players[actor]
	if p.has(BURN):
		state.ranshang = int(p[BURN])
	if p.get("awoke_sp_fengliang", false):
		state.kunfen_level = 2


static func offer_end(sim, actor: int) -> bool:
	if not sim._present(actor):
		return false
	var count := int(sim._players[actor].get(BURN, 0))
	if count > 0 and not sim._hero_turn.get("b52_ran_paid", false) and sim._has_skill(actor, RAN):
		sim._hero_turn.b52_ran_paid = true
		_start(sim, actor, RAN, "ran_loss", {"count": count})
		return true
	if not sim._hero_turn.get("b52_kun_seen", false):
		if sim._has_skill(actor, KUN_UP):
			sim._hero_turn.b52_kun_seen = true
			_start(sim, actor, KUN_UP, "kun_offer")
			return true
		if sim._has_skill(actor, KUN):
			sim._hero_turn.b52_kun_seen = true
			_start(sim, actor, KUN, "kun_loss")
			return true
	return false


static func _lose_then(sim, f: Dictionary, actor: int, amount: int, next: String) -> void:
	f.step = next
	Ledger.skill(sim, actor, f.effect)
	Life.lose_hp(sim, actor, amount, f.effect)


static func _discard_edges(sim, actor: int, cards: Array) -> void:
	if sim._native_batch05():sim.Dong11.movement(sim,true)
	for id: int in cards.duplicate():
		cards.erase(id)
		sim._raw_discard(id)
		if sim._native_batch05() and id in sim._discard:sim.Dong11.entered(sim,id,false,false)
		sim._emit("general_discard", {"actor": actor, "pile": EDGE, "shown": sim._public_card(id), "skill": TUI})
	if sim._native_batch05():sim.Dong11.movement(sim,false)
	Ledger.pile_changed(sim, true)


static func prepare(sim, actor: int) -> bool:
	if not sim._present(actor):
		return false
	var cards := Ledger.pile(sim, actor, EDGE)
	if not cards.is_empty() and sim._has_skill(actor, TUI) and not sim._hero_turn.get("b52_feng_done", false):
		sim._hero_turn.b52_feng_done = true
		var amount := cards.size()
		sim._hero_turn.b52_feng_extra = amount
		Ledger.skill(sim, actor, TUI)
		_discard_edges(sim, actor, cards)
		sim._draw(actor, amount * 2)
		return true
	if sim._has_skill(actor, LANG) and not sim._hero_turn.get("b52_lang_seen", false):
		sim._hero_turn.b52_lang_seen = true
		if not _lang_targets(sim, actor).is_empty():
			_start(sim, actor, LANG, "lang_peer")
			return true
	return false


static func _lang_targets(sim, actor: int) -> Array[int]:
	var hp := int(sim._players[actor].hp)
	return Ledger.seats(sim, actor, false).filter(func(peer: int) -> bool: return int(sim._players[peer].hp) <= hp)


static func extra_sha(sim, actor: int) -> int:
	return int(sim._hero_turn.get("b52_feng_extra", 0)) if actor == sim._active else 0


static func after_damage(sim, f: Dictionary) -> bool:
	var actor := int(f.target)
	if not sim._present(actor):
		return false
	if f.get("nature", "") == "fire" and not f.get("b52_ran_recorded", false) and sim._has_skill(actor, RAN):
		f.b52_ran_recorded = true
		Ledger.skill(sim, actor, RAN)
		_gain_burn(sim, actor, int(f.amount), RAN)
	var n := int(f.get("b52_feng_checked", 0))
	if n < int(f.amount) and sim._has_skill(actor, TUI) and not Ledger.he(sim, actor).is_empty():
		f.b52_feng_checked = n + 1
		_start(sim, actor, TUI, "feng_keep")
		return true
	return false


static func boost_damage(sim, f: Dictionary) -> void:
	var actor := int(f.target)
	if sim._present(actor) and sim._players[actor].hand.is_empty() and sim._has_skill(actor, HAI):
		Ledger.skill(sim, actor, HAI)
		f.amount = int(f.get("amount", 1)) + 1


static func offer_card(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	if (actor < 0 or not sim._present(actor) or not sim._has_skill(actor, HAN) or f.get("b52_checked", false)
			or f.get("delay_resolution", false) or not sim._can_recover(actor) or sim._native_declared_targets(f).size() < 2):
		return false
	f.b52_checked = true
	_start(sim, actor, HAN, "han_offer", {"parent_card": f})
	return true


static func offer_finish(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	if (actor != sim._active or sim._phase != "play" or not sim._present(actor) or not sim._has_skill(actor, YI)
			or f.get("delay_resolution", false) or f.get("b52_yi_seen", false)
			or int(sim._hero_turn.used.get(YI, -1)) == _epoch(sim)
			or C.definition(f.effect).get("kind", "") not in ["trick", "delayed"]):
		return false
	var ids: Array = f.get("materials", [int(f.material)]).filter(func(id: int) -> bool: return sim._ordering.has(id))
	if ids.is_empty():
		return false
	f.b52_yi_seen = true
	_start(sim, actor, YI, "yi_take", {"incoming": ids})
	return true


static func draw_amount(sim, actor: int, initial: int) -> int:
	return int(sim._hero_turn.get("b52_canshi_draw", initial)) if actor == sim._active else initial


static func offer_draw(sim, actor: int) -> bool:
	if not sim._present(actor) or sim._hero_turn.get("b52_canshi_seen", false) or not sim._has_skill(actor, CAN):
		return false
	sim._hero_turn.b52_canshi_seen = true
	var n := 0
	var guiming: bool = actor == sim._lord and sim._has_skill(actor, GUI)
	for peer: int in Ledger.seats(sim, actor):
		if sim._can_recover(peer) or (guiming and peer != actor and sim._effective_faction(peer) == "吴"):
			n += 1
	_start(sim, actor, CAN, "can_offer", {"amount": n})
	return true


static func observe_use(sim, kind: String, event: Dictionary) -> void:
	if (kind not in ["use", "respond"] or not sim._hero_turn.has("b52_canshi_draw")
			or int(sim._hero_turn.get("turn", -1)) != sim._turn or int(event.get("actor", -1)) != sim._active):
		return
	var effect := String(event.get("card", ""))
	# Duel/Nanman Sha and Wanjian's Shan are played, not uses. A rescue,
	# counterspell and Shan offsetting Sha are uses from a reply window.
	var use: bool = kind == "use" or (kind == "respond" and (effect in ["tao", "jiu", "wuxie"]
		or (effect == "shan" and not sim._frames.is_empty() and sim._frames.back().get("effect", "") == "sha")))
	if use and C.definition(effect).get("kind", "") in ["basic", "trick", "delayed"]:
		sim._hero_turn.b52_tax = int(sim._hero_turn.get("b52_tax", 0)) + 1


static func flush(sim) -> bool:
	var due := int(sim._hero_turn.get("b52_tax", 0))
	if due < 1:
		return false
	sim._hero_turn.b52_tax = due - 1
	if not sim._present(sim._active) or Ledger.he(sim, sim._active).is_empty():
		return due > 1
	_start(sim, sim._active, CAN, "can_due")
	return true


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	var options: Array[Dictionary] = []
	match String(f.step):
		"ran_loss":
			_lose_then(sim, f, actor, int(f.count), "ran_end")
		"ran_end":
			sim._frames.pop_back()
			if int(f.count) > 1:
				Awake.max_hp(sim, actor, -2, RAN)
				if sim._present(actor):
					sim._draw(actor, 2)
		"kun_loss":
			_lose_then(sim, f, actor, 1, "kun_draw")
		"kun_draw":
			sim._frames.pop_back()
			sim._draw(actor, 2)
		"kun_offer":
			_ask(sim, f, actor, [_choice(sim, f, "sp_vit_kun", "失去1点体力，随后摸2张牌")], "是否发动困奋？", true)
		"han_offer":
			options = [_choice(sim, f, "sp_vit_han_draw", "摸两张牌"),
				_choice(sim, f, "sp_vit_han_hit", "此牌伤害+1"),
				_choice(sim, f, "sp_vit_han_both", "背水：两项都做，获得1个「燃」")]
			_ask(sim, f, actor, options, "悍勇：你已受伤且此牌指定多名目标", true)
		"lang_peer":
			for peer: int in _lang_targets(sim, actor):
				options.append(_choice(sim, f, "sp_vit_lang", _label(sim, peer), -1, peer))
			_ask(sim, f, actor, options, "狼袭：对体力值不大于你的一名角色造成0–2点随机伤害", true)
		"feng_keep":
			for id: int in Ledger.he(sim, actor):
				options.append(_card_option(sim, f, "sp_vit_feng", id, "置为「锋」"))
			_ask(sim, f, actor, options, "推锋：是否将一张牌置为「锋」？", true)
		"can_offer":
			_ask(sim, f, actor, [_choice(sim, f, "sp_vit_canshi", "改为摸%d张牌" % int(f.amount))],
				"残蚀：改为摸伤者人数的牌，本回合用基本牌或锦囊需弃一张牌", true)
			sim._choice.draw_count = int(f.amount)
		"can_due":
			for id: int in Ledger.he(sim, actor):
				options.append(_card_option(sim, f, "sp_vit_tax", id, "弃置"))
			_ask(sim, f, actor, options, "残蚀：弃置一张牌")
		"yi_take":
			_ask(sim, f, actor, [_choice(sim, f, "sp_vit_yisuan", "减1点体力上限并获得此牌")], "亦算：是否收回刚结算的牌？", true)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var action := String(op.action)
	match action:
		"pass":
			sim._frames.pop_back()
		"sp_vit_kun":
			f.step = "kun_loss"
		"sp_vit_canshi":
			sim._frames.pop_back()
			sim._hero_turn.b52_canshi_draw = int(f.amount)
			Ledger.skill(sim, actor, CAN)
		"sp_vit_tax":
			sim._frames.pop_back()
			sim._discard_held(actor, int(op.card), CAN)
		"sp_vit_han_draw", "sp_vit_han_hit", "sp_vit_han_both":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, HAN)
			if action != "sp_vit_han_draw":
				f.parent_card.b52_han_bonus = 1
			if action != "sp_vit_han_hit":
				sim._draw(actor, 2)
			if action == "sp_vit_han_both":
				_gain_burn(sim, actor, 1, HAN)
		"sp_vit_feng":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, TUI)
			Ledger._park(sim, actor, EDGE, [int(op.card)], actor, TUI)
		"sp_vit_lang":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, LANG)
			var amount: int = sim._rng.pick(3)
			if amount > 0:
				sim._new_frame("damage", {"source": actor, "target": int(op.target), "effect": LANG, "material": -1, "amount": amount})
			else:
				sim._emit("skill_mark", {"actor": actor, "target": int(op.target), "skill": LANG, "mark": "伤害", "amount": 0})
		"sp_vit_yisuan":
			sim._frames.pop_back()
			sim._hero_turn.used[YI] = _epoch(sim)
			Ledger.skill(sim, actor, YI)
			Awake.max_hp(sim, actor, -1, YI)
			if sim._present(actor):
				var eligible: Array = f.incoming.filter(func(id: int) -> bool: return sim._ordering.has(id))
				for id: int in eligible:
					sim._ordering.erase(id)
					sim._settle_shown_material(id, &"hand", actor)
				sim._gain_hand_many(actor, eligible, YI)
