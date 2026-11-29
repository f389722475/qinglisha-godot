extends "res://tests/test_original_pc_country_wei_completion_rules.gd"
## One combined batch: standard Shu roster, exact public commands for its
## skill branches, then shuffled matches. No mutation of simulated state.

const VERSION := C.SHU
const PANG := "gz_32024"
const WOLONG := "gz_32025"
const LIUBEI := "gz_32015"
const GUANYU := "gz_32016"
const ZHUGE := "gz_32018"
const ZHAO := "gz_32019"
const MA := "gz_32020"
const YUE := "gz_32021"
const HUANG := "gz_32022"
const WEIYAN := "gz_32023"
const LIUSHAN := "gz_32026"
const MENG := "gz_32027"
const ZHU := "gz_32028"
const GAN := "gz_32029"
const RED_TAO := ["diamond", 8, "tao"]
const RED_SHA := ["heart", 5, "sha"]
const FIRE_SHA := ["diamond", 6, "sha", "fire"]
const CLUB_SHAN := ["club", 2, "shan"]
const GREEN := ["spade", 6, "qinggang"]
const CHAIN := ["club", 11, "tiesuo"]
const NANMAN := ["spade", 7, "nanman"]
const DUEL := ["spade", 1, "juedou"]
const FAN := ["diamond", 12, "zhuque"]
const HEART := ["heart", 5, "shan"]
const LOW := ["spade", 2, "sha"]
const HI := ["spade", 13, "sha"]


func _run() -> void:
	var roster := C.Practice.available(VERSION)
	var shu: Array = roster.filter(func(key: String) -> bool: return C.Practice.hero_for(key).camp == "shu")
	_ok(roster.size() == 37 and shu == range(32015, 32030).map(func(id: int) -> String: return "gz_%d" % id)
		and C.Practice.Shu.SPELLS.size() == 21 and C.Practice.available(C.WEI_COMPLETE).size() == 25,
		"all standard Shu and no contamination of v4")
	_ok(C.Practice.bond(ZHAO, LIUSHAN, VERSION) and C.Practice.bond(MENG, ZHU, VERSION)
		and C.Practice.bond(WOLONG, PANG, VERSION) and not C.Practice.valid_pair(MENG, ZHU, C.WEI_COMPLETE),
		"activation and native partner data are versioned")
	_weapon_and_distance()
	_tieqi(false)
	_tieqi(true)
	_liegong(false)
	_liegong(true)
	_longdan(false)
	_longdan(true)
	_wolong_and_chain()
	_rebirth()
	_gifts_and_empty_city()
	_star()
	_extra_turn()
	_nanman_regrow()
	_lieren()
	_shenzhi()
	for item: Array in [[[LIUBEI, ZHUGE], 1], [[GUANYU, MA], 8], [[ZHAO, HUANG], 16],
			[[PANG, WOLONG], 4], [[LIUSHAN, GAN], 5], [[MENG, ZHU], 11]]:
		_complete(item[0], int(item[1]))
	_ok(_completed == 6, "six full stock matches and deterministic replays")
	print("PC_SHU_RULES %s checks=%d errors=%d games=%d" % ["PASS" if _errors == 0 else "FAIL", _checks, _errors, _completed])
	quit(0 if _errors == 0 else 1)


func _board(pair: Array, first: int, hands: Dictionary = {}, hp: Array = [4, 4, 4, 4, 4, 4],
		top: Array = [], seat1: Array = ["gz_32030", "gz_32033"], fill: Array = SHAN) -> Kernel:
	var deck: Array = []
	for offset in 6:
		deck.append_array(hands.get((first + offset) % 6, [SHAN, SHAN, SHAN, SHAN]))
	deck.append_array(top)
	for _i in 100:
		deck.append(fill)
	var pairs := [pair, seat1, ["gz_32031", "gz_32035"], ["gz_32046", "gz_32049"],
		["gz_32002", "gz_32009"], ["gz_32010", "gz_32011"]]
	var result := Kernel.new()
	if not _ok(result.start_country_practice(77, pair[0], pair[1],
			{"first": first, "deck": deck, "gz_roster": pairs, "hp": hp}, VERSION), "Shu fixture configured"):
		return null
	return result


func _by_skill(k: Kernel, action: String, key: String, card := -2, target := -2) -> Dictionary:
	for o: Dictionary in _decision(k).get("options", []):
		if o.action == action and o.skill == key and (card == -2 or int(o.card) == card) and (target == -2 or int(o.target) == target):
			return o
	return {}


