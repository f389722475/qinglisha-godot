extends "res://tests/test_original_pc_native_hero_batch01.gd"
## Batch two's new interactions and the production five/eight-seat sweep.
const Batch02 := preload("res://content/pc_hero_batch02.gd")
const TURN_PLAY := "pc_native_turn_skill"
const SECOND_PLAY := "pc_native_batch02_play"


func _run() -> void:
	_directed()
	_frozen_batch02()
	print("PC_HERO_BATCH02_DIRECTED %s checks=%d" % ["PASS" if _failures == 0 else "FAIL", _checks])
	if _failures == 0 and "--stock" in OS.get_cmdline_user_args():
		_batch02_stock()
	quit(int(_failures > 0))


func _directed() -> void:
	_new_roster()
	_jie_hunzi()
	_jie_zhijian()
	_jie_fangquan()
	_jie_liegong()
	_jie_kuanggu_qimou()
	_jie_shensu()
	_yingjian_shixin()
	_dujin()
	_fenyin()
	_jie_jushou_jiewei()
	_jie_tianxiang()
	_jie_hongyan()


func _frozen_batch02() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--frozen-doc77="):
			_frozen_doc(arg.trim_prefix("--frozen-doc77="), Roster.REVISION_V5, "DOC77")
		elif arg.begins_with("--frozen-doc78="):
			_frozen_doc(arg.trim_prefix("--frozen-doc78="), Roster.REVISION_B2_V1, "DOC78")
		elif arg.begins_with("--frozen-doc79="):
			_frozen_doc(arg.trim_prefix("--frozen-doc79="), Roster.REVISION_B2_V2, "DOC79")
		elif arg.begins_with("--frozen-doc80="):
			_frozen_doc(arg.trim_prefix("--frozen-doc80="), Roster.REVISION_B2_V3, "DOC80")
		elif arg.begins_with("--frozen-doc81="):
			_frozen_doc(arg.trim_prefix("--frozen-doc81="), Roster.REVISION_B2_V4, "DOC81")
		elif arg.begins_with("--frozen-doc82="):
			_frozen_doc(arg.trim_prefix("--frozen-doc82="), Roster.REVISION_B2_V5, "DOC82")
		elif arg.begins_with("--frozen-doc83="):
			_frozen_doc(arg.trim_prefix("--frozen-doc83="), Roster.REVISION_B2_V6, "DOC83")
		elif arg.begins_with("--frozen-doc84="):
			_frozen_doc(arg.trim_prefix("--frozen-doc84="), Roster.REVISION_B2_V7, "DOC84")


func _new_roster() -> void:
	_ok(Roster.roster(Roster.REVISION_V5).size() == 121 and Roster.roster().size() == 121 + Batch02.ROWS.size(),
		"the first roster is unchanged and batch two grows independently")
	var previous := Roster.roster(Roster.REVISION_B2_V1)
	_ok(previous.size() == 130 and not previous.has(Roster.key(30011)) and not previous.has(Roster.key(30012)),
		"the previous second-cohort revision keeps the nine original additions only")
	for id: int in Batch02.ROWS:
		_ok(Roster.roster().has(Roster.key(id)) and not K.new().start_military_hero_batch(19, Roster.key(id),
			Army.EIGHT, {}, Roster.REVISION_V5), "batch two native ID %d is current-only" % id)


func _native_event(s: K, skill: String, id: int) -> bool:
	return _events(s, "skill").any(func(e: Dictionary) -> bool: return e.skill == skill and e.get("native_spell_id") == id)


func _jie_hunzi() -> void:
	var s := _fixture([481, 3, 5, 11, 9], {}, [], [2, 4, 4, 4, 4])
	_ok(_native_event(s, "jie_hunzi", 11118) and _native_event(s, "jie_yingzi", 712),
		"Jie Hunzi wakes at 2 HP and gains the correct locked Yingzi")
	_ok(s.view_for(0).players[0].max_hp == 4 and s.view_for(0).hand.size() == 7 and s._has_skill(0, "yinghun")
		and s._native_hand_limit(0, 2) == 4, "subtract one maximum HP, acquire Yinghun, draw three and keep maximum-HP cap")
	s = _fixture([481, 3, 5, 11, 9], {}, [], [3, 4, 4, 4, 4])
	_ok(not _emitted(s, "skill", "jie_hunzi") and s.view_for(0).players[0].max_hp == 5
		and not s._has_skill(0, "yinghun"), "Jie Hunzi does not wake at three HP")
	s = _fixture([54, 3, 5, 11, 9], {}, [], [2, 4, 4, 4, 4])
	_ok(not _emitted(s, "skill", "hunzi"), "old Sun Ce retains its one-HP threshold")


