extends "res://tests/test_native_charge_target_draft.gd"

const SOURCE_SEAT := 7
const EQUIP := 0


func _zai_take(k: K, actor: int, action: String, id := -1, target := -1) -> bool:
	var d: Dictionary = k.view_for(actor).decision
	for op: Dictionary in d.get("options", []):
		if op.action == action and op.card == id and op.target == target:
			return k.submit(actor,d.request_id,d.revision,op.id).ok
	return _check(false,"missing actual op %s (%d %d %d) in %s" % [action, actor,id,target,d.get("stage", d.get("kind", ""))])


func _zai_fixture() -> K:
	# Player 0 wields a real weapon and wounds the future caster at seat 7.
	# Seat 7 earns charge by using Sha, then picks 0 at the end of discard.
	var heroes := [9,11,10,14,19,25,26,CASTER].map(func(id: int) -> String: return R.key(id))
	var deck: Array = []
	for i in 144:
		deck.append(["heart",i%13+1,{0:"qinggang",1:"sha",28:"sha"}.get(i,"tao")])
	var k := K.new()
	var ok := k.start_military_hero_batch(81, heroes[0], A.EIGHT,
		{"roles":A.roles(A.EIGHT),"heroes":heroes,"deck":deck},R.REVISION_B5_V1) and _advance_to(k,0,"play")
	ok = ok and _engine_pick(k,"use",EQUIP,0) and _engine_pick(k,"use",1,SOURCE_SEAT) and _advance_to(k,0,"play")
	if not _check(ok and k._players[0].weapon==EQUIP and k._players[SOURCE_SEAT].hp<k._players[SOURCE_SEAT].max_hp,
			"real equipment use and Sha wound the future caster"): return null
	ok = _engine_pick(k,"end") and _advance_to(k,SOURCE_SEAT,"play") and _zai_take(k,SOURCE_SEAT,"use",28,6)
	ok = ok and _advance_to(k,SOURCE_SEAT,"play") and _zai_take(k,SOURCE_SEAT,"end")
	ok = ok and _advance_to(k,SOURCE_SEAT,Crowds.ASK,"zai_peer")
	if not _check(ok and k._players[SOURCE_SEAT].charge==1,"one actual damage yields one charge"): return null
	var d: Dictionary = k.view_for(SOURCE_SEAT).decision
	ok = k.submit(SOURCE_SEAT,d.request_id,d.revision,Draft.PREFIX+"0").ok
	return k if _check(ok and k.waiting_seat()==0 and k.view_for(0).decision.get("stage")=="zai_answer",
		"caster's actual selection passes a distinct answer to the local recipient") else null


func _plain_rules() -> void:
	var k := _zai_fixture()
	var old := _zai_fixture()
	if k == null or old == null: return
	var d: Dictionary = k.view_for(0).decision
	var spec: Dictionary = d.get("pc_zai_answer", {})
	if not _check(spec.get("source")==SOURCE_SEAT and spec.pay.cards.has(EQUIP) and spec.pay.min==1 and spec.pay.max==1
			and not d.has("pc_target_draft") and d.pc_reply_clock and k.view_for(1).decision.is_empty(), "only recipient sees actual legal one-card costs"): return
	var frame: Dictionary = k._frames.back()
	var empty := d.duplicate(true)
	empty.options = d.options.filter(func(op: Dictionary) -> bool: return op.action=="zai_draw")
	var no_cost := Crowds.zai_answer(frame,empty)
	_check(no_cost.draw==spec.draw and no_cost.pay.is_empty(),"the projected no-card case retains draw and has no pay")
	var before := k.fingerprint()
	for wrong in [Draft.PREFIX+"7", Edit.PREFIX+"-1:0,2","zai_pay:28:7:mou_zaiqi:mou_zaiqi"]:
		_check(not _pay(k,wrong) and k.fingerprint()==before,"forged or foreign receipts rejected")
	_check(not k.submit(SOURCE_SEAT,d.request_id,d.revision,spec.draw).ok
		and not k.submit(0,d.request_id-1,d.revision,spec.draw).ok and k.fingerprint()==before,
		"another seat and an old request cannot resolve the answer")
	var hp: int = k._players[SOURCE_SEAT].hp
	var my_hp: int = k._players[0].hp
	var proof := _zai_take(k,0,"zai_pay",EQUIP,SOURCE_SEAT) and _zai_take(old,0,"zai_pay",EQUIP,SOURCE_SEAT)
	_check(proof and k._players[0].weapon==-1 and k._discard.has(EQUIP) and k._players[SOURCE_SEAT].hp==hp+1
		and k._players[0].hp==my_hp and _physical(k)==_physical(old),
		"legacy equipment reply still discards the original card and heals the caster, not recipient")
	_check(k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(),true).ok,
		"resource conservation and exact legacy IDs replay")


func _send_escape() -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_ESCAPE
	root.push_input(key,true)
	for i in 4: await process_frame


