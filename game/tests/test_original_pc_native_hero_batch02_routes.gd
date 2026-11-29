extends "res://tests/test_original_pc_native_hero_batch02_bingshi.gd"

const GANG := "pc_native_ganggeng"
const FEI := "shi_feijing"
const DUAN := "shi_duanyang"
const CHEN := "shi_chenshe"


func _run() -> void:
	_routes_directed()
	print("PC_HERO_BATCH02_ROUTES %s checks=%d" % ["PASS" if _failures == 0 else "FAIL", _checks])
	if _failures == 0 and "--stock" in OS.get_cmdline_user_args():
		_batch02_stock()
	quit(int(_failures > 0))


func _routes_directed() -> void:
	_bingshi_directed()
	var routes := Roster.roster(Roster.REVISION_B2_V6)
	_ok(routes.size() == 151 and [841, 842, 843, 845].all(func(id: int) -> bool:
		return routes.has(Roster.key(id)) and not Roster.roster(Roster.REVISION_B2_V5).has(Roster.key(id))),
		"four route profiles exist only since revision 6")
	_ganggeng_and_sijian()
	_sijian_dying()
	_chizhang()
	_duanyang()
	_qingdao()
	_xiugeng()
	_chenshe()
	_chenshe_mission_order()
	_feijing_and_xiaoge()


func _gang_pay(s: K, ids: Array, seat: int) -> bool:
	if not _act(s, GANG):
		return false
	for id: int in ids:
		if not _act(s, "select", id):
			return false
	return _act(s, "commit") and _act(s, "choose_peer", -1, seat)


func _ganggeng_and_sijian() -> void:
	var s := _fixture([841, 9, 11, 10, 14])
	if not _gang_pay(s, [0, 1, 2, 3, 20, 21], 1):
		return
	_ok(_d(s).stage == "si_options" and s.view_for(0).hand.is_empty() and s.view_for(1).hand.size() == 10
		and _find(s, "beishui", -1, -1, "").amount == 0 and _native_event(s, "shi_ganggeng", 1410),
		"GangGeng moves the actual hand; first Beishui on loss of the last card costs zero")
	if not (_act(s, "beishui") and _act(s, "choose_peer", -1, 2) and _act(s, "use", 22, 0) and _act(s, "use", 23, 0)):
		return
	_ok(_d(s).actor == 0 and _find(s, "beishui", -1, -1, "").amount == 1, "the second lifetime Beishui costs one HP")
	if not (_act(s, "beishui") and _act(s, "choose_peer", -1, 2)):
		return
	_ok(s.view_for(0).players[0].hp == 3 and s.view_for(0).players[2].sijian_tax == 2 and s.view_for(0).hand.size() == 2
		and s._players[0].b6_si_used == 2 and _native_event(s, "shi_sijian", 1411),
		"both takes are real; tax stacks and the limit counts activations, not triggers")
	if not (_act(s, "use", 24, 0) and _act(s, "use", 25, 0)):
		return
	_ok(_d(s).kind == "play" and s.view_for(0).hand.is_empty(), "a third last-card loss cannot trigger a third time this turn")
	if not _end_discards(s, 0):
		return
	_ok(s.view_for(0).hand.size() == 1 and not _has(s, GANG), "conditional GangGeng draw occurs at turn end")
	if _end_discards(s, 1) and _act(s, "use", 8, 2):
		_ok(_d(s).stage == "si_pay" and _d(s).amount == 2 and s.view_for(0).players[2].offensive_mount.id == 8,
			"tax is after the next actual card finishes, not before the equipment enters its own slot")
		if _act(s, "discard", 9, 2) and _act(s, "discard", 10, 2):
			_ok(not s.view_for(0).players[2].has("sijian_tax") and s._discard.has(9) and s._discard.has(10),
				"both tax payments use physical cards once")

	s = _fixture([841, 9, 11, 10, 14],
		{0: [["club", 1, "guohe"], ["club", 2, "guohe"], ["club", 3, "guohe"]]})
	if not _gang_pay(s, [3, 20], 1):
		return
	for id in 3:
		if not (_act(s, "use", id, 1) and _act(s, "hidden")):
			return
	if _act(s, "end"):
		_ok(_d(s).stage == "geng_strip" and _d(s).target == 1 and s.view_for(1).hand.size() == 3,
			"recipient no longer tied for richest is required to pay a card from their own zone")
		_act(s, "hidden", -1, 1, "shi_ganggeng")


