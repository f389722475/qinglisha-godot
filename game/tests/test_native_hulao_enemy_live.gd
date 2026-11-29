extends "res://tests/test_native_activity_list_guide_live.gd"

const EnemyArchive := preload("res://presentation/original_pc/front/hulao_enemy_archive.gd")
const Enemy := preload("res://presentation/original_pc/front/hulao_enemy_view.gd")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in args
			and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),"fresh Windows capture"):return
	create_timer(65.0).timeout.connect(func()->void:ck(false,"Hulao enemy modal timed out"))
	AudioServer.set_bus_mute(0,true)
	root.size=Vector2i(1334,750)
	app=(load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",18) or not await tap("EnterGame") or not await wait_for("login"):return
	if not await signin("hulao-enemy-archive-045-fixture",PASS_A):return
	Prefs.live().choose_motion("off")
	if not await tap("Event") or not await wait_for("activity"):return
	var view := app._activity_view as View
	if not ck(view._page=="list" and view._body.get_child_count()==3 and not is_instance_valid(btn("HulaoEnemyInfo")),"ordinary ActivityScene keeps sole actual local card, no fictional tabs"):return
	if not await tap("HulaoActivity"):return
	var room := view._body
	var button := btn("HulaoEnemyInfo")
	var guide := btn("HulaoGuide")
	var start := btn("HulaoStart")
	if not ck(view._page=="hulao" and is_instance_valid(button) and is_instance_valid(guide)
			and button.position==guide.position+Vector2(228,0)
			and button.get_child(0).texture.resource_path.ends_with("img_hlg_qingdi.png"),"source enemy art and third action slot in actual room"):return
	await _draw("01-hulao-room-with-enemy-button.png")
	if not await tap("HulaoEnemyInfo"):return
	var dlg := view._enemy_layer as Enemy
	if not ck(dlg!=null and view._body==room and view._page=="hulao" and view._guide_layer==null
			and view._back.disabled and room.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED
			and room.focus_behavior_recursive==Control.FOCUS_BEHAVIOR_DISABLED and dlg._scope.text.contains("历史资料")
			and app._front_audio.effects.stream==app._front_audio._tracks.get("MidButton"),"enemy opens over the same room with native cue, modal input and historical scope"):return
	if not ck(dlg._expanded==-1 and dlg._panel==null and dlg._shade.color.a==0.75 and dlg._clip.clip_contents
			and dlg._clip.size==Vector2(view._area.size.x,518) and dlg._row.position.x==(dlg._clip.size.x-862.0)*0.5
			and dlg._title.size==Vector2(464,99) and dlg._cards.size()==4, "collapsed row uses exact clip height, title, shade and centered width"):return
	for i in EnemyArchive.ROWS.size():
		var face := dlg._cards[i]
		var expected: Array = [[7151,"01","虓虎无双",5],[7152,"04","怒焰焚天",5],[7153,"02","魔临渊薮",4],[7154,"03","神威飞将",4]][i]
		if not ck(face.name=="HulaoEnemyCard%d"%expected[0] and face.size==Vector2(208,518)
				and face.position==Vector2(i*218+(416 if i>0 else 0),0)
				and face.get_child(0).texture.resource_path.ends_with("lvbu%s.png"%expected[1])
				and face.get_node("EnemyPrintedName").text.replace("\n","")==expected[2]
				and face.get_node("EnemyPrintedHp").text=="x6","installed historical row %s, portrait and printed base HP" % expected[0]):return
		if not await tap(String(face.name)):return
		var list := dlg._panel.get_node("EnemyDescriptionScroll/EnemySpellDescriptions") as VBoxContainer
		if not ck(dlg._expanded==i and dlg._panel.position.x==i*218+188.0 and dlg._panel.size==Vector2(436,518)
				and dlg._panel.scale.x==1.0 and list.get_child_count()==expected[3]
				and not list.get_child(0).get_child(1).text.is_empty(),"read-only skills unfold next to %s without stale panel" % expected[2]):return
		if i==0:
			await _draw("02-enemy-first-description.png")
			var scroll := dlg._panel.get_node("EnemyDescriptionScroll") as ScrollContainer
			var wheel := InputEventMouseButton.new()
			wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
			wheel.pressed=true
			wheel.position=_at(scroll)
			wheel.global_position=wheel.position
			root.push_input(wheel,true)
			await frames(5)
			if not ck(scroll.scroll_vertical>0,"long exact descriptions scroll without moving the card row"):return
	if not await tap("HulaoEnemyCard7154") or not ck(dlg._expanded==-1 and dlg._panel==null,"tap current card closes content and compacts row"):return
	await _draw("03-enemy-four-original-cards.png")
	# Drive 0.30s expansion and guard against a second tap during the motion.
	Prefs.live().choose_motion("full")
	var at := _at(dlg._cards[0])
	_pointer(at,true); _pointer(at,false)
	if not ck(dlg._tween!=null and dlg._panel.scale.x<0.9,"motion setting starts native 0.30s disclosure"):return
	var target := _at(dlg._cards[1])
	_pointer(target,true); _pointer(target,false)
	if not ck(dlg._expanded==0,"switching is locked until expansion finishes"):return
	var deadline := Time.get_ticks_msec()+2000
	while dlg._tween!=null and Time.get_ticks_msec()<deadline:await process_frame
	if not ck(dlg._tween==null and dlg._panel.scale.x==1.0,"expansion settles and unlocks"):return
	Prefs.live().choose_motion("off")
	root.size=Vector2i(1024,768)
	await frames(7)
	if not ck(root.size==Vector2i(1024,768) and dlg.get_rect().is_equal_approx(view._area)
			and dlg._expanded==0 and dlg._panel.scale.x==1.0,"4:3 resize keeps expanded card and fits scrim"):return
	await _draw("04-enemy-expanded-4x3.png")
	var blank := dlg.get_global_transform_with_canvas()*Vector2(16,16)
	at=_at(dlg._cards[0])
	await mouse(at,true)
	await mouse(blank,false)
	if not ck(view._enemy_layer==dlg and dlg._expanded==0,"content-origin drag does not dismiss or toggle"):return
	_pointer(blank,true); _pointer(_at(start),false)
	await frames(5)
	if not ck(view._enemy_layer==null and view._body==room and app.state=="activity" and not is_instance_valid(app._board)
			and root.gui_get_focus_owner()==button,"blank-origin release on underlying Start is consumed; same room restored"):return
	if not await tap("HulaoEnemyInfo") or not ck(view._enemy_layer._expanded==-1,"reentry resets the expanded row"):return
	_escape()
	await frames(3)
	if not ck(view._enemy_layer==null and view._page=="hulao" and root.gui_get_focus_owner()==button,"Escape closes only Enemy modal and restores trigger focus"):return
	if not await tap("HulaoGuide") or not ck(view._guide_layer!=null and view._enemy_layer==null,"existing native Guide remains separate and reachable"):return
	_escape()
	if not await tap("ActivityBack") or not ck(view._page=="list" and view._list_tween==null,"back to the original settled activity list"):return
	_write()
	print("NATIVE_HULAO_ENEMY_ARCHIVE_PASS ",proofs.size())
	app.queue_free()
	await frames(10)
	quit(0)