func _jie_zhijian() -> void:
	var s := _fixture([482, 3, 5, 11, 9], {0: [["club", 1, "cixiong"], ["heart", 2, "qinggang"]]})
	if not _act(s, TURN_PLAY, 0, 1, "jie_zhijian"):
		return
	_ok(s.view_for(0).players[1].weapon.id == 0 and s.view_for(0).hand.size() == 6
		and _native_event(s, "jie_zhijian", 11119), "transfer preserves the equipment's ID and only draws one for the giver")
	_ok(not _has(s, TURN_PLAY, 1, 1, "jie_zhijian"), "a peer already equipped in that slot is not legal")
	if _act(s, "use", 1):
		var count := _events(s, "skill").filter(func(e: Dictionary) -> bool: return e.skill == "jie_zhijian").size()
		_ok(count == 2 and s.view_for(0).players[0].weapon.id == 1 and s.view_for(0).hand.size() == 6,
			"actual self equipment use pays and draws once; the transfer never counts as an equipment use")


func _jie_fangquan() -> void:
	var s := _fixture([483, 3, 5, 11, 9], {}, [], [2, 2, 4, 4, 4])
	# HP is tied for lowest, so Ruoyu is checked before the play-stage choice.
	_ok(_native_event(s, "ruoyu", 129) and s._has_skill(0, "jijiang"), "Jie Liu Shan retains Ruoyu and the native gained Jijiang")
	if not _act(s, "invoke", -1, -1, "jie_fangquan"):
		return
	_ok(not _has(s, "end") and s.view_for(0).phase == "discard", "accepting the upgrade skips play")
	while s.waiting_seat() == 0 and _d(s).kind == "discard":
		if not _act(s, "discard"):
			return
	_ok(s.view_for(0).hand.size() == 5 and _d(s).get("stage") == "cost" and s.view_for(0).phase == "end",
		"hand limit is now max HP 5, then the extra-turn cost is offered after the turn")
	if _act(s, "select") and _act(s, "turn_peer", -1, 2):
		_ok(s.view_for(0).active == 2 and _events(s, "extra_turn").back().skill == "jie_fangquan",
			"pay one physical hand card and insert the chosen seat's turn")
		if _end_discards(s, 2):
			_ok(s.view_for(0).active == 1, "normal rotation resumes where it was interrupted")


func _jie_liegong() -> void:
	var s := _fixture([30008, 3, 9, 11, 16], {0: [["club", 9, "sha"], ["club", 1, "sha"]],
		2: [["heart", 8, "shan"]]}, [], [4, 4, 3, 4, 3])
	_ok(_has(s, "use", 0, 2) and not _has(s, "use", 1, 2), "use actual Sha rank as reach, not an unlimited skill")
	if _act(s, "use", 0, 2):
		_ok(_d(s).get("no_dodge") and _d(s).get("extra_damage") == 0,
			"hand-count threshold alone prohibits Shan, not extra damage")
		if _act(s, "invoke", -1, 2, "jie_liegong"):
			_ok(s.view_for(0).players[2].hp == 2 and s.view_for(2).hand.size() == 4
				and _native_event(s, "jie_liegong", 297), "Jie Liegong bypasses the actual dodge decision")
	s = _fixture([30008, 3, 9, 11, 16], {0: [["club", 9, "sha"], ["club", 2, "qinggang"],
		["heart", 3, "bagua"], ["heart", 4, "chitu"]], 2: [["heart", 8, "shan"]]}, [], [3, 4, 4, 4, 3])
	if _act(s, "use", 1) and _act(s, "use", 2) and _act(s, "use", 3) and _act(s, "use", 0, 2):
		_ok(not _d(s).get("no_dodge") and _d(s).get("extra_damage") == 1,
			"lower HP gives damage alone; sparse hand cannot suppress the response")
		if _act(s, "invoke", -1, 2, "jie_liegong"):
			_ok(_d(s).kind == "dodge" and _has(s, "respond", 8), "target retains its physical Shan option")
			if _act(s, "pass"):
				_ok(s.view_for(0).players[2].hp == 2, "the unavoided hit deals two")


