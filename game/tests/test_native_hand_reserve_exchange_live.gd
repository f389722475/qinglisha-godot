extends "res://tests/test_native_hand_moves_and_cast_live.gd"
## Native commands and actual table input. No injected zones or simulated audio.
const ReserveEdit := preload("res://content/pc_material_edit.gd")
const Shi113 := preload("res://rules/pc_native_shi_rules.gd")
const OLD := "native-military-forms-47"


func _click_at(at: Vector2) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = at
		click.global_position = at
		click.pressed = down
		root.push_input(click, true)
	await process_frame


func _hand_ids(state: Kernel, seat: int) -> Array:
	return state.view_for(seat).hand.map(func(card: Dictionary) -> int: return card.id)


func _open_yiji(owner: int) -> Kernel:
	var attacker := 1 if owner == 0 else 0
	var index := 4 * attacker
	var state := await _fixture(20, {index: ["club", 7, "sha"]}, owner)
	if state == null or not _to_play(state, attacker) or not _choose(state, attacker,
			_find(state, attacker, "use", "sha", index, owner), "Sha actually damages standard Guo Jia"):
		return null
	if not _require(state.view_for(owner).decision.get("effect") == "yiji", "standard Yiji opens after actual damage"):
		return null
	return state


func _reserve_deliveries(mode: String) -> void:
	var owner := 0 if mode in ["batch", "self", "decline"] else 1
	var target := 0 if mode in ["self", "incoming"] else 2
	var state := await _open_yiji(owner)
	if state == null:
		return
	await _settle_moves()
	var deck: int = state.view_for(owner).deck_count
	var before_hand := _hand_ids(state, owner)
	if mode == "decline":
		if not _submit(state, owner, "pass"):
			return
		_require(state.view_for(owner).deck_count == deck and _hand_ids(state, owner) == before_hand
			and _events(state, func(e: Dictionary) -> bool: return e.get("skill") == "yiji").is_empty(),
			"declining draws nothing and plays no skill")
		_moves.append({"case": "decline"})
		return
	if not _submit(state, owner, "invoke"):
		return
	var d: Dictionary = state.view_for(owner).decision
	var ids: Array = d.materials.map(func(face: Dictionary) -> int: return face.id)
	var all_ids: Array[int] = []
	all_ids.assign(ids)
	if not _require(ids.size() == 2 and state.view_for(owner).deck_count == deck - 2
			and _hand_ids(state, owner) == before_hand and d.pc_material_edit.max == 2
			and not d.pc_material_edit.can_cancel and 0 in d.pc_material_edit.targets,
			"two reserve faces, not hand/equipment; one target may be self"):
		return
	for seat in range(8):
		if seat != owner:
			_require(not state.view_for(seat).decision.has("materials") and not state.view_for(seat).decision.has("pc_material_edit"),
				"reserve projection not shared with seat %d" % seat)
	_require(not state.submit(owner, d.request_id, d.revision, "pass").ok
		and not state.submit(owner, d.request_id, d.revision, ReserveEdit.option_id([all_ids[0], all_ids[0]], target)).ok
		and not state.submit(owner, d.request_id, d.revision, ReserveEdit.option_id([before_hand[0]], target)).ok
		and not state.submit(owner, d.request_id, d.revision, ReserveEdit.option_id(all_ids, -1)).ok,
		"cannot abandon mandatory distribution, send duplicate, foreign material or missing target")
	var voice_path: String = _app._battle_audio.voice.stream.resource_path if _app._battle_audio.voice.stream != null else ""
	_require("SKILL_52_20_" in voice_path and _app._battle_audio.voice.playing, "retail Yiji voice starts on invoke")
	var peak := -200.0
	var sampling_until := Time.get_ticks_msec() + 800
	while peak <= -70.0 and Time.get_ticks_msec() < sampling_until:
		peak = maxf(peak, AudioServer.get_bus_peak_volume_left_db(_voice_meter, 0))
		await process_frame
	_require(peak > -70.0, "Yiji voice has PCM")
	var delivered := ids.duplicate()
	if mode == "self":
		delivered = [ids[1]]
	if owner == 0:
		var table := _app._table
		var ok: Button = table.find_child("ConfirmAction", true, false)
		if not _require(ok != null and ok.disabled, "native confirm starts disabled"):
			return
		var tile: Tile = table.find_child("Hand_%d" % int(ids[1] if mode == "self" else ids[0]), true, false)
		if not _require(tile != null and not tile.disabled and not tile._equipment, "reserve is a selectable plain card"):
			return
		await _click_at(tile.get_global_rect().get_center())
		if mode == "batch":
			tile = table.find_child("Hand_%d" % int(ids[1]), true, false)
			await _click_at(tile.get_global_rect().get_center())
		else:
			# A second click only unselects the card, not the pending offer.
			await _click_at(tile.get_global_rect().get_center())
			_require(table._skill_input.picked.is_empty() and state.view_for(owner).decision.request_id == d.request_id,
				"untoggle a material without a command")
			await _click_at(tile.get_global_rect().get_center())
		if not _require(table._skill_input.picked.size() == delivered.size(), "pointer selects physical IDs before issuing a command"):
			return
		var portrait: Control = table._layout_seats[target]
		await _click_at(portrait.get_global_rect().get_center())
		ok = table.find_child("ConfirmAction", true, false)
		if not _require(ok != null and not ok.disabled and table._skill_input.seat == target
				and _hand_ids(state, owner) == before_hand, "one portrait selected; draft is non-mutating"):
			return
		await _click_at(ok.get_global_rect().get_center())
	else:
		if not _commit(state, owner, d, ReserveEdit.option_id(all_ids, target)):
			_require(false, "remote authorized batch should commit")
			return
	var sends := _events(state, func(e: Dictionary) -> bool: return e.kind == "skill_given" and e.get("skill") == "yiji")
	if not _require(sends.size() == 1 and int(sends[0].amount) == delivered.size()
			and not sends[0].has("cards") and not sends[0].has("shown") and not sends[0].has("materials"),
			"exactly one accepted transfer, no card faces/IDs in public event"):
		return
	var seq := int(sends[0].seq)
	for seat in 8:
		var move := _move_for(state.view_for(seat), seq)
		_require(move.from == owner and move.to == target and int(move.amount) == delivered.size()
			and (move.get("own_ids") == delivered if seat in [owner, target] else not move.has("own_ids")),
			"only the two authorized endpoints have exact IDs")
	_require(delivered.all(func(id: int) -> bool: return id in _hand_ids(state, target))
		and not state.submit(owner, d.request_id, d.revision, ReserveEdit.option_id(all_ids, target)).ok,
		"receipt delivers once; stale command cannot duplicate")
	var node_name: String = ("OwnHandTransfer_" if target == 0 else ("OwnGive_" if owner == 0 else "HandTransferBack_")) + str(seq)
	var node: Node2D = _app._table._draw_motion.get_node_or_null(node_name)
	if not _require(node != null and node.get_child_count() == delivered.size(), "correct reserve flight: " + node_name):
		return
	var back_only := owner != 0 and target != 0
	var pos: Vector2 = node.position if back_only else node.get_child(0).position
	var moved := false
	for _frame in 6:
		await process_frame
		if not is_instance_valid(node): break
		var later: Vector2 = node.position if back_only else node.get_child(0).position
		if later.distance_to(pos) > 0.05:
			moved = true
			break
	_require(moved and node.get_children().all(func(n: Node) -> bool:
		return n is Sprite2D if back_only else n.get_child(0) is Tile), "multi-frame move keeps private perspective")
	await _shot("yiji-" + mode)
	if mode == "self":
		var remainder: Dictionary = state.view_for(owner).decision
		_require(remainder.materials.size() == 1 and int(remainder.materials[0].id) == ids[0],
			"one-card self allocation keeps only the other face in reserve")
		await _settle_moves()
		if not _submit(state, owner, "give", ids[0], 2):
			return
	var skills := _events(state, func(e: Dictionary) -> bool: return e.kind == "skill" and e.get("skill") == "yiji")
	_require(skills.size() == 1 and int(skills[0].seq) < seq and state.audit_zones().is_empty()
		and Replay.validate_replay(state.replay_record()).ok, "one skill announcement before delivery, all card zones and replay valid")
	_moves.append({"case": mode, "delivery": sends[0], "voice": voice_path, "voice_peak": peak, "moving": moved})