func _answer_window(which: String) -> void:
	var k := _zai_fixture()
	if k == null: return
	var d: Dictionary = k.view_for(0).decision
	var spec: Dictionary = d.pc_zai_answer
	var hp: int = k._players[SOURCE_SEAT].hp
	var cards: int = k._players[SOURCE_SEAT].hand.size()
	var own: Array = k._players[0].hand.duplicate()
	var discarded: Array = k._discard.duplicate()
	var replies: Array[String] = []
	var skipped := false
	var table = Board.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host := Session.new()
	host.local_pc_play_seconds = 4 if which=="timeout" else 30
	root.add_child(host)
	host.changed.connect(table.apply_view)
	host.changed.connect(func(v: Dictionary) -> void:
		if v.decision.get("stage")!="zai_answer": host._timer.stop.call_deferred())
	table.choice_requested.connect(func(request: int, revision: int, id: String) -> void:
		replies.append(id)
		_check(host.local_choice(request,revision,id),"window submits a legal reply"))
	host._begin_live(k,A.EIGHT)
	for i in 10: await process_frame
	var base := k.fingerprint()
	var end := host._clock_end
	var stamp := Vector2i(d.request_id,d.revision)
	if not _check(table._flow.get_child_count()==2 and table._flow.has_node("ZaiQiAnswerDraw")
			and table._flow.has_node("ZaiQiAnswerPay") and not table._flow.has_node("ConfirmAction")
			and table._prompt.text=="谋孟获发动了【再起】，你须选择1项" and table._self_timebar.visible
			and table._selected_act_tip.visible and table._selected_act_tip.get_parsed_text()==table._prompt.text
			and not table._row.has_node("Hand_0")
			and table._row.get_children().all(func(tile: Button) -> bool: return tile.disabled),
			"stock two-choice stage: exact prompt, no extra confirm, cards cannot prepay, equipment stays in native slot"):
		skipped = true
	if not skipped:
		if which=="equip": await _photo("01-zaiqi-two-choice-1334x750")
		await _press(table._flow.get_node("ZaiQiAnswerPay"))
		if not _check(table._skill_input.mode=="material_edit" and table._flow.has_node("ConfirmAction")
				and table._flow.get_node("ConfirmAction").disabled and table._flow.has_node("SkillCancel")
				and table._prompt.text=="谋孟获发动了【再起】，你弃置1张牌令其回复体力"
				and table._selected_act_tip.visible and table._selected_act_tip.get_parsed_text()==table._prompt.text
				and replies.is_empty() and k.fingerprint()==base and end==host._clock_end,
				"second action enters a separate blank discard editor without any reply or extra time"):
			skipped = true
	if not skipped:
		var picked := int(own[0])
		await _press(table._row.get_node("Hand_%d" % picked))
		_check(table._skill_input.picked==[picked] and k.fingerprint()==base,"real hand click edits an unpaid single card")
		if which=="timeout":
			await create_timer(maxf(0.04,float(end-Time.get_ticks_msec()+150)/1000.0)).timeout
			_check(replies.is_empty() and k.replay_record().commands.back().option==spec.draw and k._discard==discarded and own.all(func(id: int) -> bool: return id in k._players[0].hand)
				and k._players[0].weapon==EQUIP and k._players[SOURCE_SEAT].hand.size()==cards+1,
				"pending cost times out to draw without discarding the player's selected card")
		else:
			await _press(table._flow.get_node("SkillCancel"))
			_check(table._skill_input.mode.is_empty() and table._flow.has_node("ZaiQiAnswerDraw")
				and replies.is_empty() and k.fingerprint()==base and end==host._clock_end
				and stamp==Vector2i(table._view.decision.request_id,table._view.decision.revision)
				and table._selected_act_tip.visible and table._selected_act_tip.get_parsed_text()=="谋孟获发动了【再起】，你须选择1项",
				"Cancel returns to both options and clears hand/equipment draft, with no reply or clock reset")
			await _press(table._flow.get_node("ZaiQiAnswerPay"))
			await _send_escape()
			_check(table._flow.has_node("ZaiQiAnswerPay") and replies.is_empty() and end==host._clock_end,"Esc uses the same local back path")
			if which=="draw":
				await _press(table._flow.get_node("ZaiQiAnswerDraw"))
				_check(replies==[spec.draw] and k._players[SOURCE_SEAT].hand.size()==cards+1 and k._players[SOURCE_SEAT].hp==hp
					and k._discard==discarded and own.all(func(id: int) -> bool: return id in k._players[0].hand),"one draw reply draws one for the caster, discards nothing and does not heal")
			else:
				await _press(table._flow.get_node("ZaiQiAnswerPay"))
				await _press(table._row.get_node("Hand_%d" % picked))
				if which=="equip":
					await _press(table._layout_seats[0].equipment.get_node("Weapon"))
					picked = EQUIP
					await _photo("02-zaiqi-equipped-cost-1334x750")
				else: await _photo("03-zaiqi-hand-cost-1334x750")
				_check(table._skill_input.picked==[picked] and replies.is_empty() and k.fingerprint()==base
					and not table._flow.get_node("ConfirmAction").disabled,"selected hand/equipment stays physical and replaces, rather than adding")
				await _press(table._flow.get_node("ConfirmAction"))
				_check(replies.size()==1 and replies.back().begins_with("zai_pay:%d:" % picked)
					and k._discard.has(picked) and k._players[SOURCE_SEAT].hp==hp+1 and k._players[SOURCE_SEAT].hand.size()==cards,
					"single confirmed physical discard heals only the caster")
		_check(k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(),true).ok,"real window replies remain replayable")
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
	if _out.is_empty(): _plain_rules()
	else:
		root.size = Vector2i(1334,750)
		for which in ["equip","hand","draw","timeout"]: await _answer_window(which)
	print("PC_ZAIQI_1176_ANSWER_", "PASS" if _errors.is_empty() else "FAIL")
	quit(int(not _errors.is_empty()))
