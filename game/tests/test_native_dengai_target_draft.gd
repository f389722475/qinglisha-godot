extends "res://tests/test_native_jixi_zone.gd"
const Draft := preload("res://content/pc_target_draft.gd")


func _self_fixture() -> K:
	var heroes := [HERO,9,11,10,14,19,25,26].map(func(n: int) -> String: return R.key(n))
	var deck: Array = []
	for i in 120:
		deck.append(["heart", i % 13 + 1, {0:"qinggang",1:"wugu"}.get(i,"tao")])
	var k := K.new()
	var ok := k.start_military_hero_batch(81,heroes[0],A.EIGHT,{"roles":A.roles(A.EIGHT),"heroes":heroes,"deck":deck},R.REVISION_B5_V1)
	ok = ok and _advance_to(k,0,"play") and _engine_pick(k,"use",0,0) and _engine_pick(k,"use",1,0)
	ok = ok and _advance_to(k,0,"play") and _engine_pick(k,"end") and _advance_to(k,0,Deng.ASK,"ji_cost")
	return k if _check(ok and k.view_for(0).decision.get("target")==0,"实体装备和五谷丰登自然触发自己回合的急袭") else null


func _pay(k: K, wire: String) -> bool:
	var d: Dictionary = k.view_for(0).decision
	return k.submit(0,d.request_id,d.revision,wire).ok


func _use_events(k: K) -> Array:
	return k.view_for(0).events.filter(func(e: Dictionary) -> bool: return e.kind == "use" and e.actor == 0 and e.card == "shunshou")


func _resolve_snatch_replies(k: K) -> void:
	for i in 51:
		var s := k.waiting_seat()
		if s < 0: return
		var v := k.view_for(s)
		var d: Dictionary = v.decision
		if d.kind == "play": return
		var op := AI.pick(v)
		if not _check(not op.is_empty() and k.submit(s,d.request_id,d.revision,op.id).ok,"解决现有顺手的应答"):
			return


func _rules() -> void:
	var k := _self_fixture()
	var old := _self_fixture()
	if k == null or old == null: return
	var opt = k.view_for(0).decision
	if not _check(opt.has("pc_material_edit") and opt.pc_material_edit.max == 1
			and opt.pc_material_edit.cards.has(0) and not opt.has("pc_skill_zone") and k.view_for(1).decision.is_empty(),
			"自己的装备逐张可弃，决策仅自己可见"): return
	var cost: Array[int] = [0]
	if not _check(_pay(k,Edit.option_id(cost,-1)) and _engine_pick(old,"discard",0,0,Deng.JI)
			and k._players[0].weapon == -1 and k._discard.has(0) and _physical(k) == _physical(old),
			"新材料回执与旧弃装备同结果"): return
	var d: Dictionary = k.view_for(0).decision
	var targets: Dictionary = d.get("pc_target_draft", {})
	if not _check(targets.get("min") == 1 and targets.seats.has(7) and targets.seats.has(1)
			and targets.max == targets.seats.size() and targets.can_cancel and 0 not in targets.seats
			and k.view_for(1).decision.is_empty(),"顺手目标由已成为目标名单过滤，只能自己选"): return
	var prior := k.fingerprint()
	for bad: String in ["","7,7","0","07","9","1,"]:
		_check(not k.submit(0,d.request_id,d.revision,Draft.PREFIX+bad).ok and k.fingerprint()==prior,"非法多目标不会结算")
	_check(not k.submit(1,d.request_id,d.revision,Draft.PREFIX+"1").ok
		and not k.submit(0,int(d.request_id)-1,d.revision,Draft.PREFIX+"1").ok
		and not k.submit(0,d.request_id,d.revision,"pass:-1:-1::").ok
		and k.fingerprint()==prior,"非本人、旧请求、跳过均被拒")
	var seats: Array[int] = [7,1]
	if not _check(_pay(k,Draft.option_id(seats)) and _engine_pick(old,"select_peer",-1,7)
			and _engine_pick(old,"select_peer",-1,1) and _engine_pick(old,"commit"),
			"新回执保留点选顺序、与旧逐选路线都可提交"): return
	_resolve_snatch_replies(k)
	_resolve_snatch_replies(old)
	var a := _use_events(k)
	var b := _use_events(old)
	_check(not a.is_empty() and not b.is_empty() and a[0].targets == b[0].targets and a[0].targets.has(1) and a[0].targets.has(7)
		and _physical(k) == _physical(old) and k.audit_zones().is_empty()
		and Replay.validate_replay(k.replay_record(),true).ok and Replay.validate_replay(old.replay_record(),true).ok,
		"一次顺手包含两个实际目标，物理结算及新旧录像都一致")


