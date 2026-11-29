extends SceneTree

const K := preload("res://rules/match_kernel.gd")
const R := preload("res://rules/replay_codec.gd")
const AI := preload("res://rules/identity_ai.gd")
const C := preload("res://content/identity_catalog.gd")
const E := C.Events
const HEROES := ["ganning", "guanyu", "caocao", "zhaoyun", "huangyueying", "zhangfei"]
const FILL := ["club", 6, "lebu"]
const SHA := ["club", 7, "sha"]
var checks := 0
var errors := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("FAILED: ", why)


func _fixture(rule: String, hand: Dictionary, tail: Array = [], hp: Array = []) -> K:
	var n := 6 if E.is_yuanshou(rule) else 4
	var deck := []
	for seat in n:
		var held: Array = hand.get(seat, [])
		deck.append_array(held)
		for j in range(held.size(), 4):
			deck.append(FILL)
	deck.append_array(tail)
	for j in 55:
		deck.append(FILL)
	var config := {"heroes": HEROES.slice(0, n), "deck": deck}
	if not E.is_yuanshou(rule):
		config.roles = ["zhu", "fan", "zhong", "nei"]
	if not hp.is_empty():
		config.hp = hp
	var sim := K.new()
	_check(sim.start_card_lab(39182, HEROES[0], rule, config), "start " + rule)
	return sim


func _decision(sim: K) -> Dictionary:
	return {} if sim.waiting_seat() < 0 else sim.view_for(sim.waiting_seat()).decision


func _event(sim: K, kind: String, card := "") -> Array:
	return sim.view_for(0).events.filter(func(ev: Dictionary) -> bool:
		return ev.kind == kind and (card.is_empty() or ev.get("card") == card))


func _actors(events: Array) -> Array:
	return events.map(func(ev: Dictionary) -> int: return int(ev.actor))


func _submit(sim: K, d: Dictionary, op: Dictionary) -> bool:
	var accepted := bool(sim.submit(int(d.actor), int(d.request_id), int(d.revision), op.id).ok)
	_check(accepted, "offered command accepted: " + String(op.id))
	_check(sim.audit_zones().is_empty(), "all physical cards in exactly one zone")
	return accepted


func _send(sim: K, kind: String, action: String, effect := "", target := -2, count := -1) -> bool:
	var d := _decision(sim)
	if d.get("kind") == kind:
		for op: Dictionary in d.options:
			if (op.action == action and (effect.is_empty() or op.effective == effect)
					and (target == -2 or int(op.target) == target)
					and (count < 0 or op.get("targets", []).size() == count)):
				return _submit(sim, d, op)
	_check(false, "expected %s / %s / %s / %d, got %s" % [kind, action, effect, target, d])
	return false


func _skip(sim: K, seat: int) -> bool:
	if sim.waiting_seat() != seat:
		_check(false, "wrong seat when ending the phase")
		return false
	if not _send(sim, "play", "end"):
		return false
	while sim.waiting_seat() == seat and _decision(sim).get("kind") == "discard":
		var d := _decision(sim)
		var hand: Array = sim.view_for(seat).hand
		var fillers := hand.filter(func(c: Dictionary) -> bool: return c.type == "lebu")
		var material := int((fillers[0] if not fillers.is_empty() else hand[0]).id)
		var op: Dictionary = d.options.filter(func(x: Dictionary) -> bool: return x.card == material)[0]
		if not _submit(sim, d, op):
			return false
	return true


func _replay(sim: K) -> void:
	var record := sim.replay_record()
	_check(R.validate_replay(JSON.parse_string(JSON.stringify(record))).ok, "JSON command replay matches")
	if record.mode == E.YUANSHOU_MODE:
		var wrong := record.duplicate()
		wrong.deck_sha256 = "0".repeat(64)
		_check(R.mode_id(wrong).is_empty(), "155-card replay rejects the wrong deck pin")
		wrong = record.duplicate()
		wrong.mode = "identity"
		_check(R.mode_id(wrong).is_empty(), "six-seat team replay cannot load as identity")


