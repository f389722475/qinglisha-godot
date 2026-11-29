extends "res://tests/test_native_demo_front.gd"
## The production lobby route is entered with real viewport clicks in a Windows D3D12 window.
const Prep:=preload("res://presentation/original_pc/front/army_prepare.gd")
const Session:=preload("res://application/match_session.gd")

func _run()->void:
	var args:=OS.get_cmdline_user_args()
	for arg:String in args:
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and RenderingServer.get_current_rendering_driver_name()=="d3d12"
			and "--isolated-prefs" in args and "--seed=19" in args and out.is_absolute_path()
			and DirAccess.dir_exists_absolute(out),"isolated true Windows D3D12 renderer"):return
	create_timer(70).timeout.connect(func()->void:ck(false,"army prepare test timed out"))
	root.size=Vector2i(1334,750)
	AudioServer.set_bus_mute(0,true)
	AudioServer.add_bus()
	var meter:=AudioServer.get_bus_count()-1
	AudioServer.set_bus_name(meter,"ArmyPreparationMeter")
	var scene:PackedScene=load(ProjectSettings.get_setting("application/run/main_scene"))
	app=scene.instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login"):return
	if not await signin("army-prepare-window-fixture","isolated-local"):return
	Prefs.live().choose_motion("full")
	var start:=await _army_entry()
	if not ck(start!=null,"actual mode menu offers the start control"):return
	var expected_back := String(app.state)
	var first:=_launch_now(start)
	if not ck(first!=null and first.stage=="preparing","prepare enters before a kernel or any picker"):return
	var back:=first.find_child("CancelArmyPreparation",true,false) as BaseButton
	if not ck(back!=null and back.is_visible_in_tree() and first._back.size.x>0,"live back control is actionable during preparation"):return
	var cancel_hit:=back.get_global_transform_with_canvas()*(back.size*0.5)
	_push_click(cancel_hit)
	await frames(4)
	if not ck(app.state==expected_back and app._board==null and not is_instance_valid(first),
			"confirmed cancellation frees page and cannot receive a stale preparation callback"):return
	start=await _army_entry()
	if not ck(start!=null,"reopening the same arrange route survives cancellation"):return
	var second:=_launch_now(start)
	var host:=app._board as Control
	if not ck(second!=null and host!=null and host._session.current_view().is_empty()
			and host._table==null and app.find_child("MilitaryPicker",true,false)==null,
			"second real click starts preparation with no actionable battle view"):return
	second._audio.bus="ArmyPreparationMeter"
	await _draw("01-local-preparation.png")
	if not await _stage(second,"ready_motion",10.0):return
	if not ck(second._timeline!=null and second._timeline.get_animation(&"native").get_length() > 4.5
			and second._timeline.get_animation(&"native").get_length() < 4.52
			and not second._back.visible and second._lineup.is_empty()
			and second._resources.has(Prep.Art.path_for(Prep.FRAME)),
			"the real 270-end-frame authored clip runs before exposing any lineup"):return
	var cue := second._audio.stream as AudioStreamMP3
	var original := Prep.Art.get_local(Prep.BASE+"pipei2.mp3") as AudioStreamMP3
	if not ck(cue!=null and original!=null and cue.data==original.data and not cue.loop,
		"completion clip plays the native one-shot cue"):return
	if AudioServer.get_driver_name()=="WASAPI":
		var sound_until:=Time.get_ticks_msec()+650
		var peak:=-200.0
		while Time.get_ticks_msec()<sound_until and peak<=-75.0:
			peak=maxf(peak,AudioServer.get_bus_peak_volume_left_db(meter,0))
			await process_frame
		proofs.append({"completion_cue_peak_db":peak})
		if not ck(peak>-75.0,"native completion cue reaches the Windows audio mix"):return
	await create_timer(0.5).timeout
	await _draw("02-native-success-clip.png")
	if not await _stage(second,"lineup",12.0):return
	if not ck(second._lineup.size()==8 and host._session.current_view().is_empty()
		and app.find_child("ArmyIdentityHint",true,false)==null,
		"lineup publishes only lobby profiles before any identity caption"):return
	for index:int in 8:
		var card:=second._lineup[index]
		var own := index == second.local_seat
		var art := card.get_node("ProfileCard/" + ("ProfilePortrait" if own else "AnonymousBack")) as TextureRect
		var path := "/portrait_310.png" if own else "/portrait_default.png"
		var caption := str(app.accounts.current.nickname) if own else "%d号  AI" % (index+1)
		if not ck(art.texture!=null and art.texture.resource_path.ends_with(path) and card.accessibility_name==caption
				and card.find_children("*Rank*", "", true, false).is_empty(),
			"seat %d shows only known local profile data or its anonymous fallback, never a rank" % index):return
	root.size=Vector2i(1024,768)
	await create_timer(1.32).timeout
	await _draw("03-ordinary-eight-seats-4x3.png")
	if not await _picker(host):return
	if not _own_hint(host):return
	await _draw("04-private-own-public-lord.png")
	if not await tap("PickerBack"):return
	if not ck(app.state==expected_back and app._board==null,"leave picker returns without starting a fake match"):return
	Prefs.live().choose_motion("off")
	start=await _army_entry()
	var timer:=Time.get_ticks_msec()
	second=_launch_now(start)
	host=app._board as Control
	if not await _picker(host):return
	if not ck(Time.get_ticks_msec()-timer<2600 and not is_instance_valid(second) and _own_hint(host),
		"motion-off bypasses both authored waits without a permanent continue gate"):return
	if not await tap("FreeChoose") or not await tap("Hero_pc_hero_2") or not await tap("ConfirmGeneral") or not await wait_for_army_arena():return
	var s:Session=host._session
	s._timer.stop()
	var view:=s.current_view()
	if not ck(host._page=="arena" and view.players.size()==8 and int(view.seed)==19
		and view.players[0].role=="fan" and view.players[5].role=="zhu"
		and view.players.slice(1).filter(func(p:Dictionary)->bool:return not p.role.is_empty()).size()==1,
		"real first kernel uses the same seat projection and redacts all other roles"):return
	if not ck(app.find_child("ArmyPrepare",true,false)==null and app.find_child("ArmyIdentityHint",true,false)==null,
		"battle mounts once; preparation sound and pregame UI are destroyed"):return
	await _draw("05-real-battle-4x3.png")
	s.stop()
	if not await _check_archive_bypass():return
	app.queue_free()
	await frames(20)
	proofs.append({"complete":true,"driver":RenderingServer.get_current_rendering_driver_name()})
	_write()
	print("PC_NATIVE_ARMY_PREP_PASS ",proofs.size())
	quit(0)


