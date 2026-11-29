extends Node2D
## Ordinary physical Slash / Duel / Dismantle: GameAnimLogic.onMsgUseCard L351–355,373–402.
## Only an accepted public use can start a trace. This is not a drag preview.

const Rays := preload("res://presentation/original_pc/tricks/target_rays.gd")
const BattleCues := preload("res://presentation/public_battle_cues.gd")
const MAX_IN_FLIGHT := 8
var _lanes: Array[Rays] = []
var _seen := -1
var _origins: Dictionary = {}
var _unit := 1.0


func offer(events: Array[Dictionary], origins: Dictionary, unit: float) -> void:
	relayout(origins, unit)
	for event: Dictionary in events:
		var seq := int(event.get("seq", -1))
		if seq <= _seen or not BattleCues.has_ordinary_committed_ray(event):
			continue
		_seen = seq
		var lane := _idle_lane()
		if lane != null:
			lane.offer(event)


func _idle_lane() -> Rays:
	for lane: Rays in _lanes:
		if not lane.visible:
			return lane
	# A normal-rate room rarely has more than three traces in flight.
	# Don't interrupt an accepted trace merely because a second use arrived.
	if _lanes.size() >= MAX_IN_FLIGHT:
		return null
	var lane := Rays.new()
	add_child(lane)
	lane.relayout(_origins, _unit)
	_lanes.append(lane)
	return lane


func relayout(origins: Dictionary, unit: float) -> void:
	_origins = origins
	_unit = unit
	for lane: Rays in _lanes:
		lane.relayout(origins, unit)


func stop() -> void:
	for lane: Rays in _lanes:
		lane.stop()


func reset() -> void:
	_seen = -1
	for lane: Rays in _lanes:
		lane.reset()
