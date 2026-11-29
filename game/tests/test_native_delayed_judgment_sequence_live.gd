extends "res://tests/test_native_hand_moves_and_cast_live.gd"
## Fixed real Army8 decisions on the production DemoMatch/MatchSession path.

var _proof: Array[Dictionary] = []


func _commit(state: Kernel, actor: int, d: Dictionary, id: String) -> bool:
	if actor != 0:
		return super._commit(state, actor, d, id)
	var accepted := _session.local_choice(d.request_id, d.revision, id)
	_session._timer.stop()
	return accepted


func _start_next_turn(state: Kernel) -> bool:
	if not _submit(state, 0, "end"):
		return false
	for i in 8:
		if state.view_for(0).decision.get("kind", "") not in ["discard", "discard_select"]:
			return true
		var d: Dictionary = state.view_for(0).decision
		var options: Array = d.options.filter(func(op: Dictionary) -> bool:
			return op.action in ["discard_confirm", "confirm_discard", "end", "discard", "discard_pick", "select"] and op.card != 1)
		if not _require(not options.is_empty(), "fixture can retain card 1 when ending"):
			return false
		var op: Dictionary = options[0]
		if not _commit(state, 0, d, op.id):
			return _require(false, "accepted turn-ending discard")
	return _require(false, "discard loop finished")


func _ledgers(state: Kernel, type: String) -> Array:
	return _events(state, func(event: Dictionary) -> bool:
		return event.kind in ["judge_begin", "judge_replaced", "judge"] and event.get("effect", event.get("card", "")) == type)


func _snap() -> Dictionary:
	var panel = _app._table._delay_panel
	var generic = _app._table._judge_panel
	if not is_instance_valid(panel):
		return {"generic": is_instance_valid(generic) and generic.visible, "panel": false}
	var face = panel.get("_revealed")
	var wipe = panel.get("_wipe")
	return {"generic": is_instance_valid(generic) and generic.visible,
		"panel": panel.visible, "outcome": panel._outcome, "subject": panel._card_face.get("type", ""),
		"bounds": [panel.position.x, panel.position.y, panel.size.x, panel.size.y],
		"card_size": [panel._judged.size.x, panel._judged.size.y],
		"caption": panel._caption.text,
		"face": int(face.id) if face is Dictionary and face.has("id") else -1,
		"face_visible": panel._judged.visible, "wipe": is_instance_valid(wipe),
		"progress": panel.get("_wipe_progress"), "mark": is_instance_valid(panel._effect) and panel._effect.visible,
		"waiting_mark": panel._mark_waiting}


func _replacement(type: String, replacement_is_safe: bool) -> void:
	var phase := "play" if type == "lebu" else "draw"
	var safe := "heart" if type == "lebu" else "club"
	var state := await _fixture(16, {0: ["spade", 6, type], 1: [safe if replacement_is_safe else "diamond", 9, "shan"],
		34: ["diamond" if replacement_is_safe else safe, 7, "sha"]})
	if state == null or not _to_play(state, 0) or not _submit(state, 0, "use", 0, 1) or not _start_next_turn(state):
		return
	if not _require(state.view_for(0).decision.get("kind", "") == "guicai", "real Guicai prompt for " + type):
		return
	var prior: Dictionary = state.view_for(0)
	var disclosed: Dictionary = prior.get("delayed_judgment", {}).get("revealed", {})
	var peer: Dictionary = state.view_for(3)
	var peer_face: Dictionary = peer.get("delayed_judgment", {}).get("revealed", {})
	await process_frame
	var pending := _snap()
	_require(disclosed.get("id") == 34 and peer_face == disclosed and peer.decision.is_empty(),
		type + " both views share only the public provisional face")
	_require(pending.panel and not pending.generic and pending.get("subject") == type
		and pending.get("face") == 34 and not pending.get("mark", false), type + " stays in the delayed panel with no premature result")
	var box: Array = pending.get("bounds", [])
	_require(box.size() == 4 and box[2] >= 375 and absf(box[0] + box[2] * 0.5 - _app._table.size.x * 0.5) < 3.0
		and pending.card_size[1] >= 95.0, type + " desktop card faces are centered and readable, not a 44px rail")
	var stem := type + ("-safe" if replacement_is_safe else "-effective")
	await _shot(stem + "-provisional")
	if not _submit(state, 0, "replace", 1, 1):
		return
	var after_submit := _snap()
	var chain := _ledgers(state, type)
	var final := _events(state, func(e: Dictionary) -> bool: return e.kind == "judge" and e.get("effect") == type)
	var skips := _events(state, func(e: Dictionary) -> bool:
		return e.kind == "phase_skipped" and e.actor == 1 and e.phase == phase)
	_require(chain.map(func(e: Dictionary) -> String: return e.kind) == ["judge_begin", "judge_replaced", "judge"]
		and final.size() == 1 and final[0].shown.id == 1 and final[0].effective != replacement_is_safe
		and skips.size() == int(not replacement_is_safe), type + " rules use only the committed new face")
	_require(after_submit.get("face") == 1 and after_submit.get("wipe", false)
		and after_submit.get("waiting_mark", false) and not after_submit.get("mark", false),
		type + " replacement animates before its committed mark")
	var between := {}
	var until := Time.get_ticks_msec() + 1200
	while Time.get_ticks_msec() < until:
		await process_frame
		var current := _snap()
		var progress: float = float(current.get("progress", 0.0)) if current.get("progress") != null else 0.0
		if current.get("wipe", false) and progress >= 0.15 and progress < 0.8:
			between = current
			await _shot(stem + "-retrial")
			break
		if current.get("mark", false):
			break
	_require(not between.is_empty() and not between.get("mark", false)
		and String(between.get("caption", "")).contains("判定中"), type + " intermediate fire wipe has no premature mark or result text")
	while Time.get_ticks_msec() < until and _snap().get("wipe", false):
		await process_frame
	var result := _snap()
	_require(result.get("mark", false) and result.get("face") == 1 and not result.generic and not result.get("wipe", false)
		and result.get("outcome") == ("no_effect" if replacement_is_safe else "skip"),
		type + " committed result mark follows completed wipe")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record(), true).ok,
		type + " zones and replay remain deterministic")
	await _shot(stem + "-result")
	_proof.append({"case": stem, "provisional": pending, "started": after_submit, "in_motion": between,
		"result": result, "event_order": chain.map(func(e: Dictionary) -> String: return e.kind)})


