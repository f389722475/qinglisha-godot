extends "res://tests/test_native_demo_front.gd"
## The production table is used for this slice, not the production lobby route.
## This only covers vanguard 0. No sole-seat imitation of the original controller.
const Host := preload("res://presentation/original_pc/front/demo_match.gd")
const Session := preload("res://application/match_session.gd")
const Deck := preload("res://content/pc_event_cards.gd")
const Calls := preload("res://appearance/pc_card_calls.gd")

func _run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
		and DirAccess.dir_exists_absolute(out),"native Windows vanguard slice"):return
	create_timer(35).timeout.connect(func():ck(false,"Yuanshou vanguard slice timeout"))
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("voice",80)
	Prefs.live().set_audio_enabled("voice",true)
	Prefs.live().choose_audio_level("music",0)
	Prefs.live().choose_response_preselection(false)
	root.size=Vector2i(1334,750)
	var host:=load("res://presentation/original_pc/front/demo_match.tscn").instantiate() as Host
	root.add_child(host)
	host._rule_mode=Deck.YUANSHOU_MODE
	host._new_table()
	var board:Control=host._table
	var session:Session=host._session
	session.country_replay_root=out
	session.changed.connect(func(_next:Dictionary):session._timer.stop.call_deferred())
	var kernel:=Session.Kernel.new()
	if not ck(kernel.start_card_lab(10,"zhangfei",Deck.YUANSHOU) and kernel.view_for_yuanshou_player(0,1).is_empty(),
		"real shuffled group-40 kernel; enemy seat projection denied"):return
	host._session._begin_live(kernel,Deck.YUANSHOU_MODE)
	var v:=session.current_view()
	if not ck(v.players.size()==6 and v.deck_count==129 and v.players[0].hand_count==6 and
		v.players.slice(1).all(func(p:Dictionary):return p.hand_count==4) and kernel._cards.size()==155,
		"six characters dealt four each, then vanguard draws two from true 155-card stock"):return
	var physical:Dictionary={}
	for row:Dictionary in v.hand:
		if row.type=="ys_liangcao":physical=row;break
	if not ck(not physical.is_empty() and v.decision.get("actor",-1)==0 and v.decision.options.any(
		func(op):return op.action=="use" and op.effective=="ys_liangcao" and op.card==physical.id),
		"vanguard drew a spendable 调度粮草, not a cardbook preview"):return
	await create_timer(1.15).timeout
	var hand:=board.find_child("Hand_%d" % int(physical.id),true,false) as Control
	if not ck(hand!=null and hand._layers.any(func(f):return String(f.frame)=="card_texture_11093"),
		"authentic 元狩 hand art is rendered"):return
	await _draw("01-yuanshou-vanguard-deal.png")
	await click_here(_at(board._deck_entry))
	var counter:Control=board._board_deck
	var a:Dictionary=counter._fixed_amounts
	if not ck(counter.visible and counter._rows["ys_liangcao"].visible
		and int(a.heart)+int(a.diamond)+int(a.spade)+int(a.club)==155
		and int(a.get("ys_liangcao",0))==2,"recorder uses group 40 instead of identity"):return
	await click_here(_at(counter._close))
	var cap:=AudioEffectCapture.new()
	cap.buffer_length=1.0
	AudioServer.add_bus()
	var bus:=AudioServer.get_bus_count()-1
	AudioServer.set_bus_name(bus,"VanguardCardReceipt")
	AudioServer.add_bus_effect(bus,cap)
	for lane:AudioStreamPlayer in host._battle_audio._card_call_players:lane.bus="VanguardCardReceipt"
	await click_here(_at(hand))
	var confirm:=board.find_child("ConfirmAction",true,false) as Button
	if not ck(confirm!=null and confirm.is_visible_in_tree() and not confirm.disabled,"allied supply has no fabricated target selection"):return
	var tail:int=v.events.back().seq
	await click_here(_at(confirm))
	if not ck(session.current_view().events.any(func(e):return e.kind=="use" and e.get("card")=="ys_liangcao")
		and board._played.get_child_count()>0,"native click/confirm creates a true use, hand-to-public stack"):return
	await _draw("02-yuanshou-supply.png")
	await create_timer(0.22).timeout
	var amplitude:=0.0
	for pair in cap.get_buffer(cap.get_frames_available()):amplitude=maxf(amplitude,absf(pair.x))
	proofs.append({"committed_11093_peak_db":linear_to_db(amplitude) if amplitude>0 else -200})
	if not ck(amplitude>0.001 and Calls.path("ys_liangcao","",v.players[0]).contains("card_11093_"),
		"committed supply plays PC card_11093 into WASAPI"):return
	var seen:Array[int]=[]
	var end:=Time.get_ticks_msec()+7500
	while Time.get_ticks_msec()<end:
		v=session.current_view()
		seen.clear()
		for e:Dictionary in v.events:
			if int(e.seq)>tail and e.kind=="draw" and int(e.get("amount",0))==1:
				seen.append(int(e.actor))
		if seen.size()>=3:break
		# The fixture's remaining seats decline legal optional responses;
		# target routing and settlement still belong to the real kernel.
		var who:=kernel.waiting_seat()
		if who<0:break
		var decision:Dictionary=kernel.view_for(who).decision
		var skips:Array=decision.options.filter(func(o):return o.action=="pass")
		if not skips.is_empty():
			if not ck(kernel.submit(who,decision.request_id,decision.revision,skips[0].id).ok,"optional response passed through the native rule request"):return
			session._publish()
		else:break
		await process_frame
	proofs.append({"draw_recipients":seen})
	if not ck(seen==[0,2,4],"effect draws only for the three owned allied seats in order"):return
	_write()
	print("PC_YUANSHOU_VANGUARD_SLICE PASS ",proofs.size())
	host.queue_free()
	await frames(18)
	quit()


func _at(n:Control)->Vector2:
	return n.get_global_transform_with_canvas()*(n.size/2)
