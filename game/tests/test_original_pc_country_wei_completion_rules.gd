extends SceneTree
## Exact branches driven through public commands, plus complete seeded rounds.
## No direct writes into hands, phases, or the frame stack.

const Kernel := preload("res://rules/match_kernel.gd")
const C := preload("res://content/country_catalog.gd")
const AI := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Ext := preload("res://rules/pc_country_wei_completion_rules.gd")
const ZHANG := ["gz_32008", "gz_32003"]
const XUN := ["gz_32012", "gz_32001"]
const CAO := ["gz_32013", "gz_32006"]
const RULE := C.WEI_COMPLETE
const SHAN := ["heart", 2, "shan"]
const SHA := ["spade", 8, "sha"]
const LEBU := ["heart", 6, "lebu"]
const LION := ["club", 1, "baiyin"]
const LIGHTNING := ["spade", 1, "shandian"]
const BOX := ["club", 1, "zhuge"]

var _checks := 0
var _errors := 0
var _completed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var old := C.Practice.available(C.WEI)
	var roster := C.Practice.available(RULE)
	var wei: Array = roster.filter(func(key: String) -> bool: return C.Practice.hero_for(key).camp == "wei")
	_ok(old.size() == 22 and roster.size() == 25 and wei == range(32000, 32015).map(
		func(id: int) -> String: return "gz_%d" % id), "independent rule expands exactly the standard Wei roster")
	for pick: Array in [ZHANG, XUN, CAO]:
		_ok(not Kernel.new().start_country_practice(1, pick[0], pick[1], {}, C.WEI)
			and C.Practice.valid_pair(pick[0], pick[1], RULE), "v3 never deals a v4-only general")
	_ok(C.Practice.bond(CAO[0], CAO[1], RULE) and C.Practice.bond(CAO[1], CAO[0], RULE)
		and not C.Practice.bond(CAO[0], CAO[1], C.WEI), "native Cao Pi and Zhen Ji bond is versioned")
	_qiaobian("duplicate")
	_qiaobian("equipment")
	_qiaobian("delay")
	_compare(false)
	_compare(true)
	_cao(true)
	_cao(false)
	for test: Array in [[ZHANG, 7], [XUN, 5], [CAO, 11]]:
		_seeded(test[0], int(test[1]))
	_ok(_completed == 3, "three unmodified matches and replay validations")
	print("PC_WEI_COMPLETE_RULES %s checks=%d errors=%d games=%d" %
		["PASS" if _errors == 0 else "FAIL", _checks, _errors, _completed])
	quit(0 if _errors == 0 else 1)


func _ok(pass_check: bool, note: String) -> bool:
	_checks += 1
	if not pass_check:
		_errors += 1
		push_error(note)
	return pass_check


func _decision(k: Kernel) -> Dictionary:
	return {} if k.waiting_seat() < 0 else k.view_for(k.waiting_seat()).decision


func _op(k: Kernel, act: String, target := -2, card := -2, effect := "") -> Dictionary:
	for op: Dictionary in _decision(k).get("options", []):
		if op.action == act and (target == -2 or int(op.target) == target) and (card == -2 or int(op.card) == card) \
				and (effect.is_empty() or effect == op.effective):
			return op
	return {}


func _send(k: Kernel, op: Dictionary) -> bool:
	var d := _decision(k)
	if not _ok(not op.is_empty() and not d.is_empty(), "command offered at %d/%s" % [k._revision, d.get("kind")]):
		return false
	var accepted := k.submit(int(d.actor), int(d.request_id), int(d.revision), op.id)
	return _ok(accepted.ok and k.audit_zones().is_empty(),
		"legal %s and conserved zones at %d after %s" % [op.action, k._revision, d.kind])


func _do(k: Kernel, act: String, target := -2, card := -2, effect := "") -> bool:
	return _send(k, _op(k, act, target, card, effect))


func _event(k: Kernel, kind: String, fields: Dictionary) -> Dictionary:
	for i in range(k._events.size() - 1, -1, -1):
		var e: Dictionary = k._events[i]
		if e.kind == kind and fields.keys().all(func(key: Variant) -> bool: return e.get(key) == fields[key]):
			return e
	return {}


func _until(k: Kernel, actor: int, kind: String) -> bool:
	for _i in 120:
		var d := _decision(k)
		if d.is_empty():
			break
		if int(d.actor) == actor and d.kind == kind:
			return true
		var choice := _op(k, "pass")
		if choice.is_empty():
			choice = _op(k, "end")
		if choice.is_empty():
			choice = d.options[0]
		if not _send(k, choice):
			return false
	return _ok(false, "reach seat %d request %s" % [actor, kind])


