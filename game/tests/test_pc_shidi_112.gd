extends SceneTree
## Live army-eight, including the original unmodified Forms46 receipts.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const M := preload("res://content/pc_military_identity.gd")
const R := preload("res://rules/replay_codec.gd")
const LEGACY := "native-military-forms-46"
const CURRENT := "native-military-forms-47"
const SHI := "star_shidi"

var k: K
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> bool:
	if ok:
		print("PASS ", message)
	else:
		failures += 1
		print("FAIL ", message)
	return ok


func decision() -> Dictionary:
	var seat := k.waiting_seat()
	return k.view_for(seat).decision if seat >= 0 else {}


func offer(action: String, fields := {}) -> Dictionary:
	for op: Dictionary in decision().get("options", []):
		if op.action == action and fields.keys().all(func(key: String) -> bool: return op.get(key) == fields[key]):
			return op
	return {}


func choose(action: String, fields := {}) -> bool:
	var d := decision()
	var op := offer(action, fields)
	return check(not op.is_empty() and k.submit(d.actor, d.request_id, d.revision, op.id).ok,
		"legal %s %s at seat %s (%s)" % [action, fields, d.get("actor"), d.get("kind")])


func reach(seat: int, kind: String) -> bool:
	for _step in 100:
		var d := decision()
		if d.get("actor") == seat and d.get("kind") == kind:
			return true
		var op := offer("end")
		if op.is_empty(): op = offer("pass")
		if op.is_empty(): op = offer("discard")
		if op.is_empty() or not k.submit(d.actor, d.request_id, d.revision, op.id).ok:
			break
	return check(false, "reach %s/%s, got %s/%s" % [seat, kind, decision().get("actor"), decision().get("kind")])


func start(ids: Array, rows: Dictionary, legacy := false) -> bool:
	k = K.new()
	k._military_form_revision = LEGACY if legacy else CURRENT
	var heroes := ids.map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 120:
		var row: Array = rows.get(id, ["diamond", "shan"])
		deck.append([row[0], id % 13 + 1, row[1]] + row.slice(2))
	return check(k.start_military_hero_batch(112610, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1), "real army-eight")


func events(kind: String, skill := "") -> Array:
	return k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == kind and (skill.is_empty() or e.get("skill", e.get("skill_form")) == skill))


func strict(expected: String) -> bool:
	var tape: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(tape.get("form_rules") == expected and R.validate_replay(tape, true).ok
		and k.audit_zones().is_empty(), "strict %s replay and physical zone audit" % expected)


func spear_case(yin: bool, suits: Array, blocked: bool, legacy := false, hongyan := false) -> bool:
	var source := int(yin)
	var target := 1 - source
	var first := source * 4
	var rows := {
		first: ["club", "zhangba"],
		first + 1: [suits[0], "shan"],
		first + 2: [suits[1], "shan"],
	}
	if hongyan: rows[0] = ["spade", "renwang"]
	if not (start([610, 30 if hongyan else 3, 9, 10, 14, 19, 25, 26], rows, legacy) and reach(0, "play")
		and (not hongyan or choose("use", {"card": 0, "effective": "renwang"}))
		and (not yin or (choose("end") and reach(1, "play")))
		and check(k.view_for(0).players[0].get("shidi") == ("阴" if yin else "阳"),
			"regular phase progression selects the correct 势敌 side")
		and choose("use", {"card": first}) and choose("spear")
		and choose("select", {"card": first + 1}) and choose("select", {"card": first + 2})):
		return false
	var before := int(k._players[target].hp)
	var triggers := events("skill", SHI).size()
	var title := "%s %s %s" % [("阴/受杀" if yin else "阳/出杀"), suits, ("legacy" if legacy else "default")]
	if not choose("aim", {"target": target}):
		return false
	var shown: Array = events("use").back().get("materials", [])
	var effective := ["club", "heart"] if hongyan else suits
	if not check(shown.map(func(face: Dictionary) -> int: return int(face.id)) == [first + 1, first + 2]
		and shown.map(func(face: Dictionary) -> String: return face.suit) == effective
		and (not hongyan or shown[1].get("printed_suit") == "spade"),
		title + " uses exactly the two declared physical suits"):
		return false
	var has_dodge: bool = (decision().get("kind") == "dodge" and decision().get("actor") == target
		and not offer("respond").is_empty())
	if not check(has_dodge != blocked, title + (" must suppress a real Dodge" if blocked else " must offer a real Dodge")):
		return false
	if has_dodge and not choose("respond"):
		return false
	return check(k._players[target].hp == before - int(blocked)
		and events("skill", SHI).size() == triggers + int(blocked)
		and k._discard.count(first + 1) == 1 and k._discard.count(first + 2) == 1,
		title + (" passes mixed-color Sha through 仁王盾" if hongyan else " has exact HP, skill and material settlement")
		) and strict(LEGACY if legacy else CURRENT)


func material_free() -> bool:
	if not (start([610, 413, 9, 10, 14, 19, 25, 26], {4: ["club", "guding"]}) and reach(0, "play")
		and choose("end") and reach(1, "play") and choose("use", {"card": 4, "effective": "guding"})):
		return false
	var triggers := events("skill", SHI).size()
	var before: int = k._players[0].hp
	return (choose("pc_native_sp_tactics_play", {"skill": "sp_weijing", "target": 0})
		and check(events("use").back().get("virtual") and events("use").back().get("materials", [1]).is_empty()
			and decision().get("kind") == "dodge" and decision().get("actor") == 0, "material-free 卫境 Sha offers a real Dodge")
		and choose("respond") and check(k._players[0].hp == before and events("skill", SHI).size() == triggers,
			"material-free Sha neither triggers 势敌 nor deals damage after Dodge") and strict(CURRENT))


func save(path: String) -> bool:
	if not path.is_absolute_path() or FileAccess.file_exists(path): return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(k.replay_record(), "  "))
	file.close()
	return true


func _run() -> void:
	var legacy_output := ""
	var legacy_input := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="): legacy_output = arg.trim_prefix("--record-legacy=")
		if arg.begins_with("--verify-legacy="): legacy_input = arg.trim_prefix("--verify-legacy=")
	var passing := true
	for yin: bool in [false, true]:
		var mixed := ["club", "heart"] if yin else ["heart", "club"]
		var name := "yin-forms46.json" if yin else "yang-forms46.json"
		if not legacy_output.is_empty():
			passing = (spear_case(yin, mixed, false, true) and save(legacy_output.path_join(name))) and passing
		else:
			passing = spear_case(yin, mixed, true) and passing
			passing = spear_case(yin, ["spade", "club"] if yin else ["heart", "diamond"], false) and passing
			if not legacy_input.is_empty():
				var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(legacy_input.path_join(name)))
				passing = check(tape is Dictionary and tape.get("form_rules") == LEGACY and R.validate_replay(tape, true).ok,
					"literal pre-fix tape remains strict: " + name) and passing
	if legacy_output.is_empty():
		passing = spear_case(true, ["club", "spade"], true, false, true) and passing
		passing = material_free() and passing
	print("PC_SHIDI_112_", "LEGACY_" if not legacy_output.is_empty() else "RULES_", "PASS" if passing else "FAIL")
	quit(int(not passing or failures > 0))
