extends "res://tests/test_original_pc_native_hero_batch02.gd"
## Exercise the authoritative match decisions through recorded player inputs,
## not a fake score or a direct post-skill state injection.
const WindGame := preload("res://rules/pc_native_yufeng_flight.gd")
const WindSkill := preload("res://rules/pc_native_yufeng_rules.gd")
const BookGame := preload("res://rules/pc_native_zhengjing_slice.gd")
const BookSkill := preload("res://rules/pc_native_zhengjing_rules.gd")
const WaterGame := preload("res://rules/pc_native_qiaosi_water.gd")
const MaJun := preload("res://rules/pc_native_majun_rules.gd")
const Catalog := preload("res://content/identity_catalog.gd")
const Taiping := preload("res://rules/pc_native_mougong_daobing_rules.gd")
const WIN_FLIGHT := "yufeng/39.129.177.225.327.363.450.489.525.597.666.774"


func _run() -> void:
	_yufeng()
	_zhengjing()
	_qiaosi()
	_jingxie()
	_upgraded_armor()
	print("PC_HERO_BATCH02_MINIGAMES %s checks=%d" % ["PASS" if _failures == 0 else "FAIL", _checks])
	quit(int(_failures > 0))


func _submit_board(s: K, board: String, invalid: String, trace: String) -> bool:
	var d := _d(s)
	if not _ok(d.get("kind") == board and int(d.actor) == 0, "opened the expected local board " + board):
		return false
	var req := int(d.request_id)
	var v := int(d.revision)
	var before := s.fingerprint()
	_ok(s.view_for(1).decision.is_empty(), "other seats cannot see private minigame input")
	_ok(s.submit(1, req, v, trace).get("reason") == "wrong_actor", "other seats cannot return a trace")
	_ok(s.submit(0, req, v - 1, trace).get("reason") == "stale_request", "stale board input is rejected")
	_ok(s.submit(0, req, v, invalid).get("reason") == "not_offered" and s.fingerprint() == before,
		"malformed trace grants nothing or mutates the pending board")
	if not _ok(s.submit(0, req, v, trace).ok, "the board accepts legal player input"):
		return false
	_ok(s.submit(0, req, v, trace).get("reason") == "stale_request", "an accepted trace cannot be submitted twice")
	return _ok(s.audit_zones().is_empty(), "every physical card still has exactly one home")


func _assert_replay(s: K, label: String) -> void:
	var record := s.replay_record()
	var check := Replay.validate_replay(record)
	_ok(check.ok and check.get("hash") == s.fingerprint(), label + " replay reproduces the fingerprint")
	_ok(s.audit_zones().is_empty(), label + " conserves physical card IDs")


func _last_result(s: K, label: String) -> Dictionary:
	var events := _events(s, "minigame_result")
	if not _ok(not events.is_empty() and events.back().skill == label, "board records result for " + label):
		return {}
	return events.back()


func _skips(s: K, actor: int, skill: String) -> Array:
	var phases: Array = []
	for event: Dictionary in _events(s, "phase_skipped"):
		if int(event.actor) == actor and event.get("skill") == skill:
			phases.append(event.phase)
	return phases


