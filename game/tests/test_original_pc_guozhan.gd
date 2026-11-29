extends SceneTree

const Kernel := preload("res://rules/match_kernel.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Gz := preload("res://content/pc_guozhan.gd")
const C := preload("res://content/identity_catalog.gd")
const HEROES := ["guanyu", "zhaoyun", "caocao", "ganning"]
var _checks := 0
var _errors := 0
var _played := {}


func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, what: String) -> bool:
	_checks += 1
	if not ok:
		_errors += 1
		printerr("FAIL ", what)
	return ok


func _run() -> void:
	_baseline()
	_inspection()
	_tactics()
	_yuanjiao_nullified()
	_shared_faces()
	_country_counter(false)
	_country_counter(true)
	_wuliu()
	_sanjian(false)
	_sanjian(true)
	_seeded()
	for row: Array in Gz.DECK:
		var face := _face(row[2], row[3] if row.size() == 4 else "")
		if not _played.has(face):
			_expect(false, "face not actually used or played: " + face)
	var marker := "PASS" if _errors == 0 else "FAIL"
	print("PC_GUOZHAN %s: 108 physical cards, %d/45 faces executed, %d checks, %d errors" % [
		marker, _played.size(), _checks, _errors])
	quit(0 if _errors == 0 else 1)


func _fixed(hands: Array, first := 0, hp: Array = []) -> Kernel:
	var deck: Array = []
	# Dealing assigns all four cards for each seat before moving clockwise.
	for offset in range(4):
		var row: Array = hands[(first + offset) % 4].duplicate()
		row.resize(4)
		for effect: Variant in row:
			deck.append(["club", 4, "shan" if effect == null else effect])
	for i in range(34):
		deck.append(["heart", i % 13 + 1, "shan"])
	var setup := {"heroes": HEROES.duplicate(), "first": first, "deck": deck}
	if not hp.is_empty():
		setup.hp = hp
	var sim := Kernel.new()
	_expect(sim.start_guozhan(711, HEROES[0], setup), "valid country fixture")
	return sim


func _decision(sim: Kernel) -> Dictionary:
	var seat := sim.waiting_seat()
	return sim.view_for(seat).get("decision", {}) if seat >= 0 else {}


func _find(d: Dictionary, action: String, effect := "", target := -2) -> Dictionary:
	for op: Dictionary in d.get("options", []):
		if (op.action == action and (effect.is_empty() or op.effective == effect)
				and (target == -2 or int(op.target) == target)):
			return op
	return {}


func _send(sim: Kernel, d: Dictionary, op: Dictionary) -> bool:
	if not _expect(not d.is_empty() and not op.is_empty(), "offered option for " + str(d.get("kind"))):
		return false
	var seq := int(sim.view_for(0).events.back().seq)
	var accepted := sim.submit(int(d.actor), int(d.request_id), int(d.revision), op.id)
	_note_played(sim, seq)
	return _expect(accepted.ok, "accepted " + str(op.id)) and _expect(sim.audit_zones().is_empty(), "cards conserved")


func _take(sim: Kernel, kind: String, act: String, effect := "", target := -2) -> bool:
	var d := _decision(sim)
	var option := _find(d, act, effect, target)
	return _expect(d.get("kind") == kind and not option.is_empty(), "wanted %s/%s/%s/%d, got %s at turn %d" % [kind, act, effect, target, d.get("kind"), sim.view_for(0).turn]) and _send(sim, d, option)


func _prefer_first(sim: Kernel, d: Dictionary, type: String) -> Dictionary:
	var v := sim.view_for(int(d.actor))
	for card: Dictionary in v.hand:
		if card.type == type:
			for op: Dictionary in d.options:
				if op.card == card.id:
					return op
	return d.options[0]


func _at_turn(sim: Kernel, value: int, actor: int, reveal: Array) -> bool:
	for iteration in range(80):
		var d := _decision(sim)
		if d.is_empty():
			return _expect(false, "mode ended before the intended turn")
		if sim.view_for(0).turn == value and d.kind == "play" and d.actor == actor:
			return true
		var op: Dictionary = {}
		match d.kind:
			"gz_reveal":
				op = _find(d, "gz_main" if int(d.actor) in reveal and sim.view_for(int(d.actor)).players[int(d.actor)].gz_revealed == 0 else "pass")
			"play": op = _find(d, "end")
			"discard": op = _prefer_first(sim, d, "shan")
			_: op = _find(d, "pass")
		if not _send(sim, d, op):
			return false
	return _expect(false, "bounded turn progression")


