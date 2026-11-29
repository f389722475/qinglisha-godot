extends "res://tests/test_original_pc_guozhan_relics.gd"
## Drive Wei / Shu / Wu choices through the real request and replay paths.

const Fac := preload("res://content/pc_guozhan_factions.gd")


func _run() -> void:
	_faction_recipe()
	_haoling(false)
	_haoling(true)
	_kefu(false)
	_kefu(true)
	_kefu_counter()
	_guguo(true)
	_guguo(false)
	_faction_sweep()
	var count := 0
	for key: String in Fac.CARDS:
		count += int(_played.has(key))
	_expect(count == 3, "all faction tricks were actually used")
	print("PC_GZ_FACTIONS %s: 167 physical cards, %d/3 faction tricks exercised, %d checks, %d errors" %
		["PASS" if _errors == 0 else "FAIL", count, _checks, _errors])
	quit(0 if _errors == 0 else 1)


func _faction_fixture(hands: Array, heroes: Array, first := 0, hp: Array = []) -> Kernel:
	var deck: Array = []
	for offset in range(4):
		var row: Array = hands[(first + offset) % 4].duplicate()
		row.resize(4)
		for face: Variant in row:
			deck.append(_spec(face))
	for i in range(54):
		deck.append(["heart", i % 13 + 1, "shan"])
	var setup := {"heroes": heroes, "first": first, "deck": deck}
	if not hp.is_empty():
		setup.hp = hp
	var sim := Kernel.new()
	_expect(sim.start_guozhan_factions(917, heroes[0], setup), "three-faction card fixture")
	return sim


func _faction_recipe() -> void:
	var sim := Kernel.new()
	if not _expect(sim.start_guozhan_factions(917, "sunquan"), "additional Wu pair in this ruleset only"):
		return
	_expect(sim.view_for(0).players[0].gz_main == "sunquan" and sim.view_for(0).players[0].gz_vice == "zhouyu", "real Wu hero pair")
	_expect(C.player_name(sim.view_for(0).players[0]) == "孙权" and not sim.view_for(1).players[0].has("profile"),
		"new reserve's public profile cannot expose a dark general")
	_expect(Fac.deck().size() == 167 and sim.view_for(0).deck_count == 151, "distinct physical recipe")
	_expect(JSON.stringify(Fac.deck()).sha256_text() == Fac.DECK_SHA, "exact faction recipe fingerprint")
	var snapshot := sim.replay_record()
	_expect(Replay.validate_replay(snapshot, false).ok, "real faction replay loads")
	snapshot.deck_sha256 = Relics.DECK_SHA
	_expect(not Replay.validate_replay(snapshot, false).ok, "cannot load earlier 164-card recipe")
	_expect(not Kernel.new().start_shibei_relics(917, "sunquan"), "new pair does not leak into old roster")


