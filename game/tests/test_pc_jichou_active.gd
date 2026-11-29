extends "res://tests/test_native_dengai_target_draft.gd"

const Book := preload("res://rules/pc_native_sp4_strategy_book.gd")
const Trick := preload("res://presentation/original_pc/table/virtual_trick_draft.gd")
const Tiles := preload("res://presentation/original_pc/hand/card_tile.gd")
const JI := 1192
const VIRTUAL := 1073741821


func _ji_match(form := K.NATIVE_077_CAST_RULES, with_weapon := false) -> K:
	var heroes := [758,3,9,10,14,19,25,28].map(func(n: int) -> String: return R.key(n))
	var prints := {0:"wuzhong",1:"wuzhong",2:"tiesuo",3:"jiedao",4:"zhuge",5:"juedou",6:"wugu",7:"huogong",8:"guohe",9:"shunshou",34:"wuzhong"}
	var deck: Array = []
	for i in 150: deck.append(["heart",i%13+1,prints.get(i,"shan")])
	var k := K.new()
	k._military_form_revision = form
	var ok := k.start_military_hero_batch(81,heroes[0],A.EIGHT,
		{"heroes":heroes,"roles":A.roles(A.EIGHT),"deck":deck},R.REVISION_B5_V1)
	if with_weapon:
		ok = ok and _advance_to(k,1,"play") and _ji_submit(k,"use","",4,1,1) and _advance_to(k,0,"play")
	return k if _check(ok and _advance_to(k,0,"play"),"natural normal military8 opens Jiang Ji play") else null


func _ji_submit(k: K, action: String, key := "", card := -2, target := -2, actor := 0) -> bool:
	var d: Dictionary = k.view_for(actor).decision
	for o: Dictionary in d.get("options", []):
		if o.action==action and (key.is_empty() or o.skill==key or o.effective==key) 			and (card==-2 or int(o.card)==card) and (target==-2 or int(o.target)==target):
			return k.submit(actor,d.request_id,d.revision,o.id).ok
	return false


func _red(k: K, seat: int, id: int) -> bool:
	return k.view_for(seat).hand.any(func(face: Dictionary) -> bool: return face.id==id and JI in face.get("native_red_tags",[]))

