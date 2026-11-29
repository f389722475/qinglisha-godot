extends RefCounted
## A local Rule55 pregame coordinator, deliberately not a running card table.

const Bid := preload("res://rules/landlord_bid_round.gd")
const Prints := preload("res://content/pc_military_prints.gd")
const MODE_ID := 58
const SECTION_ID := 3
const RULE_ID := 55
const FORMAT := "local-pc-happy-fight-55-opening-v1"
const SEATS := 3
const OFFER_SIZE := 3 # Offline policy, not the unavailable server offer count.
const LANDLORD_EXTRA := 2 # Both installed happyfight.lua ordinary sections L239.
const MIN_POOL := OFFER_SIZE * SEATS + LANDLORD_EXTRA
enum Phase { CLOSED, PREVIEW, BIDDING, PICK, READY }

var _phase := Phase.CLOSED
var _revision := 0
var _seed := 0
var _first := -1
var _landlord := -1
var _multiplier := 0
var _offers: Array[PackedStringArray] = []
var _landlord_extra := PackedStringArray()
var _heroes := PackedStringArray()
var _changes: Array[Dictionary] = []
var _called := PackedInt32Array()
var _bid := Bid.new()


func begin(seed_value: int, pool: PackedStringArray) -> bool:
	if _phase != Phase.CLOSED:
		return false
	var unique := {}
	for key in pool:
		if not key.begins_with("pc_hero_") or key.trim_prefix("pc_hero_").to_int() <= 0 or unique.has(key):
			return false
		unique[key] = true
	if pool.size() < MIN_POOL:
		return false
	var bag := pool.duplicate()
	bag.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_seed = seed_value
	_first = rng.randi_range(0, SEATS-1)
	for _seat in SEATS:
		var offer := PackedStringArray()
		for _card in OFFER_SIZE:
			var index := rng.randi_range(0, bag.size()-1)
			offer.append(bag[index])
			bag.remove_at(index)
		_offers.append(offer)
	for _extra in LANDLORD_EXTRA:
		var index := rng.randi_range(0,bag.size()-1)
		_landlord_extra.append(bag[index])
		bag.remove_at(index)
	_heroes.resize(SEATS)
	_called = PackedInt32Array([-1, -1, -1])
	_phase = Phase.PREVIEW
	_revision += 1
	return true


func abort() -> void:
	if _phase == Phase.CLOSED:
		return
	_bid.abort()
	_offers.clear()
	_landlord_extra.clear()
	_heroes.clear()
	_changes.clear()
	_called.clear()
	_first = -1
	_landlord = -1
	_multiplier = 0
	_phase = Phase.CLOSED
	_revision += 1


func advance_preview(seat: int, revision: int) -> bool:
	if seat != 0 or revision != _revision or _phase != Phase.PREVIEW:
		return false
	if not _bid.begin(PackedInt32Array([_first, (_first+1)%SEATS, (_first+2)%SEATS])):
		return false
	_phase = Phase.BIDDING
	_revision += 1
	return true


func submit_bid(seat: int, revision: int, value: int) -> bool:
	if revision != _revision or _phase != Phase.BIDDING:
		return false
	var before := _bid.view_for(seat)
	if not _bid.apply(seat, before.revision, value):
		return false
	_called[seat] = value
	_changes.append({"kind": "bid", "seat": seat, "value": value})
	var after := _bid.view_for(seat)
	if after.phase == Bid.Phase.RESOLVED:
		_landlord = after.landlord_seat
		_multiplier = after.highest_bid
		# Reveal the reserved pair to precisely the seat announced as landlord.
		var eligible := _offers[_landlord]
		eligible.append_array(_landlord_extra)
		_offers[_landlord] = eligible
		_landlord_extra.clear()
		_phase = Phase.PICK
	_revision += 1
	return true


func submit_hero(seat: int, revision: int, key: String) -> bool:
	if revision != _revision or _phase != Phase.PICK or not _valid_seat(seat) 			or not _heroes[seat].is_empty() or not _offers[seat].has(key):
		return false
	_heroes[seat] = key
	_changes.append({"kind": "pick", "seat": seat, "hero": key})
	if not _heroes.has(""):
		_phase = Phase.READY
	_revision += 1
	return true


func view_for(viewer: int, interactive := true) -> Dictionary:
	var public_bid := _bid.view_for(viewer, interactive)
	# BidDialog handles original Bid phase values; it also gets this session's epoch.
	public_bid.revision = _revision
	var own := _valid_seat(viewer) and interactive and _phase in [Phase.PREVIEW, Phase.BIDDING, Phase.PICK]
	var pending: Array[bool] = []
	for i in SEATS:
		pending.append(not _heroes.is_empty() and not _heroes[i].is_empty())
	var hero := _heroes[viewer] if own else ""
	return {"phase": _phase, "revision": _revision, "seat": viewer, "landlord": _landlord,
		"order": action_order(), "bid": public_bid, "called": _called.duplicate(),
		"candidates": _offers[viewer].duplicate() if own else PackedStringArray(),
		"own_hero": hero, "locked": pending, "selected_heroes": _heroes.duplicate() if _phase == Phase.READY else PackedStringArray()}


func action_order() -> PackedInt32Array:
	return PackedInt32Array() if _landlord < 0 else PackedInt32Array([_landlord, (_landlord+1)%SEATS, (_landlord+2)%SEATS])


func handoff() -> Dictionary:
	# No player view contains draw cards (neither face-up nor stripped). The
	# future authoritative table consumes a copy, never the preview controls.
	if _phase != Phase.READY or Prints.ROWS.size() != 160:
		return {}
	var deck := PackedInt32Array()
	for id in range(1, Prints.ROWS.size()+1):
		deck.append(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed ^ 0x594155
	for i in range(deck.size()-1, 0, -1):
		var j := rng.randi_range(0, i)
		var card := deck[i]
		deck[i] = deck[j]
		deck[j] = card
	var seats: Array[Dictionary] = []
	var order := action_order()
	for i in SEATS:
		seats.append({"seat": i, "action_no": order.find(i)+1, "hero": _heroes[i],
			"role": "landlord" if i == _landlord else "farmer"})
	return {"version": FORMAT, "mode_id": MODE_ID, "section_id": SECTION_ID, "rule_id": RULE_ID, "seed": _seed,
		"deal_started": false, "landlord": _landlord, "action_order": order, "highest_bid": _multiplier,
		"seats": seats, "stock": deck, "stock_source_sha256": Prints.SHA256, "commands": _changes.duplicate(true)}


static func _valid_seat(seat: int) -> bool:
	return seat >= 0 and seat < SEATS