func _usually_pass(k: Kernel) -> bool:
	for _i in 50:
		var d := _decision(k)
		if d.is_empty() or d.kind not in ["counter", "wei_tiandu", "guicai", "pcgz_wushuang", "liuli", "shu_strike"]:
			return true
		if not _do(k, "pass"):
			return false
	return _ok(false, "answer chain settled within bound")


func _weapon_and_distance() -> void:
	var k := _board([GUANYU, MA], 0, {0: [RED_TAO, HEART, FIRE_SHA, SHA]})
	if k == null or not _until(k, 0, "play"):
		return
	_ok(not _by_skill(k, "use", "wusheng", 0, 3).is_empty() and _op(k, "use", 2, 3, "sha").is_empty()
		and k.view_for(2).players[0].gz_revealed == 0, "diamond conversion bypasses range but hidden MaShu does not affect distance")
	if not _send(k, _by_skill(k, "pcgz_prelight", "mashu")):
		return
	_ok(k._distance(0, 2) == 1 and k._distance(2, 0) == 2 and not _op(k, "use", 2, 3, "sha").is_empty(),
		"MaShu is an outbound distance modifier, not extra reach")
	if not _send(k, _by_skill(k, "pcgz_prelight", "wusheng")):
		return
	var normal := _by_skill(k, "use", "wusheng", 2, 3)
	var elemental := _by_skill(k, "use", "", 2, 3)
	_ok(not normal.is_empty() and not normal.has("nature") and elemental.get("nature") == "fire", "natural diamond Sha keeps fire; WuSheng creates plain Sha")
	if not _send(k, normal) or not _usually_pass(k):
		return
	_ok(not _event(k, "use", {"actor": 0, "target": 3, "card": "sha", "virtual": true}).is_empty(), "long range Sha resolved as declared")


func _tieqi(pay: bool) -> void:
	var k := _board([MA, WEIYAN], 1, {0: [SHA, HEART, HEART, HEART]}, [4, 3, 4, 4, 4, 4],
		[], [ZHUGE, YUE], RED_TAO)
	if k == null or not _do(k, "gz_both") or not _until(k, 0, "play") or not _do(k, "use", 1, 20, "sha"):
		return
	if not _send(k, _by_skill(k, "invoke", "tieqi")):
		return
	var chosen: Dictionary = _decision(k).options[0]
	if not _ok(_decision(k).kind == "shu_tieqi_slot" and int(chosen.slot) == 1
			and not _event(k, "judge", {"actor": 0, "effect": "tieqi"}).is_empty(), "real judgment precedes slot seal"):
		return
	if not _send(k, chosen):
		return
	_ok(_decision(k).kind == "shu_tieqi_pay" and _decision(k).suit == "diamond" and int(k.view_for(4).players[1].shu_sealed) == 1
		and not k._has_skill(1, "guanxing") and k._has_skill(1, "kongcheng") and k._has_skill(1, "jizhi"), "only selected revealed slot loses non-locked skills")
	if not _send(k, _op(k, "discard") if pay else _op(k, "pass")):
		return
	if pay:
		if not _ok(_decision(k).kind == "dodge" and k._players[1].hp == 3, "pay exactly one matching suit to reopen dodge"):
			return
		if not _do(k, "respond", -1, -2, "shan"):
			return
	else:
		_ok(k._players[1].hp == 2 and _decision(k).kind != "dodge", "unpaid Tieqi forbids Shan")
	if not _until(k, 2, "play"):
		return
	_ok(k._has_skill(1, "guanxing") and not k.view_for(2).players[1].has("shu_sealed"), "seal removed at original turn end")


func _liegong(overlap: bool) -> void:
	var k := _board([HUANG, WEIYAN], 0, {0: [FAN, FIRE_SHA, HEART, HEART]}, [2, 4, 4, 4, 4, 4])
	if k == null or not _until(k, 0, "play"):
		return
	var target := 3 if overlap else 1
	if (overlap and not _do(k, "use", 0, 0, "zhuque")) or not _do(k, "use", target, 1, "sha"):
		return
	if not _ok(_decision(k).kind == "shu_strike" and bool(_decision(k).charged) == overlap, "LieGong flag follows target hand / own HP and attack range"):
		return
	if not _send(k, _by_skill(k, "invoke", "liegong")):
		return
	_ok(not _event(k, "damage", {"actor": 0, "target": target, "card": "sha", "amount": 2 if overlap else 1}).is_empty(),
		"LieGong disallows response and adds damage only under the overlap interpretation")