func _fixture(pair: Array, first: int, hands: Dictionary, hp: Array) -> Kernel:
	var deck: Array = []
	for offset: int in 6:
		deck.append_array(hands.get((first + offset) % 6, [SHAN, SHAN, SHAN, SHAN]))
	for _i in 22:
		deck.append(SHAN)
	var pairs := [pair, ["gz_32017", "gz_32023"], ["gz_32035", "gz_32033"],
		["gz_32046", "gz_32049"], ["gz_32002", "gz_32009"], ["gz_32010", "gz_32011"]]
	var result := Kernel.new()
	if not _ok(result.start_country_practice(17, pair[0], pair[1], {"first": first,
			"deck": deck, "gz_roster": pairs, "hp": hp}, RULE), "deterministic original-zone fixture starts"):
		return null
	return result


func _qiaobian(path: String) -> void:
	var k := _fixture(ZHANG, 1, {1: [LEBU, LION, SHAN, SHAN],
		2: [["diamond", 2, "shan"], SHAN, SHAN, SHAN], 4: [BOX, SHAN, SHAN, SHAN], 5: [LEBU, BOX, LION, SHAN]},
		[4, 2, 3, 4, 4, 4])
	if k == null or not _until(k, 1, "play") or not _do(k, "use", 1, 1, "baiyin"):
		return
	if path != "delay" and not _do(k, "use", 0, 0, "lebu"):
		return
	if path == "delay" and (not _until(k, 2, "play") or not _do(k, "use", 0, 4, "lebu")):
		return
	if not _until(k, 4, "play") or not _do(k, "use", 4, 12, "zhuge"):
		return
	if not _until(k, 5, "play") or not _do(k, "use", 4, 16, "lebu"):
		return
	if not _do(k, "use", 5, 17, "zhuge") or not _do(k, "use", 5, 18, "baiyin") or not _until(k, 0, "wei_qiao_pay"):
		return
	var blocked := Ext._moves(k, 4, 5)
	_ok(not blocked.is_empty() and blocked.all(func(op: Dictionary) -> bool: return op.zone != "weapon")
		and k._players[4].weapon == 12 and k._players[5].weapon == 17, "both occupied weapon slots forbid replacement")
	var p: Dictionary = k._players[0]
	var saved := int(p.judgment[0].id)
	var starting := int(p.hand.size())
	if not _ok(_decision(k).skip_phase == "judge" and saved == (4 if path == "delay" else 0)
			and p.gz_revealed == 0, "judge offer does not reveal before commitment"):
		return
	if not _do(k, "discard") or not _ok(_decision(k).skip_phase == "draw" and int(p.judgment[0].id) == saved,
		"skipping judgment leaves the same delayed card in place"):
		return
	if not _do(k, "discard") or not _ok(_decision(k).kind == "wei_qiao_hands", "skip draw rather than also offering Tuxi"):
		return
	if not _do(k, "wei_target", 1) or not _do(k, "wei_target", 1) or not _do(k, "wei_target", 1) or not _do(k, "wei_target", 2):
		return
	if not _ok(_decision(k).selected_targets == [1, 2]
			and _decision(k).options.filter(func(op: Dictionary) -> bool: return op.action == "wei_target").size() == 2,
			"selection is reversible but capped at two distinct anonymous hands"):
		return
	if not _do(k, "wei_qiao_commit") or not _ok(int(p.hand.size()) == starting
			and not _event(k, "skill_taken", {"target": 1, "skill": "qiaobian"}).has("shown"),
			"two costs plus two anonymous gains; no ordinary draw"):
		return
	if not _do(k, "discard"):
		return
	var a := 1 if path == "equipment" else (0 if path == "delay" else 4)
	var b := 3 if path == "delay" else 0
	if not _do(k, "wei_target", a) or not _do(k, "wei_target", b):
		return
	var offer := _decision(k)
	if not _ok(offer.kind == "wei_qiao_board" and offer.field_seats == [a, b], "both public field sides provided"):
		return
	if path == "equipment":
		# Seat 1 loses its armor. No equipment-use event from seat 0.
		if not _do(k, "wei_move_field", b, 1, "baiyin"):
			return
		var m := _event(k, "wei_field_moved", {"target": 0, "zone": "armor"})
		var heal := _event(k, "heal", {"target": 1, "card": "baiyin"})
		_ok(not m.is_empty() and not heal.is_empty() and int(m.seq) < int(heal.seq)
			and p.armor == 1 and k._players[1].armor < 0 and k._players[1].hp == 3
			and _event(k, "equip", {"actor": 0}).is_empty(), "move armor atomically, then heal the losing seat")
	elif path == "delay":
		if not _do(k, "wei_move_field", b, 4, "lebu"):
			return
		var entry: Dictionary = k._players[3].judgment[0]
		_ok(p.judgment.is_empty() and entry.id == 4 and entry.effect == "lebu" and entry.source == 2
			and k._cards[4].type == "shan" and _event(k, "wei_field_moved", {"target": 3}).shown.type == "lebu",
			"move the existing Guose judgment with its effective type and printed physical card preserved")
	else:
		_ok(offer.options.all(func(op: Dictionary) -> bool: return op.action != "wei_move_field" or op.zone != "judgment"),
			"same effective Lebu blocks both directions")
		if not _do(k, "pass"):
			return
	# Discard phase can be skipped even if the two previous costs made it cheap.
	if not _ok(_decision(k).skip_phase == "discard", "discard-phase offer is separate") or not _do(k, "discard"):
		return
	for phase in ["judge", "draw", "play", "discard"]:
		_ok(not _event(k, "phase_skipped", {"actor": 0, "phase": phase, "card": "qiaobian"}).is_empty(), "recorded skip of " + phase)


