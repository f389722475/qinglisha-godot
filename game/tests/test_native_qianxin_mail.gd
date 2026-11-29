extends "res://tests/test_native_dengai_target_draft.gd"
## Real standard local matches, with fixed physical prints only; no injected reply/frame state.
const Posts := preload("res://rules/pc_native_sp_posts_rules.gd")
const Q_HERO := 486
const Q_SPELL := 11135
const REPLY_HINT := "选择1项操作，令张恭摸2张牌或你本回合手牌上限-2"


func _mail_match(author: int, seed: int, forms := K.NATIVE_076_CAST_RULES) -> K:
	var numbers: Array[int] = [2,3,9,10,14,19,25,28]
	numbers[author] = Q_HERO
	var heroes := numbers.map(func(n: int) -> String: return R.key(n))
	var prints := {0:["club",2,"bagua"],1:["heart",3,"tao"],4:["club",6,"shan"],5:["heart",7,"tao"]}
	var deck: Array = []
	for i in 150: deck.append(prints.get(i,["heart",2,"shan"]))
	var k := K.new()
	k._military_form_revision = forms
	var ok := k.start_military_hero_batch(seed, heroes[0], A.EIGHT,
		{"heroes":heroes,"roles":A.roles(A.EIGHT),"deck":deck},R.REVISION_B5_V1)
	return k if _check(ok and _advance_to(k,author,"play"), "normal military8 reaches the author at seat %d" % author) else null


func _mailbox(k: K, author: int) -> Dictionary:
	var by_peer := {}
	for seat in k._seat_count:
		for letter: Dictionary in k._players[seat].get("b75_letters",[]):
			if letter.author == author:
				by_peer[seat] = int(letter.card)
	return by_peer


func _committed(k: K, author: int, picked: Array[int]) -> bool:
	var found := _mailbox(k,author)
	var exact := found.values()
	exact.sort()
	var expected := picked.duplicate()
	expected.sort()
	if author in found or exact != expected: return false
	for seat: int in found:
		var id := int(found[seat])
		if id not in k._players[seat].hand or id in k._players[author].hand or not Posts.qianxin_marked(k,seat,id):
			return false
		if Posts.qianxin_marked(k,author,id) or k.view_for(author).players[seat].has("letter_faces"):
			return false
	return k.audit_zones().is_empty()


func _open_mail(k: K, author: int) -> bool:
	var d: Dictionary = k.view_for(author).decision
	for op: Dictionary in d.get("options",[]):
		if op.action==Posts.PLAY and op.skill==Posts.QIAN:
			return k.submit(author,d.request_id,d.revision,op.id).ok
	return false

func _send_group(k: K, author: int, picked: Array[int]) -> bool:
	var d: Dictionary = k.view_for(author).decision
	return k.submit(author,d.request_id,d.revision,Edit.option_id(picked,-1)).ok


