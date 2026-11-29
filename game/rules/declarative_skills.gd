extends RefCounted
## Only compiled API-v1 operations reach this class. All options still pass
## through the same seat/request/revision checks as built-in card responses.

const C := preload("res://content/identity_catalog.gd")


static func queue_end(sim, actor: int) -> void:
	var ids: Array[String] = []
	for key: String in sim._hero_profile(sim._players[actor].hero).get("pack_skills", []):
		if sim._pack_catalog.skills[key].trigger == "turn_end":
			ids.append(key)
	if not ids.is_empty():
		sim._new_frame("pack_end", {"source": actor, "target": actor, "skills": ids, "cursor": 0})


static func end_step(sim, frame: Dictionary) -> void:
	var actor := int(frame.source)
	var cursor := int(frame.cursor)
	if (cursor >= frame.skills.size() or not sim._players[actor].alive
			or (sim._deck.is_empty() and sim._discard.is_empty())):
		sim._frames.pop_back()
		return
	var key: String = frame.skills[cursor]
	frame.effect = key
	frame.cursor = cursor + 1
	var options: Array[Dictionary] = [sim._opt("invoke", -1, -1, "", key), sim._opt("pass")]
	sim._open("pack_end", actor, options, frame)
	sim._choice.count = int(sim._pack_catalog.skills[key].count)


static func apply_end(sim, actor: int, op: Dictionary, frame: Dictionary) -> void:
	if op.action == "invoke":
		sim._emit("skill", {"actor": actor, "skill": frame.effect})
		sim._draw(actor, int(sim._pack_catalog.skills[frame.effect].count))


static func append_responses(sim, options: Array[Dictionary], actor: int, card_type: String) -> void:
	var player: Dictionary = sim._players[actor]
	for key: String in sim._hero_profile(player.hero).get("pack_skills", []):
		var skill: Dictionary = sim._pack_catalog.skills[key]
		if skill.trigger != "response" or skill.card != card_type:
			continue
		var red: bool = skill.color == "red"
		# No equipment, cargo, other seats or synthetic physical cards.
		# A naturally matching face is offered only as an ordinary response.
		for id: int in player.hand:
			var material: Dictionary = sim._cards[id]
			if material.type != card_type and C.is_red(material.suit) == red:
				options.append(sim._opt("respond", id, -1, card_type, key))
