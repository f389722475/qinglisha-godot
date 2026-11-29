extends "res://tests/test_original_pc_native_hero_batch02_shi.gd"

const FU := "pc_native_fuji_start"
const DAO := "pc_native_daozhuan"
const JIAN := "pc_native_jianji"
const RUN := "pc_native_runwei"


func _run() -> void:
	_bingshi_directed()
	print("PC_HERO_BATCH02_BINGSHI %s checks=%d" % ["PASS" if _failures == 0 else "FAIL", _checks])
	if _failures == 0 and "--stock" in OS.get_cmdline_user_args():
		_batch02_stock()
	quit(int(_failures > 0))


func _bingshi_directed() -> void:
	_directed()
	_frozen_batch02()
	_frozen_roster_and_guhuo()
	_qizhi_and_jinqu()
	_kongsheng_and_liangyin()
	_kongsheng_off_turn()
	_jie_juzhan()
	_roster_and_taishici()
	_dongzhao()
	_lougui()
	_pangxi()
	_chendao()
	_sunshao()
	_xiahoushang()
	_wangchang()
	_ok(Roster.roster(Roster.REVISION_B2_V5).size() == 147 and [825, 835, 837, 840].all(func(id: int) -> bool:
		return Roster.roster(Roster.REVISION_B2_V5).has(Roster.key(id)) and not Roster.roster(Roster.REVISION_B2_V4).has(Roster.key(id))),
		"all four executable profiles are append-only, not injected into frozen doc81")
	_fuji()
	_fuji_ai_no_reopen()
	_daozhuan()
	_haokua()
	_zhongao()
	_jianji()
	_yuanmo()
	_runwei()
	_shuanghuai()


func _pick(s: K, action: String, fields: Dictionary) -> bool:
	var d := _d(s)
	for op: Dictionary in d.get("options", []):
		if op.action == action and fields.keys().all(func(k: String) -> bool: return op.get(k) == fields[k]):
			return _ok(s.submit(int(d.actor), int(d.request_id), int(d.revision), String(op.id)).ok and s.audit_zones().is_empty(),
				"%s fields %s through %s" % [action, fields, d.get("stage", d.get("kind"))])
	return _ok(false, "Missing %s %s at %s" % [action, fields, d.get("stage", d.get("kind"))])


func _fuji() -> void:
	var s := _fixture([825, 3, 9, 11, 14],
		{0: [["heart", 2, "sha"], ["club", 3, "shan"], ["spade", 4, "sha"]]},
		[FILL, FILL, FILL, FILL, FILL, ["heart", 7, "tao"], FILL, FILL])
	if not (_act(s, FU) and _act(s, "select", 0) and _act(s, "select", 1) and _act(s, "commit")):
		return
	_ok(_events(s, "cards_revealed").back().cards.size() == 2 and _d(s).stage == "fu_assign",
		"the selected packet is revealed before recipient assignment")
	if not _act(s, "fu_recipient", 0, 1):
		return
	_ok(not _has(s, "fu_recipient", 1, 1) and _has(s, "fu_recipient", 1, 2), "each packet requires distinct recipients")
	if not _act(s, "fu_recipient", 1, 2):
		return
	_ok(s.view_for(1).players[1].fuji_cards == [0] and s.view_for(2).players[2].fuji_cards == [1]
		and not s.view_for(3).players[1].has("fuji_cards") and not _has(s, FU) and s.view_for(0).hand.size() == 5
		and s.view_for(0).players[0].fuji_next == ["sha", "shan"] and _native_event(s, "shi_fuji", 1374),
		"actual hand IDs are tagged; tied minimum after gifting draws once and establishes both own uses")
	if not _act(s, "use", 2, 4):
		return
	_ok(_events(s, "damage").back().amount == 2 and s.view_for(0).players[0].fuji_next == ["shan"],
		"first own Sha spends only its own flag, increases base damage before other modifiers")
	if not (_end_discards(s, 0) and _act(s, "use", 0, 2)):
		return
	var n := int(s.view_for(2).hand.size())
	_ok(s._players[1].hand.has(25) and _d(s).kind == "dodge" and _has(s, "respond", 1),
		"recipient's use really obtains an available matching-suit print before the response")
	if _act(s, "respond", 1):
		_ok(s.view_for(2).hand.size() == n + 1 and s.view_for(2).players[2].hp == 4 and s._discard.has(1)
			and not s.view_for(2).players[2].has("fuji_cards"), "gifted Shan adds its same-suit gain and then a draw; used physical card cannot recycle itself")


