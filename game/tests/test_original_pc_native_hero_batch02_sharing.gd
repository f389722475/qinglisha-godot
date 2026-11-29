extends "res://tests/test_original_pc_native_hero_batch02_routes.gd"

const HAO7 := "shi_haoshi"
const DI7 := "shi_dimeng"
const XIONG7 := "shi_xiongtu"
const XIAN7 := "shi_xianshuai"
const JIE7 := "shi_jiejie"
const QING7 := "shi_qingshi"
const QUAN7 := "shi_quanchong"
const REN7 := "shi_renxing"


func _run() -> void:
	_sharing_directed()
	print("PC_HERO_BATCH02_SHARING %s checks=%d" % ["PASS" if _failures == 0 else "FAIL", _checks])
	if _failures == 0 and "--stock" in OS.get_cmdline_user_args():
		_batch02_stock()
	quit(int(_failures > 0))


func _sharing_directed() -> void:
	_routes_directed()
	var latest := Roster.roster(Roster.REVISION_B2_V7)
	_ok(latest.size() == 155 and [852, 853, 856, 857].all(func(id: int) -> bool:
		return latest.has(Roster.key(id)) and not Roster.roster(Roster.REVISION_B2_V6).has(Roster.key(id))),
		"new playable profiles do not grow frozen revision 6")
	_haoshi_borrow()
	_haoshi_response()
	_dimeng()
	_xianshuai()
	_xiongtu()
	_jiejie()
	_jiejie_quota()
	_qingshi()
	_quanchong()
	_renxing()


func _lend_only(s: K, peer: int) -> bool:
	for id: int in [1, 2, 3, 20, 21]:
		if not _act(s, "use", id, 0):
			return false
	return _act(s, "end") and _ok(_d(s).get("stage") == "hao_peer", "HaoShi at the actual turn end") \
		and _act(s, "choose_peer", -1, peer, HAO7)


func _haoshi_borrow() -> void:
	var s := _fixture([852, 3, 9, 11, 14], {0: [["club", 1, "sha"]]},
		[FILL, FILL, FILL, FILL, ["club", 5, "sha"], ["heart", 6, "sha"], ["club", 7, "sha"], FILL, FILL, FILL], [3, 4, 4, 4, 3])
	if not _lend_only(s, 1):
		return
	var borrowed: Array = s.view_for(1).get("borrowed_hand", [])
	_ok(borrowed.size() == 1 and borrowed[0].owner == 0 and borrowed[0].cards[0].id == 0
		and s.view_for(2).get("borrowed_hand", []).is_empty() and not s._players[1].hand.has(0)
		and s._players[0].hand == [0] and _native_event(s, HAO7, 1447),
		"lender may choose a higher-HP player; private loan is not possession")
	if not _act(s, "use", 0, 2):
		return
	var used: Dictionary = _events(s, "use").back()
	_ok(used.actor == 1 and used.target == 2 and used.provider == 0 and used.source_skill == HAO7 and s._discard.has(0)
		and s._players[0].hand == [24, 25, 26], "borrowed Sha is used by the borrower; final card loss refills holder to three")
	for id: int in [24, 25, 26]:
		if not _act(s, "use", id, 2):
			return
	_ok(s._players[0].hand == [27, 28, 29] and int(s._players[0].b7_hao_refill) == 2,
		"losing the last lent card twice causes a second genuine refill")
	for id: int in [27, 28, 29]:
		if not _act(s, "use", id, 1):
			return
	_ok(s._players[0].hand.is_empty() and int(s._players[0].b7_hao_refill) == 2
		and s.view_for(1).players[1].offensive_mount.id == 29, "third loss cannot refill; borrowed equipment enters borrower slot")
	if _end_discards(s, 1) and _end_discards(s, 3) and _end_discards(s, 4):
		_ok(s.view_for(0).active == 0 and s.view_for(1).get("borrowed_hand", []).is_empty(), "loan expires at the lender's next actual turn")


func _haoshi_response() -> void:
	var s := _fixture([852, 3, 9, 11, 14], {0: [["heart", 1, "shan"]], 1: [["club", 2, "sha"]]})
	if _lend_only(s, 2) and _act(s, "use", 4, 2) and _act(s, "respond", 0):
		var reply: Dictionary = _events(s, "respond").back()
		_ok(reply.actor == 2 and reply.provider == 0 and reply.source_skill == HAO7 and s._discard.has(0)
			and s.view_for(2).players[2].hp == 4 and s._players[0].hand.size() == 3, "borrowed Shan is a real reply that prevents damage")

	s = _fixture([852, 3, 9, 11, 14], {0: [["heart", 1, "shan"]], 1: [["club", 2, "zhangba"], ["heart", 3, "shan"]]})
	if _lend_only(s, 1) and _act(s, "use", 4, 1) and _act(s, "spear") \
			and _act(s, "select", 0) and _act(s, "select", 5) and _act(s, "aim", -1, 2):
		var used: Dictionary = _events(s, "use").back()
		_ok(used.actor == 1 and used.virtual and used.card == "sha" and s._discard.has(0) and s._discard.has(5)
			and s._players[0].hand.size() == 3, "Spear can use one borrowed and one own physical material without duplicating either")


