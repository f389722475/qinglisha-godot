extends RefCounted
## Native PC bingshi/RunWei.lua and ShuangHuai.lua (1408/1409).
## Revealed cards leave the deck once; untaken cards return in order.

const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const FRAME := "pc_native_shi_luyusheng"
const ASK := "pc_native_shi_luyusheng_choice"
const PLAY := "pc_native_runwei"
const RUN := "shi_runwei"
const FROST := "shi_shuanghuai"


static func _start(sim, actor: int, key: String, stage: String, extra := {}) -> void:
	var f := {"source": actor, "target": -1, "effect": key, "step": stage}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func _op(sim, f: Dictionary, action: String, id := -1, target := -1) -> Dictionary:
	return sim._opt(action, id, target, f.effect, f.effect)


static func _peers(sim, actor: int, again: bool) -> Array[int]:
	return Ledger.seats(sim, actor).filter(func(seat: int) -> bool:
		return not again or sim._players[seat].get("b5_got_turn", -1) != sim._turn)


static func _uses(sim) -> int:
	# The use limit and its loss threshold belong to the play phase, while
	# b5_got_turn intentionally stays scoped to the entire current turn.
	if sim._native_105_skill_cast_rules() and sim._hero_turn.get("b5_run_phase", -1) != sim._v5_state.get("b9_phase", 0):
		return 0
	return int(sim._hero_turn.get("b5_run_uses", 0))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if not sim._has_skill(actor, RUN) or (sim._deck.is_empty() and sim._discard.is_empty()):
		return
	var count := _uses(sim)
	if count == 0 or (count == 1 and int(sim._hero_turn.get("b5_run_lost", 0)) >= int(sim._hero_turn.b5_run_threshold) \
			and not _peers(sim, actor, true).is_empty()):
		opts.append(sim._opt(PLAY, -1, -1, RUN, RUN))


static func start_play(sim, actor: int) -> void:
	var again := _uses(sim) > 0
	_start(sim, actor, RUN, "run_amount", {"peers": _peers(sim, actor, again)})


static func gain(sim, actor: int) -> void:
	if sim._phase not in ["setup", "hero_setup", "opening_hand", "finished"]:
		sim._players[actor].b5_got_turn = sim._turn


static func lose(sim, seat: int) -> void:
	if seat == sim._active and sim._phase == "play" and _uses(sim) == 1 \
			and sim._hero_turn.has("b5_run_threshold"):
		sim._hero_turn.b5_run_lost = int(sim._hero_turn.get("b5_run_lost", 0)) + 1


static func finish_play(sim, actor: int) -> void:
	var received: Array = sim._hero_turn.get("b5_run_own", [])
	sim._hero_turn.erase("b5_run_own")
	for id: int in received:
		if sim._players[actor].hand.has(id):
			sim._discard_held(actor, id, RUN)


static func _reveal(sim, f: Dictionary, actor: int, amount: int) -> void:
	var cards: Array[int] = []
	for _i in amount:
		var id: int = sim._pop_draw()
		if id < 0:
			break
		sim._ordering.append(id)
		cards.append(id)
	f.revealed = cards
	f.step = "run_award"
	Ledger.skill(sim, actor, RUN)
	sim._emit("cards_revealed", {"actor": actor, "skill": RUN, "cards": cards.map(sim._public_card)})