func _haoling(gain: bool) -> void:
	var heroes := ["guanyu", "caocao", "ganning", "sunquan"]
	var sim := _faction_fixture([["gz_haolingtianxia"], [], [], ["bagua"]],
		heroes, 1, [4, 3, 1, 3])
	if gain:
		if not _at_turn(sim, 3, 3, [1, 3]) or not _take(sim, "play", "use", "bagua", 3):
			return
	if not _at_turn(sim, 4, 0, [0, 1, 3]):
		return
	_expect(_find(_decision(sim), "use", "gz_haolingtianxia", 0).is_empty()
		and _find(_decision(sim), "use", "gz_haolingtianxia", 2).is_empty(), "not self and not the minimum-HP seat")
	var hp := int(sim.view_for(0).players[3].hp)
	if not _take(sim, "play", "use", "gz_haolingtianxia", 3):
		return
	var before := int(sim.view_for(0).hand.size())
	if (not _expect(_decision(sim).actor == 0, "caster can respond first as a non-target")
			or not _take(sim, "gf_hao_reply", "pass" if gain else "gf_hao_sha")):
		return
	if not gain:
		if not _take(sim, "gf_hao_pay", "discard") or not _take(sim, "dodge", "pass"):
			return
		_expect(sim.view_for(0).hand.size() == before - 1, "non-Wei paid one real card")
	var wei_view := sim.view_for(1)
	_expect(wei_view.decision.get("kind") == "gf_hao_reply" and wei_view.players[1].role == "wei", "Wei uses public camp, not hidden identity")
	if gain:
		if not _take(sim, "gf_hao_reply", "gf_hao_gain") or not _take(sim, "gf_hao_card", "remove_armor"):
			return
		var v := sim.view_for(1)
		_expect(v.hand.size() == wei_view.hand.size() + 1 and v.players[3].armor.is_empty() and
			_last(sim, "skill_taken").shown.type == "bagua", "Wei takes a visible physical piece rather than discarding it")
	else:
		if not _take(sim, "gf_hao_reply", "gf_hao_sha") or not _take(sim, "dodge", "pass"):
			return
		var attack := _last(sim, "use")
		_expect(sim.view_for(1).hand.size() == wei_view.hand.size() and sim.view_for(0).players[3].hp == hp - 2
			and attack.actor == 1 and attack.target == 3 and attack.virtual and attack.materials.is_empty()
			and not attack.has("shown"), "Wei Sha free, ignores distance, has no physical material")
	if not _take(sim, "gf_hao_reply", "gf_hao_discard") or not _take(sim, "gf_hao_card", "hidden"):
		return
	var discarded := _last(sim, "discard")
	_expect(_decision(sim).get("kind") == "play" and discarded.reason == "gz_haolingtianxia" and discarded.actor == 3,
		"remaining seat may discard a target card; target itself is not prompted")
	_check_replay(sim)


func _kefu(shu_attack: bool) -> void:
	var heroes := ["caocao", "guanyu", "ganning", "sunquan"]
	var sim := _faction_fixture([["gz_kefuzhongyuan", "sha", "sha"], [], [], []], heroes)
	if not _at_turn(sim, 5, 0, [0, 1]) or not _take(sim, "play", "use", "sha", 1) or not _take(sim, "dodge", "respond", "shan"):
		return
	var menu := _decision(sim)
	_expect(_groups(menu, "gz_kefuzhongyuan").size() == 15 and _find(menu, "use", "sha", 1).is_empty(),
		"all 15 nonempty sets of four present seats; normal Sha already spent")
	if not _use_group(sim, "gz_kefuzhongyuan", [0, 1, 3]):
		return
	_expect(_decision(sim).actor == 0, "source may be included")
	if not _take(sim, "gf_ke_reply", "gf_ke_sha", "", 1) or not _take(sim, "dodge", "pass"):
		return
	var before := sim.view_for(1)
	_expect(before.decision.bonus == 1 and _find(before.decision, "gf_ke_sha", "", 2).size() > 0
		and _find(before.decision, "gf_ke_sha", "", 3).is_empty(), "Shu bonus on recipient; normal selected Sha range")
	if shu_attack:
		var hp := int(before.players[2].hp)
		if not _take(sim, "gf_ke_reply", "gf_ke_sha", "", 2) or not _take(sim, "dodge", "pass"):
			return
		_expect(sim.view_for(1).players[2].hp == hp - 2 and _last(sim, "damage").amount == 2, "Shu virtual hit starts at two damage")
	else:
		if not _take(sim, "gf_ke_reply", "gf_ke_draw"):
			return
		_expect(sim.view_for(1).hand.size() == before.hand.size() + 2, "Shu alternative draws two")
	var mate := sim.view_for(3)
	if _take(sim, "gf_ke_reply", "gf_ke_draw"):
		_expect(sim.view_for(3).hand.size() == mate.hand.size() + 1 and _decision(sim).get("kind") == "play",
			"non-Shu draws one and use finishes after all selected targets")
	_expect(_find(_decision(sim), "use", "sha", 1).is_empty(), "granted virtual use did not reset or consume a normal quota")
	_check_replay(sim)


