extends "res://tests/test_native_skill_zone.gd"
const Deng := preload("res://rules/pc_native_shi_dengai_rules.gd")
const HERO := 861


func _advance_to(k: K, actor: int, kind: String, stage := "") -> bool:
	for _attempt in 75:
		var s := k.waiting_seat()
		if s < 0: return false
		var view := k.view_for(s)
		var d: Dictionary = view.decision
		if s == actor and d.kind == kind and (stage.is_empty() or d.get("stage") == stage):
			return true
		var option := {}
		for op: Dictionary in d.options:
			if op.action in ["pass", "end"] or (s == 0 and d.kind == "discard" and op.card != 1):
				option = op
		if option.is_empty(): option = AI.pick(view)
		if option.is_empty() or not k.submit(s, d.request_id, d.revision, option.id).ok: return false
	return false


func _jixi_fixture() -> K:
	var lineup := [HERO, 9, 11, 10, 14, 19, 25, 26].map(func(n: int) -> String: return R.key(n))
	var deck: Array = []
	for i in 120:
		deck.append(["heart", i % 13 + 1, {0:"qinggang", 1:"sha", 4:"jiedao"}.get(i, "tao")])
	var k := K.new()
	var ok := k.start_military_hero_batch(81, lineup[0], A.EIGHT,
		{"roles": A.roles(A.EIGHT), "heroes": lineup, "deck": deck}, R.REVISION_B5_V1)
	ok = ok and _advance_to(k, 0, "play") and _engine_pick(k, "use", 0, 0)
	ok = ok and _engine_pick(k, "end") and _advance_to(k, 1, "play")
	if ok:
		var d: Dictionary = k.view_for(1).decision
		for op: Dictionary in d.options:
			if op.effective == "jiedao" and op.card == 4 and op.target == 0 and op.collateral_victim == 7:
				ok = k.submit(1, d.request_id, d.revision, op.id).ok
				break
	ok = ok and _advance_to(k, 0, "collateral_sha") and _engine_pick(k, "use_sha", 1, 7)
	ok = ok and _advance_to(k, 0, Deng.ASK, "ji_cost")
	return k if _check(ok and int(k.view_for(0).decision.target) == 1,
			"真实借刀出杀后，在他人回合结束进入急袭") else null


func _rules() -> void:
	var k := _jixi_fixture()
	var old := _jixi_fixture()
	if k == null or old == null: return
	var d: Dictionary = k.view_for(0).decision
	var zone: Dictionary = d.get("pc_skill_zone", {})
	if not _check(zone.get("spell") == 1544 and zone.flags == Zone.HAND | Zone.EQUIP 			and zone.pass.is_empty() and zone.group.min == 1 and zone.group.max == 1
			and not zone.invoke_pass.is_empty() and not zone.hand.is_empty()
			and zone.hand[0].keys().size() == 2 and k.view_for(1).decision.is_empty(),
			"仅操作人能见暗手背面；必选一张且关闭只在初始询问"): return
	var fp := k.fingerprint()
	for wire: String in ["", "h0,h1", "h00", "c1"]:
		_check(not k.submit(0,d.request_id,d.revision,Zone.GROUP+wire).ok and k.fingerprint() == fp,
			"伪造/超限拒绝且不改变局面")
	var before: int = k._players[1].hand.size()
	_check(k.submit(0,d.request_id,d.revision,Zone.GROUP+"h0").ok and _engine_pick(old,"hidden",-1,1,Deng.JI)
		and _physical(k) == _physical(old) and k._players[1].hand.size() == before - 1
		and k.view_for(0).decision.stage == "ji_targets", "正式确认与分组前合法旧回执同一成本并推进目标")
	_check(_engine_pick(k, "select_peer", -1, 7) and _engine_pick(k, "commit") and k.audit_zones().is_empty()
		and Replay.validate_replay(k.replay_record(), true).ok and Replay.validate_replay(old.replay_record(), true).ok,
		"仍可完成真实无视距离顺手，旧、新录像可重放")


func _window() -> void:
	for invoke: bool in [false,true]:
		var k := _jixi_fixture()
		if k == null: return
		var table = Board.instantiate()
		table.assemble(8)
		root.add_child(table)
		table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var host := Session.new()
		host.local_pc_play_seconds = 20
		root.add_child(host)
		_submitted = 0
		_rejected = 0
		host.changed.connect(table.apply_view)
		host.changed.connect(func(v: Dictionary) -> void:
			if v.decision.get("stage") != "ji_cost": host._timer.stop.call_deferred())
		table.choice_requested.connect(func(stamp: int, revision: int, id: String) -> void:
			_submitted += 1
			_rejected += int(not host.local_choice(stamp,revision,id)))
		host._begin_live(k,A.EIGHT)
		for _frame in 6: await process_frame
		var fingerprint := k.fingerprint()
		var deadline := host._clock_end
		var n: int = k.replay_record().commands.size()
		var before: int = k._players[1].hand.size()
		_check(not table._zone_picker_visible() and table._self_timebar.visible and table._prompt.text.contains("你可以发动急袭"),
			"首先只显示原版发动确认和主回复条")
		if invoke:
			await _press(table._flow.get_node("ConfirmAction"))
			var picker = table._zone_picker
			if _check(picker != null and picker.visible and picker._skill_cancel == null
					and picker._multi_confirm.disabled and picker._yin_clock.visible and not table._self_timebar.visible
					and not table._flow.has_node("ZoneInvokeDecline") and _submitted == 0
					and host._clock_end == deadline and k.fingerprint() == fingerprint,
					"发动仅进不可关闭弹层；沿用截止，初始不确定、不支付"):
				await _press(picker.get_node("HandZone/ZoneBack_0"))
				_check(_submitted == 0 and k.fingerprint() == fingerprint and not picker._multi_confirm.disabled,
					"点牌只选中，须点确定")
				await RenderingServer.frame_post_draw
				_check(root.get_texture().get_image().save_png(_out.path_join("861-jixi-zone.png")) == OK,
					"急袭选区实窗截图")
				await _press(picker._multi_confirm)
				_check(_submitted == 1 and _rejected == 0 and k._players[1].hand.size() == before - 1
					and k.view_for(0).decision.stage == "ji_targets" and not picker.visible,
					"一条确认回执实际弃牌并进入目标阶段")
		else:
			await _press(table._flow.get_node("ZoneInvokeDecline"))
			_check(_submitted == 1 and _rejected == 0 and k._players[1].hand.size() == before
				and k.replay_record().commands.back().option.begins_with("pass:") and not table._zone_picker_visible(),
				"发动前取消保持对方手牌，不曾打开选区")
		_check(k.replay_record().commands.size() == n + 1, "只有一个真实规则回执")
		host.stop()
		host.queue_free()
		table.queue_free()
		await process_frame


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _out = arg.trim_prefix("--capture-dir=")
	if not _check("--isolated-prefs" in OS.get_cmdline_user_args() and (_out.is_empty()
			or (_out.is_absolute_path() and DisplayServer.get_name() == "Windows")), "isolated task"):
		quit(2)
		return
	if _out.is_empty():
		_rules()
	else:
		root.size = Vector2i(1334,750)
		await _window()
	print("PC_SHI_JIXI_1544_ZONE_", "PASS" if _errors.is_empty() else "FAIL")
	quit(int(not _errors.is_empty()))
