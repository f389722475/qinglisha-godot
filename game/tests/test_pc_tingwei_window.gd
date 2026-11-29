extends "res://tests/test_pc_tingwei_rules.gd"
## Production 1334×750 table, real Viewport pointer events and command receipts.
const Scene := preload("res://presentation/original_pc/table/arena.tscn")
const Session := preload("res://application/match_session.gd")
const Prefs := preload("res://application/client_preferences.gd")

var table: Control
var session: Session
var out := ""
var replies: Array[String] = []
var rejected: Array[String] = []


func settle(frames := 4) -> void:
	for _frame in frames: await process_frame


func begin_window(seconds := 60) -> void:
	replies.clear()
	rejected.clear()
	table = Scene.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	session = Session.new()
	session.local_pc_play_seconds = seconds
	root.add_child(session)
	session.changed.connect(table.apply_view)
	table.choice_requested.connect(func(req: int, rev: int, wire: String) -> void:
		replies.append(wire)
		if not session.local_choice(req,rev,wire): rejected.append(wire)
		session._timer.stop())
	session._begin_live(k,M.EIGHT)
	session._timer.stop()
	await settle(9)


func end_window() -> void:
	session.stop()
	session.queue_free()
	table.queue_free()
	await settle()


func mouse(control: Control) -> bool:
	if not check(is_instance_valid(control) and control.is_visible_in_tree(),"production click on visible node"): return false
	var at := control.get_global_transform_with_canvas() * (control.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion,true)
	for down: bool in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = at
		click.global_position = at
		click.pressed = down
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(click,true)
	await settle()
	return true


func frame(stem: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img.save_png(out.path_join(stem+".png"))==OK and img.get_size() == Vector2i(1334,750),"real window "+stem+" "+str(img.get_size())+" viewport="+str(root.size))


func source_portrait() -> void:
	for cancel in [true,false]:
		if not trigger(0,false): return
		await begin_window()
		var before := k.fingerprint()
		if not await mouse(table._layout_seats[1].face_hit):
			await end_window()
			return
		check(table._skill_input.picked_seats == [1] and replies.is_empty() and k.fingerprint()==before,
			"click legal victim once, no pending gameplay receipt")
		await frame("01-source-portrait-selected" if cancel else "02-source-portrait-confirmable")
		if cancel:
			await mouse(table._flow.get_node_or_null("TargetDraftCancel"))
			check(replies==[Draft.CANCEL] and Wei._ting(k,0)==0 and rejected.is_empty(),"cancel source without 4 Ting or forced target reply")
		else:
			await mouse(table._flow.get_node_or_null("ConfirmAction"))
			var target: Array[int] = [1]
			check(replies==[Draft.option_id(target)] and rejected.is_empty()
				and decision().get("stage","")=="thunder_pick" and table._tingwei_dialog==null,
				"one source confirmation; the actor never sees other seat's special chooser")
		await end_window()


func target_empty() -> void:
	if not (trigger(1,false,false,true) and select_target(1)): return
	await begin_window()
	var dialog = table._tingwei_dialog
	if not check(is_instance_valid(dialog) and dialog.visible,"recipient sees private native TingWei modal"):
		await end_window()
		return
	var before := k.fingerprint()
	var end := session._clock_end
	check(dialog._buttons.size()==4 and dialog._buttons[1].disabled and dialog._buttons[3].disabled
		and not dialog._buttons[0].disabled and not dialog._buttons[2].disabled
		and not dialog._confirm.disabled and dialog._clock.visible and dialog._clock.deadline_ms==end
		and not table._self_timebar.visible and table._flow.get_child_count()==0
		and dialog._clock.backdrop.size==Vector2(798,18) and dialog._clock.fill.size==Vector2(830,66)
		and dialog._clock.clipping.position==Vector2(-16,-24) and dialog._clock.fill.position.y==-7,
		"two disabled slots stay visible, own clock only and zero-confirm enabled")
	await frame("03-target-empty-2-and-4-disabled")
	await mouse(dialog._buttons[1])
	await mouse(dialog._buttons[3])
	check(dialog.mask==0 and replies.is_empty() and k.fingerprint()==before,"pressing either disabled option is a noop")
	await mouse(dialog._buttons[0])
	await mouse(dialog._buttons[2])
	check(dialog.mask==5,"allowed selections stay independent")
	await mouse(dialog._buttons[0])
	await mouse(dialog._buttons[2])
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc,true)
	await settle()
	check(dialog.mask==0 and dialog.visible and replies.is_empty() and k.fingerprint()==before
		and session._clock_end==end,"reverse selections and Escape don't submit or reset clock")
	await mouse(dialog._confirm)
	check(replies==[Wei.WEI_PICK+":0"] and rejected.is_empty() and not dialog.visible,
		"zero uses the sole confirm and never reopens")
	await end_window()


