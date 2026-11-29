extends "res://tests/test_original_pc_shibei.gd"
## No test writes kernel state; authored decks drive the regular request path.

const Relics := preload("res://content/pc_guozhan_relics.gd")


func _run() -> void:
	_recipe()
	_lightning_face()
	_ox(false)
	_ox(true)
	_feilong(false)
	_feilong(true)
	_taiping(false)
	_taiping(true)
	_combined_mount()
	_pearl()
	_jilin(false)
	_jilin(true)
	_sweep()
	var missing := {}
	for row: Array in Relics.deck():
		var face := _face(row[2], row[3] if row.size() >= 4 else "")
		if not _played.has(face):
			missing[face] = true
	_expect(missing.is_empty() and _played.size() == Relics.FACES, "all printed faces played; missing " + str(missing.keys()))
	print("PC_GZ_RELICS %s: 164 physical cards, %d/63 printed faces played, %d checks, %d errors" %
		["PASS" if _errors == 0 else "FAIL", _played.size(), _checks, _errors])
	quit(0 if _errors == 0 else 1)


func _fixture(hands: Array, first := 0, hp: Array = [], top: Array = []) -> Kernel:
	var deck: Array = []
	for offset in range(4):
		var row: Array = hands[(first + offset) % 4].duplicate()
		row.resize(4)
		for spec: Variant in row:
			deck.append(_spec(spec))
	for index: int in range(50):
		deck.append(_spec(top[index] if index < top.size() else null, "heart", index % 13 + 1))
	var setup := {"heroes": HEROES.duplicate(), "first": first, "deck": deck}
	if not hp.is_empty():
		setup.hp = hp
	var sim := Kernel.new()
	_expect(sim.start_shibei_relics(614, HEROES[0], setup), "valid 164-card rules fixture")
	return sim


func _spec(effect: Variant, suit := "club", rank := 4) -> Array:
	var row := [suit, rank]
	if effect is Array:
		row.append_array(effect)
	else:
		row.append("shan" if effect == null else effect)
	return row


func _recipe() -> void:
	var sim := Kernel.new()
	if not _expect(sim.start_shibei_relics(693, HEROES[0]), "new shuffled 164-card rules"):
		return
	var deck := Relics.deck()
	var view := sim.view_for(0)
	_expect(deck.size() == 164 and view.deck_count == 148 and view.country_ruleset == Relics.RULESET, "real 164 physical deck")
	_expect(JSON.stringify(deck).sha256_text() == Relics.DECK_SHA, "normalized source recipe fingerprint")
	_expect(deck.filter(func(row: Array) -> bool: return row.size() == 5 and row[4]).size() == SB.MARKED, "preserve fourteen markers")
	var rows := deck.filter(func(row: Array) -> bool: return not Relics.CARDS.has(row[2]))
	_expect(rows == SB.DECK, "relative order of all 158 legacy cards unchanged")
	var replay := sim.replay_record()
	_expect(Replay.validate_replay(replay, false).ok, "new legal live replay")
	replay.deck_sha256 = SB.DECK_SHA
	_expect(not Replay.validate_replay(replay, false).ok, "reject legacy/extended hash substitution")
	var control := Kernel.new()
	_expect(not control.start_shibei(693, HEROES[0], {"deck": deck}), "old fixtures reject these extra faces")


func _lightning_face() -> void:
	var sim := _fixture([["shandian"], [], [], []])
	if _at_turn(sim, 1, 0, [0]) and _take(sim, "play", "use", "shandian", 0):
		_expect(sim.view_for(0).players[0].judgment[0].card.type == "shandian", "persistent lightning face placed")
		_check_replay(sim)


