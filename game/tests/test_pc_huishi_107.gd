extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Real judgment actions under a deterministic military-eight opening.
const Awake := preload("res://rules/pc_native_divine_awakening_rules.gd")
const Inputs := preload("res://presentation/original_pc/table/native_skill_input.gd")
const AI := preload("res://rules/identity_ai.gd")
const OLD := "native-military-forms-41"
const NEW := "native-military-forms-42"


func _run() -> void:
	var proof := ""
	var record := false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--proof-dir="): proof = arg.trim_prefix("--proof-dir=")
		if arg == "--record": record = true
	var ok := false
	if proof.is_absolute_path():
		var old := proof.path_join("legacy-forms41.json")
		ok = baseline(old) if record else verify_old(old) and keep_after_stop() and cancel_and_give()
	print(("PC_HUISHI_107_BASELINE_" if record else "PC_HUISHI_107_RULES_") + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures > 0))


func start_judgment() -> bool:
	k = K.new()
	var heroes := [220,3,4,5,7,8,9,10].map(func(id: int) -> String: return H.key(id))
	var deck: Array = []
	for id: int in 120:
		deck.append(["club" if id == 35 else "heart", id % 13 + 1,"shan"])
	return (check(k.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"roles":M.roles(M.EIGHT),"heroes":heroes,"deck":deck}, H.REVISION_B5_V1), "real military-eight")
		and reach(0,"play") and play(Awake.PLAY))


func strict(revision: String) -> bool:
	var old: Variant = JSON.parse_string(JSON.stringify(k.replay_record()))
	return check(old is Dictionary and old.form_rules == revision and REPLAY.validate_replay(old,true).ok
		and k.audit_zones().is_empty(), "strict replay and physical-card zones: " + revision)


func material_ids() -> Array:
	return decision().get("materials",[]).map(func(face: Dictionary) -> int: return int(face.id))


func own_ids(seat: int) -> Array:
	return k.view_for(seat).hand.map(func(face: Dictionary) -> int: return int(face.id))


func baseline(path: String) -> bool:
	if not (not FileAccess.file_exists(path) and start_judgment()
		and decision().get("stage") == "huishi_again" and play("pass")
		and decision().get("stage") == "huishi_gift"):
		return false
	var ids := material_ids()
	if not (check(ids.size() == 1, "old version holds one legitimate judgment")
		and play("pass") and check(k._discard.has(ids[0]) and ids[0] not in own_ids(0),
			"old cancel silently discarded the judgment") and strict(OLD)):
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(k.replay_record(), "  "))
	file.close()
	return true


func verify_old(path: String) -> bool:
	var tape: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return check(tape is Dictionary and tape.form_rules == OLD and REPLAY.validate_replay(tape,true).ok,
		"natural forms41 cancellation tape is still exact")


func keep_after_stop() -> bool:
	if not (start_judgment() and decision().get("stage") == "huishi_again" and play("pass")):
		return false
	var d := decision()
	var ids := material_ids()
	var keep := offer("huishi_keep",-1,0)
	if not check(d.get("stage") == "huishi_reward" and d.get("pc_labeled_options",false)
			and ids == [34] and not keep.is_empty() and not offer("huishi_choose_gift").is_empty()
			and offer("pass").is_empty() and k.view_for(2).decision.is_empty(),
		"stop judging offers explicit keep or gift, not discard"): return false
	var count: int = k.replay_record().commands.size()
	var ai := AI.pick(k.view_for(0))
	if not check(d.options.any(func(op: Dictionary) -> bool: return op.id == ai.id), "AI chooses one of the real reward branches"):
		return false
	host = Session.new()
	root.add_child(host)
	host._begin_live(k,M.EIGHT)
	host._timer.stop()
	var accepted := host.local_choice(d.request_id,d.revision,keep.id)
	host._timer.stop()
	host.stop()
	host.queue_free()
	return check(accepted and k.replay_record().commands.size() == count + 1 and ids[0] in own_ids(0)
		and ids[0] not in k._discard and decision().kind == "play",
		"keep resolves directly to the owner with one real MatchSession receipt") and strict(NEW)


func cancel_and_give() -> bool:
	if not (start_judgment() and play("huishi_more") and play("huishi_more")):
		return false
	var cards := material_ids()
	var hand_before := own_ids(0)
	var discard := k._discard.duplicate()
	var limit := int(k._players[0].max_hp)
	if not check(decision().get("stage") == "huishi_reward" and cards == [34,35,36],
		"repeated heart stops, preserving the three physical judgments"):
		return false
	if not play("huishi_choose_gift"): return false
	var pending := decision()
	var rail: Array = k.view_for(0).players[0].native_skill_buttons
	var plan := Inputs.forced_portraits(pending,rail)
	if not check(pending.get("stage") == "huishi_gift" and not plan.is_empty()
			and plan.ops.any(func(op: Dictionary) -> bool: return op.target == 2),
		"existing portrait controller sees the legal recipients, via the real rail"): return false
	var option := offer("huishi_target",-1,2)
	if not (play("pass") and check(decision().get("stage") == "huishi_reward"
			and material_ids() == cards and own_ids(0) == hand_before and k._discard == discard
			and k._players[0].max_hp == limit
			and not k.submit(0,pending.request_id,pending.revision,option.id).ok,
			"recipient cancel returns without moving cards/HP or accepting old receipts")
		and play("huishi_choose_gift") and play("huishi_target",-1,2)):
		return false
	return check(cards.all(func(id: int) -> bool: return id in own_ids(2) and id not in own_ids(0))
		and decision().kind == "play",
		"one legal recipient receives the exact judged cards after reselecting") and strict(NEW)