func _compare(tie: bool) -> void:
	var k := _fixture(XUN, 0, {0: [["club", 13, "sha"] if not tie else SHA, SHAN, SHAN, SHAN],
		3: [SHA, SHAN, SHAN, SHAN]}, [3, 4, 4, 4, 4, 4])
	if k == null or not _until(k, 0, "play") or not _do(k, "wei_start_quhu") or not _do(k, "wei_target", 3):
		return
	_ok(not k.view_for(4).has("pindian") and k.view_for(0).pindian.target == 3
		and k.view_for(0).players[0].gz_revealed == 0, "only the initiator sees the uncommitted offer")
	var hs := int(k.view_for(4).players[0].hand_count)
	if not _do(k, "wei_pindian_lock", -2, 0):
		return
	var d := _decision(k)
	var stranger := k.view_for(4)
	var before := k.fingerprint()
	_ok(d.actor == 3 and d.kind == "wei_pindian_second" and d.options.all(func(op: Dictionary) -> bool:
			return int(op.card) in [12, 13, 14, 15]) and stranger.decision.is_empty()
		and stranger.pindian.locked and stranger.pindian.size() == 4 and stranger.players[0].hand_count == hs
		and _event(k, "wei_pindian", {}).is_empty() and not k._discard.has(0), "neither choice/face nor count change escapes until both lock")
	_ok(not k.submit(4, int(d.request_id), int(d.revision), d.options[0].id).ok
		and not k.submit(3, int(d.request_id), int(d.revision) - 1, d.options[0].id).ok
		and not k.submit(3, int(d.request_id), int(d.revision), "wei_pindian_lock:0:-1:quhu:quhu").ok
		and k.fingerprint() == before, "wrong seat, stale request and forged material do not mutate the pending comparison")
	if not _do(k, "wei_pindian_lock", -2, 12):
		return
	var result := _event(k, "wei_pindian", {})
	if not _ok(not result.is_empty() and result.cards.map(func(c: Dictionary) -> int: return int(c.id)) == [0, 12]
			and int(result.winner) == (-1 if tie else 0) and k._discard.has(0) and k._discard.has(12),
			"atomic reveal, rank comparison and physical-card cost"):
		return
	if tie:
		if not _ok(_decision(k).kind == "pcgz_damage_order", "the damage opens a real choice of two skills") or not _do(k, "pcgz_first_jieming"):
			return
		if not _ok(not _event(k, "damage", {"actor": 3, "target": 0, "card": "quhu"}).is_empty()
				and _decision(k).kind == "wei_jieming" and int(_decision(k).draw_counts[3]) == 1,
				"tie hits the initiator, opening a real Jieming window"):
			return
		if not _do(k, "wei_target", 3):
			return
		_ok(k._players[3].hand.size() == 4 and not _event(k, "skill", {"skill": "jieming", "native_spell_id": 93}).is_empty(),
			"Jieming uses the selected living player's max HP, not the damaged actor's")
	else:
		if not _ok(_decision(k).kind == "wei_quhu_hit" and _op(k, "wei_target", 0).is_empty()
				and _op(k, "wei_target", 3).is_empty() and _op(k, "pass").is_empty(), "winning offers peer range exclusively"):
			return
		if not _do(k, "wei_target", 2):
			return
		_ok(not _event(k, "damage", {"actor": 3, "target": 2, "card": "quhu"}).is_empty(), "damage is neither Sha nor sourced from Xun Yu")
	if not _until(k, 0, "play"):
		return
	_ok(_op(k, "wei_start_quhu").is_empty(), "once per native play phase")


