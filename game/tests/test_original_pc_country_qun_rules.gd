
extends "res://tests/test_original_pc_country_shu_rules.gd"
## Batch acceptance through legal requests only; fixed command cases are
## supplemented by the untouched 108-card stock deck and replay validation.
const V7 := C.QUN
const HUA := "gz_32045"
const YUAN := "gz_32048"
const YAN := "gz_32049"
const JIA := "gz_32050"
const PANGDE := "gz_32051"
const JIAO := "gz_32052"
const CAI := "gz_32053"
const MA_TENG := "gz_32054"
const KONG := "gz_32055"
const JI := "gz_32056"
const TIAN := "gz_32057"
const PAN := "gz_32058"
const ZOU := "gz_32059"
const LV := "gz_32046"
const DIAO := "gz_32047"
const GUOHE := ["spade", 3, "guohe"]
const CLUB_SHA := ["club", 8, "sha"]
const TIE := [["gz_32014", "gz_32009"], ["gz_32019", "gz_32021"], ["gz_32038", "gz_32042"],
	["gz_32016", "gz_32029"], ["gz_32000", "gz_32006"]]


func _run() -> void:
	var roster := C.Practice.available(V7)
	_ok(roster == range(32000, 32060).map(func(id: int) -> String: return "gz_%d" % id)
		and C.Practice.Qun.SPELLS.size() == 20 and C.Practice.available(C.WU).size() == 48
		and C.Practice.bond(YUAN, YAN, V7) and not C.Practice.bond(YUAN, YAN, C.WU), "four complete 15-general rosters; old v6 offer untouched")
	_chuli()
	_wansha(true)
	_wansha(false)
	_luanji()
	_weimu()
	_jianchu(true)
	_jianchu(false)
	_leiji()
	for suit: String in ["heart", "diamond", "club", "spade"]:
		_beige(suit)
	_duanchang()
	_xiongyi()
	_lirang()
	_sijian()
	_shuangren(true)
	_shuangren(false)
	_qingcheng()
	_suishi()
	_luanwu()
	var seeds := 16
	for pair: Array in [[HUA, YUAN], [JIA, PANGDE], [JIAO, CAI], [MA_TENG, KONG], [JI, TIAN], [PAN, ZOU]]:
		_stock(pair, seeds)
		seeds += 1
	_ok(_completed == 6, "six native group-15 deck replays")
	print("PC_QUN_RULES %s checks=%d errors=%d games=%d" % ["PASS" if _errors == 0 else "FAIL", _checks, _errors, _completed])
	quit(0 if _errors == 0 else 1)


func _qun(pair: Array, first := 0, hands := {}, health := [4,4,4,4,4,4], top := [], overrides := {}) -> Kernel:
	var distinct: Array = [pair] + TIE.duplicate(true)
	for seat: int in overrides:
		distinct[seat] = overrides[seat]
	var rules: Array = []
	for offset: int in 6:
		rules.append_array(hands.get((first + offset) % 6, [HEART, HEART, HEART, HEART]))
	rules.append_array(top)
	for i in 100:
		rules.append(HEART)
	var k := Kernel.new()
	if not _ok(k.start_country_practice(91, pair[0], pair[1],
			{"gz_roster": distinct, "hp": health, "deck": rules, "first": first}, V7), "v7 stock-like deterministic fixture"):
		return null
	return k


func _until(k: Kernel, actor: int, kind: String) -> bool:
	for step in 180:
		var d := _decision(k)
		if d.is_empty():
			break
		if int(d.actor) == actor and d.kind == kind:
			return true
		var option := _op(k, "pass")
		if option.is_empty():
			option = _op(k, "end")
		if option.is_empty() and d.has("selected_ids"):
			for op: Dictionary in d.options:
				if op.action.ends_with("commit") or (op.action == "select" and not int(op.card) in d.selected_ids):
					option = op
					break
		if option.is_empty():
			option = d.options[0]
		if not _send(k, option):
			return false
	return _ok(false, "wanted %s at %s, got %s at %s (turn %s)" % [kind, actor, _decision(k).get("kind"), k.waiting_seat(), k._turn])


func _reveal(k: Kernel, which := "gz_both") -> bool:
	return _ok(_decision(k).get("kind") == "gz_reveal", "initial reveal available") and _do(k, which)


