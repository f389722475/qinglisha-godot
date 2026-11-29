extends SceneTree

const K := preload("res://rules/match_kernel.gd")
const R := preload("res://rules/replay_codec.gd")
const AI := preload("res://rules/identity_ai.gd")
const C := preload("res://content/identity_catalog.gd")
const M := C.Midautumn
const H := preload("res://rules/pc_huan_skill_pool.gd")
const HEROES := ["caocao", "guanyu", "zhangfei", "zhaoyun", "ganning", "huangyueying", "simayi", "daqiao"]
const SWAP := ["heart", 3, M.SWAP_SKILL]
const DROP := ["club", 12, M.DROP_SKILL]
const SHA := ["club", 6, "sha"]
const FILL := ["club", 6, "lebu"]
const WUXIE := ["spade", 11, "wuxie"]
const EMPTY := [[], [], [], [], [], [], [], []]
const SEED := 3
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAILED: ", message)


func _config(opening: Array, plan: Array, other_cards := {}, draws: Array = [FILL, FILL], hp1 := 4) -> Dictionary:
	var deck := opening.duplicate(true)
	for i in range(4, 35):
		deck.append(other_cards.get(i, FILL))
	deck.append_array(draws)
	for i in range(25):
		deck.append(FILL)
	return {"heroes": HEROES, "deck": deck, "hp": [4, hp1, 4, 4, 4, 4, 4, 4], "huan_loadout": plan}


func _fixture(config: Dictionary) -> K:
	var sim := K.new()
	_check(sim.start_card_lab(SEED, HEROES[0], M.SKILL_RULESET, config), "eight independent chosen skill sets and valid fixture")
	return sim


func _decision(sim: K) -> Dictionary:
	return sim.view_for(sim.waiting_seat()).get("decision", {})


func _op(sim: K, action: String, effect := "", target := -2) -> Dictionary:
	for op: Dictionary in _decision(sim).get("options", []):
		if op.action == action and (effect.is_empty() or op.effective == effect) and (target == -2 or op.target == target):
			return op
	return {}


func _apply(sim: K, op: Dictionary) -> bool:
	var d := _decision(sim)
	var ok := not op.is_empty() and bool(sim.submit(int(d.actor), int(d.request_id), int(d.revision), op.id).ok)
	_check(ok and sim.audit_zones().is_empty(), "accepted choice and conserved physical zones: " + str(op.get("id", d.get("kind"))))
	return ok


func _send(sim: K, action: String, effect := "", target := -2) -> bool:
	var op := _op(sim, action, effect, target)
	if op.is_empty():
		_check(false, "missing action %s/%s/%d in %s" % [action, effect, target, _decision(sim).get("kind")])
		return false
	return _apply(sim, op)


func _skills(sim: K, seat: int) -> Array:
	return sim.view_for(0).players[seat].huan_skills.map(func(s: Dictionary) -> String: return s.id)


func _events(sim: K, type: String) -> Array:
	return sim.view_for(0).events.filter(func(ev: Dictionary) -> bool: return ev.kind == type)


func _replay(sim: K, fixture := true) -> void:
	var record: Dictionary = JSON.parse_string(JSON.stringify(sim.replay_record()))
	var result := R.validate_replay(record, fixture)
	_check(result.ok and record.deck_sha256 == M.SKILL_DECK_SHA and record.mode == M.MODE,
		"typed skill membership and RNG replay with unchanged authoritative fingerprint: " + str(result.get("reason", "")))
	record.deck_sha256 = M.DECK_SHA
	_check(R.mode_id(record).is_empty(), "v0.1 recipe pin cannot validate new skill tricks")


func _swap_then_remove() -> void:
	var setup := _config([SHA, SHA, SWAP, DROP], [["paoxiao"], [], ["qicai"], [], [], [], [], []],
		{4: SHA}, [DROP, FILL])
	var sim := _fixture(setup)
	_check(_skills(sim, 0) == ["paoxiao"] and not sim._has_skill(0, "jianxiong")
		and not sim._has_skill(2, "paoxiao") and not sim._has_qicai(5) and sim._has_qicai(2),
		"portrait ability never leaks into independently assigned skill set")
	_check(_op(sim, "use", M.DROP_SKILL, 0).is_empty() and _op(sim, "use", M.SWAP_SKILL, 1).is_empty(),
		"removal cannot target self, neither trick can target a seat without an adjustable skill")
	if not _send(sim, "use", "sha", 1):
		return
	_check(not _op(sim, "use", "sha", 1).is_empty(), "the pre-existing adjustable Paoxiao allows a second Sha")
	if not _send(sim, "use", M.SWAP_SKILL, 0):
		return
	var changed := _events(sim, "ma_skill_change")
	_check(_skills(sim, 0) == ["longdan"] and changed.size() == 1
		and changed[0].lost_spell == 34 and changed[0].gained_spell == 37 and _op(sim, "use", "sha", 1).is_empty(),
		"swap really disables the old active-turn rule and assigns another actual skill on the same portrait")
	if not _send(sim, "use", M.DROP_SKILL, 2):
		return
	_check(_skills(sim, 2).is_empty() and not sim._has_qicai(2) and _op(sim, "use", M.DROP_SKILL, 2).is_empty()
		and _events(sim, "ma_skill_change").size() == 2, "removal ends the executable distance rule, leaving no phantom target")
	if not _send(sim, "end") or not _send(sim, "use", "sha", 0):
		return
	var shan := _op(sim, "respond", "shan")
	_check(_decision(sim).get("kind") == "dodge" and shan.get("skill") == "longdan",
		"newly acquired Longdan provides a real response on a different hero")
	if not _apply(sim, shan):
		return
	_check(sim.view_for(0).players[0].hp == 4 and sim._discard.has(shan.card), "response prevents damage and consumes its physical Sha")
	_replay(sim)


