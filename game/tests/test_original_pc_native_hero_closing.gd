extends "res://tests/test_original_pc_native_hero_batch01.gd"
## Directed closing-cohort fixtures: decisions use the public submit contract.
const LEDGER := "pc_hero_ledger_choice"
const BOARD := "pc_hero_ledger_play"
const CYCLE := "pc_hero_cycle_choice"
const CYCLE_PLAY := "pc_hero_cycle_play"
const RESTRICTION := "pc_native_restriction_choice"
const RESTRICT_PLAY := "pc_native_restriction_start"


func _run() -> void:
	_restriction_cases()
	_shenshi_and_jianxiang()
	_chenglve_shicai()
	_mingren_zhenliang()
	_rong_and_pile_moves()
	_yuanshu_variants()
	_jie_xiahoudun()
	_bluff_cases()
	_yijue_cases()
	_avatar_fixtures()
	print("PC_HERO_CLOSING_REGRESSIONS %s checks=%d" % ["PASS" if _failures == 0 else "FAIL", _checks])
	quit(int(_failures > 0))


func _holds(s: K, seat: int, id: int) -> bool:
	return s.view_for(seat).hand.any(func(row: Dictionary) -> bool: return row.id == id)


func _actor(s: K, who: int, kind := "") -> bool:
	return s.waiting_seat() == who and (kind.is_empty() or _d(s).kind == kind)


func _restriction_cases() -> void:
	var s := _fixture([3, 48, 463, 7, 419], {0: [["club", 1, "guohe"], ["heart", 2, "guohe"],
		["heart", 3, "lebu"], ["club", 4, "tiesuo"]]}, [FILL, FILL])
	_ok(not _has(s, "use", 0, 1) and _has(s, "use", 1, 1), "Weimu forbids black, not red, trick targeting")
	_ok(not _has(s, "use", 2, 2) and _has(s, "use", 3, 2), "Qianjie denies delayed placement, but chain can declare")
	if _act(s, "use", 3, 2):
		_ok(not s.view_for(0).players[2].linked and _emitted(s, "skill", "qianjie"), "Qianjie actually refuses the link")
	s = _fixture([465, 3, 5, 7, 11], {0: [["club", 1, "sha"], ["heart", 2, "sha"], ["spade", 3, "sha"],
		["club", 4, "zhuge"]], 2: [["club", 8, "shan"]]})
	if _act(s, "use", 0, 1) and _act(s, RESTRICT_PLAY, -1, 2, "xiongluan"):
		_ok(not _has(s, "use", 3) and _has(s, "use", 1, 2) and not _has(s, "use", 1, 1), "Xiongluan closes own equipment and grants target-only range/quota")
		if _act(s, "use", 1, 2):
			_ok(s.view_for(0).players[2].hp == 3 and _holds(s, 2, 8), "Locked hand cannot respond with a real Shan")
	s = _fixture([301, 3, 5, 7, 11], {0: [["club", 1, "sha"], ["club", 2, "sha"]], 1: [["heart", 5, "shan"]], 2: [["heart", 6, "shan"]]})
	if _act(s, "use", 0, 1) and _act(s, "respond", 4) and _act(s, "use", 1, 2):
		_ok(s.view_for(0).players[2].hp == 2 and s.view_for(0).players[0].hp == 4 and _holds(s, 2, 8),
			"Liyong bypasses response and adds damage; living target makes source lose HP")
	s = _fixture([303, 3, 5, 7, 11], {0: [["club", 1, "sha"]], 1: [["heart", 5, "shan"], ["club", 5, "guohe"]]},
		[FILL, FILL, ["club", 7, "tao"]])
	if _act(s, "use", 0, 1) and _act(s, "invoke", -1, 1, "jie_tieqi") and _act(s, "discard", 5) and _act(s, "respond", 4):
		_ok(s.view_for(0).players[1].hp == 4, "Discard of same suit actually restores this target's dodge")
	s = _fixture([3, 416, 5, 7, 11], {0: [["club", 1, "sha"], ["club", 2, "guohe"]]})
	if _act(s, "use", 0, 1) and _act(s, "invoke", -1, 0, "juzhan"):
		_ok(not _has(s, "use", 1, 1) and s.view_for(1).hand.size() == 5, "Juzhan locks only future declarations and both draws resolve")
	s = _fixture([419, 3, 5, 7, 11], {0: [["club", 1, "guohe"]]})
	_ok(not _has(s, "use", 0, 2) and _has(s, "use", 0, 1), "Chezheng takes the target's attack reach, not the source's")
	if _act(s, "end") and _act(s, "choose_peer", -1, 2, "chezheng") and _act(s, "hidden"):
		while _actor(s, 0, "discard"):
			if not _act(s, "discard"):
				return
		if _act(s, "reward", -1, -1, "kuizhu") and _act(s, "choose_peer", -1, 2) and _act(s, "commit"):
			_ok(_emitted(s, "skill", "kuizhu"), "Kuizhu resolves after actual hand-limit discard")
	s = _fixture([48, 3, 5, 7, 11], {0: [["club", 1, "sha"]], 2: [["heart", 7, "tao"]]}, [], [4, 1, 4, 3, 4])
	if _act(s, "use", 0, 1):
		_ok(not s.view_for(0).players[1].alive and _holds(s, 2, 8), "Wansha suppresses non-dying other player's Peach, not ownership")
	s = _fixture([463, 3, 5, 7, 11])
	s._players[0].v5_closed = ["weapon", "armor", "offensive_mount", "defensive_mount"]
	s._choice = {}
	s._hero_turn = {}
	s._phase = "prepare"
	s._pump()
	_ok(s._has_skill(0,"huairou") and not s._has_skill(0,"jueyan") and s.view_for(0).players[0].hp > 1,
		"Poshi requires all four enabled slots, not a treasure slot absent from the pinned military deck")