func _expects(k: Kernel, name: String, seat: int) -> bool:
	return _ok(_decision(k).get("kind") == name and k.waiting_seat() == seat, "expected %s at %d, actual %s/%d" %
		[name, seat, _decision(k).get("kind", ""), k.waiting_seat()])


func _chuli() -> void:
	var k := _qun([HUA, PAN], 0, {0: [GREEN, HEART, HEART, HEART], 1: [LOW, LOW, LOW, LOW]})
	if k == null or not _until(k, 0, "play") or not _do(k, "qun_chuli") or not _do(k, "qun_target", 1) or not _do(k, "qun_target", 2):
		return
	var before := k.audit_zones()
	if not _ok(_decision(k).selected_targets == [1,2] and k.view_for(1).decision.is_empty() and before.is_empty(),
			"draft neither spends material nor exposes targets") or not _do(k, "qun_commit") or not _do(k, "discard", 0, 0):
		return
	if not _do(k, "hidden", 1) or not _do(k, "hidden", 2):
		return
	_ok(k._players[0].hand.size() == 6 and k._players[1].hand.size() == 4 and k._players[2].hand.size() == 3
		and _op(k, "qun_chuli").is_empty(), "the selected spades replace themselves, non-spade does not, once per play phase")


func _wansha(use_it: bool) -> void:
	var k := _qun([JIA, YAN], 0, {0: [CLUB_SHA, HEART, HEART, HEART], 2: [FAN, HEART, HEART, HEART]},
		[4,1,4,4,4,4], [], {2: [HUA, DIAO]})
	if k == null or not _until(k, 0, "play") or not _do(k, "use", 1, 0, "sha") or not _do(k, "pass"):
		return
	if not _expects(k, "qun_wansha", 0) or not _do(k, "invoke" if use_it else "pass"):
		return
	if use_it:
		_ok(not k._players[1].alive and 8 in k._players[2].hand and k._players[0].gz_revealed == 1,
			"Wansha blocks another seat's Jijiu; Jia Xu only is revealed")
	else:
		if not _expects(k, "rescue", 2) or not _send(k, _by_skill(k, "respond", "jijiu", 8)):
			return
		_ok(k._players[1].alive and k._players[1].hp == 1 and 8 in k._discard
			and not _event(k, "skill", {"actor": 2, "native_spell_id": 64}).is_empty(), "off-turn Jijiu spends exactly one red and records its voice ID")


func _luanji() -> void:
	# Seat 1 is a publicly known ally before the launch; seat 2 remains unknown.
	var k := _qun([YUAN, HUA], 1, {0: [HEART, CLUB_SHAN, HEART, CLUB_SHAN]}, [4,4,4,4,4,4], [], {1: [LV, DIAO]})
	if k == null or not _reveal(k) or not _until(k, 0, "play") or not _do(k, "qun_luanji"):
		return
	if not _do(k, "select", -1, 20) or not _do(k, "select", -1, 21) or not _do(k, "qun_commit"):
		return
	var arrow := _event(k, "use", {"actor": 0, "card": "wanjian", "skill_form": "luanji"})
	if not _ok(arrow.get("materials", []).size() == 2 and arrow.targets.size() == 5, "virtual arrow retains two authentic printed materials"):
		return
	if not _expects(k, "dodge", 1) or not _do(k, "respond"):
		return
	var n: int = k._players[1].hand.size()
	if not _expects(k, "qun_luanji_draw", 1) or not _do(k, "invoke") or not _until(k, 0, "play"):
		return
	_ok(k._players[1].hand.size() == n + 1 and k._qun.turn.luanji_suits == ["heart", "club"] and _op(k, "qun_luanji").is_empty(),
		"two different suits used once, same-camp Dodge can draw; no reuse of those suits on this turn")


func _weimu() -> void:
	var k := _qun([JIA, ZOU], 1, {1:[GUOHE, CHAIN, CHAIN, CHAIN]})
	if k == null or not _until(k, 1, "play") or not _do(k, "use", 0, 0, "guohe"):
		return
	if not _expects(k, "qun_weimu", 0) or not _ok(k.view_for(1).players[0].gz_main.is_empty(), "Weimu inquiry keeps hidden information") or not _do(k, "invoke"):
		return
	_ok(k._players[0].hand.size() == 4 and 0 in k._discard and _event(k, "qun_cancel_target", {"actor": 0}).card == "guohe",
		"black trick target canceled before card effect, real material disposed normally")


