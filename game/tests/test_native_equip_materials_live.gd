extends "res://tests/test_native_hand_moves_and_cast_live.gd"
## Exercises the same input, selectors, timeline and WASAPI as the real demo.
const CostEdit := preload("res://content/pc_material_edit.gd")
var _cases: Array[Dictionary] = []


func _tap(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = at
		mouse.global_position = at
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = pressed
		root.push_input(mouse, true)
	await process_frame


func _hand(id: int) -> Control:
	return _app._table._row.get_node_or_null("Hand_%d" % id) as Control


func _action(key: String) -> Button:
	return _app._table._flow.get_node_or_null(key) as Button


func _take_action(key: String) -> bool:
	var button := _action(key)
	if not _require(button != null and not button.disabled, "active source button " + key):
		return false
	await _tap(button)
	return true


func _draft(state: Kernel, kind: String, ids: Array[int]) -> Dictionary:
	var d: Dictionary = state.view_for(0).decision
	var spec: Dictionary = d.get("pc_material_edit", {})
	if not _require(d.kind == kind and spec.get("min") == 2 and spec.get("max") == 2
			and ids.all(func(id: int) -> bool: return id in spec.cards), kind + " private grouped draft"):
		return {}
	_require(_app._table._skill_input.mode == "material_edit"
		and not state.view_for(1).decision.has("pc_material_edit"), kind + " live edit, no opponent private projection")
	var before := state.fingerprint()
	var n := state._commands.size()
	var one: Array[int] = [ids[0]]
	var repeated: Array[int] = [ids[0], ids[0]]
	for illegal: Array[int] in [one, repeated]:
		_require(not state.submit(0, int(d.request_id), int(d.revision), CostEdit.option_id(illegal, -1)).ok, "reject illegal CostEdit receipt")
	_require(state.fingerprint() == before and state._commands.size() == n, "invalid receipt has no side effects")
	return d


func _selected(state: Kernel, d: Dictionary, before: String, count: int, ids: Array[int]) -> void:
	_require(state.fingerprint() == before and state._commands.size() == count
		and state.view_for(0).decision.request_id == d.request_id and _app._table._skill_input.picked == ids,
		"local selection " + str(ids) + " retains the authoritative request and clock")


func _replay(state: Kernel, kind: String) -> void:
	var r := state.replay_record()
	var check := Replay.validate_replay(r)
	_require(r.form_rules == Kernel.NATIVE_115_EQUIP_MATERIAL_RULES and check.ok and state.audit_zones().is_empty(),
		kind + " deterministic revisioned replay and preserved card zones")
	var path := _out.path_join(kind + ".replay.json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(r))


func _axe_group(commit: bool) -> void:
	var state := await _fixture(5, {0: ["diamond", 5, "guanshi"], 1: ["spade", 7, "sha"],
		2: ["club", 2, "bagua"], 3: ["heart", 4, "tao"], 6: ["heart", 2, "shan"]})
	if state == null or not _to_play(state, 0) or not _submit(state, 0, "use", 0) or not _submit(state, 0, "use", 2):
		return
	await _settle_moves()
	if not _submit(state, 0, "use", 1, 1) or not _submit(state, 1, "respond", 6):
		return
	await _settle_moves()
	var d := _draft(state, "axe_pay", [2, 3])
	if d.is_empty():
		return
	_require(0 not in d.pc_material_edit.cards, "Axe cannot pay for itself")
	var gear = _app._table._layout_seats[0].equipment
	var armor: Button = gear._buttons[1]
	_require(not armor.disabled and gear._buttons[0].disabled, "real equipment slots advertise armor but not the Axe")
	var n := state._commands.size()
	var before := state.fingerprint()
	await _tap(_hand(3))
	_selected(state, d, before, n, [3])
	_require(_action("ConfirmAction").disabled, "one Axe CostEdit cannot commit")
	await _tap(armor)
	_selected(state, d, before, n, [3, 2])
	_require(not _action("ConfirmAction").disabled and not _active("guanshi"), "two Axe materials are ready but silent")
	await _tap(_hand(3))
	_selected(state, d, before, n, [2])
	_require(_action("ConfirmAction").disabled, "deselect one Axe CostEdit")
	await _tap(_hand(3))
	_selected(state, d, before, n, [2, 3])
	if commit:
		await _shot("axe-ready")
	var key := "ConfirmAction" if commit else "SkillCancel"
	if not await _take_action(key):
		return
	var uses := _weapon_triggers("guanshi", state)
	var payments := _discarded_for("guanshi", state)
	var hits := _events(state, func(e: Dictionary) -> bool: return e.kind == "damage" and int(e.target) == 1)
	_require(state._commands.size() == n + 1 and uses.size() == int(commit)
		and payments.size() == int(commit) * 2 and hits.size() == int(commit), "Axe one receipt commits the pair and original damage, cancel commits neither")
	var tag := "axe-group" if commit else "axe-cancel"
	if commit and uses.size() == 1 and payments.size() == 2 and hits.size() == 1:
		_require(uses[0].seq < payments[0].seq and payments[0].seq < payments[1].seq and payments[1].seq < hits[0].seq,
			"Axe skill precedes both discards before damage")
		await _verify_av("guanshi", 0, tag)
	else:
		_require(not _active("guanshi") and int(state.view_for(0).players[0].armor.id) == 2
			and state._players[0].hand.has(3), "cancel leaves both materials, no equipment sound or effect")
	_replay(state, tag)
	_cases.append({"case": tag, "skill": uses, "payments": payments, "damage": hits, "wire": state._commands.back().option})


func _spear_group(reply: bool) -> void:
	var state := await _fixture(5, {
		0: ["spade", 12, "zhangba"], 1: ["heart", 4, "tao"], 2: ["diamond", 9, "jiu"], 4: ["spade", 7, "nanman"],
	})
	if state == null or not _to_play(state, 0) or not _submit(state, 0, "use", 0):
		return
	await _settle_moves()
	if reply:
		if not _to_play(state, 1) or not _choose(state, 1, _find(state, 1, "use", "nanman", 4, 1), "legal Nanman prompts Spear"):
			return
		for _i in 40:
			var actor := state.waiting_seat()
			if not _require(actor >= 0, "area attack reaches real response"):
				return
			if actor == 0 and state.view_for(actor).decision.kind == "aoe_sha":
				break
			if not _choose(state, actor, _find(state, actor, "pass"), "decline unrelated area response"):
				return
	var opener: Dictionary = {}
	for op: Dictionary in state.view_for(0).decision.options:
		if op.skill == "zhangba" and op.card < 0:
			opener = op
			break
	if not _choose(state, 0, opener, "open Spear selection"):
		return
	await _settle_moves()
	var d := _draft(state, "spear_pay", [1, 2])
	if d.is_empty():
		return
	_require((d.pc_material_edit.targets.is_empty() if reply else 1 in d.pc_material_edit.targets)
		and 0 not in d.pc_material_edit.cards, "weapon excluded; live active target is projected, a response does not select seats")
	var before := state.fingerprint()
	var n := state._commands.size()
	await _tap(_hand(1))
	_selected(state, d, before, n, [1])
	_require(_action("ConfirmAction").disabled, "one Spear CostEdit cannot commit")
	await _tap(_hand(2))
	_selected(state, d, before, n, [1, 2])
	_require(_action("ConfirmAction").disabled == not reply and not _active("zhangba"), "Spear draft is silent and active play requires target")
	if not reply:
		var target: Control = _app._table._layout_seats[1]
		await _tap(target)
		_require(_app._table._skill_input.seat == 1, "actual legal portrait click attaches target")
		await _tap(_hand(2))
		_selected(state, d, before, n, [1])
		_require(_action("ConfirmAction").disabled and _app._table._skill_input.seat < 0, "undo invalidates active target and confirmation")
		await _tap(_hand(2))
		await _tap(target)
		_selected(state, d, before, n, [1, 2])
	var tag := "spear-response-group" if reply else "spear-play-group"
	await _shot(tag + "-ready")
	if not await _take_action("ConfirmAction"):
		return
	var equips := _weapon_triggers("zhangba", state)
	var cards := _events(state, func(e: Dictionary) -> bool:
		return e.kind == ("respond" if reply else "use") and int(e.actor) == 0 and e.get("card") == "sha")
	_require(state._commands.size() == n + 1 and equips.size() == 1 and cards.size() == 1,
		tag + " single confirmation emits one equipment activation and one actual card")
	if cards.size() == 1 and equips.size() == 1:
		_require(equips[0].seq < cards[0].seq and cards[0].materials.size() == 2 and int(cards[0].target) == 1,
			tag + " preserves exact response/use sequence and materials")
		await _verify_av("zhangba", 0, tag)
	_replay(state, tag)
	_cases.append({"case": tag, "skill": equips, "cards": cards, "wire": state._commands.back().option})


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
	var prefs := Prefs.live()
	prefs.choose_motion("full")
	prefs.choose_audio_level("music", 0)
	prefs.choose_audio_level("voice", 100)
	prefs.choose_audio_level("effects", 100)
	AudioServer.set_bus_mute(0, true)
	AudioServer.add_bus()
	_meter = AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(_meter, "EquipTriggerMeter")
	_app = Demo.instantiate() as App
	root.add_child(_app)
	_app._battle_audio.child_entered_tree.connect(func(node: Node) -> void:
		if node is AudioStreamPlayer and String(node.name).begins_with("EquipTrigger_"):
			node.bus = "EquipTriggerMeter")
	_session = _app._session
	_session.changed.connect(func(_view: Dictionary) -> void: _session._timer.stop.call_deferred())
	_app._rule_mode = Army.EIGHT
	await _axe_group(true)
	await _axe_group(false)
	await _spear_group(false)
	await _spear_group(true)
	_require(_cases.size() == 4 and _av.size() == 3, "4 native requests, 3 real equipment presentation runs")
	var report := FileAccess.open(_out.path_join("receipt.json"), FileAccess.WRITE)
	if report != null:
		report.store_string(JSON.stringify({"checks_ok": not failed, "cases": _cases, "driver": AudioServer.get_driver_name(), "av": _av}, "\t"))
	else:
		failed = true
	print("EQUIP MATERIALS ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)

