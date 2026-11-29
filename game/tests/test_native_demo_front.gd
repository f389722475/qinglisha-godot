extends SceneTree
## Real Windows input into the configured entry; separate user:// profiles, no online client, passwords or user data.
const Archive:=preload("res://application/local_replay_archive.gd")
const Army:=preload("res://content/pc_military_identity.gd")
const Acc:=preload("res://application/local_demo_accounts.gd")
const Prefs:=preload("res://application/client_preferences.gd")
const KernelAI:=preload("res://rules/identity_ai.gd")
const Replay:=preload("res://rules/replay_codec.gd")
const Display:=preload("res://presentation/display_surface.gd")
const ACCOUNT_A:="../青璃/甲:?"
const ACCOUNT_B:="本地乙"
const PASS_A:="fixture-only-not-a-real-credential"
var app
var out:=""
var wide:=false
var again:=false
var native_layout_only:=false
var front_audio_only:=false
var replay_archive_only:=false
var proofs:Array[Dictionary]=[]
var count:=0

func _initialize()->void:call_deferred("_run")
func ck(ok:bool,what:String)->bool:
	proofs.append({"check":what,"ok":ok})
	if not ok:printerr("FRONT FAIL ",what," | state=",app.state if app else "");_write();quit(1)
	return ok
func _write()->void:
	var f:=FileAccess.open(out.path_join("front-results.json"),FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"driver":AudioServer.get_driver_name(),"window":[root.size.x,root.size.y],"facts":proofs}, "  "))

func frames(n:=3):
	for i in n:await process_frame
func _draw(path:String):
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if not ck(im!=null and im.save_png(out.path_join(path))==OK,"actual framebuffer "+path):return
func btn(id:String)->BaseButton:return app.find_child(id,true,false) as BaseButton
func mouse(p:Vector2,down:bool):
	# The test window is deliberately off-desktop. Feed its cursor motion and button
	# together; do not let the real desktop cursor replace the hover between them.
	var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;m.button_mask=0 if down else MOUSE_BUTTON_MASK_LEFT;root.push_input(m,true)
	var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.position=p;e.global_position=p;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(e,true);await frames(2)
func click_here(p:Vector2)->void:
	# A single queued desktop click in this offscreen viewport. For a real long press/drag
	# the separate mouse() helper below keeps the display frames and audio measurements.
	var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;root.push_input(m,true)
	for down:bool in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.position=p;e.global_position=p;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(e,true)
	await frames(3)
func tap(id:String)->bool:
	if app.state=="classic" and (id.begins_with("Section_") or id.begins_with("Entry_") or id=="StartGame"):
		var motion: Tween=app._classic_view._enter
		if motion and motion.is_running(): await motion.finished
		if id=="StartGame": await wait_classic_start_entrance()
	var b:=btn(id)
	if not ck(b!=null and b.is_visible_in_tree() and not b.disabled,"visible click "+id):return false
	var p:=b.get_global_transform_with_canvas()*(b.size/2);var motion:=InputEventMouseMotion.new()
	motion.position=p;motion.global_position=p;root.push_input(motion,true)
	var over:=root.gui_get_hovered_control();var over_name:=str(over.name) if over else "(none)"
	var seen:=[false];b.pressed.connect(func()->void:seen[0]=true,CONNECT_ONE_SHOT)
	await click_here(p)
	if id in ["HallPlus","DrawerClose"]:await create_timer(0.18).timeout
	if not seen[0]:proofs.append({"no_pressed":id,"pointer":[p.x,p.y],"hover":over_name,"overlay":str(app._overlay.name) if is_instance_valid(app._overlay) else ""})
	return true
func wait_classic_start_entrance()->void:
	var intro: AnimationPlayer=app._classic_view._creation
	if intro and intro.is_playing(): await intro.animation_finished
func _reveal_setting(id: String) -> Control:
	var n: Control = app._overlay.find_child(id, true, false)
	var scroll: ScrollContainer = app._overlay.find_child("NativeSettingsScroll", true, false)
	scroll.ensure_control_visible(n)
	await frames()
	return n
func wait_for_army_picker()->bool:
	var cutoff:=Time.get_ticks_msec()+14000
	while is_instance_valid(app._board) and app._board._page in ["prepare","army_identity"] and Time.get_ticks_msec()<cutoff:
		await process_frame
	return ck(is_instance_valid(app._board) and app._board._page=="picker", "Army8 preparation delivers a real picker")
func wait_for_army_arena()->bool:
	var cutoff:=Time.get_ticks_msec()+18000
	while is_instance_valid(app._board) and app._board._page in ["army_skin","army_brief"] and Time.get_ticks_msec()<cutoff:
		await process_frame
	return ck(is_instance_valid(app._board) and app._board._page=="arena","Army8 completed its post-draft stages")

func wait_for(key:String,secs:=3.0)->bool:
	var until:=Time.get_ticks_msec()+int(secs*1000)
	while app.state!=key and Time.get_ticks_msec()<until:await process_frame
	return ck(app.state==key,"reached "+key)
func fill(field:String,txt:String)->void:
	var n:LineEdit=app.find_child(field,true,false);var p:=n.get_global_rect().get_center()
	await click_here(p);n.select_all()
	for i in txt.length():
		var e:=InputEventKey.new();e.pressed=true;e.unicode=txt.unicode_at(i);root.push_input(e,true)
		var up:=e.duplicate() as InputEventKey;up.pressed=false;root.push_input(up,true)
	await frames(2)
func collection_query(value: String) -> bool:
	if btn("SearchRun")==null and not await tap("CollectionSearchSubmit"): return false
	await fill("SearchQuery",value)
	return await tap("SearchRun")


