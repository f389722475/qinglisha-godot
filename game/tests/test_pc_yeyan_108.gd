extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Military-8: exact fire budget, no-cost/light and four-suit/heavy commitments.
const Divine := preload("res://rules/pc_native_divine_rules.gd")
const AI := preload("res://rules/identity_ai.gd")
const FORM42 := "native-military-forms-42"
const FORM43 := "native-military-forms-43"
const SUITS := ["heart", "club", "spade", "diamond"]
const CAP := "pc_yeyan_cast:"
var evidence := ""


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--proof-dir="):
			evidence = arg.trim_prefix("--proof-dir=")
	var okay := check(evidence.is_absolute_path() and "--isolated-prefs" in args, "isolated profile and absolute replay directory")
	var legacy := "--write-legacy" in args
	if okay:
		okay = write_legacy() if legacy else validate_history() and light() and heavy() and dying_first() and window_compatibility_and_ai()
	print("PC_YEYAN_108_%s_%s" % ["BASELINE" if legacy else "RULES", "PASS" if okay and failures == 0 else "FAIL"])
	quit(int(not okay or failures > 0))


func natural(form: String, no_diamond := false, duel := false) -> bool:
	var heroes := [203,3,5,9,10,14,19,25].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	var stock := {32:"qinggang"}
	if duel:
		stock[0] = "sha"
		stock[32] = "juedou"
		stock[33] = "juedou"
		stock[4] = "sha"
		stock[5] = "sha"
	for id in 120:
		var suit: String = SUITS[id % 4]
		if no_diamond and suit == "diamond":
			suit = "heart"
		deck.append([suit, id % 13 + 1, stock.get(id, "tao")])
	k = K.new()
	k._military_form_revision = form
	return check(k.start_military_hero_batch(81, heroes[0], M.EIGHT, {
		"roles":M.roles(M.EIGHT), "heroes":heroes, "deck":deck,
	}, H.REVISION_B5_V1), "real Military-8 deal: " + form) and reach(0, "play") \
		and (duel or (play("use", 32, 0) and reach(0, "play")))


func amount(points: int) -> bool:
	for op: Dictionary in decision().get("options", []):
		if op.get("action") == "yeyan_amount" and op.get("amount") == points:
			return check(submit(op.id).ok, "legacy allocate %d fire" % points)
	return check(false, "legacy allocation unavailable")


func cast_legacy(one: int, two: int) -> bool:
	if not (play(Divine.PLAY) and check(decision().get("stage") == "yeyan_peer", "compatibility opener")
			and play("choose_peer", -1, 1) and amount(one) and play("choose_peer", -1, 2) and amount(two) and play("commit")):
		return false
	if one == 1 and two == 1:
		return true
	if not check(decision().get("stage") == "yeyan_cost", "concentrated legacy allocation enters distinct hand payment"):
		return false
	for id: int in [0,1,2,3]:
		if not play("select", id):
			return false
	return play("commit")


func strict(tape: Variant, form: String) -> bool:
	return check(tape is Dictionary and tape.get("form_rules") == form and REPLAY.validate_replay(tape, true).ok,
		"strict deterministic replay: " + form)


func roundtrip() -> Variant:
	return JSON.parse_string(JSON.stringify(k.replay_record()))


func write_legacy() -> bool:
	for concentrated: bool in [false,true]:
		if not natural(FORM42) or not cast_legacy(2 if concentrated else 1, 1):
			return false
		var tape: Variant = roundtrip()
		if not strict(tape, FORM42):
			return false
		var path := "legacy-heavy-forms42.json" if concentrated else "legacy-light-forms42.json"
		var output := FileAccess.open(evidence.path_join(path), FileAccess.WRITE)
		if not check(output != null, "archive the natural legacy staged tape " + path):
			return false
		output.store_string(JSON.stringify(tape))
		output.close()
	return true


func validate_history() -> bool:
	for key: String in ["light","heavy"]:
		var path := evidence.path_join("legacy-%s-forms42.json" % key)
		if not strict(JSON.parse_string(FileAccess.get_file_as_string(path)), FORM42):
			return false
	return true


func _uses() -> int:
	return k._events.filter(func(e: Dictionary) -> bool:
		return e.kind == "skill" and e.get("skill") == Divine.YE).size()


