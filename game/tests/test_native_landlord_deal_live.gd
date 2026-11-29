extends "res://tests/test_native_landlord_opening_live.gd"

const Board := preload("res://presentation/original_pc/landlord/deal_view.gd")
const Deal := preload("res://rules/landlord_deal_projection.gd")


func _run() -> void:
	create_timer(50).timeout.connect(func(): ck(false, "native Rule55 deal preview timeout"))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			out = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),"isolated Windows evidence"):
		return
	if not _layouts():
		return
	root.size = Vector2i(1334,750)
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	app = scene.instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login") \
			or not await signin("rule55-deal-037",PASS_A):
		return
	Prefs.live().choose_motion("off")
	if not await tap("Landlord") or not await tap("LandlordOpening"):
		return
	var room := app._overlay.get_node("NativeLandlordRoom") as Control
	page = room.get_node("NativeLandlordOpening")
	if not ck(not btn("ReviewLandlordDealTable").is_visible_in_tree() and btn("LandlordStart").disabled,
			"correct Rule55 entry gates its table on all three selections"):
		return
	if not await tap("BeginLandlordBidding") or not await _await_button("OpeningBid_3") \
			or not await tap("OpeningBid_3") or not await tap("OpeningHero0") \
			or not await tap("ConfirmLandlordHero") or not _await_phase(Opening.Phase.READY):
		return
	var session: Opening = page._session
	var packet := session.handoff()
	if not _projection_contract(packet) or not await tap("ReviewLandlordDealTable"):
		return
	var board: Board = page._deal_view
	if not ck(is_instance_valid(board) and not board._stack.visible and board._hand.get_child_count()==0 \
			and board._counts.all(func(c): return not c.visible) and not page._cards.visible \
			and not is_instance_valid(app._board) and board._status.text.contains("未发牌"),
			"real handoff enters a dedicated board; no synthetic stock count, cards or identity match"):
		return
	for seat: Dictionary in packet.seats:
		var view := board.get_node("LandlordTableSeat%d" % seat.seat) as Control
		var role := board.get_node("LandlordSeatRole%d" % seat.seat) as TextureRect
		if not ck(view.option_id==seat.hero and view.get_rect().is_equal_approx(Board.seat_rect(Board.STAGE, 1, seat.action_no))
				and role.texture!=null, "seat %d carries authenticated local selection, seat coordinates and role art" % seat.seat):
			return
	await _draw("01-table-with-no-notifications.png")
	# The live scene has no sender. These are isolated, decoded fixture members.
	if not ck(board.apply_stack_size({"cardstackcnt": 154}) and board._stack.text=="牌堆 154" \
			and board.apply_opening_move(_move(2,3,[0,0,0])) and board._counts[2].text=="手牌 3" \
			and board._hand.get_child_count()==0 and not board._counts[1].visible,
			"independent stack snapshot; remote move count does not create a face"):
		return
	if not ck(board.apply_opening_move(_move(0,2,[1,112])) and board.apply_opening_move(_move(0,1,[138])) \
			and board.apply_opening_move(_move(1,4,[])), "native received IDs render; additional count is not tied to a hardcoded deal size"):
		return
	if not ck(board._hand.get_child_count()==3 and board._counts[0].text=="手牌 3" and board._counts[1].text=="手牌 4" \
			and board._hand.get_child(0)._type=="juedou" and board._hand.get_child(1)._type=="sha" \
			and board._hand.get_child(2)._type=="sha" and board._hand.get_child(1)._caption.contains("火杀") \
			and board._hand.get_child(2)._caption.contains("雷杀") and not board._hand.get_child(0)._layers.is_empty() \
			and board._hand.get_child(0).disabled and board._hand.get_child(0).focus_mode==Control.FOCUS_NONE \
			and board._stack.text=="牌堆 154", "real physical card art and nature are read-only; movement never fabricates a stack update"):
		return
	await _draw("02-table-with-decoded-fixture.png")
	root.size = Vector2i(1024,768)
	await frames(6)
	# canvas_items expands logical coordinates at this ratio; root.size alone
	# is measured in window pixels while the Controls here are in canvas units.
	var visible_area := root.get_visible_rect()
	if not ck(visible_area.encloses(board.get_node("LandlordTableSeat0").get_global_rect())
			and visible_area.encloses(board._hand.get_global_rect()), "table and hand remain inside 4:3 viewport"):
		return
	await _draw("03-table-in-4x3.png")
	if not await tap("BackToLandlordSelection") or not ck(not is_instance_valid(page._deal_view) \
			and page._cards.visible and btn("ReviewLandlordDealTable").has_focus() \
			and session.handoff()==packet, "back restores same locked selection without mutating handoff"):
		return
	if not await tap("ReviewLandlordDealTable"):
		return
	board = page._deal_view
	if not ck(board._hand.get_child_count()==0 and not board._stack.visible, "reentry cannot leak old private faces"):
		return
	await _escape()
	if not ck(not is_instance_valid(page._deal_view) and btn("ReviewLandlordDealTable").has_focus(), "Escape returns to locked selection first"):
		return
	await _escape()
	if not ck(not is_instance_valid(room._opening) and not app.accounts.current.progress.has("landlord"),
			"room restored without result/reward or play data"):
		return
	_write()
	print("NATIVE_LANDLORD_DEAL_PREVIEW_PASS ", proofs.size())
	app.queue_free()
	await frames(20)
	quit()