func _baseline() -> void:
	var faces := {}
	var types := {}
	for row: Array in Gz.DECK:
		_expect(not C.definition(row[2]).is_empty(), "card catalog " + str(row[2]))
		faces[str(row[2]) + (":" + String(row[3]) if row.size() == 4 else "")] = true
		types[row[2]] = true
	_expect(Gz.DECK.size() == 108 and faces.size() == 45, "108 physical cards / 45 faces")
	for kind: String in Gz.CARDS:
		_expect(types.has(kind) and not C.CARDS.has(kind), "country type isolated " + kind)
	var sim := Kernel.new()
	_expect(not sim.start_guozhan(711, HEROES[0], {"roles": C.ROLES}), "reject cross-mode fixture")
	_expect(not sim.start_guozhan(711, HEROES[0], {"heroes": ["guanyu", "zhangfei", "caocao", "ganning"]}), "reject duplicate pair")
	_expect(sim.start_guozhan(711, HEROES[0]), "normal deck start")
	var view := sim.view_for(0)
	_expect(view.mode_id == Gz.ID and view.lord == -1 and view.deck_count == 92, "country no lord, four initial cards per seat")
	_expect(view.players[0].gz_main == "guanyu" and view.players[0].gz_vice == "zhangfei" and view.players[0].role.is_empty(), "own pair, no initial camp")
	for i in range(1, 4):
		var p: Dictionary = view.players[i]
		_expect(p.hero == "" and p.gz_main == "" and p.gz_vice == "" and p.role == "", "other pair and camp private")
	var record := sim.replay_record()
	_expect(Replay.validate_replay(record, false).ok, "normal country replay")
	record.deck_sha256 = "forged"
	_expect(not Replay.validate_replay(record, false).ok, "reject stale/forged deck version")


func _inspection() -> void:
	var sim := _fixed([["gz_zhibi", "gz_zhibi", "gz_zhibi", "gz_yuanjiao"], ["tao"], [], []])
	if not _at_turn(sim, 1, 0, []):
		return
	_expect(_find(_decision(sim), "use", "gz_yuanjiao").is_empty(), "unrevealed source cannot use yuanjiao")
	if not _take(sim, "play", "use", "gz_zhibi", 1) or not _take(sim, "gz_inspect", "gz_look_hand"):
		return
	var seen := _decision(sim)
	var intel: Dictionary = seen.get("intel", {})
	_expect(intel.get("cards", []).size() == 4 and intel.cards[0].type == "tao", "inspect actual private hand")
	for i in range(1, 4):
		var view := sim.view_for(i)
		_expect(view.decision.is_empty() and not JSON.stringify(view.events).contains('"intel"'), "zhibi hand excluded from other decisions/events")
	if not _take(sim, "gz_read", "gz_ack") or not _take(sim, "play", "use", "gz_zhibi", 1) or not _take(sim, "gz_inspect", "gz_look_vice"):
		return
	_expect(_decision(sim).get("intel", {}).get("hero") == "huangyueying", "read exact dark deputy")
	_expect(sim.view_for(2).players[1].gz_vice == "", "looking does not reveal deputy to table")
	if not _take(sim, "gz_read", "gz_ack"):
		return
	var cards: int = sim.view_for(0).hand.size()
	if _take(sim, "play", "recast", "gz_zhibi"):
		_expect(sim.view_for(0).hand.size() == cards, "real card paid, draw one on recast")
		_expect(_last(sim, "discard").get("reason") == "recast", "recast not a trick use")
	_check_replay(sim)