func _fuji_ai_no_reopen() -> void:
	var valuable := {0: [["heart", 1, "tao"], ["heart", 2, "tao"], ["heart", 3, "shan"], ["club", 4, "wuxie"]]}
	var s := _fixture([825, 3, 9, 11, 14], valuable, [["heart", 5, "tao"], ["club", 6, "shan"]])
	_ok(_has(s, FU) and AI.pick(s.view_for(0)).action != FU, "AI avoids opening Fuji with no expendable hand cards")
	if _act(s, FU):
		var pick: Dictionary = AI.pick(s.view_for(0))
		if _ok(pick.action == "select" and not pick.is_empty(), "a voluntary Fuji offer cannot cancel and repeat forever on a valuable hand"):
			_act(s, "select", int(pick.card))
			_ok(AI.pick(s.view_for(0)).action == "commit", "AI commits a chosen gift without giving up the entire hand")


func _daozhuan() -> void:
	var s := _fixture([825, 9, 11, 10, 14], {}, [], [2, 4, 4, 4, 3])
	if _pick(s, DAO, {"effective": "tao", "target": 0}) and _act(s, "dao_pay", 0, 0):
		var use: Dictionary = _events(s, "use").back()
		_ok(use.virtual and use.materials.is_empty() and use.card == "tao" and _events(s, "card_put_discard").back().shown.id == 0
			and not _emitted(s, "discard") and s.view_for(0).players[0].hp == 3 and not _has(s, DAO)
			and s.view_for(0).players[0].daozhuan.round_locked and _native_event(s, "shi_daozhuan", 1375),
			"materialless Peach; paying the current turn seat as oneself blocks the whole round")

	s = _fixture([3, 825, 9, 11, 14], {0: [["club", 1, "sha"], ["club", 2, "sha"]], 2: [["club", 3, "sha"]]})
	if not (_act(s, "use", 0, 1) and _pick(s, DAO, {"effective": "shan", "target": 1})):
		return
	_ok(_d(s).stage == "dao_pay" and s.view_for(0).decision.is_empty() and _find(s, "dao_pay", -1, 0, "shi_daozhuan").card < 0
		and _d(s).options.filter(func(op: Dictionary) -> bool: return op.action == "dao_pay" and op.target == 0).size() == 1,
		"rival hand has one back selector, not undeclared card IDs")
	if not _act(s, "dao_pay", 4, 1):
		return
	var state: Dictionary = s.view_for(1).players[1]
	_ok(state.hp == 3 and state.daozhuan.turn_spent and not state.daozhuan.round_locked
		and not state.daozhuan.unused_names.has("shan") and _events(s, "respond").back().materials.is_empty(),
		"paying own off-turn card spends the name and turn, but not all names this round")
	if not (_act(s, "use", 1, 1) and _end_discards(s, 0) and _end_discards(s, 1) and _act(s, "use", 8, 1)):
		return
	_ok(s.view_for(1).players[1].hp == 1 and s.view_for(1).players[1].daozhuan.unused_names.has("tao"),
		"same name cannot be printed in a later turn of the same round")

	s = _fixture([3, 825, 9, 11, 14], {0: [["club", 1, "sha"]]})
	if _act(s, "use", 0, 1) and _act(s, DAO, -1, 1) and _pick(s, "dao_pay", {"card": -1, "target": 0}):
		_ok(s.view_for(1).players[1].daozhuan.round_locked and _events(s, "card_put_discard").back().target == 0,
			"the chosen active-seat back really leaves its zone and disables all Daozhuan forms until the next round")

	s = _fixture([3, 825, 9, 11, 14], {0: [["club", 2, "juedou"]]})
	if _act(s, "use", 0, 1):
		_ok(_d(s).kind == "play" and s.view_for(1).players[1].hp == 2 and _events(s, "card_put_discard").is_empty(),
			"Duel only requests a Sha to play out, not a basic-card use, so Daozhuan cannot answer")


func _hao_pay(s: K, cards: Array, hp: int) -> bool:
	for id: int in cards:
		if not _act(s, "select", id, -1, "shi_haokua"):
			return false
	return _act(s, "commit") and _pick(s, "lose_hp", {"amount": hp})