func _jianchu(equip: bool) -> void:
	var k := _qun([PANGDE, MA_TENG], 1 if equip else 0,
		{0: [CLUB_SHA, HEART, HEART, HEART], 1:[GREEN, HEART, HEART, HEART] if equip else [HEART, HEART, HEART, HEART]})
	if k == null:
		return
	if equip and (not _until(k, 1, "play") or not _do(k, "use", 1, 0, "qinggang")):
		return
	var used := 20 if equip else 0
	if not _until(k, 0, "play") or not _do(k, "use", 1, used, "sha") or not _expects(k, "qun_jianchu", 0) or not _do(k, "invoke"):
		return
	if not _do(k, "remove_weapon" if equip else "hidden", 1):
		return
	if equip:
		_ok(k._players[1].hp == 3 and k._players[1].weapon == -1 and used in k._discard
			and _event(k, "respond", {"actor": 1, "card": "shan"}).is_empty(), "equipment branch forbids even a valid Dodge")
	else:
		_ok(used in k._players[1].hand and not k._ordering.has(used) and _decision(k).kind == "dodge", "non-equipment branch gives Sha before normal Dodge")


func _leiji() -> void:
	var k := _qun([PAN, HUA], 0, {0:[CLUB_SHA, HEART, HEART, HEART], 1:[HEART, LOW, HEART, HEART]},
		[4,4,4,4,4,4], [HEART, HEART, CLUB_SHAN], {1:[JIAO, KONG]})
	if k == null or not _until(k, 0, "play") or not _do(k, "use", 1, 0, "sha") or not _do(k, "respond", -1, 4) \
			or not _do(k, "qun_target", 0):
		return
	if not _expects(k, "qun_guidao", 1) or not _ok(_op(k, "replace", 0, 4).is_empty() and int(_decision(k).shown.id) == 26,
			"Guidao offers black only and the known judgment face") or not _do(k, "replace", 0, 5):
		return
	_ok(26 in k._players[1].hand and 5 in k._discard and k._players[0].hp == int(k._players[0].max_hp) - 2
		and not _event(k, "damage", {"actor": 1, "target": 0, "nature": "thunder", "amount": 2}).is_empty(), "Guidao acquires old card and Leiji uses final spade for thunder")


func _beige(suit: String) -> void:
	var k := _qun([PAN, HUA], 0, {0:[CLUB_SHA, HEART, HEART, HEART]}, [4,3,4,4,4,4],
		[HEART, HEART, [suit, 9, "shan"]], {2:[CAI, TIAN]})
	if k == null or not _until(k, 0, "play") or not _do(k, "use", 1, 0, "sha") or not _do(k, "pass") \
			or not _expects(k, "qun_beige", 2) or not _do(k, "discard", 1, 8):
		return
	match suit:
		"heart": _ok(k._players[1].hp == 3, "Beige heart heals one")
		"diamond": _ok(k._players[1].hand.size() == 6, "Beige diamond draws two")
		"spade": _ok(k._players[0].wei_turned, "Beige spade turns source over")
		"club":
			if not _expects(k, "qun_beige_discard", 0) or not _do(k, "select", -1, 1) or not _do(k, "select", -1, 2) or not _do(k, "qun_commit"):
				return
			_ok(1 in k._discard and 2 in k._discard and k._players[0].hand.size() == 3, "Beige clubs discard two, atomically")
	if _expects(k, "qun_kuangfu", 0) and _do(k, "qun_take", 1) and _do(k, "hidden", 1):
		_ok(not _event(k, "skill_taken", {"actor": 0, "target": 1, "skill": "kuangfu", "zone": "hand"}).is_empty(),
			"new Kuangfu can take a hand card without leaking its identity")


func _duanchang() -> void:
	var k := _qun([PAN, HUA], 0, {0:[CLUB_SHA, HEART, HEART, HEART]}, [4,1,4,4,4,4], [], {1:[CAI, DIAO]})
	if k == null or not _until(k, 0, "play") or not _do(k, "use", 1, 0, "sha") or not _do(k, "pass") \
			or not _expects(k, "qun_duanchang", 1) or not _do(k, "qun_main"):
		return
	_ok(k._players[0].qun_severed == 1 and not k._has_skill(0, "kuangfu") and k._has_skill(0, "jijiu")
		and k.view_for(2).players[0].gz_main.is_empty() and not k._players[1].alive, "DuanChang targets one slot, even when killer's slot is still hidden")


