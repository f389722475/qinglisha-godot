extends SceneTree
## Same public inputs as a real client. Use a few unmodified seed/deck
## trajectories plus explicit commands for the two distinct 神速 windows.

const Kernel := preload("res://rules/match_kernel.gd")
const C := preload("res://content/country_catalog.gd")
const AI := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const SWIFT := ["gz_32002", "gz_32007"]
const PRIVATE := ["gz_32005", "gz_32006"]

var _checks := 0
var _errors := 0
var _seen := {}
var _edges := {}


func _initialize() -> void:
	_run.call_deferred()


func _ok(condition: bool, note: String) -> bool:
	_checks += 1
	if not condition:
		_errors += 1
		push_error(note)
	return condition


func _run() -> void:
	var base := C.Practice.available(C.FIERCE)
	var expanded := C.Practice.available(C.WEI)
	_ok(base.size() == 14 and expanded.size() == 22 and C.seat_count(C.WEI) == 6,
		"the new pool does not change either old standard pool")
	for duo: Array in C.Practice.Wei.BONDS:
		_ok(C.Practice.bond(duo[0], duo[1], C.WEI) and C.Practice.bond(duo[1], duo[0], C.WEI)
			and not C.Practice.bond(duo[0], duo[1], C.FIERCE), "four pairs in the expanded version only")
	_ok(not C.Practice.valid_pair("gz_32007", "gz_32023", C.WEI)
		and not C.Practice.valid_pair("gz_32007", "gz_32007", C.WEI), "same faction and unique IDs")
	_ok(not Kernel.new().start_country_practice(1, SWIFT[0], SWIFT[1], {}, C.FIERCE), "v2 rejects new heroes")
	_shensu()
	for fixture: Array in [[SWIFT, 1], [["gz_32003","gz_32004"], 7], [PRIVATE, 5],
			[["gz_32010","gz_32011"], 8], [["gz_32014","gz_32001"], 2],
			[["gz_32005","gz_32011"], 1]]:
		_seeded(fixture[0], int(fixture[1]))
	_ok(_seen.size() == C.Practice.Wei.SPELLS.size(), "authored seed traces executed all nine skills")
	for edge in ["luoyi_hit", "jushou_flip", "skip_turn", "ganglie_reply", "tiandu_gain", "xiaoguo_reply", "qiangxi_self"]:
		_ok(_edges.has(edge), "positive coverage for " + edge)
	print("PC_WEI_RULES %s checks=%d errors=%d skills=%s edges=%s" %
		["PASS" if _errors == 0 else "FAIL", _checks, _errors, JSON.stringify(_seen), JSON.stringify(_edges)])
	quit(0 if _errors == 0 else 1)


func _command(k: Kernel, op: Dictionary) -> bool:
	var seat := k.waiting_seat()
	var v := k.view_for(seat)
	if not _ok(not op.is_empty() and k.submit(seat, int(v.decision.request_id), int(v.revision), op.id).ok,
			"legal current command at revision %d (%s)" % [v.revision, v.decision.kind]):
		return false
	return _ok(k.audit_zones().is_empty(), "physical material conserved after " + String(v.decision.kind))


func _pick(k: Kernel, action: String, target := -2) -> Dictionary:
	var v := k.view_for(k.waiting_seat())
	for op: Dictionary in v.decision.options:
		if op.action == action and (target == -2 or int(op.target) == target):
			return op
	return {}


func _shensu() -> void:
	var k := Kernel.new()
	if not _ok(k.start_country_practice(5, SWIFT[0], SWIFT[1], {}, C.WEI), "same original shuffled deck"):
		return
	if not _command(k, _pick(k, "pass")):
		return
	for phase in ["judge", "play"]:
		var v := k.view_for(0)
		if not _ok(v.decision.kind == "wei_shensu" and v.decision.skip_phase == phase
				and not k._sha_in_range(0, 3, "") and not _pick(k, "wei_target", 3).is_empty(),
				"神速 offers a real distance-independent target before " + phase):
			return
		if not _command(k, _pick(k, "wei_target", 3)):
			return
		for i in 64:
			var seat := k.waiting_seat()
			if seat < 0:
				break
			var current := k.view_for(seat)
			if (seat == 0 and current.decision.kind == "wei_shensu") or current.turn != 1:
				break
			if not _command(k, AI.pick(current)):
				return
	var events: Array = k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.actor == 0 and int(e.turn) == 1 if e.has("actor") else false)
	var skips: Array = events.filter(func(e: Dictionary) -> bool: return e.kind == "phase_skipped" and e.card == "shensu")
	var casts: Array = events.filter(func(e: Dictionary) -> bool: return e.kind == "use" and e.get("skill_form") == "shensu")
	_ok(skips.map(func(e: Dictionary) -> String: return e.phase) == ["judge", "draw", "play"], "two skills skip only the specified phases")
	_ok(casts.size() == 2 and casts.all(func(e: Dictionary) -> bool:
		return e.card == "sha" and e.virtual and e.materials.is_empty() and not e.has("nature")), "two virtual normal Sha, no invented suit or material")
	_ok(int(k.view_for(0).players[0].gz_revealed) & 2 != 0, "invoking reveals only the corresponding general slot")