func _haokua() -> void:
	var s := _fixture([835, 9, 11, 10, 14],
		{0: [["spade", 1, "sha"], ["club", 2, "sha"]], 2: [["heart", 6, "shan"]]}, [], [4, 4, 4, 4, 3])
	_ok(s.view_for(0).players[0].zhongao == {"status": "pending", "kuanggu_level": 1}
		and s._has_skill(0, "shi_kuanggu") and _d(s).stage == "hao_cost", "initial Kuanggu is a genuinely acquired, distinct skill")
	if not _hao_pay(s, [2, 3], 2):
		return
	_ok(_has(s, "use", 0, 2) and s.view_for(0).players[0].hp == 2
		and _events(s, "hp_loss").back().amount == 2 and _native_event(s, "shi_haokua", 1396),
		"one workflow commits both independent HaoKua costs and a distant Sha becomes legal")
	if not _act(s, "use", 0, 2):
		return
	_ok(s._sha_used == 0 and _d(s).stage == "yin_pick" and _events(s, "damage").back().amount == 2
		and s._players[2].hand.has(8) and _native_event(s, "shi_yinzhan", 1397),
		"Sha is unhindered and uses no quota; both inequalities snapshot at damage, not after drawing")
	if _act(s, "hidden", -1, 2, "shi_yinzhan"):
		var strip: Dictionary = _events(s, "discard").back()
		_ok(s.view_for(0).players[0].hp == 3 and s._players[0].hand.has(strip.shown.id)
			and not s._discard.has(int(strip.shown.id)) and _emitted(s, "rising", "shi_yinzhan"),
			"only the actual discarded physical card is reclaimed, plus rising recovery")

	s = _fixture([835, 9, 11, 10, 14],
		{0: [["club", 1, "sha"], ["club", 2, "sha"], ["heart", 3, "bagua"]],
			1: [["heart", 8, "shan"]]}, [], [4, 4, 4, 4, 3])
	if _hao_pay(s, [3], 1) and _act(s, "use", 2, 0):
		_ok(not _has(s, "use", 0, 2) and s._hero_turn.b5_hao_used == 1,
			"one otherwise uneventful equipment use consumes both first-card budgets")
		if _act(s, "use", 0, 1):
			_ok(s._sha_used == 1 and _d(s).kind == "dodge" and _has(s, "respond", 4),
				"the following Sha both counts and is answerable")


func _zhongao() -> void:
	var s := _fixture([835, 9, 11, 10, 14], {}, [], [4, 4, 4, 4, 3])
	if _act(s, "pass"):
		_ok(s.view_for(0).players[0].zhongao.status == "failed" and s._has_skill(0, "shi_kunfen")
			and not s._has_skill(0, "shi_haokua") and s._has_skill(0, "shi_kuanggu"),
			"declining both arms of HaoKua fails the mission, removes only HaoKua and adds Kunfen")
		if _end_discards(s, 0):
			_ok(s.view_for(0).players[0].hp == 3 and s.view_for(0).hand.size() == 6 and _native_event(s, "shi_kunfen", 1422),
				"Kunfen executes at end, actually loses HP, and then draws two")

	s = _fixture([835, 9, 11, 10, 14], {0: [["heart", 1, "tao"]]}, [], [2, 4, 4, 4, 3])
	if _hao_pay(s, [], 2):
		_ok(_d(s).kind == "rescue" and s.view_for(0).players[0].zhongao.status == "failed"
			and _events(s, "mission").back().reason == "dying",
			"an intentional HP cost can reach dying, and rescue does not undo the mission failure")
		_act(s, "respond", 0)

	s = _fixture([835, 9, 11, 10, 14], {0: [["club", 1, "sha"]]}, [], [4, 4, 4, 4, 1])
	if not (_hao_pay(s, [2, 3], 2) and _act(s, "use", 0, 4)):
		return
	_ok(not s.view_for(0).players[4].alive and s.view_for(0).players[0].zhongao == {"status": "success", "kuanggu_level": 2}
		and s.view_for(0).players[0].hp == 3 and _d(s).stage == "gu_choice" and _has(s, "beishui"),
		"credited kill upgrades Kuanggu and pays the thresholds already active in that play phase")
	if _act(s, "beishui") and _act(s, "discard", 1, 0, "shi_kuanggu"):
		_ok(s.view_for(0).players[0].hp == 4 and s._discard.has(1) and _native_event(s, "shi_kuanggu", 1399)
			and s._hero_turn.b5_kuang_sha == 1 and s._standard_sha_limit(0, "") == 2,
			"level-two Beishui resolves both branches and grants one real extra Sha quota")


