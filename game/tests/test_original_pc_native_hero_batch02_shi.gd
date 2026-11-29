extends "res://tests/test_original_pc_native_hero_batch02_advanced.gd"

const SHI := "pc_native_shi_play"
const ATTACK := "pc_native_shi_attack_play"
const ADDED := [817, 821, 830, 832, 833, 834, 836, 846]


func _run() -> void:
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
	print("PC_HERO_BATCH02_SHI %s checks=%d" % ["PASS" if _failures == 0 else "FAIL", _checks])
	if _failures == 0 and "--stock" in OS.get_cmdline_user_args():
		_batch02_stock()
	quit(int(_failures > 0))


func _roster_and_taishici() -> void:
	_ok(Roster.roster(Roster.REVISION_B2_V4).size() == 143 and Roster.roster(Roster.REVISION_B2_V3).size() == 135, "append-only Shi roster and frozen doc80 length")
	for id: int in ADDED:
		_ok(not Roster.roster(Roster.REVISION_B2_V3).has(Roster.key(id)), "new IDs are not usable under doc80")
	var s := _fixture([817, 9, 11, 10, 14], {0: [["club", 1, "sha"], ["spade", 2, "guohe"]]}, [], [2, 4, 4, 4, 3])
	if not (_act(s, "use", 0, 1) and _act(s, "use", 1, 2) and _act(s, "hidden")):
		return
	_ok(s.view_for(3).players[0].zhanlie == {"marks": 1, "remaining_this_turn": 0, "limit": 6},
		"one physical Sha entered the discard pile; a common Guohe did not give a mark")
	if not (_act(s, ATTACK, -1, -1, "shi_zhenfeng") and _act(s, "choose_measure")
			and _act_value(s, "set_measure", "choice", "living")
			and _act_value(s, "set_measure", "choice", "lost_hp")):
		return
	_ok(not _has(s, ATTACK, -1, -1, "shi_zhenfeng") and s._players[0].b4_han_type == "living"
		and s._players[0].b4_lie_type == "lost_hp" and s.view_for(0).players[0].zhanlie.remaining_this_turn == 0,
		"one limited mark, two independent X choices, no rewrite of the already recorded turn budget")
	if not _act(s, ATTACK, -1, 2, "shi_hanzhan"):
		return
	var uses := _events(s, "use")
	_ok(s.view_for(0).hand.size() == 5 and s.view_for(2).hand.size() == 5 and not _has(s, ATTACK, -1, 2, "shi_hanzhan")
		and uses.back().card == "juedou" and uses.back().materials.is_empty() and uses.back().virtual
		and _native_event(s, "shi_hanzhan", 1350), "actual seat draws precede an ordinary virtual Duel and the once limit")
	if _act(s, "end") and _act(s, "choose_peer", -1, 1) and _act(s, "commit"):
		_ok(s._players[0].b4_lie == 0 and s._sha_used == 2 and _native_event(s, "shi_zhanlie", 1351),
			"one mark still allows a separate normal Sha past quota, without an enhancement")

	s = _fixture([817, 9, 11, 10, 14], {1: [["heart", 4, "shan"]]}, [], [2, 4, 4, 4, 3])
	if not (_act(s, ATTACK, -1, -1, "shi_zhenfeng") and _act(s, "recover", -1, 0)):
		return
	_ok(s.view_for(1).players[0].hp == 4 and not _has(s, ATTACK, -1, -1, "shi_zhenfeng"), "other limited branch recovers two")
	# Seed the cap only to isolate the two enhancement branches. Normal mark
	# acquisition is checked above and throughout the unmodified stock sweeps.
	s._players[0].b4_lie = 6
	if not (_act(s, "end") and _act(s, "choose_peer", -1, 1)
			and _act_value(s, "enhance", "choice", "extra_damage") and _act_value(s, "enhance", "choice", "response_discard")):
		return
	_ok(_d(s).options.size() == 1 and not _has(s, "enhance"), "three marks per effect; no third choice or duplicates")
	if _act(s, "commit"):
		_ok(_d(s).stage == "zhan_pay" and s.waiting_seat() == 1 and not _has(s, "respond"), "must pay before receiving a Shan prompt")
		if _act(s, "discard", 5, 1) and _act(s, "pass"):
			_ok(_events(s, "damage").back().amount == 2 and s._discard.has(5), "cost is a different actual card and damage branch remains in force")
	s = _fixture([817, 9, 11, 10, 14])
	s._players[0].b4_lie = 6
	if _act(s, "end") and _act(s, "choose_peer", -1, 1) and _act_value(s, "enhance", "choice", "extra_target") \
			and _act_value(s, "enhance", "choice", "draw_after") and _act(s, "commit") and _act(s, "choose_peer", -1, 4):
		_ok(_events(s, "damage").size() == 2 and _events(s, "use").back().targets.size() == 2
			and s.view_for(0).hand.size() == 8 and not _emitted(s, "skill", "fangtian"), "extra target and one post-resolution draw belong to Zhanlie itself")


