extends "res://tests/test_native_dengai_target_draft.gd"

const Council := preload("res://rules/pc_native_sp4_council_records.gd")
const YANXIANG := 755
const KU_SPELL := 1179
const EQUIP := 0


func _ku_fixture() -> K:
	var heroes := [YANXIANG,3,7,9,11,13,16,5].map(func(id: int) -> String: return R.key(id))
	var deck: Array = []
	for i in 128: deck.append(["heart",i%13+1,"qinggang" if i==EQUIP else "tao"])
	var k := K.new()
	var ok := k.start_military_hero_batch(1,heroes[0],A.EIGHT,
		{"roles":A.roles(A.EIGHT),"heroes":heroes,"deck":deck},R.REVISION_B5_V1)
	ok = ok and _advance_to(k,0,"play") and _engine_pick(k,"use",EQUIP,0) and _advance_to(k,0,"play")
	return k if _check(ok and k._players[0].weapon==EQUIP,"actual military first play uses physical equipment before Kujian") else null


func _is_tagged(k: K, viewer: int, id: int) -> bool:
	return k.view_for(viewer).hand.any(func(f: Dictionary) -> bool: return f.id==id and KU_SPELL in f.get("native_red_tags", []))


func _ku_open(k: K) -> bool:
	return _engine_pick(k,Council.PLAY,-1,-1,Council.KU)


func _rule_case(amount: int, peer: int) -> void:
	var k := _ku_fixture()
	var old := _ku_fixture()
	if k == null or old == null: return
	if not _check(_ku_open(k) and _ku_open(old),"both real play requests open ku_cards"): return
	var d: Dictionary = k.view_for(0).decision
	var spec: Dictionary = d.get("pc_material_edit", {})
	if not _check(d.get("stage")=="ku_cards" and spec.get("min")==1 and spec.max==2 and spec.targets_after_material
			and EQUIP not in spec.cards and 0 not in spec.targets and peer in spec.targets and k.view_for(1).decision.is_empty(),
			"only source sees 1..2 truly held hand cards plus a single other living seat"): return
	var base := k.fingerprint()
	var one: int = spec.cards[0]
	var two: int = spec.cards[1]
	var three: int = spec.cards[2]
	for forged: String in ["1:", "0:%d"%one, "99:%d"%one, "%d:0"%peer,
			"%d:%d,%d"%[peer,one,one], "%d:%d,%d,%d"%[peer,one,two,three], "%d:04"%peer]:
		_check(not _pay(k,Edit.PREFIX+forged) and k.fingerprint()==base,"forged give input fails closed")
	var ids: Array[int] = [two]
	if amount==2: ids.append(one)
	var wire := Edit.option_id(ids,peer)
	_check(not k.submit(peer,d.request_id,d.revision,wire).ok and not k.submit(0,d.request_id-1,d.revision,wire).ok
		and k.fingerprint()==base,"non-actor and stale request cannot transfer")
	if not _check(ids.all(func(id: int) -> bool: return not _is_tagged(k,0,id)), "no preview badges on the source's physical hand"): return
	var n: int = k.replay_record().commands.size()
	if not _check(_pay(k,wire),"new consolidated selection submits once"): return
	for id: int in ids:
		if not _engine_pick(old,"sp4_rec_pick",id): return
	if not _check(_engine_pick(old,"sp4_rec_give",-1,peer),"old per-card and receiver commands remain legal"): return
	_check(k.replay_record().commands.size()==n+1 and k.replay_record().commands.back().option==wire
		and _physical(k)==_physical(old) and k._v5_state.get("b4_ku_notes",{})==old._v5_state.get("b4_ku_notes",{}),
		"group and old commands resolve the same physical transfer, notes and RNG")
	_check(ids.all(func(id: int) -> bool:
		return id not in k._players[0].hand and id in k._players[peer].hand and _is_tagged(k,peer,id))
		and k._players[0].weapon==EQUIP and not k.view_for(0).decision.options.any(func(o: Dictionary) -> bool: return o.action==Council.PLAY),
		"one actual receiver gets the cards and before/after tag; owner cannot cast again this phase")
	_check(Replay.validate_replay(k.replay_record(), true).ok and Replay.validate_replay(old.replay_record(), true).ok
		and k.audit_zones().is_empty() and old.audit_zones().is_empty(),"new and legacy replays conserve all cards")


func _photo_frame(name: String) -> void:
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(_out.path_join(name+".png"))==OK,"captured native window "+name)


