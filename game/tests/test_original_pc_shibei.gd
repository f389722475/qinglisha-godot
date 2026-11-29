extends "res://tests/test_original_pc_guozhan.gd"
## Exercise real requests. Seeded games add printed-face and replay coverage.

const SB := preload("res://content/pc_shibei.gd")


func _run() -> void:
	_recipe()
	_shared_faces()
	_diaohu()
	_fire_queue()
	_link_and_flood()
	_chiling()
	_feast()
	_xietianzi()
	_seal_and_mount()
	_mirror(true)
	_mirror(false)
	_country_weapons()
	_lianheng(false)
	_lianheng(true)
	_sweep()
	for card: String in SB.CARDS:
		_expect(_played.has(card), "new physical card was used: " + card)
	var status := "PASS" if not _errors else "FAIL"
	print("PC_SHIBEI %s: 13 distinct card rules, %d marked cards, %d/%d printed faces played, %d checks, %d errors" %
		[status, SB.MARKED, _played.size(), SB.FACES, _checks, _errors])
	quit(0 if not _errors else 1)


func _fixed(hands: Array, first := 0, hp: Array = []) -> Kernel:
	var deck: Array = []
	for offset in range(4):
		var row: Array = hands[(first + offset) % 4].duplicate()
		row.resize(4)
		for spec: Variant in row:
			var physical: Array = ["club", 4]
			if spec is Array:
				physical.append_array(spec)
			else:
				physical.append("shan" if spec == null else spec)
			deck.append(physical)
	for i in range(50):
		deck.append(["heart", i % 13 + 1, "shan"])
	var setup := {"heroes": HEROES.duplicate(), "first": first, "deck": deck}
	if not hp.is_empty():
		setup.hp = hp
	var sim := Kernel.new()
	_expect(sim.start_shibei(614, HEROES[0], setup), "valid Shibei rule fixture")
	return sim


func _recipe() -> void:
	var sim := Kernel.new()
	if not _expect(sim.start_shibei(614, HEROES[0]), "Shibei shuffled deck"):
		return
	var view := sim.view_for(0)
	_expect(SB.DECK.size() == SB.PHYSICAL and view.deck_count == 142 and view.country_ruleset == SB.RULESET, "158 cards, independent ruleset")
	_expect(SB.DECK.filter(func(row: Array) -> bool: return row.size() == 5 and row[4]).size() == 14, "14 exact marked rows")
	var record := sim.replay_record()
	_expect(Replay.validate_replay(record, false).ok, "exact deck pin replays")
	record.deck_sha256 = Gz.DECK_SHA
	_expect(not Replay.validate_replay(record, false).ok, "cannot replay Shibei with the classic deck")


func _use_group(sim: Kernel, effect: String, targets: Array) -> bool:
	var d := _decision(sim)
	for op: Dictionary in d.get("options", []):
		if op.effective == effect and op.action == "use" and op.get("targets", []) == targets:
			return _send(sim, d, op)
	return _expect(false, "%s must offer %s, available %s" % [effect, targets, _groups(d, effect)])


func _groups(d: Dictionary, effect: String) -> Array:
	var groups: Array = []
	for op: Dictionary in d.get("options", []):
		if op.effective == effect and op.has("targets"):
			groups.append(op.targets)
	return groups


func _at(sim: Kernel, turn_number: int, actor: int, decision_kind: String, reveal: Array) -> bool:
	for i in range(110):
		var d := _decision(sim)
		if d.is_empty():
			return _expect(false, "ends before %s window" % decision_kind)
		var view := sim.view_for(int(d.actor))
		if view.turn == turn_number and int(d.actor) == actor and d.kind == decision_kind:
			return true
		var option: Dictionary
		match d.kind:
			"gz_reveal":
				var show: bool = reveal.has(int(d.actor)) and view.players[int(d.actor)].gz_revealed == 0
				option = _find(d, "gz_main" if show else "pass")
			"play": option = _find(d, "end")
			"discard": option = _prefer_first(sim, d, "shan")
			_: option = _find(d, "pass")
		if not _send(sim, d, option):
			return false
	return _expect(false, "unreached %s decision" % decision_kind)