func _xiongyi() -> void:
	var k := _qun([MA_TENG, PANGDE], 1, {}, [2,4,4,4,4,4], [], {1:[YUAN, YAN]})
	if k == null or not _reveal(k) or not _until(k, 0, "play") or not _do(k, "pcgz_prelight", -1, -1, "mashu"):
		return
	var n: int = k._players[1].hand.size()
	if not _do(k, "qun_xiongyi"):
		return
	_ok(k._players[0].hp == 3 and k._players[1].hand.size() == n + 3 and k._players[0].hand.size() == 9
		and _op(k, "qun_xiongyi").is_empty() and k._distance(0, 2) == 1, "Xiongyi heals a smallest camp, draws real allied cards once, and Mashu still applies")


func _lirang() -> void:
	var guard := _qun([KONG, HUA], 1, {1:[CLUB_SHA, HEART, HEART, HEART]})
	if guard == null or not _until(guard, 1, "play") or not _do(guard, "use", 0, 0, "sha") or not _do(guard, "pass") \
			or not _expects(guard, "qun_mingshi", 0) or not _do(guard, "invoke"):
		return
	_ok(guard._players[0].hp == int(guard._players[0].max_hp) and not _event(guard, "damage_prevented", {"target":0, "reason":"mingshi"}).is_empty(), "Mingshi can cancel a one-point damage before HP")
	var k := _qun([KONG, HUA], 0, {}, [3,4,4,4,4,4])
	if k == null or not _until(k, 0, "play") or not _do(k, "end") or not _expects(k, "qun_limit_pay", 0):
		return
	for id: int in [0, 1, 2]:
		if not _do(k, "select", -1, id):
			return
	if not _do(k, "qun_commit") or not _expects(k, "qun_lirang_pay", 0) or not _do(k, "select", -1, 0) or not _do(k, "qun_commit") or not _do(k, "qun_target", 1):
		return
	if not _do(k, "select", -1, 1) or not _do(k, "qun_commit") or not _do(k, "qun_target", 2) or not _do(k, "pass"):
		return
	_ok(0 in k._players[1].hand and 1 in k._players[2].hand and 2 in k._discard,
		"Lirang may split that discard batch while leaving the unchosen material in discard")


func _sijian() -> void:
	var k := _qun([TIAN, MA_TENG], 1, {1:[GUOHE, GUOHE, GUOHE, GUOHE]})
	if k == null or not _until(k, 1, "play"):
		return
	for id: int in range(4):
		if not _do(k, "use", 0, id, "guohe") or not _do(k, "hidden", 0):
			return
	if not _expects(k, "qun_sijian", 0) or not _do(k, "qun_target", 2) or not _do(k, "hidden", 2):
		return
	_ok(k._players[0].hand.is_empty() and k._players[2].hand.size() == 3, "Sijian reacts to the last real hand card, not equipped-card depletion")


func _shuangren(win: bool) -> void:
	var k := _qun([JI, PAN], 0, {0:[HI if win else LOW, GREEN, CLUB_SHA, HEART], 1:[LOW if win else HI, HEART, HEART, HEART]})
	if k == null or not _until(k, 0, "qun_shuangren_peer") or not _do(k, "qun_target", 1) or not _do(k, "wei_pindian_lock", -1, 0):
		return
	if not _ok(k._players[0].hand.has(0) and not k.view_for(1).pindian.has("card") and k.view_for(2).decision.is_empty()
		and not JSON.stringify(k.view_for(1).decision.options).contains('"card":0'), "first commitment does not expose or move a card"):
		return
	if not _do(k, "wei_pindian_lock", -1, 4):
		return
	var result := _event(k, "qun_pindian", {"actor":0, "target":1})
	if not _ok(result.get("winner", -1) == (0 if win else 1) and 0 in k._discard and 4 in k._discard, "both commits then disclose real ranks"):
		return
	if win:
		if not _do(k, "qun_target", 1):
			return
		_ok(k._sha_used == 0 and not _event(k, "use", {"actor":0, "card":"sha", "skill_form":"shuangren"}).is_empty(), "freestanding ordinary Sha has no quota cost")
	else:
		_ok(_op(k, "use", 1, 2, "sha").is_empty() and not _op(k, "use", 0, 1, "qinggang").is_empty(),
			"losing stops cards on other players, but still allows self-equipping")