func _dimeng() -> void:
	var s := _fixture([852, 9, 11, 10, 14], {}, [], [2, 4, 4, 4, 3])
	if not (_act(s, "use", 0, 0) and _act(s, "pc_native_shi_dimeng") and _pick(s, "pair", {"targets": [0, 1]})):
		return
	_ok(s._players[0].hand == [4, 5, 6, 7] and s._players[1].hand == [1, 2, 3, 20, 21] and _d(s).get("amount") == 2
		and _native_event(s, DI7, 1448), "DiMeng swaps real hands, includes self, and prices by lost HP")
	if _act(s, "draw", -1, 0):
		_ok(s._players[0].hand == [4, 5, 6, 7, 22, 23] and not _has(s, "pc_native_shi_dimeng"), "lower post-swap count draws the paid amount once")

	s = _fixture([852, 9, 11, 10, 14], {}, [], [2, 4, 4, 4, 3])
	if _act(s, "use", 0, 0) and _act(s, "pc_native_shi_dimeng") and _pick(s, "pair", {"targets": [0, 1]}) \
			and _act(s, "discard_pay", -1, 0, DI7) and _act(s, "select", 0, 0, DI7):
		_ok(not s._discard.has(0) and _d(s).selected_cards == [0], "uncommitted DiMeng equipment stays in place")
		if not (_act(s, "pass") and _act(s, "discard_pay", -1, 0, DI7)
				and _act(s, "select", 0, 0, DI7) and _act(s, "select", 4, 0, DI7)):
			return
		_ok(s._discard.has(0) and s._discard.has(4) and s._players[0].hand == [5, 6, 7] and s.view_for(0).players[0].offensive_mount.is_empty(),
			"the alternative pays with both real hand and equipment cards and does not draw")


func _xianshuai() -> void:
	var s := _fixture([853, 9, 11, 10, 14],
		{0: [["club", 1, "chitu"], ["club", 2, "sha"], ["club", 3, "sha"], ["heart", 4, "sha"]]},
		[["spade", 5, "sha"], ["heart", 6, "sha"]])
	if not (_act(s, "use", 0, 0) and _act(s, "use", 1, 1)):
		return
	_ok(s._sha_used == 1 and not _has(s, "use", 2, 1) and _has(s, "use", 3, 1) and _has(s, "use", 20, 1),
		"equipment consumes its suit's first use, but fresh suits still bypass spent Sha quota")
	if _act(s, "use", 3, 1):
		_ok(s._sha_used == 1 and not _has(s, "use", 21, 1) and _native_event(s, XIAN7, 1450), "first Sha of a new suit does not consume the quota")

	s = _fixture([853, 9, 11, 10, 14], {0: [["heart", 1, "jiu"], ["heart", 2, "jiu"], ["spade", 3, "jiu"], ["spade", 4, "jiu"]]})
	if _act(s, "use", 0, 0):
		_ok(not s._wine_used, "first Wine of a suit is free")
		if _act(s, "use", 1, 0) and _act(s, "use", 2, 0):
			_ok(s._wine_used and not _has(s, "use", 3, 0), "Wine has the same first-suit gate without clearing an already-used quota")