func _catalog() -> void:
	for rule: String in [E.YUANSHOU, E.PICKED]:
		var pile := C.identity_deck(rule)
		_check(pile.size() == 155 and JSON.stringify(pile).sha256_text() == E.DECK_SHA[rule], "exact independent native recipe")
		_check(pile.all(func(c: Array) -> bool: return C.definition(c[2]).kind not in ["offensive_mount", "defensive_mount"]), "Yuanshou no mounts")
	var no_cross := K.new()
	var invalid := C.identity_deck(E.YUANSHOU).duplicate()
	invalid[0] = ["club", 7, "ys_fenbing_pick"]
	_check(not no_cross.start_card_lab(62, HEROES[0], E.YUANSHOU, {"deck": invalid}),
		"old native fixture cannot use newer picked variant")
	invalid[0] = ["heart", 5, "chitu"]
	_check(not no_cross.start_card_lab(62, HEROES[0], E.YUANSHOU, {"deck": invalid}), "Yuanshou fixture rejects an identity mount")
	var pve := K.new()
	_check(pve.start_card_lab(9365, HEROES[0], E.PVE), "normal PvE sealed startup")
	var owner := pve.view_for(0)
	_check(owner.hand.any(func(card: Dictionary) -> bool: return card.type == "ec_wuku")
		and _actors(_event(pve, "ec_initial", "ec_wuku")) == [0] and pve.audit_zones().is_empty(),
		"only the challenge seat starts with the actual Wuku")


func _yuanshou() -> void:
	var sim := _fixture(E.YUANSHOU, {
		0: [["heart", 3, "ys_liangcao"], ["heart", 1, "ys_shengyan"], ["club", 7, "ys_fenbing"], ["heart", 5, "ys_jianyu"]],
		1: [["spade", 13, "wuxie"], SHA, ["club", 2, "shan"]]}, [], [3, 4, 2, 4, 2, 4])
	var board := sim.view_for(0)
	_check(board.players.size() == 6 and board.mode_id == E.YUANSHOU_MODE
		and board.players[4].post == "commander" and board.players[4].native_seat == 0 and board.players[5].native_seat == 5
		and board.players[0].player_index == board.players[4].player_index,
		"two controllers each have two vanguards and one commander")
	var focus := sim.view_for_yuanshou_player(0, 2)
	_check(focus.owned_seats == [0, 2, 4] and focus.hand == sim.view_for(2).hand
		and sim.view_for_yuanshou_player(0, 3).is_empty(), "switch own vanguard without disclosing enemy hand")
	var d := _decision(sim)
	var use: Dictionary = d.options.filter(func(o: Dictionary) -> bool: return o.effective == "ys_liangcao")[0]
	_check(not sim.submit_yuanshou(1, 0, d.request_id, d.revision, use.id).ok
		and sim.view_for(0).revision == d.revision, "foreign controller cannot play the offered ally command")
	_check(sim.submit_yuanshou(0, 0, d.request_id, d.revision, use.id).ok
		and sim.audit_zones().is_empty(), "owner submits the same command successfully")
	if not _send(sim, "counter", "respond", "wuxie"):
		return
	_check(_event(sim, "use", "ys_liangcao").back().targets == [0, 2, 4], "Liangcao only allies")
	_check(_actors(_event(sim, "draw")).slice(-2) == [2, 4] and _event(sim, "nullified", "ys_liangcao").size() == 1,
		"one Wuxie affects one ally, not the entire camp")
	if not _send(sim, "play", "use", "ys_shengyan"):
		return
	_check(_event(sim, "heal", "ys_shengyan").map(func(ev: Dictionary) -> int: return int(ev.target)) == [0, 2, 4],
		"Shengyan heals only allies in vanguard/commander order")
	if not _send(sim, "play", "use", "ys_fenbing") or not _send(sim, "aoe_sha", "respond", "sha"):
		return
	_check(_event(sim, "use", "ys_fenbing").back().targets == [1, 3, 5], "old Fenbing targets all and only enemies")
	_check(_event(sim, "damage", "ys_fenbing").map(func(ev: Dictionary) -> int: return int(ev.target)) == [3, 5], "only the Sha failure targets take damage")
	if not _send(sim, "play", "use", "ys_jianyu") or not _send(sim, "dodge", "respond", "shan"):
		return
	_check(_event(sim, "damage", "ys_jianyu").map(func(ev: Dictionary) -> int: return int(ev.target)) == [3, 5],
		"old Jianyu requests Dodge individually")
	_replay(sim)


func _picked() -> void:
	var sim := _fixture(E.PICKED, {0: [["spade", 13, "ys_fenbing_pick"], ["heart", 1, "ys_jianyu_pick"]]})
	var d := _decision(sim)
	var opts: Array = d.options.filter(func(op: Dictionary) -> bool: return op.effective == "ys_fenbing_pick")
	_check(opts.size() == 25 and opts.all(func(op: Dictionary) -> bool: return op.targets.size() <= 3 and not op.targets.has(0)),
		"five other seats produce all and only the 1–3 target choices")
	var picked: Dictionary = opts.filter(func(op: Dictionary) -> bool: return op.targets == [1, 5, 4])[0]
	if not _submit(sim, d, picked):
		return
	_check(_event(sim, "damage", "ys_fenbing_pick").map(func(ev: Dictionary) -> int: return int(ev.target)) == [1, 5, 4],
		"explicit subset resolves enemies first, does not silently shoot every enemy")
	if _send(sim, "play", "use", "ys_jianyu_pick", 3, 1):
		_check(_event(sim, "use", "ys_jianyu_pick").back().targets == [3], "new volley keeps only the selected seat")
		_replay(sim)


