extends "res://tests/test_original_pc_equip_triggers_live.gd"
## Real fixed-deck Army8 commands, projected independently for all participants.
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
var _moves: Array[Dictionary] = []
var _voice_meter := -1


func _fixture(hero: int, cards_at: Dictionary, hero_seat := 0, extra_heroes := {}) -> Kernel:
	var roster := [3, 8, 9, 10, 11, 4, 6, 13]
	roster[hero_seat] = hero
	for seat: int in extra_heroes:
		roster[seat] = extra_heroes[seat]
	var deck: Array = []
	for index in 89:
		deck.append(cards_at.get(index, ["club", 5, "chitu"]))
	var state := Kernel.new()
	if not _require(state.start_military_hero_batch(278, Heroes.key(roster[0]), Army.EIGHT, {
		"heroes": roster.map(func(id: int) -> String: return Heroes.key(id)),
		"roles": ["zhu", "zhong", "fan", "nei", "fan", "fan", "zhong", "fan"],
		"deck": deck,
	}, Heroes.REVISION_B5_V1), "legal fixed Army8 start"):
		return null
	_session.stop()
	_app._battle_audio.voice.stop()
	_app._battle_audio.voice.stream = null
	_app._new_table()
	_session._begin_live(state, Army.EIGHT)
	_session._timer.stop()
	for i in 7:
		await process_frame
	var deadline := Time.get_ticks_msec() + 5000
	while _app._table._opening != null and Time.get_ticks_msec() < deadline:
		await process_frame
	return state


func _commit(state: Kernel, actor: int, d: Dictionary, id: String) -> bool:
	var accepted: bool = state.submit(actor, int(d.request_id), int(d.revision), id).ok
	if accepted:
		_session._publish()
	_session._timer.stop()
	return accepted


func _find(state: Kernel, actor: int, action: String, effect := "", card := -9, peer := -9, skill := "") -> Dictionary:
	for op: Dictionary in state.view_for(actor).decision.get("options", []):
		if op.action == action and (effect.is_empty() or op.effective == effect) and (card == -9 or op.card == card) \
				and (peer == -9 or op.target == peer) and (skill.is_empty() or op.skill == skill):
			return op
	return {}


func _choose(state: Kernel, actor: int, option: Dictionary, why: String) -> bool:
	return _require(not option.is_empty() and _commit(state, actor, state.view_for(actor).decision, option.id),
		why + " / ask=" + str(state.view_for(actor).decision.get("kind", "")))


func _settle_moves() -> void:
	var until := Time.get_ticks_msec() + 1450
	while _app._table.public_arrival_pending() and Time.get_ticks_msec() < until:
		await process_frame
	await process_frame


func _shot(stem: String) -> void:
	await RenderingServer.frame_post_draw
	_require(root.get_texture().get_image().save_png(_out.path_join(stem + ".png")) == OK, "capture " + stem)


func _move_for(view: Dictionary, seq: int) -> Dictionary:
	return view.get("hand_moves", {}).get(seq, {})


