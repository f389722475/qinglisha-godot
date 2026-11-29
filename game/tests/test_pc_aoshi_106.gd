extends SceneTree
## Follow only published military-eight receipts; no injected state or combat frames.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const M := preload("res://content/pc_military_identity.gd")
const F := preload("res://rules/pc_native_star_frontiers.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Session := preload("res://application/match_session.gd")

var k: K
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> bool:
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error("PC_AOSHI_106: " + label)
	return ok


func decision() -> Dictionary:
	var seat := k.waiting_seat()
	return k.view_for(seat).decision if seat >= 0 else {}


func offer(action: String, card := -1, target := -1) -> Dictionary:
	for op: Dictionary in decision().get("options", []):
		if op.action == action and (card < 0 or card == op.card) and (target < 0 or target == op.target):
			return op
	return {}


func submit(id: String) -> Dictionary:
	var d := decision()
	return k.submit(int(d.actor), int(d.request_id), int(d.revision), id)


func play(action: String, card := -1, target := -1) -> bool:
	var op := offer(action, card, target)
	return check(not op.is_empty() and submit(op.id).ok, "legal %s / %d / %d" % [action, card, target])


func reach(seat: int, kind: String) -> bool:
	for _i in 100:
		var d := decision()
		if d.get("actor") == seat and d.get("kind") == kind:
			return true
		var op := offer("end")
		if op.is_empty(): op = offer("pass")
		if op.is_empty(): op = offer("discard")
		if op.is_empty() or not submit(op.id).ok: break
	return check(false, "reach %d %s, got %s / %s" % [seat, kind, decision().get("actor"), decision().get("kind", "")])


func open_match(legacy := false) -> bool:
	k = K.new()
	if legacy: k._military_form_revision = K.NATIVE_105_CAST_RULES
	var heroes := [619,3,9,10,14,19,25,26].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 120:
		deck.append(["spade", id % 13 + 1, {0:"zhangba",1:"sha",2:"sha",3:"juedou"}.get(id,"shan")])
	return (check(k.start_military_hero_batch(106619, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1), "start 星魏延 military-eight")
		and reach(0,"play") and play("use",0,0)
		and check(k._equipment(0,"weapon") == "zhangba" and not offer("spear").is_empty(), "real Spear is legal before consuming ordinary quota"))


func one_sha(hits: bool) -> bool:
	return (play("use",1,1) and reach(1,"dodge") and play("pass" if hits else "respond") and reach(0,"play")
		and check(k._sha_used == 1 and F.free_count(k,0,1) == hits and not F.free_count(k,0,7),
			"locked mark only after actual damage, only on that seat; ordinary Sha quota exhausted"))


func strict(revision: String) -> bool:
	var record: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(record.form_rules == revision and Replay.validate_replay(record,true).ok and k.audit_zones().is_empty(),
		"strict %s replay and complete physical zone inventory" % revision)


func positive() -> bool:
	if not (open_match() and one_sha(true) and check(not offer("use",2,1).is_empty() and offer("use",2,7).is_empty(),
		"physical Sha already obeys the same exact marked target restriction")):
		return false
	var op := offer("spear")
	if not check(not op.is_empty(),"AoShi now opens Spear even after the ordinary Sha quota is exhausted"):
		return false
	var d := decision()
	var host := Session.new()
	root.add_child(host)
	host._begin_live(k,M.EIGHT)
	host._timer.stop()
	var accepted := host.local_choice(d.request_id,d.revision,op.id)
	host._timer.stop()
	host.stop()
	host.queue_free()
	if not (check(accepted and decision().kind == "spear_pay", "actual MatchSession opens shared two-material payment")
		and play("select",32) and play("select",33) and decision().kind == "spear_target"):
		return false
	var targets: Array = decision().options.filter(func(row: Dictionary) -> bool: return row.action == "aim")
	var forged := k._opt("aim",-1,7,"sha","zhangba")
	var req: int = decision().request_id
	if not check(targets.size() == 1 and targets[0].target == 1 and submit(forged.id).get("reason") == "not_offered"
		and decision().request_id == req and 32 in k._players[0].hand and 33 in k._players[0].hand,
		"only marked seat 1 can confirm; forged unmarked seat 7 is rejected before paying"):
		return false
	var hp: int = k._players[1].hp
	return (play("aim",-1,1) and reach(1,"dodge") and play("pass") and reach(0,"play")
		and check(k._players[1].hp == hp-1 and k._discard.count(32) == 1 and k._discard.count(33) == 1
			and F.free_count(k,0,1) and not offer("use",2,1).is_empty() and offer("use",2,7).is_empty(),
			"converted Sha actually hits, consumes each material once, and keeps only the marked target eligible")
		and play("end") and reach(1,"play") and check(not F.free_count(k,0,1),"no quota exemption outside owner play phase")
		and strict("native-military-forms-41"))


func negative() -> bool:
	if not open_match(): return false
	var hp: int = k._players[4].hp
	if not (check(k._distance(0,4) > k._attack_reach(0,"zhangba"),"seat 4 really outside equipped weapon range")
		and play("use",3,4) and reach(0,"play")
		and check(k._players[4].hp == hp-1 and not F.free_count(k,0,4),"actual out-of-range Duel damage does not confer mark")
		and one_sha(false)):
		return false
	return check(offer("spear").is_empty() and offer("use",2).is_empty(),
		"out-of-range damage and a dodged in-range Sha do not reopen quota") and strict("native-military-forms-41")


func legacy(path: String) -> bool:
	if not (open_match(true) and one_sha(true)
		and check(offer("spear").is_empty() and not offer("use",2,1).is_empty(),"forms40 preserves absence of Spear despite marked seat")
		and strict("native-military-forms-40")):
		return false
	if not path.is_absolute_path() or FileAccess.file_exists(path): return false
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(k.replay_record(),"  "))
	file.close()
	return true


func _run() -> void:
	var record_legacy := ""
	var verify_legacy := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="): record_legacy = arg.trim_prefix("--record-legacy=")
		if arg.begins_with("--verify-legacy="): verify_legacy = arg.trim_prefix("--verify-legacy=")
	var ok := false
	if not record_legacy.is_empty():
		ok = legacy(record_legacy)
	else:
		var new_path := positive()
		var reject_path := negative()
		ok = new_path and reject_path
		if not verify_legacy.is_empty():
			var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(verify_legacy))
			ok = check(tape is Dictionary and tape.form_rules == "native-military-forms-40"
				and Replay.validate_replay(tape,true).ok, "independently captured main forms40 tape remains strict") and ok
	print("PC_AOSHI_106_" + ("LEGACY_" if not record_legacy.is_empty() else "RULES_") + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))