func _longdan(defense: bool) -> void:
	var k := _board([ZHAO, WEIYAN], 1 if defense else 0, {0: [SHA, HEART, HEART, HEART],
		1: [SHA, HEART, HEART, HEART]}, [4, 4, 2, 4, 4, 4])
	if k == null or not _until(k, 1 if defense else 0, "play"):
		return
	if defense:
		if not _do(k, "use", 0, 0, "sha") or not _send(k, _by_skill(k, "respond", "longdan", 20)):
			return
	else:
		if not _send(k, _by_skill(k, "use", "longdan", 1, 1)) or not _do(k, "respond", -1, 5, "shan"):
			return
	var d := _decision(k)
	_ok(d.kind == ("shu_longdan_heal" if defense else "shu_longdan_hurt")
		and _op(k, "shu_target", 0).is_empty() == defense and _op(k, "shu_target", 1).is_empty(),
		"native damage selector excludes the original target; heal excludes both original parties")
	if not _do(k, "shu_target", 2):
		return
	_ok(int(k._players[2].hp) == (3 if defense else 1) and k._players[0].hp == 4 and k._players[1].hp == 4,
		"proper Longdan target and damage/heal source")


func _wolong_and_chain() -> void:
	var k := _board([PANG, WOLONG], 0, {0: [CLUB_SHAN, HEART, LOW, HEART], 1: [SHA, HEART, HEART, HEART]})
	if k == null or not _until(k, 0, "play"):
		return
	if not _send(k, _by_skill(k, "recast", "lianhuan", 0)) or not _send(k, _by_skill(k, "use", "huoji", 1, 1)):
		return
	if not _ok(_decision(k).kind == "counter" and not _by_skill(k, "respond", "kanpo", 2).is_empty()
			and k._players[0].gz_revealed == 3, "Lianhuan recasts and Huoji/Kanpo share the ordinary trick and counter pipeline"):
		return
	if not _send(k, _by_skill(k, "respond", "kanpo", 2)):
		return
	if not _ok(not _event(k, "nullified", {"card": "huogong"}).is_empty()
			and not _event(k, "respond", {"actor": 0, "card": "wuxie", "virtual": true}).is_empty(), "black hand card negates trick as material"):
		return
	if not _until(k, 1, "play") or not _do(k, "use", 0, 4, "sha") or not _send(k, _by_skill(k, "armor", "bazhen")):
		return
	_ok(k._players[0].armor < 0 and k._players[0].hp == 3 and not _event(k, "judge", {"actor": 0, "effect": "bagua", "red": true}).is_empty(),
		"virtual Bagua uses a real red judgment, no equipment fabricated")


func _rebirth() -> void:
	var k := _board([PANG, WOLONG], 1, {1: [GREEN, LEBU, SHA, CHAIN]}, [1, 4, 4, 4, 4, 4])
	if k == null or not _until(k, 1, "play") or not _do(k, "use", 1, 0, "qinggang") or not _do(k, "use", 0, 1, "lebu"):
		return
	if not _usually_pass(k) or not _do(k, "use", 0, 3, "tiesuo") or not _usually_pass(k) or not _do(k, "use", 0, 2, "sha"):
		return
	if not _ok(_decision(k).kind == "dodge" and _by_skill(k, "armor", "bazhen").is_empty(), "Qinggang ignores Bazhen"):
		return
	if not _do(k, "pass") or not _ok(_decision(k).kind == "shu_niepan", "dying with chain and judgment offers limited rebirth"):
		return
	var formerly: Array = k._players[0].hand.duplicate()
	if not _do(k, "invoke"):
		return
	var p: Dictionary = k._players[0]
	_ok(p.hp == 3 and not p.linked and p.judgment.is_empty() and p.hand.size() == 3 and p.shu_revived
		and formerly.all(func(id: int) -> bool: return id in k._discard) and 1 in k._discard, "Niepan discards owned zones and restores once without death")