func _gift(viewer: int) -> void:
	# All three really play as seat 0, the Army8 viewport's local actor.
	var source := 0 if viewer == 0 else 1
	var dest := 0 if viewer == 1 else (1 if viewer == 0 else 2)
	var first := source * 4
	var pair := [first, first + 1]
	var state := await _fixture(299, {first: ["spade", 2, "shan"], first + 1: ["heart", 9, "tao"]}, source)
	if state == null or not _to_play(state, source):
		return
	await _settle_moves()
	var a: Dictionary = _find(state, source, "pc_rende_gift", "", -9, -9, "jie_rende")
	if not _choose(state, source, a, "choose native Rende") or not _submit(state, source, "select", first):
		return
	var pending := _events(state, func(e: Dictionary) -> bool: return e.kind == "skill_given")
	_require(pending.is_empty(), "selection alone does not expose or move the first material")
	if not _submit(state, source, "pass"):
		return
	_require(state.view_for(source).hand.any(func(c: Dictionary) -> bool: return c.id == first)
		and _events(state, func(e: Dictionary) -> bool: return e.kind == "skill_given").is_empty(),
		"cancellation leaves old ownership and no gift notification")
	if not _choose(state, source, _find(state, source, "pc_rende_gift", "", -9, -9, "jie_rende"), "open after cancel") \
			or not _submit(state, source, "select", first) or not _submit(state, source, "select", first + 1) \
			or not _submit(state, source, "give", -1, dest):
		return
	var gifts := _events(state, func(e: Dictionary) -> bool: return e.kind == "skill_given" and e.get("skill") == "jie_rende")
	if not _require(gifts.size() == 1 and not gifts[0].has("shown") and gifts[0].amount == 2, "one accepted private event; only count is public"):
		return
	var seq := int(gifts[0].seq)
	var projections := {}
	for i in 8:
		var m := _move_for(state.view_for(i), seq)
		projections[i] = m
		_require(m.get("from") == source and m.get("to") == dest and m.get("amount") == 2
			and (m.get("own_ids") == pair if i in [source, dest] else not m.has("own_ids")),
			"role-filtered move for each actual seat")
	_require(not state.view_for(source).hand.any(func(c: Dictionary) -> bool: return c.id in pair)
		and state.view_for(dest).hand.filter(func(c: Dictionary) -> bool: return c.id in pair).size() == 2,
		"no double ownership after actual transfer")
	var manager: Node = _app._table._draw_motion
	var prefix: String = ["OwnGive_", "OwnHandTransfer_", "HandTransferBack_"][viewer]
	var node: Node2D = manager.get_node_or_null(prefix + str(seq)) if manager != null else null
	if not _require(node != null and node.get_child_count() == 2, "correct own/remote flight for viewpoint %d" % viewer):
		return
	var roles_ok := true
	for child in node.get_children():
		roles_ok = roles_ok and (child is Sprite2D if viewer == 2 else child.get_child(0) is Tile)
	_require(roles_ok, "observer contains only deck-back sprites; authorized sides use their actual face")
	var p0: Vector2 = node.position if viewer == 2 else node.get_child(0).position
	var progressed := false
	for _frame in 5:
		await process_frame
		if not is_instance_valid(node):
			break
		var position_at: Vector2 = node.position if viewer == 2 else node.get_child(0).position
		if position_at.distance_to(p0) > 0.05:
			progressed = true
			break
	await _shot(["gift-sender", "gift-recipient", "gift-observer"][viewer])
	_require(progressed, "gift is a real multi-frame flight")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok, "gift preserves all zones and replay")
	_moves.append({"case": "gift", "viewpoint": viewer, "seq": seq, "projections": projections, "moving": progressed})