func _dongzhao() -> void:
	var s := _fixture([821, 9, 11, 10, 14])
	var papers: Array = s._players[0].hand.filter(func(id: int) -> bool: return s._cards[id].type == "mantianguohai")
	_ok(papers.size() == 2 and s._removed.size() == 2 and s.view_for(0).hand.size() == 8
		and s.view_for(4).hand.size() == 4 and _native_event(s, "shi_miaolue", 1359), "two drawn game-external prints, no opponent access")
	_ok((papers + s._removed).all(func(id: int) -> bool: return s._cards[id].rank == 5 and int(s._cards[id].native_card_id) in range(444, 448))
		and s.audit_zones().is_empty(), "all four authentic suit-five prints are individually owned")
	if not (_act_value(s, "use", "targets", [1, 2]) and _act(s, "hidden", -1, 1)
			and _act(s, "hidden", -1, 2) and _act(s, "select", 0) and _act(s, "select", 1)):
		return
	_ok(_events(s, "sp_give").size() == 2 and s._hero_turn.b4_ying_uses[0]["mantianguohai"] == 1,
		"one two-target use counts once; both target exchanges really resolve")
	if not (_act_value(s, "use", "targets", [2]) and _act(s, "hidden", -1, 2) and _act(s, "select", 2) and _end_discards(s, 0)):
		return
	var before := int(s.view_for(0).players[2].hand_count)
	_ok(_d(s).stage == "ying_peer", "after a turn with two same-name tricks,—not at play end—offer Yingjia")
	if _act(s, "choose_peer", -1, 2) and _act(s, "discard", -1, 2):
		var v := s.view_for(2)
		_ok(v.active == 2 and v.round == 1 and v.hand.size() == before + 4
			and _native_event(s, "shi_yingjia", 1360), "Yingjia draws two before the normal turn's draw, without advancing the table order")
		if _end_discards(s, 2):
			_ok(s.view_for(0).active == 1 and s.view_for(0).round == 1, "normal order resumes after the extra turn")

	s = _fixture([3, 821, 9, 11, 10], {0: [["club", 1, "sha"]]}, [FILL, FILL, ["heart", 2, "wuzhong"]])
	if _act(s, "use", 0, 1) and _act_value(s, "counsel", "effective", "wuzhong"):
		_ok(s._players[1].hand.has(22) and not s._deck.has(22) and s.view_for(1).players[1].hp == 2,
			"an actual hit offers MiaoLue and selecting an available counsel transfers its physical card")


