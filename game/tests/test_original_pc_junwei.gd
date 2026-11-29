extends SceneTree

const K := preload("res://rules/match_kernel.gd")
const C := preload("res://content/identity_catalog.gd")
const R := preload("res://rules/replay_codec.gd")
const AI := preload("res://rules/identity_ai.gd")
const J := C.Junwei
const FILL := ["club", 6, "lebu"]
const SHA := ["club", 7, "sha"]
const SHAN := ["heart", 2, "shan"]
const GUOHE := ["diamond", 4, "guohe"]
const SNATCH := ["spade", 3, "shunshou"]
const JIEDAO := ["club", 12, "jiedao"]
const R2 := J.RULESET
const BOOK_SEATS := ["gz_jun_liushan", "gz_jun_caopi", "zhaoyun",
	"gz_jun_sunce", "gz_jun_yuanshao", "xiahou_dun"]
const YAZI_SEATS := ["gz_jun_caopi", "gz_jun_liushan", "zhaoyun",
	"gz_jun_sunce", "gz_jun_yuanshao", "xiahou_dun"]
const OLD_HASH := "28c70e52b0d5ae842e94af8fe798a9f56b9acb610798361e9ee50f48232bb150"
const HEROES := ["gz_jun_sunquan", "gz_jun_liubei", "zhaoyun",
	"gz_jun_sunce", "gz_jun_yuanshao", "xiahou_dun"]
var assertions := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, why: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		printerr("FAILED: ", why)


func _fixture(heroes: Array, rows: Dictionary, hp: Array = [4, 4, 3, 4, 4, 3], first := 0, ruleset := J.RULESET_V1) -> K:
	var deck: Array = []
	for i in range(72):
		deck.append(rows.get(i, FILL))
	var sim := K.new()
	_check(sim.start_junwei(6307, heroes[0], {"heroes": heroes, "first": first, "deck": deck, "hp": hp}, ruleset),
		"six native rehearsal seats with the authored deck")
	return sim


func _decision(s: K) -> Dictionary:
	return s.view_for(s.waiting_seat()).get("decision", {})


func _option(s: K, action: String, effect := "", seat := -2, card := -2) -> Dictionary:
	for op: Dictionary in _decision(s).get("options", []):
		if (op.action == action and (effect.is_empty() or op.effective == effect)
				and (seat == -2 or op.target == seat) and (card == -2 or op.card == card)):
			return op
	return {}


func _apply(s: K, op: Dictionary) -> bool:
	var d := _decision(s)
	var ok := not op.is_empty() and bool(s.submit(int(d.actor), int(d.request_id), int(d.revision), op.id).ok)
	_check(ok and s.audit_zones().is_empty(), "valid choice and exact physical locations: " + str(op.get("id", "")))
	return ok


func _send(s: K, action: String, effect := "", seat := -2, card := -2) -> bool:
	var op := _option(s, action, effect, seat, card)
	if op.is_empty():
		_check(false, "missing %s/%s target=%d card=%d at %s" % [action, effect, seat, card, _decision(s).get("kind")])
		return false
	return _apply(s, op)


func _events(s: K, kind: String, effect := "") -> Array:
	return s.view_for(0).events.filter(func(ev: Dictionary) -> bool:
		return ev.kind == kind and (effect.is_empty() or ev.get("card", ev.get("skill")) == effect))


func _to_turn(s: K, seat: int) -> bool:
	var original := s._turn
	for _i in range(128):
		if s._turn > original and s._active == seat:
			return true
		var d := _decision(s)
		var action := "end" if d.get("kind") == "play" else ("discard" if d.get("kind") == "discard" else "pass")
		if not _send(s, action):
			return false
	_check(false, "turn never reached seat " + str(seat))
	return false


func _replay(s: K, fixture := true) -> void:
	var record: Dictionary = JSON.parse_string(JSON.stringify(s.replay_record()))
	var result := R.validate_replay(record, fixture)
	_check(result.ok and record.ruleset == s._variant and record.deck_sha256 == J.DECK_SHA,
		"six-seat generated equipment and terminal windows replay after JSON: " + str(result.get("reason", "")))