func _rule_cases() -> void:
	var k := _ji_match()
	var old := _ji_match(K.NATIVE_076_CAST_RULES)
	if k==null or old==null: return
	if not _check(_ji_submit(k,Book.PLAY,Book.JI) and k.view_for(0).decision.stage==Book.MENU
			and _ji_submit(k,"book_branch_use") and k.view_for(0).decision.stage==Book.MAGIC,
			"real menu opener and ordinary trick naming stage"): return
	var fp := k.fingerprint()
	var d: Dictionary = k.view_for(0).decision
	var aim := Trick.new()
	if not _check(aim.arm("wuzhong",d.options,true) and aim.selected().target==0 and not aim.toggle(1)
		and k.fingerprint()==fp and Book.records(k._players[0]).is_empty(),
		"self/no-target card-name preview is not a state mutation"): return
	if not _check(_pay(k,aim.selected().id) and _advance_to(k,0,"play") and Book.records(k._players[0])==["wuzhong"]
			and _red(k,0,0) and _red(k,0,1) and _red(k,0,34) and not _red(k,0,2),
			"actual virtual confirm records the name; prior and newly drawn holders get RED, not other card names"): return
	if not _check(_ji_submit(k,Book.PLAY,Book.JI) and _ji_submit(k,"book_branch_gift"),
			"gift fork remains legal after own use has already been consumed"): return
	d = k.view_for(0).decision
	var spec: Dictionary = d.get("pc_material_edit",{})
	if not _check(spec.get("cards",[])==[0,1,34] and spec.max==3 and 1 in spec.targets and 0 not in spec.targets
			and spec.hint==Book.GIFT_HINT and not spec.has("targets_after_material"),"one private group draft, all eligible own copies and only other recipients"): return
	fp=k.fingerprint()
	for bad: String in ["0:0","1:","1:2","1:0,0","1:4","9:0"]:
		_check(not _pay(k,Edit.PREFIX+bad) and fp==k.fingerprint(),"illegal card/seat group rejected without state change")
	var picked: Array[int] = [0,1]
	var id := Edit.option_id(picked,1)
	_check(not k.submit(1,d.request_id,d.revision,id).ok and not k.submit(0,d.request_id-1,d.revision,id).ok,
		"other actor or stale request cannot send")
	if not _check(_ji_submit(k,"book_back") and k.view_for(0).decision.stage==Book.MENU and _red(k,0,0)
			and _ji_submit(k,"book_branch_gift") and _pay(k,id) and _advance_to(k,0,"play"),
			"gift cancellation returns to menu and no effects; one subsequent legal group sends"): return
	_check(0 in k._players[1].hand and 1 in k._players[1].hand and _red(k,0,34)
		and not _red(k,1,0) and not _red(k,1,1)
		and _ji_submit(k,"end") and _advance_to(k,1,"play") and _ji_submit(k,"use","wuzhong",0,1,1)
		and k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(),true).ok,
		"recipient can actually use gifted name and does not inherit a foreign record")
	if not _check(_ji_submit(old,Book.PLAY,Book.JI) and old.view_for(0).decision.stage=="cast"
		and _ji_submit(old,"b4_cast","wuzhong") and _advance_to(old,0,"play")
		and _ji_submit(old,Book.PLAY,Book.JI) and old.view_for(0).decision.stage=="give"
		and not old.view_for(0).decision.has("pc_material_edit")
		and _ji_submit(old,"book_toggle","",0) and _ji_submit(old,"book_send") and _ji_submit(old,"book_peer","",-1,1)
		and 0 in old._players[1].hand and Replay.validate_replay(old.replay_record(),true).ok,
		"v18 explicit historical use/gift receipts still replay in existing order"): return
	var armed := _ji_match(K.NATIVE_077_CAST_RULES,true)
	if armed==null or not _check(_ji_submit(armed,Book.PLAY,Book.JI) and _ji_submit(armed,"book_branch_use"),"legal military fixture for sequential and multi-target routes"): return
	d=armed.view_for(0).decision
	_check(aim.arm("wugu",d.options,true) and aim.selected().targets.size()>1 and not aim.toggle(1)
		and aim.arm("juedou",d.options,false) and aim.selected().is_empty() and not aim.toggle(0) and aim.toggle(1)
		and aim.selected().target==1 and aim.arm("tiesuo",d.options,false) and aim.toggle(2) and aim.toggle(1)
		and aim.selected().targets.size()==2 and not aim.toggle(3) and aim.toggle(2) and aim.selected().target==1
		and aim.arm("jiedao",d.options,false) and not aim.toggle(2) and aim.toggle(1) and aim.selected().is_empty()
		and aim.toggle(0) and aim.selected().collateral_victim==0 and aim.toggle(1) and aim.picked.is_empty(),
		"actual V.options: global, singleton, unordered Iron Chain, and ordered Borrowed Sword cannot pick invalid peers")


func _screen(name: String) -> void:
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(_out.path_join(name+".png"))==OK,"capture "+name)


