extends Control
## Connects the real lobby selection handoff to the original three-seat table
## pattern. Public counts and a private hand appear only after card messages.

signal back_requested

const DealProjection := preload("res://rules/landlord_deal_projection.gd")
const Avatar := preload("res://presentation/original_pc/table/avatar_card.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Local := preload("res://appearance/local_resources.gd")
const STAGE := Vector2(1334, 750)
const EXTENT := Vector2(175, 233)
const OPPONENT_LAYOUT := [[4, 6], [2, 6], [4, 8]]
const ROOM_ART := "original_pc/landlord_room/"
const BACKDROP := "original_pc/board_surface/table_19_1.jpg"

var _state := DealProjection.new()
var _backdrop: TextureRect
var _counts: Array[Label] = []
var _stack: Label
var _status: Label
var _hand: Control


func setup(app: Control, packet: Dictionary) -> bool:
	if not _state.open(packet, 0):
		return false
	name = "NativeLandlordDealTable"
	size = STAGE
	mouse_filter = MOUSE_FILTER_IGNORE
	_backdrop = _image(self, BACKDROP, Rect2(Vector2.ZERO, STAGE))
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	app.resized.connect(_fit.bind(app))
	_fit(app)
	var v := _state.view()
	_image(self, "original_pc/front/login-bg.png", Rect2(5, 5, 302, 102))
	app._label(self, "欢乐斗地主 · 三席牌桌", 24, Vector2(156, 29), Vector2(295, 35))
	app._label(self, "普通场 · %d 倍" % v.highest_bid, 19, Vector2(156, 63), Vector2(295, 31))
	for seat: Dictionary in v.seats:
		var slot := seat_rect(STAGE, v.seats[0].action_no, seat.action_no)
		var portrait := Avatar.new()
		portrait.name = "LandlordTableSeat%d" % seat.seat
		portrait.configure(seat.hero.trim_prefix("pc_hero_").to_int(), seat.hero)
		portrait.position = slot.position
		portrait.size = slot.size
		portrait.focus_mode = Control.FOCUS_NONE
		portrait.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(portrait)
		portrait.select_face(true, false)
		var role := _image(self, ROOM_ART + ("game_figure_zhu.png" if seat.role == "landlord" else "game_figure_nong.png"),
			Rect2(slot.end.x - 43, slot.position.y - 5, 43, 47))
		role.name = "LandlordSeatRole%d" % seat.seat
		var role_name := "地主" if seat.role == "landlord" else "农民"
		var caption := "%d号 · %s%s" % [seat.action_no, role_name, " · 你" if seat.seat == v.viewer else ""]
		var caption_y := slot.position.y-39.0 if seat.seat == v.viewer else slot.end.y+15.0
		app._label(self, caption, 22, Vector2(slot.get_center().x, caption_y), Vector2(164, 30))
		var count := app._label(self, "", 19, Vector2(slot.get_center().x, caption_y+25.0), Vector2(164, 25)) as Label
		count.name = "LandlordSeatCount%d" % seat.seat
		_counts.append(count)
	_stack = app._label(self, "", 21, Vector2(1010, 46), Vector2(125, 30)) as Label
	_stack.name = "LandlordStackCount"
	_status = app._label(self, "", 23, Vector2(665, 529), Vector2(850, 33)) as Label
	_status.name = "LandlordDealStatus"
	_hand = Control.new()
	_hand.name = "LandlordOwnHand"
	_hand.mouse_filter = MOUSE_FILTER_IGNORE
	_hand.position = Vector2(94, 563)
	_hand.size = Vector2(1040, 182)
	add_child(_hand)
	var extent := Vector2(182, 44)
	var back := app._hit(self, "BackToLandlordSelection", "返回选将结果", Vector2(1171, 46), extent,
		func(): back_requested.emit(), "MidButton") as Button
	_image(back, "original_pc/front/lobby/ui/publicui_setting_btn_bg.png", Rect2(Vector2.ZERO, extent))
	app._label(back, "返回选将结果", 20, extent/2, extent)
	_render()
	return true


func apply_opening_move(member: Dictionary) -> bool:
	if not _state.apply_opening_move(member):
		return false
	_render()
	return true


func apply_stack_size(member: Dictionary) -> bool:
	if not _state.apply_stack_size(member):
		return false
	_render()
	return true


func _render() -> void:
	var v := _state.view()
	var saw_move := false
	for seat: Dictionary in v.seats:
		var n: int = seat.hand_count
		_counts[seat.seat].visible = n >= 0
		if n >= 0:
			_counts[seat.seat].text = "手牌 %d" % n
			saw_move = true
	_stack.visible = v.stack >= 0
	if _stack.visible:
		_stack.text = "牌堆 %d" % v.stack
	_status.text = "仅显示已收到的移牌通知，未接入出牌。" if saw_move else "尚未收到开局移牌通知 · 当前未发牌"
	var ids: PackedInt32Array = v.own_cards
	for i in range(_hand.get_child_count(), ids.size()):
		var card := Tile.new()
		_hand.add_child(card)
		card.setup(DealProjection.printed_card(ids[i]), false, false, false, true)
	var pitch := minf(Tile.FACE.x, (_hand.size.x-Tile.FACE.x)/maxi(ids.size()-1, 1))
	for i in ids.size():
		var card := _hand.get_child(i) as Tile
		card.set_slot(Vector2(i*pitch, 0), Tile.FACE.x if i == ids.size()-1 else pitch, 1.0)


func _fit(app: Control) -> void:
	var k: float = app._stage.scale.x
	if k <= 0.0:
		return
	var field := app.size/k
	_backdrop.position = (STAGE-field)/2
	_backdrop.size = field


func _image(parent: Control, path: String, rect: Rect2) -> TextureRect:
	var n := TextureRect.new()
	n.texture = Local.get_local(path) as Texture2D
	n.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	n.mouse_filter = MOUSE_FILTER_IGNORE
	n.position = rect.position
	n.size = rect.size
	parent.add_child(n)
	return n


static func seat_rect(field: Vector2, own_no: int, seat_no: int) -> Rect2:
	# PC GamePlayerLogic.lua:492–543,744–752, SgsConfig.lua:393–406,917–919.
	# The slots follow circular action order starting *after* the local seat.
	var center := Vector2(field.x - 97.5, field.y - 126.5)
	if seat_no != own_no:
		var index: int = OPPONENT_LAYOUT[own_no-1][posmod(seat_no-own_no, 3)-1]
		var pitch := EXTENT.x + (field.x-7.0*EXTENT.x-20.0)/6.0
		center = Vector2(center.x-(index-2)*pitch, EXTENT.y/2 + (165.0 if index in [2,8] else 20.0))
	return Rect2(center-EXTENT/2, EXTENT)