func _sijian_dying() -> void:
	var s := _fixture([3, 841, 9, 11, 14],
		{0: [["club", 1, "sha"]], 1: [["heart", 3, "tao"]]}, [], [4, 1, 4, 4, 3])
	if _act(s, "use", 0, 1):
		_ok(_d(s).actor == 1 and _d(s).stage == "si_options" and not _has(s, "beishui"),
			"entering dying opens Sijian but cannot offer Beishui")
		if _act(s, "draw", -1, 0):
			_ok(_d(s).kind == "rescue" and s.view_for(0).hand.size() == 7 and _has(s, "respond", 4),
				"the current turn actor really draws two before the rescue request")
			_act(s, "respond", 4)


func _chizhang() -> void:
	var s := _fixture([842, 9, 11, 10, 14],
		{0: [["club", 1, "sha"], ["heart", 2, "chitu"]],
			2: [["heart", 3, "shan"], ["club", 4, "shan"]]})
	if not _act(s, "use", 0, 2):
		return
	_ok(_d(s).stage == "chi_pay" and not _has(s, "select", 0), "range-one weaponless Huang reaches seat two; used card is not payable")
	if _act(s, "select", 1) and _act(s, "commit"):
		_ok(_d(s).kind == "dodge" and not _has(s, "respond", 8) and _has(s, "respond", 9)
			and _native_event(s, "shi_chizhang", 1415), "red reply cannot be used; the actual black Shan is still offered")
		_act(s, "respond", 9)

	s = _fixture([842, 9, 11, 10, 14],
		{0: [["club", 1, "juedou"], ["club", 2, "chitu"], ["heart", 7, "sha"]],
			1: [["club", 3, "sha"], ["heart", 4, "sha"], ["spade", 5, "wuxie"]]})
	if not (_act(s, "use", 0, 1) and _act(s, "select", 1) and _act(s, "commit")):
		return
	_ok(_d(s).kind == "duel" and not _has(s, "respond", 4) and _has(s, "respond", 5),
		"base Wuxie was excluded, but Duel allows a different-colored reply")
	if _act(s, "respond", 5):
		_ok(_d(s).actor == 0 and _has(s, "respond", 2),
			"the card user may still return a Sha during their own Duel")
		_act(s, "respond", 2)


func _duanyang() -> void:
	var s := _fixture([842, 9, 11, 10, 14],
		{0: [["club", 1, "sha"], ["diamond", 4, "sha", "fire"]]})
	if not (_act(s, "use", 0, 2) and _act(s, "select", 1) and _act(s, "commit") and _act(s, "invoke", -1, -1, DUAN)):
		return
	_ok(_d(s).kind == "play" and s.view_for(0).players[0].duanyang[0].id == 1
		and not s._discard.has(1) and s._sha_used == 1, "DuanYang stores only a real Sha from the non-use discard")
	if not _act(s, "end"):
		return
	_ok(_d(s).stage == "duan_cast" and s.view_for(0).phase == "play" and _has(s, "use", 1, 2),
		"stored card is offered at original phase tail, before discard and despite spent regular quota")
	if not _act(s, "use", 1, 2):
		return
	var hit: Dictionary = _events(s, "damage").back()
	_ok(_d(s).stage == "duan_recast" and _d(s).target == 2 and hit.nature == "fire"
		and hit.target == 2 and s._sha_used == 1, "real retained elemental Sha keeps its nature and runs ordinary damage")
	var start_size := int(s.view_for(0).hand.size())
	var victim_count := int(s.view_for(2).hand.size())
	if _act(s, "hidden", -1, 2, DUAN) and _act(s, "commit"):
		_ok(s.view_for(0).hand.size() == start_size + 4 and s.view_for(2).hand.size() == victim_count
			and _events(s, "skill_recast").size() == 1 and _native_event(s, DUAN, 1416) and s._discard.has(1),
			"one real recast replaces victim's card, then Huang draws four and the phase actually advances")


