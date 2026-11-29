extends "res://tests/test_original_pc_country_shu_rules.gd"
## Exercise the standard Wu tranche through published decisions, then run the
## unmodified deck and verify deterministic replays. No test-only state writes.
const V6 := C.WU
const MENG_WU := "gz_32032"
const ZHOU := "gz_32034"
const LU := "gz_32036"
const SUN := "gz_32037"
const JIAN := "gz_32038"
const QIAO := "gz_32039"
const SHICI := "gz_32040"
const TAI := "gz_32041"
const SU := "gz_32042"
const ZHANG_WU := "gz_32043"
const DING := "gz_32044"
const GAN_WU := "gz_32031"
const DAQIAO := "gz_32035"
const HUANGGAI := "gz_32033"
const SUNQUAN := "gz_32030"
const EXTRA_DRAW := ["heart", 7, "wuzhong"]
const SHAN_SPADE := ["spade", 8, "shan"]
const HEART_RANK7 := ["heart", 7, "shan"]


func _run() -> void:
	var roster := C.Practice.available(V6)
	var wu: Array = roster.filter(func(key: String) -> bool: return C.Practice.hero_for(key).camp == "wu")
	_ok(roster.size() == 48 and wu == range(32030, 32045).map(func(id: int) -> String: return "gz_%d" % id)
		and C.Practice.Wu.SPELLS.size() == 20 and C.Practice.available(C.SHU).size() == 37
		and not C.Practice.valid_pair(SUNQUAN, TAI, C.SHU), "complete standard Wu slice; v5 deals no added general")
	_ok(C.Practice.bond(ZHOU, QIAO, V6) and C.Practice.bond(SUNQUAN, TAI, V6)
		and not C.Practice.valid_pair(HUANGGAI, "gz_32149", V6), "canonical pair and no supplemental IDs")
	_usage_and_field()
	_fanjian()
	_qianxun_dushi()
	_tianxiang(false)
	_tianxiang(true)
	_hongyan_judgment()
	_tianyi(false)
	_tianyi(true)
	_buqu()
	_fenji()
	_haoshi_dimeng()
	_yinghun_zhijian_guzheng()
	for pair: Array in [[MENG_WU, ZHOU], [LU, QIAO], [SUN, JIAN], [SHICI, DING], [TAI, ZHANG_WU], [SU, SUNQUAN]]:
		_full(pair, _completed + 2)
	_ok(_completed == 6, "six full stock-deck games replayed")
	print("PC_WU_RULES %s checks=%d errors=%d games=%d" % ["PASS" if _errors == 0 else "FAIL", _checks, _errors, _completed])
	quit(0 if _errors == 0 else 1)


func _wu_board(pair: Array, first := 0, hands: Dictionary = {}, hp: Array = [4, 4, 4, 4, 4, 4],
		top: Array = [], seat1: Array = [ZHUGE, WEIYAN], fill: Array = SHAN) -> Kernel:
	var deck: Array = []
	for offset in 6:
		deck.append_array(hands.get((first + offset) % 6, [SHAN, SHAN, SHAN, SHAN]))
	deck.append_array(top)
	for _i in 100:
		deck.append(fill)
	var pairs := [pair, seat1, [LIUBEI, MA], ["gz_32046", "gz_32049"], ["gz_32002", "gz_32009"], ["gz_32010", "gz_32011"]]
	var result := Kernel.new()
	if not _ok(result.start_country_practice(82, pair[0], pair[1],
			{"first": first, "deck": deck, "gz_roster": pairs, "hp": hp}, V6), "Wu fixture configured"):
		return null
	return result


func _prepare_open(k: Kernel, seat := 0) -> bool:
	return k != null and _ok(_decision(k).kind == "gz_reveal" and k.waiting_seat() == seat, "opening reveal") and _do(k, "gz_both")