func signin(who:String,pw:String)->bool:
	await fill("Account",who);await fill("Password",pw)
	if not await tap("LoginSubmit"):return false
	if not await wait_for("lobby"):return false
	var deadline := Time.get_ticks_msec()+2000
	while app._hall._arrival != null and Time.get_ticks_msec()<deadline:await process_frame
	return ck(app._hall._arrival == null,"lobby arrival settled")

func _check_retail_layout()->void:
	create_timer(45).timeout.connect(func()->void:push_error("native display test timed out");quit(1))
	var baseline:=Vector2i(1334,750)
	if not ck(root.size==baseline and root.content_scale_size==baseline and app._stage.size==Vector2(baseline)
		and root.content_scale_mode==Window.CONTENT_SCALE_MODE_DISABLED,
		"startup uses one 1334x750 PC design surface"):return
	if not await tap("EnterGame") or not await wait_for("login") or not await signin("native-layout-qa",PASS_A):return
	var prefs:=Prefs.live()
	prefs.choose_aspect("21:9")
	prefs.choose_resolution("window","1280x720")
	prefs.choose_resolution("render","3840x2160")
	await frames()
	if not ck(prefs.aspect=="21:9" and prefs.resolution_for("window")=="1280x720"
		and root.size==baseline and root.content_scale_size==baseline,"legacy presets survive in the isolated config but cannot override original PC rendering"):return
	if not await tap("HallPlus") or not await tap("LobbySettings"):return
	var reference_text:String=app._overlay.find_child("RetailDisplayBaseline",true,false).text
	if not ck(btn("WindowMode")!=null and btn("WindowResolution")!=null and btn("Aspect")==null
		and reference_text.begins_with("1334 × 750 · 原版设计基准"),
		"system menu offers safe window sizes without a separate render/aspect pipeline"):return
	var fps:=btn("FrameCap") as OptionButton
	if not ck(fps!=null and fps.item_count==4 and btn("VSync")!=null and btn("HDROutput")!=null,
		"frame pacing and HDR do not introduce a second scaling pipeline"):return
	if not ck(prefs.skin_attack_shake, "native legend-skin screen shake defaults on"):return
	if not await tap("SkinAttackShake"):return
	var saved := ConfigFile.new()
	if not ck(not prefs.skin_attack_shake and saved.parse(String(app.accounts.current.prefs)) == OK
			and saved.get_value("display", "skin_attack_shake", true) == false,
			"lobby shake toggle saves the current account's setting independently of motion"):return
	if not ck(prefs.motion == "full", "disabling shake does not disable animation"):return
	await _draw("01-native-display-settings.png")
	if not await tap("Close") or not await tap("DrawerClose"):return
	# Real native client/framebuffer sizes; the 4K case must not be clamped by window chrome.
	root.borderless = true
	if not await _check_pc_projection(false):return
	root.size = Vector2i(1024,768)
	await frames(6)
	if not await tap("Classic") or not await tap("Section_army8") or not await tap("StartGame") or not await wait_for_army_picker() or not await tap("FreeChoose"):return
	if not await _choose_army_test_general() or not await tap("ConfirmGeneral") or not await wait_for_army_arena():return
	var game=app._board
	if not ck(game._session.current_view().players.size()==8,"production military eight, real generals/deal"):return
	if not await _check_pc_projection(true):return
	await _draw("03-native-military-table.png")
	_write()
	print("RETAIL_PC_LAYOUT_PASS")
	quit(0)


func _check_pc_projection(on_table: bool) -> bool:
	# Independent logical extents from the native FIXED_WIDTH / FIXED_HEIGHT contract.
	var cases := [
		[Vector2i(1334,750), Vector2(1334,750), 1.0],
		[Vector2i(1920,1080), Vector2(1334,751), 1920.0/1334.0],
		[Vector2i(1024,768), Vector2(1334,1001), 1024.0/1334.0],
		[Vector2i(1680,720), Vector2(1750,750), 720.0/750.0],
		[Vector2i(1600,720), Vector2(1667,750), 720.0/750.0],
		[Vector2i(3840,2160), Vector2(1334,751), 3840.0/1334.0],
		[Vector2i(1334,750), Vector2(1334,750), 1.0],
	]
	for row: Array in cases:
		var physical: Vector2i = row[0]
		var extent: Vector2 = row[1]
		var scale: Vector2 = Vector2.ONE * float(row[2])
		var viewport_origin := (Vector2(physical)-extent*scale)/2.0
		root.size = physical
		await frames(5)
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		var actual := DisplayServer.window_get_size(root.get_window_id())
		if not ck(actual==physical and frame!=null and frame.get_size()==physical
			and root.get_visible_rect().size==Vector2(physical) and root.get_final_transform().is_equal_approx(Transform2D.IDENTITY),
			"client, input viewport and rendered framebuffer use physical dimensions %s" % physical):return false
		var back: Control = app._back_layer
		var ui: Control = app._board._table if on_table else app._stage
		var xf := root.get_final_transform()*ui.get_global_transform_with_canvas()
		var stage_size := Display.RETAIL_PC
		var expected_origin := (Vector2(physical)-stage_size*scale)/2.0
		if on_table:
			stage_size = extent
			expected_origin = viewport_origin
		proofs.append({"screen": "table" if on_table else "hall", "client": str(physical),
			"logical_size": str(extent), "scale": str(xf.get_scale()), "origin": str(xf.origin)})
		if not ck(ui.size==stage_size and xf.get_scale().distance_to(scale)<0.00001
			and xf.origin.distance_to(expected_origin)<0.002
			and (app._board._display.fitted_rect==app._board._display.safe_rect if on_table else
				back.size==extent and back.position.distance_to(viewport_origin)<0.002 and back.scale.is_equal_approx(scale)),
			"native logical extents, same X/Y scale and centered origin at %s" % physical):return false
		if not on_table and physical in [Vector2i(1024,768), Vector2i(3840,2160)]:
			if not await tap("Characters") or not ck(is_instance_valid(app._overlay) and app._overlay.name=="NativeCollection",
				"projected click opens the real Characters panel at %s" % physical):return false
			if not await tap("Close") or not ck(not is_instance_valid(app._overlay),"projected click returns to resized hall"):return false
		if physical==Vector2i(3840,2160):
			var filename := "02-table-4k.png" if on_table else "02-hall-4k.png"
			if not ck(frame.save_png(out.path_join(filename))==OK,"4K framebuffer "+filename):return false
	return true


