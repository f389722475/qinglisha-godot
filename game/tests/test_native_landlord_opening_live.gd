extends "res://tests/test_native_demo_front.gd"

const Opening := preload("res://rules/landlord_opening.gd")
const OpeningView := preload("res://presentation/original_pc/landlord/opening_view.gd")
const Bid := preload("res://rules/landlord_bid_round.gd")
const Prints := preload("res://content/pc_military_prints.gd")
var page: Control


func _run() -> void:
	create_timer(50).timeout.connect(func(): ck(false,"native landlord opening timeout"))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),"isolated Windows evidence"):return
	if not _contract():return
	root.size=Vector2i(1334,750)
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	app=scene.instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login") or not await signin("rule55-opening-034",PASS_A):return
	Prefs.live().choose_motion("off")
	if not await tap("Landlord") or not await tap("LandlordOpening"):return
	var room := app._overlay.get_node("NativeLandlordRoom") as Control
	page = room.get_node_or_null("NativeLandlordOpening")
	if not ck(is_instance_valid(page) and not room.get_node("RoomControls").visible and btn("LandlordStart").disabled
			and not is_instance_valid(app._board),"room opens separate local Rule55 prep, not identity table or official Start"):return
	var session: Opening = page._session
	var private_view := session.view_for(0)
	var initial: PackedStringArray = private_view.candidates.duplicate()
	if not ck(private_view.phase==Opening.Phase.PREVIEW and _phase_cards(5,2) and not btn("ConfirmLandlordHero").visible
		and not private_view.has("stock") and session.view_for(-1).candidates.is_empty(),"native candidate frames and hidden slots; preview cannot configure hero"):return
	await _draw("01-private-candidate-preview.png")
	if not await tap("OpeningHero0") or not ck(is_instance_valid(page._tip) and not page._tip._body.get_parsed_text().is_empty()
		and session.view_for(0).revision==private_view.revision and session.handoff().is_empty(),"native brief cannot submit a character"):return

	if not await tap("BeginLandlordBidding") or not _await_phase(Opening.Phase.BIDDING):return
	if not await _await_button("OpeningBid_3"):return
	if not ck(session==page._session and session.view_for(0).candidates==initial
		and session.view_for(1,false).bid.legal_bids.is_empty(),"same session and candidates while bidding; noninteractive view cannot bid"):return
	root.size=Vector2i(1024,768)
	await frames(6)
	await _draw("02-bid-controls-in-4x3.png")
	var target := btn("OpeningBid_3").get_global_rect().get_center()
	await mouse(target,true)
	if not ck(session.view_for(0).phase==Opening.Phase.BIDDING,"bid commits only on valid release"):return
	await mouse(Vector2(700,90),false)
	if not ck(session.view_for(0).phase==Opening.Phase.BIDDING and session.view_for(0).bid.active_seat==0,"drag away does not send a bid"):return
	if not await tap("OpeningBid_3") or not _await_phase(Opening.Phase.PICK):return
	var after := session.view_for(0)
	if not ck(after.landlord==0 and after.order==PackedInt32Array([0,1,2])
			and after.candidates.size()==5 and after.candidates.slice(0,3)==initial
			and _phase_cards(5,0) and session.view_for(1).candidates.size()==3 and btn("ConfirmLandlordHero").is_visible_in_tree()
			and btn("ConfirmLandlordHero").disabled,"3 ends the bid immediately; own three offers plus the original landlord-only pair; farmer keeps three"):return
	root.size=Vector2i(1728,720)
	await frames(6)
	await _draw("03-post-bid-formal-selection.png")
	if not await tap("OpeningHero4") or not ck(not btn("ConfirmLandlordHero").disabled and session.handoff().is_empty(),
		"highlight alone does not lock player or publish a handoff"):return
	if not await tap("ConfirmLandlordHero") or not _await_phase(Opening.Phase.READY):return
	var packet := session.handoff()
	if not ck(packet.mode_id==58 and packet.section_id==3 and packet.rule_id==55 and packet.highest_bid==3
		and packet.seats[0].hero==after.candidates[4] and packet.seats[0].role=="landlord" and packet.seats[1].role=="farmer"
		and packet.seats[2].action_no==3 and packet.stock.size()==160 and not packet.deal_started
		and not is_instance_valid(app._board) and not app.accounts.current.progress.has("landlord"),"pre-game packet valid; no deal, gameplay, rewards or history were faked"):return
	await _draw("04-ready-before-deal.png")
	await _escape()
	if not ck(not is_instance_valid(room._opening) and room.get_node("RoomControls").visible and btn("LandlordOpening").has_focus()
		and session.view_for(0).phase==Opening.Phase.CLOSED and session.handoff().is_empty(),"leave aborts and clears the prior authorization and restores room focus"):return
	if not await tap("LandlordOpening"):return
	page=room.get_node_or_null("NativeLandlordOpening")
	if not ck(page._session!=session and page._session.view_for(0).candidates==initial
		and page._session.handoff().is_empty(),"same seed reproduces candidate set, but reentry is an independent session"):return
	var retry: Opening=page._session
	if not await tap("BeginLandlordBidding"):return
	await _escape()
	await create_timer(0.65).timeout
	if not ck(retry.view_for(0).phase==Opening.Phase.CLOSED and retry.handoff().is_empty() and room.get_node("RoomControls").visible,
		"queued local bidder cannot revive a closed session"):return
	if not await tap("Close") or not ck(not is_instance_valid(app._overlay) and app.state=="lobby","close returns to actual hall"):return
	_write()
	print("NATIVE_LANDLORD_OPENING_PASS ", proofs.filter(func(v): return v.has("check")).size())
	app.queue_free()
	await frames(20)
	quit()


