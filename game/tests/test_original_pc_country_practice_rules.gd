extends SceneTree
## Rules and replay, not renderer acceptance.

const Kernel := preload("res://rules/match_kernel.gd")
const Replay := preload("res://rules/replay_codec.gd")
const AI := preload("res://rules/identity_ai.gd")
const D := preload("res://content/pc_country_practice.gd")
const DEFAULT := [
	["gz_32046", "gz_32047"], ["gz_32000", "gz_32001"], ["gz_32006", "gz_32009"],
	["gz_32017", "gz_32021"], ["gz_32030", "gz_32031"], ["gz_32033", "gz_32035"],
]
var _checks := 0
var _errors := 0
var _seen := {}


func _initialize() -> void:
	call_deferred("_run")


func _ok(ok: bool, note: String) -> bool:
	_checks += 1
	if not ok:
		_errors += 1
		printerr("FAIL ", note)
	return ok


func _run() -> void:
	_catalog()
	_doubled_responses_and_private_mark()
	_two_damage_skills()
	_luoshen()
	_marks()
	_seeded()
	var observed: Array = _seen.keys()
	observed.sort()
	var supported := D.SPELLS.keys().filter(func(id: String) -> bool: return not id.begins_with("gz_"))
	supported.sort()
	_ok(observed == supported, "each supported native character skill actually reached its activation event")
	print("PC_STANDARD_SKILLS_OBSERVED ", JSON.stringify(observed))
	var marker := "PASS" if _errors == 0 else "FAIL"
	print("PC_STANDARD_RULES %s: %d roster, %d checks, %d errors" % [marker, D.HEROES.size(), _checks, _errors])
	quit(0 if _errors == 0 else 1)


func _catalog() -> void:
	var printed := []
	for i in D.DECK.size():
		printed.append([D.PRINT_IDS[i]] + D.DECK[i])
	_ok(printed.size() == 108 and Array(D.PRINT_IDS).size() == 108 and JSON.stringify(printed).sha256_text() == D.DECK_SHA,
		"pinned native print IDs, face multiplicity and stable ordering")
	var pairs := 0
	for main: String in D.HEROES:
		for vice: String in D.HEROES:
			if not D.valid_pair(main, vice):
				continue
			pairs += 1
			var sim := Kernel.new()
			if not _ok(sim.start_country_practice(93, main, vice), "every valid ordered pair can seat a full disjoint table"):
				continue
			var own := sim.view_for(0)
			var second := sim.view_for(1)
			var pair: Array = [main, vice]
			var ids: Array = sim._players.map(func(p: Dictionary) -> Array: return p.gz_pair)
			_ok(D.valid_roster(ids, pair) and own.players.size() == 6, "AI combinations share the native camp, no repeat")
			_ok(own.players[0].gz_main == main and own.players[0].gz_vice == vice and own.players[0].max_hp == D.half_points(pair) >> 1,
				"ordered slots and native half-health")
			_ok(not second.players[0].has("profile") and not second.players[0].has("gz_skills") and second.players[0].hero.is_empty(),
				"foreign dark skills/profile never projected")
			_ok(sim.replay_record().setup == {"gz_deputy":vice}, "real record writes the chosen deputy, not an injected roster")
	_ok(pairs == 36, "36 legal ordered choices across all four native factions")
	_ok(not Kernel.new().start_country_practice(1, "gz_32046", "gz_32046")
		and not Kernel.new().start_country_practice(1, "gz_32046", "gz_32021")
		and not Kernel.new().start_country_practice(1, "caocao", "gz_32001"),
		"reject repeated, cross-camp and wrong-generation IDs")


func _fixed(roster: Array, hands: Array, tail: Array, first := 0) -> Kernel:
	var deck: Array = []
	for offset in D.SEATS:
		var hand: Array = hands[(first + offset) % D.SEATS]
		for i in range(4):
			var item: Variant = hand[i] if i < hand.size() else "tao"
			deck.append(item if item is Array else ["heart", 4, item])
	deck.append_array(tail)
	for i in range(28):
		deck.append(["heart", i % 13 + 1, "tao"])
	var sim := Kernel.new()
	_ok(sim.start_country_practice(711, roster[0][0], roster[0][1],
		{"first": first, "gz_roster": roster, "deck": deck}), "accepted native practice fixture")
	return sim


func _d(sim: Kernel) -> Dictionary:
	var actor := sim.waiting_seat()
	return sim.view_for(actor).decision if actor >= 0 else {}