func _exchange(legacy: bool) -> void:
	var state := await _fixture(832, {}, 1, {0: 841})
	if state == null:
		return
	# Seat 0 is Shi Tian Feng; use the same actual initial cards and an accepted
	# command in 47 and 48. In form 47 the temporary empty hand queued Si Jian.
	if legacy:
		state._military_form_revision = OLD
	if not _to_play(state, 1):
		return
	await _settle_moves()
	var old_a := _hand_ids(state, 1)
	var old_b := _hand_ids(state, 0)
	if not _choose(state, 1, _find(state, 1, Shi113.PLAY, "", -9, 0, Shi113.KUANG), "commit real Kuangxiang"):
		return
	var swaps := _events(state, func(e: Dictionary) -> bool: return e.kind == "hand_swap")
	if not _require(swaps.size() == 1 and _hand_ids(state, 0) == old_a and _hand_ids(state, 1) == old_b,
			"one exchange event with both original hands committed"):
		return
	var seq := int(swaps[0].seq)
	for seat in 8:
		var legs: Array = _move_for(state.view_for(seat), seq).get("legs", [])
		_require(legs.size() == 2 and legs[0].from == 1 and legs[0].to == 0 and legs[0].amount == old_a.size()
			and legs[1].from == 0 and legs[1].to == 1 and legs[1].amount == old_b.size()
			and ((legs[0].get("own_ids") == old_a and legs[1].get("own_ids") == old_b) if seat in [0,1]
				else (not legs[0].has("own_ids") and not legs[1].has("own_ids"))),
			"both exact legs, no observer gains physical IDs")
	var false_si: bool = state.view_for(0).decision.get("effect") == "shi_sijian"
	_require(false_si == legacy, "only archived form 47 treats the intermediate buffer as empty")
	if not legacy:
		var manager: Node = _app._table._draw_motion
		var incoming: Node = manager.get_node_or_null("OwnHandTransfer_%d" % seq)
		var outgoing: Node = manager.get_node_or_null("OwnGive_%d" % seq)
		_require(incoming != null and outgoing != null and incoming.get_child_count() == old_a.size()
			and outgoing.get_child_count() == old_b.size(), "two simultaneous local flights, never a replacement snapshot")
		await _shot("kuangxiang-both-legs")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok,
		"separate replay verification for exchanged cards in variant " + state._military_form_revision)
	_moves.append({"case":"exchange", "legacy":legacy, "event":swaps[0], "false_si":false_si})