func _usage_and_field() -> void:
	var k := _wu_board([MENG_WU, ZHOU], 0, {0: [GREEN, EXTRA_DRAW, SHA, HEART]}, [2, 4, 4, 4, 4, 4])
	if not _prepare_open(k) or not _until(k, 0, "play"):
		return
	_ok(k._players[0].hand.size() == 7 and k.view_for(0).players[0].hand_limit == 7,
		"Yingzi adds exactly one card and uses max HP; Keji initially adds four")
	if not _do(k, "use", 0, 0, "qinggang") or not _do(k, "use", 0, 1, "wuzhong") or not _do(k, "use", 1, 2, "sha"):
		return
	_ok(k.view_for(0).players[0].hand_limit == 3 and k._wu.turn.classes.size() == 3 and k._wu.turn.suits.size() == 2,
		"two colors disable Keji, but three classes enable Mouduan even without four suits")
	if not _until(k, 0, "wu_mouduan_first") or not _do(k, "wu_target", 0) or not _do(k, "wu_target", 2):
		return
	if not _do(k, "wei_move_field", 2, 0):
		return
	_ok(k._players[0].weapon < 0 and k._players[2].weapon == 0
		and not _event(k, "wu_field_moved", {"actor": 0, "skill": "mouduan"}).is_empty(), "Mouduan moves the existing card once")


func _fanjian() -> void:
	var k := _wu_board([ZHOU, SUN], 1,
		{0: [LOW, HEART, GREEN, BOX], 1: [LOW, HEART, GREEN, BOX]}, [2, 2, 4, 4, 4, 4], [], [SUNQUAN, DAQIAO])
	if not _prepare_open(k, 1) or not _until(k, 1, "play") or not _do(k, "use", 1, 2, "qinggang"):
		return
	if not _until(k, 0, "play") or not _do(k, "wu_fanjian") or not _do(k, "select", -1, 20) or not _do(k, "wu_target", 1):
		return
	if not _ok(_decision(k).kind == "wu_fanjian_effect" and 20 in k._players[1].hand
			and _decision(k).suit == "spade", "Fanjian first gives a public printed card, then asks the receiver"):
		return
	if not _do(k, "wu_fanjian_show"):
		return
	_ok(20 in k._discard and 2 in k._discard and k._players[1].hp == 2
		and _event(k, "wu_public_show", {"actor": 1}).cards.size() >= 1, "show branch discards matching hand and equipment, not HP")
	if not _do(k, "wu_jieyin") or not _do(k, "wu_target", 1) or not _do(k, "select", -1, 21):
		return
	var second: Array = _decision(k).options.filter(func(op: Dictionary) -> bool: return op.action == "select" and int(op.card) != 21)
	if not _send(k, second[0]) or not _do(k, "wu_commit"):
		return
	_ok(k._players[0].hp == 3 and k._players[1].hp == 3, "Jieyin pays two hand cards and heals both")
	# A separate Sun fixture proves a replaced weapon, not simply a played
	# card from hand, creates the Xiaoji window.
	var m := _wu_board([SUN, DAQIAO], 0, {0: [GREEN, BOX, HEART, HEART]})
	if m == null or not _until(m, 0, "play") or not _do(m, "use", 0, 0, "qinggang"):
		return
	_ok(_decision(m).kind == "play", "equipping from hand alone does not trigger Xiaoji")
	if not _do(m, "use", 0, 1, "zhuge") or not _ok(_decision(m).kind == "wu_xiaoji", "leaving equipped slot triggers Xiaoji"):
		return
	var cards: int = m._players[0].hand.size()
	if _do(m, "invoke"):
		_ok(m._players[0].hand.size() == cards + 2 and m._players[0].weapon == 1, "replacement preserves the new weapon while Xiaoji draws two")