func _check_front_audio(bus:int)->void:
	create_timer(18).timeout.connect(func()->void:ck(false,"front audio test timed out"))
	var audio=app._front_audio
	audio.effects.bus="FrontMeter"
	if not ck(app._background.season.film.is_playing() and app._background.season.film.volume_db<=-80.0 and audio.music.playing,
		"seasonal welcome loops muted under independent native BGM"):return
	if not await tap("EnterGame") or not await wait_for("login"):return
	var mark:=btn("RevealPassword").get_node("MaskedMark") as TextureRect
	if not ck(mark.visible and app._password.secret and mark.texture!=null,"password starts masked with native slash"):return
	if not await tap("RevealPassword"):return
	if not ck(not mark.visible and not app._password.secret and audio.effects.stream==null,"eye toggle is silent and removes only the slash"):return
	if not await tap("RevealPassword"):return
	await fill("Account","front-audio-a")
	await fill("Password",PASS_A)
	if not await tap("LoginSubmit") or not await wait_for("lobby"):return
	if not ck(audio.effects.stream!=null and audio.effects.stream.resource_path.ends_with("/HugeButtom.mp3"),
		"sign-in activates original large-button cue"):return
	var cutoff:=Time.get_ticks_msec()+550
	var peak:=-200.0
	while Time.get_ticks_msec()<cutoff:
		peak=maxf(peak,AudioServer.get_bus_peak_volume_left_db(bus,0))
		if peak>-75.0:break
		await process_frame
	if not ck(peak>-75.0,"front cue reaches Windows audio mix"):return
	proofs.append({"front_effect_peak_db":peak})
	var track:=audio.music.stream as AudioStreamMP3
	if not ck(track!=null and track.loop and audio.music.playing and is_equal_approx(audio.music.volume_linear,0.5),
		"hall plays native outgame loop at default 50 percent"):return
	# Capture the cue and music immediately, but click the rail only once its
	# native arrival has made it interactive and brought it inside the viewport.
	var arrival: Tween = app._hall._arrival
	if arrival != null and arrival.is_running(): await arrival.finished
	await frames()
	if not await tap("HallPlus"):return
	var hall=app._hall
	var sheet:Control=hall.sheet
	var panel:Control=sheet.get_node("Panel")
	if not ck(hall._drawer_progress==1.0 and panel.position.y+panel.size.y==sheet.size.y
		and is_equal_approx(sheet.get_node("Dim").color.a,178.0/255.0),
		"drawer reaches bottom edge and retains the native scrim"):return
	if not await tap("LobbySettings"):return
	if not ck(audio.effects.stream.resource_path.ends_with("/MidButton.mp3"),"drawer item has its own native cue"):return
	if not await tap("TabPersonal") or not await tap("HallMotion"):return
	if not ck(not app._hall_season.film.is_playing() and audio.music.playing,
		"motion-off stops video but does not stop hall music"):return
	if not await tap("TabSystem"):return
	var prefs:=Prefs.live()
	var music:=await _reveal_setting("Audio_music")
	var slider:=music.get_node("Volume") as HSlider
	var toggle:=music.get_node("Enabled") as Button
	var xf:=slider.get_global_transform_with_canvas()
	await mouse(xf*Vector2(slider.size.x*0.72,slider.size.y*0.5),true)
	await mouse(xf*Vector2(slider.size.x*0.38,slider.size.y*0.5),false)
	var x:int=prefs.audio_slider_level("music")
	if not ck(x>30 and x<80 and x!=50 and is_equal_approx(audio.music.volume_linear,x/100.0),
		"actual slider contact changes only the music gain live"):return
	await _draw("03-sound-sliders.png")
	await click_here(toggle.get_global_rect().get_center())
	var fx_toggle:=app._overlay.find_child("Audio_effects",true,false).get_node("Enabled") as Button
	await click_here(fx_toggle.get_global_rect().get_center())
	await click_here(xf*Vector2(slider.size.x*0.85,slider.size.y*0.5))
	if not ck(not slider.editable and prefs.audio_slider_level("music")==x and prefs.audio_level("music")==0
		and audio.music.stream_paused and prefs.audio_level("voice")==100 and not audio.effects.playing,
		"checkbox mutes without erasing the setting; disabled slider ignores pointer; voice stays independent"):return
	await _draw("04-music-muted.png")
	if not await tap("Close") or not await tap("DrawerClose"):return
	if not ck(not is_instance_valid(hall.sheet) and not audio.effects.playing,
		"closing motion completes and muted interface is silent"):return
	if not await tap("HallPlus") or not await tap("LobbySettings"):return
	music=await _reveal_setting("Audio_music")
	toggle=music.get_node("Enabled") as Button
	await click_here(toggle.get_global_rect().get_center())
	fx_toggle=app._overlay.find_child("Audio_effects",true,false).get_node("Enabled") as Button
	await click_here(fx_toggle.get_global_rect().get_center())
	if not ck(prefs.audio_level("music")==x and not audio.music.stream_paused and is_equal_approx(audio.music.volume_linear,x/100.0),
		"reopening settings and re-enabling restores the same gain"):return
	if not await tap("Close") or not await tap("DrawerClose"):return
	if not ck(audio.effects.stream.resource_path.ends_with("/PopUp.mp3"),"explicit X uses native close cue"):return
	await create_timer(0.36).timeout
	var saved:=ConfigFile.new()
	if not ck(saved.parse(str(app.accounts.current.prefs))==OK
		and saved.get_value("audio","music",-1)==x and saved.get_value("audio","music_enabled")==true,
		"account persists gain and checkbox independently"):return
	# Re-enable motion for a measured drawer midpoint; the setting above was deliberately off.
	prefs.choose_motion("full")
	await tap("HallPlus")
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT;event.position=Vector2(120,115);event.global_position=event.position
	event.pressed=true;root.push_input(event,true);await frames(2)
	if not ck(is_instance_valid(hall.sheet) and not hall._drawer_closing,"outside press alone doesn't dismiss"):return
	event=event.duplicate() as InputEventMouseButton;event.pressed=false;root.push_input(event,true);await frames(2)
	if not ck(hall._drawer_closing or not is_instance_valid(hall.sheet),"outside release dismisses native drawer"):return
	await create_timer(0.20).timeout
	if not await tap("HallPlus") or not await tap("Logout") or not await tap("Accept"):return
	if not await tap("EnterGame") or not await wait_for("login"):return
	if not await tap("RecentAccounts"):return
	if not ck(audio.effects.stream.resource_path.ends_with("/Pop.mp3"),"recent-account list uses original Pop"):return
	if not await tap("Recent"):return
	if not ck(audio.effects.stream.resource_path.ends_with("/passbutton.mp3"),"choosing account uses original passbutton"):return
	if not await signin("front-audio-a",PASS_A):return
	if not ck(Prefs.live().audio_level("music")==x,"re-login under same account restores audio after logout"):return
	_write()
	print("NATIVE_FRONT_AUDIO_PASS ",proofs.size())
	quit()