func _yingzi(accept: bool) -> void:
	var state := await _fixture(12, {34: ["diamond", 9, "jiu"]})
	if state == null:
		return
	for _i in 80:
		var actor := state.waiting_seat()
		if not _require(actor >= 0, "Yingzi offer should open"):
			return
		var d: Dictionary = state.view_for(actor).decision
		if actor == 0 and d.get("effect") == "yingzi":
			break
		var op := _find(state, actor, "pass")
		if op.is_empty():
			op = d.options[0]
		if not _choose(state, actor, op, "advance to Yingzi"):
			return
	var before := state.view_for(0)
	if not _submit(state, 0, "invoke" if accept else "pass"):
		return
	var visual: Dictionary = state.view_for(0)
	var draws: Array = visual.events.filter(func(e: Dictionary) -> bool:
		return e.kind == "draw" and e.actor == 0 and int(e.seq) > int(before.events.back().seq))
	var skill: Array = visual.events.filter(func(e: Dictionary) -> bool: return e.kind == "skill" and e.get("skill") == "yingzi")
	if not _require(draws.size() == 1 and draws[0].amount == (3 if accept else 2)
			and skill.size() == int(accept) and (not accept or int(skill[0].seq) < int(draws[0].seq)),
			"Yingzi acceptance adds exactly one; skill event precedes draw"):
		return
	var speaker: AudioStreamPlayer = _app._battle_audio.voice
	var spoken := speaker.playing and speaker.stream != null and "SKILL_55_12_" in speaker.stream.resource_path
	_require(spoken == accept, "Yingzi voice starts only for the committed choice")
	var voice_peak := -200.0
	var seq := int(draws[0].seq)
	var ids: Array = _move_for(visual, seq).get("own_ids", [])
	_require(ids.size() == int(draws[0].amount) and not _move_for(state.view_for(1), seq).has("own_ids"),
		"draw receipt exact on owner, opaque on other seat")
	var manager: Node = _app._table._draw_motion
	var node: Node2D = manager.get_node_or_null("OwnDraw_%d" % seq) if manager != null else null
	if not _require(node != null and node.get_child_count() == ids.size(), "extra phase draw has the same physical face count"):
		return
	for id: int in ids:
		var tile: Control = _app._table.find_child("Hand_%d" % id, true, false)
		_require(tile != null and is_zero_approx(tile.modulate.a), "new hand doesn't double-draw over moving card")
	await _shot("yingzi-" + ("accepted" if accept else "declined"))
	if accept:
		for _i in 12:
			voice_peak = maxf(voice_peak, AudioServer.get_bus_peak_volume_left_db(_voice_meter, 0))
			await process_frame
		_require(voice_peak > -70.0, "Yingzi voice has real PCM output")
	await _settle_moves()
	for id: int in ids:
		var tile: Control = _app._table.find_child("Hand_%d" % id, true, false)
		_require(tile != null and is_equal_approx(tile.modulate.a, 1.0), "arrival unmasks real hand")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok, "draw preserves every card and replay")
	_moves.append({"case": "yingzi", "accepted": accept, "amount": ids.size(),
		"skill": skill, "draw": draws, "voice_peak": voice_peak, "voice_asset": speaker.stream.resource_path if speaker.stream != null else ""})


func _fan(accept: bool) -> void:
	var state := await _fixture(5, {0: ["diamond", 1, "zhuque"], 1: ["heart", 2, "shan"]})
	if state == null or not _to_play(state, 0) or not _submit(state, 0, "use", 0):
		return
	await _settle_moves()
	var pick := _find(state, 0, "use", "sha", 1, 1, "longdan")
	if not _choose(state, 0, pick, "actual Longdan converts a Shan to Sha"):
		return
	var pre: Array = _events(state, func(e: Dictionary) -> bool: return e.kind in ["skill", "use"])
	_require(state.view_for(0).decision.kind == "fan_change"
		and pre.any(func(e: Dictionary) -> bool: return e.get("skill") == "longdan")
		and not pre.any(func(e: Dictionary) -> bool: return e.get("skill") == "zhuque" or e.get("card") == "sha"),
		"Longdan committed first; weapon offer alone does not emit weapon cue or use")
	if not _submit(state, 0, "invoke" if accept else "pass"):
		return
	var ev := _events(state, func(e: Dictionary) -> bool: return e.get("skill") in ["longdan", "zhuque"] or e.get("card") == "sha")
	var uses := ev.filter(func(e: Dictionary) -> bool: return e.kind == "use" and e.card == "sha")
	var triggers := ev.filter(func(e: Dictionary) -> bool: return e.get("skill") == "zhuque")
	if not _require(uses.size() == 1 and uses[0].shown.type == "shan" and uses[0].virtual
			and uses[0].get("nature", "") == ("fire" if accept else "") and triggers.size() == int(accept)
			and (not accept or int(triggers[0].seq) < int(uses[0].seq)),
			"weapon choice precedes one effective declaration; printed material remains Shan"):
		return
	var audio_lanes: Array = _app._battle_audio._card_call_players
	var call := "card_1_6_1.mp3" if accept else "card_1_1.mp3"
	_require(audio_lanes.any(func(lane: AudioStreamPlayer) -> bool:
		return lane.playing and lane.stream.resource_path.ends_with(call)), "effective card responds once on its correct audio lane")
	var card: Tile = _app._table._played.get_node_or_null("Played_%d" % int(uses[0].seq))
	_require(card != null and card._type == "sha" and card._layers.any(func(layer: Dictionary) -> bool:
		return layer.get("frame") == (&"card_normal_1_6" if accept else &"card_normal_1")),
		"real table face uses effective nature, without overwriting the original material")
	if accept:
		await _verify_av("zhuque", 0, "fan-longdan")
	else:
		_require(not _active("zhuque"), "decline does not start weapon effect")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok, "combined cast has deterministic replay and zones")
	_moves.append({"case": "fan", "accepted": accept, "events": ev, "card_audio": call})