func _jie_kuanggu_qimou() -> void:
	var s := _fixture([30009, 3, 9, 11, 16], {0: [["club", 1, "sha"], ["spade", 2, "sha"],
		["club", 3, "sha"], ["heart", 4, "jiu"]]}, [], [4, 4, 4, 4, 3])
	_ok(not _has(s, "use", 0, 2), "two-seat attack starts out of reach")
	if not _act(s, SECOND_PLAY, -1, 0, "qimou"):
		return
	var cost: Dictionary = _d(s).options.filter(func(o: Dictionary) -> bool: return o.get("amount") == 2)[0]
	var d := _d(s)
	if not _ok(s.submit(0, d.request_id, d.revision, cost.id).ok and s.audit_zones().is_empty(),
		"accept the explicit two-HP Qimou cost"):
		return
	_ok(s.view_for(0).players[0].hp == 2 and _events(s, "damage").is_empty() and _native_event(s, "qimou", 296)
		and not _has(s, SECOND_PLAY) and _has(s, "use", 0, 2), "limited HP loss opens range and does not count as damage")
	if _act(s, "use", 3) and _act(s, "use", 0, 2):
		_ok(s.view_for(0).players[2].hp == 2 and _d(s).effect == "jie_kuanggu", "damage before subtraction sees Qimou-adjusted distance")
		if _act(s, "recover", -1, 0, "jie_kuanggu") and _act(s, "draw", -1, 0, "jie_kuanggu"):
			_ok(s.view_for(0).players[0].hp == 3 and _native_event(s, "jie_kuanggu", 295),
				"each of two damage points independently chooses heal or draw")
			if _act(s, "use", 1, 1) and _act(s, "pass") and _act(s, "use", 2, 3) and _act(s, "pass"):
				_ok(s._standard_sha_limit(0, "") == 3 and s._standard_sha_limit(1, "") == 1,
					"Qimou allows two extra Sha only for the current owner")


func _jie_shensu() -> void:
	var s := _fixture([30010, 3, 9, 11, 16], {0: [["club", 1, "bagua"]]})
	_ok(_d(s).get("skip_phase") == "judge", "version starts with first Shensu option")
	if _act(s, "select_target", -1, 2, "jie_shensu"):
		_ok(_d(s).get("skip_phase") == "play" and s.view_for(0).hand.size() == 4, "unlimited Sha skips actual judge and draw")
		if _act(s, "select", 0, -1, "jie_shensu") and _act(s, "select_target", -1, 1, "jie_shensu"):
			_ok(_d(s).get("skip_phase") == "discard" and s.view_for(0).hand.size() == 3,
				"second branch pays equipment and skips play")
			if _act(s, "select_target", -1, 3, "jie_shensu"):
				var skipped := _events(s, "phase_skipped").filter(func(e: Dictionary) -> bool: return e.skill == "jie_shensu")
				_ok(skipped.map(func(e: Dictionary) -> String: return e.phase) == ["judge", "draw", "play", "discard"]
					and s.view_for(0).players[0].face_down and _native_event(s, "jie_shensu", 363),
					"the third choice flips the actual portrait and skips discard with its own free Sha")