func _xiongtu() -> void:
	var s := _fixture([853, 9, 11, 10, 14],
		{0: [["club", 1, "sha"], ["heart", 2, "chitu"], ["spade", 3, "chitu"], ["diamond", 4, "chitu"]]})
	if not (_act(s, "pc_native_xiongtu") and _act(s, "choose_peer", -1, 1, XIONG7)):
		return
	_ok(_d(s).get("stage") == "xiong_pick" and _d(s).options.filter(func(o: Dictionary) -> bool:
		return o.action == "reveal_back" and o.card == -1 and not o.has("suit")).size() == 4
		and _events(s, "cards_revealed").is_empty() and not s._hero_turn.has("b7_xiong_uses"),
		"only anonymous slots are selectable and no cards are revealed or use committed yet")
	if not (_act(s, "pass") and _act(s, "choose_peer", -1, 1, XIONG7) and _pick(s, "reveal_back", {"slot": 2})):
		return
	_ok(_d(s).get("amount") == 4 and _events(s, "cards_revealed").back().cards.size() == 1
		and _native_event(s, XIONG7, 1449), "XiongTu counts missing suits from physical discard entries and reveals just one card")
	if not (_act(s, "damage_pay", -1, 1, XIONG7) and _act(s, "select", 1, 0, XIONG7) and _act(s, "pass")):
		return
	_ok(_d(s).get("stage") == "xiong_choice" and s._players[0].hand.has(1), "backing out of payment returns to same revealed card")
	if not _act(s, "damage_pay", -1, 1, XIONG7):
		return
	for id: int in [1, 2, 3, 20]:
		if not _act(s, "select", id, 0, XIONG7):
			return
	_ok(s.view_for(0).players[1].hp == 3 and not _has(s, "pc_native_xiongtu"), "XiongTu's own damage cannot unlock its bonus")
	if not _act(s, "use", 0, 1):
		return
	_ok(s._players[0].hand == [21, 22] and s.view_for(0).players[1].hp == 2
		and s._hero_turn.get("b7_discard_suits", []).size() == 4, "a subsequent actual Sha causes one draw and makes the second use available")
	if _act(s, "pc_native_xiongtu") and _act(s, "choose_peer", -1, 1, XIONG7) and _pick(s, "reveal_back", {"slot": 0}):
		_ok(_d(s).get("amount") == 0, "all four suits in discard make the second cost zero")
		if _act(s, "damage_pay", -1, 1, XIONG7):
			_ok(s.view_for(0).players[1].hp == 1 and not _has(s, "pc_native_xiongtu") and s._players[0].hand == [21, 22],
				"zero payment is genuine and a third attempt is unavailable")

	s = _fixture([853, 9, 11, 10, 14])
	if _act(s, "pc_native_xiongtu") and _act(s, "choose_peer", -1, 1, XIONG7) and _pick(s, "reveal_back", {"slot": 1}):
		var face: Dictionary = _d(s).shown
		if _act(s, "strip_shown", int(face.id), 1, XIONG7):
			_ok(s._discard.has(int(face.id)) and s._players[1].hand.size() == 3, "strip branch moves the exact public reveal")


func _jiejie() -> void:
	var s := _fixture([3, 856, 9, 10, 14], {
		0: [["spade", 1, "chitu"]], 1: [["diamond", 2, "chitu"], ["heart", 3, "chitu"]],
		2: [["spade", 4, "chitu"], ["diamond", 5, "chitu"], ["heart", 6, "chitu"]]},
		[FILL, FILL, FILL, FILL, FILL, FILL, FILL, FILL, ["heart", 7, "sha"]])
	if not _act(s, "pc_native_jiejie", -1, 1, JIE7):
		return
	var chooser := s.view_for(1)
	_ok(chooser.decision.get("materials", []).size() == 6 and chooser.decision.get("actor") == 1
		and s.view_for(0).decision.is_empty() and s.view_for(2).decision.is_empty()
		and _events(s, "cards_revealed").is_empty(), "JieJie secretly presents the user's physical hand only to Xin")
	if not _pick(s, "suit", {"suit": "heart"}):
		return
	_ok(s._players[0].hand.has(28) and s._players[0].hand.size() == 8 and s._players[1].hand.size() == 5
		and _native_event(s, JIE7, 1454) and _native_event(s, QING7, 1455) and not _has(s, "pc_native_jiejie"),
		"an absent suit obtains the actual matching stock card; allied QingShi both draw")
	if not _end_discards(s, 0):
		return
	var before: int = s._players[1].hand.size()
	if not (_act(s, "pc_native_jiejie", -1, 1, JIE7) and _pick(s, "suit", {"suit": "club"})):
		return
	_ok(s._players[1].hand.size() == before and int(s._players[1].b7_jie_rewards) == 2,
		"self selection discards two off-suit cards and earns the two same-seat draws")
	if _end_discards(s, 1) and _act(s, "pc_native_jiejie", -1, 1, JIE7) and _pick(s, "suit", {"suit": "club"}):
		_ok(_d(s).get("kind") == "play" and s._players[2].hand.size() == 3 and int(s._players[1].b7_jie_rewards) == 2
			and s._players[1].b7_jie_records[2] == 4, "third unique record may still use the base skill, but cannot reward QingShi this round")