func _dragon() -> void:
	var state := await _fixture(207, {0: ["diamond", 1, "zhuque"], 1: ["diamond", 2, "shan"], 2: ["diamond", 9, "jiu"]})
	if state == null or not _to_play(state, 0) or not _submit(state, 0, "use", 0):
		return
	await _settle_moves()
	var pick := _find(state, 0, "use", "sha", 1, 1, "shen_longhun_fire")
	for op: Dictionary in state.view_for(0).decision.options:
		if op.get("materials", []) == [1, 2] and op.action == "use" and op.skill == "shen_longhun_fire" and op.target == 1:
			pick = op
			break
	if not _choose(state, 0, pick, "real two-material Longhun"):
		return
	var found := _events(state, func(e: Dictionary) -> bool: return e.kind == "use" and e.card == "sha")
	if not _require(found.size() == 1 and found[0].get("nature") == "fire" and found[0].get("materials", []).size() == 2
			and state.view_for(0).decision.get("kind") != "fan_change"
			and _events(state, func(e: Dictionary) -> bool: return e.get("skill") == "zhuque").is_empty(),
			"intrinsically elemental Longhun must not trigger Zhuque"):
		return
	var seq := int(found[0].seq)
	var tile: Tile = _app._table._played.get_node_or_null("Played_%d" % seq)
	_require(tile != null and "龙魂" in tile._caption and "丈八" not in tile._caption
		and tile._layers.any(func(layer: Dictionary) -> bool: return layer.get("frame") == &"card_normal_1_6"),
		"two materials create one correctly named virtual Fire Sha, not Spear")
	await _shot("longhun-with-weapon")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok, "double material replay and zones")
	_moves.append({"case": "longhun", "seq": seq, "events": found})


func _steal() -> void:
	var state := await _fixture(5, {0: ["spade", 3, "shunshou"]})
	if state == null or not _to_play(state, 0):
		return
	await _settle_moves()
	if not _choose(state, 0, _find(state, 0, "use", "shunshou", 0, 1), "legal Snatch") \
			or not _submit(state, 0, "hidden"):
		return
	var events := _events(state, func(e: Dictionary) -> bool: return e.kind == "snatch_taken")
	if not _require(events.size() == 1 and events[0].zone == "hand" and not events[0].has("shown"),
		"actual hidden Snatch does not use an offered face"):
		return
	var seq := int(events[0].seq)
	var gift := _move_for(state.view_for(0), seq)
	var remote := _move_for(state.view_for(2), seq)
	_require(gift.get("from") == 1 and gift.get("to") == 0 and gift.get("own_ids", []).size() == 1 and not remote.has("own_ids"),
		"Snatch direction is reverse of a gift; observer is still opaque")
	var node: Node2D = _app._table._draw_motion.get_node_or_null("OwnHandTransfer_%d" % seq)
	_require(node != null and node.get_child_count() == 1, "hidden Snatch flies in to the actual own hand")
	await _shot("snatch-hidden")
	_moves.append({"case": "snatch", "events": events, "observer": remote})
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok, "Snatch zones and replay")