func _diaohu() -> void:
	var sim := _fixed([["gz_diaohu", "sha", "nanman", "tiesuo"], ["gz_wuxie"], [], []])
	if not _at_turn(sim, 1, 0, [0]):
		return
	_expect(_find(_decision(sim), "use", "sha", 2).is_empty(), "opposite seat originally out of attack range")
	if not _use_group(sim, "gz_diaohu", [1, 3]) or not _take(sim, "counter", "pass"):
		return
	var view := sim.view_for(0)
	_expect(view.players[1].alive and view.players[1].away and view.players[3].away, "away is not death")
	var d := _decision(sim)
	_expect(_find(d, "use", "sha", 1).is_empty() and not _find(d, "use", "sha", 2).is_empty(), "excluded from targeting and distance")
	_expect(not _groups(d, "tiesuo").has([1]), "chain picker excludes away seats")
	if _take(sim, "play", "use", "nanman", 0):
		_expect(_decision(sim).get("kind") == "play" and _last(sim, "damage").get("target") == 2, "away seat does not play Wuxie or resolve the AOE")
	if _at_turn(sim, 2, 1, []):
		view = sim.view_for(0)
		_expect(not view.players[1].away and not view.players[3].away, "return before next seat is chosen")
	_check_replay(sim)


func _fire_queue() -> void:
	var sim := _fixed([["gz_mingguang"], [], [], ["gz_huoshao", ["sha", "fire"], "huogong"]])
	if not _at_turn(sim, 1, 0, [0]) or not _take(sim, "play", "use", "gz_mingguang", 0) or not _at_turn(sim, 4, 3, [1, 2, 3]):
		return
	var hp: Array = sim.view_for(0).players.map(func(p: Dictionary) -> int: return int(p.hp))
	if not _use_group(sim, "gz_huoshao", [0, 1]):
		return
	var view := sim.view_for(0)
	_expect(view.players[0].hp == hp[0] and view.players[1].hp == hp[1] - 1 and view.players[2].hp == hp[2], "adjacent faction alone; Fire armor cancels one")
	if _take(sim, "play", "use", "huogong", 0) and _take(sim, "play", "use", "sha", 0):
		_expect(_last(sim, "card_ineffective").get("skill") == "gz_mingguang" and sim.view_for(0).players[0].hp == hp[0], "both fire attack and fire Sha canceled")
	_check_replay(sim)


func _link_and_flood() -> void:
	var sim := _fixed([["gz_luli", "gz_luli", "gz_shuiyan", "gz_shuiyan"], [], ["gz_mingguang"], ["bagua"]])
	if not _at_turn(sim, 1, 0, [0]):
		return
	_expect(not _find(_decision(sim), "recast", "gz_luli").is_empty() and _groups(_decision(sim), "gz_luli").is_empty(), "no large faction: recast only")
	if not _at_turn(sim, 3, 2, [1, 2]) or not _take(sim, "play", "use", "gz_mingguang", 2):
		return
	if not _at_turn(sim, 4, 3, [3]) or not _take(sim, "play", "use", "bagua", 3) or not _at_turn(sim, 5, 0, [0, 1, 2, 3]):
		return
	var d := _decision(sim)
	_expect(_groups(d, "gz_luli").has([0, 1]) and _groups(d, "gz_luli").has([2, 3]), "only large and small sets, not individual factions")
	if not _use_group(sim, "gz_luli", [2, 3]):
		return
	var v := sim.view_for(0)
	_expect(not v.players[2].linked and v.players[3].linked, "small faction Fire Armor prevents linking")
	var seq := int(v.events.back().seq)
	if not _use_group(sim, "gz_luli", [2, 3]):
		return
	_expect(_draws_since(sim, seq) == [[3, 1]], "already linked instead draws")
	if not _take(sim, "play", "use", "gz_shuiyan", 2) or not _take(sim, "sb_flood", "sb_strip"):
		return
	_expect(sim.view_for(0).players[2].armor.is_empty() and _find(_decision(sim), "use", "gz_shuiyan", 2).is_empty(), "Flood discards real equipment and cannot target empty area")
	if _take(sim, "play", "use", "gz_shuiyan", 3) and _take(sim, "sb_flood", "sb_lightning_damage"):
		_expect(_last(sim, "damage").get("nature") == "thunder" and not sim.view_for(0).players[3].linked, "thunder branch resolves a linked hit")
	_check_replay(sim)


func _chiling() -> void:
	var sim := _fixed([["gz_chiling"], ["bagua"], [], []], 0, [4, 3, 1, 3])
	if not _at_turn(sim, 1, 0, [0]) or not _use_group(sim, "gz_chiling", [1, 2, 3]):
		return
	if not _take(sim, "sb_chiling", "sb_gear_discard") or not _take(sim, "sb_chiling", "sb_lose_hp"):
		return
	_expect(_last(sim, "hp_loss").get("actor") == 2 and _last(sim, "damage").is_empty(), "HP loss is not damage")
	_expect(_last(sim, "death").get("source") == -1, "edict loss does not award a damage source")
	if _take(sim, "sb_chiling", "sb_show_vice"):
		var view := sim.view_for(0)
		_expect(view.players[1].role == "" and view.players[3].gz_revealed == 2 and view.players[3].gz_main == "", "one chosen reveal and other seat stays dark")
		_expect(_last(sim, "draw").get("actor") == 3 and _last(sim, "draw").get("amount") == 1, "reveal branch adds one card")
	_check_replay(sim)