func _yuanshou_gear() -> void:
	var sim := _fixture(E.YUANSHOU, {0: [["diamond", 1, "ys_jiguan"], SHA, SHA, SHA]}, [SHA, SHA])
	if not _send(sim, "play", "use", "ys_jiguan"):
		return
	for target: int in [1, 5, 1, 5]:
		if not _send(sim, "play", "use", "sha", target):
			return
	_check(_event(sim, "damage", "sha").size() == 4
		and not _decision(sim).options.any(func(op: Dictionary) -> bool: return op.action == "use" and op.effective == "sha"),
		"Jiguan admits four attacks, not a fifth")
	var armor := _fixture(E.YUANSHOU, {
		0: [["spade", 2, "ys_tengjia"]], 1: [SHA, ["club", 7, "ys_fenbing"], ["heart", 1, "ys_jianyu"], ["heart", 4, "sha", "fire"]]},
		[FILL, FILL, ["diamond", 1, "ys_jiguan"], FILL])
	if not _send(armor, "play", "use", "ys_tengjia") or not _skip(armor, 0):
		return
	if (not _send(armor, "play", "use", "ys_jiguan") or not _send(armor, "play", "use", "sha", 0)
			or not _send(armor, "play", "use", "ys_fenbing")):
		return
	# Seat 2 may recover either campaign card through his normal Jianxiong.
	if _decision(armor).get("kind") == "jianxiong" and not _send(armor, "jianxiong", "pass"):
		return
	if not _send(armor, "play", "use", "ys_jianyu"):
		return
	if _decision(armor).get("kind") == "jianxiong" and not _send(armor, "jianxiong", "pass"):
		return
	var blocks := _event(armor, "card_ineffective")
	_check(blocks.size() == 3 and blocks.all(func(row: Dictionary) -> bool: return row.skill == "ys_tengjia" and row.target == 0),
		"native Rattan blocks plain attack and both Yuanshou volleys")
	if _send(armor, "play", "use", "sha", 0):
		_check(armor.view_for(0).players[0].hp == 2, "Rattan increases fire instead of blocking it")
		_replay(armor)


func _festivals() -> void:
	var firecracker := ["spade", 10, "ec_baozhu"]
	var fire := _fixture(E.BAOZHU, {0: [firecracker, firecracker, firecracker]})
	for n in 3:
		if not _send(fire, "play", "use", "ec_baozhu", 2):
			return
	_check(_event(fire, "ec_resource", "ec_baozhu").map(func(ev: Dictionary) -> int: return int(ev.total)) == [1, 2, 3, 0],
		"Bao marker accrues and clears at three")
	var hit: Dictionary = _event(fire, "damage", "ec_baozhu").back()
	_check(hit.nature == "fire" and hit.amount == 3 and hit.actor == -1, "detonation is a separate fire damage event")
	_replay(fire)
	for pair: Array in [[E.CHIZONG, "ec_chizong"], [E.QINGGUO, "ec_qingguo"]]:
		var food: String = pair[1]
		var row := ["spade", 3, food]
		var two := _fixture(pair[0], {0: [row, row]}, [], [3, 4, 4, 4])
		if not _send(two, "play", "use", food) or not _send(two, "play", "use", food):
			return
		_check(two.view_for(0).players[0].hp == 4 and two.view_for(0).players[0].event_resources[E.FOOD[food]] == 2,
			"food heals when wounded and gives two tokens only at full HP")
		var dying := _fixture(pair[0], {0: [row], 1: [["spade", 1, "juedou"], row]}, [], [1, 4, 4, 4])
		if not _skip(dying, 0) or not _send(dying, "play", "use", "juedou", 0):
			return
		_check(dying.waiting_seat() == 0 and _decision(dying).get("kind") == "rescue", "food is self-only in the rescue path")
		if not _send(dying, "rescue", "respond", food):
			return
		_check(dying.view_for(0).players[0].hp == 1 and dying.view_for(0).players[0].event_resources[E.FOOD[food]] == 1,
			"food self-rescue heals and credits one token")
		_replay(dying)
	var snow := _fixture(E.SNOW, {0: [["heart", 3, "ec_snow"]]})
	if _send(snow, "play", "use", "ec_snow"):
		_check(_actors(_event(snow, "draw")).slice(-4) == [0, 1, 2, 3]
			and _actors(_event(snow, "ec_resource", "ec_snow")) == [0, 1, 2, 3], "every target gets a card and snowflake")
		_replay(snow)


