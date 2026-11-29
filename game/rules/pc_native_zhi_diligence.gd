extends RefCounted
## PC 4.6.1.0, 12058 勤政: count uses/responses, not their targets or material cards.
const SKILL := "zhi_qinzheng"
const REWARDS := {3: ["sha", "shan"], 5: ["tao", "jiu"], 8: ["wuzhong", "juedou"]}


static func observe(sim, event: Dictionary) -> void:
	if event.kind not in ["use", "respond"]:
		return
	var owner := int(event.get("actor", -1))
	if owner < 0 or owner >= sim._seat_count or not sim._present(owner) or not sim._has_skill(owner, SKILL):
		return
	var p: Dictionary = sim._players[owner]
	var count := int(p.get("b5_diligence_count", 0)) + 1
	p.b5_diligence_count = count
	var announced := false
	for interval: int in REWARDS:
		if count % interval != 0:
			continue
		if not announced:
			announced = true
			sim._emit("skill", {"actor": owner, "skill": SKILL, "count": count})
		# Work on actual draw-pile entities. A shared multiple grants each due group;
		# an exhausted group cannot conjure a card or suppress the next group.
		var eligible: Array = sim._deck.filter(func(id: int) -> bool:
			return sim._cards[id].type in REWARDS[interval])
		if eligible.is_empty():
			continue
		var id: int = eligible[sim._rng.pick(eligible.size())]
		sim._deck.erase(id)
		sim._gain_hand(owner, id, SKILL)
		sim._native_sp4_after_gain(owner)
		sim._emit("gain", {"actor": owner, "skill": SKILL, "amount": 1})


static func project(sim, seat: int, state: Dictionary) -> void:
	if sim._has_skill(seat, SKILL):
		state.diligence_count = int(sim._players[seat].get("b5_diligence_count", 0))