func target_timeout() -> void:
	if not (trigger(1,false) and select_target(1)): return
	await begin_window(1)
	var dlg = table._tingwei_dialog
	var before := k.fingerprint()
	if check(is_instance_valid(dlg) and dlg.visible and dlg._clock.visible,"a real one-second room deadline starts with the modal"):
		await create_timer(1.1).timeout
		check(not dlg.visible and replies.is_empty() and k.fingerprint()==before,
			"visual expiry only hides the modal; it never emits an explicit choice")
	await end_window()


func target_gift(equipped: bool) -> void:
	if not (trigger(1,true,equipped) and select_target(1)): return
	await begin_window()
	var dialog = table._tingwei_dialog
	if not check(is_instance_valid(dialog) and dialog.visible,"target modal with all four legal options"):
		await end_window()
		return
	var before := k.fingerprint()
	var end := session._clock_end
	for button in dialog._buttons:
		await mouse(button)
	check(dialog.mask==15 and rejected.is_empty() and replies.is_empty() and Wei._ting(k,1)==4 and k.fingerprint()==before,
		"all four pointer changes stay local; no effects or Ting cost yet")
	session._publish()
	await settle()
	check(dialog.mask==15 and session._clock_end==end,"same live snapshot does not reset the four picks or deadline")
	if not equipped:
		await frame("04-target-four-selected")
	await mouse(dialog._confirm)
	check(replies==[Wei.WEI_PICK+":15"] and not dialog.visible and Wei._ting(k,1)==0
		and table._flow.get_node_or_null("SkillCancel")==null and table._skill_input.mode=="material_edit",
		"single batch receipt closes first window; only gift reply is left")
	var confirm := table._flow.get_node_or_null("ConfirmAction") as Button
	if not check(confirm != null and confirm.disabled,"give confirmation initially gated"):
		await end_window()
		return
	var illegal: Control = table._row.get_node_or_null("Hand_1")
	if illegal != null:
		await mouse(illegal)
	check(table._skill_input.picked.is_empty() and replies.size()==1,"ordinary hand card isn't an equipment payment")
	var chosen: Control = table._layout_seats[0].equipment.get_node_or_null("Weapon") if equipped else table._row.get_node_or_null("Hand_0")
	await mouse(chosen)
	confirm = table._flow.get_node_or_null("ConfirmAction") as Button
	if not check(confirm!=null and not confirm.disabled and table._skill_input.picked==[0]
		and table._prompt.text=="请交给神马超1张指定类别的牌" and replies.size()==1,
		"fixed recipient and legal physical equipment selects without any intermediate receipt"):
		await end_window()
		return
	await frame("06-fixed-caster-equipped" if equipped else "05-fixed-caster-hand-card")
	await mouse(confirm)
	var paid: Array[int] = [0]
	check(replies==[Wei.WEI_PICK+":15",MaterialEdit.option_id(paid,-1)] and rejected.is_empty()
		and 0 in k._players[1].hand and not dialog.visible and not decision().has("pc_tingwei_gift")
		and k.audit_zones().is_empty(),"one true transfer and control returns to the original Sha")
	if equipped:
		await frame("07-original-sha-after-gift")
	await end_window()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out = arg.trim_prefix("--capture-dir=")
	if not check(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
		and out.is_absolute_path() and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),
		"isolated real Windows capture"): quit(2); return
	Prefs.live().choose_motion("off")
	Prefs.live().choose_audio_level("music",0)
	await source_portrait()
	await target_empty()
	await target_timeout()
	await target_gift(false)
	await target_gift(true)
	if not errors: print("PC_081_TINGWEI_WINDOW_PASS")
	quit(1 if errors else 0)
