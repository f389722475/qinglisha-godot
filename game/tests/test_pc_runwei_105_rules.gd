extends SceneTree
## Ordinary B5 military-8: 观微 grants a second play phase in the same turn.
## Only legal offered operations are submitted; no phase/skill state is injected.
const K := preload("res://rules/match_kernel.gd")
const H := preload("res://content/pc_hero_batch01.gd")
const M := preload("res://content/pc_military_identity.gd")
const Lu := preload("res://rules/pc_native_shi_luyusheng_rules.gd")
const Tempo := preload("res://rules/pc_native_sp_tempo_rules.gd")
const Replay := preload("res://rules/replay_codec.gd")

var match_: K


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, detail: String) -> bool:
	if ok:
		print("PASS ", detail)
	else:
		push_error("PC_RUNWEI_105: " + detail)
	return ok


func view() -> Dictionary:
	var seat := match_.waiting_seat()
	return match_.view_for(seat).decision if seat >= 0 else {}


func get_offer(action: String, fields: Dictionary = {}) -> Dictionary:
	for op: Dictionary in view().get("options", []):
		if op.action == action and fields.keys().all(func(key: String) -> bool: return op.get(key) == fields[key]):
			return op
	return {}


func choose(action: String, fields: Dictionary = {}) -> bool:
	var d := view()
	var op := get_offer(action, fields)
	return check(not op.is_empty() and match_.submit(d.actor, d.request_id, d.revision, op.id).ok,
		"legal %s %s" % [action, fields])


func reach_play() -> bool:
	for _n in 100:
		var d := view()
		if d.get("actor") == 0 and d.get("kind") == "play":
			return true
		if get_offer("pass").is_empty() or not match_.submit(d.actor, d.request_id, d.revision, get_offer("pass").id).ok:
			return check(false, "unexpected response before 势陆郁生 continues: %s" % [d])
	return check(false, "waiting-seat loop exceeded")


func reveal(amount: int) -> bool:
	return choose(Lu.PLAY) and check(view().get("stage") == "run_amount", "actual reveal-count stage") \
		and choose("reveal_count", {"amount": amount}) \
		and check(view().get("stage") == "run_award", "actual color/recipient stage")