func _shenshi_and_jianxiang() -> void:
	var s := _fixture([420, 3, 5, 7, 11], {0: [["club", 1, "chitu"]]}, [], [4, 1, 4, 3, 4])
	if _act(s, BOARD, -1, 1, "shenshi") and _act(s, "select", 0, -1, "shenshi"):
		_ok(not s.view_for(0).players[1].alive and _d(s).effect == "shenshi", "Shenshi yang real gift then fatal damage opens replenishment")
		_act(s, "choose_peer", -1, 4, "shenshi")
	s = _fixture([3, 420, 5, 7, 11], {0: [["club", 1, "sha"]]})
	if _act(s, "use", 0, 1):
		_ok(_actor(s, 1, LEDGER) and _d(s).effect == "jianxiang" and not _has(s, "choose_peer", -1, 0), "Jianxiang offers only tied minimum-hand seats, never the larger hand")
		if _act(s, "choose_peer", -1, 2):
			_ok(s.view_for(2).hand.size() == 5 and s.view_for(0).players[1].hp == 2, "Jianxiang resolves before the incoming Sha hits")


func _chenglve_shicai() -> void:
	var s := _fixture([421, 3, 5, 7, 11], {0: [["heart", 1, "sha"], ["heart", 2, "sha"], ["heart", 3, "chitu"],
		["spade", 4, "chitu"]]})
	_ok(_holds(s, 0, 44) and _holds(s, 0, 43) and not _holds(s, 0, 20), "Cunmu takes real bottom cards for phase draw, not the initial deal")
	if _act(s, CYCLE_PLAY, -1, -1, "chenglve") and _act(s, "select", 2) and _act(s, "select", 3):
		_ok(_has(s, "use", 0, 2) and not _holds(s, 0, 2), "Chenglve enables actual same-suit Sha outside ordinary range")
		if _act(s, "use", 0, 2) and _act(s, "deck_top", 0, -1, "shicai"):
			_ok(s._deck[0] == 0 and not _holds(s, 0, 0) and _holds(s, 0, 41), "Shicai reclaims ordering to top; Cunmu reward still comes from bottom")
			if _act(s, "use", 1, 4):
				_ok(not _has(s, "deck_top") and _d(s).kind == "play", "Two same-type completed Sha trigger Shicai only once")