func _tactics() -> void:
	var sim := _fixed([["gz_yiyi", "gz_yuanjiao", "bagua"], [], [], []])
	if not _at_turn(sim, 1, 0, [0]) or not _take(sim, "play", "use", "bagua") or not _at_turn(sim, 5, 0, [0, 1, 2]):
		return
	var d := _decision(sim)
	_expect(_find(d, "use", "gz_yuanjiao", 1).is_empty() and _find(d, "use", "gz_yuanjiao", 3).is_empty(), "yuanjiao excludes allies and dark target")
	var seq := int(sim.view_for(0).events.back().seq)
	if not _take(sim, "play", "use", "gz_yiyi", 0):
		return
	_expect(_last(sim, "use").get("targets") == [0, 1], "yiyi declared self and revealed ally only")
	_expect(_draws_since(sim, seq) == [[0, 2], [1, 2]], "every effective target draws before the first discard")
	var first := _decision(sim)
	if not _expect(first.get("kind") == "gz_discard" and first.get("actor") == 0, "first yiyi discard request order"):
		return
	var equipped := int(sim.view_for(0).players[0].armor.id)
	var armor_options: Array = first.options.filter(func(op: Dictionary) -> bool: return op.card == equipped)
	if not _expect(armor_options.size() == 1, "yiyi can discard equipment") or not _send(sim, first, armor_options[0]):
		return
	for actor in [0, 1, 1]:
		var prompt := _decision(sim)
		if not _expect(prompt.get("actor") == actor and prompt.get("kind") == "gz_discard",
				"discard two per affected seat, in order") or not _send(sim, prompt, _prefer_first(sim, prompt, "shan")):
			return
	seq = int(sim.view_for(0).events.back().seq)
	if _take(sim, "play", "use", "gz_yuanjiao", 2):
		_expect(_draws_since(sim, seq) == [[2, 1], [0, 3]], "yuanjiao target then source draw")
	_check_replay(sim)


func _yuanjiao_nullified() -> void:
	var sim := _fixed([["gz_yuanjiao"], [], [], ["wuxie"]])
	if not _at_turn(sim, 5, 0, [0, 2]):
		return
	var seq := int(sim.view_for(0).events.back().seq)
	if _take(sim, "play", "use", "gz_yuanjiao", 2) and _take(sim, "counter", "respond", "wuxie"):
		_expect(_draws_since(sim, seq).is_empty(), "nullified yuanjiao yields no draws for either participant")
	_check_replay(sim)


func _shared_faces() -> void:
	var sim := _fixed([["tiesuo", "shandian"], [], [], []])
	if not _at_turn(sim, 1, 0, [0]):
		return
	if not _take(sim, "play", "use", "tiesuo", 1):
		return
	_expect(sim.view_for(0).players[1].linked, "tiesuo is executable with the country deck")
	if not _take(sim, "play", "use", "shandian", 0):
		return
	_expect(sim.view_for(0).players[0].judgment[0].card.type == "shandian", "lightning was placed, not only registered")
	_check_replay(sim)


func _country_counter(undo: bool) -> void:
	var sim := _fixed([["gz_wuxie"], ["wuxie"] if undo else [], ["nanman"], []], 2)
	if not _at_turn(sim, 5, 2, [0, 1, 2]):
		return
	var before: Array = sim.view_for(0).players
	if not _take(sim, "play", "use", "nanman", 2):
		return
	for i in range(22):
		var d := _decision(sim)
		if d.get("kind") != "counter":
			break
		var opt := _find(d, "pass")
		if d.actor == 0 and d.target == 0 and not d.negated:
			opt = _find(d, "gz_counter_camp", "gz_wuxie")
		elif undo and d.actor == 1 and d.target == 0 and d.negated:
			_expect(_find(d, "gz_counter_camp").is_empty(), "no faction choice while responding to another counter")
			opt = _find(d, "respond", "wuxie")
		if not _send(sim, d, opt):
			return
	_expect(_decision(sim).get("kind") == "play", "after nanman return to play")
	var after: Array = sim.view_for(0).players
	_expect(int(after[0].hp) == int(before[0].hp) - int(undo) and int(after[1].hp) == int(before[1].hp) - int(undo), "country counter protects both allies, undo removes both protections")
	_expect(int(after[3].hp) == int(before[3].hp) - 1 and after[3].role == "", "dark other seat unaffected by camp counter")
	_check_replay(sim)


func _wuliu() -> void:
	var sim := _fixed([["sha"], ["gz_wuliu"], [], []])
	if not _at_turn(sim, 1, 0, [0]):
		return
	_expect(_find(_decision(sim), "use", "sha", 2).is_empty(), "range 1 cannot reach the opposite seat")
	if not _at_turn(sim, 2, 1, [1]) or not _take(sim, "play", "use", "gz_wuliu", 1) or not _at_turn(sim, 5, 0, [0, 1]):
		return
	_expect(not _find(_decision(sim), "use", "sha", 2).is_empty(), "revealed allied Wu Liu gives +1 reach")
	_expect(sim.view_for(0).players[1].weapon.type == "gz_wuliu", "equipped physical Wu Liu")
	_check_replay(sim)