func _qingdao() -> void:
	var s := _fixture([3, 843, 9, 11, 14],
		{0: [["club", 1, "sha"], ["club", 2, "sha"]],
			1: [["heart", 3, "shan"], ["spade", 4, "shunshou"]]})
	if not (_act(s, "use", 0, 1) and _act(s, "respond", 4)):
		return
	_ok(_d(s).stage == "qing_choice" and not _d(s).hurt and _has(s, "use_hand") and s._discard.has(0),
		"dodged damage card opens undamaged branch only after the card settles")
	if not (_act(s, "use_hand") and _act(s, "use", 5, 3) and _act(s, "hidden")):
		return
	_ok(_events(s, "use").back().target == 3 and _events(s, "use").back().actor == 1
		and s._distance(1, 3) > 1 and s._sha_used == 1,
		"QingDao grants a real held Snatch against a normally distant target without editing the active player's quota")
	if _act(s, "use", 1, 1):
		_ok(_d(s).stage == "qing_choice" and _d(s).hurt and not _has(s, "use_hand")
			and _has(s, "obtain"), "actual damage selects the independent Shan/strip branch")
		if _act(s, "obtain"):
			_ok(s._players[1].hand.has(4) and not s._discard.has(4) and _native_event(s, "shi_qingdao", 1417),
				"the only physical Shan in the pool moves from discard to Guo's hand")


func _xiugeng() -> void:
	var s := _fixture([843, 9, 11, 10, 14])
	if not (_act(s, "choose_peer", -1, 0) and _act(s, "choose_peer", -1, 2)):
		return
	_ok(_d(s).kind == "play" and s.view_for(0).hand.size() == 8
		and s.view_for(0).players[0].hand_limit == 5 and s.view_for(0).players[0].xiugeng == {2: 4},
		"equal original counts satisfy both inequalities; talent bonus is not recomputed after the two extra draws")
	if _end_discards(s, 0) and _end_discards(s, 1):
		_ok(s.view_for(2).active == 2 and s.view_for(2).hand.size() == 8 and s.view_for(2).players[2].xiugeng_limit_bonus == 1
			and not s.view_for(2).players[0].has("xiugeng") and _native_event(s, "shi_xiugeng", 1418),
			"peer's real draw consumes their own snapshot and gives persistent limit bonus")


func _chenshe() -> void:
	var s := _fixture([3, 843, 9, 11, 14],
		{0: [["spade", 1, "sha"], ["club", 2, "qinggang"]]}, [], [4, 3, 4, 4, 1])
	if not (_act(s, "use", 1, 0) and _act(s, "use", 0, 4) and _act(s, "invoke", -1, -1, CHEN)):
		return
	_ok(_d(s).payer == 1 and _has(s, "discard", 4) and s.view_for(0).decision.is_empty(), "the helper chooses one own physical card")
	if not _act(s, "discard", 4, 1, CHEN):
		return
	_ok(_d(s).payer == 4 and _find(s, "hidden", -1, 4, CHEN).card == -1, "dying player's hand is an unseen back")
	if _act(s, "hidden", -1, 4, CHEN) and _act(s, "remove_weapon", -1, 0, CHEN):
		_ok(s.view_for(0).players[0].weapon.is_empty() and s._discard.has(1), "shown equipment is matched by its real suit, not a hidden sentinel ID")
		var p: Dictionary = s.view_for(4).players[4]
		_ok(p.alive and p.hp == p.max_hp and not s._has_skill(1, CHEN)
			and _events(s, "discard").filter(func(ev: Dictionary) -> bool: return ev.reason == CHEN).size() == 3
			and _native_event(s, CHEN, 1419), "three same-suit actual payments rescue to max HP and lose only ChenShe")

	s = _fixture([3, 843, 9, 11, 14],
		{0: [["spade", 1, "sha"]], 4: [["spade", 2, "chitu"], ["spade", 3, "chitu"], ["spade", 4, "chitu"], ["spade", 5, "chitu"]]},
		[], [4, 3, 4, 4, 1])
	if _act(s, "use", 0, 4) and _act(s, "invoke", -1, -1, CHEN) and _act(s, "discard", 4, 1) \
			and _act(s, "hidden", -1, 4) and _act(s, "hidden", -1, 0):
		_ok(not s.view_for(4).players[4].alive and s._has_skill(1, CHEN),
			"unmatched suits do not replace rescue or lose the skill")