func _yiji() -> void:
	var state := await _fixture(316, {0: ["club", 7, "sha"]}, 1)
	if state == null or not _to_play(state, 0) or not _choose(state, 0, _find(state, 0, "use", "sha", 0, 1), "hit before Yiji"):
		return
	var ask: Dictionary = state.view_for(1).decision
	if not _require(ask.get("effect") == "jie_yiji", "after damage the defender gets a real Jie Yiji offer"):
		return
	var before := int(state.view_for(0).events.back().seq)
	if not _submit(state, 1, "invoke"):
		return
	var events := _events(state, func(e: Dictionary) -> bool: return int(e.seq) > before)
	var draws := events.filter(func(e: Dictionary) -> bool: return e.kind == "draw" and e.actor == 1)
	var skills := events.filter(func(e: Dictionary) -> bool: return e.kind == "skill" and e.get("skill") == "jie_yiji")
	if not _require(draws.size() == 1 and draws[0].amount == 2 and skills.size() == 1 and int(skills[0].seq) < int(draws[0].seq),
		"mid-resolution Jie Yiji announces then draws two, not an ordinary draw phase"):
		return
	var seq := int(draws[0].seq)
	var scenic: Node2D = _app._table._draw_motion.get_node_or_null("RemoteDraw_%d" % seq)
	_require(scenic != null and scenic.get_child_count() == 2
		and scenic.get_children().all(func(n: Node) -> bool: return n is Sprite2D)
		and not _move_for(state.view_for(0), seq).has("own_ids"), "Yiji draw paints two backs on another seat")
	await _shot("jie-yiji-remote")
	_moves.append({"case": "jie_yiji", "events": events, "draw": _move_for(state.view_for(0), seq)})


func _armor_cap() -> void:
	var state := await _fixture(5, {0: ["club", 1, "baiyin"], 4: ["spade", 9, "jiu"], 5: ["spade", 7, "sha"]})
	if state == null or not _to_play(state, 0) or not _submit(state, 0, "use", 0):
		return
	await _settle_moves()
	if not _to_play(state, 1) or not _submit(state, 1, "use", 4):
		return
	_require(not _active("baiyin"), "Silver Lion landing is not its damage limit")
	if not _choose(state, 1, _find(state, 1, "use", "sha", 5, 0), "wine-boosted Sha vs Silver Lion"):
		return
	var relevant := _events(state, func(e: Dictionary) -> bool:
		return e.get("skill") == "baiyin" or (e.kind == "damage" and e.target == 0))
	_require(relevant.size() == 2 and relevant[0].kind == "skill" and relevant[1].amount == 1,
		"genuine Silver Lion skill on defender before the reduced hit")
	await _wait_for_impact_armor("baiyin")
	await _verify_av("baiyin", 0, "silver-lion-damage-cap")
	_moves.append({"case": "baiyin", "events": relevant})


func _rattan(fire: bool) -> void:
	var sha: Array = ["diamond", 4, "sha", "fire"] if fire else ["spade", 7, "sha"]
	var state := await _fixture(5, {0: ["club", 2, "tengjia"], 4: sha})
	if state == null or not _to_play(state, 0) or not _submit(state, 0, "use", 0):
		return
	await _settle_moves()
	if not _to_play(state, 1) or not _choose(state, 1, _find(state, 1, "use", "sha", 4, 0), "attack genuine equipped Rattan"):
		return
	var branch := "fire" if fire else "guard"
	var related := _events(state, func(e: Dictionary) -> bool: return e.get("skill") == "tengjia" or (e.kind == "damage" and e.target == 0))
	_require(related.size() == 2 and related[0].kind == "skill" and related[0].get("native_equip_branch") == branch
		and (related[1].kind == "damage" and related[1].amount == 2 if fire else related[1].kind == "card_ineffective"),
		"Rattan armor uses distinct rule outcomes and source cues")
	await _wait_for_impact_armor("tengjia_" + branch)
	await _verify_av("tengjia_" + branch, 0, "rattan-" + branch)
	_moves.append({"case": "rattan-" + branch, "events": related})