func _ox(lost: bool) -> void:
	var sim := _fixture([["gz_muniu", "gz_pearl", "tao"], [], [], []], 0, [], [null, null, "sha"])
	if not _at_turn(sim, 1, 0, []) or not _take(sim, "play", "use", "gz_muniu", 0):
		return
	_expect(_find(_decision(sim), "store").is_empty(), "no identity active deposit/transfer")
	if not _at(sim, 1, 0, "gz_ox_end", []) or not _expect(_find(_decision(sim), "gz_ox_take").is_empty(), "no take from empty ox"):
		return
	if not _take(sim, "gz_ox_end", "gz_ox_store"):
		return
	var before := sim.view_for(0)
	var held: Dictionary = before.cargo.front()
	_expect(before.cargo.size() == 1 and held.id == 18 and held.type == "sha", "store exactly the next physical top card")
	var record := _last(sim, "ox_stored")
	_expect(not record.has("shown") and not record.has("id") and sim.view_for(1).cargo.is_empty()
		and sim.view_for(1).players[0].cargo_count == 1, "non-owner sees count only")
	if not _at_turn(sim, 5, 0, []):
		return
	var own_view := sim.view_for(0)
	_expect(own_view.hand.all(func(c: Dictionary) -> bool: return c.id != held.id)
		and own_view.decision.options.all(func(op: Dictionary) -> bool: return op.card != held.id), "stored Sha is not playable or discardable as hand")
	if lost:
		if not _take(sim, "play", "use", "gz_pearl", 0):
			return
		var discards: Array = sim.view_for(0).events.filter(func(event: Dictionary) -> bool:
			return event.kind == "discard" and event.get("reason") == "ox_lost" and event.get("shown", {}).get("id") == held.id)
		_expect(sim.view_for(0).cargo.is_empty() and discards.size() == 1, "replacement abandons held cards to discard")
	else:
		if not _at(sim, 5, 0, "gz_ox_end", []) or not _take(sim, "gz_ox_end", "gz_ox_store"):
			return
		if not _at(sim, 9, 0, "gz_ox_end", []):
			return
		var packed: Array = sim.view_for(0).cargo.map(func(card: Dictionary) -> int: return card.id)
		if not _take(sim, "gz_ox_end", "gz_ox_take"):
			return
		_expect(packed.size() == 2 and sim.view_for(0).cargo.is_empty() and _last(sim, "ox_taken").amount == 2
			and packed.all(func(id: int) -> bool:
				return sim.view_for(0).hand.any(func(card: Dictionary) -> bool: return card.id == id)), "take all stored physical cards")
		var now := sim.view_for(0)
		_expect(now.turn == 10 and now.active == 1, "cannot store and retake at the same end step")
	_check_replay(sim)


func _feilong(take_fish: bool) -> void:
	var sim := _fixture([["gz_feilong", ["sha", "fire"], "tiesuo"], [], [], []], 1)
	if not _take(sim, "gz_reveal", "gz_both") or not _at(sim, 1, 1, "discard", []):
		return
	_expect(sim.view_for(0).players[1].gz_fish == 1, "remaining half-fish becomes one public resource")
	var before_limit := int(sim.view_for(0).players[1].hand_limit)
	if not take_fish:
		if not _take(sim, "discard", "gz_fish_keep"):
			return
		var show := sim.view_for(0)
		_expect(show.players[1].hand_limit == before_limit + 2 and show.players[1].gz_fish == 0, "spending fish adds two to this discard limit")
	if not _at_turn(sim, 4, 0, [0]) or not _take(sim, "play", "use", "gz_feilong", 0):
		return
	_expect(not _find(_decision(sim), "use", "sha", 2).is_empty(), "range two includes opposite seat")
	if not _use_group(sim, "tiesuo", [1, 2]) or not _take(sim, "play", "use", "sha", 1) or not _take(sim, "dodge", "pass"):
		return
	var d := _decision(sim)
	_expect(d.get("kind") == "gz_feilong_hit" and d.options.all(func(op: Dictionary) -> bool: return op.card == -1),
		"opt-in hit choice uses no private card IDs")
	var prior := int(sim.view_for(0).hand.size())
	_expect(_find(d, "gz_fei_fish").is_empty() != take_fish, "fish option depends on target's token")
	if not _take(sim, "gz_feilong_hit", "gz_fei_fish" if take_fish else "gz_fei_hand"):
		return
	var v := sim.view_for(0)
	_expect(_decision(sim).get("kind") == "play" and _last(sim, "damage").get("chain_from") == 1,
		"no second weapon choice on elemental propagation")
	if take_fish:
		_expect(v.players[0].gz_fish == 1 and v.players[1].gz_fish == 0, "transfer one token without drawing")
		if _take(sim, "play", "gz_fish_draw"):
			_expect(sim.view_for(0).players[0].gz_fish == 0 and sim.view_for(0).hand.size() == prior + 1, "stolen token may draw one")
	else:
		var theft := _last(sim, "skill_taken")
		_expect(v.hand.size() == prior + 1 and theft.get("zone") == "hand" and not theft.has("shown"), "take one concealed hand card")
		_expect(v.players[1].hand_limit == v.players[1].hp, "fish limit expires on the next seat's turn")
	_check_replay(sim)


