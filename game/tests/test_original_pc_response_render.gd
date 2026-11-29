extends SceneTree
## Capture every authored/baked tick in a real Windows framebuffer.

const CHECK := preload("res://presentation/original_pc/response/check.tscn")
const CROSS := preload("res://presentation/original_pc/response/judge_fail.tscn")
const COUNTER := preload("res://presentation/original_pc/response/counter.tscn")
const BASE := Vector2i(1334, 750)
const MATTES := [Color8(24, 22, 19), Color8(186, 159, 113)]
const MARK_BOX := Rect2i(603, 311, 128, 128)
const COUNTER_BOX := Rect2i(387, 217, 560, 316)
const LIGHT := [0, 6, 15, 25, 39, 40]
const CLIPS := [
	["check", &"play", 60, 1, CHECK, MARK_BOX],
	["cross", &"play", 40, 4, CROSS, MARK_BOX],
	["counter-odd", &"play", 84, 16, COUNTER, COUNTER_BOX],
	["counter-even", &"play2", 84, 16, COUNTER, COUNTER_BOX],
]

var _out := ""
var _checks := 0
var _finished := 0
var _reports := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):
			_out = a.trim_prefix("--capture-dir=")
	if not _ok("--isolated-prefs" in OS.get_cmdline_user_args() and DisplayServer.get_name() == "Windows"
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out)
			and DirAccess.get_files_at(_out).is_empty(), "use a fresh receipt directory and Windows renderer"):
		return
	root.unresizable = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = BASE
	var matte := ColorRect.new()
	root.add_child(matte)
	matte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for variant: Array in CLIPS:
		if not await _clip(variant, matte):
			return
	if not _ok(_reports["counter-odd"].frames["19"].render_sha256 != _reports["counter-even"].frames["19"].render_sha256
			and _reports["counter-odd"].frames["28"].render_sha256 != _reports["counter-even"].frames["28"].render_sha256,
			"two original counter timings have independently rendered poses"):
		return
	var f := FileAccess.open(_out.path_join("response-render.json"), FileAccess.WRITE)
	if not _ok(f != null, "save all state and framebuffer digests"):
		return
	f.store_string(JSON.stringify({"status":"PASS","engine":Engine.get_version_info().string,"checks":_checks,
		"window_px":[BASE.x,BASE.y],"frame_rate":60, "clips":_reports}, "  ", true, true)+"\n")
	f.close()
	print("ORIGINAL_PC_RESPONSE_RENDER PASS: 272 ticks + 6 light-background cross frames; %d assertions" % _checks)
	quit()


func _clip(args: Array, matte: ColorRect) -> bool:
	var name_at: String = args[0]
	var key: StringName = args[1]
	var last: int = args[2]
	var layers: int = args[3]
	var scene: PackedScene = args[4]
	var box: Rect2i = args[5]
	var node := scene.instantiate() as Node2D
	matte.add_child(node)
	var clock := node.get_node("AnimationPlayer") as AnimationPlayer
	clock.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	node.clip = key
	_finished = 0
	node.playback_finished.connect(func() -> void: _finished += 1)
	if not _ok(node.place_at(Vector2(BASE) * 0.5, Vector2(BASE))
		and is_equal_approx(clock.get_animation(key).length, last / 60.0), name_at + " source duration/placement"):
		return false
	var frames := {}
	var signatures := {}
	var blank := 0
	var flat := ""
	var checks := [&"", &"", &"check-gou_00000.png", &"check-gou_00001.png", &"check-gou_00002.png", &"check-gou_00003.png"]
	matte.color = MATTES[0]
	for tick in range(last + 1):
		node.show_frame(tick)
		var state := _state(node)
		if not _ok(state.size() == layers and node.visible and _finished == 0, "%s state @%d" % [name_at,tick]):
			return false
		if name_at == "check":
			var at := 2 + clampi((tick-2) / 4, 0, 3) if tick >= 2 else 0
			if not _ok(state[0].texture == checks[at], "green check attachment at tick %d" % tick):
				return false
		await RenderingServer.frame_post_draw
		var whole := root.get_texture().get_image()
		if not _ok(whole.get_size() == BASE and whole.get_pixel(0,0).is_equal_approx(MATTES[0]),
				"%s real Windows framebuffer at tick %d" % [name_at,tick]):
			return false
		var pic := whole.get_region(box)
		var digest := pic.get_data().hex_encode().sha256_text()
		if flat.is_empty():
			var solid := Image.create_empty(box.size.x, box.size.y, false, pic.get_format())
			solid.fill(whole.get_pixel(0,0))
			flat = solid.get_data().hex_encode().sha256_text()
		if digest != flat:
			signatures[digest] = true
		else:
			blank += 1
		frames[str(tick)] = {"layers":state,"render_sha256":digest}
		var keep := name_at == "cross" or tick in [0, 4, 10, 19, 28, 45, last]
		if keep and not _ok(pic.save_png(_out.path_join("%s-%02d.png" % [name_at,tick])) == OK, "save frame"):
			return false
	var min_poses := 4 if name_at == "check" else (10 if name_at == "cross" else 28)
	if not _ok(signatures.size() >= min_poses and blank < last / 2.0, name_at + " truly animates in the framebuffer"):
		return false
	if name_at == "cross":
		matte.color = MATTES[1]
		for f: int in LIGHT:
			node.show_frame(f)
			await RenderingServer.frame_post_draw
			var pic := root.get_texture().get_image().get_region(box)
			if not _ok(pic.save_png(_out.path_join("cross-light-%02d.png" % f)) == OK, "light matte CSB reference"):
				return false

	node.play_once()
	var time := 0.0
	for i in last:
		for frac in [0.1, 0.85]:
			var t: float = (i + frac) / 60.0
			clock.advance(t - time)
			time = t
			if not _ok(node.visible and _state(node) == frames[str(i)].layers, "%s playing tick %d" % [name_at, i]):
				return false
	clock.advance(0.02)
	if not _ok(_finished == 1 and not node.visible and _state(node) == frames[str(last)].layers,
			name_at + " finishes once and never loops"):
		return false
	node.play_once()
	node.stop_and_hide()
	clock.advance(2.0)
	if not _ok(_finished == 1 and not node.visible, name_at + " stopped clip stays hidden without another end signal"):
		return false
	_reports[name_at] = {"duration_ticks":last,"visible_distinct":signatures.size(),"blank_ticks":blank,
		"rect":[box.position.x,box.position.y,box.size.x,box.size.y],"frames":frames}
	matte.remove_child(node)
	node.queue_free()
	return true


func _state(node: Node) -> Array[Dictionary]:
	var states: Array[Dictionary] = []
	for item in node.get_children():
		if not item is Sprite2D:
			continue
		var s := item as Sprite2D
		var t := s.transform
		var c := s.self_modulate
		states.append({"name":String(s.name),"texture":s.texture.resource_path.get_file() if s.texture else "",
			"transform":[t.x.x,t.x.y,t.y.x,t.y.y,t.origin.x,t.origin.y],
			"rgba":[roundi(c.r*255),roundi(c.g*255),roundi(c.b*255),roundi(c.a*255)]})
	return states


func _ok(ok: bool, note: String) -> bool:
	_checks += 1
	if not ok:
		push_error("ORIGINAL_PC_RESPONSE_RENDER FAIL: " + note)
		quit(1)
	return ok