func _jianji() -> void:
	var s := _fixture([837, 9, 11, 10, 14], {0: [["club", 12, "sha"]], 3: [["club", 3, "chitu"]]})
	if not (_act(s, JIAN) and _act(s, "select", 0) and _act(s, "select_peer", -1, 1) and _act(s, "select_peer", -1, 3)):
		return
	_ok(_d(s).actor == 1 and _find(s, "lock_secret", -1, -1, "").card == -1 and not _d(s).has("shown")
		and s.view_for(3).decision.is_empty() and _events(s, "pindian").is_empty(),
		"neither comparison seat receives the reserved card ID or face")
	if not _act(s, "lock_secret"):
		return
	_ok(_d(s).actor == 3 and _d(s).options.all(func(op: Dictionary) -> bool: return int(op.card) != 0)
		and _events(s, "pindian").is_empty() and s._players[0].hand.has(0),
		"first private selection is not broadcast and material remains in its real area until reveal")
	if _act(s, "lock_compare", 12):
		var roll: Dictionary = _events(s, "pindian").back()
		var hit: Array = _events(s, "damage")
		var cast: Dictionary = _events(s, "use").back()
		_ok(roll.winner == 1 and roll.from_secret == [1] and roll.cards[0].id == 0 and _native_event(s, "shi_jianji", 1402)
			and hit.size() == 2 and hit[0].actor == 1 and hit[0].target == 3
			and hit[1].actor == 0 and hit[1].target == 1 and cast.actor == 1 and cast.target == 3
			and cast.materials.is_empty() and s._discard.has(0) and s._discard.has(12) and not _has(s, JIAN),
			"the winner's distant virtual Sha resolves first; the secret-card mark and the separate damage from Yang persist")

	s = _fixture([837, 9, 11, 10, 14], {0: [["club", 12, "sha"]]})
	if _act(s, JIAN) and _act(s, "select", 0) and _act(s, "select_peer", -1, 1) and _act(s, "select_peer", -1, 3) \
			and _act(s, "lock_secret") and _act(s, "lock_secret"):
		_ok(_events(s, "pindian").back().winner == -1 and _events(s, "use").is_empty()
			and _events(s, "damage").size() == 2 and s._discard.count(0) == 1,
			"two secret selections share one entity and compare equal; both opt-ins take the penalty")

	s = _fixture([837, 9, 11, 10, 14],
		{0: [["spade", 1, "sha"], ["heart", 13, "tao"], ["club", 3, "sha"]]})
	if _act(s, "use", 0, 1) and _act(s, JIAN) and _act(s, "select", 1) \
			and _act(s, "select_peer", -1, 0) and _act(s, "select_peer", -1, 3) \
			and _act(s, "lock_secret") and _act(s, "lock_compare", 12):
		var cast: Dictionary = _events(s, "use").back()
		_ok(cast.actor == 0 and cast.target == 3 and cast.skill_form == "shi_jianji"
			and s._sha_used == 1 and s.view_for(0).players[3].hp == 3 and not _has(s, "use", 2, 1),
			"Yang can compare himself and use the granted Sha even with his regular quota already spent")


func _yuanmo() -> void:
	var s := _fixture([3, 837, 9, 11, 14],
		{0: [["heart", 5, "qilin"], ["club", 2, "sha"], ["club", 3, "sha"], ["club", 4, "sha"]]})
	if not (_act(s, "use", 0, 0) and _act(s, "use", 1, 1) and _pick(s, "wei_move_field", {"from": 0, "target": 2, "card": 0})):
		return
	_ok(_d(s).stage == "yuan_draw" and _d(s).amount == 2 and _d(s).target == 0
		and s.view_for(0).players[2].weapon.id == 0 and _native_event(s, "shi_yuanmo", 1403),
		"after damage move the real equipped bow; only the two lost reachable seats give a draw")
	var n := int(s.view_for(0).hand.size())
	if not (_act(s, "draw", -1, 0) and _act(s, "use", 2, 1)
			and _pick(s, "wei_move_field", {"from": 2, "target": 3, "card": 0}) and _act(s, "pass")):
		return
	_ok(s._players[1].b5_yuan_used == 2 and s.view_for(0).hand.size() == n + 1,
		"two notices share a real per-turn activation budget, and the second draw can be declined")
	if _act(s, "use", 3, 1):
		_ok(not s.view_for(1).players[1].alive and s.view_for(0).players[3].weapon.id == 0,
			"lethal third damage in this turn cannot spend another move")


