extends RefCounted
## Native PC 4.6.1.0 combat windows for the second roster cohort.
const C := preload("res://content/identity_catalog.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Gear := preload("res://rules/military_equipment.gd")
const FRAME := "pc_native_batch02"
const ASK := "pc_native_batch02_choice"
const PLAY := "pc_native_batch02_play"


static func _start(sim, actor: int, skill: String, fields: Dictionary = {}) -> void:
	var frame := {"source": actor, "target": -1, "effect": skill}
	frame.merge(fields, true)
	sim._new_frame(FRAME, frame)


static func _op(sim, f: Dictionary, action: String, target := -1) -> Dictionary:
	return sim._opt(action, -1, target, f.effect, f.effect)


static func _skill(sim, actor: int, skill: String) -> void:
	sim._emit("skill", {"actor": actor, "skill": skill})


static func prepare(sim, actor: int) -> bool:
	if not sim._has_skill(actor, "yingjian") or sim._hero_turn.asked.has("yingjian"):
		return false
	sim._hero_turn.asked.yingjian = true
	_start(sim, actor, "yingjian")
	return true


static func _has_draw(sim) -> bool:
	return not sim._deck.is_empty() or not sim._discard.is_empty()


static func on_card_event(sim, kind: String, event: Dictionary) -> void:
	# Responding to Sha/Duel/AOE is a play, not a card use. Wuxie
	# and rescue Peach/Wine go through the same transport as responses.
	if (kind != "use" and not (kind == "respond" and event.get("card") in ["wuxie", "tao", "jiu"])):
		return
	var actor := int(event.actor)
	if actor != sim._active or not sim._present(actor):
		return
	if kind == "use" and sim._phase == "play" and sim._has_skill(actor, "jie_zhijian"):
		if C.definition(event.card).get("kind", "") in sim._equip_slots():
			_enqueue(sim, "jie_zhijian")
	if not sim._has_skill(actor, "fenyin"):
		return
	var color := ""
	for card: Dictionary in sim._revealed_materials(event):
		if not C.SUITS.has(card.get("suit", "")):
			color = ""
			break
		var next := "red" if C.is_red(card.suit) else "black"
		if not color.is_empty() and next != color:
			color = ""
			break
		color = next
	var prev := String(sim._hero_turn.get("fenyin_color", ""))
	sim._hero_turn.fenyin_color = color
	if not prev.is_empty() and not color.is_empty() and prev != color:
		_enqueue(sim, "fenyin")


static func _enqueue(sim, key: String) -> void:
	if not sim._hero_turn.has("b2_draw_triggers"):
		sim._hero_turn.b2_draw_triggers = []
	sim._hero_turn.b2_draw_triggers.append(key)


static func flush(sim) -> bool:
	var pending: Array = sim._hero_turn.get("b2_draw_triggers", [])
	if pending.is_empty():
		return false
	var skill := String(pending.pop_front())
	if not sim._present(sim._active) or not _has_draw(sim):
		return true
	if skill == "jie_zhijian":
		_skill(sim, sim._active, skill)
		sim._draw(sim._active, 1)
	else:
		_start(sim, sim._active, skill)
	return true


static func shixin(sim, f: Dictionary) -> bool:
	var target := int(f.target)
	if f.get("nature", "") != "fire" or not sim._has_skill(target, "shixin"):
		return false
	_skill(sim, target, "shixin")
	sim._emit("damage_prevented", {"actor": f.source, "target": target, "card": f.effect, "reason": "shixin"})
	sim._frames.pop_back()
	return true


static func liegong(sim, parent: Dictionary, target: int) -> bool:
	var actor := int(parent.source)
	var index := int(parent.declare_index)
	if not sim._present(target) or not sim._has_skill(actor, "jie_liegong") or parent.get("b2_liegong_index", -1) == index:
		return false
	parent.b2_liegong_index = index
	var owner: Dictionary = sim._players[actor]
	var peer: Dictionary = sim._players[target]
	var no_dodge: bool = owner.hand.size() >= peer.hand.size()
	var extra_hit: bool = int(owner.hp) <= int(peer.hp)
	if not no_dodge and not extra_hit:
		return false
	_start(sim, actor, "jie_liegong", {"target": target, "index": index, "no_dodge": no_dodge, "extra_hit": extra_hit})
	return true


static func sha_rank(sim, actor: int, id: int) -> int:
	return int(sim._cards[id].rank) if id >= 0 and sim._has_skill(actor, "jie_liegong") else 0


static func qimou_bonus(sim, actor: int) -> int:
	return int(sim._hero_turn.get("b2_qimou", 0)) if actor == sim._active else 0


static func append_play(sim, actor: int, choices: Array[Dictionary]) -> void:
	if sim._has_skill(actor, "qimou") and not sim._players[actor].get("b2_qimou_spent", false):
		choices.append(sim._opt(PLAY, -1, actor, "qimou", "qimou"))


static func begin_play(sim, actor: int) -> void:
	_start(sim, actor, "qimou")


static func kuanggu(sim, f: Dictionary) -> bool:
	var left := int(f.get("b2_kuanggu_left", 0))
	var actor := int(f.source)
	if left <= 0 or actor < 0 or not sim._present(actor) or not sim._has_skill(actor, "jie_kuanggu"):
		return false
	if not _has_draw(sim) and not sim._can_recover(actor):
		return false
	f.b2_kuanggu_left = left - 1
	_start(sim, actor, "jie_kuanggu", {"target": int(f.target)})
	return true


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var options: Array[Dictionary] = []
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	match String(f.effect):
		"qimou":
			for amount in range(1, int(sim._players[actor].hp) + 1):
				var op := _op(sim, f, "lose_hp", actor)
				op.amount = amount
				op.id += ":%d" % amount
				options.append(op)
		"yingjian":
			for delta in range(1, sim._seat_count):
				var target: int = sim._seat_offset(actor, delta)
				if sim._sha_in_range(actor, target, "", false, false, true):
					options.append(_op(sim, f, "select_target", target))
		"jie_kuanggu":
			if _has_draw(sim):
				options.append(_op(sim, f, "draw", actor))
			if sim._can_recover(actor):
				options.append(_op(sim, f, "recover", actor))
		"jie_liegong", "fenyin":
			options.append(_op(sim, f, "invoke", int(f.target)))
	if options.is_empty():
		sim._frames.pop_back()
		return
	options.append(sim._opt("pass"))
	sim._open(ASK, actor, options, f)
	if f.effect == "jie_liegong":
		sim._choice.no_dodge = f.no_dodge
		sim._choice.extra_damage = int(f.extra_hit)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	sim._frames.pop_back()
	if op.action == "pass":
		return
	var key := String(f.effect)
	if key == "yingjian":
		Gear.begin_sha(sim, actor, int(op.target), [], key, false, [])
		return
	_skill(sim, actor, key)
	match key:
		"qimou":
			sim._players[actor].b2_qimou_spent = true
			sim._hero_turn.b2_qimou = int(op.amount)
			CV.lose_hp(sim, actor, int(op.amount), key)
		"jie_liegong":
			var parent: Dictionary = sim._frames.back()
			if f.no_dodge:
				var guards: Array = parent.get("v5_no_dodge", [])
				guards.append(int(f.index))
				parent.v5_no_dodge = guards
			if f.extra_hit:
				var hits: Array = parent.get("b2_liegong_hits", [])
				hits.append(int(f.index))
				parent.b2_liegong_hits = hits
		"jie_kuanggu":
			if op.action == "recover":
				sim._heal(actor, actor, key)
			else:
				sim._draw(actor, 1)
		"fenyin":
			sim._draw(actor, 1)