func _mingren_zhenliang() -> void:
	var s := _fixture([422, 3, 5, 7, 11], {0: [["heart", 1, "shan"], ["heart", 2, "chitu"], ["spade", 3, "chitu"], ["heart", 4, "shan"]],
		1: [["spade", 1, "sha"]]}, [], [3, 3, 4, 3, 4])
	if _act(s, "select", 0, -1, "mingren"):
		var own: Dictionary = s.view_for(0).players[0].general_piles
		var other: Dictionary = s.view_for(1).players[0].general_piles
		_ok(own.ren.faces[0].id == 0 and not other.ren.has("faces") and not _holds(s, 0, 0), "Mingren reserves a real and private extra starting card")
		if _act(s, BOARD, -1, 1, "zhenliang"):
			_ok(not _has(s, "select", 2) and _d(s).remaining == 1, "Zhenliang red cost matches Ren, at least one even on equal HP")
			if _act(s, "select", 1) and _act(s, "end"):
				while _actor(s, 0, "discard"):
					if not _act(s, "discard", int(s._players[0].hand.back())):
						return
				if not (_act(s, "pass") and _act(s, "use", 4, 0) and _act(s, "respond", 3)):
					return
				if _act(s, "choose_peer", -1, 2, "zhenliang"):
					_ok(s.view_for(2).hand.size() == 5 and not _holds(s, 0, 3), "Off-turn basic response completes, then Yin draws for selected seat")


func _rong_and_pile_moves() -> void:
	var s := _fixture([456, 3, 5, 7, 11], {0: [["club", 1, "guohe"], ["heart", 2, "guohe"]]})
	if _act(s, "use", 0, 1) and _act(s, "hidden") and _act(s, "use", 1, 2) and _act(s, "choose_peer", -1, 4, "zhengrong"):
		if _act(s, "hidden"):
			_ok(s.view_for(0).players[0].general_piles.rong.count == 1 and s.view_for(4).hand.size() == 3, "Second targeted use parks an actual other card")
	# Set a controlled turn-entry state to isolate the awakening without waiting three rounds.
	s = _fixture([456, 3, 5, 7, 11])
	var stored: Array = []
	for i in 3:
		stored.append(int(s._deck.pop_front()))
	s._players[0].v5_piles = {"rong": stored.duplicate()}
	s._players[4].alive = false
	s._choice = {}
	s._hero_turn = {}
	s._phase = "prepare"
	s._players[1].weapon = s._new_physical_card(["club", 1, "zhuge"])
	s._pump()
	if _act(s, "old_rong", int(stored[0]), -1, "hongju") and _act(s, "select", 0) and _act(s, "commit"):
		_ok(_holds(s, 0, int(stored[0])) and s._players[0].v5_piles.rong.size() == 3
			and "qingce" in s.view_for(0).players[0].gained_skills, "Hongju swaps equal material and grants Qingce after max-HP loss")
		if _act(s, BOARD, -1, -1, "qingce") and _act(s, "select", 0) and _act(s, "remove_weapon", -1, 1):
			_ok(s.view_for(0).players[1].weapon.is_empty() and s._players[0].v5_piles.rong.size() == 2, "Qingce removes actual field card, never hand, after its cost")
	s = _fixture([459, 3, 5, 7, 11], {0: [["club", 1, "zhuge"], ["heart", 2, "shan"]]})
	if _act(s, "select", 0, -1, "kongsheng") and _act(s, "select", 1) and _act(s, "commit"):
		_ok(_d(s).effect == "liangyin" and not s.view_for(1).players[0].general_piles.kongsheng.has("faces"),
			"Two cards parked atomically create one Liangyin offer without leaking faces")
		if _act(s, "choose_peer", -1, 2) and _end_discards(s, 0) and _act(s, "pile_equip", 0, 0, "kongsheng"):
			_ok(s.view_for(0).players[0].weapon.get("id") == 0 and _holds(s, 0, 1) and _emitted(s, "general_take"), "Kongsheng uses equipment via ordinary equip pipeline and returns remaining physical card")