func _lord_call_and_pearl() -> void:
	var s := _fixture(HEROES, {1: ["club", 1, "zhuge"], 4: GUOHE, 6: SNATCH})
	_check(_decision(s).get("kind") == "gz_reveal" and _option(s, "gz_main").is_empty()
		and _option(s, "gz_vice").is_empty(), "lord cannot reveal only one of the two")
	if not _send(s, "gz_both") or not _send(s, "use", "zhuge") or not _send(s, J.CALL, J.PEARL, 0, 0):
		return
	var id := int(s._players[0].treasure)
	_check(s._players[0].gz_revealed == 3 and s._cards[id].native_card_id == 1170 and s._cards[id].jw_generated
		and _option(s, J.CALL).is_empty() and s._discard.has(0) and _events(s, "skill", J.PEARL).is_empty(),
		"hidden native pearl created outside pile; consumes exactly one card; cannot duplicate or refund this cost")
	if (not _to_turn(s, 1) or not _send(s, "gz_both") or not _send(s, "use", "guohe", 0)
			or not _send(s, "hidden") or not _to_turn(s, 0)):
		return
	_check(_events(s, "skill", J.PEARL).is_empty(), "an opponent's dismantle is not the pearl holder's discard")
	if not _send(s, "end") or not _send(s, "discard"):
		return
	_check(_events(s, "skill", J.PEARL).size() == 1 and _decision(s).get("kind") == "discard",
		"first actual self discard triggers one draw before the discard phase re-evaluates its limit")
	if not _send(s, "discard"):
		return
	_check(_events(s, "skill", J.PEARL).size() == 1 and s._active == 1, "second discard in the same turn does not draw")
	var snatcher_hand: int = s._players[1].hand.size()
	if not _send(s, "use", "shunshou", 0) or not _send(s, "remove_treasure"):
		return
	_check(s._removed.has(id) and not s._discard.has(id) and s._players[0].treasure == -1
		and s._players[1].hand.size() == snatcher_hand - 1 and _events(s, "snatch_taken").is_empty(),
		"equipment leaving slots is destroyed; Shunshou cannot put it in hand or recycle it")
	if not _to_turn(s, 0) or not _send(s, J.CALL, J.PEARL, 0, 1):
		return
	_check(s._players[0].weapon == -1 and s._discard.has(1) and s._players[0].treasure != id
		and s._cards[int(s._players[0].treasure)].native_card_id == 1170,
		"real equipped card can be the payment, then a fresh physical copy is summoned")
	_replay(s)


func _six_and_panlong() -> void:
	var main := HEROES.duplicate()
	main[0] = "gz_jun_caocao"
	var s := _fixture(main, {0: ["heart", 5, "chitu"], 1: SHA})
	if not _send(s, "gz_both"):
		return
	_check(s._distance(0, 3) == 3 and _option(s, "use", "sha", 3).is_empty(), "opposite seat out of base range")
	if not _send(s, J.CALL, J.SIX, 0, 2):
		return
	var id: int = s._players[0].offensive_mount
	_check(s._cards[id].native_card_id == 1168 and s._distance(0, 3) == 1 and s._distance(3, 0) == 3
		and not _option(s, "use", "sha", 3).is_empty(), "new six-dragon mount changes offensive distance by 3, not defense")
	if not _send(s, "use", "chitu"):
		return
	_check(s._removed.has(id) and s._players[0].offensive_mount == 0, "replacing gear destroys the summoned mount")
	_replay(s)

	main = HEROES.duplicate()
	main[0] = "gz_jun_sunce"
	main[3] = "gz_jun_caocao"
	s = _fixture(main, {0: SHA, 4: SHAN})
	if not _send(s, "gz_both") or not _send(s, J.CALL, J.PANLONG, 0, 1) or not _send(s, "use", "sha", 1):
		return
	if not _send(s, "respond", "shan"):
		return
	var hit := _events(s, "damage", J.PANLONG)
	_check(s._players[1].hp == 3 and hit.size() == 1 and hit[0].actor == 0 and _events(s, "damage", "sha").is_empty(),
		"actual Dodge answers the last Sha target; once it resolves, the first target takes independent damage")
	_replay(s)


