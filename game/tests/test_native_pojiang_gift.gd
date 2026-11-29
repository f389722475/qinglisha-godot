extends "res://tests/test_native_dengai_target_draft.gd"

const Fu := preload("res://rules/pc_native_sp4_fuqian.gd")
const FU_HERO := 578
const FU_SPELL := 890
const GEAR := 0
const HAND := 1


func _fu_fixture() -> K:
	var heroes := [FU_HERO,3,9,10,14,19,25,28].map(func(n: int) -> String: return R.key(n))
	var prints := {GEAR:["spade",6,"qinggang"],34:["club",2,"bagua"],35:["heart",3,"tao"],36:["spade",4,"sha"]}
	var deck: Array = []
	for i in 150: deck.append(prints.get(i,["heart",2,"shan"]))
	var k := K.new()
	var ok := k.start_military_hero_batch(81,heroes[0],A.EIGHT,
		{"heroes":heroes,"roles":A.roles(A.EIGHT),"deck":deck},R.REVISION_B5_V1)
	ok = ok and _advance_to(k,0,"play") and _engine_pick(k,"use",GEAR,0) and _advance_to(k,0,"play")
	# JueYong temporarily catches own equipment. Let its real end-phase
	# replay equip the weapon, then go around naturally to the next turn.
	ok = ok and GEAR in Fu.L.pile(k,0,Fu.JUE) and _engine_pick(k,"end")
	ok = ok and _advance_to(k,1,"play") and _advance_to(k,0,"play")
	return k if _check(ok and k._players[0].weapon==GEAR and HAND in k._players[0].hand,"real JueYong replay legally equips weapon by second play") else null


func _fu_group_check(k: K, id: int, recipient: int, hp: int, before: Array, draw: Array) -> bool:
	var after: Array = k._players[0].hand.filter(func(card: int) -> bool: return card not in before)
	return id in k._players[recipient].hand and id not in k._players[0].hand \
		and k._players[0].weapon==(-1 if id==GEAR else GEAR) and k._players[0].hp==hp-1 \
		and after==draw and k._hero_turn.sp4_po_cards==after


func _rule_case(card: int) -> void:
	var k := _fu_fixture()
	var old := _fu_fixture()
	if k == null or old == null: return
	var hp: int = k._players[0].hp
	var held: Array = k._players[0].hand.duplicate()
	var draw := k._deck.slice(0,3)
	if not _check(_engine_pick(k,Fu.PLAY,-1,-1,Fu.PO) and _engine_pick(old,Fu.PLAY,-1,-1,Fu.PO),"natural 890 opener"): return
	var d: Dictionary = k.view_for(0).decision
	var spec: Dictionary = d.get("pc_material_edit",{})
	if not _check(d.stage=="give" and spec.get("min")==1 and spec.max==1 and spec.targets_after_material
			and spec.cards.has(HAND) and spec.cards.has(GEAR) and not spec.cards.has(4)
			and 0 not in spec.targets and spec.targets.has(1) and k.view_for(1).decision.is_empty(),"exact private draft uses own real hand/equip and other players"): return
	var fp := k.fingerprint()
	var ids: Array[int] = [card]
	var wire := Edit.option_id(ids,1)
	for bad: String in ["1:", "0:%d"%card, "9:%d"%card, "1:4", "1:0,1","1:01","1:1,1"]:
		_check(not _pay(k,Edit.PREFIX+bad) and fp==k.fingerprint(),"invalid costs/target/count rejected without state change")
	_check(not k.submit(1,d.request_id,d.revision,wire).ok and not k.submit(0,d.request_id-1,d.revision,wire).ok
		and fp==k.fingerprint(),"wrong actor/stale revision cannot pay")
	var past: int = k.replay_record().commands.size()
	if not _check(_pay(k,wire) and _engine_pick(old,"sp4_po_give",card),"single grouped reply and legacy card step both accepted"): return
	_check(not old.view_for(0).decision.has("pc_material_edit") and old.view_for(0).decision.get("stage")=="peer",
		"old peer step remains independently replayable, no new draft there")
	if not _engine_pick(old,"sp4_po_peer",-1,1): return
	_check(_fu_group_check(k,card,1,hp,held,draw) and _physical(k)==_physical(old)
		and k.replay_record().commands.back().option==wire and k.replay_record().commands.size()==past+1,
		"exact gift, 3 physical draws, 1 HP loss, and old/new same settlement")
	_check(k.audit_zones().is_empty() and old.audit_zones().is_empty()
		and Replay.validate_replay(k.replay_record(),true).ok and Replay.validate_replay(old.replay_record(),true).ok,
		"both replays conserve all card zones")


