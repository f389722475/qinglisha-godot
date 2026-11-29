extends "res://tests/test_original_pc_native_hero_batch02.gd"
## Fixed native branches for charge, round-scoped private piles, and faction.
const CHARGE_PLAY := "pc_native_charge_play"
const CAPTURE := "pc_native_jie_zhoufei_choice"


func _run() -> void:
	_directed()
	_frozen_batch02()
	_frozen_roster_and_guhuo()
	_qizhi_and_jinqu()
	_kongsheng_and_liangyin()
	_kongsheng_off_turn()
	_jie_juzhan()
	print("PC_HERO_BATCH02_ADVANCED %s checks=%d" % ["PASS" if _failures == 0 else "FAIL", _checks])
	if _failures == 0 and "--stock" in OS.get_cmdline_user_args():
		_batch02_stock()
	quit(int(_failures > 0))


func _act_value(s: K, action: String, field: String, value: Variant) -> bool:
	var d := _d(s)
	for op: Dictionary in d.get("options", []):
		if op.action == action and op.get(field) == value:
			return _ok(s.submit(int(d.actor), int(d.request_id), int(d.revision), op.id).ok
				and s.audit_zones().is_empty(), "%s chooses %s at %s" % [action, value, d.kind])
	return _ok(false, "Missing %s with %s=%s" % [action, field, value])


func _frozen_roster_and_guhuo() -> void:
	var older := Roster.roster(Roster.REVISION_B2_V2)
	_ok(older.size() == 132 and [899, 903, 912].all(func(id: int) -> bool: return not older.has(Roster.key(id))),
		"doc79 roster order remains exactly the pre-advanced snapshot")
	var s := _fixture([33, 3, 5, 11, 9], {0: [["club", 1, "tao"]]}, [], [], Roster.REVISION_V5)
	_ok(_has(s, "pc_hero_guhuo_begin", -1, -1, "guhuo"), "the pre-batch-two revision retains the original proactive bluff offer")


func _qizhi_and_jinqu() -> void:
	var s := _fixture([912, 3, 9, 11, 17], {0: [["club", 1, "sha"], ["heart", 2, "wuzhong"],
		["club", 3, "tiesuo"], ["club", 4, "qinggang"]]})
	_ok(s.view_for(0).players[0].charge == 1 and s.view_for(1).players[0].charge_cap == 2,
		"native charge pool starts at one with a two-point public ceiling")
	if not _act(s, CHARGE_PLAY, -1, 2, "jie_qizhi"):
		return
	_ok(s.view_for(0).players[0].charge == 0 and s.view_for(2).hand.size() == 6 and not _has(s, CHARGE_PLAY),
		"Qizhi spends one point, draws two to a real target, and cannot spend at zero")
	if not (_act(s, "recast", 2) and _act(s, "use", 3) and _act(s, "use", 0, 1)):
		return
	_ok(_d(s).effect == "jie_qizhi" and _d(s).target == 2 and _d(s).private_read.size() == 6
		and s.view_for(1).decision.is_empty() and s.view_for(2).decision.is_empty(),
		"only the author sees the marked target's hand; equipment/recast did not count towards Jinqu")
	if not (_act(s, "reveal_and_discard", 8, 2, "jie_qizhi") and _act(s, "use", 1)):
		return
	_ok(_d(s).effect == "jie_jinqu" and _has(s, "charge_peer", -1, 0)
		and _d(s).options.size() == 1, "second eligible use triggers mandatory charge; only positive caps appear")
	if not (_act(s, "charge_peer", -1, 0, "jie_jinqu") and _act(s, "reveal_and_discard", 9, 2, "jie_qizhi")):
		return
	_ok(not _has(s, CHARGE_PLAY, -1, 2) and _has(s, CHARGE_PLAY, -1, 1),
		"recharging does not reset the once-per-target play limit")
	if _act(s, CHARGE_PLAY, -1, 1, "jie_qizhi") and _end_discards(s, 0):
		_ok(s.view_for(0).players[0].charge == 0 and s.view_for(0).hand.size() == 5
			and _native_event(s, "jie_qizhi", 1640) and _native_event(s, "jie_jinqu", 1641),
			"end-phase draw follows peak one, not the depleted current charge")
	s = _fixture([912, 3, 9, 11, 17], {0: [["heart", 1, "wuzhong"], ["heart", 2, "wuzhong"]]})
	if _act(s, "use", 0) and _act(s, "use", 1) and _act(s, "charge_peer", -1, 0, "jie_jinqu"):
		_ok(s.view_for(0).players[0].charge == 2, "the actual pair of uses raises peak to two")
		if _act(s, CHARGE_PLAY, -1, 0, "jie_qizhi") and _act(s, CHARGE_PLAY, -1, 1, "jie_qizhi") and _end_discards(s, 0):
			_ok(s.view_for(0).hand.size() == 6 and s.view_for(0).players[0].charge == 0,
				"two temporary points can both be spent without losing the recorded peak")


