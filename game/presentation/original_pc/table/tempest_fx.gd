extends Node2D
## Shen Ma Chao's confirmed 1598/1599/1600 visuals. Table supplies only public
## event provenance and current portrait geometry; this node knows no game rules.

signal effect_started(spell: int, seat: int)
signal jimie_opened_holes(seats: Array[int])
signal tingwei_art_changed(seat: int, visible: bool)

const Spine := preload("res://appearance/pc_spine36.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const DESIGN := Vector2(1334, 750)
const YU_HIT := Spine.TEMPEST_ROOT + "yuli/SS_2026smc_leishashouji"
const YU_PREVENT := Spine.TEMPEST_ROOT + "yuli/SS_2026smc_huixue"
const JIMIE := Spine.TEMPEST_ROOT + "jimie/SS_smc_dazhao"
const JIMIE_REMOVE_DELAY := 1.0 / 30.0
const PLAYER_LAYER := 99
const MASK_LAYER := 99
const ECLIPSE_LAYER := 100

class Chain extends RefCounted:
	var rig: Spine
	var source := -1
	var play_intro := false
	var awaiting_texture := true

class Impact extends RefCounted:
	var rig: Spine
	var seat := -1

class EclipseMask extends Control:
	var holes: Array[Rect2] = []

	func update_holes(board: Vector2, rects: Array[Rect2]) -> void:
		size = board
		holes = rects
		queue_redraw()

	func _draw() -> void:
		var black: Array[Rect2] = [Rect2(Vector2.ZERO, size)]
		for hole in holes:
			var next: Array[Rect2] = []
			for area in black:
				var cut := area.intersection(hole)
				if not cut.has_area():
					next.append(area)
					continue
				for strip in [
					Rect2(area.position.x, area.position.y, area.size.x, cut.position.y - area.position.y),
					Rect2(area.position.x, cut.end.y, area.size.x, area.end.y - cut.end.y),
					Rect2(area.position.x, cut.position.y, cut.position.x - area.position.x, cut.size.y),
					Rect2(cut.end.x, cut.position.y, area.end.x - cut.end.x, cut.size.y),
				]:
					if strip.has_area():
						next.append(strip)
			black = next
		for area in black:
			draw_rect(area, Color.BLACK)

var _board := Vector2.ZERO
var _frames: Dictionary = {}
var _chains: Dictionary[int, Chain] = {}
var _impacts: Array[Impact] = []
var _eclipse_rig: Spine
var _eclipse_mask: EclipseMask
var _eclipse_seats: Array[int] = []
var _eclipse_open := false
var _eclipse_hold := 0.0
var _eclipse_token := 0
var _generation := 0


func _ready() -> void:
	set_process(false)


func layout(board: Vector2, portrait_frames: Dictionary) -> void:
	_board = board
	_frames = portrait_frames.duplicate()
	for seat: int in _chains:
		if _chains[seat].rig != null:
			_layout_player(_chains[seat].rig, seat, -10.0)
	for shot in _impacts:
		_layout_player(shot.rig, shot.seat)
	if _eclipse_rig != null:
		_eclipse_rig.position = _board * 0.5
		_eclipse_rig.scale = Vector2.ONE * _design_scale()
	if _eclipse_mask != null:
		_layout_eclipse_mask()


func play_yuli_hit(target: int, applied_amount: int) -> bool:
	return applied_amount > 0 and _play_impact(target, YU_HIT + str(mini(2, applied_amount)))


func play_yuli_prevent(target: int) -> bool:
	# The stock clip name is "huixue", but its producer is prevent damage, not HP recovery.
	return _play_impact(target, YU_PREVENT)


func _play_impact(target: int, stem: String) -> bool:
	if not is_inside_tree() or not _frame(target).has_area():
		return false
	var paths := Spine.effect_paths(stem)
	if paths.is_empty():
		return false
	Loads.live().prepare(paths, _mount_impact.bind(_generation, target, stem, paths.size()))
	return true


func _mount_impact(resources: Dictionary, generation: int, target: int, stem: String, pages: int) -> void:
	if not is_inside_tree() or generation != _generation or resources.size() != pages or not _frame(target).has_area():
		return
	var rig := _open(stem, "play", PLAYER_LAYER)
	if rig == null:
		return
	var shot := Impact.new()
	shot.rig = rig
	shot.seat = target
	_impacts.append(shot)
	_layout_player(rig, target)
	set_process(true)
	effect_started.emit(1598, target)


func sync_tingwei_chain(target: int, chained: bool, native_source: int, animate := false) -> bool:
	if not chained or native_source < 0 or not _frame(target).has_area() or not is_inside_tree():
		_clear_chain(target)
		return false
	var old: Chain = _chains.get(target)
	if old != null and old.source == native_source:
		if not animate or old.play_intro:
			return true
		# A state sync may have arrived before its live event; only that event starts play1.
	var paths := Spine.effect_paths(Spine.TEMPEST_TINGWEI)
	if paths.is_empty():
		return false
	_clear_chain(target)
	var chain := Chain.new()
	chain.source = native_source
	chain.play_intro = animate
	_chains[target] = chain
	Loads.live().prepare(paths, _mount_chain.bind(_generation, target, chain, paths.size()))
	return true


func has_tingwei_chain(target: int) -> bool:
	return _chains.has(target)


func is_tingwei_visible(target: int) -> bool:
	var chain: Chain = _chains.get(target)
	return chain != null and chain.rig != null and chain.rig.visible


func _mount_chain(resources: Dictionary, generation: int, target: int, chain: Chain, pages: int) -> void:
	if not is_inside_tree() or generation != _generation or _chains.get(target) != chain:
		return
	chain.awaiting_texture = false
	if resources.size() == pages and _frame(target).has_area():
		chain.rig = _open(Spine.TEMPEST_TINGWEI, "play1" if chain.play_intro else "play2", PLAYER_LAYER, true)
	if chain.rig == null:
		_clear_chain(target)
		return
	_layout_player(chain.rig, target, -10.0)
	tingwei_art_changed.emit(target, true)
	if chain.play_intro:
		set_process(true)
		effect_started.emit(1599, target)


func play_jimie(actor: int, targets: Array) -> bool:
	if not is_inside_tree() or not _frame(actor).has_area():
		return false
	var paths := Spine.effect_paths(JIMIE)
	if paths.is_empty():
		return false
	var participants: Array[int] = [actor]
	for value in targets:
		var seat := int(value)
		if seat >= 0 and not participants.has(seat):
			participants.append(seat)
	_eclipse_token += 1
	Loads.live().prepare(paths, _mount_eclipse.bind(_generation, _eclipse_token, participants, paths.size()))
	return true


func _mount_eclipse(resources: Dictionary, generation: int, token: int, participants: Array[int], pages: int) -> void:
	if not is_inside_tree() or generation != _generation or token != _eclipse_token or resources.size() != pages:
		return
	var rig := _open(JIMIE, "play", ECLIPSE_LAYER)
	if rig == null:
		return
	_clear_eclipse()
	_eclipse_rig = rig
	_eclipse_rig.position = _board * 0.5
	_eclipse_rig.scale = Vector2.ONE * _design_scale()
	_eclipse_seats = participants
	_eclipse_mask = EclipseMask.new()
	_eclipse_mask.name = "JiMieInvertedMask"
	_eclipse_mask.z_index = MASK_LAYER
	_eclipse_mask.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_eclipse_mask)
	_layout_eclipse_mask()
	set_process(true)
	effect_started.emit(1600, participants[0])


