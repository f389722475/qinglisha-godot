extends SceneTree
## Standard 8/5-seat PC mode. All plays/AI/replays use the actual rules kernel.

const Army := preload("res://content/pc_military_identity.gd")
const K := preload("res://rules/match_kernel.gd")
const C := preload("res://content/identity_catalog.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Ai := preload("res://rules/identity_ai.gd")
const HEROES := ["caocao", "guanyu", "zhangfei", "zhaoyun", "ganning", "huangyueying", "simayi", "daqiao"]
const SEED_COUNT := 16
var _errors := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_printed_stock()
	for mode: String in Army.MODES:
		_opening(mode)
		_rewards(mode)
		_terminals(mode)
		_sweep(mode)
	print("PC_MILITARY_IDENTITY %s checks=%d" % ["PASS" if _errors == 0 else "FAIL", _checks])
	quit(int(_errors != 0))


func _printed_stock() -> void:
	_ok(Army.Prints.ROWS.size() == 160 and JSON.stringify(Army.Prints.ROWS).sha256_text() == Army.Prints.SHA256,
		"pinned physical stock")
	var table := {}
	for row: Array in Army.Prints.ROWS:
		_ok(C.SUITS.has(row[0]) and int(row[1]) in range(1, 14) and C.CARDS.has(row[2]), "valid print")
		var key: String = row[3] if row.size() == 4 else row[2]
		table[key] = int(table.get(key, 0)) + 1
	_ok(table.get("sha") == 30 and table.get("fire") == 5 and table.get("thunder") == 9
		and table.get("wuxie") == 7 and not table.has("muniu"), "base deck counts")
	var legacy := C.identity_deck(C.PC_CARD_RULES)
	_ok(legacy.size() == 161, "legacy stock retained")
	var native_delta := Army.Prints.ROWS.duplicate()
	var legacy_only: Array = []
	for row: Array in legacy:
		var index := native_delta.find(row)
		if index >= 0:
			native_delta.remove_at(index)
		else:
			legacy_only.append(row)
	_ok(native_delta.is_empty() and legacy_only.size() == 1 and legacy_only[0][2] == "muniu",
		"legacy multiset has one extra Wooden Ox; native ordinals are independent")
	_ok(Army.Prints.ROWS[0] == ["diamond", 1, "juedou"] and Army.Prints.ROWS[39] == ["heart", 1, "taoyuan"]
		and Army.Prints.ROWS[106] == ["club", 2, "renwang"] and Army.Prints.ROWS[107] == ["spade", 2, "hanbing"],
		"four native Color enum anchors")


func _opening(mode: String) -> void:
	var n := Army.seat_count(mode)
	var s := K.new()
	_ok(not s.start_military_identity(19, HEROES[0], "guozhan"), "reject unrecognised mode")
	_ok(not s.start_military_identity(19, HEROES[0], mode, {"roles": C.ROLES}), "reject incompatible roles")
	_ok(not s.start_military_identity(19, HEROES[0], mode, {"first": 0}), "no fixture first mover override")
	if not _ok(s.start_military_identity(19, HEROES[0], mode), "start after rejected attempts"):
		return
	var record := s.replay_record()
	var v := s.view_for(0)
	var lord: int = v.lord
	_ok(not s.start_military_identity(19, HEROES[0], Army.EIGHT if mode == Army.FIVE else Army.FIVE)
		and s.fingerprint() == record.hash, "running session cannot be retagged")
	var roles := {}
	var heroes := {}
	var cards := {}
	for i in n:
		var own := s.view_for(i)
		var p: Dictionary = own.players[i]
		roles[p.role] = int(roles.get(p.role, 0)) + 1
		heroes[p.hero] = true
		_ok(p.role == K.identity_for_seed(19, i, mode) and p.max_hp == int(C.HEROES[p.hero].hp) + int(i == lord)
			and p.hp == p.max_hp, "seed preview and lord bonus")
		_ok(own.hand.size() == (6 if i == lord else 4) and own.decision.is_empty() == (i != lord), "private hand and first choice")
		for c: Dictionary in own.hand:
			_ok(c.native_card_id == c.id + 1 and not cards.has(c.id), "deck keeps native physical ID")
			cards[c.id] = i
		for stranger: Dictionary in own.players:
			if stranger.id != i and stranger.id != lord:
				_ok(stranger.role.is_empty() and not stranger.has("hand"), "live views do not send other roles or cards")
	_ok(heroes.size() == n and roles == {"zhu": 1, "zhong": 2 if n == 8 else 1, "fan": 4 if n == 8 else 2, "nei": 1},
		"no duplicate heroes and correct identity distribution")
	var draws: Array = _events(s, "draw")
	_ok(draws.size() == n + 1 and draws.back().actor == lord and draws.back().amount == 2
		and v.active == lord and v.deck_count == 160 - n * 4 - 2 and v.round == 1, "lord opens; four plus draw two")
	for i in n:
		_ok(draws[i].actor == (lord + i) % n and draws[i].amount == 4, "deal circles from lord")
	var d: Dictionary = s.view_for(lord).decision
	_ok(s.submit((lord + 1) % n, d.request_id, d.revision, "end").reason == "wrong_actor"
		and s.submit(lord, d.request_id - 1, d.revision, "end").reason == "stale_request"
		and s.fingerprint() == record.hash, "private action guards")
	_ok(Replay.validate_replay(record, false).ok and record.setup.is_empty(), "stock replay pins this mode")
	var corrupt := record.duplicate(true)
	corrupt.mode = Army.EIGHT if mode == Army.FIVE else Army.FIVE
	_ok(not Replay.validate_replay(corrupt, false).ok, "mode cannot borrow the other ruleset")
	corrupt = record.duplicate(true)
	corrupt.deck_sha256 = "0".repeat(64)
	_ok(not Replay.validate_replay(corrupt, false).ok, "bad native stock pin")
	var observed: Array = []
	for _i in n:
		if not _ok(_end_turn(s), "one full rotation"):
			return
		observed.append(s.view_for(0).active)
	for i in n:
		_ok(observed[i] == (lord + i + 1) % n, "turns pass every actual seat in order")
	_ok(s.view_for(0).round == 2 and s.audit_zones().is_empty(), "round increments at lord, cards conserved")


func _fixture(mode: String) -> K:
	var roles := ["zhu", "zhong", "fan", "nei", "fan"]
	if mode == Army.EIGHT:
		roles = ["zhu", "zhong", "fan", "fan", "fan", "zhong", "nei", "fan"]
	var deck := [["spade", 2, "bagua"], ["club", 7, "sha"]]
	for i in range(2, 76):
		deck.append(["spade", (i % 12) + 1, "shunshou"])
	var hp := []
	hp.resize(roles.size())
	hp.fill(1)
	var s := K.new()
	if not _ok(s.start_military_identity(53, HEROES[0], mode,
			{"roles": roles, "heroes": HEROES.slice(0, roles.size()), "hp": hp, "deck": deck}), "authored kernel fixture"):
		return null
	return s


func _rewards(mode: String) -> void:
	var s := _fixture(mode)
	if s == null:
		return
	var last := Army.seat_count(mode) - 1
	_ok(s._distance(0, last) == 1 and s._distance(0, 2) == 2 and not _has_play(s, 1, 2), "range wraps, not linear")
	if not _act(s, "use", 1, last) or not _decline(s):
		return
	_ok(_events(s, "reward").size() == 1 and _events(s, "reward")[0].amount == 3
		and s.view_for(0).players[last].role == "fan" and not s.view_for(0).players[last].alive
		and s._distance(0, last - 1) == 1, "last seat takes Sha, dies, closes the ring and pays three cards")
	_ok(s.audit_zones().is_empty() and Replay.validate_replay(s.replay_record()).ok
		and not Replay.validate_replay(s.replay_record(), false).ok, "fixture only replay and physical integrity")
	s = _fixture(mode)
	if s == null or not _act(s, "use", 0, 0) or not _act(s, "use", 1, 1) or not _decline(s):
		return
	var own: Dictionary = s.view_for(0).players[0]
	_ok(own.hand_count == 0 and own.armor.is_empty() and _events(s, "penalty").size() == 1
		and _events(s, "reward").is_empty(), "lord killing a loyalist discards own hand and equipment")
	_ok(s.audit_zones().is_empty() and Replay.validate_replay(s.replay_record()).ok, "penalty replays")


func _terminals(mode: String) -> void:
	var n := Army.seat_count(mode)
	var s := _fixture(mode)
	if s == null:
		return
	s._kill(2, 0)
	_ok(s.view_for(0).winner == "fan" and s.view_for(0).players[2].role == "fan", "fallen lord with rebels => fan")
	s = _fixture(mode)
	if s == null:
		return
	var spy := 6 if n == 8 else 3
	for i in range(1, n):
		if i != spy:
			s._kill(spy, i)
	_ok(not s.finished(), "living spy prevents lord victory")
	s._kill(spy, 0)
	_ok(s.view_for(0).winner == "nei" and s.view_for(0).decision.is_empty(), "last living spy => nei")
	s = _fixture(mode)
	if s == null:
		return
	for i in range(1, n):
		if s.view_for(i).players[i].role in ["fan", "nei"]:
			s._kill(0, i)
	_ok(s.view_for(0).winner == "lord" and s.view_for(0).players[1].role == "zhong",
		"lord and loyalists win after enemy elimination")


func _sweep(mode: String) -> void:
	var outcomes := {}
	for seed_index in range(1, SEED_COUNT + 1):
		var s := K.new()
		if not _ok(s.start_military_identity(seed_index * 391, HEROES[seed_index % HEROES.size()], mode), "ordinary stock boot"):
			return
		for _i in K.REPLAY_LIMIT:
			if s.finished():
				break
			var actor := s.waiting_seat()
			var v := s.view_for(actor)
			var d: Dictionary = v.decision
			var option := Ai.pick(v)
			if not _ok(not option.is_empty() and s.submit(actor, d.request_id, d.revision, option.id).ok
					and s.audit_zones().is_empty(), "%s seed %d resolves each decision" % [mode, seed_index]):
				return
		var r := s.replay_record()
		if not _ok(s.finished() and Replay.validate_replay(r, false).ok, "natural terminal and replay"):
			return
		var winner: String = s.view_for(0).winner
		outcomes[winner] = int(outcomes.get(winner, 0)) + 1
	_ok(outcomes.has("lord") and outcomes.has("fan"), "different winning sides without fixture")
	print("PC_MILITARY_IDENTITY_AI %s games=%d outcomes=%s" % [mode, SEED_COUNT, JSON.stringify(outcomes)])


func _events(s: K, kind: String) -> Array:
	return s.view_for(0).events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _has_play(s: K, card: int, target: int) -> bool:
	return s.view_for(s.waiting_seat()).decision.options.any(func(o: Dictionary) -> bool:
		return o.action == "use" and o.card == card and o.target == target)


func _act(s: K, action: String, card := -1, target := -1) -> bool:
	var actor := s.waiting_seat()
	if actor < 0:
		return _ok(false, "no actor for " + action)
	var d: Dictionary = s.view_for(actor).decision
	for o: Dictionary in d.options:
		if o.action == action and (card < 0 or o.card == card) and (target < 0 or o.target == target):
			return _ok(s.submit(actor, d.request_id, d.revision, o.id).ok, o.id)
	return _ok(false, "missing %s card %d target %d on seat %d (%s)" % [action, card, target, actor, d.kind])


func _end_turn(s: K) -> bool:
	if not _act(s, "end"):
		return false
	while not s.finished() and s.view_for(s.waiting_seat()).decision.get("kind") == "discard":
		if not _act(s, "discard"):
			return false
	return true


func _decline(s: K) -> bool:
	for _i in 20:
		if s.finished() or s.view_for(s.waiting_seat()).decision.get("kind") == "play":
			return true
		if not _act(s, "pass"):
			return false
	return _ok(false, "unresolved attack after passes")


func _ok(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_errors += 1
		push_error("PC_MILITARY_IDENTITY: " + message)
	return condition
