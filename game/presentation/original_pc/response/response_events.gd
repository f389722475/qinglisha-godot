extends RefCounted
## Interpret only already-published facts. Rule frame IDs group each trick
## and its counters without reading choices, unseen hand cards or deck data.

const C := preload("res://content/identity_catalog.gd")


static func bagua(events: Array, after: int) -> Dictionary:
	var judges := {}
	var virtuals := {}
	var trigger: Dictionary = {}
	var judgment: Dictionary = {}
	for e: Dictionary in events:
		if e.kind == "skill" and e.get("skill") == "bagua":
			trigger = e
			judgment = {}
			continue
		if e.kind == "judge" and (e.get("effect") == "bagua" or (not trigger.is_empty() and _same_actor_frame(e, trigger))):
			judgment = e
			if int(e.seq) > after:
				judges[int(e.seq)] = e
		else:
			if (e.kind == "respond" and e.get("card") == "shan" and e.get("virtual", false)
					and not e.has("shown") and int(e.seq) > after and judgment.get("red", false)
					and _same_actor_frame(e, judgment)):
				virtuals[int(e.seq)] = true
			judgment = {}
		trigger = {}
	return {"judges": judges, "virtuals": virtuals}


static func _same_actor_frame(a: Dictionary, b: Dictionary) -> bool:
	return a.get("actor", -1) == b.get("actor", -2) and a.get("frame", -1) == b.get("frame", -2)


static func counters(events: Array, after: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var chains := {}
	for e: Dictionary in events:
		var frame := int(e.get("frame", -1))
		if e.kind in ["use", "judge_begin"] and e.has("shown") and frame >= 0:
			chains[frame] = {}
		elif e.kind == "respond" and e.get("card") == "wuxie" and e.has("shown"):
			# Only use the actual chain. If a stale/minimal window lost its root,
			# keep the card and ordinary audio but do not guess its parity.
			if not chains.has(frame):
				continue
			var target := int(e.target)
			var ordinal := int(chains[frame].get(target, 0)) + 1
			chains[frame][target] = ordinal
			if int(e.seq) > after:
				out.append({"seq": int(e.seq), "seat": int(e.target),
					"ordinal": ordinal})
	return out


static func latest_trick(events: Array, ordered_ids: Array, decision: Dictionary) -> Dictionary:
	for i in range(events.size() - 1, -1, -1):
		var e: Dictionary = events[i]
		if decision.has("judgment_frame"):
			if e.kind == "judge_begin" and int(e.frame) == int(decision.judgment_frame):
				return e
			continue
		if e.kind != "use" or e.get("card") != decision.effect or e.get("actor", -1) != decision.source or not e.has("shown"):
			continue
		if decision.has("card_use") and int(e.get("frame", -1)) == int(decision.card_use):
			return e
		if not decision.has("card_use") and e.get("target", -1) == decision.target and int(e.shown.id) in ordered_ids:
			return e
	return {}


static func delayed_results(events: Array, after: int) -> Dictionary:
	var results := {}
	for e: Dictionary in events:
		if int(e.seq) <= after or not e.has("trick"):
			continue
		if (e.kind == "judge" and C.DELAYED.has(e.get("effect"))
				or e.kind in ["nullified", "judge_empty"] and C.DELAYED.has(e.get("card"))):
			results[int(e.seq)] = e
	return results


static func previous_delayed_result(events: Array, subject: int, frame: int, turn: int) -> Dictionary:
	for i in range(events.size() - 1, -1, -1):
		var e: Dictionary = events[i]
		if int(e.turn) < turn:
			break
		if int(e.turn) != turn or int(e.get("frame", -1)) >= frame or not e.has("trick"):
			continue
		var seat := int(e.target) if e.kind == "nullified" else int(e.actor)
		if seat == subject:
			return e
	return {}