func _qingcheng() -> void:
	var k := _qun([ZOU, HUA], 1, {0:[GREEN, HEART, HEART, HEART]})
	if k == null or not _reveal(k) or not _until(k, 2, "gz_reveal") or not _reveal(k) or not _until(k, 0, "play"):
		return
	if not _do(k, "qun_huoshui") or not _ok(k._reveal_locked(1) and k._reveal_locked(2) and not k._reveal_locked(0),
			"Huoshui starts with Zou revealed, never forbids self") or not _do(k, "qun_qingcheng") \
			or not _do(k, "discard", -1, 20) or not _do(k, "qun_target", 1) or not _do(k, "qun_main") \
			or not _do(k, "qun_target", 2) or not _do(k, "qun_vice"):
		return
	_ok(k.view_for(3).players[1].gz_main.is_empty() and k.view_for(3).players[2].gz_vice.is_empty()
		and not String(k._players[1].role).is_empty() and not k._has_skill(1, "wushuang"), "equipment cost permits a second distinct hide; visibility and roles are separate")


func _suishi() -> void:
	var k := _qun([PAN, PANGDE], 0, {0:[CLUB_SHA, HEART, HEART, HEART]}, [4,1,4,4,4,4], [], {2:[TIAN, KONG]})
	if k == null or not _reveal(k) or not _until(k, 0, "play") or not _do(k, "use", 1, 0, "sha"):
		return
	if not _do(k, "pass") or not _do(k, "pass") or not _expects(k, "qun_suishi_draw", 2) or not _do(k, "invoke"):
		return
	_ok(k._players[2].hand.size() == 5 and k._players[2].gz_revealed == 1, "Suishi on allied source causing dying activates only owner's slot")
	var m := _qun([PAN, PANGDE], 1, {0:[CLUB_SHA, HEART, HEART, HEART]}, [4,1,4,4,4,4], [], {1:[MA_TENG, DIAO], 2:[TIAN, KONG]})
	if m == null or not _reveal(m) or not _until(m, 0, "play") or not _do(m, "use", 1, 20, "sha") \
			or not _do(m, "pass") or not _do(m, "pass") or not _expects(m, "qun_suishi_death", 2):
		return
	if _do(m, "qun_discard_all", 2):
		_ok(m._players[2].hand.is_empty() and m._players[2].hp == m._players[2].max_hp, "new Suishi death branch discards everything instead of losing HP")


func _luanwu() -> void:
	var k := _qun([JIA, PAN], 0, {1:[CLUB_SHA, HEART, HEART, HEART]})
	if k == null or not _until(k, 0, "play") or not _do(k, "qun_luanwu") or not _expects(k, "qun_luanwu_use", 1):
		return
	var peers: Array = _decision(k).options.filter(func(o: Dictionary) -> bool: return o.action == "use_sha")
	if not _ok(not peers.is_empty() and peers.all(func(o: Dictionary) -> bool: return int(o.target) in [0,2]), "Luanwu targets only the nearest seats") \
			or not _do(k, "use_sha", 2, 4, "sha") or not _until(k, 0, "play"):
		return
	_ok(k._sha_used == 0 and _op(k, "qun_luanwu").is_empty() and not _event(k, "hp_loss", {"target":3,"card":"luanwu"}).is_empty(),
		"each seat gets Sha or true HP loss, the initiator's quota doesn't change and limited skill is spent")


func _stock(pair: Array, seed: int) -> void:
	var k := Kernel.new()
	if not _ok(k.start_country_practice(seed, pair[0], pair[1], {}, V7), "v7 native unmodified deck and offer"):
		return
	for i: int in 1800:
		if k.finished() or k.waiting_seat() < 0:
			break
		if not _send(k, AI.pick(k.view_for(k.waiting_seat()))):
			return
	var rec := k.replay_record()
	var verified := Replay.validate_replay(rec, false)
	if _ok(k.finished() and verified.ok and verified.hash == k.fingerprint() and rec.ruleset == V7,
			"same native-deck outcome and command replay seed %d, winner %s, pending %s, detail %s" %
				[seed, k._winner, _decision(k).get("kind"), verified.get("reason", "")]):
		_completed += 1
		print("QUN_MATCH seed=%d pair=%s commands=%d hash=%s" % [seed, str(pair), rec.commands.size(), rec.hash])