func _kongsheng_and_liangyin() -> void:
	var s := _fixture([899, 3, 9, 11, 17], {0: [["club", 1, "sha"], ["club", 2, "shan"], ["club", 3, "sha"]]},
		[], [4, 4, 2, 4, 4])
	if not (_act(s, "select", 0, 0, "jie_kongsheng") and _act(s, "select", 1, 0, "jie_kongsheng")
			and _act(s, "commit", -1, 0, "jie_kongsheng")):
		return
	var hidden: Dictionary = s.view_for(4).players[0].general_piles["jie_kongsheng:0"]
	_ok(hidden.count == 2 and not hidden.has("faces") and _d(s).stage == "draw_peer"
		and _native_event(s, "jie_kongsheng", 1597), "one placement batch drives one draw offer with faces private")
	if not (_act(s, "choose_peer", -1, 2, "jie_liangyin") and _act(s, "use", 2, 1) and _end_discards(s, 0)):
		return
	_ok(_d(s).stage == "use" and _has(s, "use", 0, 1) and not _has(s, "use", 1),
		"end-phase card use ignores ordinary Sha quota, but does not invent a Shan use")
	if not _act(s, "use", 0, 1):
		return
	_ok(s.view_for(0).players[1].hp == 2 and s.view_for(0).hand.any(func(card: Dictionary) -> bool: return card.id == 1)
		and not s.view_for(0).hand.any(func(card: Dictionary) -> bool: return card.id == 0) and _d(s).stage == "strip_peer",
		"one selected card resolves normally; only the remainder returns and triggers actual pile gain")
	if not (_act(s, "choose_peer", -1, 2, "jie_liangyin") and _act(s, "discard", 8, 2, "jie_liangyin")):
		return
	for seat in range(1, 5):
		if not _end_discards(s, seat):
			return
	_ok(s.view_for(0).round == 1 and _d(s).stage == "round" and _d(s).options.size() == 2,
		"the old round finishes before increment, and repeated selections of one seat count as one distinct target")
	if _act(s, "recover", -1, 2, "jie_liangyin"):
		_ok(s.view_for(0).round == 2 and s.view_for(0).players[2].hp == 3
			and not s._players[0].has("b3_liangyin_targets") and _native_event(s, "jie_liangyin", 1596),
			"unique selected player heals exactly once and the next round clears the record")