func _qianxun_dushi() -> void:
	var k := _wu_board([LU, SUNQUAN], 1, {1: [LEBU, LEBU, LEBU, LEBU]})
	if k == null or not _until(k, 1, "play") or not _do(k, "use", 0, 0, "lebu"):
		return
	if not _ok(_decision(k).kind == "wu_qianxun" and k.view_for(2).players[0].gz_revealed == 0, "hidden Qianxun invocation is private"):
		return
	if not _do(k, "invoke") or not _do(k, "use", 0, 1, "lebu") or not _do(k, "use", 0, 2, "lebu"):
		return
	if not _do(k, "use", 0, 3, "lebu"):
		return
	_ok(k._players[0].wu_jie == [0, 1, 2] and k._players[0].judgment.size() == 1 and int(k._players[0].judgment[0].id) == 3,
		"three separate real materials moved; cap shuts off immunity without discarding the fourth")
	if not _until(k, 0, "play") or not _do(k, "wu_dushi_fire"):
		return
	if not _do(k, "wu_basic", 1, -1, "sha"):
		return
	_ok([0, 1, 2].all(func(id: int) -> bool: return id in k._discard)
		and k._players[0].get("wu_jie", []).is_empty()
		and not _event(k, "use", {"actor": 0, "nature": "fire", "skill_form": "dushi", "virtual": true}).is_empty(),
		"Dushi consumes all three and takes the real fire Sha path without fabricating material")
	var alt := _wu_board([LU, SUNQUAN], 0)
	if alt != null and _until(alt, 0, "play") and _send(alt, _by_skill(alt, "use", "dushi", 0, 0)):
		_ok(not _event(alt, "use", {"actor": 0, "card": "gz_yiyi", "virtual": true}).is_empty() and alt._wu.turn.dushi,
			"the alternative red-hand branch uses real Yiyi and consumes the same once-per-phase use")


func _tianxiang(lose: bool) -> void:
	var k := _wu_board([QIAO, GAN_WU], 1, {0: [LOW, HI, LOW, LOW], 1: [SHA, SHA, SHA, SHA]},
		[3, 4, 2, 4, 4, 4], [], [ZHUGE, WEIYAN], LOW)
	if k == null or not _until(k, 1, "play") or not _do(k, "use", 0, 0, "sha"):
		return
	if not _ok(_decision(k).kind == "wu_tianxiang_pay" and not _op(k, "select", -1, 20).is_empty(), "Hongyan allows red-heart Tianxiang cost from printed spade"):
		return
	if not _do(k, "select", -1, 20) or not _do(k, "wu_target", 2) or not _do(k, "wu_tian_lose" if lose else "wu_tian_hurt"):
		return
	_ok(k._players[0].hp == 3 and k._players[2].hp == 1 and _event(k, "damage", {"target": 0}).is_empty(),
		"old damage packet prevented, exactly one point to recipient")
	if not _until(k, 1, "play"):
		return
	if lose:
		_ok(20 in k._players[2].hand and _event(k, "damage", {"target": 2}).is_empty()
			and not _event(k, "hp_loss", {"target": 2, "card": "tianxiang"}).is_empty(), "loss branch grants cost card but is not damage")
	else:
		var p: Dictionary = k._players[2]
		_ok(20 in k._discard and p.hand.size() == 4 + int(p.max_hp) - int(p.hp)
			and not _event(k, "damage", {"actor": 1, "target": 2, "card": "tianxiang"}).is_empty(), "damage branch keeps old source and draws lost HP")
	if _until(k, 0, "play"):
		_ok(_by_skill(k, "use", "qixi").is_empty(), "Hongyan spades are no longer black Qixi material")


func _hongyan_judgment() -> void:
	var k := _wu_board([QIAO, GAN_WU], 1, {1: [LEBU, LOW, LOW, LOW]}, [3, 4, 4, 4, 4, 4], [], [ZHUGE, WEIYAN], LOW)
	if k == null or not _until(k, 1, "play") or not _do(k, "use", 0, 0, "lebu") or not _until(k, 0, "wu_hongyan"):
		return
	if not _do(k, "invoke"):
		return
	var event := _event(k, "judge", {"actor": 0, "effect": "lebu"})
	_ok(not event.is_empty() and event.shown.printed_suit == "spade" and event.shown.suit == "heart" and not event.effective,
		"Hongyan affects the real final judgment, not the printed suit or physical ID")


