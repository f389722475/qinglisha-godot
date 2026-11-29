extends "res://tests/test_native_pc_committed_attack_rays.gd"
## Real local Army8 clicks publish the one ordinary use that owns every ray.

const NATIVE_TARGETS := [1, 2, 3, 4, 5, 6, 7]
var _observed: Array[Dictionary] = []


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	var baseline := "--baseline" in args
	if not _check(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out)
			and DirAccess.get_files_at(_out).is_empty(), "isolated real Windows viewport"):
		quit(2)
		return
	create_timer(44.0).timeout.connect(func() -> void: printerr("PC_EIGHT_FAN_RAYS TIMEOUT"); quit(1))
	root.size = Vector2i(1334, 750)
	root.content_scale_size = root.size
	AudioServer.set_bus_mute(0, true)
	var prefs := Prefs.live()
	prefs.choose_motion("full")
	prefs.choose_audio_level("music", 0)
	prefs.choose_audio_level("voice", 0)
	prefs.choose_audio_level("effects", 0)
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_view: Dictionary) -> void: _session._timer.stop.call_deferred())
	await _fan("seats", baseline, false)
	if not baseline:
		await _fan("resize", false, true)
	_session.stop()
	_app.queue_free()
	var loads := root.get_node("VisualLoads")
	var deadline := Time.get_ticks_msec() + 3800
	while loads.is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _frames()
	var out := FileAccess.open(_out.path_join("receipt.json"), FileAccess.WRITE)
	if out == null:
		quit(2)
		return
	out.store_string(JSON.stringify({"ok":_bad == 0,"baseline":baseline,"checks":_checks,
		"observed":_observed,"renderer":RenderingServer.get_current_rendering_driver_name()}, "  "))
	out.close()
	print("PC_EIGHT_FAN_RAYS baseline=", baseline, " checks=", _checks.size(), " failed=", _bad)
	quit(int(_bad != 0))


func _fan(label: String, baseline: bool, resize: bool) -> void:
	var state := _fixture(["heart", 1, "taoyuan", ""])
	if not _check(state != null, label + " normal Army8 with a scripted private deck order"):
		return
	_session.stop()
	_app._rule_mode = Army.EIGHT
	_app._new_table()
	_session._begin_live(state, Army.EIGHT)
	await _frames()
	var table = _app._table
	var deadline := Time.get_ticks_msec() + 4000
	while is_instance_valid(table._opening) and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _check(not is_instance_valid(table._opening), label + " opening completes"):
		return
	if not await _tap("Hand_0"):
		return
	if not _check(_use_for(0).is_empty() and table._target_rays == null,
			label + " selecting the card does not start any public trace"):
		return
	if not await _tap("ConfirmAction"):
		return
	var use := _use_for(0)
	if not _check(use.get("card") == "taoyuan" and not use.get("virtual", true)
			and use.get("targets") == [0, 1, 2, 3, 4, 5, 6, 7]
			and int(use.get("actor", -1)) == 0,
			label + " the accepted physical Peach Garden names all eight living seats"):
		return
	var cue := table._target_rays as Rays
	if not _check(cue != null and cue.visible and cue._timeline != null,
			label + " production table mounts the actual target-ray timeline"):
		return
	var expected: Array = NATIVE_TARGETS.slice(0, 3) if baseline else NATIVE_TARGETS
	_check(cue._targets == expected,
		label + (" baseline demonstrably truncates four remote seats" if baseline else " includes every other living target but not the source"))
	var origins: Dictionary = table._seat_origins()
	var centers: Array[Dictionary] = []
	deadline = Time.get_ticks_msec() + 2000
	while cue.visible and cue._timeline.get_total_elapsed_time() < 0.42 and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _check(cue.visible and cue._timeline.get_total_elapsed_time() < 0.59,
			label + " captured during the native 0.4–0.6 sec fully extended interval"):
		return
	for i in mini(expected.size(), cue._rays.size()):
		var target: int = expected[i]
		var ray := cue._rays[i]
		var end: Vector2 = ray.position + ray.transform.x.normalized() * ray.texture.get_width() * ray.scale.x
		var matched: bool = ray.visible and ray.position.is_equal_approx(origins[0]) 			and end.distance_to(origins[target]) < 1.0 and ray.texture == Rays.ART
		_check(matched, "%s same real artwork ends at seat %d" % [label, target])
		centers.append({"target":target,"origin":str(ray.position),"end":str(end),"matched":matched})
	await RenderingServer.frame_post_draw
	var screen := root.get_texture().get_image()
	_check(screen.get_size().x == 1334 and screen.save_png(_out.path_join(label + ".png")) == OK,
		label + " captured actual Windows draw frame")
	_observed.append({"case":label,"published_targets":use.targets,"cue_targets":cue._targets.duplicate(),"centers":centers})
	if resize:
		root.size = Vector2i(1024, 768)
		for i in 8:
			await process_frame
		_check(root.size == Vector2i(1024, 768) and not cue.visible, label + " resize invalidates obsolete endpoints")
	else:
		deadline = Time.get_ticks_msec() + 1900
		while cue.visible and Time.get_ticks_msec() < deadline:
			await process_frame
	_check(not cue.visible and cue._rays.all(func(ray: Sprite2D) -> bool: return not ray.visible),
		label + " cleanup hides every lazily created sprite")
	_check(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok,
		label + " visual fan-out did not mutate play, zones, or replay")
