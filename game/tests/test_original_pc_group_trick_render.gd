extends SceneTree
## Actual Windows draw, against the same matte as the independent GL fixture.

const Fx := preload("res://presentation/original_pc/tricks/group_trick_effect.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const SIZE := Vector2i(1334, 750)
const MATTE := Color8(32, 32, 32)
var _out := ""
var _checks := 0
var _started := 0
var _frames := 0
var _working_delta_ms: Array[float] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _need(DisplayServer.get_name() == "Windows" and _out.is_absolute_path()
			and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(), "native display and fresh destination"):
		return
	var guard := Fx.Clip.new()
	guard.cooked = PackedByteArray([80,67,70,88])
	if not _need(not guard.prepare(81) and guard.ticks() == 0, "short geometry resource is unloaded safely"):
		return
	root.size = SIZE
	await process_frame
	root.content_scale_size = SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var backdrop := ColorRect.new()
	backdrop.color = MATTE
	backdrop.size = SIZE
	root.add_child(backdrop)
	var fx := Fx.new()
	fx.size = SIZE
	root.add_child(fx)
	fx.started.connect(func(_seq: int, _card: StringName, _seconds: float) -> void: _started += 1)
	fx.prepare()
	var limit := Time.get_ticks_msec() + 7000
	while Loads.live().is_processing() and Time.get_ticks_msec() < limit:
		await process_frame
	if not _need(not Loads.live().is_processing(), "both clips delivered from the normal loader without blocking title"):
		return
	print("AOE_MATTE root=%s visible=%s stretch=%s fx=%s" % [root.size,root.get_visible_rect(),root.get_stretch_transform(),fx.get_global_rect()])
	var seq := 1
	for card: StringName in Fx.EXPECTED_TICKS:
		if seq == 1:
			var late := {"kind":"use", "card":card, "seq":seq, "shown":{"type":card}}
			fx.observe(1)
			fx._tail = seq
			fx._pending = card
			fx._requested_revision = 1
			var requested := fx._generation
			fx.observe(2)
			fx._deliver(fx._assets.duplicate(), requested)
			if not _need(_started == 0 and not fx.is_processing(), "late loader cannot start a previous choice"):
				return
			fx.offer(late)
			if not _need(_started == 0, "same public sequence is not replayed"):
				return
			seq += 1
		var t0 := Time.get_ticks_usec()
		fx.offer({"kind":"use", "card":card, "seq":seq, "shown":{"type":card}})
		var startup_ms := (Time.get_ticks_usec() - t0) / 1000.0
		seq += 1
		if not _need(fx._card == card and fx._clip.ticks() == Fx.EXPECTED_TICKS[card]
				and fx._slots.size() == 4 and fx._pivot.position == Vector2(SIZE)*0.5,
				"native clip, center and bounded reusable slots: " + card):
			return
		fx.set_process(false)
		for tick in fx._clip.ticks():
			# Pose and draw are independent from the fixture that produced the bytes.
			var begin := Time.get_ticks_usec()
			fx._seek(tick)
			_working_delta_ms.append((Time.get_ticks_usec() - begin) / 1000.0)
			var active := fx._slots.filter(func(slot: Node2D) -> bool: return slot.visible)
			if not _need(active.size() == fx._clip._poses[tick].size(), "authored slot count at %s:%d" % [card,tick]):
				return
			var title := "%s-%d.png" % [card,tick]
			if tick in [0, 9, 18, 30, 50, 71, fx._clip.ticks()-1]:
				await RenderingServer.frame_post_draw
				var pic := root.get_texture().get_image()
				if not _need(pic.get_size() == SIZE and pic.save_png(_out.path_join(title)) == OK, title):
					return
				_frames += 1
		print("AOE_DRAW %s first_pose_ms=%.3f duration=%.6f" % [card,startup_ms,fx._clip.duration()])
		fx.stop()
	if not _need(_started == 2 and not fx._pivot.visible and not fx.is_processing(), "end recycles both effects"):
		return
	_working_delta_ms.sort()
	var summary := {"status":"PASS","frames":_frames,"ticks":_working_delta_ms.size(),
		"assertions":_checks, "submission_p95_ms":_working_delta_ms[floori((_working_delta_ms.size()-1)*0.95)],
		"engine":Engine.get_version_info().string,"display":DisplayServer.get_name()}
	var receipt := FileAccess.open(_out.path_join("group-trick-render.json"),FileAccess.WRITE)
	receipt.store_string(JSON.stringify(summary,"  ",true,true)+"\n")
	receipt.close()
	print("ORIGINAL_PC_GROUP_TRICK_RENDER PASS: ",summary)
	quit()


func _need(ok: bool, reason: String) -> bool:
	_checks += 1
	if not ok:
		push_error("ORIGINAL_PC_GROUP_TRICK_RENDER FAIL %d: %s" % [_checks,reason])
		quit(1)
	return ok