func _taiping(pierce: bool) -> void:
	var w := "qinggang" if pierce else "gz_feilong"
	var sim := _fixture([["gz_taiping", "bagua"], [], [], [w, ["sha", "fire"]]])
	if not _at_turn(sim, 1, 0, [0]) or not _take(sim, "play", "use", "gz_taiping", 0):
		return
	var wearer: Dictionary = sim.view_for(0).players[0]
	_expect(wearer.hand_limit == wearer.hp + 1, "armor counts self before ally is known")
	if not _at_turn(sim, 4, 3, [0, 1, 3]):
		return
	wearer = sim.view_for(0).players[0]
	_expect(wearer.hand_limit == wearer.hp + 2, "known on-table ally raises the limit")
	var hp := int(wearer.hp)
	if not _take(sim, "play", "use", w, 3) or not _take(sim, "play", "use", "sha", 0) or not _take(sim, "dodge", "pass"):
		return
	_expect(sim.view_for(0).players[0].hp == hp - int(pierce), "elemental damage cancels unless armor ignored")
	if not pierce:
		_expect(_last(sim, "damage_prevented").get("skill") == "gz_taiping" and _last(sim, "damage").is_empty(),
			"cancel actual damage, not the Sha declaration")
	if not _at_turn(sim, 5, 0, [0, 1, 3]):
		return
	var before := sim.view_for(0)
	if not _take(sim, "play", "use", "bagua", 0):
		return
	var after := sim.view_for(0)
	_expect(after.players[0].armor.type == "bagua" and after.players[0].hp == before.players[0].hp - 1
		and after.hand.size() == before.hand.size() + 1 and _last(sim, "hp_loss").card == "gz_taiping",
		"on armor loss: installed replacement, drew two, then one HP loss")
	_check_replay(sim)


func _combined_mount() -> void:
	var sim := _fixture([["chitu", "jueying", "gz_liulong", "sha"], ["sha", "shunshou", "guohe"], [], []],
		0, [], ["chitu"])
	if not _at_turn(sim, 1, 0, []):
		return
	_expect(_find(_decision(sim), "use", "sha", 2).is_empty(), "unmounted opposite seat initially out of range")
	if not _take(sim, "play", "use", "chitu", 0) or not _take(sim, "play", "use", "jueying", 0) \
			or not _take(sim, "play", "use", "gz_liulong", 0):
		return
	var v := sim.view_for(0)
	_expect(v.players[0].combined_mount.type == "gz_liulong" and v.players[0].offensive_mount.is_empty() and
		v.players[0].defensive_mount.is_empty(), "one combined card displaces both physical mounts")
	_expect(not _find(v.decision, "use", "sha", 2).is_empty() and _find(v.decision, "use", "chitu", 0).is_empty(),
		"combination reduces outgoing distance and blocks a new normal mount")
	if not _at_turn(sim, 2, 1, []):
		return
	_expect(_find(_decision(sim), "use", "sha", 0).is_empty() and _find(_decision(sim), "use", "shunshou", 0).is_empty(),
		"incoming seat distance is increased for Sha and Snatch")
	if not _take(sim, "play", "use", "guohe", 0) or not _take(sim, "dismantle", "remove_combined_mount"):
		return
	_expect(sim.view_for(0).players[0].combined_mount.is_empty() and not _find(_decision(sim), "use", "sha", 0).is_empty(),
		"one normal dismantle removes both distance effects")
	_check_replay(sim)