func _process(delta: float) -> void:
	advance(delta)


func advance(seconds: float) -> void:
	if not is_finite(seconds) or seconds < 0.0:
		return
	var playing := false
	for index in range(_impacts.size() - 1, -1, -1):
		var rig := _impacts[index].rig
		if not rig.advance(seconds) or rig.take_track_events().any(_completed):
			_drop(rig)
			_impacts.remove_at(index)
		else:
			playing = true
	for seat in _chains.keys():
		var chain := _chains[seat]
		if chain.awaiting_texture or chain.rig == null or not chain.play_intro or chain.rig.duration == 0.0:
			continue
		if not chain.rig.advance(seconds):
			_clear_chain(seat)
		elif chain.rig.take_track_events().any(_completed):
			if not chain.rig.play_track("play2", true):
				_clear_chain(seat)
		else:
			playing = true
	if _eclipse_rig != null:
		_advance_eclipse(seconds)
	if not playing and _eclipse_rig == null:
		set_process(false)


func _advance_eclipse(seconds: float) -> void:
	if _eclipse_hold > 0.0:
		_eclipse_hold -= seconds
		if _eclipse_hold <= 0.0:
			_clear_eclipse()
		return
	if not _eclipse_rig.advance(seconds):
		_clear_eclipse()
		return
	for event: Array in _eclipse_rig.take_track_events():
		if event[0] == "event" and event[1] == "shijian" and not _eclipse_open:
			_eclipse_open = true
			_layout_eclipse_mask()
			jimie_opened_holes.emit(_eclipse_seats.duplicate())
		elif _completed(event):
			_hide_eclipse_mask()
			_eclipse_hold = JIMIE_REMOVE_DELAY