func _red_pixels(table, host: Session) -> void:
	var tile := table._row.get_node_or_null("Hand_0") as Tiles
	var twin := table._row.get_node_or_null("Hand_2") as Tiles
	var tex := Tiles._red_tag_textures.get(JI) as Texture2D
	if not _check(tile!=null and twin!=null and tile._hand_red_tags==[JI] and twin._hand_red_tags.is_empty()
		and tex!=null and tex.get_size()==Vector2(67,29) and tex.resource_path.ends_with("/card_tag_1192.png"),
		"actual recorded physical tile uses the exact RED PNG; same-hand negative control is clean"): return
	await RenderingServer.frame_post_draw
	var live := root.get_texture().get_image()
	_check(live.save_png(_out.path_join("05-1192-real-red-tag-1334x750.png"))==OK,"capture source tag on physical Wuzhong")
	var control := host.current_view().duplicate(true)
	for f: Dictionary in control.hand:
		if f.id==0: f.erase("native_red_tags")
	table.apply_view(control)
	await RenderingServer.frame_post_draw
	var blank := root.get_texture().get_image()
	_check(blank.save_png(_out.path_join("06-1192-same-tile-hidden-tag-1334x750.png"))==OK,"capture same physical tile as render-only control")
	var origin := Vector2i(tile.get_global_transform_with_canvas() * (Vector2(0,Tiles.FACE.y*0.5+25.0-14.5)*tile._unit))
	var extent := Vector2i((tex.get_size()*tile._unit).ceil())
	var delta := 0
	for x in extent.x:
		for y in extent.y:
			var point := origin+Vector2i(x,y)
			if Rect2i(Vector2i.ZERO,live.get_size()).has_point(point):
				delta += int(live.get_pixelv(point)!=blank.get_pixelv(point))
	print("PC_1192_RED_PIXELS changed=",delta," origin=",origin," extent=",extent)
	_check(delta>30 and table._row.get_node("Hand_0")==tile and tile._hand_red_tags.is_empty(),
		"texture changed actual RED pixels, removal reconciles same real node")
	table.apply_view(host.current_view())
	_check(table._row.get_node("Hand_0")==tile and tile._hand_red_tags==[JI] and twin._hand_red_tags.is_empty(),
		"production view repaint restores only matching physical cards on same tiles")