func _lougui() -> void:
	var s := _fixture([830, 9, 11, 10, 14], {0: [FILL, ["club", 3, "tiesuo"], FILL, ["heart", 4, "bagua"]]},
		[FILL, FILL, ["spade", 1, "sha"], ["heart", 8, "wuzhong"]])
	if not _act(s, SHI, 3, 0, "shi_jiyu"):
		return
	_ok(s._players[0].hand.has(22) and s._players[0].hand.has(23) and not _has(s, SHI, -1, 0, "shi_jiyu"),
		"gaining the missing types does not reset Jiyu on its own")
	if _act(s, "use", 22, 1) and _act(s, "use", 23, 0) and _act(s, SHI, 1, 0, "shi_jiyu"):
		_ok(not _has(s, SHI) and s._hero_turn.b4_ji_count == 2, "both exact material uses unlock one additional activation only")
	s = _fixture([830, 9, 11, 10, 14], {0: [["heart", 1, "bagua"]]},
		[FILL, FILL, ["spade", 2, "sha"], ["spade", 3, "sha"], ["club", 4, "sha"],
			["heart", 5, "shan"], ["heart", 6, "shan"], ["heart", 7, "shan"]], [2, 4, 4, 4, 3])
	if not (_act(s, "use", 0, 0) and _act(s, "end")):
		return
	_ok(_d(s).stage == "guan_offer", "Guansha asks after play and before limit discard")
	if _act(s, "invoke"):
		_ok(s.view_for(0).hand.all(func(card: Dictionary) -> bool: return card.type in ["sha", "shan"])
			and s.view_for(0).hand.size() == 6 and s.view_for(0).players[0].hand_limit == 4
			and s.view_for(0).players[0].armor.is_empty() and s._deck.has(0) and not s._discard.has(0)
			and s._players[0].b4_guan_done, "all old hand and equipment cards are exchanged for equal basic prints; names, not count, raise the limit")


func _pangxi() -> void:
	var s := _fixture([832, 9, 11, 10, 14], {0: [["club", 1, "sha"]]})
	if not (_act(s, "use", 0, 1) and _act(s, "invoke", -1, 1)):
		return
	var held: Array = s._players[1].hand.duplicate()
	_ok(held.size() == 6 and _d(s).stage == "xu_top" and _find(s, "hidden", -1, 1, "shi_xuye").card < 0,
		"a tied minimum is legal; a new maximum must place a card without showing the hand")
	if _act(s, "hidden", -1, 1):
		_ok(held.has(s._deck.front()) and not s._players[1].hand.has(s._deck.front())
			and not _events(s, "deck_top").back().has("shown"), "the same hidden card reaches the true top and becomes neither a draw nor a discard")

	s = _fixture([832, 9, 11, 13, 14],
		{0: [["spade", 1, "guohe"], ["spade", 2, "guohe"], ["spade", 3, "guohe"]]})
	for id in [0, 1, 2]:
		if not (_act(s, "use", id, 1) and _act(s, "hidden")):
			return
	var own: Array = s._players[0].hand.duplicate()
	var other: Array = s._players[1].hand.duplicate()
	if _act(s, SHI, -1, 1, "shi_kuangxiang"):
		_ok(s._players[0].hand == other and s._players[1].hand == own and not _events(s, "hand_swap").back().has("materials")
			and not _has(s, SHI, -1, 1, "shi_kuangxiang"), "hand swap preserves exact ownership and privately remembers both packets")
		if _act(s, "use", int(other[0]), 0) and _act(s, "invoke", -1, 0, "shi_xuye"):
			_ok(s.view_for(0).hand.size() == 2 and s._players[0].get("b4_xu_used", -1) == -1
				and s._v5_state.b4_swaps[0].has(1), "losing the received card invokes XuYe without spending its normal turn limit; other packet remains")
			for seat in 5:
				if not _end_discards(s, seat):
					return
			_ok(not s._v5_state.b4_swaps.has(0), "old swap packets expire on the next real play phase")