func _tap_portrait(control: Control) -> void:
	var at := control.get_global_transform_with_canvas() * (control.size * 0.5)
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	for down: bool in [true,false]:
		var input := InputEventMouseButton.new()
		input.button_index = MOUSE_BUTTON_LEFT
		input.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		input.position = at
		input.global_position = at
		input.pressed = down
		root.push_input(input,true)
	for _frame in 4: await process_frame


func _window_case(cancel_selection: bool) -> void:
	var k := _self_fixture()
	if k == null: return
	var table = Board.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host := Session.new()
	host.local_pc_play_seconds = 25
	root.add_child(host)
	_submitted = 0
	_rejected = 0
	host.changed.connect(table.apply_view)
	host.changed.connect(func(v: Dictionary) -> void:
		if v.decision.get("kind") != Deng.ASK: host._timer.stop.call_deferred())
	table.choice_requested.connect(func(stamp: int, revision: int, id: String) -> void:
		_submitted += 1
		_rejected += int(not host.local_choice(stamp,revision,id)))
	host._begin_live(k,A.EIGHT)
	for _frame in 10: await process_frame
	var base := k.fingerprint()
	if _check(table._skill_input.mode=="material_edit" and table._flow.get_node("ConfirmAction").disabled
		and table._prompt.text.contains("自己1张牌"),"自己回合直接点实体手/装，不先选发动"):
		await _press(table._row.get_child(0))
		_check(_submitted==0 and k.fingerprint()==base and table._skill_input.picked.size()==1,"手牌只写选草稿")
		await _press(table._layout_seats[0].equipment.get_node("Weapon"))
		_check(_submitted==0 and k.fingerprint()==base and table._skill_input.picked==[0],"换到真实装备只保留一张")
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(_out.path_join("01-jixi-own-material.png"))==OK,"capture cost")
		await _press(table._flow.get_node("ConfirmAction"))
		_check(_submitted==1 and _rejected==0 and k._players[0].weapon==-1 and table._skill_input.mode=="target_draft"
			and table._flow.get_node("ConfirmAction").disabled and table._flow.get_child_count()==2
			and table._flow.has_node("TargetDraftCancel"),
			"仅一次成本提交，目标未选不能确认，原版显示取消")
		var fp := k.fingerprint()
		var end := host._clock_end
		await _tap_portrait(table._layout_seats[7].face_hit)
		await _tap_portrait(table._layout_seats[1].face_hit)
		_check(table._layout_seats[7]._picked and table._layout_seats[1]._picked and table._skill_input.picked_seats==[7,1],
			"两个真正头像获得选中态，保留点击顺序")
		await _tap_portrait(table._layout_seats[7].face_hit)
		await _tap_portrait(table._layout_seats[1].face_hit)
		_check(table._skill_input.picked_seats.is_empty() and not table._layout_seats[7]._picked
			and not table._layout_seats[1]._picked and table._flow.get_node("ConfirmAction").disabled
			and _submitted==1 and k.fingerprint()==fp and host._clock_end==end,
			"反选两个目标后确定禁用，未结算、不续时")
		await _tap_portrait(table._layout_seats[7].face_hit)
		await _tap_portrait(table._layout_seats[1].face_hit)
		if cancel_selection:
			await _press(table._flow.get_node("TargetDraftCancel"))
			_check(_submitted==2 and _rejected==0 and k.replay_record().commands.back().option==Draft.CANCEL
				and k._players[0].weapon==-1 and table._skill_input.picked_seats.is_empty()
				and not table._layout_seats[7]._picked and _use_events(k).is_empty()
				and Replay.validate_replay(k.replay_record(), true).ok,
				"独立取消回执不施放顺手、不返还装备、回放有效")
		else:
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png(_out.path_join("02-jixi-portrait-targets.png"))==OK,"capture targets")
			await _press(table._flow.get_node("ConfirmAction"))
			_check(_submitted==2 and _rejected==0 and k.replay_record().commands.back().option==Draft.PREFIX+"7,1"
				and not _use_events(k).is_empty(),"一次合法多目标回执实际使用顺手")
	host.stop()
	host.queue_free()
	table.queue_free()
	await process_frame


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _out = arg.trim_prefix("--capture-dir=")
	if not _check("--isolated-prefs" in OS.get_cmdline_user_args() and (_out.is_empty()
			or (_out.is_absolute_path() and DisplayServer.get_name()=="Windows")), "isolated task"):
		quit(2)
		return
	if _out.is_empty(): _rules()
	else:
		root.size = Vector2i(1334,750)
		await _window_case(false)
		await _window_case(true)
	print("PC_DENGAI_1544_TARGET_DRAFT_", "PASS" if _errors.is_empty() else "FAIL")
	quit(int(not _errors.is_empty()))