func _yuanshu_variants() -> void:
	var s := _fixture([467, 23, 5, 7, 11], {0: [["club", 1, "sha"], ["club", 2, "guohe"]]})
	_ok(s.view_for(0).hand.size() == 7, "Zhongdi Yongsi draws by three surviving factions")
	if _end_discards(s, 0):
		if _act(s, "select", 0, -1, "weidi_zhongdi") and _act(s, "choose_peer", -1, 1):
			_ok(_holds(s, 1, 0) and _d(s).effect != "weidi_zhongdi", "Weidi transfers an actual phase discard once per other Qun player")
	s = _fixture([100, 3, 5, 7, 11])
	s._players[0].v5_jixi_count = 2
	if _act(s, "end") and _act(s, "discard", 0, -1, "jie_yongsi"):
		while _actor(s, 0, "discard"):
			if not _act(s, "discard"):
				return
		if _act(s, "wangzun", -1, -1, "jixi_awakening"):
			_ok(s.view_for(0).players[0].max_hp == 6 and "wangzun" in s.view_for(0).players[0].gained_skills,
				"Third own turn with no HP loss awakens the shared native Wangzun")
	s = _fixture([1, 100, 5, 7, 11], {2: [["club", 1, "sha"]]})
	s._players[1].v5_jixi_count = 2
	if _end_discards(s, 0) and _act(s, "end") and _act(s, "discard", 4, -1, "jie_yongsi"):
		while _actor(s, 1, "discard"):
			if not _act(s, "discard"):
				return
		if _act(s, "lord_skills", -1, -1, "jixi_awakening"):
			_ok(s._native_lord_eligible(1,"jijiang") and s.view_for(1).players[1].role != "zhu",
				"Acquiring the actual lord's skill does not replace the actor's identity")
			for seat in [2,3,4,0]:
				if not _act(s, "end"):
					return
				while _actor(s, seat, "discard"):
					if not _act(s, "discard", int(s._players[seat].hand.back())):
						return
			if _act(s, "pc_lord_request", -1, 0, "jijiang") and _act(s, "respond", 8):
				var used: Dictionary = _events(s,"use").back()
				_ok(used.actor == 1 and used.provider == 2 and used.target == 0, "Copied Jijiang really obtains a Shu ally's Slash")


func _jie_xiahoudun() -> void:
	var s := _fixture([3, 313, 5, 7, 11], {0: [["club", 1, "sha"]]}, [FILL, FILL, ["heart", 4, "shan"]])
	if _act(s, "use", 0, 1) and _act(s, "invoke", -1, -1, "jie_ganglie"):
		_ok(s.view_for(0).players[0].hp == 4 and _events(s,"judge").back().red, "Red Jie Ganglie deals damage after original hit")
	s = _fixture([1, 313, 5, 7, 11])
	if _act(s, "pc_rende_gift", -1, -1, "rende"):
		var d := _d(s)
		if not _ok(d.effect == "rende", "Rende enters material selection"):
			return
		if _act(s, "select", 0) and _act(s, "give", -1, 1):
			_ok(_actor(s, 1, LEDGER) and _d(s).effect == "qingjian", "A non-draw gain opens Qingjian even though it is an outside turn")
			if _act(s, "select", 4) and _act(s, "commit"):
				_ok(not s.view_for(0).players[1].general_piles.qingjian.has("faces"), "Qingjian material stays private")
				if _end_discards(s, 0):
					_ok(s.view_for(1).players[1].general_piles.qingjian.count == 1, "Qingjian waits past the acquisition turn end")
					if _end_discards(s, 1) and _act(s, "select", 4, -1, "qingjian") and _act(s, "choose_peer", -1, 3):
						_ok(_holds(s, 3, 4) and not s.view_for(1).players[1].get("general_piles", {}).has("qingjian"),
							"Next full turn end transfers the exact reserved hand card")


func _declare_bluff(s: K, card: int, effect: String, target := -1, nature := "") -> bool:
	if not (_act(s, "pc_hero_guhuo_begin") and _act(s, "bluff_pay", card)):
		return false
	var d := _d(s)
	for option: Dictionary in d.options:
		if option.action == "bluff_declare" and option.effective == effect and (target < 0 or int(option.target) == target) and option.get("nature", "") == nature:
			return _ok(s.submit(int(d.actor), int(d.request_id), int(d.revision), option.id).ok and s.audit_zones().is_empty(), "bluff declaration uses original card")
	return _ok(false, "guhuo declaration not listed: " + effect)