func _sanjian(lethal: bool) -> void:
	var sim := _fixed([["gz_sanjian", "sha"], [], [], []], 0, [4, 3, 1 if lethal else 3, 3])
	if not _at_turn(sim, 1, 0, [0]) or not _take(sim, "play", "use", "gz_sanjian", 0) or not _take(sim, "play", "use", "sha", 2):
		return
	if not _take(sim, "dodge", "pass"):
		return
	if lethal:
		_expect(_decision(sim).get("kind") != "gz_sanjian" and not sim.view_for(0).players[2].alive, "no follow-up if original target died")
		_expect(sim.view_for(0).players[2].gz_revealed == 3, "death reveals the full pair")
	else:
		var d := _decision(sim)
		_expect(d.get("kind") == "gz_sanjian" and _find(d, "gz_cut", "gz_sanjian", 0).is_empty(), "follow-up range measured from hit target")
		var old_hp := int(sim.view_for(0).players[1].hp)
		var old_cards := int(sim.view_for(0).hand.size())
		if _take(sim, "gz_sanjian", "gz_cut", "gz_sanjian", 1):
			var view := sim.view_for(0)
			_expect(view.hand.size() == old_cards - 1 and int(view.players[1].hp) == old_hp - 1, "paid one real hand card and dealt one follow-up damage")
			_expect(_last(sim, "damage").get("card") == "gz_sanjian", "follow-up is not another Sha or chain damage")
			_expect(_decision(sim).get("kind") == "play", "follow-up cannot loop")
	_check_replay(sim)


func _last(sim: Kernel, kind: String) -> Dictionary:
	var events: Array = sim.view_for(0).events
	for i in range(events.size() - 1, -1, -1):
		if events[i].kind == kind:
			return events[i]
	return {}


func _draws_since(sim: Kernel, seq: int) -> Array:
	var values := []
	for event: Dictionary in sim.view_for(0).events:
		if event.seq > seq and event.kind == "draw":
			values.append([event.actor, event.amount])
	return values


func _check_replay(sim: Kernel) -> void:
	var record := sim.replay_record()
	_expect(Replay.validate_replay(record, true).ok, "deterministic fixture replay")
	_expect(not Replay.validate_replay(record, false).ok, "fixture forbidden in live playback")


func _face(type: String, nature: String) -> String:
	return type if nature.is_empty() else type + ":" + nature


func _note_played(sim: Kernel, seq: int) -> int:
	var events: Array = sim.view_for(0).events
	for i in range(events.size() - 1, -1, -1):
		var event: Dictionary = events[i]
		if int(event.seq) <= seq:
			break
		if event.kind in ["use", "respond"] and not event.get("shown", {}).is_empty():
			var shown: Dictionary = event.shown
			_played[_face(shown.type, shown.get("nature", ""))] = true
	return int(events.back().seq)


func _seeded() -> void:
	var finished := 0
	var faction_wins := 0
	for seed_value in range(120, 132):
		var sim := Kernel.new()
		if not _expect(sim.start_guozhan(seed_value, HEROES[0]), "seeded normal table"):
			continue
		var seq := 0
		for i in range(2800):
			var seat := sim.waiting_seat()
			if seat < 0:
				break
			var view := sim.view_for(seat)
			var opt := Ai.pick(view)
			if (opt.is_empty() or not sim.submit(seat, int(view.decision.request_id), int(view.revision), opt.id).ok
					or not sim.audit_zones().is_empty()):
				_expect(false, "AI/legal-zone guard seed %d command %d" % [seed_value, i])
				break
			seq = _note_played(sim, seq)
		if _expect(sim.finished(), "seeded table reached a terminal state: %d" % seed_value):
			finished += 1
			var final := sim.view_for(0)
			if final.winner != "draw":
				faction_wins += 1
				_expect(final.players.all(func(p: Dictionary) -> bool: return not p.alive or p.role == final.winner),
					"every living seat belongs to the winning camp")
			_expect(Replay.validate_replay(sim.replay_record(), false).ok, "seeded final replay %d" % seed_value)
	_expect(faction_wins > 0, "actual faction victory, not just turn limit")
	print("PC_GUOZHAN_SIM finished=%d faction_wins=%d" % [finished, faction_wins])