func _tianyi(win: bool) -> void:
	var k := _wu_board([SHICI, DING], 0,
		{0: [HI, LOW if not win else SHA, SHA, SHA], 1: [LOW, HEART, HEART, HEART]})
	if k == null or not _until(k, 0, "wu_fenxun") or not _do(k, "wu_target", 3):
		return
	_ok(k._distance(0, 3) == 1 and k._distance(3, 0) == 3, "Fenxun sets exactly one directed seat distance")
	if not _do(k, "wu_tianyi") or not _do(k, "wu_target", 1) or not _do(k, "wei_pindian_lock", -1, 0 if win else 1):
		return
	_ok(k.view_for(2).pindian.locked and k._players[0].hand.size() == 6
		and _event(k, "wu_pindian", {}).is_empty(), "first pledge not committed publicly before second")
	if not _do(k, "wei_pindian_lock", -1, 4 if win else 5):
		return
	if not win:
		_ok(_op(k, "use", -2, -2, "sha").is_empty(), "loss prohibits use of Sha in the phase")
		return
	var pairs: Array = _decision(k).options.filter(func(op: Dictionary) -> bool:
		return op.effective == "sha" and int(op.card) == 1 and op.get("targets", []) == [2, 4])
	if not _ok(pairs.size() == 1, "Tianyi offers two remote original targets"):
		return
	if not _send(k, pairs[0]) or not _ok(_decision(k).kind == "wu_duanbing" and _op(k, "wu_target", 3).has("skill")
			and _op(k, "wu_target", 2).is_empty(), "Duanbing appends only a fresh adjacent target"):
		return
	if not _do(k, "wu_target", 3) or not _until(k, 0, "play"):
		return
	_ok(not _op(k, "use", 4, 2, "sha").is_empty() and not _event(k, "wu_sha_extra", {"target": 3}).is_empty(),
		"Tianyi supplies second Sha quota independently of the Duanbing target")


func _buqu() -> void:
	var k := _wu_board([TAI, SUNQUAN], 1, {0: [LOW, LOW, LOW, LOW], 1: [BOX, SHA, SHA, SHA]}, [1, 4, 4, 4, 4, 4],
		[LOW, LOW, HEART_RANK7, HEART_RANK7], [ZHUGE, WEIYAN], LOW)
	if k == null or not _until(k, 1, "play") or not _do(k, "use", 1, 0, "zhuge") or not _do(k, "use", 0, 1, "sha"):
		return
	if not _ok(_decision(k).kind == "wu_buqu", "first dying offers Buqu before death") or not _do(k, "invoke"):
		return
	_ok(k._players[0].hp == 1 and k._players[0].wu_chuang == [26] and k.view_for(2).players[0].wu_chuang[0].rank == 7, "unique rank restores HP and stays as public wound")
	if _until(k, 1, "play") and _do(k, "use", 0, 2, "sha"):
		_ok(not k._players[0].alive and 26 in k._discard and 27 in k._discard
			and not _event(k, "wu_buqu_check", {"actor": 0, "unique": false}).is_empty(), "duplicate fails and death clears the old public wound")


func _fenji() -> void:
	var k := _wu_board([TAI, SUNQUAN], 1, {1: [BOX, BOX, BOX, BOX]}, [3, 4, 4, 4, 4, 4], [BOX, BOX])
	if k == null or not _until(k, 1, "play"):
		return
	for id in [0, 1, 2, 3, 24, 25]:
		if not _do(k, "use", 1, id, "zhuge"):
			return
	if not _do(k, "end") or not _ok(_decision(k).kind == "wu_fenji" and k.waiting_seat() == 0, "empty other turn opens Fenji"):
		return
	if _do(k, "invoke"):
		_ok(k._players[0].hp == 2 and k._players[1].hand.size() == 2
			and not _event(k, "hp_loss", {"actor": 0, "card": "fenji"}).is_empty(), "Fenji draws first, then suffers HP loss")