func _live_case(amount: int, cancel_first: bool) -> void:
	var k := _ku_fixture()
	if k == null: return
	var table = Board.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host := Session.new()
	host.local_pc_play_seconds = 45
	root.add_child(host)
	var replies: Array[String] = []
	var rejected: Array[String] = []
	host.changed.connect(table.apply_view)
	table.choice_requested.connect(func(request: int, revision: int, id: String) -> void:
		replies.append(id)
		if not host.local_choice(request,revision,id): rejected.append(id))
	host._begin_live(k,A.EIGHT)
	for f in 10: await process_frame
	var index: int = host.current_view().players[0].native_skill_buttons.find_custom(func(b: Dictionary) -> bool: return b.spell==KU_SPELL)
	if _check(index>=0,"755 actual native skill rail present"):
		var physical := _physical(k)
		var clock := host._clock_end
		await _press(table._standard_skills[index])
		var d: Dictionary = k.view_for(0).decision
		var spec: Dictionary = d.get("pc_material_edit", {})
		if _check(not spec.is_empty() and replies.size()==1 and table._skill_input.mode=="material_edit"
				and table._flow.get_child_count()==2 and table._flow.get_node("ConfirmAction").disabled
				and table._flow.has_node("SkillCancel") and table._layout_seats[7].disabled and table._self_timebar.visible
				and table._prompt.text=="你可将至多2张手牌给其他角色，其用谏你们摸牌，否则你们弃牌"
				and table._row.get_node_or_null("Hand_0")==null and table._layout_seats[0].equipment.get_node("Weapon").disabled,
				"short skill click directly opens empty hand-only draft with real source prompt and no target before cards"):
			var id: int = spec.cards[0]
			var id2: int = spec.cards[1]
			await _tap_portrait(table._layout_seats[7].face_hit)
			_check(table._skill_input.seat==-1 and not table._pc_modal_open(),"premature portrait short tap has no action or overlay")
			if cancel_first: await _photo_frame("01-1179-hand-first-1334x750")
			await _press(table._row.get_node("Hand_%d" % id))
			_check(table._layout_seats[0].disabled and not table._layout_seats[7].disabled
				and table._flow.get_node("ConfirmAction").disabled and table._skill_input.picked==[id],
				"first hand card opens living other portraits; no additional submission or enabled Confirm yet")
			await _tap_portrait(table._layout_seats[7].face_hit)
			_check(not table._flow.get_node("ConfirmAction").disabled and table._skill_input.seat==7,"real portrait arms Confirm, without transfer")
			await _press(table._row.get_node("Hand_%d" % id))
			_check(table._flow.get_node("ConfirmAction").disabled and table._layout_seats[7].disabled
				and table._skill_input.seat==-1,"deselecting last card removes the target and disables confirmation")
			await _press(table._row.get_node("Hand_%d" % id))
			await _tap_portrait(table._layout_seats[1].face_hit)
			if cancel_first:
				await _press(table._flow.get_node("SkillCancel"))
				_check(replies.size()==2 and replies.back().begins_with("pass:") and _physical(k)==physical and host._clock_end==clock
					and k.view_for(0).decision.kind=="play" and not _is_tagged(k,1,id),
					"distinct cancel moves nothing, keeps exact deadline, never tags or consumes the once-per-phase use")
				await _press(table._standard_skills[index])
				await _press(table._row.get_node("Hand_%d" % id))
				await _tap_portrait(table._layout_seats[1].face_hit)
			var ids: Array[int] = [id]
			if amount==2:
				await _press(table._row.get_node("Hand_%d" % id2))
				ids.append(id2)
				var third: int = spec.cards[2]
				_check(table._row.get_node("Hand_%d" % third).disabled,"third hand card is disabled at max, chosen cards remain clickable")
			await _tap_portrait(table._layout_seats[7].face_hit)
			_check(table._skill_input.picked==ids and table._skill_input.seat==7 and not table._flow.get_node("ConfirmAction").disabled
				and _physical(k)==physical and host._clock_end==clock and replies.size()==(3 if cancel_first else 1),
				"card/portrait can be adjusted in same draft and same clock, until exactly one confirm")
			await _photo_frame("03-1179-two-and-portrait-1334x750" if amount==2 else "02-1179-one-and-portrait-1334x750")
			await _press(table._flow.get_node("ConfirmAction"))
			_check(replies.size()==(4 if cancel_first else 2) and rejected.is_empty()
				and replies.back()==Edit.option_id(ids,7) and ids.all(func(card: int) -> bool: return _is_tagged(k,7,card))
				and not table._layout_seats[1]._picked and k._players[0].weapon==EQUIP
				and Replay.validate_replay(k.replay_record(), true).ok,
				"single real confirm transfers exactly the drafted cards to final recipient and replay remains valid")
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
		_rule_case(1,7)
		_rule_case(2,1)
	else:
		root.size = Vector2i(1334,750)
		await _live_case(1,true)
		await _live_case(2,false)
	print("PC_KUJIAN_1179_ACTIVE_GIFT_", "PASS" if _errors.is_empty() else "FAIL")
	quit(int(not _errors.is_empty()))