func _yufeng() -> void:
	var trial := WindGame.resolve(WIN_FLIGHT)
	if not _ok(trial.get("success", false) and trial.get("score") == 3 and trial.get("ticks") == WindGame.LAST_TICK,
			"a real three-star trace crosses the native trial terrain"):
		print("WIND_TRIAL_RESULT ", trial)
		return
	for judgment: String in ["heart", "club"]:
		var s := _fixture([548, 9, 10, 14, 3], {}, [FILL, FILL, FILL, FILL, [judgment, 9, "sha"]])
		if not (_act(s, "pass") and _act(s, WindSkill.PLAY, -1, -1, WindSkill.YU)
				and _submit_board(s, WindSkill.BOARD, "yufeng/1.1", WIN_FLIGHT)):
			return
		var result := _last_result(s, WindSkill.YU)
		_ok(result.get("success", false) and result.get("score") == 3, "kernel derives all three stars from input")
		if not (_act(s, "choose_peer", -1, 1, WindSkill.YU) and _act(s, "wind_finish")):
			return
		_ok(s._players[1].get("b46_yufeng_pending") == 1 and s._players[0].hand == [0, 1, 2, 3, 20, 21, 22, 23],
			"one star marks a legal peer and the other two draw two actual deck cards")
		if not _end_discards(s, 0):
			return
		var expected := ["draw"] if judgment == "heart" else ["play", "discard"]
		_ok(_skips(s, 1, WindSkill.YU) == expected and not s._players[1].has("b46_yufeng_pending"),
			"the mark resolves on the next prepare, with original phase skips for " + judgment)
		_assert_replay(s, "YuFeng " + judgment)

	var empty := _fixture([548, 9, 10, 14, 3])
	if _act(empty, "pass") and _act(empty, WindSkill.PLAY) and _submit_board(empty, WindSkill.BOARD, "yufeng/799", "yufeng/"):
		var result := _last_result(empty, WindSkill.YU)
		_ok(result.get("score") == 0 and not result.get("success", true) and empty._players[0].hand.size() == 6,
			"collision with zero stars doesn't invent a card or target")
		_assert_replay(empty, "YuFeng edge")

	var book := _fixture([548, 9, 10, 14, 3])
	var physical_count := book._cards.size()
	if _act(book, "book_pay", 0) and _act(book, "choose_peer", -1, 2, WindSkill.TIAN):
		var worn: Dictionary = book.view_for(0).players[2].armor
		_ok(book._discard.has(0) and worn.get("type") == Taiping.ARMOR and int(worn.get("id", -1)) == physical_count and book._cards.size() == physical_count + 1,
			"Tianshu pays a held card and equips precisely one physical Taiping")
		_assert_replay(book, "Tianshu equip")


func _zhengjing() -> void:
	var s := _fixture([521, 9, 10, 14, 3])
	if not _act(s, BookSkill.PLAY):
		return
	var spec: Dictionary = _d(s).minigame
	var seed_value := int(spec.seed)
	var ids: Array = spec.books.map(func(card: Dictionary) -> int: return int(card.id))
	_ok(ids == [22, 23, 24, 25, 26] and s.audit_zones().is_empty(), "book sprites bind the actual five cards from the deck top")
	var strokes := BookGame.ai_command(seed_value, ids.size())
	var cuts := BookGame.resolve(seed_value, ids.size(), strokes)
	if not _ok(not cuts.is_empty() and not cuts.groups.is_empty(), "real geometric cuts earn a complete group"):
		return
	if not _submit_board(s, BookSkill.BOARD, "zhengjing/!", strokes):
		return
	var won: Array = cuts.groups.map(func(group: int) -> int: return ids[group])
	_ok(_last_result(s, BookSkill.JING).get("score") == won.size(), "all earned cards correspond to actually completed groups")
	var sealed := int(won[0])
	if not (_act(s, "book_toggle", sealed) and _act(s, "book_targets")
			and _act(s, "book_back") and _act(s, "book_targets") and _act(s, "choose_peer", -1, 1, BookSkill.JING)):
		return
	_ok(s.view_for(0).players[1].general_piles.zhengjing.faces[0].id == sealed
		and won.slice(1).all(func(id: int) -> bool: return s._players[0].hand.has(id)), "honor the selected sealed card, gain the remainder")
	if not _end_discards(s, 0):
		return
	_ok(_skips(s, 1, BookSkill.JING) == ["judge", "draw"] and s._players[1].hand == [4, 5, 6, 7, sealed],
		"the receiving player gains that very card and skips both phases")
	_assert_replay(s, "Zhengjing award")

	var miss := _fixture([521, 9, 10, 14, 3])
	if not _act(miss, BookSkill.PLAY):
		return
	var game := BookGame.new(int(_d(miss).minigame.seed), ids.size())
	var bomb: Array[PackedInt32Array] = []
	for t in range(1, BookGame.END):
		game.advance(t)
		for item: Dictionary in game.live:
			var at := Vector2i(item.at)
			if int(item.group) == -1 and at.x > 40 and at.x < BookGame.WIDTH - 40 and at.y > 100 and at.y < BookGame.HEIGHT - 110:
				bomb.append(PackedInt32Array([t, at.x - 15, at.y, at.x + 15, at.y]))
				break
		if not bomb.is_empty():
			break
	if not _ok(not bomb.is_empty(), "a real firecracker crosses the visible cutting area"):
		return
	var off_canvas: Array[PackedInt32Array] = [PackedInt32Array([1, BookGame.WIDTH, 0, 0, 2])]
	if _submit_board(miss, BookSkill.BOARD, BookGame.command(off_canvas), BookGame.command(bomb)):
		var result := _last_result(miss, BookSkill.JING)
		_ok(result.get("finish") == "bomb" and result.get("score") == 0 and miss._deck.slice(0, 5) == ids,
			"hitting a firecracker terminates the board; five unwon cards return to the deck in order")
		_assert_replay(miss, "Zhengjing firecracker")

	var empty := _fixture([521, 9, 10, 14, 3])
	var no_strokes: Array[PackedInt32Array] = []
	if _act(empty, BookSkill.PLAY) and _submit_board(empty, BookSkill.BOARD, "zhengjing/!AAAAAAAAAAAAA==", BookGame.command(no_strokes)):
		_ok(_last_result(empty, BookSkill.JING).get("score") == 0 and empty._deck.slice(0, 5) == ids,
			"no strokes is a legal zero-score run with no allocation or engine errors")
		_assert_replay(empty, "Zhengjing no input")