func _pve() -> void:
	var combo := ["spade", 1, "ec_lianji"]
	var sim := _fixture(E.PVE, {0: [combo, combo, ["heart", 6, "ec_wuku"], SHA]},
		[SHA, FILL, ["spade", 2, "qinggang"], ["club", 2, "bagua"]])
	if not _send(sim, "play", "use", "sha", 1) or not _send(sim, "play", "use", "ec_wuku"):
		return
	_check(sim.view_for(0).hand.any(func(c: Dictionary) -> bool: return c.type == "qinggang")
		and not sim.view_for(0).hand.any(func(c: Dictionary) -> bool: return c.type == "bagua"),
		"Wuku draws a real eligible weapon, not an armor or virtual copy")
	if not _send(sim, "play", "use", "ec_lianji"):
		return
	var d := _decision(sim)
	_check(sim.view_for(0).turn == 1 and _event(sim, "ec_extra_play", "ec_lianji").size() == 1
		and not d.options.any(func(op: Dictionary) -> bool: return op.effective == "ec_lianji" and op.action == "use"),
		"Combo schedules a new play phase while keeping its turn quota")
	if _send(sim, "play", "use", "sha", 3) and _send(sim, "play", "recast", "ec_lianji"):
		_check(_event(sim, "use", "sha").size() == 2 and _event(sim, "ec_extra_play").size() == 1
			and sim.view_for(0).hand.any(func(c: Dictionary) -> bool: return c.type == "bagua"),
			"extra play refreshes the phase's Sha quota; recast alone draws")
		_replay(sim)


func _gear() -> void:
	var piliche := "ec_piliche"
	var xiantian := "ec_xiantian_bagua"
	var sim := _fixture(E.GEAR, {
		0: [SHA, ["diamond", 9, piliche], ["spade", 1, "juedou"]],
		1: [["club", 2, xiantian], ["spade", 2, "qinggang"]]},
		[FILL, FILL, FILL, FILL, FILL, FILL, FILL, FILL, FILL, FILL, ["club", 8, "lebu"]])
	if not _skip(sim, 0) or not _send(sim, "play", "use", xiantian) or not _send(sim, "play", "use", "qinggang"):
		return
	for seat in [1, 2, 3]:
		if not _skip(sim, seat):
			return
	if not _send(sim, "play", "use", piliche) or not _send(sim, "play", "use", "sha", 1):
		return
	if not _send(sim, "dodge", "armor", xiantian):
		return
	_check(sim.view_for(0).players[1].hp == 4 and _event(sim, "respond", "shan").back().virtual,
		"black club succeeds for Xiantian and supplies a real virtual Dodge")
	if _send(sim, "play", "use", "juedou", 1) and _send(sim, "ec_piliche", "strip", piliche, 1):
		var enemy: Dictionary = sim.view_for(0).players[1]
		_check(enemy.hp == 3 and enemy.weapon.is_empty() and enemy.armor.is_empty(),
			"Piliche triggers from non-Sha damage and discards the entire equipment zone")
		_replay(sim)


func _shuffled() -> int:
	var completed := 0
	for rule: String in E.RULESETS:
		for i in range(4 if E.is_yuanshou(rule) else 2):
			var sim := K.new()
			var seed_value := 81737 + 997 * i
			_check(sim.start_card_lab(seed_value, HEROES[0], rule), "shuffle start")
			for n in 2000:
				var d := _decision(sim)
				if d.is_empty():
					break
				var op := AI.pick(sim.view_for(sim.waiting_seat()))
				if op.is_empty() or not _submit(sim, d, op):
					break
			_check(sim.finished() and sim.view_for(0).winner != "draw", "complete regular victory %s seed=%d" % [rule, seed_value])
			if sim.finished() and sim.view_for(0).winner != "draw":
				completed += 1
			_replay(sim)
	return completed


func _run() -> void:
	_catalog()
	_yuanshou()
	_picked()
	_yuanshou_gear()
	_festivals()
	_pve()
	_gear()
	var games := _shuffled()
	_check(games == 20, "all 20 shuffled trials finish")
	if errors == 0:
		print("PC_EVENT_DECKS PASS: 155 native Yuanshou cards, 14 module branches, 20 shuffled matches, %d assertions" % checks)
		quit(0)
	else:
		printerr("PC_EVENT_DECKS FAILED: ", errors, "/", checks)
		quit(1)