func _layouts() -> bool:
	var field := Vector2(1334, 750)
	for own in range(1,4):
		var self_box := Board.seat_rect(field, own, own)
		var next_box := Board.seat_rect(field, own, posmod(own,3)+1)
		var last_box := Board.seat_rect(field, own, posmod(own+1,3)+1)
		var right: Vector2 = [Vector2(856.8333,136.5), Vector2(1236.5,281.5), Vector2(856.8333,136.5)][own-1]
		var left: Vector2 = [Vector2(477.1667,136.5), Vector2(477.1667,136.5), Vector2(97.5,281.5)][own-1]
		if not ck(self_box.get_center()==Vector2(1236.5,623.5) and next_box.get_center().is_equal_approx(right)
				and last_box.get_center().is_equal_approx(left), "PC circular action order and slot indexes for self #%d" % own):
			return false
	return true


func _projection_contract(packet: Dictionary) -> bool:
	var p := Deal.new()
	var wrong := packet.duplicate(true)
	wrong.rule_id = 33
	if not ck(p.view().is_empty() and not p.apply_stack_size({"cardstackcnt":100}) and not p.open(wrong,0)
			and not p.open(packet,3) and p.open(packet,0) and not p.open(packet,0), "only a valid not-yet-dealt Rule55 handoff can bind one player"):
		return false
	var before := p.view()
	var bad_zone := _move(0,1,[1])
	bad_zone.fromZone = 2
	if not ck(not p.apply_opening_move(bad_zone) and not p.apply_opening_move(_move(0,2,[1])) \
			and not p.apply_opening_move(_move(0,2,[1,1])) and not p.apply_opening_move(_move(0,1,[161])) \
			and not p.apply_opening_move(_move(3,1,[5])) and not p.apply_stack_size({"cardstackcnt":-1})
			and p.view()==before and not before.has("stock") and not before.has("commands"), "wrong zones, duplicate IDs, incomplete own hand and invalid counts are atomic"):
		return false
	var public_data := _move(1,2,[1,2])
	if not ck(p.apply_opening_move(public_data) and p.apply_opening_move(_move(0,1,[1])),
			"projection keeps public count but drops any sent remote faces"):
		return false
	var visible := p.view()
	visible.own_cards[0] = 99
	visible.seats[1].hero = "modified"
	return ck(not p.apply_opening_move(_move(0,1,[1])) and not p.apply_opening_move(_move(1,160,[])) \
		and p.view().own_cards==PackedInt32Array([1]) and p.view().seats[1].hero==packet.seats[1].hero \
		and p.view().seats[1].hand_count==2 and not p.view().seats[1].has("data"), "private snapshot is copied, over-capacity discarded and repeated own physical ID rejected")


func _move(to: int, count: int, cards: Array) -> Dictionary:
	return {"fromId":255, "toId":to, "fromZone":Deal.CARDPILE, "toZone":Deal.HAND,
		"spellId":0, "cardCnt":count, "dataCnt":cards.size(), "data":cards}