func _ji_window() -> void:
	var k := _ji_match()
	if k==null: return
	var table = Board.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host := Session.new()
	host.local_pc_play_seconds = 50
	root.add_child(host)
	var replies: Array[String] = []
	var rejects: Array[String] = []
	host.changed.connect(table.apply_view)
	table.choice_requested.connect(func(request: int, revision: int, id: String) -> void:
		replies.append(id)
		if not host.local_choice(request,revision,id): rejects.append(id))
	host._begin_live(k,A.EIGHT)
	for _frame in 10: await process_frame
	var rail: Array = host.current_view().players[0].native_skill_buttons
	var index := rail.find_custom(func(b: Dictionary) -> bool: return b.spell==JI)
	var clock := host._clock_end
	if _check(index>=0,"real 1192 skill rail has one button"):
		await _press(table._standard_skills[index])
		if _check(table._flow.get_child_count()==3 and table._flow.has_node("NativeOption_book_branch_use")
			and table._flow.has_node("NativeOption_pass") and table._flow.get_node("NativeOption_book_branch_gift").disabled
			and table._selected_act_tip.is_visible_in_tree() and table._selected_act_tip.get_parsed_text()==Book.MENU_HINT
			and host._clock_end==clock and replies.size()==1, "menu has original three ordered buttons, unusable gift disabled, exact visible hint"):
			await _screen("01-1192-menu-1334x750")
			await _press(table._flow.get_node("NativeOption_book_branch_use"))
			var magic = table._magic_basic
			if _check(magic.visible and magic._title.texture!=null and magic._title.texture.get_size()==Vector2(105,45)
				and magic._buttons["wuzhong"].visible and not magic._buttons["wuzhong"].disabled
				and magic._buttons["wuxie"].disabled and not magic._buttons["sha"].visible and host._clock_end==clock
				and magic._clock.visible and not table._self_timebar.visible,
				"MagicSkillDlg stock title and right-only Kit cards under same initial clock"):
				var first: TextureButton = magic._buttons[magic._right[0][0]]
				_check(magic._band.size == Vector2(1334, 498) and magic._band.position.y == 126.0
					and first.position == Vector2(351, 200.5)
					and magic._cancel.position + magic._cancel.size * 0.5 == Vector2(997, 489)
					and magic._clock.position == Vector2(353, 522) and magic._hint.position == Vector2(0, 549),
					"right-only native palette: exact first card, 66px cancel layer, one shared timer and tip")
				await _screen("02-1192-trick-palette-1334x750")
				await _press(magic._cancel)
				_check(table._flow.has_node("NativeOption_book_branch_use") and not magic.visible and host._clock_end==clock
					and Book.records(k._players[0]).is_empty(),"cancel palette returns to menu, no ledger or clock change")
				await _press(table._flow.get_node("NativeOption_book_branch_use"))
				var old_count := replies.size()
				var mark_before := k.fingerprint()
				await _press(magic._buttons["wuzhong"])
				var tile := table._row.get_node_or_null("Hand_%d" % VIRTUAL) as Tiles
				if _check(tile!=null and not tile._equipment and not magic.visible and not table._flow.get_node("ConfirmAction").disabled
					and table._self_timebar.visible
					and not _red(k,0,VIRTUAL) and Book.records(k._players[0]).is_empty()
					and replies.size()==old_count and k.fingerprint()==mark_before and host._clock_end==clock,
					"choosing name shows local virtual card; no authority receipt/skill ledger before confirm"):
					await _screen("03-1192-virtual-before-confirm-1334x750")
					await _press(table._flow.get_node("ConfirmAction"))
					_check(replies.size()==old_count+1 and _red(k,0,0) and _red(k,0,1) and _red(k,0,34)
						and table._row.get_node_or_null("Hand_%d" % VIRTUAL)==null,"one actual confirm records name and marks three physical tiles")
					await _red_pixels(table,host)
					await _press(table._standard_skills[index])
					_check(table._flow.get_node("NativeOption_book_branch_use").disabled
						and not table._flow.get_node("NativeOption_book_branch_gift").disabled,
						"native menu shows opposite availability after cast")
					await _press(table._flow.get_node("NativeOption_book_branch_gift"))
					await _tap_portrait(table._layout_seats[1].face_hit)
					_check(table._skill_input.seat==1 and table._flow.get_node("ConfirmAction").disabled,"choose valid recipient first, confirmation waits for cards")
					await _press(table._row.get_node("Hand_0"))
					await _press(table._flow.get_node("SkillCancel"))
					_check(table._flow.has_node("NativeOption_book_branch_gift") and _red(k,0,0)
						and host._clock_end==clock and 0 not in k._players[1].hand,"gift cancel returns with no transfer or time reset")
					await _press(table._flow.get_node("NativeOption_book_branch_gift"))
					await _press(table._row.get_node("Hand_0"))
					await _press(table._row.get_node("Hand_1"))
					await _tap_portrait(table._layout_seats[1].face_hit)
					if _check(table._skill_input.picked==[0,1] and table._skill_input.seat==1
						and not table._flow.get_node("ConfirmAction").disabled and table._prompt.text==Book.GIFT_HINT,
						"1st hand gifts and portraits share same authoritative draft, red tags remain on eligible originals"):
						await _screen("04-1192-gift-two-recorded-cards-1334x750")
						var pre := replies.size()
						await _press(table._flow.get_node("ConfirmAction"))
						_check(replies.size()==pre+1 and replies.back()=="pc_material_commit:1:0,1" and rejects.is_empty()
							and not _red(k,1,0) and not _red(k,1,1) and _red(k,0,34) and 0 in k._players[1].hand
							and k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(),true).ok,
							"one legal live transfer retains sender's last marked copy and no sign for receiver")
	host.stop()
	host.queue_free()
	table.queue_free()
	await process_frame