func _kefu_counter() -> void:
	var heroes := ["caocao", "guanyu", "ganning", "sunquan"]
	var sim := _faction_fixture([["gz_kefuzhongyuan"], [], [], ["wuxie"]], heroes)
	if not _at_turn(sim, 1, 0, [0]) or not _use_group(sim, "gz_kefuzhongyuan", [1, 2]):
		return
	var before: int = sim.view_for(1).hand.size()
	if not _take(sim, "counter", "respond", "wuxie"):
		return
	_expect(_decision(sim).get("actor") == 2 and sim.view_for(1).hand.size() == before,
		"counter negates only the first recipient, not the whole group")
	if _take(sim, "gf_ke_reply", "gf_ke_draw"):
		_expect(_last(sim, "draw").actor == 2, "remaining recipient resolves after cancellation")
	_check_replay(sim)


func _guguo(wu: bool) -> void:
	var heroes := ["ganning", "sunquan", "guanyu", "caocao"] if wu else ["caocao", "sunquan", "guanyu", "ganning"]
	var sim := _faction_fixture([["gz_guguoanbang"], [], [], []], heroes)
	if not _at_turn(sim, 5, 0, [0, 1, 2]):
		return
	var before := sim.view_for(0)
	if not _take(sim, "play", "use", "gz_guguoanbang", 0):
		return
	_expect(sim.view_for(0).hand.size() == before.hand.size() + 7 and _last(sim, "draw").amount == 8,
		"eight real draws after spending the trick")
	for _i in range(7):
		if _i < 6:
			_expect(_find(_decision(sim), "gf_gu_commit").is_empty(), "cannot commit fewer than six cards")
		if not _take(sim, "gf_gu_pay", "gf_gu_select"):
			return
	var selected: Array = _decision(sim).selected_ids
	_expect(selected.size() == 7 and sim.view_for(1).decision.is_empty(), "may choose more than six; private pending selection")
	var other_before := int(sim.view_for(1).hand.size())
	if not _take(sim, "gf_gu_pay", "gf_gu_commit"):
		return
	if wu:
		var d := _decision(sim)
		_expect(d.get("kind") == "gf_gu_assign" and d.options.all(func(op: Dictionary) -> bool:
			return op.action == "pass" or (op.target == 1 and selected.has(op.card))), "assign only fresh discards to another revealed Wu")
		for _i in range(2):
			if not _take(sim, "gf_gu_assign", "gf_gu_give", "", 1):
				return
		_expect(sim.view_for(1).hand.size() == other_before + 2 and _decision(sim).get("kind") == "play",
			"two per recipient; no self, no unrevealed or non-Wu target")
	else:
		_expect(sim.view_for(1).hand.size() == other_before and _decision(sim).get("kind") == "play", "non-Wu cannot allocate discards to outsiders")
	_check_replay(sim)


func _faction_sweep() -> void:
	var done := 0
	for n in range(650, 658):
		var sim := Kernel.new()
		if not _expect(sim.start_guozhan_factions(n, HEROES[0]), "normal shuffle of 167 physical cards"):
			continue
		var seq := 0
		for i in range(2100):
			var seat := sim.waiting_seat()
			if seat < 0:
				break
			var view := sim.view_for(seat)
			var option := Ai.pick(view)
			if (option.is_empty() or not sim.submit(seat, int(view.decision.request_id), int(view.revision), option.id).ok
					or not sim.audit_zones().is_empty()):
				_expect(false, "illegal normal faction command, seed %d at %d" % [n, i])
				break
			seq = _note_played(sim, seq)
		if _expect(sim.finished(), "normal expanded match ended"):
			done += int(sim.view_for(0).winner != "draw")
			_expect(Replay.validate_replay(sim.replay_record(), false).ok, "normal faction replay deterministic")
	_expect(done > 0, "some actual faction wins")
	print("PC_GZ_FACTIONS_SWEEP games=8 faction_wins=%d" % done)