func _negation(type: String, restore: bool) -> void:
	var choices := {0: ["spade", 6, type], 1: ["spade", 11, "wuxie"], 34: ["diamond", 7, "sha"]}
	if restore:
		choices[4] = ["club", 12, "wuxie"]
	var state := await _fixture(15, choices)
	if state == null or not _to_play(state, 0) or not _submit(state, 0, "use", 0, 1) or not _start_next_turn(state):
		return
	await process_frame
	var pending := _snap()
	_require(pending.panel and pending.get("outcome") == "waiting" and not pending.get("face_visible", true)
		and not pending.get("mark", true) and _ledgers(state, type).size() == 1, "no predictive face or mark during Wuxie")
	for commands in 12:
		var actor := state.waiting_seat()
		if actor < 0:
			break
		var d: Dictionary = state.view_for(actor).decision
		if d.get("effect") != type or d.get("kind") == "play":
			break
		var respond := _find(state, actor, "respond", "wuxie")
		if respond.is_empty():
			respond = _find(state, actor, "respond")
		if not _choose(state, actor, respond if not respond.is_empty() else _find(state, actor, "pass"), "Wuxie parity"):
			return
	await process_frame
	var outcome := _snap()
	var flips := _events(state, func(e: Dictionary) -> bool: return e.kind == "judge" and e.get("effect") == type)
	var canceled := _events(state, func(e: Dictionary) -> bool: return e.kind == "nullified" and e.get("card") == type)
	_require(flips.size() == int(restore) and canceled.size() == int(not restore), "Wuxie parity gates the actual dealer flip")
	_require(outcome.get("mark", false) == restore and outcome.get("face_visible", false) == restore
		and outcome.get("outcome") == ("skip" if restore else "nullified") and not outcome.generic,
		"no final judgment asset on odd parity; normal verdict after even parity")
	var stem := type + ("-double-wuxie" if restore else "-nullified")
	await _shot(stem)
	_proof.append({"case": stem, "pending": pending, "result": outcome, "flips": flips.size()})


func _batch() -> void:
	var state := await _fixture(15, {0: ["heart", 6, "lebu"], 1: ["spade", 11, "bingliang"],
		34: ["spade", 7, "sha"], 35: ["club", 4, "sha"]})
	if state == null or not _to_play(state, 0) or not _submit(state, 0, "use", 0, 1) \
			or not _submit(state, 0, "use", 1, 1) or not _start_next_turn(state):
		return
	var flips := _events(state, func(e: Dictionary) -> bool: return e.kind == "judge")
	_require(flips.map(func(e: Dictionary) -> String: return e.effect) == ["bingliang", "lebu"],
		"one command publishes two actual results in last-placed-first order")
	await process_frame
	var first := _snap()
	_require(first.get("subject") == "bingliang" and first.get("face") == 34 and first.get("mark", false),
		"first result rendered instead of dropped")
	await _shot("batch-first")
	var until := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < until and _snap().get("subject") != "lebu":
		await process_frame
	var second := _snap()
	_require(second.get("subject") == "lebu" and second.get("face") == 35 and second.get("mark", false),
		"second result renders once after the first without blocking rule decisions")
	await _shot("batch-second")
	_proof.append({"case": "batch", "first": first, "second": second})


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _require(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() == "WASAPI"
			and DirAccess.dir_exists_absolute(_out) and "--isolated-prefs" in OS.get_cmdline_user_args(),
			"isolated real renderer and WASAPI"):
		quit(2)
		return
	root.size = Vector2i(1600, 900)
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	_app = Demo.instantiate() as App
	root.add_child(_app)
	_session = _app._session
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_app._rule_mode = Army.EIGHT
	await _replacement("lebu", true)
	await _replacement("bingliang", false)
	await _negation("lebu", false)
	await _negation("bingliang", true)
	await _batch()
	_require(_proof.size() == 5, "all five real-window branches reached their end")
	var out := FileAccess.open(_out.path_join("receipt.json"), FileAccess.WRITE)
	if out == null:
		quit(2)
		return
	out.store_string(JSON.stringify({"pass": not failed, "driver": AudioServer.get_driver_name(),
		"cases": _proof, "commands": route}, "  "))
	out.close()
	print("NATIVE_DELAYED_JUDGMENT_SEQUENCE cases=%d failed=%s" % [_proof.size(), failed])
	_session.stop()
	quit(int(failed))
