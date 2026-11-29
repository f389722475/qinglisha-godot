extends SceneTree

const FX := preload("res://presentation/original_pc/table/wuyi_card_fx.gd")
const Spine := preload("res://appearance/pc_spine36.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const VARIANTS := [
	["sha", "", "SS_szy_sha", 3, Vector2(-499.66, -799.33), Vector2(818.72, 498.11)],
	["sha", "fire", "SS_szy_huosha", 4, Vector2(-1095.73, -980.99), Vector2(1101.29, 971.92)],
	["sha", "thunder", "SS_szy_leisha", 3, Vector2(-542.30, -1162.72), Vector2(1138.15, 517.73)],
	["shan", "", "SS_szy_shan", 2, Vector2(-463.83, -268.51), Vector2(233.58, 209.23)],
]

var _error := false
var _started: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var fx := FX.new()
	root.add_child(fx)
	fx.effect_started.connect(_start_seen)
	fx.layout(Vector2(1334, 750))
	_expect(fx.position == Vector2(667, 375) and fx.scale == Vector2.ONE, "native centre and scale")
	_expect(not fx.play("tao") and not fx.play("unknown"), "non-Wuyi effects do not start")
	_expect(Spine.effect_paths(Spine.WUYI_CARD_FX_ROOT + "head/SS_szy_kuangfangda").is_empty(), "unproven index 9 is not loaded")
	var loader := Loads.live()
	_expect(fx.play("sha") and not loader._pending.is_empty(), "initial effect starts a real deferred page load")
	fx.stop()
	var load_deadline := Time.get_ticks_msec() + 5500
	while not loader._pending.is_empty() and Time.get_ticks_msec() < load_deadline:
		await process_frame
	_expect(loader._pending.is_empty() and _started.is_empty() and fx.get_child_count() == 0, "late shared load cannot revive a stopped event")
	for variant: Array in VARIANTS:
		if not _expect(fx.play(variant[0], variant[1]) and await _await_rigs(fx, 1), "async mount " + variant[2]):
			break
		fx.set_process(false)
		var rig: Spine = fx._running[0]
		_expect(String(rig.name) == variant[2] and rig.z_index == 10 and rig.position == Vector2.ZERO, "native CardFX root")
		_expect(rig._pages.size() == int(variant[3]) and absf(rig.duration - 35.0 / 30.0) < 0.00001, "native atlas and time")
		var report := {"pages": {}, "lo": Vector2(INF, INF), "hi": Vector2(-INF, -INF)}
		rig.pose_sampled.connect(_measure.bind(report))
		for frame: int in range(1, 144):
			fx.advance(1.0 / 120.0)
			if fx._running.is_empty():
				break
			_expect(frame <= 141, "one-shot must finish at native track time")
		_expect(fx._running.is_empty() and fx.get_child_count() == 0 and not fx.is_processing(), "real COMPLETE removes rig inline")
		_expect(report.pages.size() == int(variant[3]), "all authored pages emitted real geometry")
		_expect(report.lo.distance_to(variant[4]) < 0.3 and report.hi.distance_to(variant[5]) < 0.3, "actual full-track pose bounds " + variant[2])
		print("PC_WUYI_080_CENTER_POSE ", variant[2], " pages=", report.pages.keys(), " bounds=", report.lo, "..", report.hi)
	_expect(_started == ["sha:", "sha:fire", "sha:thunder", "shan:"], "four variants individually mount once")
	_expect(fx.play("sha", "stab") and fx.play("shan"), "new confirmed animations can overlap")
	if _expect(await _await_rigs(fx, 2), "no cancellation between two actual clips"):
		fx.set_process(false)
		_expect(String(fx._running[0].name) == "SS_szy_sha", "native Sha subtype other than 6/7 uses default")
		fx.layout(Vector2(1000, 500))
		_expect(fx.position == Vector2(500, 250) and fx.scale == Vector2.ONE * (500.0 / 750.0), "contain scale on independent layout")
	fx.stop()
	_expect(fx._running.is_empty() and fx.get_child_count() == 0, "stop removes all in-flight rigs")
	fx.queue_free()
	await process_frame
	if not _error: print("PC_WUYI_080_CENTER_FX_PASS")
	quit(1 if _error else 0)


func _await_rigs(fx: Node2D, count: int) -> bool:
	var deadline := Time.get_ticks_msec() + 5500
	while fx._running.size() < count and Time.get_ticks_msec() < deadline:
		await process_frame
	return fx._running.size() == count


func _measure(packet: Array, paged: bool, out: Dictionary) -> void:
	if not paged: return
	for run: int in range(int(packet[0])):
		var base := 1 + run * 6
		var vertices: PackedVector2Array = packet[base + 3]
		if not vertices.is_empty():
			out.pages[int(packet[base + 1])] = true
		for at: Vector2 in vertices:
			out.lo = out.lo.min(at)
			out.hi = out.hi.max(at)


func _start_seen(effect: String, nature: String) -> void:
	_started.append(effect + ":" + nature)


func _expect(ok: bool, message: String) -> bool:
	if not ok:
		_error = true
		push_error(message)
	return ok