func _seeded(pair: Array, seed: int) -> void:
	var k := Kernel.new()
	if not _ok(k.start_country_practice(seed, pair[0], pair[1], {}, C.WEI), "expanded roster starts"):
		return
	var ids := {}
	for p: Dictionary in k._players:
		if not _ok(C.Practice.valid_pair(p.gz_pair[0], p.gz_pair[1], C.WEI), "all six seats dealt an eligible pair"):
			return
		for id: String in p.gz_pair:
			ids[id] = true
	_ok(ids.size() == 12, "no repeated general across seats")
	var tail := 0
	for i in 400:
		var seat := k.waiting_seat()
		var v := k.view_for(maxi(seat, 0))
		for event: Dictionary in v.events:
			if int(event.seq) <= tail:
				continue
			tail = int(event.seq)
			_inspect_event(event)
		if seat < 0:
			break
		var d: Dictionary = v.decision
		if d.kind == "wei_yiji_give":
			var other := k.view_for((seat + 1) % 6)
			_ok(not d.materials.is_empty() and other.decision.is_empty()
				and not d.materials.any(func(c: Dictionary) -> bool: return c.id in other.public_ordering_ids),
				"private Yiji faces and pending option cannot leak to a different viewer")
		if d.kind == "wei_ganglie_reply":
			_edges.ganglie_reply = true
			_ok(not d.options.any(func(op: Dictionary) -> bool: return op.action == "wei_discard_two")
				or int(v.players[seat].hand_count) >= 2, "discard route only if there are two hand cards")
		if d.kind == "wei_xiaoguo_reply":
			_edges.xiaoguo_reply = true
		if d.kind == "wei_tiandu":
			_ok(not d.shown.is_empty() and k._ordering.has(int(d.shown.id)), "TianDu obtains the final judgment material")
		if not _command(k, AI.pick(v)):
			return
	if not _ok(k.finished(), "full natural match settled for %s seed %d" % [pair[0], seed]):
		return
	var record := k.replay_record()
	var check := Replay.validate_replay(record, false)
	_ok(check.ok and check.hash == k.fingerprint() and record.ruleset == C.WEI, "exact v3 terminal replay")
	print("WEI_MATCH seed=%d pair=%s commands=%d winner=%s hash=%s" %
		[seed, str(pair), record.commands.size(), k._winner, record.hash])


func _inspect_event(e: Dictionary) -> void:
	if e.kind == "skill" and C.Practice.Wei.SPELLS.has(e.skill):
		_ok(e.native_spell_id == C.Practice.Wei.SPELLS[e.skill].id, "event preserves original PC skill ID")
		_seen[e.skill] = 1 + int(_seen.get(e.skill, 0))
	if e.kind == "damage" and e.has("luoyi_bonus"):
		_ok(e.card in ["sha","juedou"] and not e.has("chain_from") and e.luoyi_bonus == 1, "bonus applies to declared card, not another source or inherited hit")
		_edges.luoyi_hit = true
	elif e.kind == "turn_over" and e.face_down and e.reason == "jushou":
		_edges.jushou_flip = true
	elif e.kind == "turn_skipped":
		_edges.skip_turn = true
	elif e.kind == "gain" and e.get("skill") == "tiandu":
		_edges.tiandu_gain = true
	elif e.kind == "damage" and e.card == "qiangxi" and e.actor == e.target:
		_edges.qiangxi_self = true
	elif (e.kind == "skill_taken" and e.get("skill") == "tuxi") or e.kind == "skill_given":
		_ok(not e.has("shown") and not e.has("materials"), "public transfer records only the recipient and count")