func _yingjian_shixin() -> void:
	var s := _fixture([70, 3, 9, 11, 16], {0: [["club", 1, "sha"]]})
	if _act(s, "select_target", -1, 2, "yingjian"):
		_ok(s.view_for(0).players[2].hp == 3 and _has(s, "use", 0, 1) and _native_event(s, "yingjian", 11006),
			"Sun Ru's preparation Sha has no physical material, range limit or play quota consumption")
	s = _fixture([3, 70, 9, 11, 16], {0: [["heart", 2, "sha", "fire"], ["club", 3, "sha", "thunder"]]})
	if _act(s, "use", 0, 1):
		_ok(s.view_for(0).players[1].hp == 3 and _events(s, "damage").is_empty() and _native_event(s, "shixin", 600),
			"ShiXin prevents fire damage before subtracting any HP")
		if _act(s, "use", 1, 1):
			_ok(s.view_for(0).players[1].hp == 2 and _events(s, "damage").size() == 1,
				"Thunder is not prevented")


func _dujin() -> void:
	for n: int in [1, 3]:
		var s := _fixture([71, 3, 9, 11, 16], {0: [["club", 1, "bagua"], ["club", 2, "qinggang"],
			["heart", 3, "chitu"]]}, [], [4, 4, 4, 4, 3])
		if not _act(s, "pass"):
			return
		_ok(s.view_for(0).hand.size() == 6, "Dujin is optional and decline keeps the ordinary draw")
		for id in n:
			if not _act(s, "use", id):
				return
		for seat in 5:
			if not _end_discards(s, seat):
				return
		var held: int = s.view_for(0).hand.size()
		if _act(s, "invoke", -1, 0, "dujin"):
			_ok(s.view_for(0).hand.size() == held + (3 if n == 1 else 4) and _native_event(s, "dujin", 602),
				"Dujin floors half of %d equipped cards rather than rounding it up" % n)


func _fenyin() -> void:
	var s := _fixture([132, 3, 9, 11, 16], {0: [["heart", 1, "bagua"], ["club", 2, "qinggang"],
		["club", 3, "dilu"], ["heart", 4, "sha"]]}, [["club", 5, "tiesuo"], FILL])
	if _act(s, "use", 0):
		_ok(_d(s).kind == "play", "the first colored use records color without a reward")
		if _act(s, "use", 1):
			_ok(_d(s).effect == "fenyin", "red-to-black use opens optional FenYin")
			if _act(s, "pass") and _act(s, "use", 2):
				_ok(_d(s).kind == "play", "same-color use draws nothing even after declining the earlier trigger")
				if _act(s, "recast", 20) and _act(s, "use", 3, 1) and _act(s, "invoke", -1, -1, "fenyin"):
					_ok(_native_event(s, "fenyin", 242) and s.view_for(0).hand.size() == 3,
						"recast does not count as a use; red attack draws exactly one")
	s = _fixture([132, 3, 9, 11, 16], {0: [["heart", 1, "zhangba"], ["heart", 2, "tao"],
		["club", 3, "shan"], ["club", 4, "dilu"]]}, [], [4, 4, 4, 4, 3])
	if _act(s, "use", 0) and _act(s, "spear") and _act(s, "select", 1) and _act(s, "select", 2) and _act(s, "aim", -1, 1):
		_ok(_d(s).kind == "play" and _act(s, "use", 3) and _d(s).kind == "play" and not _emitted(s, "skill", "fenyin"),
			"mixed-color virtual Sha does not trigger or retain a previous colored use")