func _haoshi_dimeng() -> void:
	var k := _wu_board([SU, SUNQUAN])
	if k == null or not _until(k, 0, "wu_haoshi") or not _do(k, "invoke"):
		return
	if not _ok(_decision(k).kind == "wu_haoshi_peer" and k._players[0].hand.size() == 8, "Haoshi draws four total, then selects a minimum-hand receiver"):
		return
	if not _do(k, "wu_target", 1):
		return
	for id in [0, 1, 2, 3]:
		if not _do(k, "select", -1, id):
			return
	_ok(k.view_for(1).decision.is_empty() and k._players[1].hand.size() == 4, "gift draft remains private with original hand sizes")
	if not _do(k, "wu_commit") or not _do(k, "wu_dimeng") or not _do(k, "wu_target", 1) or not _do(k, "wu_target", 2):
		return
	if not _ok(_decision(k).amount == 4, "Dimeng cost is actual hand-count difference"):
		return
	var left: Array = k._players[1].hand.duplicate()
	var right: Array = k._players[2].hand.duplicate()
	var costs: Array = k._players[0].hand.duplicate()
	for id: int in costs:
		if not _do(k, "select", -1, id):
			return
	if _do(k, "wu_commit"):
		_ok(k._players[1].hand == right and k._players[2].hand == left and k._players[0].hand.is_empty()
			and not _event(k, "wu_hand_swap", {"actor": 0}).has("cards"), "Dimeng transfers both whole hands without publishing card identities")


func _yinghun_zhijian_guzheng() -> void:
	var k := _wu_board([JIAN, ZHANG_WU], 0, {0: [GREEN, HEART, HEART, HEART]}, [2, 4, 4, 4, 4, 4])
	if k == null or not _until(k, 0, "wu_yinghun_peer") or not _do(k, "wu_target", 1) or not _do(k, "wu_yinghun_draw"):
		return
	if not _do(k, "select", -1, 4) or not _do(k, "wu_commit") or not _until(k, 0, "play"):
		return
	_ok(k._players[1].hand.size() == 5 and 4 in k._discard, "Yinghun drew lost HP then committed a single discard")
	if not _do(k, "wu_zhijian") or not _do(k, "select", -1, 0) or not _do(k, "wu_target", 1):
		return
	_ok(k._players[1].weapon == 0 and _event(k, "use", {"actor": 0, "card": "qinggang"}).is_empty()
		and not _event(k, "wu_place_equip", {"actor": 0, "target": 1}).is_empty(), "Zhijian places native equipment and does not use a card")
	if not _until(k, 1, "play") or not _do(k, "end"):
		return
	if not _until(k, 0, "wu_guzheng_return"):
		return
	var opts: Array = _decision(k).options.filter(func(op: Dictionary) -> bool: return op.action == "wu_public")
	var given := int(opts[0].face.id)
	var old: int = k._players[0].hand.size()
	if not _ok(opts.size() >= 2 and given != 4, "Guzheng pools only that discard phase") or not _send(k, opts[0]):
		return
	if _do(k, "invoke"):
		_ok(given in k._players[1].hand and k._players[0].hand.size() == old + opts.size() - 1,
			"chosen discard returned and other same-phase discards acquired")


func _full(pair: Array, seed: int) -> void:
	var k := Kernel.new()
	if not _ok(k.start_country_practice(seed, pair[0], pair[1], {}, V6), "v6 stock deck"):
		return
	for _i in 1000:
		if k.finished() or k.waiting_seat() < 0:
			break
		var v := k.view_for(k.waiting_seat())
		if not _send(k, AI.pick(v)):
			return
	var rec := k.replay_record()
	var verify := Replay.validate_replay(rec, false)
	if _ok(k.finished() and verify.ok and verify.hash == k.fingerprint() and rec.ruleset == V6,
			"complete stock replay: %s seed=%d" % [str(pair), seed]):
		_completed += 1
		print("WU_MATCH seed=%d pair=%s commands=%d hash=%s" % [seed, str(pair), rec.commands.size(), rec.hash])