func _dragon() -> void:
	var main := HEROES.duplicate()
	main[0] = "gz_jun_liubei"
	main[1] = "gz_jun_sunquan"
	var s := _fixture(main, {0: SHA, 4: JIEDAO, 5: JIEDAO, 6: JIEDAO, 24: SHA, 25: SHA})
	if (not _send(s, "gz_both") or not _send(s, J.CALL, J.DRAGON, 0, 3)
			or not _send(s, "use", "sha", 1)):
		return
	_check(_decision(s).get("kind") == "gz_feilong_hit", "first actual Sha damage triggers the new weapon")
	if not _send(s, "pass") or not _to_turn(s, 1) or not _send(s, "gz_both"):
		return
	var dragon: int = s._players[0].weapon
	for n in range(3):
		var opt: Dictionary = {}
		for candidate: Dictionary in _decision(s).get("options", []):
			if candidate.action == "use" and candidate.effective == "jiedao" and candidate.target == 0 and candidate.collateral_victim == 2:
				opt = candidate
				break
		if not _apply(s, opt):
			return
		if n == 2:
			_check(s._removed.has(dragon) and s._players[0].weapon < 0 and _events(s, "collateral_given").is_empty(),
				"Borrowed Sword cannot take the generated weapon when the holder can no longer provide a Sha")
			break
		if not _send(s, "use_sha", "sha"):
			return
		if n == 0:
			if not _send(s, "gz_fei_hand", J.DRAGON):
				return
		else:
			_check(_decision(s).get("kind") == "play" and s._players[2].hp == 1
				and _events(s, "skill_taken", J.DRAGON).size() == 1, "no second loot from two borrowed Sha within one turn")
	_replay(s)


func _banner_and_tyrant() -> void:
	var main := HEROES.duplicate()
	main[0] = "gz_jun_yuanshao"
	main[4] = "gz_jun_dongzhuo"
	main[1] = "gz_jun_sunquan"
	var s := _fixture(main, {4: GUOHE, 16: SHA, 17: ["heart", 2, "huogong"]})
	if not _send(s, "gz_both") or not _send(s, J.CALL, J.BANNER) or not _to_turn(s, 4) or not _send(s, "gz_both"):
		return
	if not _send(s, J.CALL, J.TYRANT, 4, 18):
		return
	# Across the right edge there are two seats; the tyrant's range is 2.
	if not _send(s, "use", "sha", 0) or not _send(s, "discard", J.BANNER, 0) or not _send(s, "discard", J.BANNER, 0):
		return
	var banner: int = s._players[0].armor
	_check(s._players[0].hp == 4 and _events(s, "damage_prevented", "sha").size() == 1,
		"banner spends two real cards instead of taking damage; no Tyrant trigger")
	if (not _send(s, "use", "huogong", 0) or not _send(s, "reveal") or not _send(s, "discard")
			or not _send(s, "pass") or not _send(s, "abolish_armor", J.TYRANT, 0)):
		return
	_check(s._removed.has(banner) and s._players[0].ae_abolished == ["armor"] and s._players[0].hp == 3,
		"actual other-seat damage allows Tyrant to choose and destroy the banner's slot contents")
	if not _to_turn(s, 0):
		return
	_check(not s._players[0].has("ae_abolished") and not _option(s, J.CALL, J.BANNER).is_empty(),
		"abolished slot restores at that character's own prepare; Junwei can summon again")
	_replay(s)