func _layout_eclipse_mask() -> void:
	var rects: Array[Rect2] = []
	if _eclipse_open:
		for seat in _eclipse_seats:
			var rect := _frame(seat)
			if rect.has_area():
				rects.append(rect)
	_eclipse_mask.update_holes(_board, rects)


func _open(stem: String, track: String, z: int, loop := false) -> Spine:
	var rig := Spine.new()
	rig.name = stem.get_file()
	rig.z_index = z
	if not rig.open_effect(stem, track, loop) or not rig.supports_track_events():
		rig.free()
		return null
	add_child(rig, true)
	return rig


func _frame(seat: int) -> Rect2:
	return _frames.get(seat, Rect2())


func _design_scale() -> float:
	return minf(_board.x / DESIGN.x, _board.y / DESIGN.y)


func _layout_player(rig: Spine, seat: int, offset_y := 0.0) -> void:
	var rect := _frame(seat)
	rig.visible = rect.has_area()
	var factor := _design_scale()
	rig.position = rect.get_center() + Vector2(0.0, offset_y * factor)
	rig.scale = Vector2.ONE * factor


static func _completed(event: Array) -> bool:
	return event[0] == "complete"


func _drop(node: CanvasItem) -> void:
	if node == null:
		return
	node.hide()
	if is_inside_tree():
		remove_child(node)
	node.queue_free()


func _clear_chain(seat: int) -> void:
	var chain: Chain = _chains.get(seat)
	_chains.erase(seat)
	if chain != null and chain.rig != null:
		_drop(chain.rig)
		tingwei_art_changed.emit(seat, false)


func _hide_eclipse_mask() -> void:
	_drop(_eclipse_mask)
	_eclipse_mask = null


func _clear_eclipse() -> void:
	_hide_eclipse_mask()
	_drop(_eclipse_rig)
	_eclipse_rig = null
	_eclipse_seats.clear()
	_eclipse_open = false
	_eclipse_hold = 0.0


func stop() -> void:
	_generation += 1
	for shot in _impacts:
		_drop(shot.rig)
	_impacts.clear()
	for seat in _chains.keys():
		_clear_chain(seat)
	_clear_eclipse()
	set_process(false)


func _exit_tree() -> void:
	# Descendants already received _exit_tree; don't detach while the parent is traversing.
	_generation += 1
	for node in get_children():
		node.hide()
		node.queue_free()
	_chains.clear()
	_impacts.clear()
	_eclipse_rig = null
	_eclipse_mask = null
	_eclipse_seats.clear()
	_eclipse_open = false
	_eclipse_hold = 0.0