func _contract() -> bool:
	var pool := OpeningView.local_pool()
	if not ck(pool.size()>=Opening.MIN_POOL and OpeningView.resources_ready(),"installed original opening cards available"):return false
	var sample := Opening.new()
	if not ck(sample.begin(234217,pool),"independent authority can initialize from pinned local pool"):return false
	var first_view := sample.view_for(0)
	var a: PackedStringArray = first_view.candidates
	var b: PackedStringArray = sample.view_for(1).candidates
	var c: PackedStringArray = sample.view_for(2).candidates
	if not ck(a.size()==3 and b.size()==3 and c.size()==3 and _unique(Array(a)+Array(b)+Array(c))==9
			and sample.view_for(0,false).candidates.is_empty() and not first_view.has("stock"),"disjoint candidate projections; a spectator sees none"):return false
	if not ck(not sample.submit_hero(0,first_view.revision,a[0]) and not sample.submit_bid(0,first_view.revision,3)
			and not sample.advance_preview(1,first_view.revision) and sample.advance_preview(0,first_view.revision),"phase gates reject early pick and wrong viewer"):return false
	var bidder := sample.view_for(0)
	var actor: int = bidder.bid.active_seat
	if not ck(not sample.submit_bid((actor+1)%3,bidder.revision,3) and not sample.submit_bid(actor,bidder.revision,0)
		and not sample.submit_bid(actor,first_view.revision,3) and sample.submit_bid(actor,bidder.revision,2),
		"actor, revision and legal-bid validation at authority"):return false
	for i in 2:
		var state:=sample.view_for(0)
		if not ck(sample.submit_bid(state.bid.active_seat,state.revision,0),"legal pass consumes exactly one seat"):return false
	var result := sample.view_for(0)
	var winner := sample.view_for(actor)
	var extra: PackedStringArray = winner.candidates.slice(3)
	var other := (actor+1)%3
	if not ck(extra.size()==2 and _unique(Array(a)+Array(b)+Array(c)+Array(extra))==11
			and sample.view_for(other).candidates.size()==3 and not sample.submit_hero(other,result.revision,extra[0]),
			"landlord alone can see/commit two nonduplicate extra candidates"):return false
	if not ck(result.landlord==actor and result.order[0]==actor and result.phase==Opening.Phase.PICK
		and not sample.submit_hero(0,result.revision,b[0]) and sample.handoff().is_empty(),"highest legal bid sets landlord; cross-seat candidate injection rejected"):return false
	for i in 3:
		var state:=sample.view_for(i)
		if not ck(sample.submit_hero(i,state.revision,state.candidates[0]),"each seat commits from its own private candidates"):return false
	var result_packet:=sample.handoff()
	var stock: PackedInt32Array = result_packet.stock
	if not ck(stock.size()==160 and _unique(Array(stock))==160 and stock.has(160) and stock.has(1)
		and result_packet.stock_source_sha256==Prints.SHA256 and result_packet.commands.size()==6,"undistributed packet conserves native physical stock and accepted commands"):return false
	stock[0]=999
	result_packet.seats[0].hero="forged"
	var fresh := sample.handoff()
	if not ck(fresh.stock[0]!=999 and fresh.seats[0].hero!="forged" and not sample.view_for(0).has("stock"),
		"mutable returned copies do not get authority or leak draw order"):return false
	sample.abort()
	return ck(sample.handoff().is_empty() and sample.view_for(0).phase==Opening.Phase.CLOSED
		and not sample.submit_hero(0,first_view.revision,a[0]),"abort retires packet and all older commands")


func _unique(items: Array) -> int:
	var seen := {}
	for item in items: seen[item]=true
	return seen.size()


func _phase_cards(slots: int, placeholders: int) -> bool:
	var cards := page.get_node("OpeningCards")
	var empties := cards.find_children("UnrevealedOffer","TextureRect",true,false)
	return cards.get_child_count()==slots and empties.size()==placeholders and (placeholders==0 or (empties[0] as TextureRect).texture!=null)


func _await_phase(phase: int) -> bool:
	return ck((page._session as Opening).view_for(0).phase==phase,"opening phase "+str(phase))


func _await_button(id: String) -> bool:
	var cutoff := Time.get_ticks_msec()+2400
	while Time.get_ticks_msec()<cutoff:
		var b:=btn(id)
		if is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled:
			return ck(true,"live button "+id)
		await process_frame
	return ck(false,"no button "+id)


func _escape() -> void:
	var event := InputEventKey.new()
	event.keycode=KEY_ESCAPE
	event.pressed=true
	root.push_input(event,true)
	event=InputEventKey.new()
	event.keycode=KEY_ESCAPE
	root.push_input(event,true)
	await frames(4)
