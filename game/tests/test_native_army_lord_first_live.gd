extends "res://tests/test_native_demo_front.gd"
## Confirmed lord in actual picker -> exact first live view -> strict replay, and legacy compatibility.
const Draft := preload("res://rules/army_lord_first.gd")
const K := preload("res://rules/match_kernel.gd")
const REV := K.HeroBatch.REVISION_B5_V1

func _run() -> void:
	create_timer(58).timeout.connect(func() -> void: ck(false,"Lord opening timed out"))
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	var self_lord := "--seed=94" in args
	if not ck(DisplayServer.get_name()=="Windows" and ("--seed=19" in args or self_lord) and "--isolated-prefs" in args
		and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),"isolated OS window with stable local seed"):return
	root.size = Vector2i(1334,750)
	AudioServer.set_bus_mute(0,true)
	app = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login") or not await signin("army-lord-first-034",PASS_A):return
	var full_reveal := "--full-reveal" in args
	Prefs.live().choose_motion("full" if full_reveal else "off")
	if not await _picker():return
	if not ck(app._board._session.current_view().is_empty(),"public pregame has not started or dealt a hidden kernel"):return
	var header := app.find_child("ArmyIdentityHint",true,false) as Control
	if self_lord:
		await _human_lord_path(header)
		return
	if full_reveal and not await _observe_native_motion(header):return
	var card := header.find_child("LordPortrait",true,false) as Control
	if not ck(header.self_role=="fan" and header.lord_seat==5 and header.lord_hero=="pc_hero_1" and card.option_id==header.lord_hero,
		"provisional stage fixes confirmed public lord before any local card is selected"):return
	var pick: Control = app._board._screen
	if not ck("pc_hero_1" not in pick._offers and header.find_child("LordKeyCards",true,false).text=="诸葛连弩、桃",
		"public card is excluded and strategy assets use the actual original data"):return
	if not _check_map(header,5,Vector2(1334,750)):return
	await frames(5)
	var tactics: Label = header._guide_tactics
	var keys: Control = header._guide_keys
	proofs.append({"lines":tactics.get_line_count(),"visible":tactics.get_visible_line_count(),"minimum":str(tactics.get_minimum_size()),"rect":str(tactics.get_rect()),"keys":str(keys.get_rect()),"scroll":str(header._strategy.size)})
	if not ck(tactics.get_line_count()>=3 and tactics.get_visible_line_count()==tactics.get_line_count()
		and tactics.get_rect().end.y<keys.position.y and keys.get_rect().end.y<=header._strategy.size.y,
		"wrapped original strategy is fully visible before the key-card row"):return
	await _draw("01-confirmed-lord-before-draft.png")
	if not await tap("FreeChoose"):return
	if not ck("pc_hero_1" not in pick._bar._keys and btn("Hero_pc_hero_1")==null,"free browse cannot repeat the already confirmed lord"):return
	root.size = Vector2i(1024,768)
	await frames(7)
	var board_size: Vector2 = pick.size
	if not _check_map(header,5,board_size):return
	if not ck(card.get_global_rect().end.y<pick._row.get_global_rect().position.y
		and pick._row.get_global_rect().position.y<pick._toolbar.get_global_rect().position.y,"4:3 header, local cards and toolbar stay separated"):return
	await _draw("02-free-choice-4x3.png")
	if not await tap("Hero_pc_hero_2") or not await tap("ConfirmGeneral") or not await wait_for_army_arena():return
	var s = app._board._session
	s._timer.stop()
	var view: Dictionary = s.current_view()
	if not ck(app._board._page=="arena" and view.players[0].hero=="pc_hero_2" and view.players[5].hero=="pc_hero_1"
		and view.players[5].role=="zhu" and view.players.slice(1).filter(func(row:Dictionary)->bool:return not row.role.is_empty()).size()==1,
		"real match carries exactly the announced lord without exposing other roles"):return
	var start: Dictionary = s._kernel.replay_record()
	var replay := Replay.start_record(start,false)
	if not ck(start.setup=={"pregame":Draft.SCHEME} and replay!=null and replay.fingerprint()==s._kernel.fingerprint(),
		"strict replay recreates starting state from versioned public draft, no arbitrary hero roster"):return
	if not _start_checks(start):return
	var steps := 0
	while s._kernel.waiting_seat()>=0 and s.current_view().winner.is_empty() and steps<3000:
		var who: int = s._kernel.waiting_seat()
		var state: Dictionary = s._kernel.view_for(who)
		var op: Dictionary = KernelAI.pick(state)
		if not ck_step(not op.is_empty() and s._kernel.submit(who,state.decision.request_id,state.decision.revision,op.id).ok):return
		steps+=1
	var ended: Dictionary = s._kernel.replay_record()
	var validated := Replay.validate_replay(ended,false)
	if not ck(steps>8 and validated.ok and not validated.winner.is_empty(),"entire new seeded replay validates in normal non-fixture loader"):return
	s._publish()
	await frames(4)
	if not await tap("FinishedLeave") or not await wait_for("lobby"):return
	if not ck(app.replay_entries().size()==1,"terminal new replay accepted by own profile archive"):return
	if not await tap("HallPlus") or not await tap("LocalReplays") or not await tap("SavedReplay_0") or not await wait_for("match"):return
	if not ck(app._board._page=="arena" and app._board._session.current_view().players[5].hero=="pc_hero_1"
		and app.find_child("ArmyIdentityHint",true,false)==null,"archived replay loads exact lord without a duplicate draft stage"):return
	await _draw("03-replay-of-real-lord.png")
	_write()
	print("PC_ARMY_LORD_FIRST_PASS ",proofs.size()," commands=",steps)
	app.queue_free()
	await frames(20)
	quit()