func _feast() -> void:
	var sim := _fixed([["tiesuo"], [], ["gz_feast"], []], 0, [4, 1, 1, 3])
	if not _at_turn(sim, 1, 0, [0]) or not _use_group(sim, "tiesuo", [0, 1]) or not _at_turn(sim, 3, 2, [0, 1, 2]):
		return
	if not _use_group(sim, "gz_feast", [2, 0, 1]):
		return
	_expect(_decision(sim).get("actor") == 2 and _decision(sim).get("amount") == 2, "caster X = selected faction count; choices separate")
	if not _take(sim, "sb_feast", "sb_heal") or not _take(sim, "sb_feast", "sb_draw") or not _take(sim, "sb_feast", "sb_heal"):
		return
	var v := sim.view_for(0)
	_expect(v.players[2].hp == 3 and not v.players[0].linked and v.players[1].linked and v.players[1].hp == 2,
		"caster heals X; others draw-reset or heal one")
	_check_replay(sim)


func _xietianzi() -> void:
	var sim := _fixed([["gz_xietianzi", "bagua"], [], [], []])
	if not _at_turn(sim, 1, 0, [0]):
		return
	_expect(_find(_decision(sim), "use", "gz_xietianzi").is_empty(), "no edict when not major")
	if not _take(sim, "play", "use", "bagua", 0) or not _at_turn(sim, 5, 0, [0, 1, 2, 3]):
		return
	var before := int(sim.view_for(0).round)
	if not _take(sim, "play", "use", "gz_xietianzi", 0):
		return
	while _decision(sim).get("kind") == "discard":
		var d := _decision(sim)
		if not _send(sim, d, _prefer_first(sim, d, "shan")):
			return
	var request := _decision(sim)
	if not _expect(request.get("kind") == "sb_xie_pay" and sim.view_for(0).phase == "end", "extra-turn payment after discard phase"):
		return
	var armor := int(sim.view_for(0).players[0].armor.id)
	var opts: Array = request.options.filter(func(op: Dictionary) -> bool: return op.card == armor)
	if not _expect(opts.size() == 1, "equipment is an allowed extra-turn payment") or not _send(sim, request, opts[0]):
		return
	var view := sim.view_for(0)
	_expect(view.turn == 6 and view.active == 0 and view.round == before and view.players[0].armor.is_empty(), "paid extra turn, same seat without advancing a round")
	_check_replay(sim)


func _seal_and_mount() -> void:
	var sim := _fixed([[], [], ["gz_yuxi", "gz_jingfan", "sha"], []], 2)
	if not _at_turn(sim, 1, 2, []) or not _take(sim, "play", "use", "gz_yuxi", 2):
		return
	_expect(not sim.view_for(0).players[2].major and _find(_decision(sim), "use", "sha", 0).is_empty(), "dark seal inactive; base reach one")
	if not _take(sim, "play", "use", "gz_jingfan", 2):
		return
	_expect(not _find(_decision(sim), "use", "sha", 0).is_empty(), "Jingfan reduces distance")
	if not _at_turn(sim, 4, 1, [0, 1]):
		return
	_expect(sim.view_for(0).players[0].major and not sim.view_for(0).players[2].major, "position while holder remains unrevealed")
	var seq := int(sim.view_for(0).events.back().seq)
	if not _at(sim, 5, 2, "sb_seal", [0, 1, 2]):
		return
	var view := sim.view_for(0)
	_expect(view.players[2].major and not view.players[0].major and not view.players[1].major, "revealed seal makes one faction sole major")
	_expect([2, 3] in _draws_since(sim, seq), "seal adds one at draw phase")
	if _take(sim, "sb_seal", "sb_look", "gz_zhibi", 3):
		_expect(_last(sim, "use").get("virtual") == true and _decision(sim).kind == "gz_inspect", "virtual Zhibi, no fabricated material")
		if _take(sim, "gz_inspect", "gz_look_main"):
			_expect(sim.view_for(0).decision.is_empty() and sim.view_for(2).decision.intel.hero == "ganning", "virtual inspect keeps its result private")
			_take(sim, "gz_read", "gz_ack")
	_check_replay(sim)


func _mirror(protect: bool) -> void:
	var sim := _fixed([["sha"], ["gz_huxin"], [], []], 1, [4, 1, 3, 3])
	if not _at_turn(sim, 1, 1, [1]) or not _take(sim, "play", "use", "gz_huxin", 1):
		return
	if not _at_turn(sim, 4, 0, [0, 1]) or not _take(sim, "play", "use", "sha", 1) or not _take(sim, "dodge", "pass"):
		return
	if _take(sim, "sb_mirror", "sb_protect" if protect else "pass"):
		var view := sim.view_for(0)
		_expect(view.players[1].alive == protect and view.players[1].armor.is_empty(), "lethal guard only when chosen")
		_expect((_last(sim, "damage_prevented").get("skill") == "gz_huxin") == protect, "mirror emits prevention instead of actual damage")
	_check_replay(sim)