func _rule_author() -> void:
	var k := _mail_match(0,81)
	if k==null: return
	var opening := _engine_pick(k,Posts.PLAY,-1,-1,Posts.QIAN)
	var d: Dictionary = k.view_for(0).decision
	if not _check(opening and d.stage==Posts.MAIL_RANDOM and d.pc_material_edit.get("min")==1
			and d.pc_material_edit.max==2 and d.pc_material_edit.targets.is_empty() and d.pc_material_edit.cards.has(0)
			and d.options.all(func(op: Dictionary) -> bool: return int(op.target)==-1)
			and k.view_for(1).decision.is_empty() and _mailbox(k,0).is_empty(),"active request shows only legal own cards and no authority leaks"): return
	var fp := k.fingerprint()
	for bad: String in ["-1:", "1:0", "-1:4", "-1:0,0", "-1:0,1,2", "-1:00"]:
		_check(not _pay(k,Edit.PREFIX+bad) and fp==k.fingerprint(),"illegal seat/card/count/format not offered")
	var ids: Array[int] = [0,1]
	var wire := Edit.option_id(ids,-1)
	_check(not k.submit(1,d.request_id,d.revision,wire).ok and not k.submit(0,d.request_id-1,d.revision,wire).ok
		and k.fingerprint()==fp,"other actor and stale request cannot send these cards")
	var before: int = k.replay_record().commands.size()
	var stable := _mail_match(0,81)
	var changed := _mail_match(0,82)
	if stable==null or changed==null: return
	if not _check(_send_group(k,0,ids) and _engine_pick(stable,Posts.PLAY,-1,-1,Posts.QIAN)
			and _send_group(stable,0,ids) and _engine_pick(changed,Posts.PLAY,-1,-1,Posts.QIAN)
			and _send_group(changed,0,ids), "one group receipt is sufficient and seeded mapping reproducible"): return
	var first := _mailbox(k,0)
	var other := _mailbox(changed,0)
	print("PC_QIANXIN_DRAW_MAP seed81=",first," seed82=",other)
	_check(_committed(k,0,ids) and first==_mailbox(stable,0) and first.keys()!=other.keys() and _committed(changed,0,ids),
		"distinct legal receiving seats and per-card mapping actually draw from the seeded RNG")
	var rec := k.replay_record()
	_check(rec.form_rules==K.NATIVE_076_CAST_RULES and rec.commands.size()==before+1 and rec.commands.back().option==wire
		and Replay.validate_replay(rec,true).ok and Replay.validate_replay(stable.replay_record(),true).ok,
		"v18 deterministic record validates exact grouped command")
	for revision: String in [K.MOU_LUOSHEN_ANCHOR_RULES,""]:
		var old := _mail_match(0,81,revision)
		if old==null: return
		if not _check(_engine_pick(old,Posts.PLAY,-1,-1,Posts.QIAN)
			and old.view_for(0).decision.stage=="mail" and not old.view_for(0).decision.has("pc_material_edit")
			and not _pay(old,wire) and _engine_pick(old,"sp_posts_card",0) and _engine_pick(old,"sp_posts_card",1)
			and _engine_pick(old,"sp_posts_mail_target",-1,1) and _engine_pick(old,"sp_posts_mail_target",-1,2)
			and _engine_pick(old,"sp_posts_send"),"old previously legal phased commands still execute unchanged"): return
		var record := old.replay_record()
		_check(record.get("form_rules","")==revision and _mailbox(old,0)=={1:1,2:0}
			and _committed(old,0,ids) and Replay.validate_replay(record,true).ok,
			"old version keeps historical RNG order on the same explicit recipients: "+revision)


func _recipient_fixture() -> K:
	var k := _mail_match(1,82)
	if k==null: return null
	var cards: Array[int] = [4,5]
	var ok := _open_mail(k,1) and _send_group(k,1,cards)
	var mapping := _mailbox(k,1) if ok else {}
	return k if _check(ok and _committed(k,1,cards) and mapping.has(0)
		and _advance_to(k,0,Posts.ASK,"letter"), "ordinary random send "+str(mapping)+" reaches seat0 receive choice at its own prepare") else null


func _recipient_choice(k: K) -> bool:
	var d: Dictionary = k.view_for(0).decision
	return _check(d.actor==0 and d.hint==REPLY_HINT and d.get("pc_labeled_width")==203
		and d.get("pc_reply_clock",false) and d.get("pc_labeled_options",false) and not d.has("materials")
		and d.options.map(func(op: Dictionary) -> String: return op.label)==["摸牌","减手牌上限"]
		and d.options.map(func(op: Dictionary) -> String: return op.action)==["sp_posts_draw","sp_posts_cap"]
		and k.view_for(1).decision.is_empty(),"native two receive actions only; no card picker, cancel, or other-seat leak")


func _recipient_events(k: K, draw: bool, hand_before: int, cap_before: int, events_before: int) -> bool:
	var rows: Array = k._events.slice(events_before).filter(func(e: Dictionary) -> bool:
		return e.kind=="draw" and e.actor==1 and e.amount==2)
	var after: int = k._players[1].hand.size()
	var cap := int(k._hero_turn.get("b75_letter_cap",0))
	return ((after==hand_before+2 and cap==cap_before) if draw else (after==hand_before and cap==cap_before-2)) 		and (not rows.is_empty() if draw else rows.is_empty()) and k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(),true).ok


func _rule_recipient(draw: bool) -> void:
	var k := _recipient_fixture()
	if k==null or not _recipient_choice(k): return
	var before: int = k._players[1].hand.size()
	var cap := int(k._hero_turn.get("b75_letter_cap",0))
	var d: Dictionary = k.view_for(0).decision
	var answer: Dictionary = d.options[0 if draw else 1]
	var past: int = k._events.size()
	_check(_pay(k,answer.id) and _recipient_events(k,draw,before,cap,past),"recipient answer resolves actual benefit: "+answer.action)


func _snapshot(name: String) -> void:
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(_out.path_join(name+".png"))==OK,"captured "+name)


