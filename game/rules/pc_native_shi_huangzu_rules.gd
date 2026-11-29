extends RefCounted
## Native PC 4.6.1.0: ChiZhang 1415 / DuanYang 1416. Each payment
## changes the actual target card's response palette, never a player flag.

const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Gear := preload("res://rules/military_equipment.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Attack := preload("res://rules/pc_native_shi_zhangyan_rules.gd")
const FRAME := "pc_native_shi_huangzu"
const ASK := "pc_native_shi_huangzu_choice"
const CHI := "shi_chizhang"
const DUAN := "shi_duanyang"
const PILE := "duanyang"


static func offer_palette(sim, f: Dictionary) -> bool:
	var stage := String(f.step)
	if f.get("b6_chi_seen", false) or stage not in ["start", "sha_specify"] or f.effect not in Attack.DAMAGE \
			or f.effect == "shandian" or f.get("delay_resolution", false) or not f.get("b6_from_hand", false):
		return false
	var actor := int(f.source)
	if actor < 0 or not sim._present(actor) or not sim._has_skill(actor, CHI):
		return false
	f.b6_chi_seen = true
	if sim._players[actor].hand.is_empty():
		return false
	sim._new_frame(FRAME, {"source": actor, "effect": CHI, "step": "chi_pay", "selected": []})
	return true


static func reply_palette(sim, actor: int) -> Array:
	for i in range(sim._frames.size() - 1, -1, -1):
		var f: Dictionary = sim._frames[i]
		if f.kind == "rescue":
			return []
		if f.kind != "card":
			continue
		if (actor == int(f.source) or f.step not in ["dodge", "duel", "aoe_sha", "counter"]
				or (f.step == "counter" and not f.get("counters", []).is_empty())):
			return []
		return f.get("b6_chi_colors", [])
	return []


static func allows_reply(sim, actor: int, ids: Array, palette: Array) -> bool:
	if palette.is_empty() or ids.is_empty():
		return true
	var suit := String(Wu.suit(sim, actor, int(ids[0])))
	var color := "red" if C.is_red(suit) else "black"
	# The rules assign no color to a virtual card of mixed materials.
	for id: int in ids:
		if C.is_red(Wu.suit(sim, actor, id)) != (color == "red"):
			return true
	return not palette.has(color)


static func phase_group(phase: String) -> String:
	return "play" if phase == "play_end" else phase


static func from_hand(sim, actor: int, id: int) -> void:
	if sim._cards[id].type != "sha" or not sim._present(actor) or not sim._has_skill(actor, DUAN) \
			or sim._players[actor].get("b6_duan_turn", -1) == sim._turn:
		return
	if not sim._v5_state.has("b6_hand_departures"):
		sim._v5_state.b6_hand_departures = {}
	sim._v5_state.b6_hand_departures[id] = actor


static func material_reply(sim, actor: int, id: int, form: String, ordered: bool) -> void:
	var leaving: Dictionary = sim._v5_state.get("b6_hand_departures", {})
	# Playing out a Sha is not use. Duel may retain it in Ordering
	# until both sides' replies are disposed of.
	if form == "sha" and ordered and leaving.has(id):
		if not sim._v5_state.has("b6_pure_sha"):
			sim._v5_state.b6_pure_sha = {}
		sim._v5_state.b6_pure_sha[id] = actor
	elif form != "sha":
		leaving.erase(id)


static func on_gain(sim, id: int) -> void:
	sim._v5_state.get("b6_hand_departures", {}).erase(id)
	sim._v5_state.get("b6_pure_sha", {}).erase(id)


static func on_discard(sim, id: int) -> void:
	var leaving: Dictionary = sim._v5_state.get("b6_hand_departures", {})
	var pure: Dictionary = sim._v5_state.get("b6_pure_sha", {})
	var actor := int(leaving.get(id, pure.get(id, -1)))
	leaving.erase(id)
	pure.erase(id)
	if actor < 0 or not sim._present(actor) or not sim._has_skill(actor, DUAN) \
			or sim._players[actor].get("b6_duan_turn", -1) == sim._turn:
		return
	if not sim._v5_state.has("b6_duan_notices"):
		sim._v5_state.b6_duan_notices = {}
	var packet: Array = sim._v5_state.b6_duan_notices.get(actor, [])
	if not packet.has(id):
		packet.append(id)
	sim._v5_state.b6_duan_notices[actor] = packet


static func flush(sim) -> bool:
	# A hand card moved into another non-discard zone must not later
	# be misidentified by its stale physical ID.
	sim._v5_state.erase("b6_hand_departures")
	var notices: Dictionary = sim._v5_state.get("b6_duan_notices", {})
	for actor: int in Ledger.seats(sim, sim._active):
		if not notices.has(actor):
			continue
		var packet: Array = notices[actor].filter(func(id: int) -> bool: return sim._discard.has(id))
		notices.erase(actor)
		if packet.is_empty() or not sim._has_skill(actor, DUAN) or sim._players[actor].get("b6_duan_turn", -1) == sim._turn:
			continue
		sim._new_frame(FRAME, {"source": actor, "effect": DUAN, "step": "duan_offer",
			"packet": packet, "phase": phase_group(sim._phase)})
		return true
	notices.clear()
	return false


static func phase_pending(sim, after: String) -> bool:
	if after == "finished" or phase_group(sim._phase) == phase_group(after):
		return false
	if not sim._v5_state.get("b6_duan_notices", {}).is_empty():
		return true
	return sim._players.any(func(p: Dictionary) -> bool:
		return p.get("b6_duan_phase", "") == phase_group(sim._phase) and not p.get("v5_piles", {}).get(PILE, []).is_empty())


static func phase_tail(sim) -> bool:
	for actor: int in Ledger.seats(sim, sim._active):
		var p: Dictionary = sim._players[actor]
		var held := Ledger.pile(sim, actor, PILE)
		if held.is_empty() or p.get("b6_duan_phase", "") != phase_group(sim._phase):
			continue
		p.erase("b6_duan_phase")
		var id := int(held[0])
		var aims: Array[Dictionary] = sim._play_options(actor, -1, "", id).filter(func(op: Dictionary) -> bool:
			return op.action == "use" and op.effective == "sha")
		if aims.is_empty():
			held.clear()
			sim._to_discard(id)
			continue
		sim._new_frame(FRAME, {"source": actor, "effect": DUAN, "step": "duan_cast", "aims": aims, "card": id})
		return true
	return false


static func after_damage(sim, hit: Dictionary) -> bool:
	if hit.get("b6_duan_checked", false) or not hit.get("direct_sha", false) or sim._frames.size() < 2:
		return false
	hit.b6_duan_checked = true
	var parent: Dictionary = sim._frames[-2]
	var actor := int(hit.source)
	var target := int(hit.target)
	if (not parent.get("b6_duan_use", false) or actor < 0 or not sim._present(actor) or not sim._present(target)
			or sim._zone_choices(target, true, actor).is_empty()):
		return false
	sim._new_frame(FRAME, {"source": actor, "target": target, "effect": DUAN,
		"step": "duan_recast", "recast": 0})
	return true


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	var optional := true
	match String(f.step):
		"chi_pay":
			for id: int in sim._players[actor].hand:
				if not f.selected.has(id):
					opts.append(Ledger.op(sim, f, "select", id))
			if not f.selected.is_empty():
				opts.append(Ledger.op(sim, f, "commit"))
		"duan_offer":
			opts.append(Ledger.op(sim, f, "invoke"))
		"duan_cast":
			opts.assign(f.aims)
			optional = false
		"duan_recast":
			opts = sim._zone_choices(int(f.target), true, actor)
			for op: Dictionary in opts:
				op.skill = DUAN
				op.id += ":" + DUAN
			if int(f.recast) > 0:
				opts.append(Ledger.op(sim, f, "commit"))
				optional = false
	Ledger.ask(sim, f, actor, opts, optional, ASK)
	if sim._choice.has("stage") and f.step == "chi_pay":
		sim._choice.selected_cards = f.selected.duplicate()
	if sim._choice.has("stage") and f.step == "duan_offer":
		sim._choice.materials = f.packet.map(sim._public_card)


static func _finish_recast(sim, f: Dictionary, actor: int) -> void:
	sim._frames.pop_back()
	if int(f.recast) > 0:
		if sim._present(int(f.target)):
			sim._draw(int(f.target), int(f.recast))
		sim._draw(actor, 4)


static func _recast_card(sim, f: Dictionary, actor: int, op: Dictionary) -> void:
	var id: int = sim._remove_zone_card(int(f.target), op, "recast", actor)
	if id >= 0:
		if int(f.recast) == 0:
			Ledger.skill(sim, actor, DUAN)
		f.recast += 1
		sim._emit("skill_recast", {"actor": actor, "target": int(f.target), "skill": DUAN,
			"shown": sim._public_card(id)})


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	if op.action == "pass":
		sim._frames.pop_back()
		return
	match String(f.step):
		"chi_pay":
			if op.action == "select":
				f.selected.append(int(op.card))
				return
			sim._frames.pop_back()
			var parent: Dictionary = sim._frames.back()
			var colors: Array[String] = []
			Ledger.skill(sim, actor, CHI)
			for id: int in f.selected:
				var color := "red" if C.is_red(Wu.suit(sim, actor, id)) else "black"
				if not colors.has(color):
					colors.append(color)
				sim._discard_held(actor, id, CHI)
			parent.b6_chi_colors = colors
			sim._emit("response_palette", {"actor": actor, "skill": CHI, "card": parent.effect, "forbidden": colors})
		"duan_offer":
			sim._frames.pop_back()
			Ledger.skill(sim, actor, DUAN)
			var id := int(f.packet[sim._rng.pick(f.packet.size())])
			sim._discard.erase(id)
			Ledger._assign(sim, actor, PILE, [id])
			sim._players[actor].b6_duan_turn = sim._turn
			sim._players[actor].b6_duan_phase = f.phase
			sim._settle_shown_material(id, &"special", actor)
			sim._emit("skill_store", {"actor": actor, "skill": DUAN, "shown": sim._public_card(id)})
		"duan_cast":
			sim._frames.pop_back()
			var id := int(f.card)
			Ledger.pile(sim, actor, PILE).clear()
			sim._ordering.append(id)
			Gear.begin_sha(sim, actor, int(op.target), [id], "", false, op.get("targets", []), true,
				0, "", -1, {"b6_duan_use": true})
		"duan_recast":
			if op.action == "pc_zone_group":
				for choice: Dictionary in op.zone_choices:
					_recast_card(sim, f, actor, choice)
				_finish_recast(sim, f, actor)
			else:
				# Keep historical staged commands deterministic.
				if op.action != "commit":
					_recast_card(sim, f, actor, op)
				if op.action == "commit" or int(f.recast) >= 2 or sim._zone_choices(int(f.target), true, actor).is_empty():
					_finish_recast(sim, f, actor)