func _chenshe_mission_order() -> void:
	for guo_first: bool in [true, false]:
		var ids := [3, 843, 835, 11, 14] if guo_first else [3, 835, 843, 11, 14]
		var victim := 2 if guo_first else 1
		var helper := 1 if guo_first else 2
		var hp := [4, 3, 1, 4, 3] if guo_first else [4, 1, 3, 4, 3]
		var s := _fixture(ids, {0: [["club", 1, "sha"], ["club", 2, "qinggang"]]}, [], hp)
		if _act(s, "use", 1, 0) and _act(s, "use", 0, victim) and _act(s, "invoke", -1, -1, CHEN) \
				and _act(s, "discard", helper * 4, helper) and _act(s, "hidden", -1, victim) and _act(s, "remove_weapon", -1, 0):
			var rescued: Dictionary = s.view_for(victim).players[victim]
			_ok(rescued.hp == rescued.max_hp and rescued.zhongao.status == ("pending" if guo_first else "failed"),
				"ChenShe in action order can prevent a later mission check, but cannot undo an earlier one")


func _feijing_and_xiaoge() -> void:
	var s := _fixture([845, 9, 11, 10, 14],
		{0: [["heart", 1, "juedou"]], 1: [["heart", 2, "chitu"]], 3: [["diamond", 3, "chitu"]]},
		[], [3, 4, 4, 4, 3])
	if not _act(s, "use", 0, 4, FEI):
		return
	_ok(_d(s).stage == "fei_route" and _find(s, "route", -1, 4, FEI).targets == [1, 2, 3],
		"FeiJing conversion is a genuine Sha and path excludes both endpoints")
	if not (_act(s, "route", -1, 4) and _act(s, "lock_discard", 4)):
		return
	_ok(s.view_for(1).decision.is_empty() and _d(s).actor == 2 and _events(s, "cards_revealed").is_empty()
		and s._players[1].hand.has(4), "first selection is neither visible nor moved before every participant commits")
	if not (_act(s, "lock_discard", 8) and _act(s, "lock_discard", 12)):
		return
	_ok(_events(s, "cards_revealed").back().cards.map(func(card: Dictionary) -> int: return int(card.id)) == [4, 8, 12]
		and s._discard.has(4) and s._discard.has(8) and s._discard.has(12), "simultaneous public reveal precedes physical discards")
	if _pick(s, "color", {"color": "red"}):
		var v := s.view_for(0)
		_ok(v.players[1].hp == 4 and v.players[3].hp == 4 and v.players[4].hp == 2 and v.players[0].hp == 5
			and s._players[0].hand.has(4) and s._players[0].hand.has(12) and s._discard.has(8)
			and _events(s, "damage_prevented").size() == 2 and _events(s, "use").size() == 1
			and _native_event(s, "shi_xiaoge", 1424),
			"only red extra targets receive prevented damage; XiaoGe retrieves their exact cards and heals, without single-target Duel")

	s = _fixture([845, 9, 11, 10, 14], {0: [["club", 1, "sha"]]})
	if _act(s, "use", 0, 4) and _act(s, "pass"):
		var duel: Dictionary = _events(s, "use").back()
		_ok(duel.card == "juedou" and duel.virtual and duel.materials.is_empty() and duel.target == 4
			and s.view_for(4).players[4].hp == 1, "a genuinely single target triggers a separate materialless Duel")

	s = _fixture([9, 845, 11, 10, 14],
		{0: [["club", 1, "juedou"]], 1: [["heart", 2, "huogong"]]})
	var before := int(s.view_for(0).players[0].hp)
	if _act(s, "use", 0, 1) and _act(s, "respond", 4, -1, FEI):
		_ok(s.view_for(0).players[0].hp == before - 1 and _events(s, "respond").back().card == "sha"
			and not _emitted(s, "card_targets_added", FEI), "conversion also plays out a Sha in response without starting the using-only route")