func _no_more_doubts(s: K) -> bool:
	for _i in 8:
		if _d(s).get("bluff_stage") != "ask_doubt":
			return true
		if not _act(s, "pass"):
			return false
	return _ok(false, "bluff has at most seven questioners")


func _bluff_cases() -> void:
	var s := _fixture([33, 3, 5, 7, 11])
	if _declare_bluff(s, 0, "juedou", 1):
		var d := _d(s)
		var claim: Dictionary = _events(s, "bluff_declared").back()
		_ok(d.actor == 1 and d.declared == "juedou" and not claim.has("shown") and not claim.has("material")
			and d.options.all(func(op: Dictionary) -> bool: return int(op.card) == -1)
			and s.view_for(2).decision.is_empty() and not _holds(s, 0, 0), "Others see only the declared card; the material is debited and private")
		if _act(s, "doubt") and _act(s, "doubt") and _no_more_doubts(s):
			var reveal: Dictionary = _events(s,"bluff_reveal").back()
			_ok(not reveal.truth and not reveal.accepted and reveal.shown.id == 0 and reveal.challengers == [1, 2]
				and s.view_for(1).hand.size() == 5 and s.view_for(2).hand.size() == 5 and _events(s,"use").is_empty() and s._discard.has(0),
				"Standard false challenge pays every questioner and never uses the declared Duel")
	s = _fixture([33, 3, 5, 7, 11], {0: [["spade", 1, "sha"]]})
	if _declare_bluff(s, 0, "sha", 1) and _act(s, "doubt") and _no_more_doubts(s):
		_ok(_events(s, "bluff_reveal").back().truth and _events(s, "bluff_void").size() == 1 and _events(s, "damage").is_empty()
			and s.view_for(0).players[1].hp == 3 and _has(s, "pc_hero_guhuo_begin"), "Standard true nonheart loses HP but is void; old Guhuo not once per turn")
	s = _fixture([33, 3, 5, 7, 11], {0: [["heart", 1, "sha", "fire"]]})
	if _declare_bluff(s, 0, "sha", 1, "fire") and _act(s, "doubt") and _no_more_doubts(s):
		_ok(_events(s,"bluff_reveal").back().accepted and _events(s,"damage").back().nature == "fire"
			and s.view_for(0).players[1].hp == 2, "Standard truthful heart resolves the declared elemental Sha after HP penalty")
	s = _fixture([211, 3, 5, 7, 11], {0: [["club", 1, "sha"]]}, [], [4, 2, 4, 3, 4])
	if _declare_bluff(s, 0, "sha", 1) and _act(s, "doubt"):
		var p: Dictionary = s.view_for(0).players[1]
		_ok(p.hp == 1 and "chanyuan" in p.gained_skills and not s._has_skill(1, "paoxiao") and s._has_skill(1, "chanyuan")
			and _events(s, "bluff_reveal").back().challengers == [1] and not _has(s, "pc_hero_guhuo_begin"), "Jie Guhuo stops at first doubt; curse persists and suppresses other skills at one HP")
	s = _fixture([3, 211, 5, 7, 11], {0: [["club", 1, "sha"], ["spade", 2, "sha"]]})
	if _act(s, "use", 0, 1) and _act(s, "pc_hero_guhuo_reply", -1, -1, "jie_guhuo") and _act(s, "bluff_pay", 4) and _no_more_doubts(s):
		var response: Dictionary = _events(s,"respond").back()
		_ok(response.card == "shan" and response.get("bluff_facedown", false) and not response.has("shown") and _events(s,"bluff_reveal").is_empty()
			and s.view_for(0).players[1].hp == 3 and s._discard.has(4), "Unchallenged response counts as Shan with no material face in public")
		if _act(s, "use", 1, 1):
			_ok(s.waiting_seat() == 0 and s.view_for(0).players[1].hp == 2, "Jie Guhuo cannot defend twice in the same turn")
	s = _fixture([3, 211, 5, 7, 11], {0: [["club", 1, "guohe"]]})
	if _act(s, "use", 0, 2) and _act(s, "pc_hero_guhuo_reply") and _act(s, "bluff_pay", 4) and _no_more_doubts(s):
		_ok(s.view_for(2).hand.size() == 4 and _events(s, "nullified").size() == 1 and s._discard.has(4),
			"Phantom Wuxie goes through actual nullification chain and zone settlement")