func _counter_and_recast() -> void:
	var sim := _fixture(_config([SWAP, DROP, FILL, FILL], [["jizhi"], ["guicai"], [], [], [], [], [], []], {8: WUXIE}))
	if not _send(sim, "use", M.SWAP_SKILL, 1):
		return
	_check(_decision(sim).get("kind") == "jizhi", "ordinary trick joins the existing Jizhi window")
	if not _send(sim, "invoke") or not _send(sim, "respond", "wuxie"):
		return
	_check(_skills(sim, 1) == ["guicai"] and _events(sim, "ma_skill_change").is_empty(),
		"standard Wuxie cancels the real mutation, not the declared use")
	_replay(sim)

	sim = _fixture(_config([SWAP, DROP, FILL, FILL], EMPTY))
	_check(_op(sim, "use", M.SWAP_SKILL).is_empty() and _op(sim, "use", M.DROP_SKILL).is_empty(),
		"no legal target does not disable the native zero-target recast")
	if not _send(sim, "recast", M.SWAP_SKILL) or not _send(sim, "recast", M.DROP_SKILL):
		return
	_check(_events(sim, "use").is_empty() and _events(sim, "ma_skill_change").is_empty() and _events(sim, "discard").size() == 2
		and sim.view_for(0).hand.size() == 6 and sim._discard.has(0) and sim._discard.has(1),
		"both recasts discard only the paid physical card and draw one without a use/skill event")
	_replay(sim)


func _protected_npc() -> void:
	var sim := _fixture(_config([SHA, SWAP, DROP, FILL], [[], ["qicai"], [], [], [], [], [], []], {}, [FILL, FILL], 1))
	if not _send(sim, "use", "sha", 1):
		return
	var slot: Dictionary = sim.view_for(0).players[1]
	_check(slot.npc and slot.alive and slot.character_id == 4017 and _skills(sim, 1).is_empty()
		and not sim._has_qicai(1) and _op(sim, "use", M.SWAP_SKILL, 1).is_empty()
		and _op(sim, "use", M.DROP_SKILL, 1).is_empty(),
		"Wu Gang's innate spells are not beginner skills nor inherited from the eliminated seat")
	_replay(sim)


func _original_deck() -> void:
	var sim := K.new()
	_check(sim.start_card_lab(7317, HEROES[0], M.SKILL_RULESET), "native deck can spawn on a normal seed")
	var full := M.native_prints(M.SKILL_RULESET)
	var actual: Array = []
	for card in sim._cards:
		var face: Array = [card.suit, card.rank, card.type]
		if card.has("nature"):
			face.append(card.nature)
		actual.append([card.native_card_id, face])
	_check(full.size() == 131 and actual == full
		and JSON.stringify([full, M.RABBITS]).sha256_text() == M.SKILL_DECK_SHA,
		"all 131 non-hidden group-202 prints retain IDs/ranks/suits, including identical spade Q duplicates")
	var commits := 0
	var mutations := {M.SWAP_SKILL: false, M.DROP_SKILL: false}
	var tick := 0
	while not sim.finished() and commits < 2200:
		var view := sim.view_for(sim.waiting_seat())
		var op := AI.pick(view)
		for choice: Dictionary in view.get("decision", {}).get("options", []):
			if choice.action == "use" and choice.effective in M.SKILL_TRICKS:
				op = choice
				break
		if not _apply(sim, op):
			break
		for ev: Dictionary in _events(sim, "ma_skill_change"):
			if int(ev.seq) > tick:
				mutations[ev.card] = true
				tick = int(ev.seq)
		commits += 1
	_check(sim.finished() and mutations.values().all(func(v: bool) -> bool: return v)
		and _events(sim, "match_end").size() == 1 and sim._cards.size() == 143,
		"unstacked deal completes with both printed tricks executed and exact hidden insertion")
	print("PC_HUAN_POOL_SHUFFLED seed=7317 commits=%d winner=%s hash=%s" % [commits, sim._winner, sim.fingerprint()])
	_replay(sim, false)


func _run() -> void:
	_check(H.loadout([[], ["unported"], [], [], [], [], [], []]).is_empty()
		and H.loadout([[], ["qicai", "qicai"], [], [], [], [], [], []]).is_empty(),
		"no unknown skills, even when a fixture provides arbitrary data")
	_check(not K.new().start_card_lab(SEED, HEROES[0], M.RULESET, _config([SWAP, DROP, FILL, FILL], EMPTY)),
		"v0.1 refuses late-arriving skill metadata and cards")
	_swap_then_remove()
	_counter_and_recast()
	_protected_npc()
	_original_deck()
	if failures == 0:
		print("PC_HUAN_SKILL_TRICKS PASS: 131 original prints, replace/remove/recast, %d assertions" % checks)
	else:
		printerr("PC_HUAN_SKILL_TRICKS FAIL: %d of %d checks" % [failures, checks])
	quit(int(failures > 0))
