extends "res://tests/test_native_skill_material_openers.gd"
const Edit := preload("res://content/pc_material_edit.gd")
const Replay := preload("res://rules/replay_codec.gd")
# [legacy material action, legacy finish action(s)] from the real rule frames.
const LEGACY := {
	41: ["select", []], 438: ["select", []], 694: ["select", ["commit"]],
	105: ["sp_ex_one", ["sp_ex_peer"]], 365: ["sp_ex_multi", ["sp_ex_many_done", "sp_ex_peer"]],
	370: ["sp_ex_one", ["sp_ex_peer"]], 455: ["sp_ex_multi", ["sp_ex_many_done"]],
	119: ["sp_j_zhou_id", ["sp_j_zhou_peer"]], 126: ["sp_fen_bill", []],
	484: ["sp_leg_wy_id", ["sp_leg_peer"]], 660: ["select", ["finish"]],
	329: ["yj4_cost", []], 600: ["yj4_cost", []], 156: ["yj4_cost", ["yj4_target"]],
	184: ["yj4_contest_top", ["yj4_contest_mie"]], 170: ["yj4_gong_cost", []],
	755: ["sp4_rec_pick", ["sp4_rec_give"]],
	578: ["sp4_po_give", ["sp4_po_peer"]],
	380: ["yj4_des_show", ["yj4_des_peer"]],
}
const LIVE_CASES := [41, 365, 370, 455, 170]


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	var live := not _out.is_empty()
	if not _check("--isolated-prefs" in args and (not live or (_out.is_absolute_path()
			and DisplayServer.get_name() == "Windows")), "isolated prefs and absolute Windows capture directory"):
		quit(2)
		return
	_check(LEGACY.size() == CASES.size(), "full cohort matrix")
	var passed := 0
	for id: int in LIVE_CASES if live else CASES.keys():
		var errors := _errors.size()
		if live:
			await _live_edit(id)
		else:
			_rule_edit(id)
		passed += int(_errors.size() == errors)
	print("NATIVE_MATERIAL_EDIT ", "PASS" if _errors.is_empty() else "FAIL", " ", passed, "/",
		LIVE_CASES.size() if live else CASES.size(), " ", "Windows actual inputs" if live else "seed-27 legacy and atomic commit equivalence")
	quit(int(not _errors.is_empty()))


func _kernel(id: int, equipped: bool) -> K:
	var k := K.new()
	var hs := [id, 1, 2, 3, 4, 5, 7, 9].map(func(n: int) -> String: return R.key(n))
	var opts := {"heroes": hs, "roles": A.roles(A.EIGHT)}
	if equipped:
		var deck := []
		var faces := [["club", 1, "zhuge"], ["spade", 5, "sha"], ["club", 8, "sha"], ["heart", 3, "tao"]]
		for i in 96:
			deck.append(faces[i % faces.size()].duplicate())
		opts.deck = deck
	if not _check(k.start_military_hero_batch(SEED, hs[0], A.EIGHT, opts, R.REVISION_B5_V1), "%d real military fixture" % id):
		return null
	for _n in 160:
		var seat := k.waiting_seat()
		if seat < 0:
			break
		var v := k.view_for(seat)
		var d: Dictionary = v.decision
		if seat == 0 and d.kind == "play":
			break
		var pick := AI.pick(v)
		if pick.is_empty() or not k.submit(seat, d.request_id, d.revision, pick.id).ok:
			break
	if not _check(k.view_for(0).decision.get("kind") == "play", "%d local play available" % id):
		return null
	if equipped:
		if not _engine_pick(k, "use", 0, 0) or not _check(int(k._players[0].weapon) == 0, "%d weapon equipped by legal play" % id):
			return null
	return k


func _engine_pick(k: K, action: String, card := -1, seat := -1, key := "") -> bool:
	var d: Dictionary = k.view_for(0).decision
	for op: Dictionary in d.get("options", []):
		if op.action == action and int(op.card) == card and int(op.target) == seat and (key.is_empty() or op.skill == key):
			return _check(k.submit(0, d.request_id, d.revision, op.id).ok, "accepted " + op.id)
	return _check(false, "missing legacy %s/%d/%d in %s" % [action, card, seat, d.get("stage", d.get("kind", ""))])


func _open_skill(k: K, id: int) -> bool:
	var row: Array = Contracts.MATERIAL_OPENERS[CASES[id]]
	return _engine_pick(k, row[0], -1, -1, row[1])


func _physical(k: K) -> Array:
	return [k._players.duplicate(true), k._deck.duplicate(), k._discard.duplicate(),
		k._ordering.duplicate(), k.view_for(0).events.duplicate(true), k._rng.state]