func _jiejie_quota() -> void:
	var bypass := _fixture([9, 856, 11, 10, 14])
	if _act(bypass, "pc_native_jiejie", -1, 1, JIE7) and _act(bypass, "pass"):
		_ok(not bypass._players[0].has("b7_jie_suit") and bypass._discard.is_empty()
			and not _has(bypass, "pc_native_jiejie") and bypass._players[1].b7_jie_records[0] == 1,
			"declining suit does not change cards or quotas, but the private review still happened")

	var s := _fixture([9, 856, 11, 10, 14],
		{0: [["club", 1, "sha"], ["heart", 2, "sha"], ["heart", 3, "sha"], ["spade", 4, "chitu"]]},
		[FILL, FILL, FILL, ["spade", 5, "sha"]])
	if not (_act(s, "use", 0, 4) and _act(s, "pc_native_jiejie", -1, 1, JIE7) and _pick(s, "suit", {"suit": "heart"})):
		return
	_ok(s._players[0].hand.has(23) and _has(s, "use", 23, 4, "qixi")
		and not _d(s).options.any(func(op: Dictionary) -> bool: return op.card == 23 and op.effective == "sha")
		and _has(s, "use", 1, 4) and s._discard.has(3), "only the selected suit ignores quota; other suits are discarded or still gated")
	if _act(s, "use", 1, 4) and _act(s, "use", 2, 4):
		_ok(s._sha_used == 3, "JieJie ignores the cap for its suit but still records real Sha uses")


func _qingshi() -> void:
	var s := _fixture([3, 856, 2, 11, 14], {0: [["club", 1, "sha"]]})
	if not (_act(s, "use", 0, 1) and _act(s, "choose_peer", -1, 2, QING7)):
		return
	_ok(_d(s).get("stage") == "qing_self" and _has(s, "discard", 4, 1, QING7), "opposing identity camp takes the discard branch after damage")
	if _act(s, "discard", 4, 1, QING7) and _act(s, "hidden", -1, 2, QING7):
		_ok(s._discard.has(4) and s._players[2].hand.size() == 3 and s._players[1].hand.size() == 3
			and _native_event(s, QING7, 1455), "opposite camp loses one actual card each without revealing the target's hand")


func _quanchong() -> void:
	var s := _fixture([857, 9, 11, 10, 14], {0: [["spade", 1, "qinggang"]]}, [], [3, 4, 4, 4, 3])
	if not (_act(s, "use", 0, 0) and _end_discards(s, 0)):
		return
	_ok(_d(s).get("stage") == "ren_choice" and s._players[0].hand.is_empty() and s._discard.has(0)
		and s.view_for(0).players[0].weapon.is_empty() and _native_event(s, QUAN7, 1456),
		"end-phase QuanChong discards all actual hand/equipment after ordinary trimming; only the former activates RenXing")
	if not _act(s, "draw", -1, 0, REN7):
		return
	_ok(s.view_for(0).turn == 2 and s.view_for(0).active == 0 and s.view_for(0).round == 1
		and s.view_for(0).players[0].hp == 2 and s._players[0].hand.size() == 4 and _native_event(s, REN7, 1457),
		"RenXing draws twice for self; actual extra turn loses HP and preserves the original round")
	if _end_discards(s, 0):
		_ok(s.view_for(0).turn == 3 and s.view_for(0).active == 1 and s.view_for(0).round == 1,
			"same round cannot schedule a second QuanChong; original successor is preserved")

	s = _fixture([857, 9, 11, 10, 14], {}, [], [4, 3, 3, 3, 3])
	if _end_discards(s, 0) and _act(s, "pass"):
		_ok(s.view_for(0).turn == 2 and s.view_for(0).players[0].hp == 4,
			"a unique highest HP on entry avoids the extra-turn HP loss")


func _renxing() -> void:
	var s := _fixture([3, 857, 9, 10, 14],
		{0: [["club", 1, "juedou"], ["spade", 2, "guohe"], ["heart", 3, "guohe"], ["spade", 4, "sha"]],
			2: [["club", 5, "sha"]]})
	if not (_act(s, "use", 3, 4) and _act(s, "use", 0, 2) and _act(s, "respond", 8) and _act(s, "use", 1, 2) and _act(s, "hidden")):
		return
	_ok(_d(s).get("stage") == "ren_choice" and _d(s).get("actor") == 1, "a real strip, not earlier Sha or Duel resolution, is the first non-phase discard")
	if not _act(s, "strip", -1, -1, REN7):
		return
	_ok(not _has(s, "choose_peer", -1, 0) and not _has(s, "choose_peer", -1, 2) and _has(s, "choose_peer", -1, 3),
		"both actual Sha users and actual Sha responders are excluded from the strip")
	if not (_act(s, "choose_peer", -1, 3, REN7) and _act(s, "pass") and _act(s, "pass")):
		return
	_ok(_d(s).get("stage") == "ren_choice" and not s._players[1].has("b7_ren_count"), "backtracking does not spend RenXing's round quota")
	if _act(s, "strip", -1, -1, REN7) and _act(s, "choose_peer", -1, 3, REN7) and _act(s, "hidden", -1, 3, REN7) \
			and _act(s, "use", 2, 3) and _act(s, "hidden"):
		_ok(_d(s).get("kind") == "play" and int(s._players[1].b7_ren_count) == 1 and s._players[3].hand.size() == 2,
			"real target payment happens once and another non-phase discard this turn does not trigger again")