func _wait_for_impact_armor(key: String) -> void:
	_require(_app._table._played.public_arrival_pending() and not _active(key),
		"committed armor does not animate or sound while the attack is still flying")
	var deadline := Time.get_ticks_msec() + 1500
	while not _active(key) and Time.get_ticks_msec() < deadline:
		await process_frame
	_require(_active(key), "armor animation/sound begin on ordered impact")


func _spear() -> void:
	var state := await _fixture(5, {0: ["spade", 12, "zhangba"], 1: ["heart", 4, "tao"], 2: ["diamond", 9, "jiu"]})
	if state == null or not _to_play(state, 0) or not _submit(state, 0, "use", 0):
		return
	await _settle_moves()
	var opener: Dictionary = {}
	for op: Dictionary in state.view_for(0).decision.options:
		if op.skill == "zhangba" and op.card < 0:
			opener = op
			break
	if not _choose(state, 0, opener, "open legal Spear") or not _submit(state, 0, "select", 1) \
			or not _submit(state, 0, "select", 2):
		return
	_require(not _active("zhangba"), "Spear has no effect while only targeting")
	if not _submit(state, 0, "aim", -1, 1):
		return
	var uses := _events(state, func(e: Dictionary) -> bool: return e.kind == "use" and e.card == "sha")
	if not _require(uses.size() == 1 and uses[0].materials.size() == 2, "one real Spear use with two consumed materials"):
		return
	var tile: Tile = _app._table._played.get_node_or_null("Played_%d" % int(uses[0].seq))
	_require(tile != null and "丈八蛇矛" in tile._caption, "genuine spear, correctly labeled distinct from Longhun")
	await _verify_av("zhangba", 0, "spear-two-materials")
	_moves.append({"case": "zhangba", "events": uses})


func _spear_response() -> void:
	var state := await _fixture(5, {
		0: ["spade", 12, "zhangba"], 1: ["heart", 4, "tao"], 2: ["diamond", 9, "jiu"], 4: ["spade", 7, "nanman"],
	})
	if state == null or not _to_play(state, 0) or not _submit(state, 0, "use", 0):
		return
	await _settle_moves()
	if not _to_play(state, 1) or not _choose(state, 1, _find(state, 1, "use", "nanman", 4, 1), "legal Nanman prompts Spear response"):
		return
	for _i in 40:
		var actor := state.waiting_seat()
		if not _require(actor >= 0, "area attack reaches real response"):
			return
		var d: Dictionary = state.view_for(actor).decision
		if actor == 0 and d.kind == "aoe_sha":
			break
		var choice := _find(state, actor, "pass")
		if not _choose(state, actor, choice, "decline unrelated area responses"):
			return
	var opener: Dictionary = {}
	for op: Dictionary in state.view_for(0).decision.get("options", []):
		if op.skill == "zhangba" and op.card < 0:
			opener = op
			break
	if not _choose(state, 0, opener, "choose Spear in a response window") or not _submit(state, 0, "select", 1):
		return
	_require(not _active("zhangba"), "single picked material does not activate Spear response")
	if not _submit(state, 0, "select", 2):
		return
	var related := _events(state, func(e: Dictionary) -> bool:
		return e.get("skill") == "zhangba" or (e.kind == "respond" and e.actor == 0))
	if not _require(related.size() == 2 and related[0].kind == "skill" and related[1].materials.size() == 2,
		"weapon activation then exactly one actual response"):
		return
	var tile: Tile = _app._table._played.get_node_or_null("Played_%d" % int(related[1].seq))
	_require(tile != null and "丈八蛇矛" in tile._caption, "Spear response shows its own correctly declared face")
	await _verify_av("zhangba", 0, "spear-response")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok, "Spear response replays exactly")
	_moves.append({"case": "zhangba_response", "events": related})