func _country_weapons() -> void:
	var sim := _fixed([["gz_qinglong", "sha", "sha"], [], ["gz_fangtian", "sha"], []], 0)
	if not _at_turn(sim, 1, 0, [0]) or not _take(sim, "play", "use", "gz_qinglong", 0) or not _take(sim, "play", "use", "sha", 1):
		return
	var view := sim.view_for(0)
	_expect(view.players[1].reveal_locked and not view.players[2].reveal_locked, "green dragon reveal lock scoped to pending Sha target")
	if not _take(sim, "dodge", "respond", "shan"):
		return
	_expect(_decision(sim).kind == "play" and not sim.view_for(0).players[1].reveal_locked, "lock released; not identity pursuit")
	if not _at_turn(sim, 3, 2, [0, 1, 2]) or not _take(sim, "play", "use", "gz_fangtian", 2):
		return
	if not _at_turn(sim, 7, 2, [0, 1, 2, 3]):
		return
	var d := _decision(sim)
	_expect(not _groups(d, "sha").has([0, 1]) and _groups(d, "sha").has([3, 0]), "country halberd rejects same faction, not last-card bound")
	var before := int(sim.view_for(0).players[0].hp)
	if _use_group(sim, "sha", [3, 0]) and _take(sim, "dodge", "respond", "shan"):
		_expect(_decision(sim).kind == "play" and sim.view_for(0).players[0].hp == before and
			_last(sim, "card_ineffective").get("skill") == "gz_fangtian", "a successful dodge cuts off remaining targets")
	_check_replay(sim)


func _lianheng(revealed_target: bool) -> void:
	var marked := [["jiu", "", true], ["gz_diaohu", "", true], ["tao", "", true], ["gz_huoshao", "", true]]
	var sim := _fixed([marked, [], [], []])
	if not _at_turn(sim, 5 if revealed_target else 1, 0, [0, 1, 2] if revealed_target else [0]):
		return
	var target := 2 if revealed_target else 3
	_expect(_find(_decision(sim), "sb_lianheng_begin", "", 1).is_empty() if revealed_target else true, "not permitted to an ally")
	if not _take(sim, "play", "sb_lianheng_begin", "", target):
		return
	var start := int(sim.view_for(target).hand.size())
	var own := int(sim.view_for(0).hand.size())
	for i in range(3):
		if not _take(sim, "sb_lianheng", "sb_select_marked"):
			return
	_expect(_find(_decision(sim), "sb_select_marked").is_empty(), "at most 3, cannot double-select")
	if _take(sim, "sb_lianheng", "sb_send"):
		var view := sim.view_for(0)
		var transfer := _last(sim, "lianheng")
		_expect(sim.view_for(target).hand.size() == start + 3 and view.hand.size() == own - (0 if revealed_target else 3),
			"physical give and correct draw for revealed versus dark")
		_expect(not transfer.has("shown") and _find(_decision(sim), "sb_lianheng_begin").is_empty(), "no public face or second activation")
	_check_replay(sim)


func _sweep() -> void:
	var wins := 0
	for n in range(370, 390):
		var sim := Kernel.new()
		if not _expect(sim.start_shibei(n, HEROES[0]), "normal Shibei game"):
			continue
		var seq := 0
		for i in range(2800):
			var seat := sim.waiting_seat()
			if seat < 0:
				break
			var view := sim.view_for(seat)
			var opt := Ai.pick(view)
			if not _expect(not opt.is_empty() and sim.submit(seat, int(view.decision.request_id), int(view.revision), opt.id).ok
					and sim.audit_zones().is_empty(), "legal AI command and zone conservation in seed %d" % n):
				break
			seq = _note_played(sim, seq)
		if _expect(sim.finished(), "full match resolved"):
			wins += int(sim.view_for(0).winner != "draw")
			_expect(Replay.validate_replay(sim.replay_record(), false).ok, "normal shuffled match replay")
	_expect(wins >= 1, "ended with a true faction winner")
	var missing := {}
	for row: Array in SB.DECK:
		var key := _face(row[2], row[3] if row.size() >= 4 else "")
		if not _played.has(key):
			missing[key] = true
	_expect(missing.is_empty() and _played.size() == SB.FACES, "every printed face was played")
	print("PC_SHIBEI_SWEEP games=20 faction_wins=%d missing=%s" % [wins, str(missing.keys())])