func setup_and_first_play(first_target := 2) -> bool:
	match_ = K.new()
	var heroes := [840, 407, 4, 5, 7, 8, 9, 3].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id in 120:
		deck.append(["heart", id % 13 + 1, {0:"sha", 1:"wuzhong", 2:"guohe"}.get(id, "shan")])
	if not (check(match_.start_military_hero_batch(81, heroes[0], M.EIGHT,
			{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1), "real military-8 entry")
			and reach_play() and reveal(2) and choose("award_color", {"target": first_target, "red": true})):
		return false
	if not (check(get_offer(Lu.PLAY).is_empty(), "first use gives two cards; no second use at zero losses")
			and choose("use", {"card": 0, "target": 7}) and reach_play()
			and check(get_offer(Lu.PLAY).is_empty(), "one loss is below the first phase's threshold")
			and choose("use", {"card": 1}) and reach_play() and reveal(1)):
		return false
	return (check(get_offer("award_color", {"target": first_target}).is_empty(), "same-phase second use excludes its prior recipient")
		and choose("award_color", {"target": 3, "red": true})
		and check(get_offer(Lu.PLAY).is_empty(), "cannot start a third use in the same phase"))


func extra_play() -> bool:
	var turn := int(match_.view_for(0).turn)
	if not (choose("end") and check(view().get("kind") == Tempo.ASK and view().get("stage") == "guanwei_cost"
			and view().get("actor") == 1, "潘濬 actually offered 观微")
			and choose("sp_t_guanwei") and reach_play()):
		return false
	var phases: Array = match_.view_for(0).events.filter(func(event: Dictionary) -> bool:
		return event.kind == "phase" and event.actor == 0 and event.phase == "play")
	return check(match_.view_for(0).turn == turn and phases.size() == 2, "second play phase is in the same turn")


func strict(revision: String) -> bool:
	var record: Variant = JSON.parse_string(JSON.stringify(match_.replay_record()))
	return check(record is Dictionary and record.get("form_rules") == revision
		and Replay.validate_replay(record, true).ok and match_.audit_zones().is_empty(),
		"strict independent %s replay and zone accounting" % revision)


func new_phase() -> bool:
	if not (setup_and_first_play() and extra_play() and reveal(1)
			and check(not get_offer("award_color", {"target": 2}).is_empty(), "new phase first use permits an old recipient")
			and choose("award_color", {"target": 2, "red": true})
			and check(get_offer(Lu.PLAY).is_empty(), "new phase starts with its own zero-loss count")
			and choose("use", {"card": 2, "target": 7}) and choose("hidden") and reach_play() and reveal(1)):
		return false
	return (check(get_offer("award_color", {"target": 3}).is_empty(), "second use still excludes a recipient from the previous phase of this turn")
		and check(get_offer("award_color", {"target": 2}).is_empty(), "second use excludes the current phase's recipient too")
		and choose("award_color", {"target": 4, "red": true})
		and check(get_offer(Lu.PLAY).is_empty(), "second phase also caps at two uses")
		and match_._native_105_skill_cast_rules() and strict(match_._military_form_revision))


func own_material_events(kind: String, owner_field: String) -> Array:
	return match_.view_for(0).events.filter(func(event: Dictionary) -> bool:
		return event.kind == kind and event.actor == 0 and event.get(owner_field) == Lu.RUN)


func own_hand() -> Array:
	return match_.view_for(0).hand.map(func(face: Dictionary) -> int: return int(face.id))


func cleanup_boost() -> bool:
	if not setup_and_first_play(0):
		return false
	var gained := own_material_events("skill_gain", "skill")
	if not check(gained.size() == 1 and gained[0].materials.size() == 2, "first phase really awarded two self materials"):
		return false
	var original: Array = gained[0].materials.map(func(face: Dictionary) -> int: return int(face.id))
	var hand_before := own_hand()
	if not (check(original.all(func(id: int) -> bool: return hand_before.has(id)), "unspent first-phase materials remain in hand")
			and extra_play()):
		return false
	var hand_after := own_hand()
	var discarded := own_material_events("discard", "reason")
	if not (check(discarded.size() == 2 and original.all(func(id: int) -> bool: return not hand_after.has(id))
			and hand_before.filter(func(id: int) -> bool: return not original.has(id)).all(func(id: int) -> bool: return hand_after.has(id)),
			"first phase discarded only unused Runwei materials, not the other hand cards")
			and reveal(1) and choose("award_color", {"target": 0, "red": true})):
		return false
	var new_id := int(own_material_events("skill_gain", "skill").back().materials[0].id)
	return (check(own_hand().has(new_id), "second phase self-gain is independent") and choose("end")
		and check(own_material_events("discard", "reason").size() == 3 and not own_hand().has(new_id),
			"second phase discarded only its own new material, without repeating earlier discards")
		and match_._native_105_skill_cast_rules() and strict(match_._military_form_revision))


func legacy_save(path: String) -> bool:
	if not (path.is_absolute_path() and not FileAccess.file_exists(path)
			and setup_and_first_play() and extra_play()
			and check(get_offer(Lu.PLAY).is_empty(), "historical forms39 reproduces the missing extra phase offer")
			and choose("end") and strict("native-military-forms-39")):
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return check(false, "could not write the historical tape")
	file.store_string(JSON.stringify(match_.replay_record(), "  "))
	file.close()
	return true


func _run() -> void:
	var old := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--record-legacy="):
			var recorded := legacy_save(arg.trim_prefix("--record-legacy="))
			print("PC_RUNWEI_105_LEGACY_", "PASS" if recorded else "FAIL")
			quit(int(not recorded))
			return
		if arg.begins_with("--verify-legacy="):
			old = arg.trim_prefix("--verify-legacy=")
	var result := new_phase() and cleanup_boost()
	if not old.is_empty():
		var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(old))
		result = check(tape is Dictionary and tape.get("form_rules") == "native-military-forms-39"
			and Replay.validate_replay(tape, true).ok, "unmodified forms39 tape accepted by forms40") and result
	print("PC_RUNWEI_105_RULES_", "PASS" if result else "FAIL")
	quit(int(not result))