func _qiaosi() -> void:
	var trace := WaterGame.ai_command()
	var clocked := WaterGame.resolve(trace)
	if not _ok(not clocked.is_empty() and clocked.active.size() == 6 and int(clocked.tick) <= WaterGame.END,
			"the six PC valves actually reach water thresholds within the timer"):
		return
	for give: bool in [false, true]:
		var s := _fixture([425, 9, 10, 14, 3])
		if not (_act(s, MaJun.PLAY, -1, -1, MaJun.QIAO)
				and _submit_board(s, MaJun.BOARD, "qiaosi/0-0.1-0", trace)):
			return
		var result := _last_result(s, MaJun.QIAO)
		var reward := int(result.get("score", 0))
		_ok(result.get("activated", []) == clocked.active and reward == 8 and s._players[0].hand.size() == 6 + reward,
			"activation creates eight real rewards via the local category policy and normal ownership")
		var payment: Array = s._players[0].hand.slice(0, reward)
		if not _act(s, "qiao_give" if give else "qiao_discard"):
			return
		for id: int in payment:
			if not _act(s, "qiao_pick", id, -1, MaJun.QIAO):
				return
		if not _act(s, "qiao_commit"):
			return
		if give and not _act(s, "choose_peer", -1, 1, MaJun.QIAO):
			return
		var destination: Array = s._players[1].hand if give else s._discard
		_ok(payment.all(func(id: int) -> bool: return destination.has(id)) and s._players[0].hand.size() == 6
			and not _has(s, MaJun.PLAY, -1, -1, MaJun.QIAO), "fixed payment moves to the chosen zone, and each play phase allows one run")
		_assert_replay(s, "Qiaosi give" if give else "Qiaosi discard")

	var dry := _fixture([425, 9, 10, 14, 3])
	if _act(dry, MaJun.PLAY, -1, -1, MaJun.QIAO) and _submit_board(dry, MaJun.BOARD, "qiaosi/0-6", "qiaosi/"):
		_ok(_last_result(dry, MaJun.QIAO).get("score") == 0 and dry._players[0].hand.size() == 6
			and _d(dry).kind == "play", "no input means no doll, reward, or payment")
		_assert_replay(dry, "Qiaosi no input")