func _take(sim: Kernel, kind: String, action: String, target := -2, effect := "", skill := "") -> bool:
	var d := _d(sim)
	if not _ok(d.get("kind") == kind, "request %s (got %s)" % [kind, d.get("kind")]):
		return false
	for op: Dictionary in d.options:
		if op.action == action and (target == -2 or int(op.target) == target) and (effect.is_empty() or op.effective == effect) \
				and (skill.is_empty() or op.skill == skill):
			return _send(sim, d, op)
	_ok(false, "missing %s among %s" % [action, str(d.options).left(580)])
	return false


func _send(sim: Kernel, d: Dictionary, op: Dictionary) -> bool:
	var seq := int(sim.view_for(0).events.back().seq)
	if not _ok(sim.submit(int(d.actor), int(d.request_id), int(d.revision), op.id).ok, "submit " + String(op.id)):
		return false
	for event: Dictionary in sim.view_for(0).events:
		if int(event.seq) > seq and event.kind == "skill" and event.has("native_spell_id"):
			_seen[event.skill] = true
	return _ok(sim.audit_zones().is_empty(), "each physical card has one zone")


func _doubled_responses_and_private_mark() -> void:
	var sim := _fixed(DEFAULT, [["sha", "juedou"], ["shan", "shan", "sha", "sha"], [], [], [], []], [])
	if not _take(sim, "gz_reveal", "pass") or not _take(sim, "play", "use", 1, "sha"):
		return
	var d := _d(sim)
	if not _ok(d.kind == "pcgz_wushuang" and sim.view_for(1).players[0].hero.is_empty() and sim.view_for(1).decision.is_empty(),
			"dark locked skill stays private until invocation"):
		return
	var before := sim.fingerprint()
	_ok(not sim.submit(1, int(d.request_id), int(d.revision), d.options[0].id).ok and before == sim.fingerprint(),
		"another seat cannot invoke a dark skill")
	if not _take(sim, "pcgz_wushuang", "invoke"):
		return
	var published: Dictionary = sim.view_for(1).players[0]
	_ok(published.gz_main == DEFAULT[0][0] and published.gz_vice.is_empty() and not published.has("gz_skills"),
		"invoking Wushuang reveals only Lü Bu")
	if not _ok(_d(sim).get("remaining") == 2, "two dodge count initially") or not _take(sim, "dodge", "respond"):
		return
	if not _ok(_d(sim).get("remaining") == 1 and sim.view_for(0).players[1].hp == 3, "one dodge does not settle Wushuang"):
		return
	if not _take(sim, "dodge", "respond") or not _take(sim, "play", "pcgz_vanguard_begin") \
			or not _take(sim, "pcgz_vanguard_target", "pcgz_mark_target", 1):
		return
	if not _take(sim, "pcgz_inspect", "gz_look_vice", 1):
		return
	var intel := _d(sim)
	var hidden: Dictionary = sim.view_for(2).players[1]
	_ok(intel.intel.hero == DEFAULT[1][1] and hidden.gz_vice.is_empty() and not hidden.has("profile")
		and not JSON.stringify(sim.view_for(2).events).contains(DEFAULT[1][1]), "vanguard private lookup does not reveal")
	if not _take(sim, "pcgz_read", "gz_ack") or not _take(sim, "play", "use", 1, "juedou"):
		return
	if not _ok(_d(sim).get("remaining") == 2, "duel starts with two in order against Lü Bu") or not _take(sim, "duel", "respond"):
		return
	if not _ok(_d(sim).get("remaining") == 1 and _d(sim).actor == 1, "first Sha cannot flip the duel"):
		return
	if not _take(sim, "duel", "respond"):
		return
	_ok(sim.view_for(0).players[0].hp == 3, "second Sha flips duel; Lü Bu lacking Sha now takes one damage")
	_ok(Replay.validate_replay(sim.replay_record(), true).ok and not Replay.validate_replay(sim.replay_record(), false).ok,
		"fixtures replay on opt-in only")


func _two_damage_skills() -> void:
	var pairs := DEFAULT.duplicate(true)
	pairs[0] = DEFAULT[1]
	pairs[1] = DEFAULT[0]
	var sim := _fixed(pairs, [[], ["sha"], [], [], [], []], [], 1)
	if not _take(sim, "gz_reveal", "pass") or not _take(sim, "play", "use", 0, "sha"):
		return
	if not _take(sim, "pcgz_wushuang", "pass"):
		return
	if not _take(sim, "pcgz_damage_order", "pcgz_first_fankui") or not _take(sim, "fankui_offer", "invoke"):
		return
	_ok(sim.view_for(1).players[0].gz_revealed == 2, "feedback publishes Sima only")
	if not _take(sim, "fankui_pick", "hidden") or not _take(sim, "jianxiong", "invoke"):
		return
	var p: Dictionary = sim.view_for(0).players[0]
	_ok(p.gz_revealed == 3 and p.gz_marks.gz_fish == 1 and p.hand_count == 6,
		"same damage permits both consecutive skill windows and the printed half reward")


