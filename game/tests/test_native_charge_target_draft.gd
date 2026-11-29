extends "res://tests/test_native_dengai_target_draft.gd"

const Crowds := preload("res://rules/pc_native_mougong_crowd_rules.gd")
const FARM := 1542
const ZAI := 1176
const CASTER := 695


func _charge_fixture(farm: bool) -> K:
	var heroes := [HERO if farm else CASTER,9,11,10,14,19,25,26].map(func(n: int) -> String: return R.key(n))
	var deck: Array = []
	var first := {0:"qinggang",1:"bagua"} if farm else {0:"sha",1:"sha"}
	for i in 144:
		deck.append(["heart", i % 13 + 1, first.get(i,"tao")])
	var k := K.new()
	var ready := k.start_military_hero_batch(81,heroes[0],A.EIGHT,
		{"roles":A.roles(A.EIGHT),"heroes":heroes,"deck":deck}, R.REVISION_B5_V1)
	if not _check(ready and _advance_to(k,0,"play"), "fixture begins real military turn"): return null
	if farm:
		ready = _engine_pick(k,"use",0,0) and _advance_to(k,0,"play") and _engine_pick(k,"end")
		if not _check(ready and _advance_to(k,1,"play") and _advance_to(k,0,"play"), "Farm: equipment loss and full charge grow the cap next turn"): return null
		ready = _engine_pick(k,"use",1,0) and _advance_to(k,0,"play")
	else:
		ready = _engine_pick(k,"use",0,7) and _advance_to(k,0,"play") and _engine_pick(k,"end")
		ready = ready and _advance_to(k,0,Crowds.ASK,"zai_peer") and _engine_pick(k,"pass")
		if not _check(ready and _advance_to(k,0,"play"), "Zai: a real first damage yields charge; decline first discard-end"): return null
		ready = _engine_pick(k,"use",1,7) and _advance_to(k,0,"play") and _engine_pick(k,"end")
		ready = ready and _advance_to(k,0,Crowds.ASK,"zai_peer")
	return k if _check(ready and int(k._players[0].charge) == 2, "natural two-turn fixture reaches charge 2 without mutating state") else null


func _farm_open(k: K) -> bool:
	return _engine_pick(k,Deng.PLAY,-1,0,Deng.TUN)


func _farm_amount(k: K, n: int) -> bool:
	var d: Dictionary = k.view_for(0).decision
	if not d.has("pc_charge_amount") or n > d.pc_charge_amount.offers.size(): return false
	return _pay(k,d.pc_charge_amount.offers[n-1])


func _rule_batch(farm: bool) -> void:
	var k := _charge_fixture(farm)
	var old := _charge_fixture(farm)
	if k == null or old == null: return
	if farm:
		if not _check(_farm_open(k) and _farm_open(old),"Farm opens the amount stage"): return
		var amount: Dictionary = k.view_for(0).decision
		var magnitude := k.fingerprint()
		_check(amount.pc_charge_amount.offers.size()==2 and not amount.has("pc_target_draft")
			and not _pay(k,Draft.PREFIX+"0") and k.fingerprint()==magnitude,"no seat receipt accepted before the charge amount")
		if not _check(_farm_amount(k,2) and _farm_amount(old,2),"Farm amount accepted before targets"): return
	var d: Dictionary = k.view_for(0).decision
	var s: Dictionary = d.get("pc_target_draft",{})
	if not _check(s.get("min")==1 and s.max==2 and s.seats.has(0) and s.seats.has(7)
			and not d.has("pc_charge_amount") and k.view_for(1).decision.is_empty(),"only relevant actor sees legal living portraits, self included"): return
	var base := k.fingerprint()
	for wrong in ["", "0,0", "7,0,2", "99", "07", "7,"]:
		_check(not _pay(k,Draft.PREFIX+wrong) and k.fingerprint()==base,"invalid grouped receipt doesn't advance")
	_check(not k.submit(7,d.request_id,d.revision,Draft.PREFIX+"7").ok
		and not k.submit(0,d.request_id-1,d.revision,Draft.PREFIX+"7").ok and k.fingerprint()==base,
		"wrong actor and obsolete request cannot commit")
	var old_action := "select_peer" if farm else "choose_peer"
	var self_before: int = k._players[0].hand.size()
	var past: int = k.replay_record().commands.size()
	var wire := Draft.PREFIX+("0" if farm else "7,0")
	if not _check(_pay(k,wire) and _engine_pick(old,old_action,-1,0 if farm else 7), "confirm in single grouped receipt; legacy single pick migrates"): return
	if not farm and not _engine_pick(old,old_action,-1,0): return
	if not _check(_engine_pick(old,"commit") and k._players[0].charge == 0
			and _physical(k)==_physical(old) and k.replay_record().commands.size()==past+1
			and k.replay_record().commands.back().option==wire,"grouped and historical sequential receipts preserve outcomes"): return
	if farm:
		_check(k._players[0].hand.size()==self_before+1, "Farm consumes chosen two even when only self selected and gives one physical heart card")
	else:
		var first := k.waiting_seat()
		var answer: Dictionary = k.view_for(first).decision
		_check(answer.get("stage")=="zai_answer" and not answer.has("pc_target_draft") and not answer.has("pc_charge_amount")
			and answer.options.any(func(op: Dictionary) -> bool: return op.action=="zai_draw")
			and answer.options.any(func(op: Dictionary) -> bool: return op.action=="zai_pay"),
			"Zai recipient separately owns response; no lingering target controls")
	_check(k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(),true).ok
		and Replay.validate_replay(old.replay_record(),true).ok,"zone conservation and both replay encodings hold")