func _yijue_cases() -> void:
	var s := _fixture([2, 3, 5, 7, 11], {0: [["heart", 6, "shan"], ["club", 3, "shan"]]})
	var p: Dictionary = s.view_for(0).players[0].profile
	_ok(p.source_spell_ids == [16042, 33] and p.spell_ids == [33] and p.appearance_spell_ids == [16042]
		and not s._has_skill(0, "16042") and not _has(s,"use",1,1,"wusheng"), "Keep 16042 in provenance only, red material is required")
	if _act(s,"use",0,1,"wusheng"):
		_ok(_events(s,"damage").back().native_use_spell_id == 33, "Wusheng emits damage provenance for appearance without applying an extra combat effect")
	s = _fixture([300, 3, 5, 7, 11], {0: [["club", 1, "chitu"], ["heart", 2, "sha"], ["diamond", 3, "shan"]],
		1: [["spade", 9, "chitu"], ["heart", 8, "shan"]]})
	_ok(_has(s, "use", 2, 2, "jie_wusheng") and not _has(s, "use", 1, 2), "Jie Wusheng diamond slash unlimited distance, heart follows normal range")
	if _act(s, RESTRICT_PLAY, -1, 1, "yijue") and _act(s, "discard", 0) and _act(s, "reveal_hand", 4):
		_ok(s.view_for(0).players[1].hand_use_locked and s.view_for(0).players[1].nonlocked_disabled
			and s._has_skill(1,"paoxiao") and _holds(s,1,4), "Black Yijue keeps shown card in hand and disables only nonlocked skills")
		if _act(s, "use",1,1):
			_ok(s.view_for(1).players[1].hp == 2 and _holds(s,1,5), "Heart Slash gains damage against the marked target who cannot spend hand Shan")
	s = _fixture([300, 3, 5, 7, 11], {1: [["heart", 8, "shan"]]}, [], [4, 3, 4, 3, 4])
	if _act(s, RESTRICT_PLAY, -1, 1, "yijue") and _act(s, "discard", 0) and _act(s, "reveal_hand", 4) and _act(s, "grant_heal", -1, 1):
		_ok(_holds(s,0,4) and s.view_for(1).players[1].hp == 4 and not s.view_for(0).players[1].has("hand_use_locked"),
			"Red Yijue actually transfers the shown material and optionally heals")


func _avatar_setup(id: int, groups: Dictionary) -> Dictionary:
	var deck: Array = []
	for i in 47:
		deck.append(FILL)
	return {"heroes": [Roster.key(id), Roster.key(3), Roster.key(5), Roster.key(7), Roster.key(11)],
		"roles": ["zhu", "zhong", "fan", "nei", "fan"], "deck": deck, "avatar_pools": groups}


func _avatar_pick(s: K, action: String, native_id := 0) -> bool:
	var d := _d(s)
	for op: Dictionary in d.get("options", []):
		if op.action == action and (native_id == 0 or int(op.get("avatar_id", 0)) == native_id):
			return _ok(s.submit(s.waiting_seat(), d.request_id, d.revision, op.id).ok and s.audit_zones().is_empty(), "native avatar " + action)
	return _ok(false, "native avatar action missing: " + action)