func _valid_cards(spec: Dictionary, first := -1, want := 1) -> Array[int]:
	var group: Array[int] = []
	var seat: int = spec.targets.front() if not spec.targets.is_empty() else -1
	if first >= 0 and Edit.can_add(spec, group, first):
		group.append(first)
	for id: int in spec.cards:
		if group.size() >= want and Edit.can_submit(spec, group, seat):
			break
		if id not in group and Edit.can_add(spec, group, id):
			group.append(id)
	return group


func _rule_edit(id: int) -> void:
	# Exercise both a real equipment slot and a hand card through the same protocol.
	var equipped := id in [455, 170]
	var old := _kernel(id, equipped)
	var next := _kernel(id, equipped)
	if old == null or next == null or not _open_skill(old, id) or not _open_skill(next, id):
		return
	var d: Dictionary = next.view_for(0).decision
	var spec: Dictionary = d.get("pc_material_edit", {})
	if not _check(not spec.is_empty() and next.view_for(1).decision.is_empty() and not next._choice.has("pc_material_edit"),
		"%d picker private and outside replay fingerprint" % id):
		return
	var before := _physical(next)
	var before_hash := next.fingerprint()
	var chosen := _valid_cards(spec, 0 if equipped else -1, 2 if id == 455 else 1)
	var seat: int = spec.targets.front() if not spec.targets.is_empty() else -1
	if not _check(Edit.can_submit(spec, chosen, seat) and (not equipped or 0 in chosen), "%d valid exact material selection" % id):
		return
	var duplicate: Array[int] = [chosen[0], chosen[0]]
	var forged_card: Array[int] = [999]
	var wire := Edit.option_id(chosen, seat)
	for bad: String in [Edit.option_id(duplicate, seat), Edit.option_id(forged_card, seat),
			Edit.option_id(chosen, 99), wire + ",", wire + ":1"]:
		_check(not next.submit(0, d.request_id, d.revision, bad).ok, "%d reject forged selection: %s" % [id, bad])
	_check(not next.submit(0, int(d.request_id) + 1, d.revision, wire).ok
		and not next.submit(1, d.request_id, d.revision, wire).ok and next.fingerprint() == before_hash and before == _physical(next),
		"%d stale, wrong actor and invalid payload never spend cards" % id)
	var legacy: Array = LEGACY[id]
	for card: int in chosen:
		if not _engine_pick(old, legacy[0], card):
			return
	for final: String in legacy[1]:
		if not _engine_pick(old, final, -1, seat if final in ["sp_ex_peer", "sp_j_zhou_peer", "sp_leg_peer", "yj4_target", "yj4_des_peer", "yj4_contest_mie", "sp4_rec_give", "sp4_po_peer"] else -1):
			# 奋迅's legacy target option binds its already staged card ID.
			return
	if id == 126 and not _engine_pick(old, "sp_fen_peer", chosen[0], seat):
		return
	if not _check(next.submit(0, d.request_id, d.revision, wire).ok, "%d group command accepted" % id):
		return
	_check(_physical(old) == _physical(next), "%d same actual cards, HP, public events and RNG after commit" % id)
	var old_d: Dictionary = old.view_for(0).decision
	var next_d: Dictionary = next.view_for(0).decision
	_check(old_d.get("kind", "") == next_d.get("kind", "") and old.waiting_seat() == next.waiting_seat()
		and old_d.get("options", []) == next_d.get("options", []), "%d same successor options and owner" % id)
	var staged_record: Dictionary = JSON.parse_string(JSON.stringify(old.replay_record()))
	var grouped_record: Dictionary = JSON.parse_string(JSON.stringify(next.replay_record()))
	_check(Replay.validate_replay(staged_record, true).ok and Replay.validate_replay(grouped_record, true).ok,
		"%d both legacy staged and atomic command record round-trip" % id)
	var canceled := _kernel(id, equipped)
	if canceled != null and _open_skill(canceled, id):
		_check(_engine_pick(canceled, "pass") and canceled.view_for(0).decision.get("kind") == "play"
			and _physical(canceled) == before, "%d cancel safe without committing" % id)
	print("MATERIAL_RULE ", id, " id=", chosen, " target=", seat, " ", next_d.get("kind", ""))


