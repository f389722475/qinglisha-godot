extends "res://tests/test_native_demo_front.gd"
const Mid := preload("res://content/pc_midautumn_cards.gd")
const V := preload("res://content/pc_card_variants.gd")
const HandArt := preload("res://presentation/original_pc/hand/hand_art.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out),"real isolated activity window"):return
	create_timer(80.0).timeout.connect(func()->void:ck(false,"midautumn front test deadline"))
	root.size = Vector2i(1334,750)
	AudioServer.set_bus_mute(0,true)
	app = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",15) or not await tap("EnterGame") or not await wait_for("login") \
			or not await signin("midautumn-activity-075",PASS_A):return
	Prefs.live().choose_motion("full")
	if not await tap("Event") or not await wait_for("activity"):return
	var activity: Control = app._activity_view
	await create_timer(0.7).timeout
	var tiger := btn("HulaoActivity")
	var brawl := btn("MidautumnActivity")
	if not ck(activity._list_cards.size()==2 and tiger!=null and brawl!=null
			and is_equal_approx(brawl.position.x-tiger.position.x,259.0)
			and is_equal_approx((brawl.position.x+tiger.position.x+tiger.size.x)/2,activity._area.get_center().x)
			and brawl.get_node("ActivityCardPicture").texture.resource_path.ends_with("activity_mode_pic21.png")
			and brawl.get_node("ActivityCardTitle").texture.resource_path.ends_with("activity_mode_pic_title15.png"),
			"two real local cards, pinned historical 3012 art and 5-pixel fixed spacing"):return
	await _draw("01-two-local-activities.png")
	if not await tap("MidautumnActivity") or not ck(activity._page=="brawl" and activity._brawl!=null
			and not activity._film.is_playing() and not is_instance_valid(app._board),
			"selecting the card enters its own room, not Tiger and not a match"):return
	await create_timer(0.24).timeout
	var stage: Control = activity._brawl
	if not ck(stage._card.size==Vector2(1200,600)
			and stage._card.get_node("BrawlModeBackground").texture.resource_path.ends_with("table_activity_bg21.png")
			and not btn("MidautumnStart").disabled,
			"historical BrawlScene frame and room art; single-player affordance unlocks"):return
	await _draw("02-brawl-room.png")
	root.size = Vector2i(1024,768)
	await frames(7)
	if not await tap("MidautumnHelp") or not ck(stage._help!=null and btn("MidautumnHelpClose").has_focus(),"real question button opens an independent offline scope overlay"):return
	var start := btn("MidautumnStart")
	await click_here(start.get_global_transform_with_canvas()*(start.size*0.5))
	if not ck(app.state=="activity" and stage._help!=null and not is_instance_valid(app._board),
			"help blocks hits passing through to start"):return
	var help_text: RichTextLabel = stage._help_box.get_node("MidautumnHelpText")
	if not ck(help_text.get_content_width()<=help_text.size.x and help_text.get_content_height()<=help_text.size.y and help_text.position.x>=90,
			"local scope fits: %dx%d in %s" % [help_text.get_content_width(),help_text.get_content_height(),str(help_text.size)]):return
	await _draw("03-midautumn-scope-4x3.png")
	if not await tap("ActivityBack") or not ck(stage._help==null and activity._page=="brawl" and btn("MidautumnHelp").has_focus(),"Back closes only help and restores focus"):return
	Prefs.live().choose_motion("off")
	if not await tap("MidautumnStart") or not await wait_for("match",8):return
	var host: Control = app._board
	var session: Node = host._session
	var live: Dictionary = session.current_view()
	if not ck(live.mode_id==Mid.MODE and live.variant_ruleset==Mid.SKILL_RULESET and live.players.size()==8
			and live.players[0].event_resources.mooncake==2 and live.players[7].event_resources.mooncake==3
			and live.players[0].hand_count>0 and host._table._seat_total==8 and not live.replay
			and host._table.get_node("Goal").text=="月饼：2",
			"actual independent 8-seat middle-autumn game, group-specific player state"):return
	for i in 8:
		var item: Control = host._table._layout_seats[i]
		if not ck(item.paper.is_visible_in_tree() and item._portrait.texture!=null
				and item._order.text=="第%d席"%(i+1) and not item._badge.visible,
				"original PC portrait and public seat label visible for %d"%(i+1)):return
	var found_wine := false
	for tile: Node in host._table.find_children("Hand_*","Control",true,false):
		if tile is Tile and tile._type==Mid.LAUREL_WINE:
			found_wine = tile._layers.any(func(layer:Dictionary)->bool:return layer.frame==&"card_texture_82_101")
	if not ck(found_wine and HandArt.has_frame(&"card_normal_82_101") and HandArt.has_frame(&"card_normal_82"),
			"seeded real hand displays 82/101 without overwriting ordinary Wine"):return
	for kind: String in [Mid.RABBIT, Mid.CROSSBOW, Mid.SWAP_SKILL, Mid.DROP_SKILL]:
		var tile := Tile.new()
		tile.setup({"id":1,"type":kind,"suit":"diamond","rank":9},true,false)
		var art_id: String = Tile.MID[kind]
		var rendered: bool = tile._layers.any(func(layer:Dictionary)->bool:return layer.frame==StringName("card_texture_"+art_id))
		tile.free()
		if not ck(rendered,"native art resolver shows unique face for "+kind):return
	await _draw("04-midautumn-table-4x3.png")
	var revision: int = live.revision
	if not await tap("Action_end") or not ck(session.current_view().revision>revision,"genuine table input submits a legal action"):return
	# Drive existing policy through the live session for completion; no forged replay or result.
	var ticks := 0
	var npc_seen := false
	var until := Time.get_ticks_msec()+50000
	while Time.get_ticks_msec()<until and ticks<3000:
		var current: Dictionary = session.current_view()
		if not npc_seen:
			for p: Dictionary in current.players:
				if p.get("npc",false) and p.alive:
					var npc: Control = host._table._layout_seats[int(p.id)]
					if not ck(npc.paper.is_visible_in_tree() and "吴刚" in npc.accessibility_name
							and npc._portrait.texture.resource_path.ends_with("/4017.png"),
							"actual NPC substitution draws native Wu Gang face, not prior seat occupant"):return
					npc_seen = true
					await _draw("05a-wu-gang-4x3.png")
					current = session.current_view()
					break
		if not String(current.winner).is_empty():break
		if not current.decision.is_empty():
			var pick := KernelAI.pick(current)
			if pick.is_empty() or not session.local_choice(int(current.decision.request_id),int(current.decision.revision),pick.id):
				ck(false,"legal session driver declined at "+str(current.decision.kind));return
		elif session._kernel.waiting_seat()>0:
			session._tick()
		ticks+=1
		if ticks%6==0: await process_frame
	var settled: Dictionary = session.current_view()
	proofs.append({"settlement":settled.winner,"ticks":ticks,"revision":settled.revision,"progress":app.accounts.current.progress.duplicate(true)})
	if not ck(not String(settled.winner).is_empty() and ticks>0 and npc_seen
			and app.accounts.current.progress.get(Mid.MODE,0)==1
			and not app.accounts.current.progress.has(V.HULAO_MODE)
			and not app.accounts.current.progress.has("army8"),
			"live policy reaches a real settlement; updates only this local activity"):return
	var rows: Array = app.replay_entries()
	if not ck(rows.size()==1 and rows[0].mode==Mid.MODE and rows[0].ruleset==Mid.SKILL_RULESET
			and FileAccess.file_exists(app.accounts.replay_dir().path_join(Archive.MIDAUTUMN_LATEST))
			and not FileAccess.file_exists(app.accounts.replay_dir().path_join(Archive.HULAO_LATEST)),
			"settlement produces separate bound latest and immutable archive"):return
	var result: Control = host._table.original_pc_result
	if not ck(result.visible and result._row_text.any(func(label:Label)->bool:return label.text=="NPC")
			and not result._showcase_button.visible,"settlement reports the Wu Gang replacement as NPC, not a defeated contender or MVP"):return
	await _draw("05-local-midautumn-result.png")
	if not await tap("FinishedLeave") or not await wait_for("activity") or not ck(app._activity_view._page=="brawl",
			"return opens same midautumn room, not Hulao or lobby"):return
	if not await tap("ActivityBack") or not await tap("ActivityBack") or not await wait_for("lobby"):return
	if not await tap("DockReplays") or not await tap("ReplayFilter_"+Mid.MODE) or not await tap("SavedReplay_0") or not await wait_for("match"):return
	session=app._board._session
	var watch: Dictionary = session.current_view()
	if not ck(watch.replay and not watch.playing and watch.mode_id==Mid.MODE and watch.players.size()==8,
			"opens the actual saved activity replay paused on its own eight-seat board"):return
	for _i in int(watch.replay_size): session.step_playback()
	if not ck(session.current_view().winner==settled.winner and app.replay_entries().size()==1
			and app.accounts.current.progress.get(Mid.MODE,0)==1,"replay finishes at the same outcome without changing archive or progress"):return
	_write()
	print("PC_MIDAUTUMN_ACTIVITY PASS ",proofs.size())
	app.queue_free()
	await frames(12)
	quit()
