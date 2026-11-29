extends SceneTree
## Same reference framebuffer/mattes as the pinned native port test.

const Scene := preload("res://presentation/original_pc/hit/strike.tscn")
const BASE := Vector2i(1334, 750)
const MATTES := [Color(24.0 / 255, 22.0 / 255, 19.0 / 255), Color(186.0 / 255, 159.0 / 255, 113.0 / 255)]
const LIGHT := [0, 7, 20, 35]

var _out := ""
var _effect
var _states := {}
var _complete := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _check("--isolated-prefs" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out)
			and DirAccess.get_files_at(_out).is_empty(), "empty evidence directory and real display"):
		return
	root.unresizable = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = BASE
	var matte := ColorRect.new()
	root.add_child(matte)
	matte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_effect = Scene.instantiate()
	matte.add_child(_effect)
	_effect.playback_finished.connect(func() -> void: _complete += 1)
	if not _check(not _effect.visible and _effect.place_at(Vector2(BASE) * 0.5, Vector2(BASE)), "valid hidden source effect"):
		return
	for variant in 2:
		matte.color = MATTES[variant]
		var indices := range(36) if variant == 0 else LIGHT
		for f: int in indices:
			_effect.show_frame(f)
			if variant == 0:
				_states[str(f)] = _state()
			await RenderingServer.frame_post_draw
			var pic := root.get_texture().get_image()
			var file := ("godot-f%02d.png" if variant == 0 else "godot-light-f%02d.png") % f
			if not _check(pic.get_size() == BASE and pic.save_png(_out.path_join(file)) == OK, file):
				return
	for f in [7, 35, 0, 34, 1]:
		_effect.show_frame(f)
		if not _check(_state() == _states[str(f)] and _complete == 0, "seek resets all layers at tick %d" % f):
			return
	var clock := _effect.get_node("AnimationPlayer") as AnimationPlayer
	clock.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_effect.play_once()
	var time := 0.0
	for f in 35:
		for t in [0.1, 0.9]:
			var at: float = (f + t) / 60.0
			clock.advance(at - time)
			time = at
			if not _check(_state() == _states[str(f)] and _effect.visible, "played tick %d" % f):
				return
	clock.advance(0.02)
	if not _check(_complete == 1 and not _effect.visible and _state() == _states["35"], "one natural end"):
		return
	_effect.play_once()
	_effect.stop_and_hide()
	clock.advance(1.0)
	if not _check(not _effect.visible and _complete == 1, "cancel without another finish"):
		return
	var f := FileAccess.open(_out.path_join("godot-states.json"), FileAccess.WRITE)
	if not _check(f != null, "output states"):
		return
	f.store_string(JSON.stringify({"status": "PASS", "engine": Engine.get_version_info().string, "frames": _states}))
	f.close()
	print("ORIGINAL_PC_STRIKE_RENDER PASS 36 ticks, 40 framebuffer captures, one-shot and interrupt")
	quit()


func _state() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in _effect.get_children():
		if not item is Sprite2D:
			continue
		var sprite := item as Sprite2D
		var c := sprite.self_modulate
		out.append({"name": sprite.name, "pos_xy": [sprite.position.x, sprite.position.y],
			"rotation": sprite.rotation_degrees, "scale_xy": [sprite.scale.x, sprite.scale.y], "opacity": roundi(c.a * 255),
			"rgb": [roundi(c.r * 255), roundi(c.g * 255), roundi(c.b * 255)]})
	return out


func _check(ok: bool, note: String) -> bool:
	if not ok:
		push_error("ORIGINAL_PC_STRIKE_RENDER FAIL: " + note)
		quit(1)
	return ok