func _death_loss() -> void:
	var main := ["gz_jun_sunquan", "gz_jun_caocao", "xiahou_dun", "zhaoyun", "gz_jun_yuanshao", "gz_jun_sunce"]
	var s := _fixture(main, {4: ["diamond", 1, "juedou"]}, [4, 1, 1, 3, 4, 4], 2)
	if (not _send(s, "gz_both") or not _to_turn(s, 3) or not _send(s, "gz_both")
			or not _send(s, "use", "juedou", 1)):
		return
	var loss := _events(s, "hp_loss", J.CALL)
	_check(not s._players[1].alive and not s._players[2].alive and s._players[1].gz_revealed == 3
		and loss.size() == 1 and loss[0].target == 2 and _events(s, "death").size() == 2,
		"defeated lord reveals both; matching camp loses HP (not damage), fully resolving a second death")
	_replay(s)


func _shuffle(ruleset: String, hero: String) -> void:
	var s := K.new()
	_check(s.start_junwei(6703, hero, {}, ruleset), "native six-seat normal mode accepted without a fixture")
	_check(s._players.size() == J.SEATS and s._cards.size() == 160
		and s._cards.all(func(c: Dictionary) -> bool: return not c.has("jw_generated")), "ordinary group-12 start contains no exclusive equipment")
	var calls := 0
	var actions := 0
	while not s.finished() and actions < 2000:
		var view := s.view_for(s.waiting_seat())
		var chosen := AI.pick(view)
		var call := _option(s, J.CALL)
		if not call.is_empty():
			chosen = call
			calls += 1
		if not _apply(s, chosen):
			break
		actions += 1
	_check(s.finished() and calls > 0 and s._cards.size() == 160 + calls, "normal seeded match finishes with paid generated gear")
	_replay(s, false)
	if ruleset == J.RULESET_V1:
		_check(s.fingerprint() == OLD_HASH and actions == 238 and calls == 9, "released v0.1 replay stays identical")
	print("PC_JUNWEI_SHUFFLED ruleset=%s seed=6703 commands=%d summons=%d result=%s hash=%s" % [ruleset, actions, calls, s._winner, s.fingerprint()])


func _book() -> void:
	for remaining in [true, false]:
		var rows := {0: GUOHE}
		if remaining:
			rows[60] = SNATCH
		var s := _fixture(BOOK_SEATS, rows, [4, 4, 3, 4, 4, 3], 0, R2)
		_send(s, "gz_both")
		_send(s, J.CALL, J.BOOK, 0, 0)
		var equipped := int(s._players[0].treasure)
		_check(equipped >= 0 and s._cards[equipped].native_card_id == 1173
			and s._cards[equipped].suit == "heart" and s._cards[equipped].rank == 2,
			"ChuShiBiao is the printed outside-game heart 2, not in the deck")
		_check(_events(s, "jw_book_gain").is_empty() and _events(s, "jw_book_empty").is_empty(),
			"equipping the book does not grant a preparation effect early")
		if not _to_turn(s, 0):
			return
		var hits := _events(s, "jw_book_gain" if remaining else "jw_book_empty", J.BOOK)
		_check(hits.size() == 1 and s._discard.has(0) and s._deck.has(59) and s._deck.has(61),
			"preparation resolves once, leaves delay and discarded trick alone")
		_check(s._players[0].hand.has(60) == remaining and s._deck.has(60) != remaining,
			"only the live ordinary trick moves to hand; empty pool never forces a shuffle")
		if remaining and not hits.is_empty():
			_check(not hits[0].has("shown") and not hits[0].has("card_id"),
				"deck acquisition does not leak the face to other seats")
			var phase := _events(s, "phase").filter(func(ev: Dictionary) -> bool:
				return ev.actor == 0 and ev.get("phase") == "draw")
			_check(not phase.is_empty() and hits[0].seq < phase[-1].seq,
				"the obtained trick precedes normal draw")
		_replay(s)