static func _award(sim, f: Dictionary, actor: int, op: Dictionary) -> void:
	var chosen: bool = bool(op.red)
	var target := int(op.target)
	var taken: Array[int] = []
	var returned: Array[int] = []
	for id: int in f.revealed:
		sim._ordering.erase(id)
		if C.is_red(sim._cards[id].suit) == chosen:
			taken.append(id)
			sim._settle_shown_material(id, &"gain", target)
		else:
			returned.append(id)
			sim._settle_shown_material(id, &"deck")
	for i in range(returned.size() - 1, -1, -1):
		sim._deck.push_front(returned[i])
	sim._frames.pop_back()
	sim._gain_hand_many(target, taken)
	sim._hero_turn.b5_run_uses = _uses(sim) + 1
	if sim._native_105_skill_cast_rules():
		sim._hero_turn.b5_run_phase = int(sim._v5_state.get("b9_phase", 0))
	if sim._hero_turn.b5_run_uses == 1:
		sim._hero_turn.b5_run_threshold = taken.size()
		sim._hero_turn.b5_run_lost = 0
	if target == actor:
		var tracked: Array = sim._hero_turn.get("b5_run_own", [])
		for id: int in taken:
			if not tracked.has(id):
				tracked.append(id)
		sim._hero_turn.b5_run_own = tracked
	sim._emit("skill_gain", {"actor": target, "source": actor, "skill": RUN, "amount": taken.size(),
		"materials": taken.map(sim._public_card)})


static func offer_frost(sim, damage: Dictionary) -> bool:
	var target := int(damage.target)
	var peers := Ledger.seats(sim, target, false)
	var i := int(damage.get("b5_frost_scan", 0))
	while i < peers.size():
		var actor := int(peers[i])
		i += 1
		damage.b5_frost_scan = i
		if sim._has_skill(actor, FROST) and sim._players[actor].get("b5_frost_turn", -1) != sim._turn \
				and sim._distance(target, actor) <= 1:
			_start(sim, actor, FROST, "frost_choice", {"target": target})
			return true
	return false


static func _peaches(sim) -> Array[int]:
	return sim._discard.filter(func(id: int) -> bool: return sim._cards[id].type == "tao")


static func _apply_frost(sim, f: Dictionary, actor: int, prevent: bool) -> void:
	sim._frames.pop_back()
	var parent: Dictionary = sim._frames.back()
	var target := int(f.target)
	var p: Dictionary = sim._players[actor]
	var last := int(p.get("b5_frost_last", -1))
	p.b5_frost_last = target
	p.b5_frost_turn = sim._turn
	Ledger.skill(sim, actor, FROST)
	if prevent:
		sim._emit("damage_prevented", {"actor": int(parent.source), "target": target, "card": parent.effect, "reason": FROST})
		sim._frames.pop_back()
	else:
		var pool := _peaches(sim)
		var id := int(pool[sim._rng.pick(pool.size())])
		sim._discard.erase(id)
		sim._gain_hand(target, id)
		sim._settle_shown_material(id, &"gain", target)
		sim._emit("skill_gain", {"actor": target, "source": actor, "skill": FROST,
			"amount": 1, "shown": sim._public_card(id)})
	if last == target:
		sim._draw(actor, 1)
		sim._draw(target, 1)
	elif last >= 0:
		CV.lose_hp(sim, actor, 1, FROST)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	match String(f.step):
		"run_amount":
			var n: int = mini(5, sim._deck.size() + sim._discard.size())
			for count in range(1, n + 1):
				var op := _op(sim, f, "reveal_count")
				op.amount = count
				op.id += ":%d" % count
				opts.append(op)
			opts.append(sim._opt("pass"))
		"run_award":
			for target: int in f.peers:
				for red: bool in [true, false]:
					var count: int = f.revealed.filter(func(id: int) -> bool: return C.is_red(sim._cards[id].suit) == red).size()
					if count > 0:
						var op := _op(sim, f, "award_color", -1, target)
						op.red = red
						op.amount = count
						op.id += ":%s" % ("red" if red else "black")
						opts.append(op)
		"frost_choice":
			opts.append(_op(sim, f, "prevent", -1, int(f.target)))
			if not _peaches(sim).is_empty():
				opts.append(_op(sim, f, "give_peach", -1, int(f.target)))
			opts.append(sim._opt("pass"))
	sim._open(ASK, actor, opts, f)
	sim._choice.stage = f.step
	if f.step == "run_award":
		sim._choice.materials = f.revealed.map(sim._public_card)


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"run_amount":
			_reveal(sim, f, actor, int(op.amount))
		"run_award":
			_award(sim, f, actor, op)
		"frost_choice":
			_apply_frost(sim, f, actor, op.action == "prevent")
