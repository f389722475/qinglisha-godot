extends SceneTree
## Run with the local 3.6 extension and pinned 85102 skeletons. This checks the real
## PCSpine36 ABI and authored timeline, not rendered animation or the audio bus.

const DIR = "res://assets/local/original_pc/ze_rong/85102_2/"
var failed := false

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, reason: String) -> void:
	if not condition:
		failed = true
		push_error(reason)

func load_rig(stem: String) -> Object:
	var sizes := PackedInt32Array()
	var rx := RegEx.new()
	rx.compile("(?m)^[^\\r\\n]+\\.png\\r?\\nsize:\\s*(\\d+),\\s*(\\d+)")
	var atlas := FileAccess.get_file_as_bytes(DIR + stem + ".atlas")
	for row in rx.search_all(atlas.get_string_from_utf8()):
		sizes.append(int(row.get_string(1)))
		sizes.append(int(row.get_string(2)))
	var rig: Object = ClassDB.instantiate(&"PCSpine36")
	var cfg: bool = rig.configure_pages(FileAccess.get_file_as_bytes(DIR + stem + ".skel"), atlas, sizes)
	check(cfg, stem + " configure")
	return rig

func pose(rig: Object, dt: float) -> Array:
	var pose_result: Array = rig.advance_pose_pages(dt)
	check(not pose_result.is_empty(), "valid flattened pose at " + str(dt))
	return rig.take_track_events()

func single_event(rig: Object, dt: float, expected: String, time: float) -> Array:
	var rows := pose(rig, dt)
	print("frame_delta=", dt, " rows=", rows)
	check(rows.size() == 1, "expected single " + expected)
	if rows.size() != 1:
		return []
	var row: Array = rows[0]
	check(row.size() == 6 and row[0] == "event" and row[1] == expected and is_equal_approx(row[2], time), "bad event " + str(row))
	return row

func _run() -> void:
	if not ClassDB.class_exists(&"PCSpine36") or not ClassDB.class_has_method(&"PCSpine36", &"take_track_events"):
		push_error("native ABI not loaded")
		quit(1)
		return
	var shape := load_rig("XingXiang")
	var bg := load_rig("BeiJing")
	check(shape.set_skin("skin_0"), "set skin")
	check(is_equal_approx(shape.play_track("GongJi", false), 50.0 / 30.0), "GongJi duration")
	check(is_equal_approx(bg.play_track("BeiJing", true), 160.0 / 30.0), "BeiJing duration")
	# Advance the second instance before draining the first; events must belong to the issuing rig.
	check(not shape.advance_pose_pages(0.0).is_empty(), "pose at t=0")
	check(pose(bg, 0.0).is_empty(), "background must not see figure events")
	var rows: Array = shape.take_track_events()
	print("time_zero=", rows)
	check(rows.size() == 1 and rows[0] == ["event", "PlayAudio", 0.0, 0, 0.0, "effect_dynamicSkin_85102"], "PlayAudio dispatch at t=0")
	check(shape.take_track_events().is_empty() and pose(shape, 0.0).is_empty(), "time-zero event consumed and not repeated on same timestamp")
	check(pose(shape, 0.69).is_empty(), "no premature event")
	single_event(shape, 0.02, "ShakeScree", 0.7)
	check(pose(shape, 0.78).is_empty(), "no premature GuiWei")
	single_event(shape, 0.02, "GuiWei", 1.5)
	single_event(shape, 0.13, "ZheZhao", 49.0 / 30.0)
	rows = pose(shape, 0.04)
	print("complete=", rows)
	check(rows.size() == 1 and rows[0][0] == "complete" and is_equal_approx(rows[0][2], 50.0 / 30.0), "notified when single attack completes")
	check(pose(shape, 0.1).is_empty(), "complete once")
	shape.play_track("GongJi", false)
	shape.advance_pose_pages(0.0)
	check(shape.play_track("missing_track", false) == 0.0 and shape.take_track_events().is_empty(), "failed replacement wipes stale cues")
	check(pose(shape, 1.68).is_empty(), "failed replacement suppresses previous track's event stream")
	shape.play_track("GongJi", false)
	shape.advance_pose_pages(0.0)
	shape.play_track("DaiJi", true)
	check(shape.take_track_events().is_empty() and pose(shape, 0.76).is_empty(),
			"successful replacement cannot leak the prior cue or old-time events")
	shape.play_track("GongJi", false)
	shape.advance_pose_pages(0.0)
	check(shape.advance_pose_pages(-1.0).is_empty() and shape.take_track_events().is_empty(), "invalid advance wipes stale cues")
	check(is_equal_approx(shape.play_track("ChuChang", false), 170.0 / 30.0), "ChuChang duration")
	check(pose(shape, 170.0 / 30.0 - 0.01).is_empty(), "no premature entry completion")
	rows = pose(shape, 0.02)
	check(rows.size() == 1 and rows[0][0] == "complete", "entry completion at source duration")
	check(pose(shape, 0.1).is_empty(), "entry complete only once")
	shape.play_track("GongJi", false)
	shape.advance_pose_pages(0.0)
	check(pose(shape, 0.02).is_empty(), "new pose replaces undrained events rather than replaying them")
	print("PC_SPINE36_AUTHORED_EVENTS_", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