func _halberd() -> void:
	var state := await _fixture(5, {0: ["diamond", 12, "fangtian"], 1: ["spade", 7, "sha"]})
	if state == null or not _to_play(state, 0) or not _submit(state, 0, "use", 0):
		return
	await _settle_moves()
	for card: Dictionary in state.view_for(0).hand:
		if card.id == 1:
			continue
		if not _submit(state, 0, "use", int(card.id)):
			return
		await _settle_moves()
	var multi: Dictionary = {}
	for op: Dictionary in state.view_for(0).decision.options:
		if op.action == "use" and op.card == 1 and op.get("targets", []).size() == 2:
			multi = op
			break
	_require(not _active("fangtian"), "equipped Fangtian alone never plays")
	if not _choose(state, 0, multi, "accepted the genuine last-hand multi-target attack"):
		return
	var related := _events(state, func(e: Dictionary) -> bool: return e.get("skill") == "fangtian" or (e.kind == "use" and e.card == "sha"))
	_require(related.size() == 2 and related[0].kind == "skill" and related[1].get("targets", []).size() == 2,
		"Fangtian accepted skill precedes published multi-target Sha")
	await _verify_av("fangtian", 0, "fangtian-last-card")
	_moves.append({"case": "fangtian", "events": related})


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _require(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() == "WASAPI"
			and DirAccess.dir_exists_absolute(_out) and "--isolated-prefs" in OS.get_cmdline_user_args(),
			"real Windows renderer, WASAPI and isolated appdata"):
		quit(2)
		return
	root.size = Vector2i(1600, 900)
	var prefs := Prefs.live()
	prefs.choose_motion("full")
	prefs.choose_audio_level("music", 0)
	prefs.choose_audio_level("voice", 100)
	prefs.choose_audio_level("effects", 100)
	AudioServer.set_bus_mute(0, true)
	AudioServer.add_bus()
	_meter = AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(_meter, "EquipTriggerMeter")
	_app = Demo.instantiate() as App
	root.add_child(_app)
	AudioServer.add_bus()
	_voice_meter = AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(_voice_meter, "PrivateMoveVoiceMeter")
	_app._battle_audio.voice.bus = "PrivateMoveVoiceMeter"
	_app._battle_audio.child_entered_tree.connect(func(node: Node) -> void:
		if node is AudioStreamPlayer and String(node.name).begins_with("EquipTrigger_"):
			node.bus = "EquipTriggerMeter")
	_session = _app._session
	_session.changed.connect(func(_view: Dictionary) -> void: _session._timer.stop.call_deferred())
	_app._rule_mode = Army.EIGHT
	for viewer in 3:
		await _gift(viewer)
	await _yingzi(true)
	await _yingzi(false)
	await _fan(true)
	await _fan(false)
	await _dragon()
	await _steal()
	await _yiji()
	await _armor_cap()
	await _rattan(false)
	await _rattan(true)
	await _spear()
	await _spear_response()
	await _halberd()
	_require(_moves.size() == 16, "complete concrete fixture set")
	var report := FileAccess.open(_out.path_join("receipt.json"), FileAccess.WRITE)
	if report == null:
		quit(2)
		return
	report.store_string(JSON.stringify({"checks_ok": not failed, "cases": _moves, "driver": AudioServer.get_driver_name(),
		"equipment_pcm": _av}, "  "))
	report.close()
	print("NATIVE_PRIVATE_HAND_AND_CAST_LIVE cases=%d failed=%s" % [_moves.size(), failed])
	_session.stop()
	quit(int(failed))