func _gifts_and_empty_city() -> void:
	var k := _board([LIUBEI, PANG], 1, {0: [SHA, HEART, HEART, HEART], 1: [BOX, BOX, BOX, BOX]}, [2, 3, 4, 4, 4, 4],
		[BOX, BOX], [ZHUGE, WOLONG])
	if k == null or not _do(k, "gz_both") or not _until(k, 1, "play"):
		return
	for id in [0, 1, 2, 3, 24, 25]:
		if not _do(k, "use", 1, id, "zhuge"):
			return
	if not _until(k, 0, "play") or not _do(k, "shu_rende") or not _do(k, "shu_target", 1):
		return
	if not _do(k, "select", -1, 20) or not _do(k, "select", -1, 21):
		return
	_ok(k.view_for(1).decision.is_empty() and k._players[0].hand.size() == 6, "only the giver sees the draft")
	if not _do(k, "shu_commit"):
		return
	_ok(k.view_for(2).players[1].shu_kongcheng == 2 and k._players[1].hand.is_empty()
		and not _event(k, "shu_stashed", {"actor": 1, "amount": 2}).has("cards"), "explicit gifts stashed without publishing faces")
	if not _do(k, "shu_basic", 0, -1, "tao"):
		return
	_ok(k._players[0].hp == 3 and not _event(k, "use", {"actor": 0, "virtual": true, "skill_form": "rende", "card": "tao"}).is_empty(),
		"second given card grants a virtual basic without fake suit or rank")
	if not _do(k, "shu_rende"):
		return
	_ok(_op(k, "shu_target", 1).is_empty(), "same Rende recipient cannot be selected twice in this play phase")
	if not _do(k, "pass") or not _until(k, 1, "play"):
		return
	_ok(k._players[1].hand.has(20) and k._players[1].hand.has(21) and not k.view_for(0).players[1].has("shu_kongcheng"), "Kongcheng releases stored cards on owner's normal draw")
	var guard := _board([ZHUGE, WOLONG], 0, {0: [BOX, BOX, BOX, BOX], 1: [SHA, DUEL, HEART, HEART]}, [3, 4, 4, 4, 4, 4], [BOX, BOX])
	if guard == null or not _do(guard, "gz_both") or not _until(guard, 0, "play"):
		return
	for id in [0, 1, 2, 3, 24, 25]:
		if not _do(guard, "use", 0, id, "zhuge"):
			return
	if not _until(guard, 1, "play") or not _do(guard, "use", 0, 4, "sha") or not _do(guard, "use", 0, 5, "juedou"):
		return
	for type in ["sha", "juedou"]:
		_ok(not _event(guard, "card_ineffective", {"target": 0, "card": type, "skill": "kongcheng"}).is_empty(), "Kongcheng cancels " + type)


func _star() -> void:
	var k := _board([ZHUGE, WEIYAN], 0, {}, [3, 4, 4, 4, 4, 4], [SHA, HEART, RED_TAO, CHAIN, GREEN])
	if k == null or not _do(k, "pass") or not _do(k, "invoke"):
		return
	var d := _decision(k)
	var reserved: Array = d.options.filter(func(o: Dictionary) -> bool: return o.action == "shu_star_top")
	if not _ok(d.kind == "shu_stargaze" and reserved.size() == 5 and k.view_for(1).decision.is_empty()
			and k.view_for(1).public_ordering_ids.is_empty(), "Guanxing top five are private and physically reserved"):
		return
	var before := k.fingerprint()
	_ok(not k.submit(1, d.request_id, d.revision, reserved[2].id).ok and k.fingerprint() == before, "foreign seat cannot reorder hidden deck")
	if not _send(k, reserved[2]) or not _send(k, reserved[0]) or not _do(k, "shu_star_done"):
		return
	_ok(k._players[0].hand.slice(-2) == [26, 24] and k._deck.slice(-3) == [25, 27, 28],
		"chosen top/bottom order is used by the next real draw")


func _extra_turn() -> void:
	var k := _board([LIUSHAN, WEIYAN], 0, {1: [SHA, HEART, HEART, HEART]})
	if k == null or not _do(k, "gz_both") or not _until(k, 0, "play") or not _do(k, "shu_fangquan"):
		return
	if not _until(k, 0, "shu_fangquan_pay") or not _do(k, "discard") or not _do(k, "shu_target", 3):
		return
	if not _until(k, 3, "play"):
		return
	_ok(k._active == 3 and k._turn == 2 and k._round == 1, "granted turn runs before the normal seat without adding a new round")
	if not _until(k, 1, "play"):
		return
	_ok(k._active == 1 and k._turn == 3 and k._round == 1, "normal rotation resumes from the original active seat")
	if not _do(k, "use", 0, 4, "sha") or not _ok(_decision(k).kind == "shu_xiangle_pay", "Xiangle asks the caster for a basic card"):
		return
	var before: int = k._players[0].hp
	if not _do(k, "pass"):
		return
	_ok(k._players[0].hp == before and not _event(k, "card_ineffective", {"target": 0, "skill": "xiangle"}).is_empty(), "unpaid Xiangle cancels Sha before dodge")


