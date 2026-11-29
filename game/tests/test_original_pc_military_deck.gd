extends SceneTree
## Batch acceptance: complete deck, targeted overlapping equipment rules,
## and deterministic legal-policy games. Fixtures never edit live rule state.

const K := preload("res://rules/match_kernel.gd")
const C := preload("res://content/identity_catalog.gd")
const M := preload("res://content/identity_military_deck.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
var _errors := 0
var _cases := 0
var _choices := {}


func _initialize() -> void:
	_deck()
	_fan_and_armor()
	_axe()
	_blade()
	_halberd()
	_spear()
	_range_and_armor()
	_weapon_replacements()
	_guding()
	_ox()
	_sweep()
	print("MILITARY_DECK %s: %d rule groups; %d equipment decision kinds observed" % [
		"PASS" if _errors == 0 else "FAIL", _cases, _choices.size()])
	quit(int(_errors != 0))


func _deck() -> void:
	_cases += 1
	var deck := C.identity_deck(C.PC_MILITARY_RULESET)
	var faces := {}
	var counts := {"basic": 0, "trick": 0, "delayed": 0, "weapon": 0, "armor": 0,
		"offensive_mount": 0, "defensive_mount": 0, "treasure": 0}
	for row: Array in deck:
		_check(C.SUITS.has(row[0]) and int(row[1]) in range(1, 14) and C.CARDS.has(row[2]), "printed rank/suit/card")
		counts[C.CARDS[row[2]].kind] += 1
		faces[C.card_name(row[2], row[3] if row.size() == 4 else "")] = true
	_check(deck.size() == 161 and faces.size() == 44 and counts == {"basic": 85, "trick": 43,
		"delayed": 7, "weapon": 12, "armor": 6, "offensive_mount": 3, "defensive_mount": 4, "treasure": 1},
		"161 physical cards, 44 printed faces with ordinary/fire/thunder separated")
	var fixture := {"deck": deck}
	_check(not K.new().start_match(1, "zhangfei", fixture, "disabled",
		false,false,false,false,false,false,false,false,false,false,false,true), "v14 rejects new equipment")


func _fan_and_armor() -> void:
	_cases += 1
	var s := _make({0: _r("zhuque"), 1: _r("jiu"), 2: _r("tiesuo"), 3: _r("sha"),
		4: _r("tengjia"), 8: _r("baiyin"), 12: _r("renwang"), 16: _r("sha"),
		17: _r("shunshou"), 24: _r("sha", "spade", "thunder")})
	if s == null or not _equip_lap(s, [[0,0], [1,4], [2,8], [3,12]]):
		return
	if not _act(s, 0, "use", 2, -1, "", [1,2]) or not _act(s, 0, "use", 1):
		return
	if not _act(s, 0, "use", 3, 1) or not _act(s, 0, "invoke"):
		return
	var evt := _events(s, "damage")
	var used := _events(s, "use").back() as Dictionary
	_check(evt.size() == 2 and evt[0].amount == 3 and evt[1].amount == 1 and evt[1].chain_from == 1
		and evt[0].nature == "fire" and used.nature == "fire" and not used.shown.has("nature"),
		"fan changes use only; Wine + Vine, then chain and Lion cap")
	if not _act(s, 0, "use", 16, 3) or not _act(s, 0, "pass"):
		return
	if not _act(s, 0, "use", 24, 3):
		return
	var stopped := _events(s, "card_ineffective")
	_check(stopped.size() == 2 and stopped.back().skill == "renwang" and s.view_for(0).players[3].hp == 4,
		"Renwang blocks black normal and black elemental Sha")
	_audit(s)


func _axe() -> void:
	_cases += 1
	var s := _make({0: _r("guanshi"), 1: _r("sha"), 2: _r("sha"), 3: _r("jiu"), 4: _r("shan"), 5: _r("shan")})
	if s == null or not _act(s, 0, "use", 0) or not _act(s, 0, "use", 1, 1) or not _act(s, 1, "respond", 4):
		return
	_check(not _offered(s, 0, "discard", 0), "cannot pay with the axe")
	if not _act(s, 0, "discard", 16) or not _act(s, 0, "pass"):
		return
	_check(_has(s, 0, 16) and _events(s, "damage").is_empty(), "partial selection cancels atomically")
	if not _act(s, 0, "use", 3) or not _act(s, 0, "use", 2, 1) or not _act(s, 1, "respond", 5):
		return
	if not _act(s, 0, "discard", 16):
		return
	_check(not _offered(s, 0, "discard", 16), "same material cannot be selected twice")
	if not _act(s, 0, "discard", 17):
		return
	var hits := _events(s, "damage")
	_check(hits.size() == 1 and hits[0].amount == 2 and not _has(s, 0, 16) and not _has(s, 0, 17),
		"axe resolves the same Wine Sha; not another declaration")
	_audit(s)


func _blade() -> void:
	_cases += 1
	var s := _make({0: _r("qinglong"), 1: _r("sha"), 2: _r("sha", "spade", "thunder"), 4: _r("shan")})
	if s == null or not _act(s, 0, "use", 0) or not _act(s, 0, "use", 1, 1) or not _act(s, 1, "respond", 4):
		return
	if not _act(s, 0, "use_sha", 2, 1):
		return
	var attacks := _events(s, "use").filter(func(e: Dictionary) -> bool: return e.card == "sha")
	_check(attacks.size() == 2 and attacks.back().nature == "thunder" and s._sha_used == 1
		and _events(s, "damage").back().target == 1, "Green Dragon declares another Sha, ignores quota, stays on same target")
	_audit(s)


func _halberd() -> void:
	_cases += 1
	var s := _make({0: _r("fangtian"), 1: _r("sha"), 2: _r("chitu"), 3: _r("bagua"), 16: _r("dilu"), 17: _r("muniu")})
	if s == null or not _act(s, 0, "use", 0):
		return
	_check(not s.view_for(0).decision.options.any(func(o: Dictionary) -> bool: return o.card == 1 and o.has("targets")),
		"not last hand yet")
	for id in [2,3,16,17]:
		if not _act(s, 0, "use", id, 0):
			return
	if not _act(s, 0, "use", 1, -1, "", [1,2,3]):
		return
	_check(_events(s, "use").back().targets == [1,2,3] and _events(s, "damage").size() == 3 and s._sha_used == 1,
		"one physical Sha, three ordered targets and one use")
	_audit(s)


func _spear() -> void:
	_cases += 1
	var s := _make({0: _r("zhangba"), 1: _r("shan"), 2: _r("tao"), 4: _r("nanman")},
		["zhangfei","caocao","ganning","guanyu"])
	if s == null or not _act(s, 0, "use", 0) or not _act(s, 0, "spear"):
		return
	if not _act(s, 0, "select", 1) or not _act(s, 0, "select", 2) or not _act(s, 0, "aim", -1, 1):
		return
	var latest := _events(s, "use").back() as Dictionary
	_check(latest.virtual and not latest.has("shown") and latest.materials.size() == 2,
		"two revealed materials, virtual Sha with no invented suit/rank")
	if not _act(s, 1, "invoke"):
		return
	_check(_has(s, 1, 1) and _has(s, 1, 2), "Jianxiong gains both materials")
	if not _close(s, 0) or not _act(s, 1, "use", 4):
		return
	var damage_before := _events(s, "damage").size()
	# The other targets have no Sha; our own response decision is legal.
	if not _act(s, 0, "spear") or not _act(s, 0, "select", 3) or not _act(s, 0, "select", 16):
		return
	_check(_events(s, "respond").back().materials.size() == 2 and s.view_for(0).players[0].hp == 4
		and _events(s, "damage").size() == damage_before, "Zhangba pure response to Nanman")
	_audit(s)


func _range_and_armor() -> void:
	_cases += 1
	var s := _make({0: _r("chitu"), 1: _r("sha"), 2: _r("qinggang"), 3: _r("shunshou"),
		4: _r("tengjia"), 8: _r("dilu"), 9: _r("baiyin"), 12: _r("renwang"), 16: _r("nanman")})
	if s == null:
		return
	_check(not _offered(s, 0, "use", 1, 2), "two seats away without a mount")
	if not _act(s, 0, "use", 0):
		return
	_check(_offered(s, 0, "use", 1, 2) and _offered(s, 0, "use", 3, 2), "minus mount affects Sha and Snatch")
	if (not _close(s, 0) or not _act(s, 1, "use", 4) or not _close(s, 1) or not _act(s, 2, "use", 8)
			or not _act(s, 2, "use", 9) or not _close(s, 2) or not _act(s, 3, "use", 12) or not _close(s, 3)):
		return
	_check(not _offered(s, 0, "use", 3, 2), "plus mount cancels Snatch's distance gain")
	if not _act(s, 0, "use", 2) or not _act(s, 0, "use", 1, 1):
		return
	_check(s.view_for(0).players[1].hp == 3, "Qinggang bypasses direct Vine immunity")
	if not _act(s, 0, "use", 16):
		return
	_check(s.view_for(0).players[1].hp == 3 and _events(s, "card_ineffective").back().card == "nanman",
		"Vine still blocks AOE; Qinggang affects only direct Sha")
	_audit(s)
	var lion := _make({0: _r("guohe"), 4: _r("baiyin")}, [], [4,2,4,4])
	if (lion != null and _close(lion, 0) and _act(lion, 1, "use", 4) and _close(lion, 1) and _close(lion, 2)
			and _close(lion, 3) and _act(lion, 0, "use", 0, 1) and _act(lion, 0, "remove_armor")):
		_check(lion.view_for(0).players[1].hp == 3 and _events(lion, "heal").back().card == "baiyin", "Lion heals when discarded")
		_audit(lion)


func _weapon_replacements() -> void:
	_cases += 1
	var sword := _make({0: _r("cixiong"), 1: _r("sha"), 4: _r("shan")}, ["zhangfei","huangyueying","ganning","guanyu"])
	if sword != null and _act(sword, 0, "use", 0) and _act(sword, 0, "use", 1, 1) and _act(sword, 0, "invoke"):
		var hand: int = sword.view_for(0).hand.size()
		if _act(sword, 1, "let_draw") and _act(sword, 1, "respond", 4):
			_check(sword.view_for(0).hand.size() == hand + 1, "opposite-gender target chooses attacker draw")
			_audit(sword)
	for weapon in ["hanbing", "qilin"]:
		var s := _make({0: _r(weapon), 1: _r("sha"), 4: _r("dilu")})
		if s == null or not _equip_lap(s, [[0,0], [1,4]]) or not _act(s, 0, "use", 1, 1):
			return
		if weapon == "hanbing":
			if not _act(s, 0, "invoke") or not _act(s, 0, "remove_defensive_mount") or not _act(s, 0, "hidden"):
				return
			_check(s.view_for(0).players[1].hp == 4 and _events(s, "damage_prevented").size() == 1
				and _events(s, "discard").filter(func(e: Dictionary) -> bool: return e.reason == "hanbing").size() == 2,
				"Ice Sword replaces damage with two separate discards")
		else:
			if not _act(s, 0, "remove_defensive_mount"):
				return
			_check(s.view_for(0).players[1].hp == 3 and s.view_for(0).players[1].defensive_mount.is_empty(),
				"Qilin Bow removes a mount and still deals damage")
		_audit(s)


func _guding() -> void:
	_cases += 1
	var s := _make({0: _r("guding"), 1: _r("sha"), 4: _r("chitu"), 5: _r("dilu"), 6: _r("muniu"),
		7: _r("qinggang"), 18: _r("bagua"), 19: _r("qinglong")})
	if s == null or not _act(s, 0, "use", 0) or not _close(s, 0):
		return
	for id in [4,5,6,7,19]:
		if not _act(s, 1, "use", id):
			return
	# Keep Bagua out of the judge branch while emptying the last real hand.
	if not _act(s, 1, "store", 18) or not _act(s, 1, "pass"):
		return
	for seat in [1,2,3]:
		if not _close(s, seat):
			return
	if not _act(s, 0, "use", 1, 1):
		return
	_check(_events(s, "damage").back().amount == 2 and s.view_for(0).players[1].cargo_count == 1
		and s.view_for(0).players[1].hand_count == 0, "Guding counts hand, not cargo")
	_audit(s)


func _ox() -> void:
	_cases += 1
	var s := _make({0: _r("muniu"), 1: _r("shan"), 2: _r("sha"), 3: _r("guohe"),
		4: _r("sha"), 5: _r("tao"), 6: _r("muniu"), 8: _r("sha")}, [], [4,3,4,4])
	if s == null or not _act(s, 0, "use", 0) or not _act(s, 0, "store", 1):
		return
	var announcement := _events(s, "ox_stored").back() as Dictionary
	_check(s.view_for(0).cargo[0].id == 1 and s.view_for(1).cargo.is_empty() and not announcement.has("shown"),
		"only owner sees cargo; public gets count")
	if not _act(s, 0, "give_to", -1, 1):
		return
	_check(s.view_for(0).cargo.is_empty() and s.view_for(1).cargo[0].id == 1, "transfer carries cargo")
	if not _act(s, 0, "use", 2, 1) or not _act(s, 1, "respond", 1):
		return
	_check(s.view_for(0).players[1].hp == 3 and s.view_for(1).cargo.is_empty(), "cargo can respond as Shan")
	if not _close(s, 0) or not _act(s, 1, "store", 5):
		return
	if not _act(s, 1, "pass"):
		return
	_check(not _offered(s, 1, "store", 4), "one storage per turn")
	if not _act(s, 1, "use", 6):
		return
	_check(s.view_for(1).cargo.is_empty() and s.view_for(0).players[1].treasure.id == 6
		and _events(s, "discard").any(func(e: Dictionary) -> bool: return e.reason == "ox_lost" and e.shown.id == 5),
		"replacing Ox discards cargo instead of transferring it")
	_audit(s)


func _sweep() -> void:
	_cases += 1
	var wins := {}
	for n in range(1, 49):
		var s := K.new()
		var hero: String = C.HERO_ORDER[n % C.HERO_ORDER.size()]
		if not _check(s.start_match(n * 391, hero, {}, "disabled",
				false,false,false,false,false,false,false,false,false,false,false,false,true), "start complete shuffled deck"):
			return
		for i in 1800:
			if s.finished():
				break
			var seat := s.waiting_seat()
			var v := s.view_for(seat)
			var d: Dictionary = v.decision
			var op := Ai.pick(v)
			if not _check(not op.is_empty() and s.submit(seat, d.request_id, d.revision, op.id).ok, "AI makes offered request"):
				return
			if not _check(s.audit_zones().is_empty(), "every physical card has exactly one zone"):
				return
		if not _check(s.finished(), "48 seeds settle with legal decisions"):
			return
		wins[s.view_for(0).winner] = true
		if n % 8 == 0:
			_check(Replay.validate_replay(s.replay_record(), false).ok, "shuffled match replay completes")
	print("MILITARY_AI_SWEEP 48 seeds · outcomes=", wins.keys())


func _r(card: String, suit := "club", nature := "") -> Array:
	return [suit, 5, card] if nature.is_empty() else [suit, 5, card, nature]


func _make(rows: Dictionary, heroes := [], hp := [4,4,4,4]) -> K:
	var deck := []
	for i in 88:
		deck.append(rows.get(i, ["spade", (i % 10) + 1, "bagua"]))
	var roster := heroes if not heroes.is_empty() else ["zhangfei","guanyu","zhaoyun","ganning"]
	var data := {"deck": deck, "heroes": roster, "hp": hp, "roles":["zhu","fan","nei","zhong"]}
	var s := K.new()
	if not _check(s.start_match(15, roster[0], data, "disabled",
			false,false,false,false,false,false,false,false,false,false,false,false,true), "start v15 fixture"):
		return null
	return s


func _events(s: K, kind: String) -> Array:
	return s.view_for(0).events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _has(s: K, seat: int, id: int) -> bool:
	return s.view_for(seat).hand.any(func(c: Dictionary) -> bool: return c.id == id)


func _find(s: K, seat: int, action: String, id: int, target: int, effective := "", targets := []) -> Dictionary:
	for o: Dictionary in s.view_for(seat).decision.get("options", []):
		if (o.action == action and (id < 0 or o.card == id) and (target < 0 or o.target == target)
				and (effective.is_empty() or o.effective == effective) and (targets.is_empty() or o.get("targets", []) == targets)):
			return o
	return {}


func _offered(s: K, seat: int, action: String, id: int, target := -1) -> bool:
	return not _find(s, seat, action, id, target).is_empty()


func _act(s: K, seat: int, action: String, id := -1, target := -1, effective := "", targets := []) -> bool:
	var d: Dictionary = s.view_for(seat).decision
	var op := _find(s, seat, action, id, target, effective, targets)
	if not _check(not op.is_empty(), "group %d: expected %s card %d target %d on seat %d in %s (waiting %d)" %
		[_cases,action,id,target,seat,d.get("kind", ""),s.waiting_seat()]):
		return false
	if d.kind in K.Gear.OPTIONS:
		_choices[d.kind] = true
	return _check(s.submit(seat,d.request_id,d.revision,op.id).ok, op.id)


func _close(s: K, at: int) -> bool:
	if not _act(s, at, "end"):
		return false
	while s.waiting_seat() == at:
		var d: Dictionary = s.view_for(at).decision
		if not _check(d.kind == "discard", "expected discard after ending turn") or not _act(s, at, "discard", int(d.options.back().card)):
			return false
	return true


func _equip_lap(s: K, equips: Array) -> bool:
	for at in [0,1,2,3]:
		for row: Array in equips:
			if int(row[0]) == at and not _act(s, at, "use", int(row[1]), at):
				return false
		if not _close(s, at):
			return false
	return true


func _audit(s: K) -> void:
	_check(s.audit_zones().is_empty() and Replay.validate_replay(s.replay_record()).ok, "card conservation and deterministic fixture")


func _check(result: bool, label: String) -> bool:
	if not result:
		_errors += 1
		push_error("MILITARY DECK: " + label)
	return result
