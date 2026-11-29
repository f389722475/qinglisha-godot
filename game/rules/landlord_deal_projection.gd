extends RefCounted
## Opening-only client projection of decoded Rule55 card moves. This is not a
## deal authority: the selected stock's order never enters the player view.

const Opening := preload("res://rules/landlord_opening.gd")
const Prints := preload("res://content/pc_military_prints.gd")
const CARDPILE := 1 # MoveCardLogic.lua:15.
const HAND := 5 # MoveCardLogic.lua:19.

var _viewer := -1
var _high_bid := 0
var _seats: Array[Dictionary] = []
var _counts := PackedInt32Array([-1, -1, -1]) # No count reported yet.
var _visible := PackedInt32Array()
var _stack := -1


func open(handoff: Dictionary, viewer: int) -> bool:
	if _viewer >= 0 or not viewer in range(Opening.SEATS):
		return false
	if handoff.get("version") != Opening.FORMAT or handoff.get("mode_id") != Opening.MODE_ID \
			or handoff.get("section_id") != Opening.SECTION_ID or handoff.get("rule_id") != Opening.RULE_ID \
			or handoff.get("stock_source_sha256") != Prints.SHA256 or handoff.get("deal_started") != false:
		return false
	var seats: Variant = handoff.get("seats")
	var landlord: Variant = handoff.get("landlord")
	var order: Variant = handoff.get("action_order")
	var bid: Variant = handoff.get("highest_bid")
	if not seats is Array or seats.size() != Opening.SEATS or not landlord is int \
			or not landlord in range(Opening.SEATS) or not bid is int or not bid in [1, 2, 3] \
			or not order is PackedInt32Array or order.size() != Opening.SEATS:
		return false
	var staged: Array[Dictionary] = []
	for i in Opening.SEATS:
		if order[i] != (landlord + i) % Opening.SEATS:
			return false
		var seat: Variant = seats[i]
		if not seat is Dictionary:
			return false
		var hero: Variant = seat.get("hero")
		var role := "landlord" if i == landlord else "farmer"
		var action_no: int = order.find(i) + 1
		if seat.get("seat") != i or seat.get("action_no") != action_no or seat.get("role") != role \
				or not hero is String or not hero.begins_with("pc_hero_") or hero.trim_prefix("pc_hero_").to_int() < 1:
			return false
		staged.append({"seat": i, "hero": hero, "role": role, "action_no": action_no})
	_viewer = viewer
	_high_bid = bid
	_seats = staged
	return true


func apply_opening_move(member: Dictionary) -> bool:
	# PubGsCMoveCard.lua:104–130; MoveCardLogic.lua:631–655.
	# Only intake from the native draw-pile zone to a seated hand, before
	# gameplay. Discards, swaps, observed replays and reserves are not this slice.
	if _viewer < 0 or member.get("fromZone") != CARDPILE or member.get("toZone") != HAND:
		return false
	var from_id: Variant = member.get("fromId")
	var to: Variant = member.get("toId")
	var count: Variant = member.get("cardCnt")
	var data_count: Variant = member.get("dataCnt")
	var data: Variant = member.get("data")
	if not from_id is int or from_id < 0 or from_id > 255 or not to is int or not to in range(Opening.SEATS) \
			or not count is int or count <= 0 or count > Prints.ROWS.size() or not data_count is int \
			or not (data is Array or data is PackedInt32Array) or data_count != data.size() or data_count > count:
		return false
	var total := 0
	for n in _counts:
		total += maxi(n, 0)
	if total + count > Prints.ROWS.size():
		return false
	if to == _viewer:
		if data_count != count:
			return false
		var received := PackedInt32Array()
		for id in data:
			if not id is int or id < 1 or id > Prints.ROWS.size() or received.has(id) or _visible.has(id):
				return false
			received.append(id)
		_visible.append_array(received)
	# Even if a source also sends faces to spectators, this player view never
	# retains remote ids. Hidden players receive a public count only.
	_counts[to] = maxi(_counts[to], 0) + count
	return true


func apply_stack_size(member: Dictionary) -> bool:
	var count: Variant = member.get("cardstackcnt")
	if _viewer < 0 or not count is int or count < 0 or count > Prints.ROWS.size():
		return false
	_stack = count
	return true


func view() -> Dictionary:
	if _viewer < 0:
		return {}
	var seats := _seats.duplicate(true)
	for seat in seats:
		seat["hand_count"] = _counts[seat.seat]
	return {"viewer": _viewer, "highest_bid": _high_bid, "seats": seats,
		"own_cards": _visible.duplicate(), "stack": _stack}


static func printed_card(id: int) -> Dictionary:
	if id < 1 or id > Prints.ROWS.size():
		return {}
	var row: Array = Prints.ROWS[id - 1]
	return {"id": id, "suit": row[0], "rank": row[1], "type": row[2], "nature": row[3] if row.size() > 3 else ""}
