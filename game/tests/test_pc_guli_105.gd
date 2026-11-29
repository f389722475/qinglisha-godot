extends SceneTree
## Uses legal commands from the real military-eight decision stream.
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
		push_error("PC_GULI_105: " + label)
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


func reach(seat: int, kind: String, stage := "") -> bool:
	for _i in 120:
		var d := decision()
		if d.get("actor") == seat and d.get("kind") == kind and (stage.is_empty() or d.get("stage") == stage):
			return true
		var op := offer("end")
		if op.is_empty(): op = offer("pass")
		if op.is_empty(): op = offer("discard")
		if op.is_empty() or not submit(op.id).ok: break
	return check(false, "reach %d %s/%s, got %s" % [seat, kind, stage, decision().get("kind", "")])


func start_case(weapon: String, legacy := false, remote_armor := false) -> bool:
	k = K.new()
	if legacy: k._military_form_revision = K.NATIVE_104_CAST_RULES
	var heroes := [619,3,9,10,14,19,25,26].map(func(id: int) -> String: return H.key(id))
	var roles := M.roles(M.EIGHT)
	var deck: Array = []
	var gear_id := 0
	if remote_armor:
		roles[0] = "nei"
		roles[7] = "zhu"
		gear_id = 4
	for id in 120:
		var kind: String = {gear_id: weapon, gear_id+1: "sha", gear_id+2: "guohe"}.get(id, "shan")
		if remote_armor and id == 0: kind = "renwang"
		deck.append(["spade", id % 13 + 1, kind, "fire"] if id == gear_id+1 else ["spade", id % 13 + 1, kind])
	if not check(k.start_military_hero_batch(105619, heroes[0], M.EIGHT,
		{"roles": roles, "heroes": heroes, "deck": deck}, H.REVISION_B5_V1), "start real military-eight with 星魏延"):
		return false
	if remote_armor and not (reach(7, "play") and play("use", 0, 7) and play("end")): return false
	return reach(0, "play") and play("use", gear_id, 0) and reach(0, "play") and check(
		k._equipment(0,"weapon") == weapon and gear_id+1 in k._players[0].hand and gear_id+2 in k._players[0].hand,
		"equipped %s; all-hand materials include a real fire Sha and a real trick" % weapon)


func guli_options() -> Array:
	return decision().get("options", []).filter(func(op: Dictionary) -> bool: return op.action == F.PLAY and op.skill == F.GU)


func strict(expected_revision: String) -> bool:
	var record: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(record.form_rules == expected_revision and Replay.validate_replay(record,true).ok and k.audit_zones().is_empty(),
		"strict %s replay and complete physical zone inventory" % expected_revision)


func positive() -> bool:
	if not start_case("fangtian", false, true): return false
	var choices := guli_options()
	var counts := {}
	var triple := {}
	for op: Dictionary in choices:
		var targets: Array = op.get("targets", [op.target])
		counts[targets.size()] = int(counts.get(targets.size(), 0)) + 1
		if targets == [1,2,7]: triple = op
	if not check(counts == {1:7,2:21,3:35} and not triple.is_empty(), "all seven reachable singles, 21 pairs and 35 triples"):
		print("offered group counts ", counts)
		return false
	var materials: Array = k._players[0].hand.duplicate()
	var current := decision()
	var num_commands: int = k.replay_record().commands.size()
	var hp_before: Array = k._players.map(func(p: Dictionary) -> int: return p.hp)
	var forgeds := [triple.id + ":3", triple.id + ":7", String(triple.id).replace(":2:7",":0:7")]
	if not check(forgeds.all(func(id: String) -> bool: return submit(id).get("reason") == "not_offered")
		and k.replay_record().commands.size() == num_commands and k._players[0].hand == materials
		and decision().request_id == current.request_id, "fourth, repeated and self targets are rejected without payment"):
		return false
	var host := Session.new()
	root.add_child(host)
	host._begin_live(k,M.EIGHT)
	host._timer.stop()
	var accepted := host.local_choice(current.request_id,current.revision,triple.id)
	var repeated := host.local_choice(current.request_id,current.revision,triple.id)
	host._timer.stop()
	host.stop()
	host.queue_free()
	if not check(accepted and not repeated and k.replay_record().commands.size() == num_commands+1
		and k._players[0].hand.is_empty() and k._sha_used == 1 and k._ordering == materials,
		"MatchSession commits one use, pays every physical material into one ordering area once and counts one Sha"):
		return false
	if not (reach(1,"dodge") and check(String(decision().get("nature","")) == "", "fire material still converts to ordinary Sha")
		and play("pass") and reach(2,"dodge") and play("respond") and reach(7,"dodge")
		and check(k._equipment(7,"armor") == "renwang", "black normal Sha ignores real Renwang Shield on the third target")
		and play("pass") and reach(0,F.ASK,"refill_offer")):
		return false
	if not check(k._players[1].hp == hp_before[1]-1 and k._players[2].hp == hp_before[2]
		and k._players[7].hp == hp_before[7]-1 and k._players[3].hp == hp_before[3],
		"selected targets independently pass, Dodge, pass; unselected target unaffected"):
		return false
	return (play("b11_gu_pay") and reach(0,"play")
		and check(k._players[0].hp == hp_before[0]-1 and k._players[0].hand.size() == k._players[0].max_hp
			and materials.all(func(id: int) -> bool: return k._discard.count(id) == 1)
			and k._ordering.is_empty() and guli_options().is_empty(), "both hits grant one refill; all materials discarded once and no second activation")
		and k._native_105_skill_cast_rules() and strict(k._military_form_revision))


func singles(weapon: String, legacy: bool, tape_path := "") -> bool:
	if not start_case(weapon, legacy): return false
	var choices := guli_options()
	var row := offer(F.PLAY,-1,1)
	if not check(not row.is_empty() and not choices.is_empty()
		and choices.all(func(op: Dictionary) -> bool: return not op.has("targets"))
		and not submit(row.id + ":7").ok, "%s form=%s does not give extra targets" % [weapon,k._military_form_revision]):
		return false
	if not (check(submit(row.id).ok,"single-target use remains legal") and reach(1,"dodge") and play("respond")
		and check(decision().get("kind") == "play" and decision().get("actor") == 0
			and guli_options().is_empty(),"no hit means no refill prompt or extra cast")
		and (legacy or k._native_105_skill_cast_rules())
		and strict("native-military-forms-39" if legacy else k._military_form_revision)):
		return false
	if tape_path.is_empty(): return true
	if not tape_path.is_absolute_path() or FileAccess.file_exists(tape_path): return false
	var file := FileAccess.open(tape_path,FileAccess.WRITE)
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
		ok = singles("fangtian",true,record_legacy)
	else:
		var current := positive()
		var otherwise := singles("qinggang",false)
		var historic := singles("fangtian",true)
		ok = current and otherwise and historic
		if not verify_legacy.is_empty():
			var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(verify_legacy))
			ok = check(tape is Dictionary and tape.form_rules == "native-military-forms-39"
				and Replay.validate_replay(tape,true).ok,"independently captured main forms39 tape remains strict") and ok
	print("PC_GULI_105_" + ("LEGACY_" if not record_legacy.is_empty() else "RULES_") + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))