func _runwei() -> void:
	var s := _fixture([840, 9, 11, 10, 14],
		{0: [["club", 1, "sha"], ["spade", 2, "qinggang"], ["club", 3, "guohe"], ["heart", 4, "tao"]]},
		[FILL, FILL, ["heart", 6, "tao"], ["club", 7, "shan"], ["heart", 8, "jiu"], ["spade", 9, "shunshou"]])
	if not (_act(s, RUN) and _pick(s, "reveal_count", {"amount": 4})):
		return
	_ok(_d(s).materials.size() == 4 and _events(s, "cards_revealed").back().cards[0].id == 22,
		"exactly the requested first four cards are publicly displayed")
	if not _pick(s, "award_color", {"red": true, "target": 0}):
		return
	_ok(s._players[0].hand.has(22) and s._players[0].hand.has(24) and s._deck.slice(0, 2) == [23, 25]
		and not _has(s, RUN), "same-color packet is transferred; other color returns to top with relative order intact")
	if not (_act(s, "use", 1, 0) and _act(s, "use", 0, 1) and _act(s, "pass")):
		return
	_ok(s._hero_turn.b5_run_lost == 1 and not _has(s, RUN), "moving one's own equipment from hand to own slot is not a loss of a card")
	if not (_act(s, "use", 2, 1) and _act(s, "hidden") and _act(s, RUN) and _pick(s, "reveal_count", {"amount": 1})):
		return
	_ok(not _has(s, "award_color", -1, 0) and _has(s, "award_color", -1, 2),
		"second use unlocks on the correct number of actual losses and excludes all prior recipients")
	if _pick(s, "award_color", {"red": false, "target": 2}) and _act(s, "use", 24, 0) and _end_discards(s, 0):
		_ok(_native_event(s, "shi_runwei", 1408) and s._players[2].hand.has(23)
			and _events(s, "discard").filter(func(ev: Dictionary) -> bool: return ev.get("reason") == "shi_runwei").size() == 1
			and s._discard.has(22) and s._discard.has(24),
			"end-stage cleanup only discards own unused Runwei hand materials")


func _shuanghuai() -> void:
	var s := _fixture([3, 840, 9, 11, 14],
		{0: [["spade", 1, "qinggang"], ["club", 2, "sha"], ["club", 3, "sha"]], 1: [["club", 4, "sha"]],
			2: [["spade", 9, "sha"], ["spade", 10, "qinggang"]]})
	if not (_act(s, "use", 0, 0) and _act(s, "use", 1, 2) and _act(s, "prevent", -1, 2, "shi_shuanghuai")):
		return
	_ok(s.view_for(2).players[2].hp == 4 and s.view_for(1).players[1].hp == 3
		and _events(s, "damage_prevented").back().reason == "shi_shuanghuai", "first real prevention has no previous target and absorbs all damage")
	if _act(s, "use", 2, 2):
		_ok(s.view_for(2).players[2].hp == 3 and _d(s).kind == "play", "second attack in that turn cannot trigger prevention again")
	if _end_discards(s, 0) and _act(s, "use", 4, 2) and _act(s, "prevent", -1, 2):
		_ok(s.view_for(1).hand.size() == 6 and s.view_for(2).hand.size() == 5 and _native_event(s, "shi_shuanghuai", 1409),
			"same victim across turns lets both seats actually draw")
	var lord_hp: int = s.view_for(0).players[0].hp
	if _end_discards(s, 1) and _act(s, "use", 9, 2) and _act(s, "use", 8, 0) and _act(s, "prevent", -1, 0):
		_ok(s.view_for(1).players[1].hp == 2 and s.view_for(0).players[0].hp == lord_hp
			and _events(s, "hp_loss").back().card == "shi_shuanghuai",
			"changing to a new frost target costs Lu HP without undoing the prevention")
	s = _fixture([3, 840, 9, 11, 14],
		{0: [["heart", 1, "tao"], ["spade", 2, "qinggang"], ["club", 3, "sha"]]}, [], [3, 3, 4, 4, 3])
	if _act(s, "use", 0, 0) and _act(s, "use", 1, 0) and _act(s, "use", 2, 2) and _act(s, "give_peach", -1, 2):
		_ok(s._players[2].hand.has(0) and s.view_for(2).players[2].hp == 3 and _events(s, "damage").back().target == 2,
			"Peach branch removes the actual discard but still commits the original damage once")
