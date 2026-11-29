extends "res://tests/test_native_demo_front.gd"
## Actual frontend navigation into the existing local Hulao card rules, not online.
const V:=preload("res://content/pc_card_variants.gd")
const Roles:=preload("res://presentation/original_pc/hud/hulao_roles.gd")

func _run()->void:
	var args:=OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in args and ("--seed=23" in args or "--seed=3" in args)
			and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),"actual isolated Windows capture"):return
	create_timer(85.0).timeout.connect(func()->void:ck(false,"live activity proof timed out"))
	root.size=Vector2i(1360,768)
	AudioServer.set_bus_mute(0,true)
	var sc:=load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	app=sc.instantiate()
	root.add_child(app)
	if not await wait_for("welcome",18) or not await tap("EnterGame") or not await wait_for("login"):return
	if not await signin("hulao-activity-023-fixture",PASS_A) or not await tap("Event") or not await wait_for("activity"):return
	if not ck(is_instance_valid(app._activity_view) and app._activity_view._page=="list" and not is_instance_valid(app._board),"activity opens its own frontend, not military picker"):return
	await _draw("01-activity-list.png")
	# The retail fixed-list animation initially locks the real pointer hit.
	await create_timer(0.67).timeout
	if not await tap("HulaoActivity") or not ck(app._activity_view._page=="hulao"
		and app._activity_view._paper.texture.resource_path.ends_with("/img_hlg_bg.jpg"),
		"card opens the source-specific Hulao detail backdrop"):return
	var entrance_deadline:=Time.get_ticks_msec()+5000
	while btn("HulaoGuide").is_inside_tree() and app._activity_view._room_tween!=null and Time.get_ticks_msec()<entrance_deadline:
		await process_frame
	if not ck(app._activity_view._room_tween==null,"original room intro reached actionable controls"):return
	await _draw("02-activity-detail.png")
	root.size=Vector2i(1024,768);await frames(10)
	var view: Control=app._activity_view
	var start:=btn("HulaoStart")
	var hit_edge:=start.position.x+start.size.x*0.5
	if not ck(root.size==Vector2i(1024,768) and is_equal_approx(hit_edge,view._area.end.x-300.0),
		"real 4:3 layout retains authored start anchor"):return
	if not await tap("HulaoGuide") or not ck(view._page=="hulao" and view._guide_layer.step==0
			and not btn("HulaoGuidePrevious").visible,"guide begins at installed config's first historical page"):return
	if not await tap("HulaoGuideNext") or not ck(view._guide_layer.step==1
			and view._guide_layer._next_label.text=="知道了","launch actual final source page"):return
	await _draw("03-guide-last-page-4x3.png")
	if not await tap("HulaoGuidePrevious") or not ck(view._guide_layer.step==0,"reverse to first original page"):return
	if not await tap("HulaoGuideNext") or not await tap("HulaoGuideNext") or not ck(
			view._guide_layer==null and view._page=="hulao","closing guide preserves room"):return
	if not await tap("HulaoStart") or not await wait_for("match",8):return
	var host: Control=app._board
	var session: Node=host._session
	var arena: Control=host._table
	var live: Dictionary=session.current_view()
	if not ck(live.mode_id==V.HULAO_MODE and live.players.size()==4 and arena._seat_total==4
		and live.players[0].role=="hulao_lead" and live.players[3].role=="hulao_boss"
		and not live.replay,"real four-seat card lab, not hidden military rules or replay"):return
	var a:=arena.get_node("Seat_1") as Control
	var b:=arena.get_node("Seat_3") as Control
	var c:=arena.get_node("Seat_2") as Control
	if not ck(a.position.x<b.position.x and b.position.x<c.position.x and a.position.y>=b.position.y
			and c.position.y>=b.position.y and b.paper.visible and b.paper._role.texture.resource_path.ends_with("/hlg_red_lv.png")
			and a.paper._role.texture.resource_path.ends_with("/hlg_blue_xianfeng.png")
			and (arena.get_node("Seat_0").paper._role.texture as Texture2D).resource_path.ends_with("/hlg_blue_dajiang.png"),
			"actual seats and role sprites use Hulao public topology"):return
	if not ck(arena.get_node("RoleCounts").text=="联军×3　首领×1" and arena.get_node("Goal").text=="击败首领获胜",
			"Hulao count and goal replace ordinary four identities"):return
	await _draw("04-real-board-4x3.png")
	# Exercise one genuine board click before the optional legal command
	# driver. Real local controls are not bypassed for the entrance.
	var until:=Time.get_ticks_msec()+5000
	while Time.get_ticks_msec()<until and (btn("Action_end")==null or btn("Action_end").disabled):await process_frame
	var end:=btn("Action_end")
	if not ck(end!=null and end.is_visible_in_tree() and not end.disabled,"real play prompt has usable local end button"):return
	var revision:=int(session.current_view().revision)
	if not await tap("Action_end") or not ck(int(session.current_view().revision)>revision,"actual board click submits a legal command to the session"):return
	if "--finish-hulao" in args:
		if not await _finish_and_replay(host,session):return
	else:
		if not await _leave_table() or not await wait_for("activity") or not ck(app._activity_view._page=="hulao","return opens Hulao room, not the original lobby or Army detail"):return
		if not await tap("ActivityBack") or not await tap("ActivityBack") or not await wait_for("lobby"):return
	_write()
	print("NATIVE_HULAO_ACTIVITY_PASS ",proofs.size())
	app.queue_free()
	await frames(20)
	quit(0)