func _yazi() -> void:
	for state in ["match", "hidden", "linked"]:
		var rows := {0: ["heart", 3, "lebu"], 2: SHAN, 4: SHA, 5: GUOHE}
		if state == "linked":
			rows[1] = ["club", 12, "tiesuo"]
			rows[6] = ["club", 1, "zhuge"]
		var s := _fixture(YAZI_SEATS, rows, [4, 4, 3, 4, 4, 3], 0, R2)
		_send(s, "gz_both")
		_send(s, J.CALL, J.YAZI, 0, 0)
		var equipped := int(s._players[0].treasure)
		_check(equipped >= 0 and s._cards[equipped].native_card_id == 1172
			and s._cards[equipped].suit == "diamond" and s._cards[equipped].rank == 13,
			"ZhenChaoYaZi is the printed outside-game diamond K")
		if state == "linked":
			_send(s, "use", "tiesuo", 0, 1)
			while _decision(s).get("kind") == "wuxie":
				_send(s, "pass")
			_check(s._players[0].linked and not s._players[1].linked, "actual Iron Chain changes general state")
		_send(s, "end")
		while s._active == 0 and _decision(s).get("kind") == "discard":
			var other: Array = _decision(s).options.filter(func(op: Dictionary) -> bool: return op.card != 2)
			if other.is_empty() or not _apply(s, other[0]):
				return
		_check(s._players[0].hand.has(2), "defender retains a real Dodge through the discard phase")
		_check(s._active == 1 and _decision(s).get("kind") == "gz_reveal", "Sha user enters preparation after owner")
		_send(s, "pass" if state == "hidden" else "gz_both")
		if state == "linked":
			_send(s, "use", "zhuge", 1, 6)
		_check(_send(s, "use", "sha", 0, 4), "Sha declaration is an actual card use")
		var response := _decision(s)
		if state == "match":
			_check(response.get("kind") == "dodge" and _events(s, "skill", J.YAZI).is_empty(),
				"same publicly modelled general state never asks for a card")
		else:
			_check(response.get("kind") == "jw_zhenchao_discard" and response.get("actor") == 1,
				"asymmetric state prompts the Sha user before any Dodge")
			_check(_option(s, "pass").is_empty() and not _option(s, "discard", J.YAZI, 0, 5).is_empty(),
				"cost is a mandatory selection from own cards")
			var paid := 6 if state == "linked" else 5
			_send(s, "discard", J.YAZI, 0, paid)
			_check(s._discard.has(paid) and not s._players[0].hand.has(paid)
				and (state != "linked" or s._players[1].weapon == -1)
				and _decision(s).get("kind") == "dodge" and _events(s, "skill", J.YAZI).size() == 1,
				"pin {1} discards once, never gives the card or replaces the Sha")
		_send(s, "pass")
		_check(s._players[0].hp == 3, "Sha continues after the equipped target's trigger")
		_replay(s)


func _run() -> void:
	_check(not K.new().start_junwei(13, "simayi")
		and not K.new().start_junwei(13, "gz_jun_caopi", {}, J.RULESET_V1),
		"vice-only selections and new lords stay outside the legacy deck")
	var off_deck: Array = []
	off_deck.resize(36)
	off_deck.fill(FILL)
	_check(K.new().start_junwei(13, HEROES[0], {"deck": off_deck}), "deck control is legal before substitution")
	for unavailable in ["diaogong", J.YAZI, J.BOOK]:
		off_deck[32] = ["diamond", 1, unavailable]
		_check(not K.new().start_junwei(13, HEROES[0], {"deck": off_deck}),
			"prototype or outside-game exclusives never enter the supplied deck: " + unavailable)
	_check(C.definition("diaogong").is_empty(), "disabled DiaoGong is not a playable card definition")
	_book()
	_yazi()
	_lord_call_and_pearl()
	_six_and_panlong()
	_dragon()
	_banner_and_tyrant()
	_death_loss()
	_shuffle(J.RULESET_V1, HEROES[0])
	_shuffle(J.RULESET, BOOK_SEATS[0])
	if failures == 0:
		print("PC_JUNWEI PASS: two revisions, eight exclusives, %d assertions" % assertions)
	else:
		printerr("PC_JUNWEI FAIL: %d of %d assertions" % [failures, assertions])
	quit(int(failures != 0))