func _cao(accept: bool) -> void:
	var k := _fixture(CAO, 1, {1: [BOX, LIGHTNING, SHA, SHAN], 0: [SHA, SHAN, SHAN, SHAN]},
		[3, 1, 4, 4, 4, 4])
	if k == null or not _until(k, 1, "play") or not _do(k, "use", 1, 0, "zhuge"):
		return
	if not _do(k, "use", 1, 1, "shandian") or not _do(k, "use", 0, 2, "sha") or not _until(k, 0, "wei_fangzhu"):
		return
	if not _ok(_decision(k).amount == 1 and _op(k, "wei_target", 0).is_empty(), "Fangzhu uses own lost HP and cannot select self"):
		return
	if accept:
		var h: int = k._players[2].hand.size()
		if not _do(k, "wei_target", 2):
			return
		var flip := _event(k, "turn_over", {"actor": 2, "reason": "fangzhu", "face_down": true})
		var draw := _event(k, "draw", {"actor": 2, "amount": 1})
		if not _ok(not flip.is_empty() and int(draw.seq) > int(flip.seq) and k._players[2].hand.size() == h + 1,
				"Fangzhu turns over first, then draws"):
			return
	else:
		if not _do(k, "pass"):
			return
	if not _until(k, 0, "play"):
		return
	if accept:
		_ok(not _event(k, "turn_skipped", {"actor": 2}).is_empty() and not k.view_for(0).players[2].wei_turned,
			"the next turn is skipped, with flip state publicly restored")
	if not _do(k, "use", 1, 20, "sha") or not _until(k, 0, "wei_xingshang"):
		return
	var dead: Dictionary = k._players[1]
	var hand: Array = dead.hand.duplicate()
	var feel := _decision(k)
	if not _ok(not dead.alive and dead.weapon == 0 and dead.judgment[0].id == 1
			and int(feel.amount) == hand.size() + 1 and k.view_for(3).decision.is_empty()
			and _event(k, "match_end", {}).is_empty(), "death reserves hand/equip for its only claimant before cleanup"):
		return
	if not _do(k, "invoke" if accept else "pass"):
		return
	if accept:
		var e := _event(k, "wei_estate_taken", {"actor": 0, "target": 1})
		_ok(not e.is_empty() and e.equipment.size() == 1 and int(e.equipment[0].id) == 0
			and int(e.hand_count) == hand.size() and not e.has("cards")
			and (hand + [0]).all(func(id: int) -> bool: return id in k._players[0].hand),
			"handover includes equipment and hand, only equipment identities are public")
	else:
		_ok((hand + [0]).all(func(id: int) -> bool: return id in k._discard)
			and _event(k, "wei_estate_taken", {}).is_empty() and k._players[0].gz_revealed == 0,
			"declined claim neither reveals Cao Pi nor prevents normal discard")
	_ok(dead.hand.is_empty() and dead.weapon < 0 and dead.judgment.is_empty() and 1 in k._discard,
		"the judgment card is discarded on both paths")


func _seeded(pair: Array, seed: int) -> void:
	var k := Kernel.new()
	if not _ok(k.start_country_practice(seed, pair[0], pair[1], {}, RULE), "shuffled stock deck"):
		return
	for _i in 650:
		if k.finished():
			break
		var v := k.view_for(k.waiting_seat())
		if not _send(k, AI.pick(v)):
			return
	var rec := k.replay_record()
	var check := Replay.validate_replay(rec, false)
	if _ok(k.finished() and check.ok and check.hash == k.fingerprint() and rec.ruleset == RULE,
			"the full match has a deterministic v4 replay"):
		_completed += 1
		print("WEI_COMPLETE_MATCH seed=%d pair=%s commands=%d hash=%s" % [seed, str(pair), rec.commands.size(), rec.hash])