func _jingxie() -> void:
	var s := _fixture([425, 9, 10, 14, 3], {0: [
		["club", 1, "zhuge"], ["club", 2, "renwang"], ["club", 3, "baiyin"], ["club", 4, "tengjia"]]},
		[["club", 5, "bagua"], FILL])
	var physical_count := s._cards.size()
	if not _act(s, "use", 20, 0):
		return
	for id: int in [0, 1, 2, 3, 20]:
		if not (_act(s, MaJun.PLAY, -1, -1, MaJun.JING) and _act(s, "jing_pay", id)):
			return
	_ok(s._cards.size() == physical_count and [s._cards[0].type, s._cards[1].type, s._cards[2].type, s._cards[3].type,
		s.view_for(0).players[0].armor.type] == [Catalog.Midautumn.CROSSBOW, Catalog.JX_RENWANG, Catalog.JX_LION, Catalog.JX_RATTAN,"ec_xiantian_bagua"]
		and int(s._players[0].armor) == 20, "all five hand and equipped upgrades retain the same physical IDs")
	_assert_replay(s, "Jingxie upgrades")

	var rescue := _fixture([425, 9, 10, 14, 3],
		{0: [["spade", 2, "renwang"]], 1: [["heart", 3, "sha"]]}, [], [1, 4, 4, 4, 4])
	if not (_act(rescue, "use", 0, 0) and _end_discards(rescue, 0) and _act(rescue, "use", 4, 0)):
		return
	if _d(rescue).get("kind") == "dodge" and not _act(rescue, "pass"):
		return
	if _ok(_d(rescue).get("stage") == "jingxie_recast", "dying opens Jingxie recast outside the owner's turn") and _act(rescue, "jing_pay", 0):
		_ok(rescue._players[0].alive and rescue._players[0].hp == 1 and rescue._discard.has(0)
			and int(rescue._players[0].armor) == -1, "recasting equipped armor ends dying and returns exactly to 1 HP")
		_assert_replay(rescue, "Jingxie rescue")


func _upgraded_armor() -> void:
	for suit: String in ["heart", "club", "diamond"]:
		var shielded := _fixture([425, 9, 10, 14, 3],
			{0: [["spade", 2, "renwang"]], 1: [[suit, 3, "sha"]]}, [], [3, 4, 4, 4, 4])
		if not (_prepare_upgraded_armor(shielded) and _act(shielded, "use", 4, 0) and _pass_dodge(shielded)):
			return
		var hp := 2 if suit == "diamond" else 3
		_ok(shielded._players[0].hp == hp, "Diamond Sha remains effective; upgraded Renwang negates black and Heart Sha: " + suit)
		_assert_replay(shielded, "Jingxie shield " + suit)

	var lion := _fixture([425, 9, 10, 14, 3],
		{0: [["club", 2, "baiyin"]], 1: [["spade", 3, "jiu"], ["club", 4, "sha"], ["spade", 5, "guohe"]]}, [], [3, 4, 4, 4, 4])
	if _prepare_upgraded_armor(lion) and _act(lion, "use", 4, 1) and _act(lion, "use", 5, 0) and _pass_dodge(lion):
		_ok(lion._players[0].hp == 2 and _events(lion, "damage").back().amount == 1, "the upgraded Silver Lion caps wine damage at 1")
		var before: int = lion._players[0].hand.size()
		if _act(lion, "use", 6, 0) and _act(lion, "remove_armor", -1, 0):
			_ok(lion._players[0].hp == 3 and lion._players[0].hand.size() == before + 2 and lion._discard.has(0),
				"losing the upgraded armor heals exactly 1 and draws 2, with the same physical armor discarded")
			_assert_replay(lion, "Jingxie silver lion")

	var rattan := _fixture([425, 9, 10, 14, 3],
		{0: [["club", 2, "tengjia"]], 1: [["club", 3, "tiesuo"], ["heart", 4, "sha", "fire"]]}, [], [4, 4, 4, 4, 4])
	if _prepare_upgraded_armor(rattan) and _act(rattan, "use", 4, 0):
		_ok(not rattan.view_for(0).players[0].linked, "upgraded rattan prevents a new chain")
		if _act(rattan, "use", 5, 0) and _pass_dodge(rattan):
			_ok(rattan._players[0].hp == 2 and _events(rattan, "damage").back().amount == 2,
				"upgraded rattan still increases fire damage by 1")
			_assert_replay(rattan, "Jingxie rattan")


func _prepare_upgraded_armor(s: K) -> bool:
	return _act(s, "use", 0, 0) and _act(s, MaJun.PLAY, -1, -1, MaJun.JING) and _act(s, "jing_pay", 0) and _end_discards(s, 0)


func _pass_dodge(s: K) -> bool:
	return _d(s).get("kind") != "dodge" or _act(s, "pass")