func _choose_army_test_general() -> bool:
	var key: String = "Hero_pc_hero_1" if btn("Hero_pc_hero_1") != null else "Hero_pc_hero_2"
	return await tap(key)


func _finish_army_for_archive(seed_value:int)->Dictionary:
	if not await tap("Classic") or not await tap("Section_army8") or not await tap("StartGame"):return {}
	app._board._seed=seed_value
	if not await wait_for_army_picker() or not await tap("FreeChoose") or not await _choose_army_test_general() or not await tap("ConfirmGeneral") or not await wait_for_army_arena():return {}
	var session=app._board._session
	if not ck(app._board._replay_player==null,"live battle does not mount the replay gesture bridge"):return {}
	session._timer.stop()
	var steps:=0
	while session._kernel.waiting_seat()>=0 and steps<3000 and session.current_view().winner.is_empty():
		var actor:int=session._kernel.waiting_seat()
		var v:Dictionary=session._kernel.view_for(actor)
		var op:Dictionary=KernelAI.pick(v)
		if not ck_step(not op.is_empty() and session._kernel.submit(actor,v.decision.request_id,v.decision.revision,op.id).ok):return {}
		steps+=1
	var record:Dictionary=session._kernel.replay_record()
	session._publish()
	await frames(4)
	if not ck(steps>8 and not session.current_view().winner.is_empty() and Replay.validate_replay(record,false).ok,
		"real eight-seat game finishes with strictly reproducible commands (seed %d)"%seed_value):return {}
	if not await tap("FinishedLeave") or not await wait_for("lobby"):return {}
	return record