func _jie_jushou_jiewei() -> void:
	var s := _fixture([30011, 3, 9, 11, 17],
		{0: [["club", 1, "bagua"], ["heart", 2, "qinggang"], ["club", 3, "bagua"]], 1: [["club", 4, "guohe"]]})
	if not (_act(s, "use", 1) and _act(s, "end") and _act(s, "invoke", -1, -1, "jie_jushou")):
		return
	_ok(s.view_for(0).players[0].face_down and s.view_for(0).hand.size() == 9 and not _has(s, "pass")
		and _native_event(s, "jie_jushou", 370), "Jie Jushou flips first, draws four and requires a physical hand payment")
	if not _act(s, "select", 0):
		return
	_ok(s.view_for(0).players[0].armor.id == 0
		and _events(s, "use").any(func(e: Dictionary) -> bool: return e.actor == 0 and e.card == "bagua"),
		"selecting equipment actually uses the same card rather than discarding it")
	if not _act(s, "use", 4, 0):
		return
	_ok(_d(s).kind == "counter" and _has(s, "respond", 0, -1, "jie_wei") and not _has(s, "respond", 2, -1, "jie_wei"),
		"Jie Wei Wuxie comes from an occupied equipment slot, never from hand")
	if not _act(s, "respond", 0, -1, "jie_wei"):
		return
	_ok(s.view_for(0).players[0].armor.is_empty() and _native_event(s, "jie_wei", 371), "Wuxie spends the equipment material")
	if _d(s).kind == "counter" and not _act(s, "pass"):
		return
	for seat in range(1, 5):
		if not _end_discards(s, seat):
			return
	_ok(s.view_for(0).active == 0 and not s.view_for(0).players[0].get("face_down", false)
		and s.view_for(0).phase == "end" and _d(s).effect == "jie_wei",
		"automatic return to front offers Jie Wei even though the turn is skipped")
	if _act(s, "select", 2) and _act(s, "wei_move_field", 1, 2, "jie_wei"):
		_ok(s.view_for(0).players[0].weapon.is_empty() and s.view_for(0).players[2].weapon.id == 1
			and _events(s, "wei_field_moved").back().skill == "jie_wei", "discard one hand card and actually move a board card")
	s = _fixture([30011, 3, 9, 11, 17], {0: [FILL, ["club", 1, "sha"]]})
	if _end_discards(s, 0) and _act(s, "invoke", -1, -1, "jie_jushou"):
		if _act(s, "select", 1):
			_ok(_events(s, "discard").back().reason == "jie_jushou", "selecting a basic card discards it instead of using it")


func _jie_tianxiang() -> void:
	var hands := {0: [["heart", 2, "sha", "fire"]], 1: [["spade", 4, "guohe"], ["diamond", 5, "guohe"]]}
	var s := _fixture([3, 30012, 9, 11, 17], hands, [], [4, 3, 2, 4, 4])
	if _act(s, "use", 0, 1):
		_ok(_d(s).effect == "jie_tianxiang" and _has(s, "select", 4) and not _has(s, "select", 5),
			"only qualifying heart hand cards, including effective spade-as-heart, pay Tianxiang")
		if _act(s, "select", 4) and _act(s, "select_target", -1, 2) and _act(s, "transfer_damage", -1, 2):
			var hits := _events(s, "damage")
			_ok(s.view_for(0).players[1].hp == 3 and hits.size() == 1 and hits[0].actor == 0 and hits[0].target == 2
				and hits[0].amount == 1 and not hits[0].has("nature") and _native_event(s, "jie_tianxiang", 382),
				"prevent the original packet; one new ordinary damage from the original source")
			_ok(s.view_for(2).hand.size() == 7, "the receiver draws lost HP after the damage")
	s = _fixture([3, 30012, 9, 11, 17], hands, [], [4, 3, 2, 4, 4])
	if _act(s, "use", 0, 1) and _act(s, "select", 4) and _act(s, "select_target", -1, 2) and _act(s, "lose_hp", -1, 2):
		var given: Array = s.view_for(2).hand.filter(func(card: Dictionary) -> bool: return card.id == 4)
		_ok(_events(s, "damage").is_empty() and s.view_for(0).players[1].hp == 3 and s.view_for(0).players[2].hp == 1
			and given.size() == 1 and given[0].suit == "spade", "HP-loss branch gives back the original material, not a permanent heart card")