func _human_lord_path(header: Control) -> void:
	var map := header.get_node("ArmyLittleMap/MapPaint")
	var own := map.get_node("OwnSeat") as TextureRect
	if not ck(header.self_role=="zhu" and header.lord_seat==0 and header.lord_hero.is_empty()
		and header.find_child("ConfirmedLord",true,false)==null and own.get_meta("position_number")==1,
		"human lord chooses first and has self number 1; no remote preview"):return
	for i in range(1,8):
		var tile := map.get_node("Seat_%d"%i) as TextureRect
		if not ck(tile.get_meta("position_number")==i+1 and tile.texture.resource_path.ends_with("little_map_other.png"),
			"the human lord sees only anonymous numbers on other seats"):return
	await _draw("01-self-is-lord.png")
	if not await tap("FreeChoose") or not await tap("Hero_pc_hero_1") or not await tap("ConfirmGeneral") or not await wait_for_army_arena():return
	var live = app._board._session
	live._timer.stop()
	if not ck(live.current_view().players[0].hero=="pc_hero_1" and live.current_view().players[0].role=="zhu"
		and live._kernel.replay_record().setup.pregame==Draft.SCHEME,
		"real human-lord option starts actual board and replay-safe setup"):return
	_write()
	print("PC_ARMY_HUMAN_LORD_PASS ",proofs.size())
	app.queue_free()
	await frames(20)
	quit()

func _start_checks(start: Dictionary) -> bool:
	var bad := start.duplicate(true)
	bad.setup.heroes = ["pc_hero_2"]
	if not ck(Replay.start_record(bad,false)==null and Replay.start_record(bad,true)==null,
		"draft cannot authorize fixture roster in either loader"):return false
	bad = start.duplicate(true)
	bad.setup.pregame = "other-version"
	if not ck(Replay.start_record(bad,false)==null,"unknown draft version fails closed"):return false
	var special := K.new()
	var combo := {"pregame":Draft.SCHEME,"avatar_policy":K.Avatar.Catalog.FREE}
	if not ck(special.start_military_hero_batch(19,"pc_hero_480",Army.EIGHT,combo,REV)
		and Replay.start_record(special.replay_record(),false)!=null,"published optional avatar policy remains legal alongside the draft"):return false
	var before := K.new()
	var legacy_ok := before.start_military_hero_batch(19,"pc_hero_1",Army.EIGHT,{},REV)
	var old := Replay.start_record(before.replay_record(),false) if legacy_ok else null
	if not ck(old!=null and old.fingerprint()==before.fingerprint(),"old schema-2 native Army8 records still use the original RNG path"):return false
	var human := K.new()
	var own := Draft.public_opening(94)
	if not ck(own.lord_seat==0 and own.self_role=="zhu" and own.lord_hero.is_empty()
		and human.start_military_hero_batch(94,"pc_hero_15",Army.EIGHT,{"pregame":Draft.SCHEME},REV)
		and human.view_for(0).players[0].hero=="pc_hero_15","human lord does not reserve a bot general"):return false
	return ck(not K.new().start_military_hero_batch(19,"pc_hero_1",Army.EIGHT,{"pregame":Draft.SCHEME},REV)
		and not K.new().start_military_hero_batch(19,"pc_hero_2",Army.FIVE,{"pregame":Draft.SCHEME},REV),
		"duplicate public lord and military-five token rejected before start")