func _pearl() -> void:
	var sim := _fixture([["gz_pearl", "gz_taiping", "shan", "sha"], [], [], []])
	if not _at_turn(sim, 1, 0, []) or not _take(sim, "play", "use", "gz_taiping", 0) \
			or not _take(sim, "play", "use", "gz_pearl", 0):
		return
	var state := sim.view_for(0)
	var treasure: int = state.players[0].treasure.id
	var armor: int = state.players[0].armor.id
	if not _take(sim, "play", "gz_pearl_begin"):
		return
	_expect(_decision(sim).options.all(func(op: Dictionary) -> bool: return op.card != treasure), "min one material, not the pearl itself")
	if not _take(sim, "gz_pearl_pay", "gz_pearl_select") or not _take(sim, "gz_pearl_pay", "pass"):
		return
	_expect(sim.view_for(0).hand == state.hand and sim.view_for(0).players[0].armor.id == armor, "cancel does not move any cards")
	if not _take(sim, "play", "gz_pearl_begin"):
		return
	var d := _decision(sim)
	for op: Dictionary in d.options:
		if op.card == armor:
			if not _send(sim, d, op):
				return
			break
	for i: int in range(3):
		if not _take(sim, "gz_pearl_pay", "gz_pearl_select"):
			return
	_expect(_decision(sim).material_count == 4 and _find(_decision(sim), "gz_pearl_select").is_empty(), "cap at max HP")
	if _take(sim, "gz_pearl_pay", "gz_pearl_exchange"):
		var after := sim.view_for(0)
		_expect(after.hand.size() == state.hand.size() + 3 and after.players[0].hp == state.players[0].hp - 1
				and _find(after.decision, "gz_pearl_begin").is_empty(), "exchange all four plus separate armor-loss draw, once per play")
	_check_replay(sim)


func _jilin(far_rescuer: bool) -> void:
	var hp := 3 if far_rescuer else 2
	var sim := _fixture([["gz_jilin", "sha"], [], ["tao"], ["tao"]], 0, [hp, 1, 3, 3])
	if not _at_turn(sim, 1, 0, []) or not _take(sim, "play", "use", "gz_jilin", 0):
		return
	_expect(_find(_decision(sim), "use", "sha", 2).is_empty() == far_rescuer, "lost HP is attack range")
	if not _take(sim, "play", "use", "sha", 1) or not _take(sim, "dodge", "pass"):
		return
	if far_rescuer:
		_expect(_decision(sim).get("actor") == 2, "out-of-range other seat may still use Peach")
		if _take(sim, "rescue", "respond", "tao"):
			_expect(sim.view_for(0).players[1].alive and sim.view_for(0).players[1].hp == 1, "distant ally saves the target")
	else:
		_expect(not sim.view_for(0).players[1].alive and _decision(sim).get("kind") == "play"
			and sim.view_for(2).hand.any(func(c: Dictionary) -> bool: return c.type == "tao")
			and sim.view_for(3).hand.any(func(c: Dictionary) -> bool: return c.type == "tao"),
			"range-bounded non-targets could not use either real Peach")
	_check_replay(sim)


func _sweep() -> void:
	var wins := 0
	for n in range(370, 386):
		var sim := Kernel.new()
		if not _expect(sim.start_shibei_relics(n, HEROES[0]), "normal 164-card deck seed %d" % n):
			continue
		var seq := 0
		for i in range(2200):
			var seat := sim.waiting_seat()
			if seat < 0:
				break
			var view := sim.view_for(seat)
			var opt := Ai.pick(view)
			if not _expect(not opt.is_empty() and sim.submit(seat, int(view.decision.request_id), int(view.revision), opt.id).ok
					and sim.audit_zones().is_empty(), "legal play and physical conservation seed %d, command %d" % [n, i]):
				break
			seq = _note_played(sim, seq)
		if _expect(sim.finished(), "full match resolved in seed %d" % n):
			wins += int(sim.view_for(0).winner != "draw")
			_expect(Replay.validate_replay(sim.replay_record(), false).ok, "shuffled match replay")
	_expect(wins >= 1, "actual faction victory")
	print("PC_GZ_RELICS_SWEEP games=16 faction_wins=%d" % wins)
