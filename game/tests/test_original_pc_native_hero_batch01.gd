extends SceneTree
## One suite for the shared mechanisms in this first-batch working slice.
const K := preload("res://rules/match_kernel.gd")
const Roster := preload("res://content/pc_hero_batch01.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Replay := preload("res://rules/replay_codec.gd")
const AI := preload("res://rules/identity_ai.gd")
const ACTIVE := "pc_use_hero_skill"
const CHOICE := "pc_hero_skill"
const FILL := ["club", 5, "chitu"]
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_roster_gate()
	_conversions_and_trick_targets()
	_keji_kurou()
	_draw_choices()
	_luoshen_and_judgment()
	_ganglie()
	_last_hand()
	_huatuo()
	_wushuang()
	_lijian_biyue()
	_kuanggu_and_yaowu()
	_stargaze_kongcheng()
	_unanswerable_sha()
	_zhou_yu_variants()
	_sun_quan_and_sun_shangxiang()
	_strategist_and_supply()
	_qiangxi_and_exemption()
	_wei_damage_and_judgment()
	_chains_and_nirvana()
	_attack_and_prepare_triggers()
	_lord_requests()
	_assistance_materials()
	_wangzun_and_jianxiong()
	_jie_support_variants()
	_native_phase_changes()
	_added_card_and_death_windows()
	_native_compare_routes()
	_native_volley_and_draw()
	_native_portrait_piles_and_damage()
	_native_lord_reactions()
	_phase_choice_transitions()
	_native_awakened_piles()
	_native_turn_rewards()
	_native_card_skill_paths()
	_native_card_gifts_and_template()
	_frozen_replays()
	_sweep()
	print("PC_HERO_BATCH01_SLICE %s profiles=%d spells=%d checks=%d" % [
		"PASS" if _failures == 0 else "FAIL", Roster.ROWS.size(), Roster.SPELLS.size(), _checks])
	quit(int(_failures > 0))


func _roster_gate() -> void:
	var s := K.new()
	_ok(not s.start_military_hero_batch(17, "pc_hero_300", Army.FIVE, {}, Roster.REVISION_V4), "Jie Guan Yu stays unavailable in frozen v4")
	_ok(not s.start_military_hero_batch(17, "pc_hero_3", "guozhan"), "never launch these versions in Guozhan")
	_ok(not s.start_military_identity(17, "pc_hero_3", Army.FIVE), "legacy military has a separate roster")
	_ok(Roster.profile("pc_hero_405").spell_ids == [68, 695] and Roster.profile("pc_hero_24").spell_ids == [67, 68],
		"same display base name does not conflate version IDs")


func _fixture(ids: Array, hands: Dictionary = {}, tail: Array = [], hp: Array = [], revision := Roster.REVISION) -> K:
	var deck: Array = []
	for seat in 5:
		var hand: Array = hands.get(seat, [])
		for i in 4:
			deck.append(hand[i] if i < hand.size() else FILL)
	deck.append_array(tail)
	for _n in 25:
		deck.append(FILL)
	var setup := {"roles": ["zhu", "zhong", "fan", "nei", "fan"],
		"heroes": ids.map(func(id: int) -> String: return Roster.key(id)), "deck": deck}
	if not hp.is_empty():
		setup.hp = hp
	var s := K.new()
	assert(s.start_military_hero_batch(27, setup.heroes[0], Army.FIVE, setup, revision))
	return s


func _conversions_and_trick_targets() -> void:
	var s := _fixture([3, 5, 7, 9, 214], {0: [["club", 1, "sha"], ["diamond", 2, "sha"]],
		1: [["club", 3, "sha"]]})
	if not _act(s, "use", 0, 1):
		return
	_ok(_d(s).kind == "dodge" and _has(s, "respond", 4, -1, "longdan"), "Longdan replaces a real Sha with Shan")
	if not _act(s, "respond", 4, -1, "longdan"):
		return
	_ok(_emitted(s, "skill", "longdan") and _has(s, "use", 1, 1), "Paoxiao allows the next Sha after a defended hit")
	if _act(s, "use", 1, 1):
		_ok(_emitted(s, "skill", "paoxiao"), "second use emits the original skill")

	s = _fixture([7, 14, 5, 9, 10], {0: [["spade", 3, "shunshou"], ["heart", 6, "lebu"], ["spade", 10, "bingliang"]]})
	_ok(not _has(s, "use", 0, 1) and not _has(s, "use", 1, 1), "Qianxun prevents both covered targets")
	_ok(_has(s, "use", 2, 2), "Qicai ignores Supply Shortage seat distance as well")
	if _act(s, "use", 0, 2):
		_ok(_d(s).kind == "jizhi", "ordinary trick schedules Jizhi even at distance two")
		if _act(s, "invoke") and _act(s, "hidden"):
			_ok(_emitted(s, "skill", "jizhi") and s.view_for(0).hand.size() == 7, "Jizhi draw and stolen card are distinct")

	s = _fixture([13, 9, 5, 16, 3], {0: [["diamond", 7, "shan"], ["spade", 8, "shan"]]})
	_ok(_has(s, "use", 0, 1, "guose") and not _has(s, "use", 1, 1, "guose"), "Daqiao's native Guose retains the diamond filter")
	if _act(s, "use", 0, 1, "guose"):
		_ok(s.view_for(0).players[1].judgment[0].card.type == "lebu", "physical diamond moves to delayed trick zone")

	s = _fixture([9, 3, 5, 16, 7], {0: [["club", 7, "shan"], ["heart", 8, "shan"]]})
	_ok(_has(s, "use", 0, 1, "qixi") and not _has(s, "use", 1, 1, "qixi"), "Gan Ning's black card filter remains unchanged")


func _keji_kurou() -> void:
	var s := _fixture([10, 5, 3, 11, 9])
	if _act(s, "end"):
		_ok(_d(s).kind == CHOICE and _d(s).effect == "keji", "no Sha during play enables Keji")
		if _act(s, "invoke"):
			_ok(s.view_for(0).hand.size() == 6 and s.view_for(0).active == 1, "Keji skips any actual hand discard")
	s = _fixture([10, 5, 3, 11, 9], {0: [["club", 3, "sha"]]})
	if _act(s, "use", 0, 1) and _act(s, "end"):
		_ok(not _emitted(s, "skill", "keji") and s.view_for(0).active == 1, "using a Sha prevents Keji")

	s = _fixture([11, 3, 5, 9, 10], {}, [], [3, 4, 4, 4, 4])
	if _act(s, ACTIVE, -1, 0, "kurou"):
		_ok(s.view_for(0).players[0].hp == 2 and s.view_for(0).hand.size() == 8 and _has(s, ACTIVE, -1, 0, "kurou"),
			"original Kurou can repeat, trades HP (not damage) for two cards")
	s = _fixture([11, 3, 5, 9, 10], {}, [], [1, 4, 4, 4, 4])
	if _act(s, ACTIVE, -1, 0, "kurou"):
		_ok(s.finished() and s.view_for(0).winner == "fan" and not _emitted(s, "damage"), "lethal Kurou resolves rescue/death first")


func _draw_choices() -> void:
	var s := _fixture([18, 3, 5, 9, 10])
	_ok(_d(s).effect == "tuxi" and not s.view_for(2).has("hand_of_0") and s.view_for(2).decision.is_empty(),
		"only Zhang Liao receives the draw replacement decision")
	if _act(s, "select_target", -1, 2):
		_ok(not _has(s, "select_target", -1, 2), "Tuxi cannot repeat a target")
		if _act(s, "select_target", -1, 3):
			var taken := _events(s, "skill_taken")
			_ok(_d(s).kind == "play" and s.view_for(0).hand.size() == 6
				and taken.size() == 2 and not taken[0].has("shown"), "Tuxi replaces draw and private faces stay hidden")

	s = _fixture([19, 3, 5, 9, 10], {0: [["club", 5, "juedou"]]})
	if _act(s, "invoke", -1, 0, "luoyi"):
		_ok(s.view_for(0).hand.size() == 5, "standard Luoyi reduces the draw by one rather than sacrificing a hand card")
		if _act(s, "use", 0, 1):
			var events := _events(s, "damage")
			_ok(events.size() == 1 and events[0].amount == 2 and events[0].get("luoyi_bonus") == 1,
				"the user's Duel adds exactly one point of damage")


func _luoshen_and_judgment() -> void:
	var s := _fixture([21, 16, 3, 9, 10], {1: [["club", 2, "shan"]]},
		[["spade", 7, "shunshou"], ["heart", 7, "tao"], ["heart", 9, "sha"]])
	if _act(s, "invoke", -1, 0, "luoshen") and _act(s, "pass"):
		_ok(s.view_for(0).hand.size() == 5 and _d(s).effect == "luoshen", "black Luoshen judge enters hand before next prompt")
		if _act(s, "invoke", -1, 0, "luoshen") and _act(s, "replace", 4):
			_ok(s.view_for(0).hand.size() == 6 and _emitted(s, "judge_replaced"), "retrial changes the actual Luoshen verdict")
			if _act(s, "invoke", -1, 0, "luoshen") and _act(s, "pass"):
				_ok(_d(s).kind == "play" and s.view_for(0).hand.size() == 8, "red judgment ends the loop; then ordinary draw executes")

	s = _fixture([3, 21, 5, 9, 10], {0: [["spade", 1, "sha"]], 1: [["club", 2, "guohe"]]})
	if _act(s, "use", 0, 1) and _act(s, "respond", 4, -1, "qingguo"):
		_ok(_emitted(s, "skill", "qingguo") and not _emitted(s, "damage"), "Qingguo paid from hand off-turn")


func _ganglie() -> void:
	var s := _fixture([3, 17, 5, 9, 10], {0: [["spade", 1, "sha"]]}, [FILL, FILL, ["diamond", 9, "chitu"]])
	if _act(s, "use", 0, 1) and _act(s, "invoke", -1, 0, "ganglie"):
		_ok(_d(s).effect == "ganglie" and s.waiting_seat() == 0 and _emitted(s, "judge"), "non-heart Ganglie asks the damage source")
		if _act(s, "select", 1):
			_ok(not _has(s, "select", 1), "Ganglie's payment must contain two distinct cards")
			if _act(s, "select", 2):
				_ok(s.view_for(0).hand.size() == 3 and s.view_for(0).players[0].hp == 5, "paid two instead of retaliation")


func _last_hand() -> void:
	var tinkers: Array = []
	for i in 4:
		tinkers.append(["spade", i + 3, "guohe"])
	var s := _fixture([9, 14, 5, 3, 10], {0: tinkers})
	for id in 4:
		if not (_act(s, "use", id, 1) and _act(s, "hidden")):
			return
	_ok(_d(s).effect == "lianying" and s.waiting_seat() == 1 and s.view_for(1).hand.is_empty(),
		"Lianying only opens after the last physical hand leaves")
	if _act(s, "invoke", -1, 1, "lianying"):
		_ok(s.view_for(1).hand.size() == 1 and s.waiting_seat() == 0, "last-hand draw resumes the outer turn")


func _huatuo() -> void:
	var s := _fixture([22, 9, 5, 3, 10], {}, [], [3, 4, 4, 4, 4])
	if _act(s, ACTIVE, -1, -1, "qingnang") and _act(s, "select", 0) and _act(s, "select_target", 0, 0):
		_ok(s.view_for(0).players[0].hp == 4 and not _has(s, ACTIVE, -1, -1, "qingnang"), "spend a hand card, Qingnang once")
	s = _fixture([3, 9, 22, 5, 10], {0: [["spade", 1, "sha"]], 2: [["diamond", 4, "sha"]]}, [], [4, 1, 3, 4, 4])
	if _act(s, "use", 0, 1):
		_ok(_d(s).kind == "rescue" and s.waiting_seat() == 2, "only off-turn Huatuo can use that red material as Peach")
		if _act(s, "respond", 8, -1, "jijiu"):
			_ok(s.view_for(0).players[1].hp == 1 and _emitted(s, "skill", "jijiu"), "virtual Peach actually saves the dying seat")


func _wushuang() -> void:
	var s := _fixture([23, 9, 5, 3, 10], {0: [["club", 2, "sha"], ["club", 3, "juedou"]],
		1: [["club", 4, "shan"], ["club", 5, "shan"], ["club", 6, "sha"], ["club", 7, "sha"]]})
	if _act(s, "use", 0, 1):
		_ok(_d(s).get("remaining") == 2, "Wushuang requires two dodges")
		if _act(s, "respond", 4):
			_ok(_d(s).get("remaining") == 1 and s.waiting_seat() == 1, "one Shan does not resolve the attack")
			if not _act(s, "respond", 5):
				return
	if _act(s, "use", 1, 1):
		_ok(_d(s).get("remaining") == 2, "Wushuang also modifies Duel")
		if _act(s, "respond", 6):
			_ok(_d(s).get("remaining") == 1 and s.waiting_seat() == 1, "the other duelist cannot switch after one Sha")
			if _act(s, "respond", 7):
				_ok(_events(s, "damage").size() == 1 and s.view_for(0).players[0].hp == 4, "two Sha transfer the response to Lü Bu")


func _lijian_biyue() -> void:
	var s := _fixture([405, 3, 9, 5, 10])
	# Spend the first five cards as equipment; keep a hand-card cost.
	for id in [0, 1, 2, 3, 20]:
		if not _act(s, "use", id, 0):
			return
	if _act(s, ACTIVE, -1, -1, "lijian") and _act(s, "select", 21) and _act(s, "select_target", -1, 1) and _act(s, "select_target", -1, 2):
		_ok(not _has(s, ACTIVE, -1, -1, "lijian") and s.view_for(0).players[2].hp == 3, "LiJian gives the selected male the Duel's source seat")
		if _act(s, "end") and _act(s, "invoke", -1, 0, "jie_biyue"):
			_ok(s.view_for(0).hand.size() == 2 and _emitted(s, "skill", "jie_biyue"),
				"Jie Biyue pulls two with empty hand, native ID 695")


func _kuanggu_and_yaowu() -> void:
	var s := _fixture([27, 214, 3, 5, 171], {0: [["heart", 2, "sha"], ["club", 3, "sha"], ["club", 4, "zhuge"]]},
		[], [2, 6, 4, 4, 6])
	if _act(s, "use", 2, 0) and _act(s, "use", 0, 1) and _act(s, "recover", -1, 0, "yaowu"):
		_ok(s.view_for(0).players[0].hp == 4 and s.view_for(0).players[1].hp == 5, "red Yaowu recovery and adjacent Kuanggu both commit")
		if _act(s, "use", 1, 4):
			_ok(s.view_for(0).players[4].hand_count == 5 and _emitted(s, "skill", "jie_yaowu"),
				"only the distinct Jie form draws itself on non-red damage")


func _stargaze_kongcheng() -> void:
	var s := _fixture([4, 3, 5, 9, 10])
	if _act(s, "invoke", -1, 0, "guanxing"):
		_ok(_d(s).materials.size() == 5 and s.view_for(1).decision.is_empty() and s.view_for(1).public_ordering_ids.is_empty(),
			"Guanxing's inspected cards are private and not public ordering")
		if _act(s, "deck_top", 22) and _act(s, "deck_top", 20) and _act(s, "deck_bottom", 23) and _act(s, "deck_bottom", 24) and _act(s, "deck_bottom", 21):
			var hand: Array = s.view_for(0).hand
			_ok(hand[4].id == 22 and hand[5].id == 20, "top and bottom order commit, followed by the two draws")

	s = _fixture([401, 3, 5, 9, 10])
	if _act(s, "invoke", -1, 0, "jie_guanxing"):
		for id in range(20, 25):
			if not _act(s, "deck_bottom", id):
				return
		if _end_discards(s, 0):
			_ok(_d(s).effect == "jie_guanxing" and s.view_for(0).phase == "end", "all to bottom enables the end-phase second Guanxing")
			_act(s, "pass")

	var cards: Array = []
	for i in 4:
		cards.append(["spade", i + 1, "guohe"])
	s = _fixture([9, 4, 5, 3, 10], {0: cards}, [["spade", 5, "sha"], ["spade", 6, "juedou"]])
	for id in 4:
		if not (_act(s, "use", id, 1) and _act(s, "hidden")):
			return
	_ok(not _has(s, "use", 20, 1) and not _has(s, "use", 21, 1)
		and _has(s, "use", 21, 2), "Kongcheng bars both Sha and Duel only while empty")


func _unanswerable_sha() -> void:
	var s := _fixture([6, 3, 5, 9, 10], {0: [["club", 1, "sha"]], 2: [["spade", 3, "shan"]]},
		[FILL, FILL, ["diamond", 5, "tao"]])
	if _act(s, "use", 0, 2):
		_ok(_d(s).effect == "tieji" and s.waiting_seat() == 0, "Mashu reaches a seat at distance two; Tieji asks caster")
		if _act(s, "invoke", -1, 0, "tieji"):
			_ok(_events(s, "damage").size() == 1 and s.view_for(2).hand.size() == 4, "red Tieji forbids the available Shan and Longdan")
	s = _fixture([26, 3, 5, 9, 10], {0: [["club", 1, "sha"]], 1: [["spade", 3, "shan"]]}, [], [4, 4, 4, 4, 4])
	if _act(s, "use", 0, 1) and _act(s, "invoke", -1, 0, "liegong"):
		_ok(_events(s, "damage").size() == 1 and s.view_for(1).hand.size() == 4,
			"standard Liegong qualifies at equality, disabling a legal Dodge")


func _zhou_yu_variants() -> void:
	var s := _fixture([12, 3, 5, 9, 10])
	if _act(s, "invoke", -1, 0, "yingzi"):
		_ok(s.view_for(0).hand.size() == 7, "standard Yingzi is optional and adds one")
		if _act(s, ACTIVE, -1, -1, "fanjian") and _act(s, "select_target", -1, 1) and _act(s, "guess"):
			_ok(s.view_for(0).players[1].hp == 3 and s.view_for(1).hand.size() == 5 and _emitted(s, "suit_guess"),
				"standard Fanjian reveals/transfers random material and wrong suit deals damage")
	s = _fixture([308, 3, 5, 9, 10], {0: [["heart", 1, "sha"]], 1: [["heart", 2, "shan"]]}, [], [2, 4, 4, 4, 4])
	_ok(_d(s).kind == "play" and s.view_for(0).hand.size() == 7 and _emitted(s, "skill", "jie_yingzi"),
		"Jie Yingzi is locked, unlike standard")
	if _act(s, ACTIVE, -1, -1, "jie_fanjian") and _act(s, "select", 0) and _act(s, "select_target", -1, 1) and _act(s, "reveal"):
		_ok(s.view_for(0).players[1].hp == 4 and s.view_for(1).hand.size() == 3 and _emitted(s, "hand_reveal"),
			"Jie Fanjian lets the target show and discard same-suit cards")
		if _end_discards(s, 0):
			_ok(s.view_for(0).hand.size() == 4, "Jie Yingzi uses max HP (4), not current HP (2), as hand limit")


func _sun_quan_and_sun_shangxiang() -> void:
	var s := _fixture([8, 9, 10, 5, 3])
	if _act(s, ACTIVE, -1, -1, "zhiheng") and _act(s, "select", 0) and _act(s, "select", 1) and _act(s, "commit"):
		_ok(not _has(s, ACTIVE, -1, -1, "zhiheng") and s.view_for(0).hand.size() == 6, "Zhiheng discards and draws exact count once")
	s = _fixture([8, 9, 5, 3, 10], {0: [["club", 1, "juedou"]], 1: [["club", 2, "sha"], ["heart", 3, "tao"]]},
		[], [1, 4, 4, 4, 4])
	if _act(s, "use", 0, 1) and _act(s, "respond", 4) and _act(s, "respond", 5):
		_ok(s.view_for(0).players[0].hp == 2 and _emitted(s, "skill", "jiuyuan"),
			"Wu rescuer's Peach adds a point only to the actual lord")

	s = _fixture([25, 3, 5, 9, 10], {}, [], [2, 3, 4, 4, 4])
	if _act(s, "use", 0, 0) and _act(s, "use", 1, 0) and _act(s, "invoke", -1, 0, "xiaoji"):
		_ok(s.view_for(0).hand.size() == 6, "Xiaoji follows replacement of an equipped card")
		if _act(s, ACTIVE, -1, -1, "jieyin") and _act(s, "select", 2) and _act(s, "select", 3) and _act(s, "select_target", -1, 1):
			_ok(s.view_for(0).players[0].hp == 3 and s.view_for(0).players[1].hp == 4 and not _has(s, ACTIVE, -1, -1, "jieyin"),
				"two actual hand cards buy one recovery each, once")


func _strategist_and_supply() -> void:
	var s := _fixture([37, 3, 5, 9, 10], {0: [["diamond", 2, "shan"], ["club", 3, "shan"]]})
	_ok(_has(s, "use", 0, 1, "huoji") and not _has(s, "use", 1, 1, "huoji"), "Huoji uses red hand materials only")
	s = _fixture([3, 37, 5, 9, 10], {0: [["spade", 1, "sha"], ["heart", 2, "wuzhong"]]},
		[FILL, FILL, ["heart", 3, "chitu"]])
	if _act(s, "use", 0, 1) and _act(s, "armor", -1, -1, "bazhen"):
		_ok(_emitted(s, "skill", "bazhen") and not _emitted(s, "damage"), "Bazhen supplies a real Bagua judge without claiming physical armor")
		if _act(s, "use", 1, 0) and _act(s, "respond", 4, -1, "kanpo"):
			while _d(s).get("kind") == "counter":
				if not _act(s, "pass"):
					return
			_ok(_emitted(s, "skill", "kanpo") and _emitted(s, "nullified"), "Kanpo participates in actual Wuxie chain")

	s = _fixture([42, 3, 5, 9, 10], {0: [["spade", 1, "sha"], ["club", 2, "wuzhong"], ["spade", 3, "bingliang"]]})
	_ok(_has(s, "use", 0, 2, "duanliang") and _has(s, "use", 2, 2) and not _has(s, "use", 1, 2, "duanliang"),
		"standard Duanliang extends played or printed Supply to two, no ordinary trick material")
	s = _fixture([443, 3, 5, 9, 10], {0: [["spade", 1, "sha"]]}, [FILL, FILL, ["spade", 2, "shan"]])
	_ok(not _has(s, "use", 0, 2, "jie_duanliang"), "Jie Duanliang long range tests hand counts, not a free extra step")
	if _act(s, "use", 0, 1, "jie_duanliang") and _end_discards(s, 0):
		_ok(s.view_for(1).hand.size() == 4 and s.view_for(0).hand.size() == 6 and _emitted(s, "skill", "jiezhi"),
			"Supply judgment skips another seat's draw; Jiezhi sees the actual skip")


func _qiangxi_and_exemption() -> void:
	var s := _fixture([34, 3, 5, 9, 10], {0: [["club", 8, "qinglong"]]})
	if _act(s, "use", 0, 0) and _act(s, ACTIVE, -1, -1, "qiangxi") and _act(s, "select", 0):
		_ok(not _has(s, "select_target", 0, 2), "Qiangxi must recheck range without the spent equipped weapon")
		if _act(s, "select_target", 0, 1):
			_ok(not _has(s, ACTIVE, -1, -1, "qiangxi") and s.view_for(1).players[1].hp == 3, "standard Qiangxi commits weapon and one damage")
	s = _fixture([430, 3, 5, 9, 10])
	if _act(s, ACTIVE, -1, -1, "jie_qiangxi") and _act(s, "hp_cost") and _act(s, "select_target", -1, 1):
		if _act(s, ACTIVE, -1, -1, "jie_qiangxi") and _act(s, "hp_cost"):
			_ok(not _has(s, "select_target", -1, 1) and _has(s, "select_target", -1, 4), "Jie Qiangxi's limit is tracked per victim")
			_act(s, "select_target", -1, 4)

	s = _fixture([404, 3, 5, 9, 10], {}, [["spade", 4, "guohe"]])
	if _act(s, "invoke", -1, 0, "jie_luoshen") and _act(s, "pass"):
		if _act(s, "end"):
			_ok(not _has(s, "discard", 20), "Jie Luoshen's gain is excluded from this turn's phase discard")
			if _act(s, "discard", 0) and _act(s, "discard", 1):
				_ok(s.view_for(0).hand.size() == 5 and s.view_for(0).active == 1, "keep 4 counted cards plus the one exempt card")


func _wei_damage_and_judgment() -> void:
	var s := _fixture([19, 20, 5, 9, 10], {0: [["spade", 1, "sha"]]})
	if _act(s, "invoke", -1, 0, "luoyi") and _act(s, "use", 0, 1) and _act(s, "invoke", -1, 1, "yiji"):
		_ok(_d(s).materials.size() == 2 and s.view_for(2).decision.is_empty(), "Yiji's two cards are private")
		if _act(s, "give", 21, 1) and _act(s, "give", 22, 2):
			_ok(_d(s).effect == "yiji" and s.view_for(2).hand.size() == 5, "two damage gives two rounds, with real transfers")
			_act(s, "pass")
	s = _fixture([3, 20, 5, 9, 10], {0: [["club", 1, "lebu"]]},
		[FILL, FILL, ["club", 7, "shan"]])
	if _act(s, "use", 0, 1) and _end_discards(s, 0):
		_ok(_d(s).kind == "pc_hero_tiandu", "Guo Jia is offered the finalized judgment card")
		if _act(s, "invoke", -1, 1, "tiandu"):
			_ok(s.view_for(1).hand.any(func(row: Dictionary) -> bool: return row.id == 22)
				and _emitted(s, "judge"), "Tiandu gains it without changing the judgment")
	for id in [16, 312]:
		s = _fixture([19, id, 5, 9, 10], {0: [["spade", 1, "sha"]]})
		if _act(s, "invoke", -1, 0, "luoyi") and _act(s, "use", 0, 1) and _act(s, "invoke") and _act(s, "hidden"):
			_ok(String(_d(s).get("kind")) == ("fankui_offer" if id == 312 else "play"),
				"only Jie Fankui opens again in the same two-point damage event")
			if id == 312:
				_act(s, "pass")


func _chains_and_nirvana() -> void:
	var s := _fixture([3, 36, 5, 9, 10], {0: [["spade", 1, "sha"]]},
		[], [4, 1, 4, 4, 4])
	if _act(s, "use", 0, 1) and _act(s, "invoke", -1, 1, "niepan"):
		_ok(s.view_for(1).players[1].hp == 3 and s.view_for(1).hand.size() == 3 and _events(s, "dying").size() == 1,
			"standard Niepan enters the rescue window, resets the zones and returns to three HP")
	s = _fixture([436, 3, 5, 9, 10], {0: [["club", 2, "shan"]]}, [], [2, 4, 4, 4, 4])
	var d := _d(s)
	var op: Dictionary = {}
	for option: Dictionary in d.options:
		if option.card == 0 and option.get("targets", []).size() == 3 and option.targets == [0, 1, 2]:
			op = option
			break
	if not _ok(not op.is_empty() and s.submit(0, d.request_id, d.revision, op.id).ok and s.audit_zones().is_empty(),
			"Jie Lianhuan can choose three targets with a club hand card"):
		return
	_ok(s.view_for(0).players[0].linked and s.view_for(0).players[1].linked and s.view_for(0).players[2].linked,
		"three distinct links resolve")
	if _act(s, ACTIVE, -1, 0, "jie_niepan"):
		_ok(not s.view_for(0).players[0].linked and s.view_for(0).players[0].hp == 3
			and not _has(s, ACTIVE, -1, 0, "jie_niepan"), "Jie Niepan can ignite in play, unlinks and consumes the limited skill")


func _attack_and_prepare_triggers() -> void:
	var s := _fixture([39, 3, 5, 9, 10], {0: [["spade", 1, "sha"]], 2: [["heart", 2, "shan"]]})
	if _act(s, "use", 0, 2) and _act(s, "respond", 8) and _act(s, "hidden"):
		_ok(s.view_for(2).hand.size() == 2 and not _emitted(s, "damage") and _emitted(s, "skill", "mengjin"),
			"Mengjin follows successful Dodge, takes one extra defender card, not damage")
	s = _fixture([44, 3, 5, 9, 10], {}, [], [3, 4, 4, 4, 4])
	if _act(s, "tax", -1, 2, "yinghun") and _act(s, "discard", 8) and _act(s, "discard", 9):
		_ok(s.view_for(2).hand.size() == 3 and _d(s).kind == "play", "Yinghun with 2 lost HP completes one draw and two discards in prepare")


func _lord_requests() -> void:
	var s := _fixture([1, 5, 7, 16, 9], {2: [["heart", 10, "sha", "fire"]]}, [], [2, 4, 3, 3, 4])
	if not (_act(s, "pc_rende_gift", -1, -1, "rende") and _act(s, "select", 0) and _act(s, "give", -1, 2)):
		return
	_ok(s.view_for(0).players[0].hp == 2, "first Rende card does not heal")
	if not (_act(s, "pc_rende_gift", -1, -1, "rende") and _act(s, "select", 1) and _act(s, "give", -1, 2)):
		return
	_ok(s.view_for(0).players[0].hp == 3 and s.view_for(2).hand.size() == 6, "standard Rende heals once on second gift, including repeated recipient")
	if not _act(s, "pc_lord_request", -1, 1, "jijiang"):
		return
	_ok(s.waiting_seat() == 1 and _d(s).kind == "pc_lord_reply" and s.view_for(0).decision.is_empty(), "helper alone sees reply options")
	if not (_act(s, "pass") and _act(s, "respond", 8)):
		return
	var attacks := _events(s, "use")
	_ok(not attacks.is_empty() and attacks.back().actor == 0 and attacks.back().provider == 2
		and attacks.back().nature == "fire" and not _has(s, "pc_lord_request", -1, 1),
		"Jijiang keeps helper's real elemental card and consumes only lord Sha quota")

	s = _fixture([1, 5, 9, 16, 11], {0: [["spade", 1, "sha"]]})
	if _act(s, "pc_lord_request", -1, 4) and _act(s, "pass"):
		_ok(_has(s, "use", 0, 4) and not _has(s, "pc_lord_request", -1, 4), "declined Jijiang restores ordinary play without farming requests")

	s = _fixture([15, 23, 16, 21, 9], {1: [["spade", 1, "sha"]], 2: [["spade", 2, "shan"]], 3: [["spade", 3, "tao"]]})
	if _end_discards(s, 0) and _act(s, "use", 4, 0) and _act(s, "pc_lord_request", -1, 1, "hujia") and _act(s, "respond", 8):
		_ok(_d(s).kind == "dodge" and int(_d(s).remaining) == 1, "first borrowed Shan satisfies exactly one Wushuang response")
		if _act(s, "pc_lord_request", -1, 1, "hujia") and _act(s, "pass") and _act(s, "respond", 12, -1, "qingguo"):
			_ok(s.view_for(0).players[0].hp == 5 and _events(s, "respond").size() == 2,
				"Hujia asks again, including provider's legitimate view-as response")

	s = _fixture([299, 5, 9, 16, 11], {}, [], [2, 4, 4, 3, 4])
	if _act(s, "pc_rende_gift", -1, -1, "jie_rende") and _act(s, "select", 0) and _act(s, "select", 1) and _act(s, "give", -1, 2):
		if _act(s, "pc_rende_basic", -1, 0, "jie_rende"):
			_ok(s.view_for(0).players[0].hp == 3, "Jie Rende uses a legal Peach instead of automatic standard healing")
		if _act(s, "pc_rende_gift", -1, -1, "jie_rende") and _act(s, "select", 2):
			_ok(not _has(s, "give", -1, 2) and _has(s, "give", -1, 1), "Jie Rende recipient cannot repeat in the phase")
			_act(s, "pass")


func _assistance_materials() -> void:
	var s := _fixture([1, 3, 5, 7, 9], {1: [["club", 6, "zhangba"]]})
	if not (_end_discards(s, 0) and _act(s, "use", 4, 1)):
		return
	for seat in range(1, 5):
		if not _end_discards(s, seat):
			return
	if _act(s, "pc_lord_request", -1, 4, "jijiang") and _act(s, "offer_spear") and _act(s, "select", 6) and _act(s, "select", 7):
		var used: Dictionary = _events(s, "use").back()
		_ok(used.provider == 1 and used.actor == 0 and used.materials.size() == 2, "Jijiang consumes precisely the two selected helper spear materials")

	var tail: Array = []
	for _n in 10:
		tail.append(FILL)
	tail.append(["heart", 9, "tao"])
	s = _fixture([15, 3, 17, 5, 9], {2: [["spade", 2, "bagua"]], 4: [["spade", 1, "sha"]]}, tail)
	if not (_end_discards(s, 0) and _end_discards(s, 1) and _act(s, "use", 8, 2)):
		return
	if not (_end_discards(s, 2) and _end_discards(s, 3) and _act(s, "use", 16, 0)):
		return
	if _act(s, "pc_lord_request", -1, 4, "hujia") and _act(s, "offer_armor", -1, -1, "bagua"):
		var reply: Dictionary = _events(s, "respond").back()
		_ok(reply.provider == 2 and reply.actor == 0 and reply.materials.is_empty()
			and s.view_for(0).players[0].hp == 5, "Hujia respects helper Bagua without treating the judgment as a spent Shan")


func _wangzun_and_jianxiong() -> void:
	var s := _fixture([3, 5, 215, 9, 11], {0: [["spade", 1, "sha"]]})
	_ok(s.view_for(2).hand.size() == 6 and _emitted(s, "skill", "wangzun"), "Yuan Shu draws twice in the stronger lord's prepare")
	if _act(s, "use", 0, 1) and _act(s, "redirect", 4, 2, "tongji"):
		_ok(s.view_for(1).players[1].hp == 4 and s.view_for(2).players[2].hp == 3, "Tongji transfers this Sha despite original attack range")
		if _end_discards(s, 0):
			_ok(s.view_for(0).hand.size() == 4, "Wangzun subtracts one from lord's limit that turn")

	s = _fixture([34, 311, 5, 9, 10])
	if _act(s, ACTIVE, -1, -1, "qiangxi") and _act(s, "hp_cost") and _act(s, "select_target", -1, 1) and _act(s, "invoke", -1, -1, "jie_jianxiong"):
		_ok(s.view_for(1).hand.size() == 5 and _emitted(s, "skill", "jie_jianxiong"),
			"Jie Jianxiong can draw after non-card damage without moving a fabricated material")
	s = _fixture([3, 15, 5, 9, 10], {0: [["spade", 1, "sha"]]})
	if _act(s, "use", 0, 1) and _act(s, "invoke"):
		_ok(s.view_for(1).hand.any(func(row: Dictionary) -> bool: return row.id == 0),
			"standard Jianxiong gains the physical Sha from ordering")


func _jie_support_variants() -> void:
	var s := _fixture([314, 3, 5, 9, 10])
	if _act(s, "select_target", -1, 1, "jie_tuxi") and _act(s, "pass"):
		_ok(s.view_for(0).hand.size() == 6 and _events(s, "draw").back().amount == 1, "Jie Tuxi subtracts only the number of chosen victims")
	s = _fixture([3, 316, 5, 9, 10], {0: [["spade", 1, "sha"]]})
	if _act(s, "use", 0, 1) and _act(s, "invoke", -1, 1, "jie_yiji"):
		_ok(s.view_for(1).hand.size() == 6 and _has(s, "give", 4, 2), "Jie Yiji can distribute old hand cards after drawing")
		if _act(s, "give", 4, 2) and _act(s, "pass"):
			_ok(s.view_for(2).hand.size() == 5 and s.view_for(1).hand.size() == 5, "Jie Yiji gifts are optional and private")

	s = _fixture([318, 3, 5, 9, 10], {0: [["heart", 2, "sha"], ["club", 3, "shan"]]}, [], [2, 2, 2, 4, 4])
	if _act(s, ACTIVE, -1, -1, "jie_qingnang") and _act(s, "select", 0) and _act(s, "select_target", 0, 1):
		_ok(_has(s, ACTIVE, -1, -1, "jie_qingnang"), "red Jie Qingnang permits another target")
		if _act(s, ACTIVE, -1, -1, "jie_qingnang") and _act(s, "select", 1):
			_ok(not _has(s, "select_target", 1, 1), "excluded prior recipient remains wounded but cannot repeat")
			if _act(s, "select_target", 1, 2):
				_ok(not _has(s, ACTIVE, -1, -1, "jie_qingnang"), "black Jie Qingnang ends the repeat path")

	s = _fixture([429, 3, 5, 9, 10], {0: [["diamond", 9, "zhuge"]], 1: [["heart", 1, "wuzhong"]]})
	if _act(s, "use", 0, 0):
		_ok(_has(s, "use", 0, 1, "jie_huoji"), "Jie Huoji can consume an equipped red card")


func _native_phase_changes() -> void:
	var s := _fixture([28, 3, 5, 9, 10])
	if _act(s, "select_target", -1, 2, "shensu"):
		_ok(s.view_for(0).hand.size() == 4 and _d(s).effect == "shensu", "first Shensu skips both judgment and drawing")
		if _act(s, "select", 0, -1, "shensu") and _act(s, "select_target", -1, 3, "shensu"):
			_ok(s.view_for(0).active == 1 and _events(s, "phase_skipped").size() == 3, "second Shensu pays equipment and skips play")

	s = _fixture([29, 3, 5, 9, 10])
	if _end_discards(s, 0) and _act(s, "invoke", -1, 0, "jushou"):
		_ok(s.view_for(0).hand.size() == 8 and s.view_for(0).players[0].get("face_down", false), "Jushou draws three then turns over")
		for seat in range(1, 5):
			if not _end_discards(s, seat):
				return
			if _d(s).get("effect") == "keji":
				_act(s, "invoke")
		_ok(s.view_for(0).active == 1 and _emitted(s, "turn_skipped") and not s.view_for(0).players[0].get("face_down", false),
			"face-down player's entire next turn is skipped exactly once")

	s = _fixture([315, 3, 5, 9, 10], {}, [["spade", 1, "sha"], ["spade", 2, "juedou"], ["heart", 3, "bagua"]])
	if _act(s, "invoke", -1, 0, "jie_luoyi") and _act(s, "use", 20, 1):
		_ok(_events(s, "damage").back().amount == 2 and _events(s, "cards_revealed").back().cards.size() == 3,
			"Jie Luoyi exposes three, takes only allowed types, and buffs the hit")


func _added_card_and_death_windows() -> void:
	var s := _fixture([434, 3, 5, 9, 10], {0: [["spade", 1, "sha"]], 2: [["heart", 2, "shan"],
		["heart", 3, "shan"], ["heart", 4, "shan"], ["heart", 5, "shan"]]})
	if _act(s, "use", 0, 2) and _act(s, "hidden"):
		_ok(s.view_for(2).hand.any(func(row: Dictionary) -> bool: return row.id == 0) and _d(s).kind == "dodge",
			"discarding a non-equipment via Jianchu grants the hit's actual Sha and does not close defense")
		_act(s, "pass")
	s = _fixture([451, 3, 5, 9, 11], {0: [["spade", 1, "sha"]]}, [], [5, 1, 4, 4, 4])
	if _act(s, "use", 0, 1) and _act(s, "select_target", -1, 2, "polu") and _act(s, "commit", -1, 0, "polu"):
		_ok(s.view_for(2).hand.size() == 5 and _emitted(s, "reward") == false and _emitted(s, "penalty"),
			"Polu resolves a real selected draw before lord's death penalty")
	s = _fixture([3, 451, 5, 9, 11], {0: [["spade", 1, "sha"]]}, [], [5, 1, 4, 4, 4])
	if _act(s, "use", 0, 1) and _act(s, "select_target", -1, 2, "polu") and _act(s, "commit", -1, 1, "polu"):
		_ok(not s.view_for(1).players[1].alive and s.view_for(2).hand.size() == 5, "dead Jie Sun Jian still gets the proper decision")

	s = _fixture([402, 9, 5, 3, 10], {1: [["heart", 1, "tao"]]}, [], [2, 3, 4, 4, 4])
	if _end_discards(s, 0) and _act(s, "use", 4, 1) and _act(s, "invoke", -1, 1, "jie_jiuyuan"):
		_ok(s.view_for(0).players[0].hp == 3 and s.view_for(1).players[1].hp == 3 and s.view_for(1).hand.size() == 6,
			"Jie Jiuyuan redirects Wu owner's self-Peach; owner draws instead of healing")
	s = _fixture([309, 3, 5, 9, 10], {0: [["diamond", 1, "shan"], ["diamond", 2, "shan"]]})
	if _act(s, "use", 0, 1, "jie_guose"):
		_ok(s.view_for(0).hand.size() == 6 and not _has(s, "use", 1, 4, "jie_guose"), "Jie Guose play-and-draw spends the shared once-per-phase allowance")
	s = _fixture([9, 309, 5, 3, 7], {0: [["heart", 6, "lebu"]], 1: [["diamond", 1, "shan"], ["diamond", 2, "shan"]]})
	if _act(s, "use", 0, 2) and _end_discards(s, 0) and _act(s, ACTIVE, -1, -1, "jie_guose") and _act(s, "select", 4):
		if _act(s, "select_target", 0, 2, "jie_guose"):
			_ok(s.view_for(2).players[2].judgment.is_empty() and s.view_for(1).hand.size() == 6
				and not _has(s, "use", 5, 2, "jie_guose"), "clearing a real delayed card also consumes Jie Guose's shared quota")

	s = _fixture([402, 3, 5, 9, 10])
	if _act(s, ACTIVE, -1, -1, "jie_zhiheng"):
		for id in [0, 1, 2, 3, 20, 21]:
			if not _act(s, "select", id):
				return
		if _act(s, "commit"):
			_ok(s.view_for(0).hand.size() == 7, "Jie Zhiheng grants one extra when it truly consumes all hand cards")



func _native_compare_routes() -> void:
	var deck := {0: [["heart", 12, "chitu"], ["club", 4, "sha"], ["diamond", 4, "sha"]]}
	var s := _fixture([38, 7, 8, 9, 11], deck)
	if _act(s, "pc_native_compare_start", -1, 2, "tianyi") and _act(s, "lock_compare", 0):
		_ok(s.waiting_seat() == 2 and s.view_for(0).decision.is_empty() and _events(s, "pindian").is_empty()
			and s.view_for(2).players[0].hand_count == 6, "first comparison card stays covered until both players lock")
		if _act(s, "lock_compare", 8):
			var choices: Array = _d(s).options.filter(func(o: Dictionary) -> bool: return o.card == 1 and o.get("targets", []) == [1, 2])
			_ok(_has(s, "use", 1, 2) and not choices.is_empty(), "Tianyi win expands actual legal distance and adds an optional target")
			if _act(s, "use", 1, 2) and _act(s, "use", 2, 3):
				_ok(not _has(s, "use", 0) and s.view_for(0).players[2].hp == 3, "won comparison permits a second Sha this phase")

	s = _fixture([38, 7, 8, 9, 11], {0: [FILL, ["heart", 4, "sha"]]})
	if _act(s, "pc_native_compare_start", -1, 2, "tianyi") and _act(s, "lock_compare", 0) and _act(s, "lock_compare", 8):
		_ok(not _has(s, "use", 1) and int(_events(s, "pindian").back().winner) == -1, "tie is not a win and prohibits initiating play-phase Sha")

	s = _fixture([35, 7, 8, 9, 11], deck, [], [2, 3, 4, 4, 4])
	if _act(s, "pc_native_compare_start", -1, 2, "quhu") and _act(s, "lock_compare", 0) and _act(s, "lock_compare", 8):
		if _act(s, "compare_hit", -1, 1, "quhu"):
			var hit: Dictionary = _events(s, "damage").back()
			_ok(hit.actor == 2 and hit.target == 1 and hit.card == "quhu", "Quhu victory keeps the compared player as source")

	s = _fixture([46, 7, 8, 9, 11], {0: [["heart", 1, "sha"], ["heart", 12, "chitu"]]})
	if _act(s, "use", 0, 1) and _act(s, "compare_begin", -1, 1, "lieren") and _act(s, "lock_compare", 1) and _act(s, "lock_compare", 4):
		if _act(s, "hidden"):
			_ok(_emitted(s, "skill_taken", "lieren") and _events(s, "damage").size() == 1, "standard Lieren runs after the actual hit")

	s = _fixture([445, 7, 8, 9, 11], {0: [["heart", 1, "sha"]]})
	if _act(s, "use", 0, 1) and _act(s, "compare_begin", -1, 1, "jie_lieren"):
		_ok(_events(s, "damage").is_empty(), "Jie Lieren prompts at declaration, before Sha damage")
		if _act(s, "lock_compare", 1) and _act(s, "lock_compare", 4):
			_ok(s.view_for(0).hand.any(func(card: Dictionary) -> bool: return card.id == 4)
				and s.view_for(1).hand.any(func(card: Dictionary) -> bool: return card.id == 1)
				and _emitted(s, "swap_pindian", "jie_lieren"), "Jie Lieren tie swaps the two physical compare cards")

	for version: int in [35, 431]:
		s = _fixture([3, version, 8, 9, 11], {0: [["heart", 7, "jiu"], ["club", 1, "sha"]]}, [], [5, 3, 4, 4, 4])
		if _act(s, "use", 0, 0) and _act(s, "use", 1, 1):
			var key := "jieming" if version == 35 else "jie_jieming"
			_ok(s.waiting_seat() == 1 and _d(s).effect == key, "Jieming belongs to the surviving damage recipient")
			if _act(s, "replenish", -1, 0, key):
				_ok(_d(s).effect == key, "a two-damage hit has two distinct Jieming triggers")
				_act(s, "pass")


func _native_volley_and_draw() -> void:
	var s := _fixture([41, 45, 39, 9, 11], {0: [["heart", 1, "chitu"], ["heart", 2, "dilu"]]})
	_ok(s.view_for(0).players[0].hand_limit == 9, "Xueyi counts other living Qun only for the lord")
	if _act(s, "pc_native_battle_start", -1, -1, "luanji") and _act(s, "select", 0):
		_ok(not _has(s, "select", 2), "classic Luanji rejects a different second suit")
		if _act(s, "select", 1):
			var e: Dictionary = _events(s, "use").back()
			_ok(e.card == "wanjian" and e.materials.size() == 2 and _events(s, "damage").size() == 4,
				"two physical same-suit materials resolve one ordinary volley")

	var hands := {0: [["heart", 1, "chitu"], ["club", 2, "dilu"]]}
	for lane in range(1, 5):
		hands[lane] = [["heart", 2, "shan"]]
	s = _fixture([438, 7, 8, 9, 11], hands)
	if _act(s, "pc_native_battle_start", -1, -1, "jie_luanji") and _act(s, "select", 0) and _act(s, "select", 1):
		for id in [4, 8, 12, 16]:
			if not _act(s, "respond", id):
				return
		_ok(not _emitted(s, "damage") and s.view_for(0).hand.size() == 8 and s.view_for(3).hand.size() == 4,
			"Jie Luanji refunds announced target count only on zero damage and replenishes each successful Dodge")
		_ok(not _has(s, "pc_native_battle_start"), "Jie Luanji remembers both used suits for this turn")

	var mixed := {0: [FILL], 1: [["spade", 1, "sha"]]}
	var top := [["heart", 2, "tao"], ["spade", 3, "chitu"]]
	s = _fixture([40, 7, 8, 9, 11], mixed, top)
	if _act(s, "invoke", -1, -1, "shuangxiong"):
		_ok(s.view_for(0).hand.size() == 5 and _has(s, "use", 0, 1, "shuangxiong")
			and not _has(s, "use", 20, 1, "shuangxiong"), "standard Shuangxiong gets the actual judge face and converts only its opposite color")
	s = _fixture([437, 7, 8, 9, 11], mixed, top)
	if _act(s, "invoke", -1, -1, "jie_shuangxiong") and _act(s, "take_revealed", 20):
		if _act(s, "use", 0, 1, "jie_shuangxiong") and _act(s, "respond", 4) and _act(s, "gain_replies"):
			_ok(s.view_for(0).hand.any(func(card: Dictionary) -> bool: return card.id == 4)
				and s.view_for(0).players[0].hp == 4, "hurt by own converted duel, Jie Shuangxiong claims the actual opponent response")

	s = _fixture([3, 46, 47, 9, 11], {0: [["heart", 1, "nanman"]]})
	if _act(s, "use", 0, 0):
		_ok(s.view_for(1).hand.any(func(card: Dictionary) -> bool: return card.id == 0)
			and s.view_for(0).players[1].hp == 4 and s.view_for(0).players[2].hp == 4
			and _events(s, "damage").all(func(e: Dictionary) -> bool: return e.card == "nanman" and e.actor == 2),
			"Nanman immunity of both owners, live source change, and original-material Juxiang occur on the same real card")

	s = _fixture([47, 7, 8, 9, 11], {}, top, [3, 3, 4, 4, 4])
	if _act(s, "invoke", -1, -1, "zaiqi"):
		_ok(s.view_for(0).players[0].hp == 4 and s.view_for(0).hand.size() == 5 and _d(s).kind == "play",
			"Zaiqi replacement draw only gains non-heart faces and recovers for hearts")
	s = _fixture([444, 7, 8, 9, 11], {0: [["heart", 1, "sha"]]}, [], [3, 3, 4, 4, 4])
	if _act(s, "use", 0, 1) and _end_discards(s, 0) and _act(s, "choose_beneficiary", -1, 2, "jie_zaiqi"):
		if _act(s, "zaiqi_heal", -1, 0):
			_ok(s.view_for(0).players[0].hp == 4 and s.waiting_seat() == 1,
				"Jie Zaiqi consumes a real red card-to-discard count after discard, and recipient can choose recovery")


func _native_portrait_piles_and_damage() -> void:
	var hands := {0: [["club", 1, "sha"], ["club", 2, "sha"]], 2: [["heart", 2, "tao"]]}
	var s := _fixture([3, 31, 8, 9, 11], hands, [], [5, 1, 4, 4, 4])
	if _act(s, "use", 0, 1) and _act(s, "invoke", -1, -1, "buqu"):
		_ok(s.view_for(0).players[1].hp == 0 and s.view_for(0).players[1].hero_buqu.size() == 1,
			"optional classic Buqu survives at 0 HP without recovering")
		if _act(s, "use", 1, 1) and _act(s, "invoke", -1, -1, "buqu") and _act(s, "respond", 8):
			if _act(s, "trim_buqu", 23):
				_ok(s.view_for(0).players[1].alive and s.view_for(0).players[1].hp == 0
					and s.view_for(0).players[1].hero_buqu.size() == 1, "duplicate classic Buqu needs rescue; recovery trims a chosen pile card")
	s = _fixture([3, 210, 8, 9, 11], hands, [], [5, 1, 4, 4, 4])
	if _act(s, "use", 0, 1):
		_ok(s.view_for(0).players[1].hp == 1 and s.view_for(0).players[1].hand_limit == 1,
			"Jie Buqu recovers to 1 and hand limit becomes the wound count")
		if _act(s, "use", 1, 1) and _act(s, "respond", 8):
			_ok(s.view_for(0).players[1].hero_wounds.size() == 1 and _events(s, "buqu_check").back().unique == false,
				"repeat Jie Buqu rank discards the new copy and leaves rescue open")

	s = _fixture([3, 30, 8, 9, 11], {0: [["club", 1, "jiu"], ["club", 2, "sha"]], 1: [["spade", 9, "chitu"]]})
	var hand: Dictionary = s.view_for(1).hand[0]
	_ok(hand.suit == "heart" and hand.printed_suit == "spade", "Hongyan projects the true effective suit only for the owner's hand")
	if _act(s, "use", 0, 0) and _act(s, "use", 1, 1) and _act(s, "select", 4, -1, "tianxiang"):
		if _act(s, "transfer_damage", -1, 3):
			var last: Dictionary = _events(s, "damage").back()
			_ok(last.amount == 2 and last.actor == 0 and last.target == 3 and s.view_for(0).players[1].hp == 3
				and s.view_for(3).hand.size() == 6, "Tianxiang retains actual source and wine damage, draws missing HP after transfer")

	s = _fixture([3, 57, 8, 9, 11], {0:[["club", 1, "sha"]]}, [FILL, FILL, ["spade", 7, "chitu"]])
	if _act(s, "use", 0, 1) and _act(s, "select", 4, -1, "beige"):
		_ok(s.view_for(0).players[0].face_down, "Beige spade judge turns the attacker over, not the recipient")
	s = _fixture([3, 57, 8, 9, 11], {0:[["club", 1, "sha"]]}, [], [5, 1, 4, 4, 4])
	if _act(s, "use", 0, 1):
		_ok(_emitted(s, "skill_severed", "duanchang") and s.view_for(0).players[0].skills_disabled
			and not s._has_skill(0, "paoxiao"), "Duanchang removes and publishes the killer's previously active skill set")



	s = _fixture([3, 474, 8, 9, 11], {0: [["heart", 1, "jiu"], ["club", 2, "sha"]]},
		[FILL, FILL, ["heart", 8, "chitu"]], [5, 3, 4, 4, 4])
	if _act(s, "use", 0, 0) and _act(s, "use", 1, 1) and _act(s, "select", 4, -1, "jie_beige"):
		_ok(s.view_for(1).players[1].hp == 3 and _events(s, "heal").back().amount == 2,
			"Jie Beige hearts restore the whole actual two-point damage, not one HP")

	s = _fixture([1, 210, 8, 9, 11])
	for id: int in [0, 1, 2, 3, 20, 21]:
		if not (_act(s, "pc_rende_gift") and _act(s, "select", id) and _act(s, "give", -1, 2)):
			return
	if _end_discards(s, 0) and _act(s, "replenish", -1, 0, "fenji"):
		_ok(s.view_for(0).hand.size() == 2 and s.view_for(1).players[1].hp == 3,
			"Fenji checks the ending player's actual empty hand, gives two cards and loses one HP")


func _native_lord_reactions() -> void:
	var s := _fixture([3, 212, 8, 9, 11], {0: [["heart", 1, "sha"]], 1: [["heart", 2, "shan"], ["club", 6, "chitu"]]},
		[FILL, FILL, ["heart", 3, "chitu"]], [5, 2, 4, 4, 4])
	if _act(s, "use", 0, 1) and _act(s, "respond", 4) and _act(s, "thunder_judge", -1, 0, "jie_leiji"):
		if _act(s, "replace", 5, 0, "guidao"):
			var p: Array = s.view_for(0).players
			_ok(p[0].hp == 4 and p[1].hp == 3 and s.view_for(1).hand.any(func(c: Dictionary) -> bool: return c.id == 22),
				"Guidao swaps the real black judge and retains the old face; Jie Leiji club heals and strikes")
	s = _fixture([32, 45, 8, 9, 11], {1: [["heart", 1, "shan"], ["spade", 2, "shandian"]]})
	if _end_discards(s, 0) and _act(s, "pc_native_huangtian", 4, 0, "huangtian"):
		_ok(s.view_for(0).hand.any(func(c: Dictionary) -> bool: return c.id == 4) and not _has(s, "pc_native_huangtian", 5, 0),
			"Huangtian uses the physical card from a Qun giver and is once in their play phase")

	s = _fixture([43, 15, 8, 9, 11], {0: [["heart", 1, "lebu"]]}, [FILL, FILL, ["club", 3, "chitu"]])
	if _act(s, "use", 0, 1) and _end_discards(s, 0) and _act(s, "offer_songwei", -1, 0, "songwei"):
		_ok(_emitted(s, "skill", "songwei") and s.view_for(0).hand.size() == 5, "a Wei peer's final black judge gives the optional lord draw")
	s = _fixture([43, 7, 8, 9, 11], {0: [["club", 1, "sha"]]}, [], [4, 3, 4, 4, 1])
	if _act(s, "use", 0, 4) and _act(s, "inherit", -1, 4, "xingshang"):
		_ok(_events(s, "inherit").back().amount == 4 and s.view_for(4).players[4].hand_count == 0,
			"Xingshang consumes death hand before ordinary reward and disposal")
	s = _fixture([3, 450, 8, 9, 11], {0: [["heart", 1, "sha"]]}, [], [5, 3, 4, 4, 4])
	if _act(s, "use", 0, 1) and _act(s, "banish_target", -1, 2, "jie_fangzhu") and _act(s, "discard_hp") and _act(s, "discard", 8):
		_ok(s.view_for(2).players[2].hp == 3 and not s.view_for(2).players[2].has("face_down"),
			"Jie Fangzhu exact discard alternative loses HP rather than taking the flip")

	s = _fixture([54, 8, 7, 9, 11], {0: [["heart", 1, "sha"]]}, [], [1, 4, 3, 4, 4])
	_ok(s.view_for(0).players[0].gained_skills == ["yingzi", "yinghun"] and s.view_for(0).players[0].max_hp == 4,
		"Hunzi recites the CharacterData acquired loadout rather than giving it on deal")
	if _act(s, "invoke", -1, 0, "yingzi") and _act(s, "use", 0, 1) and _act(s, "invoke", -1, -1, "jiang"):
		if _end_discards(s, 0) and _act(s, "pc_native_compare_start", -1, 0, "zhiba") and _act(s, "pass"):
			_ok(s.waiting_seat() == 1 and not _has(s, "pc_native_compare_start", -1, 0, "zhiba")
				and _events(s, "pindian").is_empty(), "awakened lord can refuse Zhiba before either private lock")

	s = _fixture([452, 7, 8, 9, 11], {0:[["spade", 3, "chitu"], ["club", 2, "sha"]]})
	if _act(s, "use", 0, 0, "jie_jiuchi") and _act(s, "use", 1, 1) and _end_discards(s, 0):
		_ok(s.waiting_seat() == 1 and not _emitted(s, "skill", "benghuai"), "Jie Jiuchi disables Benghuai only after wine-boosted Sha hits")
	s = _fixture([45, 7, 8, 9, 11], {0:[["club", 1, "sha"]], 1:[["heart", 1, "shan"], ["heart", 2, "shan"]]})
	if _act(s, "use", 0, 1) and _act(s, "respond", 4):
		_ok(_d(s).get("remaining") == 1 and _emitted(s, "skill", "roulin"), "Roulin requires two Shan across sexes")
		if _act(s, "respond", 5) and _end_discards(s, 0) and _act(s, "lose_max_hp"):
			_ok(s.view_for(0).players[0].max_hp == 8 and not _emitted(s, "damage"),
				"two dodges stop the Sha and unsealed Benghuai can reduce maximum HP")



	s = _fixture([452, 39, 8, 9, 11], {1:[["club", 1, "sha"]]},
		[FILL, FILL, FILL, FILL, ["spade", 8, "chitu"]], [2, 4, 4, 4, 4])
	if _end_discards(s, 0) and _act(s, "use", 4, 2) and _act(s, "invoke", -1, -1, "baonue"):
		_ok(s.view_for(0).players[0].hp == 3 and _events(s, "judge").back().actor == 1,
			"Baonue prompts the Qun damage source to judge but heals the lord on spade")



func _phase_choice_transitions() -> void:
	var s := _fixture([50, 7, 8, 9, 11])
	if _act(s, "pass") and _act(s, "discard", 0, -1, "qiaobian"):
		if _act(s, "turn_peer", -1, 2) and _act(s, "turn_peer", -1, 3) and _act(s, "commit"):
			_ok(s.view_for(0).phase == "play" and s.view_for(0).hand.size() == 5 and s.view_for(0).players[2].hand_count == 3,
				"Qiaobian skips normal draw and privately takes exactly one actual hand card per target")
	s = _fixture([9, 50, 8, 7, 11], {0:[["club", 2, "bagua"]]})
	if _act(s, "use", 0, 0) and _end_discards(s, 0) and _act(s, "pass") and _act(s, "pass"):
		if _act(s, "discard", 4, -1, "qiaobian") and _act(s, "wei_move_field", 0, 3, "qiaobian"):
			_ok(s.view_for(0).players[0].armor.is_empty() and s.view_for(0).players[3].armor.id == 0,
				"Qiaobian play replacement moves the original equipment instead of equipping a copy")

	s = _fixture([49, 7, 8, 9, 11])
	if _act(s, "invoke", -1, -1, "haoshi") and _act(s, "turn_peer", -1, 1):
		for id: int in [0, 1, 2, 3]:
			if not _act(s, "select", id):
				return
		_ok(s.view_for(0).hand.size() == 4 and s.view_for(1).hand.size() == 8,
			"Haoshi draws four total, then gives floor(8/2) to one minimum-hand peer")
		if _act(s, "pc_native_turn_skill", -1, 1, "dimeng"):
			for id: int in [20, 21, 22, 23]:
				if not _act(s, "select", id):
					return
			_ok(s.view_for(1).hand.size() == 4 and s.view_for(2).hand.size() == 8
				and s.view_for(0).hand.is_empty(), "Dimeng pays the full difference, then moves both complete hands")

	s = _fixture([55, 7, 8, 9, 11], {0:[["club", 2, "bagua"]]})
	if _act(s, "pc_native_turn_skill", 0, 1, "zhijian"):
		_ok(s.view_for(0).players[1].armor.id == 0 and not _emitted(s, "use") and s.view_for(0).hand.size() == 6,
			"Zhijian is direct hand-to-equip followed by one draw, not a use")
	s = _fixture([3, 55, 8, 9, 11], {}, [], [2, 3, 4, 4, 4])
	if _end_discards(s, 0) and _act(s, "return_card", 0, -1, "guzheng") and _act(s, "claim_rest"):
		_ok(s.view_for(0).hand.any(func(card: Dictionary) -> bool: return card.id == 0)
			and s.view_for(1).hand.size() == 9, "Guzheng actually returns one discard and obtains only the other three")

	s = _fixture([53, 7, 8, 9, 11], {}, [], [1, 3, 4, 4, 4])
	_ok(s._has_skill(0, "jijiang") and s.view_for(0).players[0].hp == 2 and s.view_for(0).players[0].max_hp == 5,
		"Ruoyu awakens only as the minimum-health lord, increases max HP and gains Jijiang")
	if _act(s, "invoke", -1, -1, "fangquan"):
		while _d(s).get("kind") == "discard":
			if not _act(s, "discard"):
				return
		if _act(s, "select", -1, -1, "fangquan") and _act(s, "turn_peer", -1, 3):
			_ok(s.waiting_seat() == 3 and s.view_for(0).turn == 2 and s.view_for(0).round == 1,
				"Fangquan paid after discard; actual target opens a full extra turn without a round increment")
			if _end_discards(s, 3):
				_ok(s.waiting_seat() == 1 and s.view_for(0).turn == 3, "extra turn resumes at the original next seat")
	s = _fixture([3, 53, 8, 9, 11], {0:[["club", 1, "sha"], ["heart", 2, "tao"], ["club", 3, "sha"]]})
	if _act(s, "use", 0, 1) and _act(s, "pass"):
		_ok(not _emitted(s, "damage"), "unpaid Xiangle prevents that targeted Sha")
		if _act(s, "use", 2, 1) and _act(s, "discard", 1, -1, "xiangle"):
			_ok(s.view_for(0).players[1].hp == 2, "Xiangle accepts a real basic discard and then resolves Sha")


func _native_awakened_piles() -> void:
	var s := _fixture([3, 51, 8, 9, 11], {0:[["club", 1, "sha"], ["club", 2, "sha"], ["club", 3, "sha"]],
		1:[["heart", 1, "shan"], ["heart", 2, "shan"], ["heart", 3, "shan"]]},
		[FILL, FILL, ["spade", 3, "chitu"], ["club", 4, "chitu"], ["diamond", 5, "chitu"]])
	for id: int in [0, 1, 2]:
		if not (_act(s, "use", id, 1) and _act(s, "respond", id + 4) and _act(s, "invoke", -1, -1, "tuntian")):
			return
	_ok(s.view_for(0).players[1].field_cards.size() == 3 and not s._has_skill(1, "jixi"),
		"three distinct outside-turn moves yield actual judge-backed fields but no premature skill")
	if _end_discards(s, 0):
		_ok(s._has_skill(1, "jixi") and s.view_for(0).players[1].max_hp == 3, "Zaoxian gates Jixi on real fields at prepare")
		if _act(s, "use", 22, 3, "jixi") and _act(s, "hidden"):
			_ok(s.view_for(0).players[1].field_cards.size() == 2, "Jixi pays the actual selected field")

	s = _fixture([3, 472, 8, 9, 11], {0:[["club", 1, "sha"]],1:[["heart", 1, "shan"]]},
		[FILL, FILL, ["heart", 8, "chitu"]])
	if _act(s, "use", 0, 1) and _act(s, "respond", 4) and _act(s, "invoke", -1, -1, "jie_tuntian"):
		_ok(s.view_for(1).hand.any(func(card: Dictionary) -> bool: return card.id == 22)
			and not s.view_for(0).players[1].has("field_cards"), "Jie Tuntian red heart enters hand, not the field pile")

	s = _fixture([52, 7, 8, 9, 11], {1:[["spade", 9, "sha", "thunder"]]})
	_ok(not _has(s, "pc_native_turn_skill", -1, 2, "tiaoxin"), "standard Tiaoxin does not target beyond the other player's range")
	if _act(s, "pc_native_turn_skill", -1, 1, "tiaoxin") and _act(s, "respond", 4):
		var used: Dictionary = _events(s, "use").back()
		_ok(used.actor == 1 and used.target == 0 and used.nature == "thunder" and s._sha_used == 0,
			"Tiaoxin commits the other player's elemental card without spending the active seat's Sha allowance")
	s = _fixture([473, 7, 8, 9, 11])
	if _act(s, "pc_native_turn_skill", -1, 2, "jie_tiaoxin") and _act(s, "hidden"):
		_ok(s.view_for(2).hand.size() == 3 and not _emitted(s, "use"), "Jie Tiaoxin may pick a far seat but cannot force an illegal Sha")

	s = _fixture([306, 7, 8, 9, 11], {1:[["heart", 3, "chitu"], ["club", 5, "shan"]]}, [], [1, 3, 4, 4, 4])
	if _act(s, "pc_native_turn_skill", -1, 1, "gongxin"):
		_ok(_d(s).materials.size() == 4 and s.view_for(2).decision.is_empty()
			and not _has(s, "reveal_card", 5), "Gongxin projection is private and the reveal choice is limited to heart")
		if _act(s, "reveal_card", 4) and _act(s, "top_revealed"):
			_ok(s._deck.front() == 4 and s.view_for(1).hand.size() == 3,
				"Qinxue's acquired Gongxin can move the real heart to deck top")


func _native_turn_rewards() -> void:
	var s := _fixture([307, 7, 8, 9, 11], {0:[FILL, ["heart", 1, "sha"], ["heart", 2, "sha"], ["spade", 3, "sha"]],
		2:[["heart", 4, "shan"]]})
	if _act(s, "pc_native_turn_skill", 0, 0, "jie_kurou"):
		_ok(s.view_for(0).hand.size() == 8 and _has(s, "use", 1, 2) and not _has(s, "use", 3, 2),
			"ZhaJiang draws 3 after HP loss; only the red Sha ignores distance")
		if _act(s, "use", 1, 2) and _act(s, "use", 2, 3):
			_ok(s.view_for(2).hand.any(func(card: Dictionary) -> bool: return card.id == 8)
				and s.view_for(0).players[2].hp == 3 and s.view_for(0).players[3].hp == 3,
				"red Sha bypasses Dodge and one extra use is available")

	s = _fixture([3, 418, 8, 9, 11], {0:[["club", 1, "sha"], ["club", 2, "sha"], ["club", 3, "sha"], ["club", 4, "sha"]]})
	_ok(s.view_for(0).players[1].oranges == 3, "HuaiJu starts with three real marks")
	for id: int in [0, 1, 2, 3]:
		if not _act(s, "use", id, 1):
			return
	_ok(_events(s, "damage_prevented").size() == 3 and _events(s, "damage").size() == 1
		and s.view_for(0).players[1].oranges == 0, "each prevented damage spends one orange; none means actual damage")
	if _end_discards(s, 0) and _act(s, "invoke", -1, -1, "zhenglun"):
		if _act(s, "use_orange", -1, -1, "yili") and _act(s, "turn_peer", -1, 3):
			_ok(s.view_for(0).players[3].oranges == 1 and s.view_for(1).hand.size() == 4,
				"Zhenglun replaces draw; Yili transfers a paid orange before play")

	s = _fixture([466, 7, 8, 9, 11])
	if _end_discards(s, 0) and _act(s, "turn_peer", -1, 1, "zhengu"):
		_ok(s.view_for(1).players[1].hand_count == 7,
			"ZhenGu fills immediately after owner's turn, before peer's normal draw")
		if _end_discards(s, 1):
			_ok(s.view_for(1).players[1].hand_count == 5, "ZhenGu runs once more at the peer's real next turn end")


func _native_card_skill_paths() -> void:
	var s := _fixture([457, 7, 8, 9, 11], {0:[["club", 1, "sha"], ["spade", 2, "sha"]],2:[["heart", 2, "shan"]]})
	if _act(s, "use", 0, 2) and _act(s, "invoke", -1, -1, "wanglie"):
		_ok(s.view_for(0).players[2].hp == 3 and not _has(s, "use")
			and s.view_for(2).hand.any(func(card: Dictionary) -> bool: return card.id == 8),
			"Wanglie's first use ignores range; invoke forbids the response and further play uses")

	s = _fixture([362, 7, 8, 9, 11], {0:[["club", 1, "sha"]]})
	if _act(s, "use", 0, 1):
		_ok(not _has(s, "card_peer", -1, 1) and _has(s, "card_peer", -1, 2), "Qizhi only permits a non-target of the current declaration")
		if _act(s, "card_peer", -1, 2) and _act(s, "hidden") and _end_discards(s, 0) and _act(s, "invoke", -1, -1, "jinqu"):
			while _d(s).get("effect") == "jinqu":
				if not _act(s, "discard"):
					return
			_ok(s.view_for(0).hand.size() == 1, "Jinqu discards to the real count of accepted Qizhi uses")

	s = _fixture([3, 458, 8, 9, 11], {0:[["club", 1, "sha"], ["club", 2, "sha"]]})
	if _act(s, "use", 0, 1) and _act(s, "use", 1, 1):
		_ok(s.view_for(0).players[1].hp == 2 and _events(s, "damage").size() == 1,
			"Fuyin shields the first eligible incoming card, but not the second in the same turn")
	s = _fixture([458, 7, 8, 9, 11], {0:[["club", 1, "guohe"]]})
	if _act(s, "use", 0, 1) and _act(s, "hidden") and _end_discards(s, 0) and _act(s, "invoke", -1, -1, "zuilun"):
		_ok(not _has(s, "keep_revealed") and s.view_for(1).decision.is_empty(),
			"Zuilun with no conditions preserves private deck order choices and cannot keep")
		if _act(s, "deck_top", 24) and _act(s, "deck_top", 22) and _act(s, "deck_top", 23):
			if _act(s, "lose_together", -1, 2):
				_ok(_events(s, "hp_loss").size() == 2 and s.view_for(0).players[0].hp == 3,
					"zero-condition Zuilun loses HP to both selected seats after reordering")

	s = _fixture([9, 8, 319, 7, 11], {1:[["club", 3, "bagua"]], 2:[["spade", 1, "sha"]]})
	if _end_discards(s, 0) and _act(s, "use", 4, 1) and _end_discards(s, 1) and _act(s, "use", 8, 1) and _act(s, "pass"):
		if _act(s, "remove_armor", -1, 1) and _act(s, "forced_duel", -1, 3, "jie_liyu"):
			_ok(s.view_for(2).hand.any(func(card: Dictionary) -> bool: return card.id == 4)
				and _events(s, "use").back().card == "juedou" and _events(s, "damage").back().target == 3,
				"Liyu takes the actual equipment and lets the hit victim pick the ensuing Duel target")

	s = _fixture([400, 7, 8, 9, 11], {0:[["heart", 1, "wuzhong"], ["heart", 2, "shunshou"]]},
		[FILL, FILL, ["heart", 8, "shan"]])
	_ok(_has(s, "use", 1, 3), "Jie Qicai permits a long-range trick")
	if _act(s, "use", 0, 0) and _act(s, "invoke", -1, -1, "jie_jizhi") and _act(s, "discard_drawn", 22):
		_ok(s.view_for(0).players[0].hand_limit == 5 and s._discard.has(22),
			"Jie Jizhi trades the actual drawn basic card for one extra hand limit")

	s = _fixture([400, 9, 8, 7, 11], {0:[["club", 2, "bagua"]],
		1:[["club", 1, "guohe"], ["spade", 2, "shunshou"]]})
	if _act(s, "use", 0, 0) and _end_discards(s, 0) and _act(s, "use", 4, 0):
		_ok(not _has(s, "remove_armor"), "Jie Qicai prevents another player from selecting the armor for discard")
		if _act(s, "hidden") and _act(s, "use", 5, 0) and _act(s, "remove_armor", -1, 0):
			_ok(s.view_for(1).hand.any(func(card: Dictionary) -> bool: return card.id == 0),
				"the same equipment can be gained; Qicai is not a generic immovability flag")

	s = _fixture([403, 8, 7, 9, 11], {0:[["club", 2, "bagua"]]}, [], [4, 1, 3, 4, 4])
	var lead := _d(s)
	var place: Array = lead.options.filter(func(op: Dictionary) -> bool:
		return op.skill == "jie_jieyin" and op.card == 0 and op.target == 1 and op.get("place_equip", false))
	if _ok(place.size() == 1, "Jie Jieyin exposes an explicit equip alternative") and _ok(
			s.submit(0, lead.request_id, lead.revision, String(place[0].id)).ok and s.audit_zones().is_empty(), "Jie Jieyin commits equip"):
		_ok(s.view_for(0).players[1].armor.id == 0 and s.view_for(0).players[1].hp == 2 and s.view_for(0).hand.size() == 6,
			"higher current health draws while lower health recovers, using the actual placed card")


func _native_card_gifts_and_template() -> void:
	var s := _fixture([424, 8, 7, 9, 11])
	if _act(s, "pc_native_card_skill_start", -1, -1, "jijie"):
		_ok(_d(s).materials[0].id == 44 and s.view_for(1).decision.is_empty(),
			"Jijie reads the real bottom, only the selecting seat sees its identity")
		if _act(s, "gift_peek", -1, 1) and _act(s, "invoke", -1, 1, "jiyuan"):
			_ok(s.view_for(1).hand.size() == 6 and s.view_for(1).hand.any(func(card: Dictionary) -> bool: return card.id == 44),
				"Jiyuan is offered after the actual gift and adds one draw")

	s = _fixture([3, 302, 8, 9, 11], {0:[["heart", 1, "sha"]],1:[["heart", 2, "shan"]]},
		[FILL, FILL, ["diamond", 8, "chitu"]])
	if _act(s, "use", 0, 1) and _act(s, "respond", 4) and _act(s, "invoke", -1, -1, "yajiao"):
		if _act(s, "gift_peek", -1, 2) and _act(s, "discard", 5, -1, "yajiao"):
			_ok(s.view_for(2).hand.any(func(card: Dictionary) -> bool: return card.id == 22) and s._discard.has(5),
				"Yajiao triggers on a real outside-turn hand response and pays when the classes differ")

	s = _fixture([417, 8, 7, 9, 11], {0:[["club", 2, "bagua"], ["club", 3, "zhuge"], ["club", 4, "dilu"]]})
	if _act(s, "use", 0, 0) and _act(s, "use", 1, 0) and _act(s, "use", 2, 0):
		if _act(s, "pc_native_card_skill_start", 20, -1, "feijun") and _act(s, "feijun_hand", -1, 1) and _act(s, "give", 4):
			_ok(s.view_for(0).hand.size() == 5 and s.view_for(1).hand.size() == 3 and _emitted(s, "skill", "binglue"),
				"Feijun compares after the payment; the actual selected giver causes first-time Binglue")

	s = _fixture([3, 305, 8, 9, 11], {0:[["heart", 1, "wanjian"]]})
	if _act(s, "use", 0, 0) and _act(s, "card_peer", -1, 2, "fenwei") and _act(s, "card_peer", -1, 3, "fenwei") and _act(s, "commit"):
		_ok(_events(s, "damage").size() == 2 and s.view_for(0).players[2].hp == 4 and s.view_for(0).players[3].hp == 4,
			"Fenwei protects both chosen announced targets while other targets still resolve")

	s = _fixture([9, 310, 8, 7, 11], {0:[["club", 1, "guohe"]]})
	if _act(s, "use", 0, 1) and _act(s, "invoke", -1, -1, "jie_qianxun"):
		_ok(s.view_for(0).players[1].set_aside_count == 4 and s.view_for(0).players[1].hand_count == 0,
			"Jie Qianxun sets aside all hand IDs privately before a single-target trick")
		if _act(s, "card_peer", -1, 2, "jie_lianying") and _act(s, "card_peer", -1, 3, "jie_lianying") and _act(s, "commit"):
			_ok(s.view_for(2).hand.size() == 5 and s.view_for(3).hand.size() == 5,
				"Jie Lianying counts the same atomic multi-card loss, not just its last physical card")
			if _end_discards(s, 0):
				_ok(s.view_for(1).hand.size() == 6 and not s.view_for(0).players[1].has("set_aside_count"),
					"set-aside physical cards return exactly once at that turn's end")


func _frozen_replays() -> void:
	var path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--legacy-fixtures="):
			path = arg.substr(18)
	if path.is_empty():
		return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not _ok(raw is Array and raw.size() == 12, "three replay fixtures from each previous native hero version are provided"):
		return
	var counts := {}
	for record: Dictionary in raw:
		var revision := K.native_hero_revision(record.mode, record.ruleset)
		counts[revision] = int(counts.get(revision, 0)) + 1
		_ok(Replay.validate_replay(record, false).ok, "frozen prior replay checksum: %s seed %d" % [revision, int(record.seed)])
	_ok(Roster.roster(Roster.REVISION_V1).size() == 40 and not K.new().start_military_hero_batch(1, Roster.key(1), Army.FIVE, {}, Roster.REVISION_V1),
		"a v2-only hero must not enter the frozen v1 roster")
	_ok(Roster.roster(Roster.REVISION_V2).size() == 56 and not K.new().start_military_hero_batch(1, Roster.key(38), Army.FIVE, {}, Roster.REVISION_V2),
		"a v3-only hero must not enter the frozen v2 roster")
	_ok(Roster.roster(Roster.REVISION_V3).size() == 79 and not K.new().start_military_hero_batch(1, Roster.key(50), Army.FIVE, {}, Roster.REVISION_V3),
		"a v4-only hero must not enter the frozen v3 roster")
	_ok(Roster.roster(Roster.REVISION_V4).size() == 102 and not K.new().start_military_hero_batch(1, Roster.key(48), Army.FIVE, {}, Roster.REVISION_V4),
		"a v5-only hero must not enter the frozen v4 roster")
	for revision: String in [Roster.REVISION_V1, Roster.REVISION_V2, Roster.REVISION_V3, Roster.REVISION_V4]:
		_ok(int(counts.get(revision, 0)) == 3, "exact old rules revision " + revision + " had three frozen replays")
	print("PC_HERO_FROZEN_REPLAY v1=", counts.get(Roster.REVISION_V1, 0), " v2=", counts.get(Roster.REVISION_V2, 0),
		" v3=", counts.get(Roster.REVISION_V3, 0), " v4=", counts.get(Roster.REVISION_V4, 0))


func _end_discards(s: K, seat: int) -> bool:
	if not _act(s, "end"):
		return false
	while s.waiting_seat() == seat and _d(s).kind == "discard":
		if not _act(s, "discard"):
			return false
	return true


func _sweep() -> void:
	var versions: Array = Roster.roster(Roster.REVISION_V5)
	var played := {}
	var outcomes := {}
	var modes := {}
	for i in versions.size():
		var mode := Army.FIVE if i % 2 == 0 else Army.EIGHT
		var s := K.new()
		var hero: String = versions[i]
		if not _ok(s.start_military_hero_batch(217 + i * 757, hero, mode, {}, Roster.REVISION_V5), "stock start " + hero):
			return
		played[hero] = true
		modes[mode] = int(modes.get(mode, 0)) + 1
		for _n in K.REPLAY_LIMIT:
			if s.finished():
				break
			var actor := s.waiting_seat()
			if not _ok(actor >= 0, "no unresolved kernel state"):
				return
			var v := s.view_for(actor)
			var option := AI.pick(v)
			if not _ok(not option.is_empty() and s.submit(actor, v.decision.request_id, v.decision.revision, option.id).ok
					and s.audit_zones().is_empty(), "%s seed %d conserves physical zones" % [mode, i]):
				return
		var record := s.replay_record()
		var check := Replay.validate_replay(record, false)
		if not _ok(s.finished() and check.ok, "stock match finishes and replay reproduces it; %s / seed %d / turn %d / %d commands / %s / %s" % [
				hero, record.seed, s.view_for(0).turn, record.commands.size(), s.finished(), check.get("reason", "")]):
			print("HERO_BATCH_STOCK_LAST ", JSON.stringify(record.commands.slice(-8)))
			return
		var winner: String = s.view_for(0).winner
		outcomes[winner] = int(outcomes.get(winner, 0)) + 1
	_ok(played.size() == Roster.ROWS.size(), "each proven version appears as chosen local seat in aggregate run")
	print("PC_HERO_BATCH01_AI games=%d modes=%s outcomes=%s" % [played.size(), JSON.stringify(modes), JSON.stringify(outcomes)])


func _d(s: K) -> Dictionary:
	return {} if s.waiting_seat() < 0 else s.view_for(s.waiting_seat()).decision


func _find(s: K, action: String, card: int, target: int, skill: String) -> Dictionary:
	for o: Dictionary in _d(s).get("options", []):
		if o.action == action and (card < 0 or card == o.card) and (target < 0 or target == o.target) and (skill.is_empty() or skill == o.skill):
			return o
	return {}


func _has(s: K, action: String, card := -1, target := -1, skill := "") -> bool:
	return not _find(s, action, card, target, skill).is_empty()


func _act(s: K, action: String, card := -1, target := -1, skill := "") -> bool:
	var d := _d(s)
	var op := _find(s, action, card, target, skill)
	return _ok(not op.is_empty() and s.submit(int(d.actor), int(d.request_id), int(d.revision), op.id).ok
		and s.audit_zones().is_empty(), "%s %s / %d / %d at %s (%s)" % [action, skill, card, target, d.get("kind"), d.get("effect")])


func _events(s: K, kind: String) -> Array:
	return s.view_for(0).events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _emitted(s: K, kind: String, skill := "") -> bool:
	return _events(s, kind).any(func(e: Dictionary) -> bool: return skill.is_empty() or e.get("skill") == skill)


func _ok(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("HERO_BATCH01: " + message)
	return condition