func _luoshen() -> void:
	var pairs := DEFAULT.duplicate(true)
	pairs[0] = DEFAULT[2]
	pairs[2] = DEFAULT[0]
	var sim := _fixed(pairs, [[["spade",8,"sha"]], [], [], [], [], []],
		[["spade",3,"shunshou"], ["club",4,"sha"], ["heart",4,"tao"]])
	if not _take(sim, "gz_reveal", "pass") or not _take(sim, "pcgz_luoshen", "invoke") or not _take(sim, "guicai", "pass"):
		return
	_ok(sim._players[0].hand.size() == 4 and sim._ordering.size() == 1, "black judgment held until Luo Shen ends")
	if not _take(sim, "pcgz_luoshen", "invoke") or not _take(sim, "guicai", "pass"):
		return
	if not _take(sim, "pcgz_luoshen", "invoke") or not _take(sim, "guicai", "pass"):
		return
	_ok(sim.view_for(0).hand.size() == 8 and sim._ordering.is_empty(), "last red discards; two blacks join hand before draw")
	if not _take(sim, "play", "use", 3, "bingliang", "duanliang"):
		return
	_ok(sim._practice.duanliang_locked and sim.view_for(0).players[0].gz_revealed == 3, "long-cut supply locks Duan Liang this turn")
	_ok(_d(sim).get("kind") == "play" and _d(sim).options.all(func(op: Dictionary) -> bool: return op.skill != "duanliang"),
		"long-cut restriction appears in actual legal options")


func _marks() -> void:
	var sim := _fixed(DEFAULT, [[], [], [], [], [], []], [])
	if not _take(sim, "gz_reveal", "gz_both"):
		return
	_ok(sim.view_for(0).players[0].gz_marks == {"gz_fish":0,"gz_vanguard":1,"gz_bond":1},
		"native Lü Bu and Diao Chan grant a bond, not half health; first mark is independent")
	if not _take(sim, "play", "pcgz_bond_draw"):
		return
	_ok(sim.view_for(0).hand.size() == 8 and sim.view_for(0).players[0].gz_marks.gz_bond == 0, "bond spends once to draw two")
	var pairs := DEFAULT.duplicate(true)
	pairs[0] = DEFAULT[1]
	pairs[1] = DEFAULT[0]
	sim = _fixed(pairs, [[], [], [], [], [], []], [])
	if not _take(sim, "gz_reveal", "gz_both") or not _take(sim, "play", "end") or not _take(sim, "discard", "pcgz_fish_keep"):
		return
	_ok(sim.view_for(0).players[0].hand_limit == 5 and sim.view_for(0).players[0].gz_marks.gz_fish == 0, "fish increases this turn limit by two")
	if not _take(sim, "discard", "discard"):
		return
	_ok(sim.waiting_seat() == 1 and sim.view_for(0).players[0].hand_limit == 3, "fish hand limit is not a permanent stat")


func _seeded() -> void:
	for sample in [[96, "gz_32046", "gz_32047"], [114, "gz_32006", "gz_32001"],
		[256, "gz_32031", "gz_32035"], [572, "gz_32017", "gz_32021"], [711, "gz_32030", "gz_32033"],
		[591, "gz_32049", "gz_32046"], [691, "gz_32023", "gz_32021"]]:
		var sim := Kernel.new()
		if not _ok(sim.start_country_practice(sample[0], sample[1], sample[2]), "seeded match start"):
			return
		var count := 0
		var counts := {}
		while not sim.finished() and count < 6500:
			var d := _d(sim)
			if not _ok(not d.is_empty(), "seeded practice remains command driven"):
				return
			var op := AI.pick(sim.view_for(int(d.actor)))
			if not _send(sim, d, op):
				return
			count += 1
			counts[d.kind] = int(counts.get(d.kind, 0)) + 1
		if not _ok(sim.finished(), "seed %d, %d commands, turn %d / counts %s" % [sample[0], count, sim._turn, counts]):
			return
		var record := sim.replay_record()
		var verdict := Replay.validate_replay(record, false)
		_ok(verdict.ok and verdict.hash == sim.fingerprint() and verdict.winner == sim.view_for(0).winner, "valid deterministic record")
		var changed := record.duplicate(true)
		changed.setup.gz_deputy = changed.hero
		_ok(not Replay.validate_replay(changed, false).ok, "different/invalid deputy in record rejected")
		print("PC_STANDARD_SEED ", sample[0], " commands=", count, " winner=", sim.view_for(0).winner, " turn=", sim._turn, " hash=", record.hash)
