extends SceneTree
## Military-8 through legal published options; no injected combat frames or skill state.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const M := preload("res://content/pc_military_identity.gd")
const F := preload("res://rules/pc_native_batch04_frontline.gd")
const Replay := preload("res://rules/replay_codec.gd")

var k: K
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> bool:
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error("PC_HUOJUN_104: " + label)
	return ok

func open_all_basics(keep_trick: bool, old_forms := false) -> bool:
	var heroes := [765, 3, 9, 10, 14, 19, 25, 26].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 120:
		var kind := "shan"
		match id:
			0: kind = "fangtian"
			1: kind = "tao"
			2: kind = "sha"
			3: kind = "guohe" if keep_trick else "jiu"
		deck.append(["heart", id % 13 + 1, kind])
	k = K.new()
	if old_forms:
		k._military_form_revision = K.NATIVE_102_CAST_RULES
	return (check(k.start_military_hero_batch(629, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1),
		"start 765 military-8, reserve non-basic=%s legacy=%s" % [keep_trick, old_forms])
		and reach(0, "play")
		and play("use", 0)
		and check(k._equipment(0, "weapon") == "fangtian", "equip the actual Halberd ID")
		and reach(0, "play"))

func decision() -> Dictionary:
	return k.view_for(k.waiting_seat()).decision if k.waiting_seat() >= 0 else {}

func offered(action: String, card := -1, target := -1) -> Dictionary:
	for o: Dictionary in decision().get("options", []):
		if o.action == action and (card < 0 or o.card == card) and (target < 0 or o.target == target):
			return o
	return {}

func submit(id: String) -> Dictionary:
	var d := decision()
	return k.submit(int(d.actor), int(d.request_id), int(d.revision), id)

func play(action: String, card := -1, target := -1) -> bool:
	var op := offered(action, card, target)
	return check(not op.is_empty() and submit(op.id).ok, "%s %d %d" % [action, card, target])

func reach(seat: int, kind: String, stage := "") -> bool:
	for _i in 120:
		var d := decision()
		if d.get("actor") == seat and d.get("kind") == kind and (stage.is_empty() or d.get("stage") == stage):
			return true
		var next := offered("end")
		if next.is_empty():
			next = offered("pass")
		if next.is_empty():
			next = offered("discard")
		if next.is_empty() or not submit(next.id).ok:
			break
	return check(false, "reach %d %s/%s (got %s)" % [seat, kind, stage, decision().get("kind", "")])

func cidai_ops() -> Array:
	return decision().get("options", []).filter(func(o: Dictionary) -> bool: return o.action == F.PLAY)

func run_halberd() -> void:
	if not open_all_basics(false):
		return
	var hand: Array = k._players[0].hand.duplicate()
	var ops := cidai_ops()
	var row: Dictionary = {}
	var sizes: Dictionary = {}
	for o: Dictionary in ops:
		var targets: Array = o.get("targets", [o.target])
		sizes[targets.size()] = int(sizes.get(targets.size(), 0)) + 1
		if targets == [1, 2, 7]:
			row = o
	if not check(not row.is_empty() and sizes == {1: 7, 2: 21, 3: 35}, "legal sets: seven reachable singles, twenty-one pairs, thirty-five triples"):
		print("OFFERED_SIZES ", sizes)
		return
	var hp_before: Array = []
	for t: int in row.targets:
		hp_before.append(k._players[t].max_hp)
	var current: Dictionary = decision()
	check(submit(row.id + ":4").get("reason") == "not_offered" and decision().request_id == current.request_id
		and k._players[0].hand == hand and not k._players[0].get("b4_cidai_spent", false),
		"forged fourth target rejected before spending anything")
	if not (check(submit(row.id).ok and not submit_legacy(current, row.id), "one single use; same-request resubmit rejected")
			and reach(1, F.ASK, "toll") and play("sp4_front_silent")
			and reach(2, F.ASK, "toll")):
		return
	var toll := offered("sp4_front_toll")
	if not (check(not toll.is_empty() and submit(toll.id).ok and toll.card in k._discard,
		"second target pays one actual basic card")
		and reach(7, F.ASK, "toll") and play("sp4_front_silent")
		and reach(2, "dodge") and play("respond")):
		print("AFTER_TOLL ", decision().get("kind", ""), " ", decision().get("options", []))
		return
	if not reach(0, "play"):
		return
	check(k._players[0].hand.is_empty() and k._sha_used == 1 and k._players[0].get("b4_cidai_spent", false)
		and hand.all(func(id: int) -> bool: return id in k._discard) and cidai_ops().is_empty(),
		"every source material consumed once, one Sha use and limited skill consumed")
	check(k._players[1].max_hp == hp_before[0] - 1 and k._players[2].max_hp == hp_before[1]
		and k._players[7].max_hp == hp_before[2] - 1,
		"Peach penalty follows only actually damaged targets; paid Dodge remains available")
	if play("end") and reach(0, F.ASK, "stock"):
		var allowed_pool: Array = k._discard.duplicate()
		if play("sp4_front_stock"):
			var types: Dictionary = {}
			for id: int in k._players[0].hand:
				if id in allowed_pool:
					types[k._cards[id].type] = true
			check(types.size() == 3 and k._players[0].hand.size() == 3,
				"JieYu draws three distinct basic card names from the actual discard pool")
	check(k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(), true).ok, "halberd determinism and all card zones")

func submit_legacy(d: Dictionary, id: String) -> bool:
	return k.submit(int(d.actor), int(d.request_id), int(d.revision), id).ok

func run_singles(keep_trick: bool, old_forms: bool) -> void:
	if open_all_basics(keep_trick, old_forms):
		var ops := cidai_ops()
		check(not ops.is_empty() and ops.all(func(o: Dictionary) -> bool: return not o.has("targets")),
			"only ordinary single targets with non-basic remainder=%s legacy=%s" % [keep_trick, old_forms])
		check(k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(), true).ok, "unchanged single-target replay")

func _run() -> void:
	run_halberd()
	run_singles(true, false)
	run_singles(false, true)
	if failures == 0:
		print("PC_HUOJUN_104_RULES_PASS")
	quit(failures)