func _dimeng_observer() -> void:
	var state := await _fixture(49, {})
	if state == null or not _to_play(state, 0):
		return
	await _settle_moves()
	var first := _hand_ids(state, 1)
	var second := _hand_ids(state, 2)
	var option: Dictionary = {}
	for op: Dictionary in state.view_for(0).decision.options:
		if op.action == "pc_native_turn_skill" and op.skill == "dimeng" and op.target == 1 and op.second == 2:
			option = op
			break
	if not _choose(state, 0, option, "initiate native Dimeng as a nonparticipant"):
		return
	var swaps := _events(state, func(e: Dictionary) -> bool: return e.kind == "skill_exchange" and e.get("skill") == "dimeng")
	if not _require(swaps.size() == 1 and _hand_ids(state, 1) == second and _hand_ids(state, 2) == first,
			"Dimeng transfers both original hands in one event"):
		return
	var seq := int(swaps[0].seq)
	var legs: Array = _move_for(state.view_for(0), seq).get("legs", [])
	_require(legs.size() == 2 and legs.all(func(leg: Dictionary) -> bool: return not leg.has("own_ids")),
		"skill owner does not know either packet when not a recipient")
	var manager: Node = _app._table._draw_motion
	var out: Node2D = manager.get_node_or_null("HandTransferBack_%d_0" % seq)
	var incoming: Node2D = manager.get_node_or_null("HandTransferBack_%d_1" % seq)
	if not _require(out != null and incoming != null and out.get_child_count() == first.size()
		and incoming.get_child_count() == second.size(), "both hidden packets are separate real stages"):
		return
	var start_a := out.position
	var start_b := incoming.position
	var progressed := false
	for _i in 6:
		await process_frame
		if not is_instance_valid(out) or not is_instance_valid(incoming):
			break
		if out.position.distance_to(start_a) > 0.05 and incoming.position.distance_to(start_b) > 0.05:
			progressed = true
			break
	_require(progressed and (out.get_children() + incoming.get_children()).all(func(n: Node) -> bool: return n is Sprite2D),
		"two masked flights move simultaneously, no face can be mounted")
	await _shot("dimeng-observer-two-backs")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok,
		"observer exchange preserves zones and replay")
	_moves.append({"case":"dimeng_observer", "event": swaps[0], "moving": progressed})


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _require(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() == "WASAPI"
			and DirAccess.dir_exists_absolute(_out) and "--isolated-prefs" in OS.get_cmdline_user_args(),
			"real Windows renderer, WASAPI and isolated appdata"):
		quit(2)
		return
	root.size = Vector2i(1600, 900)
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("voice", 100)
	AudioServer.set_bus_mute(0, true)
	_app = Demo.instantiate() as App
	root.add_child(_app)
	AudioServer.add_bus()
	_voice_meter = AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(_voice_meter, "HandReserveVoice")
	_app._battle_audio.voice.bus = "HandReserveVoice"
	_session = _app._session
	_session.changed.connect(func(_view: Dictionary) -> void: _session._timer.stop.call_deferred())
	_app._rule_mode = Army.EIGHT
	for mode: String in ["decline", "batch", "self", "incoming", "observer"]:
		await _reserve_deliveries(mode)
	await _exchange(false)
	await _exchange(true)
	await _dimeng_observer()
	_require(_moves.size() == 8, "all eight real-window paths completed")
	var report := FileAccess.open(_out.path_join("reserve-exchange.json"), FileAccess.WRITE)
	if report == null:
		quit(2)
		return
	report.store_string(JSON.stringify({"checks_ok": not failed, "cases": _moves,
		"driver": AudioServer.get_driver_name(), "rendering": RenderingServer.get_current_rendering_driver_name()}, "  "))
	report.close()
	print("HAND_RESERVE_EXCHANGE_LIVE cases=%d failed=%s" % [_moves.size(), failed])
	_session.stop()
	quit(int(failed))