func _chendao() -> void:
	var s := _fixture([833, 9, 11, 10, 14],
		{0: [["club", 1, "sha"], ["club", 2, "guohe"], ["club", 3, "sha"], ["heart", 8, "wuzhong"]],
			2: [["heart", 9, "shan"]]})
	_ok(s.view_for(1).players[0].hongyi.marks == 2 and _d(s).stage == "hong_prepare", "Hongyi starts with two and its choice cannot be skipped")
	if not (_act(s, "draw", -1, 0) and _act(s, "select", 0)):
		return
	_ok(_has(s, "use", 0, 2) and not _has(s, "use", 2, 2), "only the uniquely selected physical card bypasses distance")
	if _act(s, "use", 0, 2):
		_ok(s.view_for(2).players[2].hp == 3 and s._players[2].hand.has(8) and s.view_for(1).players[0].hongyi.marks == 3
			and not _has(s, "use", 1, 1) and _has(s, "use", 3, 0),
			"marked card cannot be answered, and after resolution only other-target cards are locked")
		if _end_discards(s, 0):
			_ok(s.view_for(0).players[0].hongyi.marks == 0, "end phase performs the other Hongyi action")
	s = _fixture([833, 9, 11, 10, 14], {0: [["club", 1, "sha"]]})
	if _act(s, "clear_marks", -1, 0) and _act(s, "pass") and _act(s, "use", 0, 1) and _end_discards(s, 0):
		var after := _events(s, "draw").filter(func(ev: Dictionary) -> bool: return ev.actor == 0)
		_ok(after.back().amount == 2 and s.view_for(0).players[0].hongyi.marks == 1,
			"the reversed order uses the X from preparation, not marks added before the end phase")

	s = _fixture([833, 9, 11, 10, 14],
		{0: [["club", 1, "wuxie"], ["heart", 2, "wuzhong"], ["club", 3, "guohe"]],
			1: [["club", 4, "wuxie"], ["spade", 5, "wuxie"]]})
	if _act(s, "draw") and _act(s, "select", 0) and _act(s, "use", 1, 0) and _act(s, "pass") \
			and _act(s, "respond", 4) and _act(s, "respond", 0):
		_ok(_d(s).kind == "play" and not _has(s, "use", 2, 1) and s._players[1].hand.has(5),
			"marked Wuxie itself is a use; it finishes the counter chain and activates the target-only restriction")


func _sunshao() -> void:
	var s := _fixture([834, 9, 11, 10, 14],
		{0: [["diamond", 1, "bagua"], ["club", 2, "sha"], ["diamond", 3, "zhuge"]],
			2: [["heart", 7, "shan"]]})
	if not (_act(s, "use", 0, 0) and _act(s, "use", 1, 1)):
		return
	_ok(_has(s, "use", 0, 2, "shi_ganjue") and not _has(s, "use", 2, 2, "shi_ganjue"),
		"Ganjue offers only actual equipped material, ignores normal distance and exhausted quota")
	if _act(s, "use", 0, 2, "shi_ganjue"):
		_ok(s._sha_used == 1 and s.view_for(2).players[2].hp == 3 and s._players[2].hand.has(8) and s._discard.has(0)
			and _native_event(s, "shi_ganjue", 1394), "lacking a hand card in the material's suit prevents response, but the defender's Shan stays put")

	s = _fixture([834, 9, 11, 10, 14],
		{0: [["diamond", 1, "bagua"]], 2: [["diamond", 8, "shan"]]})
	if _act(s, "use", 0, 0) and _act(s, "use", 0, 2, "shi_ganjue"):
		_ok(_d(s).kind == "dodge" and _has(s, "respond", 8), "a matching-suit hand permits normal dodge")
		_act(s, "respond", 8)

	s = _fixture([834, 3, 9, 10, 14],
		{0: [["heart", 1, "shan"], ["heart", 2, "shan"]], 1: [["club", 4, "sha"]]},
		[FILL, FILL, ["heart", 7, "zhuge"]])
	if not (_act(s, "end") and _act(s, "select", 0, 0, "shi_zhuji")):
		return
	_ok(_d(s).stage == "zhu_reward" and s.view_for(0).players[0].weapon.id == 22 and s._discard.has(0) and s._discard.has(1),
		"all same-suit hand cards are paid; actually use the matching equipment before counting")
	if _act(s, "shield", -1, 0, "shi_zhuji"):
		var hp := int(s.view_for(0).players[0].hp)
		_ok(s.view_for(4).players[0].shield == 1, "one armor point is public and independent of the equipment slot")
		if _act(s, "use", 4, 0):
			var hit: Dictionary = _events(s, "damage").back()
			_ok(s.view_for(0).players[0].hp == hp and s.view_for(4).players[0].shield == 0
				and hit.amount == 1 and hit.hp_loss == 0 and hit.shield_absorbed == 1,
				"armor absorbs HP loss without changing the actual damage event")


