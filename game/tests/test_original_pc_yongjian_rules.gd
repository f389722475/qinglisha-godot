extends SceneTree
## Direct card tests use seeded deal/choices, never edit live player zones.

const K := preload("res://rules/match_kernel.gd")
const C := preload("res://content/identity_catalog.gd")
const Y := preload("res://content/pc_yongjian.gd")
const R := preload("res://rules/replay_codec.gd")
const AI := preload("res://rules/identity_ai.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Art := preload("res://presentation/original_pc/hand/hand_art.gd")
const SEEDS := 14
var _checks := 0
var _errors: Array[String] = []


func _initialize() -> void:
	_catalog()
	_poison()
	_cure()
	_stab()
	_bloom()
	_exchange()
	_extortion()
	_gear()
	_armor()
	_sword()
	_shuffled()
	if not _errors.is_empty():
		for msg in _errors:
			print("FAIL ", msg)
		print("YONGJIAN_RULES FAIL: ", _errors.size())
		quit(1)
		return
	print("YONGJIAN_RULES PASS: 13/13 Yongjian faces, %d assertions, %d shuffled matches" % [_checks, SEEDS])
	quit()


func _catalog() -> void:
	var printed := {}
	var tile := Tile.new()
	var recipe := C.identity_deck(Y.RULESET)
	_check(recipe.size() == 192 and recipe.slice(0, 161) == C.identity_deck(C.PC_CARD_RULES), "isolated practice recipe, military rows intact")
	for i in Y.PRACTICE_ADDITIONS.size():
		var row: Array = Y.PRACTICE_ADDITIONS[i]
		var nature: String = row[3] if row.size() > 3 else ""
		printed[C.card_name(row[2], nature)] = true
		tile.setup({"id": i, "type": row[2], "suit": row[0], "rank": row[1],
			"nature": nature, "gift": row.size() > 4 and row[4]}, true, false)
		_check(tile._layers.size() >= 4 and not tile._description.is_empty(), "retail face %s" % str(row))
		for layer: Dictionary in tile._layers:
			var region := Art.frame_texture(layer.frame)
			_check(region.atlas != null and region.region.has_area(), "verified atlas region " + String(layer.frame))
	tile.free()
	_check(printed.size() == 13, "all Yongjian card names including distinct Stab")
	var deck := _deck({0: _row("du")})
	_check(not K.new().start_match(3, "zhangfei", {"deck": deck}, "disabled", false, false, false, false,
		false, false, false, false, false, false, false, false, false, false, true), "v17 cannot accept a new pack card")
	_check(not K.new().start_card_lab(3, "zhangfei", Y.RULESET, {"deck": _deck({0: ["club", 1, "tao", "stab"]})}), "malformed Stab rejected")
	_check(not K.new().start_card_lab(3, "zhangfei", Y.RULESET, {"deck": _deck({0: ["club", 1, "tao", "", 1]})}), "gift mark must be boolean")


func _poison() -> void:
	var s := _match({0: _row("du", "spade", "", true), 1: _row("du"), 2: _row("yinfengyi"), 16: _row("du")})
	if not _check(s != null and _d(s).actor == 0 and _d(s).kind == "yj_draw_poison"
			and s.view_for(1).decision.is_empty() and _events(s, "yj_handover").is_empty(), "opening Poison offer is private"):
		return
	if not _act(s, "pass") or not _act(s, "give_to", -1, 1) or not _act(s, "pass"):
		return
	_check(_events(s, "hp_lost").is_empty() and _events(s, "yj_handover")[0].shown.id == 1
		and _ids(s, 1).has(1), "draw-pass transfers without Poison loss or another draw offer")
	var decision := _d(s)
	var before := s.fingerprint()
	_check(not s.submit(0, decision.request_id, decision.revision, "use:16:1:du:yongjian_gift").ok
		and s.fingerprint() == before, "unmarked Poison cannot be gifted as a normal play")
	if not _act(s, "use", 2, 0) or not _act(s, "use", 0, 1, Y.GIFT):
		return
	_check(_events(s, "hp_lost").size() == 1 and _events(s, "hp_lost")[0].amount == 2 and _events(s, "damage").is_empty()
		and s.view_for(0).players[0].hp == 2 and _ids(s, 1).has(0), "normal gift reveals Poison, Wind Coat doubles health loss, not damage")
	if not _act(s, "end") or not _act(s, "discard", 16):
		return
	_check(s.finished() and s.replay_record().ruleset == Y.RULESET and _events(s, "death")[-1].source == -1,
		"discarding Poison enters normal dying/death with no damage source")
	var record := s.replay_record()
	_check(R.validate_replay(record, true).ok and not R.validate_replay(record, false).ok, "lab fixture round-trips, production refuses fixed decks")


func _cure() -> void:
	var s := _match({0: _row("guaguliaodu"), 1: _row("du"), 2: _row("yinfengyi")}, [2,4,4,4])
	if s == null or not _act(s, "pass") or not _act(s, "use", 2) or not _act(s, "use", 0, 0) or not _act(s, "discard", 1):
		return
	_check(s.view_for(0).players[0].hp == 3 and not _ids(s, 0).has(1) and _events(s, "hp_lost").is_empty(),
		"Scrape heals first and its optional Poison discard is exempt")


func _stab() -> void:
	for dodge_paid in [false, true]:
		var s := _match({0: _row("sha", "club", "stab"), 4: _row("shan")})
		if s == null or not _act(s, "use", 0, 1) or not _act(s, "respond", 4):
			return
		_check(_d(s).kind == "yj_stab_pay" and _d(s).actor == 1 and _d(s).effect == "sha", "Stab adds a defender hand-only choice after Dodge")
		if not (_act(s, "discard", 5) if dodge_paid else _act(s, "pass")):
			return
		_check(s.view_for(0).players[1].hp == (4 if dodge_paid else 3)
			and _events(s, "damage").size() == int(not dodge_paid), "Stab considers the extra payment independently from the Dodge")


func _bloom() -> void:
	var s := _match({0: _row("kaihua"), 1: _row("bagua")})
	if s == null or not _act(s, "use", 1) or not _act(s, "use", 0) or not _act(s, "discard", 1):
		return
	_check(s.view_for(0).players[0].armor.id == 1 and _d(s).picked == [1], "Bloom cost not paid before the second choice")
	if not _act(s, "discard", 2):
		return
	_check(s.view_for(0).players[0].armor.is_empty() and _events(s, "draw")[-1].amount == 3, "two Bloom costs, +1 for equipment")
	s = _match({0: _row("kaihua"), 4: _row("wuxie")})
	if s == null or not _act(s, "use", 0) or not _act(s, "respond", 4):
		return
	_check(_d(s).kind == "play" and _events(s, "nullified").size() == 1
		and _events(s, "draw")[-1].amount == 2, "Wuxie stops Bloom before payment")


func _exchange() -> void:
	var s := _match({0: _row("tuixinzhifu"), 4: _row("qinggang")})
	if s == null or not _act(s, "end") or not _act(s, "discard", 16) or not _act(s, "discard", 17) or not _act(s, "use", 4) or not _cycle(s):
		return
	_check(not _d(s).options.any(func(o: Dictionary) -> bool: return o.card == 0 and o.target == 2), "Push Heart cannot reach an opposite seat")
	if not _act(s, "use", 0, 1) or not _act(s, "remove_weapon") or not _act(s, "hidden"):
		return
	_check(_d(s).kind == "yj_return" and _d(s).remaining == 2 and _ids(s, 0).has(4)
		and not _events(s, "skill_taken")[-1].has("shown"), "Push Heart observes public equipment and masks hidden acquisition")
	if not _act(s, "select", 2) or not _act(s, "select", 3):
		return
	_check(_ids(s, 1).has(2) and _ids(s, 1).has(3) and not _events(s, "yj_handover")[0].has("shown"), "return exactly two cards face-down")


func _extortion() -> void:
	for take_hit in [false, true]:
		var s := _match({0: _row("chenghuodajie"), 1: _row("yinfengyi", "club", "", true)})
		if s == null or not _act(s, "use", 1, 1, Y.GIFT) or not _act(s, "use", 0, 1):
			return
		_check(_d(s).kind == "yj_extort" and _events(s, "yj_extort_show")[-1].shown == _d(s).shown,
			"Extort reveals exactly the card referenced by the choice")
		var face := int(_d(s).shown.id)
		if not _act(s, "yj_take_damage" if take_hit else "yj_give"):
			return
		_check(s.view_for(0).players[1].hp == (2 if take_hit else 4) and _ids(s, 0).has(face) != take_hit,
			"Extort both choices; Wind Coat increases trick damage but not a transfer")


func _gear() -> void:
	var s := _match({0: _row("zheji"), 1: _row("sha"), 2: _row("numa", "club", "", true),
		3: _row("zhanxiang", "heart", "", true), 16: _row("bagua", "club", "", true), 17: _row("qixingbaodao")})
	if s == null or not _act(s, "use", 0):
		return
	_check(not _d(s).options.any(func(o: Dictionary) -> bool: return o.card == 1 and o.effective == "sha"), "Broken Halberd reach is 0, not default 1")
	if (not _act(s, "use", 2, 2, Y.GIFT) or not _act(s, "use", 3, 1, Y.GIFT)
			or not _act(s, "use", 16, 1, Y.GIFT)):
		return
	_check(s._distance(0, 2) == 1 and s._distance(2, 0) == 1 and s.view_for(0).players[1].armor.is_empty()
		and _events(s, "yj_gift")[-1].rejected and s._discard.has(16), "Runt Horse distance and War Elephant rejection of an equipment gift")
	s = _match({0: _row("bagua"), 1: _row("shandian"), 2: _row("qinggang"), 3: _row("qixingbaodao")})
	if s == null or not _act(s, "use", 0) or not _act(s, "use", 1) or not _act(s, "use", 2) or not _act(s, "use", 3):
		return
	var p: Dictionary = s.view_for(0).players[0]
	_check(p.weapon.id == 3 and p.armor.is_empty() and p.judgment.is_empty() and [0,1,2].all(func(id: int) -> bool: return s._discard.has(id)),
		"Seven Star Blade enters first and removes all other equipment and delayed cards")


func _armor() -> void:
	for ignored in [false, true]:
		var s := _match({0: _row("nvzhuang", "heart", "", true), 1: _row("sha"), 2: _row("qinggang"),
			18: _row("wuzhong", "club")})
		if s == null or not _act(s, "use", 0, 1, Y.GIFT):
			return
		if ignored and not _act(s, "use", 2):
			return
		if not _act(s, "use", 1, 1):
			return
		_check(s.view_for(0).players[1].hp == (3 if ignored else 2) and _events(s, "judge").size() == int(not ignored),
			"Dress only boosts the named target on black judgment; Qinggang skips judgment")


func _sword() -> void:
	var s := _match({0: _row("yitianjian"), 1: _row("sha")}, [2,4,4,4])
	if s == null or not _act(s, "use", 0) or not _act(s, "use", 1, 1):
		return
	_check(_d(s).kind == "yj_sword" and _events(s, "damage").size() == 1 and _events(s, "heal").is_empty(),
		"Heaven Sword waits for damage and asks for one hand card")
	if _act(s, "discard", 2):
		_check(s.view_for(0).players[0].hp == 3 and _events(s, "heal")[0].card == "yitianjian", "Heaven Sword heals exactly one")


func _shuffled() -> void:
	for seed in range(1, SEEDS + 1):
		var s := K.new()
		if not _check(s.start_card_lab(seed, "zhangfei", Y.RULESET), "seed %d opens" % seed):
			return
		var n := 0
		while not s.finished() and n < K.REPLAY_LIMIT:
			var d := _d(s)
			if d.is_empty():
				break
			var v := s.view_for(d.actor)
			var op := AI.pick(v)
			if not s.submit(d.actor, d.request_id, d.revision, op.id).ok or not s.audit_zones().is_empty():
				_check(false, "seed %d command %d: invalid choice or zone" % [seed,n])
				return
			n += 1
		_check(s.finished() and n > 20 and n < K.REPLAY_LIMIT, "seed %d reaches settlement" % seed)
		if seed in [1,7,14]:
			var bytes := JSON.stringify(s.replay_record(), "", true, true)
			_check(R.validate_replay(JSON.parse_string(bytes), false).ok, "native shuffled replay %d" % seed)


func _cycle(s: K) -> bool:
	for seat in [1, 2, 3]:
		if not _check(s.waiting_seat() == seat, "expected seat %d in turn order" % seat) or not _act(s, "end"):
			return false
		while _d(s).kind == "discard":
			if not _act(s, "discard"):
				return false
	return true


func _deck(replace: Dictionary) -> Array:
	var deck: Array = []
	for i in 40:
		deck.append(replace.get(i, _row("wuzhong", "heart")))
	return deck


func _match(replace: Dictionary, hp := [4,4,4,4]) -> K:
	var s := K.new()
	var ok := s.start_card_lab(3, "zhangfei", Y.RULESET, {"roles": ["zhu","zhong","fan","nei"],
		"heroes": ["zhangfei","guanyu","ganning","zhaoyun"], "deck": _deck(replace), "hp": hp})
	return s if _check(ok and s.audit_zones().is_empty(), "fixture opens and conserves cards") else null


func _row(type: String, suit := "heart", nature := "", gift := false) -> Array:
	if gift:
		return [suit, 1, type, nature, true]
	return [suit, 1, type] if nature.is_empty() else [suit, 1, type, nature]


func _d(s: K) -> Dictionary:
	return s.view_for(s.waiting_seat()).decision if s.waiting_seat() >= 0 else {}


func _ids(s: K, seat: int) -> Array:
	return s.view_for(seat).hand.map(func(c: Dictionary) -> int: return int(c.id))


func _events(s: K, kind: String) -> Array:
	return s.view_for(0).events.filter(func(event: Dictionary) -> bool: return event.kind == kind)


func _act(s: K, action: String, id := -1, target := -2, skill := "") -> bool:
	var d := _d(s)
	for op: Dictionary in d.get("options", []):
		if op.action == action and (id < 0 or op.card == id) and (target < -1 or op.target == target) and op.skill == skill:
			return _check(s.submit(d.actor, d.request_id, d.revision, op.id).ok and s.audit_zones().is_empty(),
				"%s %s conserves all cards" % [d.kind, op.id])
	return _check(false, "missing %s | %s/%d/%d/%s" % [d.get("kind", "finished"),action,id,target,skill])


func _check(ok: bool, description: String) -> bool:
	_checks += 1
	if not ok:
		_errors.append(description)
	return ok
