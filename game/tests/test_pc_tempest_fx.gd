extends SceneTree

const Fx := preload("res://presentation/original_pc/table/tempest_fx.gd")
const Spine := preload("res://appearance/pc_spine36.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const FRAME := {
	0: Rect2(1112, 558, 150, 198),
	1: Rect2(18, 228, 144, 191),
	2: Rect2(220, 132, 144, 191),
}
const YULI := [
	[1, "SS_2026smc_leishashouji1", 15.0 / 30.0],
	[7, "SS_2026smc_leishashouji2", 23.0 / 30.0],
	[-1, "SS_2026smc_huixue", 35.0 / 30.0],
]
var _failed := false
var _starts: Array[Vector2i] = []
var _holes: Array[int] = []
var _emitted_pages: Dictionary = {}
var _bounds_lo := Vector2(INF, INF)
var _bounds_hi := Vector2(-INF, -INF)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var fx := Fx.new()
	root.add_child(fx)
	fx.layout(Vector2(1334, 750), FRAME)
	fx.effect_started.connect(_started.bind(fx))
	fx.jimie_opened_holes.connect(func(seats: Array[int]) -> void: _holes = seats)
	_expect(not fx.play_yuli_hit(0, 0) and not fx.play_yuli_hit(-1, 1), "zero or foreign target has no native damage cue")
	_expect(not fx.sync_tingwei_chain(1, true, -1, true), "ordinary chain never mounts this component")
	var bad := Spine.new()
	_expect(not bad.open_effect(Spine.TEMPEST_TINGWEI, "absent_track", true), "current zero-return ABI still rejects missing track")
	bad.free()
	var misplaced_zero := Spine.new()
	_expect(not misplaced_zero.open_effect(Fx.YU_PREVENT, "play2", true), "authorized zero track does not carry across stem")
	misplaced_zero.free()
	for test: Array in YULI:
		var accepted := fx.play_yuli_hit(1, test[0]) if int(test[0]) > 0 else fx.play_yuli_prevent(1)
		if not _expect(accepted and await _settled() and fx._impacts.size() == 1, "mount " + test[1]):
			break
		var rig := fx._impacts[0].rig
		_expect(String(rig.name) == test[1] and rig.z_index == 99 and rig.position == FRAME[1].get_center(), "same target, distinct native artwork")
		_expect(is_equal_approx(rig.duration, test[2]) and rig._pages.size() == 1, "native duration and page count")
		fx.advance(float(test[2]) - 0.015)
		_expect(fx._impacts.size() == 1, "native one-shot held until COMPLETE")
		fx.advance(0.02)
		_expect(fx._impacts.is_empty(), "native one-shot removed on COMPLETE")

	_expect(fx.sync_tingwei_chain(1, true, 0, true) and await _settled(), "confirmed original source mounts intro")
	if _expect(fx.has_tingwei_chain(1) and fx._chains[1].rig != null, "chain rig exists"):
		var chain := fx._chains[1].rig
		_expect(chain.duration == 1.0 and chain.position == FRAME[1].get_center() - Vector2(0, 10), "portrait anchor up ten design pixels")
		fx.advance(0.95)
		_expect(chain.duration == 1.0 and fx.sync_tingwei_chain(1, true, 0) and fx._chains[1].rig == chain, "state sync cannot restart an intro")
		fx.advance(0.06)
		_expect(chain.duration == 0.0 and not fx.is_processing(), "authored intro COMPLETE changes to known zero-duration hold")
		_expect(chain.get_child_count() > 0 and chain._layers[0].visible and not chain._layers[0].xy.is_empty(), "hold displays real native geometry")
		_expect(not fx.sync_tingwei_chain(1, false, -1) and not fx.has_tingwei_chain(1), "actual unlink removes hold")
	var call_count := _starts.size()
	_expect(fx.sync_tingwei_chain(1, true, 0) and await _settled(), "resume already-linked seat silently")
	_expect(fx.has_tingwei_chain(1) and fx._chains[1].rig.duration == 0.0 and _starts.size() == call_count, "resume never repeats live intro")
	fx.sync_tingwei_chain(1, true, -1)
	_expect(not fx.has_tingwei_chain(1), "replacement provenance clears previous native hold")

	_expect(fx.play_jimie(0, [1, 1, -1, 0]) and await _settled(), "confirmed stock eclipse mounted")
	if _expect(is_instance_valid(fx._eclipse_rig) and is_instance_valid(fx._eclipse_mask), "eclipse rig plus independent inverted mask exist"):
		var eclipse := fx._eclipse_rig
		var mask := fx._eclipse_mask
		_expect(eclipse.z_index == 100 and eclipse.position == Vector2(667, 375) and eclipse._pages.size() == 10, "full-table native atlas z100, center")
		_expect(mask.z_index == 99 and mask.holes.is_empty() and mask.mouse_filter == Control.MOUSE_FILTER_STOP
			and mask.get_rect() == Rect2(0, 0, 1334, 750), "opaque z99 pre-roll still intercepts whole board")
		eclipse.pose_sampled.connect(_measure)
		eclipse.advance(0.0)
		for tick in range(1, 583):
			fx.advance(1.0 / 120.0)
			if tick == 355:
				_expect(mask.holes.is_empty() and _holes.is_empty(), "no hole before actual shijian")
			if tick == 357:
				_expect(_holes == [0, 1] and mask.holes == [FRAME[0], FRAME[1]], "shijian opens only confirmed actors' exact rectangles")
			if not is_instance_valid(fx._eclipse_mask):
				_expect(tick in [580, 581], "completion is frame 145 at 30fps")
				break
		_expect(fx._eclipse_mask == null and fx._eclipse_rig == eclipse, "COMPLETE clears blocking mask immediately and defers disposing skeleton")
		_expect(_emitted_pages.size() == 10 and _bounds_lo.distance_to(Vector2(-773.2112, -449.6198)) < 0.8
			and _bounds_hi.distance_to(Vector2(770.9258, 445.0642)) < 0.8, "sampled all ten pages and stock pose extremes")
		fx.advance(0.02)
		_expect(fx._eclipse_rig == eclipse, "still in 1/30s removal delay")
		fx.advance(0.02)
		_expect(fx._eclipse_rig == null and fx.get_child_count() == 0, "delayed disposal does not leave stage/input nodes")

	_expect(_starts == [Vector2i(1598, 1), Vector2i(1598, 1), Vector2i(1598, 1), Vector2i(1599, 1), Vector2i(1600, 0)], "correct cue ownership and exact start count")
	fx.play_jimie(0, [2])
	var issued_starts := _starts.size()
	fx.stop()
	await _settled()
	_expect(fx.get_child_count() == 0 and _starts.size() == issued_starts, "stop cannot mount an obsolete async dispatch")
	print("PC_TEMPEST_081_ASSET_POSES pages=%s bounds=%s..%s starts=%s" % [
		_emitted_pages.keys(), _bounds_lo, _bounds_hi, _starts])
	fx.queue_free()
	await process_frame
	if not _failed:
		print("PC_TEMPEST_081_FX_PASS")
	quit(1 if _failed else 0)


func _settled() -> bool:
	var loader := Loads.live()
	var deadline := Time.get_ticks_msec() + 9500
	while not loader._pending.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	return loader._pending.is_empty()


func _started(spell: int, seat: int, fx: Fx) -> void:
	fx.set_process(false)
	_starts.append(Vector2i(spell, seat))


func _measure(packet: Array, paged: bool) -> void:
	if not paged:
		return
	for index in range(int(packet[0])):
		var offset := 1 + 6 * index
		var vertices: PackedVector2Array = packet[offset + 3]
		if not vertices.is_empty():
			_emitted_pages[int(packet[offset + 1])] = true
		for at: Vector2 in vertices:
			_bounds_lo = _bounds_lo.min(at)
			_bounds_hi = _bounds_hi.max(at)


func _expect(ok: bool, message: String) -> bool:
	if not ok:
		_failed = true
		push_error("PC_TEMPEST_081 " + message)
	return ok