func _fire_events() -> Array[Dictionary]:
	return k._events.filter(func(e: Dictionary) -> bool: return e.kind == "damage" and e.get("card") == Divine.YE)


func light() -> bool:
	if not natural(FORM43, true):
		return false
	var d := decision()
	var spec: Dictionary = d.get("pc_yeyan_cast", {})
	var own: Array = k._players[0].hand.duplicate()
	var n: int = k.replay_record().commands.size()
	if not check(spec.get("targets") == [0,1,2,3,4,5,6,7] and not spec.get("can_concentrate", true)
			and spec.get("max_damage") == 3 and k.view_for(1).decision.is_empty(),
			"private light draft still works without four suits and includes self among the legal targets"):
		return false
	if not check(not submit(CAP + "1=2:").ok and not submit(CAP + "1=1:0").ok and k.replay_record().commands.size() == n,
			"no free concentrated damage and no material on a light cast"):
		return false
	var receipt := CAP + "0=1,1=1,2=1:"
	var own_hp := int(k._players[0].hp)
	var a := int(k._players[1].hp)
	var b := int(k._players[2].hp)
	return check(submit(receipt).ok and k.replay_record().commands.size() == n + 1 and _uses() == 1
		and k._players[0].hand == own and int(k._players[0].hp) == own_hp - 1 and int(k._players[1].hp) == a - 1
		and int(k._players[2].hp) == b - 1 and _fire_events().size() == 3 and k.audit_zones().is_empty(),
		"one light confirmation resolves three separate fire hits including self, with no payment") \
		and strict(roundtrip(), FORM43)


func heavy() -> bool:
	if not natural(FORM43):
		return false
	var d := decision()
	var spec: Dictionary = d.get("pc_yeyan_cast", {})
	var own: Array = k._players[0].hand.duplicate()
	var discarded := k._discard.duplicate()
	var n: int = k.replay_record().commands.size()
	var event_start := k._events.size()
	var own_hp := int(k._players[0].hp)
	var a := int(k._players[1].hp)
	var b := int(k._players[2].hp)
	var candidates: Array = spec.get("materials", []).map(func(m: Dictionary) -> int: return int(m.id))
	if not check(spec.get("can_concentrate", false) and candidates == own and 32 not in candidates and not candidates.has(4),
			"four-suit path only exposes the caster's own hand (no gear/rival cards)"):
		return false
	for bad: String in ["", "1=0:", "1=-1:", "8=1:", "1=4:0,1,2,3", "1=2,2=2:0,1,2,3",
			"1=1,1=2:0,1,2,3", "2=1,1=2:0,1,2,3", "1=2:0,1,2", "1=2:0,1,2,3,33",
			"1=2:0,0,2,3", "1=2:0,1,32,3", "1=2:0,1,4,3", "1=2:0,1,33,3", "1=2:0,1,2,3:40",
			"1=1,2=1,3=1,4=1:"]:
		if not check(not submit(CAP + bad).ok and k.replay_record().commands.size() == n
				and _uses() == 0 and _fire_events().is_empty() and int(k._players[0].hp) == own_hp
				and k._players[0].hand == own and k._discard == discarded and decision().request_id == d.request_id,
				"invalid atomic plan changes no limited mark, request, hand, HP or damage: " + bad):
			return false
	var receipt := CAP + "1=2,2=1:0,1,2,3"
	if not check(not k.submit(1,d.request_id,d.revision,receipt).ok and not k.submit(0,d.request_id,int(d.revision)-1,receipt).ok,
			"wrong player or stale request cannot settle a fire plan"):
		return false
	host = Session.new()
	root.add_child(host)
	host._begin_live(k, M.EIGHT)
	var valid := host.local_choice(d.request_id, d.revision, receipt)
	var duplicate := host.local_choice(d.request_id, d.revision, receipt)
	host.free()
	host = null
	var skill_events := k._events.slice(event_start)
	var loss := -1
	var first_damage := -1
	for i: int in skill_events.size():
		var ev: Dictionary = skill_events[i]
		if ev.kind == "hp_loss" and ev.get("target") == 0 and ev.get("amount") == 3:
			loss = i
		if first_damage < 0 and ev.kind == "damage" and ev.get("card") == Divine.YE:
			first_damage = i
	var four: Array[int] = [0,1,2,3]
	return check(valid and not duplicate and k.replay_record().commands.size() == n + 1
			and k.replay_record().commands.back().option == receipt and _uses() == 1 and _fire_events().size() == 2
			and loss >= 0 and first_damage > loss and int(k._players[0].hp) == own_hp - 3
			and int(k._players[1].hp) == a - 2 and int(k._players[2].hp) == b - 1
			and four.all(func(id: int) -> bool: return id in k._discard) and int(k._players[0].weapon) == 32
			and not decision().has("pc_yeyan_cast") and not submit(receipt).ok and k.audit_zones().is_empty(),
			"MatchSession commits the entire 2+1 fire allocation once, four hand payments and HP cost before damage") \
		and strict(roundtrip(), FORM43)