func _live_edit(id: int) -> void:
	var k := _kernel(id, id in [455, 170])
	if k == null:
		return
	var before := _physical(k)
	var v := k.view_for(0)
	var row: Array = Contracts.MATERIAL_OPENERS[CASES[id]]
	var rail: Array = v.players[0].native_skill_buttons
	var index := -1
	for i in rail.size():
		if rail[i].key == row[1]:
			index = i
			break
	if not _check(index >= 0, "%d rail button" % id):
		return
	var table = Board.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host := Session.new()
	host.local_pc_play_seconds = Session.DEMO_PLAY_SECONDS
	root.add_child(host)
	host.changed.connect(table.apply_view)
	_submitted = 0
	_rejected = 0
	table.choice_requested.connect(func(request: int, revision: int, key: String) -> void:
		_submitted += 1
		if not host.local_choice(request, revision, key):
			_rejected += 1)
	host._begin_live(k, A.EIGHT)
	await create_timer(2.5).timeout
	await _press(table._standard_skills[index])
	var d: Dictionary = k.view_for(0).decision
	var spec: Dictionary = d.get("pc_material_edit", {})
	if _check(not spec.is_empty() and table._flow.get_child_count() == 2
		and table._flow.get_node("ConfirmAction").disabled, "%d only actual Confirm and Cancel" % id):
		var chosen := _valid_cards(spec, 0 if id in [455, 170] else -1, 2 if id == 455 else 1)
		var seat: int = spec.targets.front() if not spec.targets.is_empty() else -1
		await _choose_live(table, id, chosen, seat)
		_check(_submitted == 1 and int(k.view_for(0).decision.request_id) == int(d.request_id)
			and _physical(k) == before, "%d draft clicking does not submit or spend" % id)
		var first := _button_for(table, chosen[0])
		await _press(first)
		_check(chosen[0] not in table._skill_input.picked and (id == 455 or table._flow.get_node("ConfirmAction").disabled),
			"%d clicking raised material revokes; reevaluates confirm" % id)
		await _press(table._flow.get_node("SkillCancel"))
		_check(_submitted == 2 and k.view_for(0).decision.kind == "play" and _physical(k) == before,
			"%d cancel real UI cleanly" % id)
		await _press(table._standard_skills[index])
		await _choose_live(table, id, chosen, seat)
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(_out.path_join("%d-ready.png" % id)) == OK,
			"%d captures armed real UI" % id)
		await _press(table._flow.get_node("ConfirmAction"))
		_check(_submitted == 4 and _rejected == 0 and _physical(k) != before and not k.view_for(0).decision.has("pc_material_edit"),
			"%d one confirm makes the actual game effect" % id)
		if id == 170:
			var target_options: Array = k.view_for(0).decision.options.filter(
				func(op: Dictionary) -> bool: return op.action == "yj4_field_peer")
			if _check(table._skill_input.mode == "forced_portrait" and table._flow.get_child_count() == 2
				and not target_options.is_empty() and int(k._players[0].weapon) < 0,
				"弓骑装备成本后，由独立选人请求占用武将牌"):
				var peer: int = int(target_options[0].target)
				await _press(table._layout_seats[peer])
				_check(_submitted == 4 and not table._flow.get_node("ConfirmAction").disabled,
					"弓骑点选武将牌尚未结算")
				await _press(table._flow.get_node("ConfirmAction"))
				_check(_submitted == 5 and _rejected == 0 and k.view_for(0).decision.stage == "gong_zone"
					and int(k.view_for(0).decision.target) == peer, "弓骑确认后进入所选武将的区域选择")
		print("MATERIAL_WINDOW ", id, " ", chosen, " ", seat)
	host.stop()
	host.queue_free()
	table.queue_free()
	await process_frame


func _button_for(table, card: int) -> BaseButton:
	if int(table._view.players[0].weapon.get("id", -1)) == card:
		return table._layout_seats[0].equipment.get_node("Weapon")
	return table._row.get_node_or_null("Hand_%d" % card)


func _choose_live(table, id: int, chosen: Array[int], seat: int) -> void:
	if id == 370:
		await _press(table._layout_seats[seat])
		_check(table._skill_input.seat == seat and table._flow.get_node("ConfirmAction").disabled,
			"抚蛮先选武将也保留在该窗口，没选牌不能提交")
	for card in chosen:
		if id in [455, 170] and card == 0:
			_check(table._row.get_node_or_null("Hand_0") == null, "physical equipment not duplicated as a hand card")
		await _press(_button_for(table, card))
	if seat >= 0 and id != 370:
		_check(table._layout_seats[0].disabled and not table._layout_seats[seat].disabled, "%d only legal portraits aimable" % id)
		await _press(table._layout_seats[seat])
	_check(table._skill_input.picked == chosen and table._skill_input.seat == seat
		and not table._flow.get_node("ConfirmAction").disabled, "%d real hand/slot/portrait confirm armed" % id)
	if id == 365:
		_check(table._prompt.text == "将这些手牌交给%s，并让他回复1体力" % table._name(seat),
			"资援达到13点并选人后使用实际原版提示分支")