func _observe_native_motion(header: Control) -> bool:
	var clock: Tween = header._reveal_tween
	if not ck(clock!=null and clock.is_valid(),"native lead card reveal runs in full-motion picker"):return false
	var phases := {"hold":false,"fade_back":false,"face_unscaled":false,"guide_in":false,"map_move":false,"key_delay":false}
	var frames_seen := []
	var end := Time.get_ticks_msec()+2100
	while clock.is_running() and Time.get_ticks_msec()<end:
		var t := clock.get_total_elapsed_time()
		var back: TextureRect = header._card_back
		var face: Control = header._card_face
		var guide: Control = header._strategy
		var x: float = header._guide_tactics.position.x
		var key_x: float = header._guide_keys.position.x
		var map: Control = header._map
		frames_seen.append([t,back.visible,back.modulate.a,back.scale.x,face.visible,face.scale.x,x,key_x,map.position.x,map.modulate.a])
		if t>0.037 and t<0.28 and back.visible and not face.visible: phases.hold=true
		if t>0.32 and t<0.495 and back.visible and back.modulate.a<0.95 and back.scale.x>1.03: phases.fade_back=true
		if t>0.52 and t<0.695 and not back.visible and face.visible and face.scale.x>1.02 and face.modulate.a==1:
			phases.face_unscaled=true
		if t>0.71 and t<0.79 and guide.visible and x>0: phases.guide_in=true
		if t>0.732 and t<0.8 and key_x>x+12:phases.key_delay=true
		if t>0.035 and t<0.22 and map.position.x>10 and map.position.x<49 and map.modulate.a>0: phases.map_move=true
		await process_frame
	proofs.append({"native_reveal_tracks":frames_seen})
	return ck(not phases.values().has(false) and not header._card_back.visible and header._card_face.visible
		and header._card_face.scale==Vector2.ONE and header._strategy.position.x==272 and header._guide_keys.position.x==0,
		"0.3s back, 0.2s back scale/fade, then opaque front zoom and guide slide; map enters independently")

func _picker() -> bool:
	return await tap("Classic") and await tap("Section_army8") and await tap("StartGame") and await wait_for_army_picker()

func _check_map(header: Control, lord: int, dims: Vector2) -> bool:
	var anchor := header.get_node("ArmyLittleMap") as Control
	var map := anchor.get_node("MapPaint") as Control
	if not ck(anchor.position.is_equal_approx(Vector2(dims.x-278,0)) and map.modulate.a==1 and map.position.x==0,
		"map follows actual logical width and low-motion leaves it stable"):return false
	var seen := {}
	for i in range(1,8):
		var tile := map.get_node("Seat_%d"%i) as TextureRect
		var number := posmod(i-lord,8)+1
		if not ck(tile.get_meta("position_number")==number and tile.texture!=null
			and tile.texture.resource_path.ends_with("little_map_emperor.png" if number==1 else "little_map_other.png"),
			"seat %d only displays a public number and red lord tile"%i):return false
		seen[number]=true
	var own := map.get_node("OwnSeat") as TextureRect
	return ck(seen.size()==7 and not seen.has(4) and own.get_meta("position_number")==4
		and own.texture.resource_path.ends_with("little_map_fig3.png"),"separate green self badge for role 反贼, no other identities")