func _check_replay_archive()->void:
	create_timer(60).timeout.connect(func()->void:ck(false,"replay archive timed out"))
	if not await tap("EnterGame") or not await wait_for("login") or not await signin("archive-fixture-a",PASS_A):return
	if not ck(app.replay_entries().is_empty(),"fresh profile has no archive"):return
	var first:=await _finish_army_for_archive(94)
	if first.is_empty():return
	var archive_dir:String=app.accounts.replay_dir()
	var first_list:Array=app.replay_entries()
	if not ck(first_list.size()==1 and not first_list[0].legacy,"first completed game is archived without duplicating latest"):return
	var second:=await _finish_army_for_archive(95)
	if second.is_empty():return
	var list:Array=app.replay_entries()
	if not ck(list.size()==2 and list[1].id==first_list[0].id and first.hash!=second.hash and int(app.accounts.current.progress.army8)==2,
		"two finished games retain independent archive entries sorted newest first"):return
	var first_id:String=list[1].id
	var digest_path:=archive_dir.path_join(Archive.SUBDIR).path_join(first_id+Archive.SUFFIX)
	var archive_sha:=FileAccess.get_sha256(digest_path)
	if not await tap("HallPlus") or not await tap("LocalReplays"):return
	if not await tap("ReplayFilter_country") or not ck(app._overlay.has_node("ReplayEmpty"),"mode filter has honest empty state"):return
	if not await tap("ReplayFilter_army8"):return
	if not ck(btn("SavedReplay_1").get_meta("record_id")==first_id,"browser exposes the older immutable entry"):return
	await _draw("01-replay-archive.png")
	if not await tap("SavedReplay_1") or not await wait_for("match"):return
	var session=app._board._session
	var player=app._board._replay_player
	if not ck(session.current_view().replay and session._record.hash==first.hash and is_instance_valid(player) and not session._playing,
		"the selected older replay opens paused, not the newer same-mode replay"):return
	await _draw("02-replay-player.png")
	var arena:Control=app._board._table
	var desk:=arena.get_global_transform_with_canvas()*(arena.size*Vector2(0.5,0.52))
	var motion:=InputEventMouseMotion.new()
	motion.position=desk;motion.global_position=desk;root.push_input(motion,true)
	if not ck(root.gui_get_hovered_control()==arena and player.visible and is_equal_approx(player._hide_timer.wait_time,5.0),
		"archive player is initially visible and the real table surface owns the blank desktop point"):return
	await create_timer(4.3).timeout
	if not ck(player.visible and player.modulate.a>0.99,"bar remains up before the 5 s idle deadline"):return
	await create_timer(player._hide_timer.time_left+0.29).timeout
	if not ck(not player.is_visible_in_tree() and session.current_view().replay_index==0,"5 s plus fade removes the bar without advancing paused playback"):return
	await _draw("05-replay-idle-hidden.png")
	await mouse(desk,true)
	await create_timer(0.55).timeout
	await mouse(desk,false)
	await mouse(desk,true)
	motion=InputEventMouseMotion.new()
	motion.position=desk+Vector2(32,0);motion.global_position=motion.position;motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	await mouse(desk,false)
	if not ck(not player.visible,"long press and drag that returns to its origin do not reveal playback controls"):return
	# Opening another control is not a desktop click; existing modal gate
	# must not reset the inner timer/visibility state on the next view.
	var plus:=btn("OriginalPCPlus")
	await click_here(plus.get_node("Icon").global_position)
	await create_timer(0.33).timeout
	if not await tap("PC_settings"):return
	if not ck(app._overlay.name=="MatchSettings" and not arena.native_replay_controls.visible,
		"settings covers the replay transport without activating the hidden bar"):return
	await click_here(desk)
	if not await tap("Close"):return
	if not ck(arena.native_replay_controls.visible and not player.visible,
		"closing settings restores the gate but not the manually independent bar"):return
	await mouse(desk,true)
	await create_timer(0.34).timeout
	await mouse(desk,false)
	if not ck(player.visible and player.modulate.a<0.99,"blank press between 0.3 and 0.5 s still starts the source fade-in"):return
	await create_timer(0.24).timeout
	if not ck(player.modulate.a>0.99 and player._hide_timer.time_left>4.5,"fade-in completes before starting the renewed 5 s deadline"):return
	await _draw("06-replay-tap-reveal.png")
	var slider:=player.get_node("ReplaySpeed") as HSlider
	var hit:=slider.get_global_transform_with_canvas()*Vector2(slider.size.x-2,slider.size.y/2)
	await click_here(hit)
	if not ck(session.current_view().replay_speed==8.0 and session.current_view().replay_index==0,
		"paused speed changes neither cursor nor game state"):return
	if not await tap("ReplayToggle"):return
	var limit:=Time.get_ticks_msec()+650
	while session.current_view().replay_index<3 and Time.get_ticks_msec()<limit:await process_frame
	if not ck(session._playing and session._timer.wait_time<0.06 and session.current_view().replay_index>=3,
		"8x applies to real replay command cadence"):return
	var before_hide:int=session.current_view().replay_index
	await click_here(desk)
	await create_timer(0.23).timeout
	if not ck(not player.visible and session._playing and session.current_view().replay_index>before_hide,
		"blank click hides the bar without stopping or being undone by replay frames"):return
	await click_here(desk)
	await create_timer(0.24).timeout
	if not await tap("ReplayToggle"):return
	var cursor:int=session.current_view().replay_index
	await create_timer(0.18).timeout
	if not ck(not session._playing and session.current_view().replay_index==cursor,"pause halts commands"):return
	if not await tap("ReplayRestart"):return
	if not ck(app._board._replay_player!=player and session._record.hash==first.hash and session._playing
		and session._replay_speed==8.0 and session.current_view().replay_index<cursor,
		"restart rebuilds the table from the same older replay and retains speed"):return
	if not await tap("ReplayToggle"):return
	var prefix:Dictionary=session.current_view()
	if not ck(prefix.decision.is_empty() and not session.local_choice(1,0,"pass") and FileAccess.get_sha256(digest_path)==archive_sha
		and int(app.accounts.current.progress.army8)==2,"playback is read-only and never increases games played"):return
	# Park the synthetic off-desktop cursor before fast-forwarding a full
	# settlement in a single process frame, rather than leaving a tooltip
	# from the previous hit point pending on top of the result buttons.
	motion=InputEventMouseMotion.new()
	motion.position=desk;motion.global_position=desk;root.push_input(motion,true)
	await frames()
	var left:int=session.current_view().replay_size-session.current_view().replay_index
	for i in left:
		session.step_playback()
	await frames(4)
	if not ck(not session.current_view().winner.is_empty() and session._kernel.fingerprint()==first.hash
		and not app._board._replay_player.is_visible_in_tree() and int(app.accounts.current.progress.army8)==2,
		"replay finishes on its original decision hash; settlement covers transport and never adds progress"):return
	await _draw("03-replay-result.png")
	if not await tap("FinishedLeave") or not await wait_for("lobby"):return
	if not await tap("HallPlus") or not await tap("Logout") or not await tap("Accept") or not await tap("EnterGame") or not await wait_for("login"):return
	if not await signin("archive-fixture-b",PASS_A):return
	if not ck(app.replay_entries().is_empty() and Archive.read_entry(app.accounts.replay_dir(),first_id).has("error")
		and Archive.read_entry(archive_dir,"../"+first_id).has("error"),"other account and invalid entry IDs cannot access A's recordings"):return
	var b_dir:String=app.accounts.replay_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(b_dir))
	var legacy:=b_dir.path_join(Army.MODES[Army.EIGHT].replay)
	var raw:=JSON.stringify(first,"",true,true)
	var legacy_file:=FileAccess.open(legacy,FileAccess.WRITE)
	if not ck(legacy_file!=null and legacy_file.store_string(raw),"fixture legacy file exists before migration"):return
	legacy_file.close()
	if not ck(app.replay_entries().size()==1 and app.replay_entries()[0].id=="legacy-army8",
		"legacy-only account can see its original single replay before migration"):return
	var b_new:=await _finish_army_for_archive(95)
	if b_new.is_empty():return
	var b_rows:Array=app.replay_entries()
	if not ck(b_rows.size()==2 and b_rows[1].legacy and Archive.read_entry(b_dir,b_rows[1].id).data.hash==first.hash
		and Archive.read_entry(b_dir,b_rows[0].id).data.hash==b_new.hash,
		"first new game preserves the old latest before updating it"):return
	var corrupt_path:=b_dir.path_join(Archive.SUBDIR).path_join(String(b_rows[1].id)+Archive.SUFFIX)
	var old:=FileAccess.get_file_as_string(corrupt_path)
	var damaged:=FileAccess.open(corrupt_path,FileAccess.WRITE)
	if not ck(damaged!=null and damaged.store_string(old+"x"),"fixture corrupts only the isolated historical entry"):return
	damaged.close()
	if not ck(Archive.read_entry(b_dir,b_rows[1].id).has("error") and not Archive.read_entry(b_dir,b_rows[0].id).has("error"),
		"damaged replay is rejected without affecting a neighboring valid recording"):return
	_write()
	print("NATIVE_REPLAY_ARCHIVE_PASS ",proofs.size())
	quit()