func _avatar_fixtures() -> void:
	_ok(not K.new().start_military_hero_batch(17, Roster.key(56), Army.FIVE)
		and not K.new().start_military_hero_batch(17, Roster.key(480), Army.EIGHT), "Both Zuo Ci remain excluded from stock pools without authority")
	var pool := [9, 10, 12, 13, 14, 22, 23, 24, 25, 39]
	var s := K.new()
	_ok(not s.start_military_hero_batch(27, Roster.key(56), Army.FIVE, _avatar_setup(56, {"classic":[9,10,11,12,1100]})),
		"Reject an unknown fixture pool ID rather than silently replacing it")
	if not _ok(s.start_military_hero_batch(27, Roster.key(56), Army.FIVE, _avatar_setup(56, {"classic":pool})), "Classic Zuo Ci explicit pool fixture starts"):
		return
	var p: Dictionary = s.view_for(0).players[0].avatar
	var first := int(p.pool[0])
	var second := int(p.pool[1])
	_ok(p.pool.size() == 2 and p.form == 0 and not s.view_for(1).players[0].avatar.has("pool")
		and s.view_for(1).decision.is_empty(), "The two dealt avatars are private until a form is selected")
	if not (_avatar_pick(s,"avatar_select",first) and _avatar_pick(s,"avatar_pick_skill",first)):
		return
	p = s.view_for(1).players[0].avatar
	var ability := String(p.skill)
	var meta := Roster.profile(Roster.key(first))
	_ok(p.form == first and s._has_skill(0, ability) and s._effective_faction(0) == meta.faction
		and s._visible_sex(0) == int(meta.female) and s._has_skill(0,"huashen"),
		"A single real skill is borrowed while the public form changes sex and faction, but not base identity")
	if _avatar_pick(s,"avatar_change") and _avatar_pick(s,"avatar_select",second) and _avatar_pick(s,"avatar_pick_skill",second):
		var after: Dictionary = s.view_for(1).players[0].avatar
		_ok(after.form == second and s._has_skill(0,String(after.skill)) and (after.skill == ability or not s._has_skill(0,ability)),
			"Changing form removes the prior temporary skill")
		_ok(Replay.validate_replay(s.replay_record(), true).ok and not Replay.validate_replay(s.replay_record(), false).ok, "Explicit pools replay only when fixtures are allowed")
	s = K.new()
	var configured := [9, 10, 12, 13, 14, 22, 23, 24, 25, 39, 301, 303]
	if not _ok(s.start_military_hero_batch(37, Roster.key(480), Army.FIVE, _avatar_setup(480, {"jie":configured})), "Jie Zuo Ci explicit pool fixture starts"):
		return
	p = s.view_for(0).players[0].avatar
	_ok(p.pool.size() == 3, "Jie Huashen deals three choices")
	if _avatar_pick(s, "avatar_select", int(p.pool[0])) and _avatar_pick(s, "avatar_pick_skill") and _avatar_pick(s,"avatar_reset"):
		var now: Dictionary = s.view_for(0).players[0].avatar
		_ok(not _d(s).options.any(func(o: Dictionary) -> bool: return o.action == "avatar_drop" and o.avatar_id == now.form),
			"Replacement cannot discard the revealed form")
		if _avatar_pick(s, "avatar_drop", int(now.pool[1])) and _avatar_pick(s, "avatar_drop", int(now.pool[2])) and _act(s, "commit"):
			var changed: Dictionary = s.view_for(0).players[0].avatar
			_ok(changed.form == now.form and changed.pool.size() == 3 and not changed.pool.has(now.pool[1]) and not changed.pool.has(now.pool[2]),
				"Reset replaces exactly two different unrevealed IDs, conserving the active form")
			_ok(Replay.validate_replay(s.replay_record(),true).ok, "Replacement RNG and choice sequence replay exactly")
			# Arrange the damage on the existing fixture; this portion inspects
			# the live state machine, not the recorded game above.
			s._choice = {}
			s._new_frame("damage", {"source": 1, "target": 0, "effect": "avatar_test", "material": -1, "amount": 2})
			s._pump()
			if _act(s, "invoke", -1, -1, "jie_xinsheng") and _act(s, "invoke", -1, -1, "jie_xinsheng"):
				_ok(s.view_for(1).players[0].avatar.count == 5 and not s.view_for(1).players[0].avatar.has("pool"),
					"Two real damage points each grant one privately sampled avatar")