func dying_first() -> bool:
	if not natural(FORM43, false, true):
		return false
	for i: int in 2:
		if not (play("use", 32+i, 1) and reach(1, "duel") and play("respond", 4+i)
				and reach(0, "duel") and play("pass") and reach(0, "play")):
			return false
	if not check(int(k._players[0].hp) == 3, "two actual duels wound the caster to three HP"):
		return false
	var enemy := int(k._players[1].hp)
	var receipt := CAP + "1=3:0,1,2,3"
	if not check(submit(receipt).ok and decision().kind == "rescue" and int(decision().target) == 0
			and k.waiting_seat() == 1 and int(k._players[0].hp) == 0 and int(k._players[1].hp) == enemy
			and _fire_events().is_empty() and _uses() == 1,
			"three-HP cost enters real dying before any assigned fire is resolved"):
		return false
	return play("respond", 6) and check(int(k._players[0].hp) == 1 and int(k._players[1].hp) == enemy - 3
		and _fire_events().size() == 1 and _uses() == 1 and k.audit_zones().is_empty(),
		"a legal Peach rescues first, then the original three-point fire plan resumes once") and strict(roundtrip(), FORM43)


func window_compatibility_and_ai() -> bool:
	if not natural(FORM43) or not play(Divine.PLAY) or not play("choose_peer", -1, 1) or not amount(2):
		return false
	if not check(decision().get("stage") == "yeyan_peer" and play("pass") and _uses() == 0
			and _fire_events().is_empty() and decision().has("pc_yeyan_cast"),
			"existing seat/amount picker still opens and cancelling it does not spend the limited skill"):
		return false
	if not cast_legacy(1, 1) or not check(_uses() == 1 and _fire_events().size() == 2,
			"existing multi-step table controls still settle correctly without an atomic UI"):
		return false
	return strict(roundtrip(), FORM43) and ai_with_enemy()


func ai_with_enemy() -> bool:
	var heroes := [203,3,5,9,10,14,19,25].map(func(id: int) -> String: return H.key(id))
	var roles := M.roles(M.EIGHT)
	roles[0] = "fan"
	roles[3] = "zhu"
	var deck: Array = []
	for id in 120:
		deck.append(["spade", id % 13 + 1, "shan"])
	k = K.new()
	k._military_form_revision = FORM43
	if not check(k.start_military_hero_batch(81, heroes[0], M.EIGHT, {
			"roles":roles, "heroes":heroes, "deck":deck,
		}, H.REVISION_B5_V1), "real rebel AI fixture with only Shan and a public enemy lord") or not reach(0, "play"):
		return false
	var n: int = k.replay_record().commands.size()
	var own_hp := int(k._players[0].hp)
	var enemy_hp := int(k._players[3].hp)
	var bot := AI.pick(k.view_for(0))
	return check(String(bot.get("id", "")).begins_with(CAP) and String(bot.id).ends_with(":")
		and k.replay_record().commands.size() == n and submit(bot.id).ok and k.replay_record().commands.size() == n + 1
		and _uses() == 1 and int(k._players[0].hp) == own_hp and int(k._players[3].hp) == enemy_hp - 1
		and k.audit_zones().is_empty(), "real AI sends one legal no-cost light allocation including the enemy lord") \
		and strict(roundtrip(), FORM43)
