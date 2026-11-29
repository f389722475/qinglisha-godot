extends "res://tests/test_native_demo_front.gd"

const Session := preload("res://application/match_session.gd")
const Supreme := preload("res://content/pc_native_1v1_table.gd")
const Face := preload("res://appearance/pc_general_faces.gd")
const Calls := preload("res://appearance/pc_card_calls.gd")

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
		and DirAccess.dir_exists_absolute(out),"isolated D3D12/Windows table"):return
	create_timer(50).timeout.connect(func():ck(false,"1V1 timeout"))
	root.size=Vector2i(1334,750)
	app=(load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login") or not await signin("classic-deal-use",PASS_A):return
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("voice",80)
	Prefs.live().set_audio_enabled("voice",true)
	Prefs.live().choose_audio_level("effects",60)
	Prefs.live().set_audio_enabled("effects",true)
	if not await tap("Classic") or not await tap("Entry_6"):return
	await create_timer(0.6).timeout
	if not await tap("Section_duel_high") or not await tap("StartGame"):return
	var host: Control=app._board
	if not ck(app.state=="match" and host._rule_mode==Supreme.ID and host._page=="arena","1V1至尊 opens its real two-seat table, not 点将单挑"):return
	var board: Control=host._table
	var session: Session=host._session
	if not ck(session.current_view().phase=="duel30_draft" and session.current_view().deck_count==0,"public draft starts before the battle deal"):return
	var deadline := Time.get_ticks_msec()+12000
	var picks := 0
	while session.current_view().phase=="duel30_draft" and Time.get_ticks_msec()<deadline:
		var view := session.current_view()
		var draft: Control=board._supreme_draft
		if int(view.decision.get("actor",-1))==0:
			if not ck(draft._choice.get_child_count()>0 and not view.duel_lineup.seats[1].has("private_ids"),
				"actionable private-view draft; opponent reserve is not received"):return
			await click_here(_at(draft._choice.get_child(0)))
			picks+=1
		else:
			await process_frame
	if not ck(picks==4 and session.current_view().phase=="play" and session.current_view().active==0,"four local picks/deploy lead to actual first-turn play"):return
	var before := session.current_view()
	var game := session._kernel
	var pack: Array=[]
	for card: Dictionary in game._cards:
		pack.append(card.native_card_id)
	pack.sort()
	var expected := Supreme.PRINTS.keys();expected.sort()
	if not ck(pack==expected and before.players.size()==2 and before.hand.size()==5 and before.players[1].hand_count==4 and before.deck_count==95,
		"stock is exactly group 20 (104 IDs); first draws 3+2 and other 4 in this local setup"):return
	var flood: Dictionary={}
	for card: Dictionary in before.hand:
		if int(card.native_card_id)==2046:flood=card;break
	if not ck(not flood.is_empty() and flood.type==Supreme.FLOOD and flood.suit=="club" and flood.rank==7,
		"an actual shuffled hand contains club 7 water flood print 2046"):return
	await create_timer(1.15).timeout
	var tile:=board.find_child("Hand_%d" % int(flood.id),true,false) as Control
	if not ck(tile!=null and tile._layers.any(func(f):return String(f.frame)=="card_texture_4001")
		and tile._layers.any(func(f):return String(f.frame)=="card_name_4001"),"hand and shared played-card renderer use the retail face, not fallback text"):return
	for player: Dictionary in before.players:
		var native_id := int(String(player.hero).trim_prefix("pc_hero_"))
		var expected_id := int(Face.Supreme.AVATARS[native_id])
		var drawn: Texture2D = board._layout_seats[player.id]._portrait.texture
		if not ck(drawn!=null and drawn.resource_path.ends_with("/portrait_%d.png" % expected_id),
			"1V1 variant uses actual CharacterData AvtId and does not show placeholder"):return
	await _draw("01-1v1-deal.png")
	await click_here(_at(board._deck_entry))
	var counter:Control=board._board_deck
	var a:Dictionary=counter._fixed_amounts
	if not ck(counter.visible and counter._rows[Supreme.FLOOD].visible
		and int(a.heart)+int(a.diamond)+int(a.spade)+int(a.club)==104
		and int(a.get(Supreme.FLOOD,0))==3,"in-table recorder opens the actual 104-print deck"):return
	await click_here(_at(counter._close))
	var d:Dictionary=session.current_view().decision
	if not ck(d.options.any(func(o):return o.action=="use" and o.card==flood.id and o.target==1),"1V1 branch permits opponent even without equipment"):return
	var cap:=AudioEffectCapture.new()
	cap.buffer_length=1.0
	AudioServer.add_bus()
	var bus:=AudioServer.get_bus_count()-1
	AudioServer.set_bus_name(bus,"DuelCardReceipt")
	AudioServer.add_bus_effect(bus,cap)
	for lane: AudioStreamPlayer in host._battle_audio._card_call_players:lane.bus="DuelCardReceipt"
	var seat:Control=board._layout_seats[1]
	await click_here(_at(tile))
	if not ck(session.current_view().hand.any(func(c):return c.id==flood.id),"selecting alone does not spend the card"):return
	await click_here(_at(seat))
	var confirm:=btn("ConfirmAction")
	if not ck(confirm!=null and confirm.is_visible_in_tree() and not confirm.disabled,"opponent click enables original ConfirmAction"):return
	if confirm!=null:
		await click_here(_at(confirm))
	await frames(2)
	var v:=session.current_view()
	var used: bool=v.events.any(func(e):return e.kind=="use" and e.get("actor")==0 and e.get("card")==Supreme.FLOOD)
	if not ck(used and not v.hand.any(func(c):return c.id==flood.id),"native mouse play spent the selected card and emitted a public use event"):return
	if not ck(board._played.get_child_count()>0,"real played stack mounted at the native table"):return
	await _draw("02-1v1-flood-play.png")
	await create_timer(0.22).timeout
	var amplitude:=0.0
	for pair in cap.get_buffer(cap.get_frames_available()):amplitude=maxf(amplitude,absf(pair.x))
	var want:=Calls.path(Supreme.FLOOD,"",v.players[0])
	proofs.append({"committed_card_audio_peak_db":linear_to_db(amplitude) if amplitude>0 else -200.0,"voice":want})
	if not ck(not want.is_empty() and want.contains("card_4001_") and amplitude>0.001,
		"committed 水淹七军 dispatches native card_4001 to WASAPI"):return
	deadline=Time.get_ticks_msec()+4000
	while Time.get_ticks_msec()<deadline and not session.current_view().events.any(func(e):return e.kind=="damage" and int(e.target)==1):
		await process_frame
	v=session.current_view()
	if not ck(v.events.any(func(e):return e.kind=="damage" and int(e.target)==1 and int(e.amount)==1 and e.get("nature","")==""),
		"unopposed 1V1 flood resolves as one ordinary damage, not the 国战雷电 version"):return
	if not await tap("Action_end"):return
	var remote_flight: Node2D
	deadline=Time.get_ticks_msec()+3000
	while Time.get_ticks_msec()<deadline:
		remote_flight=board.find_child("RemoteDraw_*",true,false) as Node2D
		if remote_flight!=null and remote_flight.get_child_count()>0:break
		await process_frame
	if remote_flight==null:
		print("DRAW DIAGNOSTIC ",session.current_view().phase," ",session.current_view().events.slice(-18)," anim=",board._draw_motion)
	if not ck(remote_flight!=null and remote_flight.get_child_count()>=1 and remote_flight.get_child(0) is Sprite2D
		and remote_flight.get_child(0).texture is AtlasTexture,"opponent ordinary draw visibly flies backs, no hidden face published"):return
	await _draw("03-1v1-opponent-draw.png")
	_write()
	print("PC_CLASSIC_SUPREME_DEAL_USE PASS ",proofs.size())
	app.queue_free()
	await frames(18)
	quit()

func _at(n: Control)->Vector2:
	return n.get_global_transform_with_canvas()*(n.size/2)