func _nanman_regrow() -> void:
	var k := _board([MENG, ZHU], 0, {1: [NANMAN, HEART, HEART, HEART]}, [2, 4, 4, 4, 4, 4], [HEART, CHAIN])
	if k == null or not _do(k, "gz_both") or not _until(k, 0, "shu_zaiqi") or not _do(k, "invoke"):
		return
	_ok(k._players[0].hp == 3 and 24 in k._discard and 25 in k._players[0].hand and k._players[0].hand.size() == 5,
		"Zaiqi replaces draw, discards hearts for HP and keeps nonhearts")
	if not _until(k, 1, "play") or not _do(k, "use", 1, 4, "nanman") or not _until(k, 1, "play"):
		return
	_ok(4 in k._players[0].hand and not _event(k, "skill_taken", {"actor": 0, "skill": "juxiang"}).is_empty()
		and not _event(k, "damage", {"actor": 0, "target": 2, "card": "nanman"}).is_empty()
		and _event(k, "damage", {"target": 0, "card": "nanman"}).is_empty(), "Huoshou replaces only damage source; Juxiang takes the finished physical Nanman")


func _lieren() -> void:
	var k := _board([ZHU, YUE], 0, {0: [SHA, HI, HEART, HEART], 1: [LOW, LOW, LOW, LOW]},
		[3, 4, 4, 4, 4, 4], [], ["gz_32030", "gz_32033"], LOW)
	if k == null or not _until(k, 0, "play") or not _do(k, "use", 1, 0, "sha"):
		return
	if not _ok(_decision(k).kind == "shu_lieren_first", "shaft hit initiates private comparison"):
		return
	if not _do(k, "wei_pindian_lock", -1, 1):
		return
	_ok(_decision(k).kind == "shu_lieren_second" and k.view_for(2).pindian.locked and not k.view_for(2).pindian.has("first")
		and k._players[0].hand.has(1) and _event(k, "shu_pindian", {}).is_empty(), "first pledge remains private and in hand until second commits")
	if not _do(k, "wei_pindian_lock", -1, 4) or not _do(k, "hidden"):
		return
	_ok(1 in k._discard and 4 in k._discard and not _event(k, "shu_pindian", {"winner": 0}).is_empty()
		and not _event(k, "skill_taken", {"actor": 0, "target": 1, "skill": "lieren", "zone": "hand"}).has("shown"),
		"Lieren wins, reveals both stake faces, but not the third stolen face")


func _shenzhi() -> void:
	var k := _board([GAN, YUE], 1, {}, [2, 3, 4, 4, 4, 4], [], [ZHUGE, WEIYAN])
	if k == null or not _do(k, "gz_both") or not _until(k, 0, "shu_shenzhi"):
		return
	var before: int = k._players[1].hand.size()
	if not _do(k, "invoke"):
		return
	var d := _decision(k)
	if not _ok(d.kind == "shu_shushen" and int(d.amount) == 2 and k._players[0].hp == 3
			and _op(k, "shu_target", 2).is_empty(), "Shenzhi gives distinct multi-loss and recovered-HP windows to revealed allies only"):
		return
	if not _do(k, "shu_target", 1) or not _do(k, "shu_target", 1):
		return
	_ok(k._players[1].hand.size() == before + 2 and k._players[0].hand.size() == 2, "two ShuShen draws, then normal own draw")


func _complete(pair: Array, seed: int) -> void:
	var k := Kernel.new()
	if not _ok(k.start_country_practice(seed, pair[0], pair[1], {}, VERSION), "seeded standard Shu at full native deck"):
		return
	for _i in 750:
		if k.finished():
			break
		var v := k.view_for(k.waiting_seat())
		if not _send(k, AI.pick(v)):
			return
	var rec := k.replay_record()
	var check := Replay.validate_replay(rec, false)
	if _ok(k.finished() and check.ok and check.hash == k.fingerprint() and rec.ruleset == VERSION,
			"the entire match replays exactly: %s seed %d" % [str(pair), seed]):
		_completed += 1
		print("SHU_MATCH seed=%d pair=%s commands=%d hash=%s" % [seed, str(pair), rec.commands.size(), rec.hash])