func _finish_and_replay(host: Control,session: Node)->bool:
	# This separate leg drives legal origin commands via the live session
	# with the existing policy, not forged settlement/record payloads.
	session.set_fast(false)
	# Drive only legal local/remote policy actions without the inter-turn
	# wall-clock delay. Leave normal presentation time unmodified.
	var until:=Time.get_ticks_msec()+39000
	while Time.get_ticks_msec()<until:
		var view:Dictionary=session.current_view()
		if not String(view.winner).is_empty():break
		if not view.decision.is_empty():
			var choice:=KernelAI.pick(view)
			if not ck(not choice.is_empty() and session.local_choice(int(view.decision.request_id),int(view.decision.revision),choice.id),"legal simulation move through live MatchSession"):return false
		elif session._kernel.waiting_seat()>0:
			session._tick()
		if not String(session.current_view().winner).is_empty():break
		if int(session.current_view().revision)%3==0:await process_frame
	var settled:Dictionary=session.current_view()
	if not ck(settled.winner in ["boss","coalition"] and app.accounts.current.progress.get(V.HULAO_MODE,0)==1
			and app.accounts.current.progress.get("army8",0)==0,"settlement and local mode-specific progress"):return false
	var rows:Array=app.replay_entries()
	if not ck(rows.size()==1 and rows[0].mode==V.HULAO_MODE and rows[0].ruleset==V.HULAO,"exact independent replay header"):return false
	var result:Control=host._table.original_pc_result
	if not ck(result.visible and result._detail.text.contains("虎牢关卡牌演练")
			and result._outcome==Roles.outcome(settled.players[0].role,settled.winner),"Hulao-specific result indicator and local outcome"):return false
	var expected: String="boss" if "--seed=3" in OS.get_cmdline_user_args() else "coalition"
	if not ck(settled.winner==expected,"live seed produces its intended real match result"):return false
	var hulao := result.get_node_or_null("HulaoSettlement") as Control
	if not ck(is_instance_valid(hulao),"dedicated Hulao result replaces generic identity roster"):return false
	var seconds := 1.0 if expected=="coalition" else 35.0/60.0
	if not ck(hulao._timeline!=null and hulao._timeline.is_playing()
			and is_equal_approx(hulao._timeline.get_animation(&"result").length,seconds)
			and not result.get_node("Panel").visible and not btn("FinishedLeave").is_visible_in_tree()
			and is_equal_approx(result.get_node("Veil").color.a,166.0/255.0),
			"original 60/35-tick clip, 166 alpha veil, no generic actions while animating"):return false
	var blank := Vector2(18,20)
	await click_here(blank)
	if not ck(app.state=="match" and not hulao.detail_open() and not hulao._unlocked,
			"blank click during clip cannot navigate or reveal data"):return false
	var wait_end:=Time.get_ticks_msec()+3000
	while hulao._timeline.is_playing() and Time.get_ticks_msec()<wait_end:await process_frame
	if not ck(not hulao._timeline.is_playing() and not hulao._unlocked
			and hulao._settle.time_left>0.1 and is_equal_approx(hulao._settle.wait_time,0.5),
			"original End does not release input until its separate 0.5 s delay"):return false
	var summary:=btn("HulaoResultSummary")
	await click_here(summary.get_global_transform_with_canvas()*(summary.size*0.5))
	if not ck(not hulao.detail_open() and app.state=="match","award area click stays blocked after End during the delay"):return false
	while not hulao._unlocked and Time.get_ticks_msec()<wait_end:await process_frame
	if not ck(hulao._unlocked and not summary.disabled and summary.size==Vector2(548,183),
			"original summary hit region is enabled after the delay"):return false
	await _draw("05-hulao-outcome.png")
	if expected=="boss":
		root.size=Vector2i(1360,768)
		await frames(6)
	await click_here(summary.get_global_transform_with_canvas()*(summary.size*0.5))
	if not ck(hulao.detail_open() and btn("FinishedLeave").is_visible_in_tree(),
			"release over the summary opens the actual separate result details"):return false
	for p: Dictionary in settled.players:
		var row := hulao.find_child("HulaoResultSeat_%d"%int(p.id),true,false) as Control
		if not ck(is_instance_valid(row) and row.get_meta("outcome")==Roles.outcome(p.role,expected),
				"details use actual side and seat %d" % int(p.id)):return false
	await _draw("06-hulao-details.png")
	if expected=="coalition":
		await click_here(blank)
		if not await wait_for("activity"):return false
	else:
		if not await tap("FinishedLeave") or not await wait_for("activity"):return false
	if not ck(app._activity_view._page=="hulao","settlement returns directly to activity room"):return false
	if not await tap("ActivityBack") or not await tap("ActivityBack") or not await wait_for("lobby"):return false
	if not await tap("DockReplays") or not await tap("ReplayFilter_"+V.HULAO_MODE) or not await tap("SavedReplay_0") or not await wait_for("match"):return false
	var watch:Dictionary=app._board._session.current_view()
	if not ck(watch.replay and not watch.playing and watch.mode_id==V.HULAO_MODE and watch.players.size()==4,
			"saved local replay starts paused on the actual four-seat arena"):return false
	await _draw("07-archived-replay.png")
	if expected=="coalition":
		var player_session: Node=app._board._session
		# Replaying the actual accepted commands is still read-only.
		Prefs.live().choose_motion("off")
		for i in int(watch.replay_size):
			player_session.step_playback()
		var replay_result: Control=app._board._table.original_pc_result
		var fx:=replay_result.get_node_or_null("HulaoSettlement") as Control
		if not ck(is_instance_valid(fx) and fx._unlocked and replay_result._outcome=="victory"
				and app.replay_entries().size()==1 and app.accounts.current.progress.get(V.HULAO_MODE,0)==1,
				"read-only terminal replay uses the same Hulao presentation and reduced-motion gate"):return false
		await click_here(blank)
		if not await wait_for("lobby"):return false
	return true
