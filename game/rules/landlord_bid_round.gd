extends RefCounted
## Ordinary three-seat bidding: the host supplies the order and commands.
## The pinned client config says one round, 3 immediately wins, otherwise highest.
## No balances, clock policy, AI choices, offers, or round-start side effects.

enum Phase { CLOSED, BIDDING, RESOLVED }
const SEATS := 3
const PASS := 0
const MAX_BID := 3

var _phase := Phase.CLOSED
var _revision := 0
var _order := PackedInt32Array()
var _turn := 0
var _highest := 0
var _highest_seat := -1


static func legal_values(from: int) -> PackedInt32Array:
	match from:
		0: return PackedInt32Array([1, 2, 3])
		1: return PackedInt32Array([PASS, 2, 3])
		2: return PackedInt32Array([PASS, 3])
		_: return PackedInt32Array()


func begin(order: PackedInt32Array) -> bool:
	# The caller must explicitly resolve/abort the old round before beginning a new one.
	if _phase == Phase.BIDDING or order.size() != SEATS:
		return false
	for seat in range(SEATS):
		if not order.has(seat):
			return false
	_order = order.duplicate()
	_turn = 0
	_highest = 0
	_highest_seat = -1
	_phase = Phase.BIDDING
	_revision += 1
	return true


func abort() -> void:
	if _phase == Phase.CLOSED:
		return
	_order.clear()
	_turn = 0
	_highest = 0
	_highest_seat = -1
	_phase = Phase.CLOSED
	_revision += 1


func apply(seat: int, expected_revision: int, bid: int) -> bool:
	if _phase != Phase.BIDDING or expected_revision != _revision or seat != _order[_turn] 			or not legal_values(_highest).has(bid):
		return false
	if bid > _highest:
		_highest = bid
		_highest_seat = seat
	_turn += 1
	if bid == MAX_BID or _turn == SEATS:
		_phase = Phase.RESOLVED
	_revision += 1
	return true


func view_for(viewer_seat: int, interactive := true) -> Dictionary:
	var active := _order[_turn] if _phase == Phase.BIDDING else -1
	# Public information is the current bid/turn and, once resolved, the winner.
	# Only a controlled acting seat receives choices. Spectator/replay pass interactive=false.
	var control := interactive and active >= 0 and viewer_seat == active
	return {"phase": _phase, "revision": _revision, "active_seat": active, "highest_bid": _highest,
		"landlord_seat": _highest_seat if _phase == Phase.RESOLVED else -1,
		"legal_bids": legal_values(_highest) if control else PackedInt32Array()}