func _run()->void:
	for a:String in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		elif a=="--wide":wide=true
		elif a=="--relaunch":again=true
		elif a=="--native-layout":native_layout_only=true
		elif a=="--front-audio":front_audio_only=true
		elif a=="--replay-archive":replay_archive_only=true
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args() and out.is_absolute_path(),"Windows isolated QA"):return
	var local:=preload("res://appearance/local_resources.gd")
	if not ck(local.path_for("liuli/board/table.jpg").is_empty() and local.path_for("original_pc/../liuli/board/table.jpg").is_empty() and not local.path_for("original_pc/board_surface/table_19_1.jpg").is_empty(),"retail-only runtime rejects archived packs even when installed"):return
	root.size=Vector2i(1600,720) if wide else Vector2i(1334,750)
	# Only mute the harness master; inspect the original effect on a separate meter.
	AudioServer.set_bus_mute(0,true);AudioServer.add_bus();var bus:=AudioServer.get_bus_count()-1;AudioServer.set_bus_name(bus,"FrontMeter")
	var sc:PackedScene=load(ProjectSettings.get_setting("application/run/main_scene"));app=sc.instantiate();root.add_child(app)
	if not await wait_for("welcome",12):return
	if native_layout_only:
		await _check_retail_layout()
		return
	if replay_archive_only:
		await _check_replay_archive()
		return
	if front_audio_only:
		await _check_front_audio(bus)
		return
	var bg=app._background; bg._sound.bus="FrontMeter"
	var paired:=false
	for a:String in OS.get_cmdline_user_args():
		if a.begins_with("--local-front="):paired=true
	if paired:
		var deadline:=Time.get_ticks_msec()+10000
		while not app._link.ready_local and Time.get_ticks_msec()<deadline:await process_frame
		if not ck(app._link.ready_local,"Godot catalog agrees with loopback Node: "+app._link.status):return
	if not ck(bg.native_ready and bg.seasonal and bg.season.key in ["185","186"] and bg.season.film.is_playing() and not bg._skin.visible,"published main plays verified seasonal welcome, not the backup hall image"):return
	await create_timer(0.22).timeout;await _draw("01-welcome.png");var first:float=bg.season.film.stream_position;await create_timer(0.34).timeout
	if not ck(bg.season.film.stream_position>first,"native seasonal welcome advances on display frames"):return
	await _draw("02-welcome-motion.png")
	var enter:=btn("EnterGame").get_global_rect().get_center();var peak:=-200.0;var sec:=0.0
	await mouse(enter,true)
	if not ck(bg._click.visible and not bg._idle.visible and app.state=="welcome","press starts Click.csb before release"):return
	var until:=Time.get_ticks_msec()+400
	while Time.get_ticks_msec()<until:
		await process_frame
		if bg._sound.playing:peak=maxf(peak,AudioServer.get_bus_peak_volume_left_db(bus,0));sec=maxf(sec,bg._sound.get_playback_position())
		if peak> -75 and sec>0.05:break
	if not ck(sec>0.05 and peak> -75 and bg._sound.stream.resource_path.ends_with("/front/enter.mp3"),"authored Enter.mp3 advances on WASAPI at button press"):return
	proofs.append({"peak_db":peak,"seconds":sec})
	await _draw("03-enter-press.png")
	var outside:=InputEventMouseMotion.new();outside.position=Vector2(5,5);outside.global_position=outside.position;outside.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(outside,true)
	await mouse(Vector2(5,5),false);await create_timer(0.65).timeout
	if not ck(app.state=="welcome" and bg._idle.visible,"drag outside cancels; end marker alone does not enter"):return
	if not await tap("EnterGame") or not await wait_for("login"):return
	await _draw("04-account-dialog.png")
	if not ck(app._password.secret and not app._background._button.visible,"modal masks password and hides the underlying action"):return
	if again:
		if not ck(ACCOUNT_A in app.accounts.recent() and ACCOUNT_B in app.accounts.recent(),"cold start sees separate saved account names only"):return
		if not await signin(ACCOUNT_A,"a new nonempty password"):return
		if not ck(Prefs.live().audio_level("voice")==0 and int(app.accounts.current.progress.get("army8",0))==1 and app.accounts.current.nickname=="青璃小将" and app.accounts.current.avatar=="311" and app.accounts.current.hall_theme=="185" and app._hall.nick.text=="青璃小将","cold restart restores A nickname, head, theme, sound, record"):return
		_write();print("NATIVE_DEMO_FRONT PASS cold restart");quit();return
	if not await tap("LoginSubmit"):return
	if not ck(app.state=="login" and app._message.text=="请输入账号和密码","reject empty credentials without leaving native form: "+app._message.text):return
	if not await signin(ACCOUNT_A,PASS_A):return
	if not ck(app.accounts.replay_dir().contains(ACCOUNT_A.sha256_text()) and not app.accounts.replay_dir().contains(ACCOUNT_A),"raw account is never a path"):return
	await create_timer(0.40).timeout;await _draw("05-lobby.png")
	if not ck(app._hall_season.key=="186" and app._hall_season.film.is_playing() and not bg.season.film.is_playing() and app.accounts.current.avatar=="310","186 lobby uses the matched local rig and only one decoder plays"):return
	if not await tap("ProfileName"):return
	await create_timer(0.35).timeout
	if not await tap("EditLocalProfile"):return
	if not ck(app._overlay.name=="LocalProfile" and app._panels._matches.size()>=1200,"nickname and paged native avatar catalog"):return
	await fill("Nickname","作废");if not await tap("Close"):return
	if not ck(app.accounts.current.nickname==ACCOUNT_A,"cancel preserves original display name"):return
	await create_timer(0.35).timeout
	if not ck(app._overlay.name=="NativePersonInfo","editing cancel returns to personal info"):return
	if not await tap("EditLocalProfile") or not await tap("AvatarNext") or not await tap("AvatarPrev"):return
	await _draw("05a-avatar-grid.png")
	await fill("AvatarSearch","311");if not await tap("Avatar_311"):return
	await fill("Nickname","青璃小将");await _draw("05b-profile.png")
	if not await tap("SaveIdentity"):return
	if not ck(app.accounts.current.account==ACCOUNT_A and app.accounts.current.nickname=="青璃小将" and app._hall.nick.text=="青璃小将" and app.accounts.current.avatar=="311","committed identity updates both hall widgets, not the login ID"):return
	await create_timer(0.35).timeout
	if not await tap("Close"):return
	await _draw("05c-lobby-identity.png")
	if not await tap("Ranked") or not await tap("Event"):return
	if not ck(app._note.text=="暂未开放" and app._note.mouse_filter==Control.MOUSE_FILTER_IGNORE and app.state=="lobby","one transparent nonblocking unavailable notice"):return
	await _draw("06-not-available.png")
	await create_timer(1.32).timeout
	if not ck(not is_instance_valid(app._note),"notice fades and disappears"):return
	if not await tap("Landlord") or not await tap("LandlordStart"):return
	if not ck(app._overlay.name=="LocalLandlordRoom" and app._note.text=="暂未开放" and app._board==null,"native 58 entry never starts a substitute rule set"):return
	if not await tap("Close"):return
	if not ck(btn("LobbySettings")==null and btn("Settings")==null,"no stray hall top-right/global settings button"):return
	if not await tap("HallPlus"):return
	await _draw("06b-system-drawer.png")
	if not await tap("Privacy") or not await tap("Close") or not await tap("Resources") or not await tap("VerifyArt"):return
	var cutoff:=Time.get_ticks_msec()+5000
	while btn("VerifyArt").disabled and Time.get_ticks_msec()<cutoff:await process_frame
	var valid_resources:=false
	for label:Label in app._overlay.find_children("*","Label",true,false):
		if label.text.begins_with("校验通过"):valid_resources=true;proofs.append({"local_assets":label.text})
	if not ck(valid_resources,"on-device resource check hashes genuine local files without downloading") or not await tap("Close"):return
	if not await tap("LobbySettings"):return
	if not ck(app._overlay.name=="HallSettingsPanel" and is_instance_valid(app._hall.sheet),"系统 行第 4 个齿轮 opens lobby settings above drawer"):return
	await _draw("06c-lobby-settings.png")
	if not await tap("TabPersonal") or not await tap("Choice_hall_theme") or not await tap("Choice_hall_layout"):return
	if not ck(app.accounts.current.hall_theme=="185" and app.accounts.current.hall_layout=="classic" and app._hall_season.key=="185","theme and distinct native layout switch independently"):return
	if not await tap("Close") or not await tap("DrawerClose"):return
	await create_timer(0.32).timeout;await _draw("06d-alternate-layout.png")
	if not await tap("HallPlus") or not await tap("LobbySettings") or not await tap("TabPersonal") or not await tap("Choice_hall_layout") or not await tap("TabSystem"):return
	var voice:=await _reveal_setting("Audio_voice")
	var voice_toggle:Button=voice.get_node("Enabled")
	await click_here(voice_toggle.get_global_rect().get_center())
	if not await tap("Close") or not await tap("LocalRecords"):return
	if not ck(app._overlay.name=="HallRecords" and app.accounts.current.progress.is_empty(),"new profile has no fictitious match history"):return
	if not await tap("Close") or not await tap("LocalReplays"):return
	if not ck(is_instance_valid(app._overlay.get_node_or_null("ReplayEmpty")) and btn("SavedReplay_0")==null,"new account has no playable phantom recording"):return
	if not await tap("Close") or not await tap("DrawerClose"):return
	if not ck(Prefs.live().audio_level("voice")==0,"native settings changes A voice"):return
	if not await tap("Classic") or not await tap("Section_army8") or not await tap("StartGame") or not await wait_for_army_picker():return
	if not ck(app.state=="match" and app._board._rule_mode==app._board.Army.EIGHT and app._board._page=="picker","classic routes into real eight-seat picker"):return
	if not ck(not app._front_audio.music.playing,"front music stops before entering the match host"):return
	if not await tap("FreeChoose"):return
	var options:Array=app._board.find_children("Hero_pc_hero_*","BaseButton",true,false)
	if not ck(not options.is_empty(),"real native military general cards"):return
	var chosen:BaseButton=null
	for b:BaseButton in options:
		if String(b.name) not in ["Hero_pc_hero_56","Hero_pc_hero_480"] and b.is_visible_in_tree() and b.get_global_rect().intersects(Rect2(Vector2.ZERO,root.get_visible_rect().size)):
			chosen=b;break
	if not ck(chosen!=null,"non-avatar hero in visible selection") or not await tap(String(chosen.name)):return
	var s=app._board._session
	if not ck(s._kernel==null and not btn("ConfirmGeneral").disabled,"portrait selects without entering a match") or not await tap("ConfirmGeneral") or not await wait_for_army_arena():return
	if not ck(app._board._table.scene_file_path=="res://presentation/original_pc/table/arena.tscn","production host mounts the standalone PC board"):return
	if not ck(s._kernel!=null and s.current_view().players.size()==8 and s.military_identity_replay_root==app.accounts.replay_dir(),"eight real seats, account-local replay destination"):return
	await _draw("07-army8.png")
	if not wide:
		s._timer.stop();var steps:=0
		while s._kernel.waiting_seat()>=0 and steps<3000 and s.current_view().winner.is_empty():
			var actor:int=s._kernel.waiting_seat();var v:Dictionary=s._kernel.view_for(actor);var op:Dictionary=KernelAI.pick(v);var d:Dictionary=v.decision
			if not ck_step(not op.is_empty() and s._kernel.submit(actor,d.request_id,d.revision,op.id).ok):return
			steps+=1
		s._publish();await frames(3)
		var file:String=s._replay_path_for(app._board.Army.EIGHT)
		if not ck(steps>0 and not s.current_view().winner.is_empty() and FileAccess.file_exists(file) and Replay.validate_replay(s._kernel.replay_record()).ok and int(app.accounts.current.progress.get("army8",0))==1,"real victory and verified replay saved only for A"):return
		proofs.append({"legal_army_commands":steps,"winner":s.current_view().winner,"replay_sha256":FileAccess.get_sha256(file)})
		await _draw("08-result.png")
	if not wide:
		if not await tap("FinishedLeave"):return
	else:
		if not await _leave_table():return
	if not await wait_for("lobby"):return
	if not ck(app._front_audio.music.playing,"lobby resumes front music after leaving the table"):return
	if not await tap("HallPlus") or not await tap("LocalReplays"):return
	if not wide:
		if not await tap("SavedReplay_0"):return
		if not ck(app.state=="match" and app._board._session.current_view().replay and int(app.accounts.current.progress.army8)==1,"recent native replay opens, never counts as another game"):return
		app._to_hall();await frames(2);if not await tap("HallPlus"):return
	else:
		if not await tap("Close"):return
	if not await tap("Logout") or not await tap("Accept") or not await tap("EnterGame") or not await wait_for("login"):return
	if not await signin(ACCOUNT_B,"b-only"):return
	if not ck(Prefs.live().audio_level("voice")==100 and app.accounts.current.progress.is_empty() and app.accounts.current.nickname==ACCOUNT_B and app.accounts.current.avatar=="310" and app.accounts.current.hall_theme=="186","B cannot see A identity, theme, progress or preferences"):return
	if not await tap("Classic") or not await tap("Entry_14") or not await tap("Section_country_local") or not await tap("StartGame"):return
	var picker=app.find_child("CountryPicker",true,false)
	if not ck(picker!=null and picker._candidates.size()==60 and not app._board._session.has_replay(app._board.Country.ID,app._board.Country.QUN),"independent sixty-general double general picker and B save path"):return
	for id:String in ["gz_32045","gz_32048"]:
		var target:=btn("CountryGeneral_"+id)
		if not ck(target!=null,"real partner "+id):return
		var par=target.get_parent()
		while par!=null:
			if par is ScrollContainer:par.ensure_control_visible(target);break
			par=par.get_parent()
		await frames(4);if not await tap(String(target.name)):return
		var deadline:=Time.get_ticks_msec()+1600
		while picker._pick_motion!=null and Time.get_ticks_msec()<deadline:await process_frame
		if not ck(picker._pick_motion==null,"country flight has landed"):return
	if not await tap("CountryStart"):return
	var cv:Dictionary=app._board._session.current_view()
	if not ck(cv.players.size()==6 and cv.players[0].gz_vice=="gz_32048","country starts in genuine six-seat dual-general rules, not identity"):return
	await _draw("09-country.png")
	var plus:=btn("OriginalPCPlus")
	var at:Vector2=plus.get_node("Icon").global_position
	await click_here(at);await create_timer(0.33).timeout
	if not await tap("PC_settings"):return
	if not ck(app._overlay.name=="MatchSettings" and btn("Choice_hall_theme")==null and (btn("ProfileAvatar")==null or not btn("ProfileAvatar").is_visible_in_tree()),"table settings has no lobby theme, profile or drawer"):return
	var battle_toggle:=app._overlay.get_node("Audio_music/Enabled") as Button
	await click_here(battle_toggle.get_global_rect().get_center())
	if not ck(Prefs.live().audio_level("music")==0 and app._board._bgm.stream_paused and app._board._session.current_view().players.size()==6,
		"in-match sound widget immediately mutes BGM without leaving or rebuilding the match"):return
	await _draw("10-match-music-muted.png")
	if not await tap("Close"):return
	if not await _leave_table() or not await wait_for("lobby"):return
	if paired:
		var drain:=Time.get_ticks_msec()+3200
		while (app._link._waiting or not app._link._queue.is_empty()) and Time.get_ticks_msec()<drain:await process_frame
		if not ck(app._link.ready_local and app._link._queue.is_empty(),"loopback recorded final local screen without credentials"):return
	_write();print("NATIVE_DEMO_FRONT PASS ",root.size," ",proofs.size());quit()
func ck_step(ok:bool)->bool:
	return true if ok else ck(false,"invalid natural match command")
func _leave_table()->bool:
	var plus:=btn("OriginalPCPlus")
	if not ck(plus!=null and plus.is_visible_in_tree() and not plus.disabled,"actual gold plus hit area"):return false
	var point:Vector2=plus.get_node("Icon").global_position
	await click_here(point)
	await create_timer(0.31).timeout
	return await tap("PC_leave") and await tap("Accept")