func _window_k(k: K, action: String) -> void:
	if k==null: return
	var table = Board.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host := Session.new()
	host.local_pc_play_seconds = 45
	root.add_child(host)
	var replies: Array[String] = []
	var rejects: Array[String] = []
	host.changed.connect(table.apply_view)
	table.choice_requested.connect(func(request: int, revision: int, id: String) -> void:
		replies.append(id)
		if not host.local_choice(request,revision,id): rejects.append(id))
	host._begin_live(k,A.EIGHT)
	for _frame in 10: await process_frame
	if action=="send":
		var physical := _physical(k)
		var deadline := host._clock_end
		var rail: Array = host.current_view().players[0].native_skill_buttons
		var i := rail.find_custom(func(b: Dictionary) -> bool: return b.spell==Q_SPELL)
		if _check(i>=0,"11135 skill rail present"):
			await _press(table._standard_skills[i])
			if _check(replies.size()==1 and table._skill_input.mode=="material_edit"
				and table._flow.get_node("ConfirmAction").disabled and table._flow.has_node("SkillCancel")
				and table._prompt.text.contains("至多2张手牌随机给其他人") and table._self_timebar.visible
				and table._skill_input.edit.targets.is_empty() and host._clock_end==deadline,
				"skill directly opens hand draft with original wording, confirm initially off, same active clock"):
				await _press(table._row.get_node("Hand_0"))
				await _tap_portrait(table._layout_seats[1].face_hit)
				_check(replies.size()==1 and _physical(k)==physical and table._skill_input.seat==-1
					and not table._layout_seats[1]._picked and not table._pc_modal_open(),"short portrait tap neither picks recipients nor obscures the own-hand draft")
				await _press(table._flow.get_node("SkillCancel"))
				_check(replies.size()==2 and replies.back().begins_with("pass:") and _physical(k)==physical
					and host._clock_end==deadline and k.view_for(0).decision.kind=="play","cancel no send, no spending, no clock reset")
				await _press(table._standard_skills[i])
				await _press(table._row.get_node("Hand_0"))
				await _press(table._row.get_node("Hand_1"))
				await _tap_portrait(table._row.get_node("Hand_2"))
				_check(replies.size()==3 and table._skill_input.picked==[0,1] and _physical(k)==physical
					and not table._flow.get_node("ConfirmAction").disabled and table._skill_input.seat==-1,
					"2-card cap is enforced; only local draft changes before confirm")
				await _snapshot("01-11135-send-two-own-cards-1334x750")
				await _press(table._flow.get_node("ConfirmAction"))
				var ids: Array[int] = [0,1]
				_check(replies.size()==4 and replies.back()==Edit.option_id(ids,-1)
					and rejects.is_empty() and _committed(k,0,ids) and Replay.validate_replay(k.replay_record(),true).ok,
					"exactly one UI confirm commits cards only and performs real random mailing")
	else:
		if _recipient_choice(k):
			var draw_button := table._flow.get_node_or_null("NativeOption_sp_posts_draw") as Button
			var cap_button := table._flow.get_node_or_null("NativeOption_sp_posts_cap") as Button
			var tip = table._selected_act_tip
			if _check(draw_button!=null and cap_button!=null and table._flow.get_child_count()==2
				and draw_button.text=="摸牌" and cap_button.text=="减手牌上限"
				and draw_button.size==Vector2(203,70) and cap_button.size==Vector2(203,70)
				and draw_button.get_theme_font_size("font_size")==30 and cap_button.get_theme_font_size("font_size")==30
				and not host.current_view().get("decision_clock",{}).is_empty()
				and tip!=null and tip.is_visible_in_tree() and tip.get_parsed_text()==REPLY_HINT,
				"recipient actual visible prompt, two 203x70 nine-slice buttons, no extra action, live reply deadline"):
				await _snapshot("02-11135-receive-two-buttons-1334x750" if action=="draw" else "03-11135-receive-reduce-limit-1334x750")
				var before: int = k._players[1].hand.size()
				var cap := int(k._hero_turn.get("b75_letter_cap",0))
				var past: int = k._events.size()
				await _press(draw_button if action=="draw" else cap_button)
				_check(replies.size()==1 and rejects.is_empty() and _recipient_events(k,action=="draw",before,cap,past),
					"one real window reply chosen, exact settlement: "+action)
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
		_rule_author()
		_rule_recipient(true)
		_rule_recipient(false)
	else:
		root.size = Vector2i(1334,750)
		await _window_k(_mail_match(0,81),"send")
		await _window_k(_recipient_fixture(),"draw")
		await _window_k(_recipient_fixture(),"cap")
	print("PC_QIANXIN_11135_MAIL_", "PASS" if _errors.is_empty() else "FAIL")
	quit(int(not _errors.is_empty()))