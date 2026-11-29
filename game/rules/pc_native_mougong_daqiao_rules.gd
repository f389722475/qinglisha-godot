extends RefCounted
## PC 4.6.1.0: 谋大乔，国色1156 / 流离1157.
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const GUO := "mou_guose"
const LIU := "mou_liuli"
const REMOVE := "pc_native_mougong_guose_remove"
const FRAME := "pc_native_mougong_liuli"
const ASK := "pc_native_mougong_liuli_choice"


static func ready(sim, actor: int) -> bool:
	return sim._phase == "play" and actor == sim._active and sim._has_skill(actor, GUO) and _count(sim) < 4


static func _count(sim) -> int:
	var stamp: Dictionary = sim._hero_turn.get("b17_guose", {})
	if int(stamp.get("phase", -1)) != int(sim._v5_state.get("b9_phase", 0)):
		return 0
	return int(stamp.get("count", 0))


static func spent(sim) -> void:
	sim._hero_turn.b17_guose = {"phase": int(sim._v5_state.get("b9_phase", 0)), "count": _count(sim) + 1}


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if not ready(sim, actor):
		return
	for peer: int in Ledger.seats(sim, actor):
		for row: Dictionary in sim._players[peer].get("judgment", []):
			if sim._pending_effect(row) != "lebu":
				continue
			var op: Dictionary = sim._opt(REMOVE, -1, peer, "lebu", GUO)
			op.judgment_id = int(row.id)
			op.id += ":%d" % int(row.id)
			opts.append(op)


static func remove_judgment(sim, actor: int, op: Dictionary) -> void:
	spent(sim)
	Ledger.skill(sim, actor, GUO)
	sim._remove_judgment(int(op.target), int(op.judgment_id), GUO)
	sim._draw(actor, 1)


static func after_redirect(sim, card: Dictionary, actor: int, paid_heart: bool) -> void:
	var caster := int(card.source)
	if not paid_heart or sim._hero_turn.get("b17_liuli_used", []).has(actor):
		return
	if Ledger.seats(sim, actor, false).all(func(peer: int) -> bool: return peer == caster):
		return
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": LIU,
		"step": "liuli_mark_peer", "caster": caster})


static func step(sim, f: Dictionary) -> void:
	var owner := int(f.source)
	if not sim._present(owner):
		sim._frames.pop_back()
		return
	var seats := Ledger.seats(sim, owner, false)
	seats.erase(int(f.caster))
	Ledger.ask(sim, f, owner, Ledger._peers(sim, f, seats), true, ASK)


static func apply(sim, actor: int, op: Dictionary) -> void:
	sim._frames.pop_back()
	if op.action == "pass":
		return
	var used: Array = sim._hero_turn.get("b17_liuli_used", [])
	used.append(actor)
	sim._hero_turn.b17_liuli_used = used
	var peer := int(op.target)
	var old := int(sim._v5_state.get("b17_liuli_seat", -1))
	if old >= 0 and old != peer:
		sim._emit("skill_mark", {"actor": old, "source": actor, "skill": LIU, "mark": "流离", "amount": 0})
	sim._v5_state.b17_liuli_seat = peer
	sim._emit("skill_mark", {"actor": peer, "source": actor, "skill": LIU, "mark": "流离", "amount": 1})


static func extra_play(sim, actor: int) -> bool:
	if int(sim._v5_state.get("b17_liuli_seat", -1)) != actor:
		return false
	sim._v5_state.erase("b17_liuli_seat")
	sim._hero_turn.b17_play_before_prepare = true
	sim._hero_turn.b17_prepare_pending = true
	sim._emit("skill_mark", {"actor": actor, "skill": LIU, "mark": "流离", "amount": 0})
	sim._emit("skill_extra_phase", {"actor": actor, "skill": LIU, "phase": "play"})
	sim._advance_phase("play")
	return true


static func cleanup(sim, actor: int) -> void:
	if int(sim._v5_state.get("b17_liuli_seat", -1)) == actor:
		sim._v5_state.erase("b17_liuli_seat")


static func project(sim, actor: int, state: Dictionary) -> void:
	if int(sim._v5_state.get("b17_liuli_seat", -1)) == actor:
		state.liuli_mark = true