func _army_entry()->BaseButton:
	if app.state=="lobby" and not await tap("Classic"):
		return null
	if btn("Section_army8")!=null:
		if not await tap("Section_army8"):
			return null
		await wait_classic_start_entrance()
		return btn("StartGame")
	return btn("Army8")


func _launch_now(start:BaseButton)->Prep:
	if start==null or start.disabled or not start.is_visible_in_tree():
		return null
	_push_click(start.get_global_transform_with_canvas()*(start.size*0.5))
	return app.find_child("ArmyPrepare",true,false) as Prep


func _push_click(point:Vector2)->void:
	var m:=InputEventMouseMotion.new()
	m.position=point;m.global_position=point
	root.push_input(m,true)
	for down:bool in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=point;e.global_position=point
		e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
		e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(e,true)


func _stage(wait:Prep,value:String,seconds:float)->bool:
	var until:=Time.get_ticks_msec()+int(seconds*1000)
	while is_instance_valid(wait) and wait.stage!=value and Time.get_ticks_msec()<until:
		await process_frame
	return ck(is_instance_valid(wait) and wait.stage==value,"reached "+value)


func _picker(host:Control)->bool:
	var until:=Time.get_ticks_msec()+3600
	while host._page!="picker" and Time.get_ticks_msec()<until:
		await process_frame
	return ck(host._page=="picker" and app.find_child("MilitaryPicker",true,false)!=null
		and host._session.current_view().is_empty(),"existing picker becomes ready automatically before kernel startup")


func _own_hint(host:Control)->bool:
	var hint:=host.find_child("ArmyIdentityHint",true,false) as Control
	return ck(hint!=null and hint.self_role=="fan" and hint.lord_seat==5
		and hint.find_child("LocalIdentityAndPublicLord",true,false).text=="我（反贼）"
		and hint.find_child("Seat_5",true,false).get_meta("position_number")==1,
		"identity hint exposes exactly this viewer's role and the public lord seat")


func _check_archive_bypass()->bool:
	# Build and save one legal terminal record into this disposable profile;
	# the actual replay request still goes through the archive UI and loader.
	app._to_hall()
	var sim:=Session.Kernel.new()
	if not sim.start_military_hero_batch(94,"pc_hero_1",Army.EIGHT,{},Session.Kernel.HeroBatch.REVISION_B5_V1):
		return ck(false,"fixture boot failed")
	for step in 3000:
		var actor:=sim.waiting_seat()
		if actor<0:
			break
		var view:=sim.view_for(actor)
		var op:=KernelAI.pick(view)
		if op.is_empty() or not sim.submit(actor,view.decision.request_id,view.decision.revision,op.id).ok:
			return ck(false,"record generator chose a non-legal option")
	var record:=sim.replay_record()
	var verdict:=Replay.validate_replay(record,false)
	if not ck(verdict.ok and not verdict.winner.is_empty() and record.setup.is_empty(),
			"legal schema-2 Army8 record at the existing terminal boundary"):return false
	var profile:String=app.accounts.replay_dir()
	var prior:=profile.path_join(Army.MODES[Army.EIGHT].replay)
	if not ck(Archive.capture(profile,prior,record,verdict.winner,JSON.stringify(record)).ok,
			"existing isolated archive accepts the normal rule/schema"):return false
	Prefs.live().choose_motion("full")
	if not await tap("HallPlus") or not await tap("LocalReplays") or not await tap("SavedReplay_0"):
		return false
	var host:=app._board as Control
	if not ck(host!=null and host._page=="arena" and host._session.current_view().get("replay",false)
		and host.find_child("ArmyPrepare",true,false)==null and host.find_child("ArmyIdentityHint",true,false)==null
		and host._session.current_view().replay_index==0,
		"real archived replay opens at the first paused frame without preparation, identity caption or live waiting"):return false
	await _draw("06-archive-opens-directly.png")
	return true