func _xiahoushang() -> void:
	var s := _fixture([836, 9, 11, 10, 14])
	if not (_act(s, "strip") and _act(s, "choose_peer", -1, 2) and _act(s, "hidden", -1, 2)
			and _act(s, "hidden", -1, 2) and _act(s, "fire") and _act(s, "choose_peer", -1, 2)):
		return
	var skipped := _events(s, "phase_skipped").filter(func(ev: Dictionary) -> bool: return ev.get("skill") == "shi_tanfeng")
	_ok(skipped.size() == 2 and skipped[0].phase == "draw" and skipped[1].phase == "play" and s.view_for(2).hand.size() == 2
		and s.view_for(2).players[2].hp == 3 and _events(s, "damage").back().nature == "fire" and not _has(s, "fire"),
		"independent preparations can name the same seat, then skip draw and play using the post-action values")
	s = _fixture([836, 9, 11, 10, 14], {}, [], [2, 4, 4, 4, 3])
	if _act(s, "fire") and _act(s, "choose_peer", -1, 1) and _act(s, "pass"):
		_ok(_events(s, "phase_skipped").is_empty() and _d(s).kind == "play", "the new target HP is still higher; neither phase is skipped")


func _wangchang() -> void:
	var s := _fixture([3, 846, 9, 11, 10], {0: [["club", 1, "sha"], ["club", 2, "juedou"]]})
	if _act(s, "use", 0, 1) and _act(s, "draw", -1, 1, "shi_shepan"):
		_ok(s.view_for(1).players[1].hp == 3 and _emitted(s, "card_ineffective", "shi_shepan"), "equal hands after the draw cancel only Wang Chang's hit")
		if _act(s, "use", 1, 1):
			_ok(_d(s).effect != "shi_shepan" and s.view_for(1).players[1].hp == 2, "different name still cannot invoke a second time in the same turn")

	s = _fixture([3, 846, 9, 11, 10], {0: [["club", 1, "nanman"]]})
	if _act(s, "use", 0, 0):
		_ok(_d(s).stage == "she_choice" and _find(s, "hidden", -1, 0, "shi_shepan").card < 0, "target-lock branch cannot inspect the caster's hand")
		if _act(s, "hidden", -1, 0):
			_ok(_events(s, "damage").size() == 3 and s.view_for(0).players[1].hp == 3
				and not _events(s, "deck_top").back().has("shown"), "AOE refusal only protects the owner and does not publish the placed card")

	s = _fixture([3, 9, 846, 11, 10], {
		0: [["club", 1, "sha"], ["club", 2, "sha"]], 1: [["heart", 8, "tao"]], 4: [["heart", 9, "tao"]]},
		[], [4, 1, 3, 4, 1])
	if not (_act(s, "use", 0, 1) and _act(s, "respond", 4) and _act(s, "use", 1, 4) and _act(s, "respond", 16)
			and _end_discards(s, 0) and _end_discards(s, 1)):
		return
	var before := int(s.view_for(2).hand.size())
	if _act(s, "select_peer", -1, 2) and _act(s, "select_peer", -1, 3):
		_ok(not _has(s, "select_peer") and _d(s).stage == "kai_select", "two alive seats really entered dying so there are exactly two selections")
		if _act(s, "commit"):
			_ok(s.view_for(2).hand.size() == before + 4 and s.view_for(3).hand.size() == 5 and _native_event(s, "shi_kaiji", 1425),
				"own one-card gain, one bonus for actual non-basic cards, and ordinary phase draw all resolve")