func _snapshot(name: String) -> void:
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(_out.path_join(name+".png"))==OK,"captured "+name)


func _window_gift(which: int) -> void:
	var k := _fu_fixture()
	if k == null: return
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
		if not host.local_choice(request, revision, id): rejects.append(id))
	host._begin_live(k,A.EIGHT)
	for _i in 10: await process_frame
	var before := _physical(k)
	var life: int = k._players[0].hp
	var held: Array = k._players[0].hand.duplicate()
	var draw := k._deck.slice(0,3)
	var end := host._clock_end
	var index: int = host.current_view().players[0].native_skill_buttons.find_custom(func(b: Dictionary) -> bool: return b.spell==FU_SPELL)
	if _check(index>=0,"real FuQian skill rail"):
		await _press(table._standard_skills[index])
		var d: Dictionary = k.view_for(0).decision
		if _check(replies.size()==1 and d.has("pc_material_edit") and table._skill_input.mode=="material_edit"
				and table._flow.get_child_count()==2 and table._flow.has_node("SkillCancel")
				and table._flow.get_node("ConfirmAction").disabled and table._layout_seats[1].disabled
				and table._prompt.text=="你可发动破降，交给1名角色1张牌，发动相应效果" and table._self_timebar.visible
				and table._row.get_node_or_null("Hand_0")==null and not table._layout_seats[0].equipment.get_node("Weapon").disabled,
				"opens without extra confirm, real equipment slot not duplicated, targets initially inactive"):
			await _tap_portrait(table._layout_seats[1].face_hit)
			_check(table._skill_input.seat==-1 and not table._pc_modal_open(),"premature portrait tap doesn't open a modal")
			await _press(table._row.get_node("Hand_1"))
			_check(table._skill_input.picked==[HAND] and not table._layout_seats[1].disabled and table._layout_seats[0].disabled
				and table._flow.get_node("ConfirmAction").disabled,"first card allows non-self target; cannot confirm without one")
			await _tap_portrait(table._layout_seats[1].face_hit)
			if which==GEAR:
				await _press(table._flow.get_node("SkillCancel"))
				_check(replies.size()==2 and replies.back().begins_with("pass:") and _physical(k)==before
					and k.view_for(0).decision.kind=="play" and host._clock_end==end,
					"distinct cancel returns to play without use, cost or new clock")
				await _press(table._standard_skills[index])
				await _press(table._row.get_node("Hand_1"))
				await _tap_portrait(table._layout_seats[1].face_hit)
				await _press(table._layout_seats[0].equipment.get_node("Weapon"))
			var count := replies.size()
			_check(table._skill_input.picked==[which] and table._skill_input.seat==1 and rejects.is_empty()
				and _physical(k)==before and host._clock_end==end and not table._flow.get_node("ConfirmAction").disabled,
				"physical equipment may replace hand card without extra stage, no cost before confirm")
			await _snapshot("02-890-equip-and-target-1334x750" if which==GEAR else "01-890-hand-and-target-1334x750")
			await _press(table._flow.get_node("ConfirmAction"))
			var ids: Array[int] = [which]
			_check(replies.size()==count+1 and replies.back()==Edit.option_id(ids,1) and rejects.is_empty()
				and _fu_group_check(k,which,1,life,held,draw) and Replay.validate_replay(k.replay_record(),true).ok,
				"only one confirm submits, tangible transfer/draw/HP and saved replay")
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
		_rule_case(HAND)
		_rule_case(GEAR)
	else:
		root.size = Vector2i(1334,750)
		await _window_gift(HAND)
		await _window_gift(GEAR)
	print("PC_POJIANG_890_ACTIVE_GIFT_", "PASS" if _errors.is_empty() else "FAIL")
	quit(int(not _errors.is_empty()))
