extends RefCounted
## Native PC 4.6.1.0: ChengLve, ShiCai, CunMu, both YongSi,
## WeiDi, JiXi2, acquired WangZun, and JieGangLie.

const C := preload("res://content/identity_catalog.gd")
const Hero := preload("res://content/pc_hero_batch01.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Judge := preload("res://rules/identity_skill_windows.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Turn := preload("res://rules/pc_native_turn_rules.gd")
const FRAME := "pc_hero_cycle"
const ASK := "pc_hero_cycle_choice"
const PLAY := "pc_hero_cycle_play"


static func _start(sim, owner: int, key: String, fields: Dictionary = {}) -> void:
	var frame := {"source": owner, "target": -1, "effect": key}
	frame.merge(fields, true)
	sim._new_frame(FRAME, frame)


static func _op(sim, f: Dictionary, action: String, id := -1, target := -1) -> Dictionary:
	return sim._opt(action, id, target, f.effect, f.effect)


static func _ask(sim, f: Dictionary, actor: int, choices: Array[Dictionary], optional := false) -> void:
	if optional:
		choices.append(sim._opt("pass"))
	if choices.is_empty():
		sim._frames.pop_back()
	else:
		sim._open(ASK, actor, choices, f)
		sim._choice.stage = f.step


static func _skill(sim, owner: int, key: String) -> void:
	sim._emit("skill", {"actor": owner, "skill": key})


static func exempt(sim, actor: int, id: int, ability: String) -> bool:
	return (sim._native_v5() and actor == sim._active and sim._phase == "play" and id >= 0 and ability.is_empty()
		and sim._hero_turn.get("v5_chenglve_suits", []).has(Wu.suit(sim, actor, id)))


static func append_play(sim, owner: int, choices: Array[Dictionary]) -> void:
	if sim._has_skill(owner, "chenglve") and not sim._hero_turn.used.has("chenglve"):
		var yin: bool = sim._players[owner].get("v5_chenglve_yin", false)
		var n := mini(2 if yin else 1, sim._deck.size() + sim._discard.size())
		if n > 0 and sim._players[owner].hand.size() + n >= (1 if yin else 2):
			choices.append(sim._opt(PLAY, -1, owner, "chenglve", "chenglve"))


static func begin_play(sim, owner: int) -> void:
	var p: Dictionary = sim._players[owner]
	var yin: bool = p.get("v5_chenglve_yin", false)
	_skill(sim, owner, "chenglve")
	sim._hero_turn.used.chenglve = true
	p.v5_chenglve_yin = not yin
	sim._draw(owner, 2 if yin else 1)
	_start(sim, owner, "chenglve", {"count": 1 if yin else 2, "picked": []})


static func bottom_draw(sim, owner: int) -> bool:
	return sim._phase != "setup" and sim._has_skill(owner, "cunmu")


static func finish_card(sim, f: Dictionary) -> bool:
	if f.get("delay_resolution", false) or f.get("v5_shicai_counted", false):
		return false
	var owner := int(f.source)
	if not sim._present(owner) or not sim._has_skill(owner, "shicai"):
		return false
	f.v5_shicai_counted = true
	if C.definition(f.effect).get("kind") == "delayed":
		return false
	return _new_first_use(sim, owner, f.effect, f.get("materials", [int(f.material)]))


static func counter_complete(sim, owner: int, id: int) -> void:
	# Each successful Wuxie use is complete at the end of its counter
	# action, even though the target still has a running counter chain.
	if sim._has_skill(owner, "shicai"):
		_new_first_use(sim, owner, "wuxie", [id])


static func _can_stack(sim, owner: int, id: int) -> bool:
	if sim._ordering.has(id):
		return true
	var slot: String = C.definition(sim._cards[id].type).get("kind", "")
	return slot in sim._equip_slots() and int(sim._players[owner][slot]) == id


static func _new_first_use(sim, owner: int, effect: String, ids: Array) -> bool:
	var family := Ledger.family(effect)
	if family.is_empty():
		return false
	var p: Dictionary = sim._players[owner]
	if int(p.get("v5_shicai_turn", -1)) != sim._turn:
		p.v5_shicai_turn = sim._turn
		p.v5_shicai_families = []
	if p.v5_shicai_families.has(family):
		return false
	p.v5_shicai_families.append(family)
	if ids.is_empty() or not ids.all(func(id: int) -> bool: return id >= 0 and _can_stack(sim, owner, id)):
		return false
	_start(sim, owner, "shicai", {"cards": ids.duplicate(), "picked": []})
	return true


static func draw_amount(sim, owner: int, ordinary: int) -> int:
	var live_only: bool = sim._has_skill(owner, "yongsi_zhongdi")
	if not live_only and not sim._has_skill(owner, "jie_yongsi"):
		return ordinary
	var factions := {}
	for p: Dictionary in sim._players:
		if not live_only or sim._present(int(p.id)):
			factions[sim._effective_faction(int(p.id))] = true
	_skill(sim, owner, "yongsi_zhongdi" if live_only else "jie_yongsi")
	return factions.size()


static func record(sim, kind: String, event: Dictionary) -> void:
	if kind not in ["damage", "hp_loss"]:
		return
	var hit := int(event.target)
	var source := int(event.actor)
	if hit == sim._active and sim._has_skill(hit, "jixi_awakening"):
		sim._hero_turn.v5_own_hp_lost = true
	if kind == "damage" and source == sim._active and sim._phase == "play" and sim._has_skill(source, "yongsi_zhongdi"):
		sim._hero_turn.v5_yongsi_damage = int(sim._hero_turn.get("v5_yongsi_damage", 0)) + int(event.amount)


static func finish_play(sim, actor: int) -> void:
	if sim._has_skill(actor, "yongsi_zhongdi"):
		var total := int(sim._hero_turn.get("v5_yongsi_damage", 0))
		if total == 0:
			_skill(sim, actor, "yongsi_zhongdi")
			sim._draw(actor, maxi(0, int(sim._players[actor].hp) - sim._players[actor].hand.size()))
		elif total > 1:
			_skill(sim, actor, "yongsi_zhongdi")
			sim._hero_turn.v5_yongsi_limit = true


static func limit(sim, actor: int, previous: int) -> int:
	if actor != sim._active:
		return previous
	var p: Dictionary = sim._players[actor]
	var n := int(p.max_hp) - int(p.hp) if sim._hero_turn.get("v5_yongsi_limit", false) else previous
	return maxi(0, n - int(sim._hero_turn.get("wangzun_limit", 0))) if sim._hero_turn.get("v5_yongsi_limit", false) else n


static func discard_start(sim, owner: int) -> bool:
	if not sim._has_skill(owner, "jie_yongsi") or sim._hero_turn.get("v5_yongsi_taxed", false):
		return false
	sim._hero_turn.v5_yongsi_taxed = true
	_skill(sim, owner, "jie_yongsi")
	_start(sim, owner, "jie_yongsi")
	return true


static func discard_end(sim, owner: int) -> bool:
	if not sim._native_lord_eligible(owner, "weidi_zhongdi") or sim._hero_turn.get("v5_weidi_checked", false):
		return false
	sim._hero_turn.v5_weidi_checked = true
	var cards: Array = sim._hero_turn.get("v4_discarded", []).filter(func(id: int) -> bool: return sim._discard.has(id))
	var targets := Ledger.seats(sim, owner, false).filter(func(peer: int) -> bool: return sim._effective_faction(peer) == "群")
	if targets.is_empty() or cards.is_empty():
		return false
	_start(sim, owner, "weidi_zhongdi", {"cards": cards, "eligible": targets, "step": "take"})
	return true


static func turn_end(sim, owner: int) -> bool:
	var p: Dictionary = sim._players[owner]
	if (not sim._present(owner) or not sim._has_skill(owner, "jixi_awakening") or p.get("v5_jixi_awakened", false)
			or sim._hero_turn.get("v5_jixi_done", false)):
		return false
	sim._hero_turn.v5_jixi_done = true
	p.v5_jixi_count = 0 if sim._hero_turn.get("v5_own_hp_lost", false) else int(p.get("v5_jixi_count", 0)) + 1
	if not sim._native_awaken_condition(owner, "jixi_awakening", int(p.v5_jixi_count) >= 3):
		return false
	p.v5_jixi_awakened = true
	_skill(sim, owner, "jixi_awakening")
	p.max_hp += 1
	sim._emit("max_hp", {"actor": owner, "target": owner, "amount": 1, "card": "jixi_awakening"})
	sim._heal(owner, owner, "jixi_awakening")
	_start(sim, owner, "jixi_awakening")
	return true


static func after_damage(sim, f: Dictionary) -> bool:
	var owner := int(f.target)
	var source := int(f.source)
	if not sim._present(owner) or not sim._present(source) or not sim._has_skill(owner, "jie_ganglie"):
		return false
	var left := int(f.get("v5_jie_ganglie_left", f.get("amount", 1)))
	if left <= 0:
		return false
	f.v5_jie_ganglie_left = left - 1
	_start(sim, owner, "jie_ganglie", {"target": source})
	return true


static func judged(sim, f: Dictionary, owner: int, id: int, taken: bool) -> void:
	var source := int(f.target)
	if id < 0:
		sim._frames.pop_back()
		return
	var face: Dictionary = Wu.face(sim, owner, id, true)
	var red := C.is_red(face.suit)
	sim._emit("judge", {"actor": owner, "effect": "jie_ganglie", "shown": face, "red": red, "effective": true})
	if not taken:
		sim._to_discard(id, String(face.suit))
	if not sim._present(source):
		sim._frames.pop_back()
	elif red:
		sim._frames.pop_back()
		sim._new_frame("damage", {"source": owner, "target": source, "effect": "jie_ganglie", "material": -1})
	else:
		f.step = "strip"


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	var choices: Array[Dictionary] = []
	match String(f.effect):
		"chenglve", "shicai":
			var cheng: bool = f.effect == "chenglve"
			var ids: Array = sim._players[owner].hand if cheng else f.cards
			for id: int in ids:
				if not f.picked.has(id):
					choices.append(_op(sim, f, "select" if cheng else "deck_top", id))
			_ask(sim, f, owner, choices, not cheng and f.picked.is_empty())
			if not sim._choice.is_empty():
				sim._choice.remaining = (int(f.count) if cheng else ids.size()) - f.picked.size()
				if not cheng:
					sim._choice.shown = f.cards.map(func(id: int) -> Dictionary: return sim._public_card(id))
		"jie_yongsi":
			for id: int in Ledger.he(sim, owner):
				choices.append(_op(sim, f, "discard", id))
			choices.append(_op(sim, f, "lose_hp"))
			_ask(sim, f, owner, choices)
		"weidi_zhongdi":
			if f.step == "take":
				if f.eligible.is_empty() or f.cards.is_empty():
					sim._frames.pop_back()
					return
				for id: int in f.cards:
					if sim._discard.has(id):
						choices.append(_op(sim, f, "select", id))
				_ask(sim, f, owner, choices, true)
				sim._choice.shown = f.cards.map(func(id: int) -> Dictionary: return sim._public_card(id))
			else:
				for peer: int in f.eligible:
					if sim._present(peer):
						choices.append(_op(sim, f, "choose_peer", -1, peer))
				_ask(sim, f, owner, choices)
		"jixi_awakening":
			_ask(sim, f, owner, [_op(sim, f, "wangzun"), _op(sim, f, "lord_skills")])
		"jie_ganglie":
			if f.step == "strip":
				_ask(sim, f, owner, sim._zone_choices(int(f.target), false, owner))
			else:
				_ask(sim, f, owner, [_op(sim, f, "invoke")], true)


static func apply(sim, actor: int, choice: Dictionary, f: Dictionary) -> void:
	var key := String(f.effect)
	var action := String(choice.action)
	var id := int(choice.card)
	if action == "pass":
		sim._frames.pop_back()
		return
	match key:
		"chenglve":
			f.picked.append(id)
			if f.picked.size() == int(f.count):
				sim._frames.pop_back()
				var suits: Array[String] = []
				for cost: int in f.picked:
					var suit := Wu.suit(sim, actor, cost)
					if not suits.has(suit):
						suits.append(suit)
					sim._discard_held(actor, cost, key)
				sim._hero_turn.v5_chenglve_suits = suits
		"shicai":
			f.picked.append(id)
			if f.picked.size() == f.cards.size():
				sim._frames.pop_back()
				_skill(sim, actor, key)
				var ordered: Array = f.picked.duplicate()
				ordered.reverse()
				var recovery := false
				for card: int in ordered:
					if not sim._ordering.has(card):
						recovery = sim._take(actor, card, true) or recovery
					sim._ordering.erase(card)
					sim._deck.push_front(card)
					sim._settle_shown_material(card, &"deck")
				sim._emit("skill_deck", {"actor": actor, "skill": key, "amount": ordered.size()})
				if recovery:
					sim._heal(actor, actor, "baiyin")
				sim._draw(actor, 1)
		"jie_yongsi":
			sim._frames.pop_back()
			if action == "lose_hp":
				CV.lose_hp(sim, actor, 1, key)
			else:
				sim._discard_held(actor, id, key)
		"weidi_zhongdi":
			if f.step == "take":
				f.chosen = id
				f.step = "give"
			else:
				var peer := int(choice.target)
				f.eligible.erase(peer)
				f.cards.erase(int(f.chosen))
				sim._discard.erase(int(f.chosen))
				sim._gain_hand(peer, int(f.chosen))
				_skill(sim, actor, key)
				sim._emit("skill_give", {"actor": actor, "target": peer, "amount": 1, "skill": key})
				f.step = "take"
		"jixi_awakening":
			sim._frames.pop_back()
			if action == "wangzun":
				Turn.add_skill(sim, actor, "wangzun", key)
			else:
				sim._draw(actor, 2)
				sim._players[actor].v5_jixi_lord_skills = []
				for ability: String in Hero.LORD:
					if sim._has_skill(sim._lord, ability):
						sim._players[actor].v5_jixi_lord_skills.append(ability)
						Turn.add_skill(sim, actor, ability, key)
		"jie_ganglie":
			if f.step == "strip":
				sim._frames.pop_back()
				sim._remove_zone_card(int(f.target), choice, key, actor)
			else:
				_skill(sim, actor, key)
				Judge.begin_judge(sim, actor, "pc_native_jie_ganglie_judge")