func _kongsheng_off_turn() -> void:
	var s := _fixture([3, 899, 9, 11, 17], {0: [["club", 1, "sha"]]})
	if not _act(s, "use", 0, 1):
		return
	_ok(_d(s).kind == CAPTURE and _d(s).actor == 1 and _d(s).target == 0
		and _d(s).options.all(func(o: Dictionary) -> bool: return o.card < 0),
		"life loss chooses backs from the current turn seat without leaking hand IDs")
	if not (_act(s, "select_hidden", -1, 0) and _act(s, "commit", -1, 0)):
		return
	var holder: Dictionary = s.view_for(2).players[0]
	_ok(not holder.general_piles["jie_kongsheng:1"].has("faces")
		and s.view_for(1).players[0].general_piles["jie_kongsheng:1"].faces.size() == 1,
		"only shelf owner and the actual controller may inspect the chosen packet")
	if _act(s, "pass") and _end_discards(s, 0) and _act(s, "use", -1, 1):
		_ok(not s.view_for(0).players[1].offensive_mount.is_empty()
			and not s.view_for(0).players[0].has("general_piles"), "Zhou Fei equips the legitimate held material on herself")
	s = _fixture([899, 3, 9, 11, 17], {0: [["heart", 2, "tao"]]}, [], [2, 4, 4, 4, 4])
	if _act(s, "pass") and _act(s, "use", 0):
		_ok(_d(s).effect == "jie_kongsheng" and _d(s).stage == "hold" and s.view_for(0).players[0].hp == 3,
			"actual recovery separately triggers Kongsheng after the preparation occurrence")
	s = _fixture([3, 899, 9, 11, 17], {0: [["club", 1, "sha"]], 1: [["heart", 2, "tao"]]}, [], [4, 1, 4, 4, 4])
	if _act(s, "use", 0, 1):
		_ok(_d(s).kind == "rescue" and _d(s).actor == 1, "a lethal hit cannot interrupt the rescue to put cards into a pile")
		if _act(s, "respond", 4):
			_ok(_d(s).effect == "jie_kongsheng" and s.view_for(1).players[1].hp == 1,
				"the queued Kongsheng window opens only after the dying player is saved")


func _jie_juzhan() -> void:
	var s := _fixture([903, 3, 9, 11, 17], {0: [["club", 1, "sha"], ["club", 2, "guohe"]]})
	_ok(_d(s).kind == "pc_native_faction_choice" and _d(s).options.size() == 2 and s.view_for(2).decision.is_empty(),
		"two native factions are mandatory match-start decisions belonging to the correct seat")
	if _act_value(s, "set_faction", "faction", "蜀") and _act(s, "use", 0, 1):
		_ok(_d(s).stage == "yin" and not _d(s).rising and s.view_for(2).players[0].profile.faction == "蜀",
			"Shu starts Yin, and own first Sha offers ordinary Juzhan without rising")
		if _act(s, "select_target", -1, 1) and _act(s, "commit") and _act(s, "hidden", -1, 1):
			_ok(not _has(s, "use", 1, 1) and _has(s, "use", 1, 2) and s.view_for(0).players[1].hp == 3
				and _native_event(s, "jie_juzhan", 1612), "locks only future uses against that seat, not the current hit")

	var hands := {0: [["club", 1, "sha"], ["club", 2, "sha"], ["club", 3, "sha"], ["club", 4, "sha"]]}
	s = _fixture([3, 903, 5, 11, 9], hands)
	if not (_act_value(s, "set_faction", "faction", "蜀") and _act(s, "use", 0, 4) and _act(s, "use", 1, 4)
			and _act(s, "use", 2, 4)):
		return
	_ok(_d(s).actor == 1 and _d(s).stage == "yin" and not _d(s).rising,
		"third global Sha alone gives the choice but does not satisfy both rising conditions")
	if _act(s, "select_target", -1, 4) and _act(s, "commit") and _act(s, "hidden"):
		_ok(_events(s, "rising").is_empty() and s.view_for(1).players[1].juzhan.side == "yang",
			"ordinary global-count activation still flips the skill and does not change quota")

	s = _fixture([3, 903, 5, 11, 9], hands)
	if not (_act_value(s, "set_faction", "faction", "群") and _act(s, "use", 0, 4) and _act(s, "use", 1, 4)
			and _act(s, "use", 2, 1)):
		return
	_ok(_d(s).stage == "yang" and _d(s).rising and s.view_for(0).players[1].juzhan.count == 3
		and not s.view_for(1).hand.any(func(card: Dictionary) -> bool: return card.id == 2),
		"own target on third global occurrence qualifies; do not reclaim before the hit settles")
	if _act(s, "invoke", -1, 0, "jie_juzhan"):
		_ok(not _has(s, "use", 3, 1) and s.view_for(1).hand.any(func(card: Dictionary) -> bool: return card.id == 2)
			and s.view_for(1).players[1].hp == 3 and _events(s, "rising").size() == 1,
			"both conditions grant one extra Sha and only then gain the actual resolved material")
		if _end_discards(s, 0):
			_ok(s.view_for(0).active == 1 and s._standard_sha_limit(1, "") == 2
				and s.view_for(1).players[1].juzhan.side == "yin", "the gained quota and mode persist into his turn")