func _jie_hongyan() -> void:
	for use_spade in [false, true]:
		var target := 2 if use_spade else 1
		var tail: Array = [FILL, FILL]
		if use_spade:
			tail.append_array([FILL, FILL])
		tail.append(["spade" if use_spade else "heart", 4, "shan"])
		var s := _fixture([3, 9, 30012, 11, 17], {0: [["club", 1, "lebu"]]}, tail)
		if not (_act(s, "use", 0, target) and _end_discards(s, 0)):
			return
		if use_spade and not _end_discards(s, 1):
			return
		_ok(_d(s).kind == "pc_native_jie_hongyan" and _d(s).actor == 2 and _d(s).target == target and _d(s).options.size() == 4
			and _d(s).shown.suit == "heart", "Hongyan modifies effective hearts in other seats and one's own red-suited spade")
		if _act(s, "judge_suit", -1, target, "jie_hongyan"):
			var final: Dictionary = _events(s, "judge").back()
			_ok(final.shown.suit == "spade" and final.shown.rank == 4 and final.effective and final.actor == target
				and s._public_card(24 if use_spade else 22).suit == ("spade" if use_spade else "heart") and _native_event(s, "jie_hongyan", 1199),
				"chosen spade changes the actual Lebu result but never mutates the card's printed suit")
	var s := _fixture([3, 9, 30012, 11, 17], {0: [["club", 1, "lebu"]]}, [FILL, FILL, ["spade", 4, "shan"]])
	if _act(s, "use", 0, 1) and _end_discards(s, 0):
		_ok(_d(s).kind != "pc_native_jie_hongyan" and _events(s, "judge").back().shown.suit == "spade",
			"a genuine spade of a different character does not open Hongyan")


func _frozen_doc(path: String, expected: String, label: String) -> void:
	var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not _ok(rows is Array and rows.size() == 3, "three stable fixtures provided for " + label):
		return
	for record: Dictionary in rows:
		_ok(K.native_hero_revision(record.mode, record.ruleset) == expected and Replay.validate_replay(record, false).ok,
			"independently captured %s replay remains identical: seed %d" % [label, int(record.seed)])
	print("PC_HERO_BATCH02_FROZEN_", label, " games=", rows.size())


func _batch02_stock(first := 0, last := -1) -> void:
	var modes: Dictionary = {}
	var ran_new := 0
	var versions := Roster.roster()
	if last < 0:
		last = versions.size()
	if not _ok(first >= 0 and first < last and last <= versions.size(), "valid stock range [%d, %d)" % [first, last]):
		return
	var expected_new := 0
	for i in range(first, last):
		expected_new += int(Batch02.ROWS.has(int(String(versions[i]).trim_prefix("pc_hero_"))))
	for i in range(first, last):
		var mode := Army.FIVE if i % 2 == 0 else Army.EIGHT
		var hero := String(versions[i])
		print("BATCH02_STOCK_START index=%d hero=%s mode=%s seed=%d" % [i, hero, mode, 217 + i * 757])
		var s := K.new()
		if not _ok(s.start_military_hero_batch(217 + i * 757, hero, mode), "batch two stock start " + hero):
			return
		for _n in K.REPLAY_LIMIT:
			if s.finished():
				break
			var actor := s.waiting_seat()
			if not _ok(actor >= 0, "reachable next decision"):
				return
			var v := s.view_for(actor)
			var op := AI.pick(v)
			if not _ok(not op.is_empty() and s.submit(actor, v.decision.request_id, v.decision.revision, op.id).ok
					and s.audit_zones().is_empty(), "%s / %s / seed index %d keeps legal card ownership" % [hero, mode, i]):
				return
		var record := s.replay_record()
		var result := Replay.validate_replay(record, false)
		if not _ok(s.finished() and result.ok, "full match and replay %s %s seed %d turn %d commands %d: %s" % [
			hero, mode, record.seed, s.view_for(0).turn, record.commands.size(), result.get("reason", "")]):
			print("BATCH02_STOCK_LAST ", JSON.stringify(record.commands.slice(-8)))
			print("BATCH02_STOCK_DECISION ", JSON.stringify(_d(s)))
			return
		modes[mode] = int(modes.get(mode, 0)) + 1
		ran_new += int(Batch02.ROWS.has(int(hero.trim_prefix("pc_hero_"))))
		print("BATCH02_STOCK_MATCH index=%d hero=%s mode=%s seed=%d commands=%d replay=PASS" %
			[i, hero, mode, record.seed, record.commands.size()])
	_ok(ran_new == expected_new, "every new role in this range participated as local selectable hero")
	_ok(last - first != versions.size() or ran_new == Batch02.ROWS.size(), "full range covers every stage-two profile")
	print("PC_HERO_BATCH02_STOCK %s range=[%d,%d) games=%d batch02=%d modes=%s checks=%d" %
		["PASS" if _failures == 0 else "FAIL", first, last, last - first, ran_new, JSON.stringify(modes), _checks])