func _photo(name: String) -> void:
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(_out.path_join(name+".png"))==OK,"wrote real window "+name)


func _live(farm: bool, cancel: bool) -> void:
	var k := _charge_fixture(farm)
	if k == null: return
	var table = Board.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host := Session.new()
	host.local_pc_play_seconds = 30
	root.add_child(host)
	var replies: Array[String] = []
	var rejected: Array[String] = []
	host.changed.connect(table.apply_view)
	host.changed.connect(func(v: Dictionary) -> void:
		if v.decision.get("stage") == "zai_answer": host._timer.stop.call_deferred())
	table.choice_requested.connect(func(stamp: int, revision: int, id: String) -> void:
		replies.append(id)
		if not host.local_choice(stamp,revision,id): rejected.append(id))
	host._begin_live(k,A.EIGHT)
	for _frame in 10: await process_frame
	if farm:
		var models: Array = host.current_view().players[0].native_skill_buttons
		var index := models.find_custom(func(model: Dictionary) -> bool: return model.spell == FARM)
		if _check(index >= 0,"real TunTian skill rail binding"):
			await _press(table._standard_skills[index])
			var panel = table._charge_amount
			if _check(panel != null and panel.visible and replies.size()==1
					and panel.amount==1 and panel._stepper._minus.disabled and not panel._stepper._plus.disabled
					and table._prompt.text=="你可以消耗任意点蓄力点，令至多等量名角色各获得1张红桃牌",
					"click skill directly enters GameButton number form, default 1 with source prompt"):
				var starting := k.fingerprint()
				var deadline := host._clock_end
				await _press(panel._stepper._plus)
				_check(replies.size()==1 and k.fingerprint()==starting and host._clock_end==deadline
					and panel.amount==2 and panel._stepper._plus.disabled, "plus is local, shows cap and does not spend/restart clock")
				await _press(panel._stepper._minus)
				await _press(panel._stepper._plus)
				if not cancel: await _photo("01-1542-amount-1334x750")
				await _press(panel._confirm)
				_check(replies.size()==2 and k._players[0].charge==2 and not panel.visible,
					"independent number confirm enters target stage before local cost settles")
	var count_before := replies.size()
	if _check(table._skill_input.mode=="target_draft" and table._flow.get_node_or_null("ConfirmAction")!=null
			and table._flow.get_node("ConfirmAction").disabled and table._flow.get_child_count()==2
			and table._flow.has_node("TargetDraftCancel") and table._self_timebar.visible,
			"real portrait target stage: clock and only Confirm/Cancel; initial Confirm disabled"):
		var base := k.fingerprint()
		var deadline := host._clock_end
		await _tap_portrait(table._layout_seats[7].face_hit)
		await _tap_portrait(table._layout_seats[0].face_hit)
		_check(table._skill_input.picked_seats==[7,0] and table._layout_seats[0]._picked
			and table._layout_seats[7]._picked and not table._flow.get_node("ConfirmAction").disabled,
			"native portrait hits, selected state, click order and enabled confirm")
		await _tap_portrait(table._layout_seats[1].face_hit)
		_check(table._skill_input.picked_seats==[7,0] and not table._layout_seats[1]._picked
			and not table._pc_modal_open(),"unavailable third portrait cannot exceed cap or open the portrait menu")
		await _tap_portrait(table._layout_seats[7].face_hit)
		if not farm: await _tap_portrait(table._layout_seats[7].face_hit)
		_check(replies.size()==count_before and k.fingerprint()==base and deadline==host._clock_end,
			"portrait selection and reversal have no settlement or renewable time")
		if not cancel:
			await _photo("02-1542-targets-1334x750" if farm else "03-1176-targets-1334x750")
			await _press(table._flow.get_node("ConfirmAction"))
			_check(replies.size()==count_before+1 and rejected.is_empty()
				and replies.back()==Draft.PREFIX+("0" if farm else "0,7") and k._players[0].charge==0,
				"one authoritative grouped reply pays chosen amount/selected count respectively")
		else:
			await _press(table._flow.get_node("TargetDraftCancel"))
			_check(replies.size()==count_before+1 and rejected.is_empty() and replies.back()==Draft.CANCEL
				and k._players[0].charge==2 and table._skill_input.mode!="target_draft", "independent Cancel closes without a target/payment")
		_check(Replay.validate_replay(k.replay_record(),true).ok,"this same Windows run replays its own replies")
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
	if _out.is_empty():
		for farm: bool in [true,false]: _rule_batch(farm)
	else:
		root.size = Vector2i(1334,750)
		for farm: bool in [true,false]:
			await _live(farm,false)
			await _live(farm,true)
	print("PC_CHARGE_TARGET_DRAFT_", "PASS" if _errors.is_empty() else "FAIL")
	quit(int(not _errors.is_empty()))