func _ji_aim_window() -> void:
	var k := _ji_match(K.NATIVE_077_CAST_RULES,true)
	if k==null: return
	var table = Board.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host := Session.new()
	host.local_pc_play_seconds=50
	root.add_child(host)
	var replies:Array[String]=[]
	var rejects:Array[String]=[]
	host.changed.connect(table.apply_view)
	table.choice_requested.connect(func(request:int,revision:int,id:String)->void:
		replies.append(id)
		if not host.local_choice(request,revision,id): rejects.append(id))
	host._begin_live(k,A.EIGHT)
	for _i in 10: await process_frame
	var rail: Array = host.current_view().players[0].native_skill_buttons
	var i := rail.find_custom(func(b: Dictionary) -> bool: return b.spell==JI)
	if _check(i>=0,"real normal readied enemy weapon can test JiChou targeted tricks"):
		await _press(table._standard_skills[i])
		await _press(table._flow.get_node("NativeOption_book_branch_use"))
		var magic=table._magic_basic
		await _press(magic._buttons["tiesuo"])
		var n := replies.size()
		var fp := k.fingerprint()
		await _tap_portrait(table._layout_seats[2].face_hit)
		await _tap_portrait(table._layout_seats[1].face_hit)
		_check(table._book_trick.picked==[2,1] and table._layout_seats[2]._picked and table._layout_seats[1]._picked
			and table._book_trick.selected().targets.size()==2 and not table._flow.get_node("ConfirmAction").disabled,
			"picked two real portraits in either order for Iron Chain, both visually selected")
		await _tap_portrait(table._layout_seats[3].face_hit)
		_check(table._book_trick.picked==[2,1] and not table._pc_modal_open(),"illegal third portrait neither alters aim nor covers draft")
		await _screen("07-1192-iron-chain-two-real-portraits-1334x750")
		await _tap_portrait(table._layout_seats[2].face_hit)
		_check(table._book_trick.picked==[1] and not table._layout_seats[2]._picked
			and replies.size()==n and k.fingerprint()==fp and not table._prompt.text.contains("重铸"),
			"undo one portrait without commit or virtual recast option")
		await _press(table._row.get_node("Hand_%d" % VIRTUAL))
		_check(k.view_for(0).decision.stage==Book.MENU and not table._row.has_node("Hand_%d" % VIRTUAL)
			and Book.records(k._players[0]).is_empty(),"click current virtual card clears target selection and returns to menu")
		await _press(table._flow.get_node("NativeOption_book_branch_use"))
		await _press(magic._buttons["jiedao"])
		await _tap_portrait(table._layout_seats[2].face_hit)
		_check(table._book_trick.picked.is_empty() and not table._pc_modal_open()
			and table._flow.get_node("ConfirmAction").disabled,"borrowed sword cannot choose victim first")
		await _tap_portrait(table._layout_seats[1].face_hit)
		_check(table._book_trick.picked==[1] and table._flow.get_node("ConfirmAction").disabled,
			"actual equipped first portrait insufficient, awaits a legal victim")
		await _tap_portrait(table._layout_seats[0].face_hit)
		var selected:Dictionary=table._book_trick.selected()
		if _check(not selected.is_empty() and table._layout_seats[1]._picked and table._layout_seats[0]._picked
			and int(selected.targets[0])==1 and int(selected.collateral_victim)==0,
			"declared sword preview selects actual armed owner then legal self victim"):
			await _screen("08-1192-borrowed-sword-ordered-portraits-1334x750")
			var pre:=replies.size()
			await _press(table._flow.get_node("ConfirmAction"))
			_check(replies.size()==pre+1 and replies.back()==selected.id and "jiedao" in Book.records(k._players[0])
				and rejects.is_empty() and k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(),true).ok,
				"one confirmed stock borrowed sword effect replays with original ordered target receipt")
	host.stop()
	host.queue_free()
	table.queue_free()
	await process_frame

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _out=arg.trim_prefix("--capture-dir=")
	if not _check("--isolated-prefs" in OS.get_cmdline_user_args() and
		(_out.is_empty() or (_out.is_absolute_path() and DisplayServer.get_name()=="Windows")),"isolated execution"):
		quit(2)
		return
	if _out.is_empty(): _rule_cases()
	else:
		root.size=Vector2i(1334,750)
		await _ji_window()
		await _ji_aim_window()
	print("PC_JICHOU_1192_ACTIVE_", "PASS" if _errors.is_empty() else "FAIL")
	quit(int(not _errors.is_empty()))
