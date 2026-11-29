extends SceneTree
## Fixed, validated identity trace on the actual Liuli table. No frame readback while measuring.
## Drive the same live kernel commands in every sample; don't accelerate presentation.

const Main := preload("res://presentation/liuli/main.tscn")
const Combined := preload("res://presentation/original_pc/table/combined_candidate.tscn")
const Prefs := preload("res://application/client_preferences.gd")
const Codec := preload("res://rules/replay_codec.gd")
const Catalog := preload("res://content/identity_catalog.gd")
const HeroSkin := "武动乾坤"
const SIZE := Vector2i(1280, 720)
const CAP := 60
const FRAMES_PER_COMMAND := 4
const TOGGLES := 24

var _app: Control
var _sampling := false
var _last_frame := 0
var _node_phase := "warmup"
var _nodes := {
	"warmup": {"hand": 0, "hp": 0, "played": 0},
	"selection": {"hand": 0, "hp": 0, "played": 0},
	"match": {"hand": 0, "hp": 0, "played": 0},
}
var _frame_ms := PackedFloat64Array()
var _render_cpu := PackedFloat64Array()
var _render_gpu := PackedFloat64Array()
var _apply_view_ms := PackedFloat64Array()
var _cues_ms := PackedFloat64Array()
var _source_sha := 0
var _source_shan := 0
var _source_hit := 0
var _source_heal := 0
var _fx_events := ""
var _event_trace := ""
var _peaks := {"tracked_cpu_bytes": 0, "texture_bytes": 0, "nodes": 0, "draw_calls": 0}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := _arg(args, "--mode=")
	var board_style := _arg(args, "--board=")
	var prefs_path := _arg(args, "--bench-prefs=")
	if board_style.is_empty():
		board_style = "liuli"
	var fixture := _arg(args, "--fixture=")
	var path := _arg(args, "--report=")
	if not _ok("--isolated-prefs" in args and mode in ["static", "dynamic"] and board_style in ["liuli", "original-pc"]
		and path.is_absolute_path() and not FileAccess.file_exists(path)
		and fixture.is_absolute_path() and FileAccess.file_exists(fixture)
		and (prefs_path.is_empty() or (prefs_path.is_absolute_path() and prefs_path != path
			and prefs_path.get_base_dir() == path.get_base_dir() and not FileAccess.file_exists(prefs_path)))
		and DisplayServer.get_name().to_lower() != "headless", "real window, mode, report and isolated preferences are required"):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(fixture))
	if not _ok(data is Dictionary and Codec.mode_id(data) == "identity" and data.hero == "guanyu" and data.setup.is_empty(), "expected an ordinary completed Guan Yu identity trace"):
		return
	var verdict := Codec.validate_replay(data, false)
	if not _ok(verdict.ok and verdict.winner not in ["", "draw"], "record must fully verify before measurement"):
		return

	Engine.max_fps = CAP
	root.unresizable = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	RenderingServer.frame_post_draw.connect(_on_render)
	await _frames(5)
	root.size = SIZE
	await _frames(5)
	var prefs := Prefs.live()
	# PID-based isolated prefs can be reused by a later process. A benchmark
	# must start from the same appearance, audio, resolution and motion even
	# if Windows recycled its PID.
	if not prefs_path.is_empty():
		prefs.path = prefs_path
		prefs.choose_display_mode("windowed")
		prefs.choose_resolution("window", "auto")
		prefs.choose_resolution("render", "auto")
		prefs.choose_aspect("auto")
		prefs.choose_motion("full")
		prefs.choose_theme("liuli")
		prefs.link_skin_voices(true)
		for channel: String in Prefs.AUDIO_CHANNELS:
			prefs.choose_audio_level(channel, 100)
		for hero_id: String in Catalog.HERO_ORDER:
			prefs.choose_skin(hero_id, "")
			prefs.choose_dynamic_skin(hero_id, "")
	_app = (Combined if board_style == "original-pc" else Main).instantiate()
	root.add_child(_app)
	await _frames(25)
	print("PERF_ENV window=%s embedded=%s motion=%s skin=%s prefs=%s" % [root.size, Engine.is_embedded_in_editor(), prefs.motion, prefs.dynamic_skin_for("guanyu"), prefs.path])
	if not _ok(root.size == SIZE and not Engine.is_embedded_in_editor()
		and prefs.motion == "full" and prefs.dynamic_skin_for("guanyu").is_empty()
		and Prefs.AUDIO_CHANNELS.all(func(id: String) -> bool: return prefs.audio_level(id) == 100),
		"fresh independent 1280x720 window and clean presentation preferences"):
		return

	var session := _app.get_node("MatchSession")
	session.changed.disconnect(Callable(_app, "_session_changed"))
	session.changed.connect(_measure_view)
	session.presentation_events.disconnect(Callable(_app, "_present_events"))
	session.presentation_events.connect(_measure_cues)
	session.replay_path = "user://qa-perf-%s-%d.json" % [mode, OS.get_process_id()]
	var open_start := Time.get_ticks_usec()
	var entry: Dictionary = {}
	if "--picker-entry" in args:
		entry = await _enter_picker(int(data.seed), data.hero)
		if entry.is_empty():
			return
		open_start = entry["click_usec"]
	else:
		_app._start_match(int(data.seed), data.hero)
	var timer := session.get("_timer") as Timer
	timer.stop()
	var open_sync := (Time.get_ticks_usec() - open_start) / 1000.0
	await RenderingServer.frame_post_draw
	var open_render := (Time.get_ticks_usec() - open_start) / 1000.0
	var arena: Control = _app.get("_table")
	var kernel: RefCounted = session.get("_kernel")
	if not _ok(arena != null and kernel != null and session.current_view().players.size() == 4, "same real four-seat table"):
		return

	var is_source := board_style == "original-pc"
	if not _ok(not is_source or arena.get_script().resource_path.ends_with("original_pc/table/table.gd"), "real composite candidate, not a fallback"):
		return
	arena._hand_tiles().child_entered_tree.connect(_child_added.bind("hand"))
	arena.get_node("PlayedCards").child_entered_tree.connect(_child_added.bind("played"))
	var portrait: Control = arena.get_node("Seat_0").get("_portrait")
	for i in range(4):
		var hp_path := "Seat_%d/PanelArt/FrameOrigin/Health" if is_source else "Seat_%d/Health"
		arena.get_node(hp_path % i).child_entered_tree.connect(_child_added.bind("hp"))
	if is_source:
		arena.source_sha_played.connect(func(_seq: int, _actor: int) -> void: _source_sha += 1)
		if arena.has_signal("source_shan_played"):
			arena.source_shan_played.connect(func(_seq: int, _actor: int) -> void: _source_shan += 1)
		if arena.has_signal("source_hit_played"):
			arena.source_hit_played.connect(func(_seq: int, _victim: int, _pip: int) -> void: _source_hit += 1)
		if arena.has_signal("source_heal_played"):
			arena.source_heal_played.connect(func(_seq: int, _recipient: int, _pip: int) -> void: _source_heal += 1)
	arena._battle_fx.effect_spawned.connect(func(kind: String, sequence: int) -> void:
		_fx_events += "%s:%d;" % [kind, sequence])
	# Let initial dealing cues expire before measuring selection and the fixed trace.
	await _frames(30)
	var before_switch := _memory()
	var switch_sync: Variant = null
	var switch_render: Variant = null
	var switch_live: Variant = null
	var settled_switch: Dictionary = {}
	if mode == "dynamic":
		var switch_start := Time.get_ticks_usec()
		prefs.choose_dynamic_skin("guanyu", HeroSkin)
		switch_sync = (Time.get_ticks_usec() - switch_start) / 1000.0
		await RenderingServer.frame_post_draw
		switch_render = (Time.get_ticks_usec() - switch_start) / 1000.0
		while not portrait.has_node("DynamicPortrait") and Time.get_ticks_usec() - switch_start < 2500000:
			await RenderingServer.frame_post_draw
		var live := portrait.get_node_or_null("DynamicPortrait") as Control
		if not _ok(live != null and live.is_processing(), "Guan Yu motion must actually be active"):
			return
		switch_live = (Time.get_ticks_usec() - switch_start) / 1000.0
		await _frames(6)
		settled_switch = _memory()

	var view: Dictionary = session.current_view()
	var option: Dictionary = {}
	for op: Dictionary in view.decision.options:
		if op.id == data.commands[0].option:
			option = op
			break
	if not _ok(not option.is_empty() and option.card >= 0, "first command provides the selection test card"):
		return
	for i in range(6):
		arena._pick_card(int(option.card))
		await _frames(1)
	var pick := PackedFloat64Array()
	_node_phase = "selection"
	for i in range(TOGGLES):
		var t := Time.get_ticks_usec()
		arena._pick_card(int(option.card))
		pick.append((Time.get_ticks_usec() - t) / 1000.0)
		await _frames(1)
	if not _ok(arena.get("_selected_id") == -1 and int(session.current_view().revision) == int(view.revision), "selection must not change the rules"):
		return

	_node_phase = "match"
	var rule := PackedFloat64Array()
	var publish := PackedFloat64Array()
	var to_render := PackedFloat64Array()
	var active_motion_commands := 0
	_last_frame = 0
	_sampling = true
	for cmd: Dictionary in data.commands:
		var t := Time.get_ticks_usec()
		var result: Dictionary = kernel.submit(int(cmd.actor), int(cmd.request_id), int(cmd.revision), cmd.option)
		if not _ok(result.ok, "recorded command rejected: %s" % cmd):
			return
		var t_rules := Time.get_ticks_usec()
		session._publish()
		timer.stop()
		var t_publish := Time.get_ticks_usec()
		rule.append((t_rules - t) / 1000.0)
		publish.append((t_publish - t_rules) / 1000.0)
		var live := portrait.get_node_or_null("DynamicPortrait") as Control
		if live != null and live.is_processing():
			active_motion_commands += 1
		await RenderingServer.frame_post_draw
		to_render.append((Time.get_ticks_usec() - t) / 1000.0)
		await _frames(FRAMES_PER_COMMAND - 1)
	_sampling = false
	if not _ok(kernel.fingerprint() == data.hash and session.current_view().winner == verdict.winner
		and FileAccess.get_sha256(session.replay_path) == FileAccess.get_sha256(fixture),
		"rules, winner and live replay must match the fixed trace byte-for-byte"):
		return
	if not _ok((active_motion_commands > 0) == (mode == "dynamic"), "profiled the requested visual mode"):
		return

	var summary := {
		"engine": Engine.get_version_info().string,
		"device": RenderingServer.get_video_adapter_name(),
		"display": DisplayServer.get_name(),
		"board": board_style,
		"mode": mode,
		"pixels": [root.size.x, root.size.y],
		"fps_cap": CAP,
		"vsync": DisplayServer.window_get_vsync_mode(),
		"frames_per_command": FRAMES_PER_COMMAND,
		"motion_quality": prefs.motion,
		"fx_volume": prefs.audio_level("effects"),
		"voice_volume": prefs.audio_level("voice"),
		"music_volume": prefs.audio_level("music"),
		"commands": data.commands.size(),
		"motion_commands": active_motion_commands,
		"winner": verdict.winner,
		"trace_sha256": FileAccess.get_sha256(fixture),
		"final_fingerprint": data.hash,
		"generic_fx_trace_sha256": _fx_events.sha256_text(),
		"published_events_sha256": _event_trace.sha256_text(),
		"source_sha_events": _source_sha,
		"source_shan_events": _source_shan,
		"source_hit_events": _source_hit,
		"source_heal_events": _source_heal,
		"entry": entry,
		"open_sync_ms": open_sync,
		"open_to_frame_ms": open_render,
		"first_enable_sync_ms": switch_sync,
		"first_enable_to_frame_ms": switch_render,
		"first_enable_to_live_frame_ms": switch_live,
		"memory_before_enable": before_switch,
		"memory_enabled": settled_switch,
		"match_sampled_peaks": _peaks,
		"child_creates": _nodes,
		"toggle_ms": _summary(pick),
		"kernel_ms": _summary(rule),
		"publish_ms": _summary(publish),
		"apply_view_ms": _summary(_apply_view_ms),
		"cues_ms": _summary(_cues_ms),
		"command_to_frame_ms": _summary(to_render),
		"frame_interval_ms": _summary(_frame_ms),
		"viewport_cpu_ms": _summary(_render_cpu),
		"viewport_gpu_ms": _summary(_render_gpu),
	}
	var target := FileAccess.open(path, FileAccess.WRITE)
	if not _ok(target != null, "report path is writable"):
		return
	target.store_string(JSON.stringify(summary, "\t") + "\n")
	target.close()
	print("LIULI_PERF_RESULT board=%s mode=%s trace=%s commands=%d live_motion=%d publish_p95=%.3f pick_p95=%.3f frame_p95=%.3f" %
		[board_style, mode, String(data.hash).left(12), data.commands.size(), active_motion_commands,
		summary.publish_ms.p95, summary.toggle_ms.p95, summary.frame_interval_ms.p95])
	_app._toggle_audio()
	await create_timer(0.14).timeout
	_app.queue_free()
	await _frames(4)
	quit(0)


func _measure_view(view: Dictionary) -> void:
	var t := Time.get_ticks_usec()
	_app._session_changed(view)
	if _sampling:
		_apply_view_ms.append((Time.get_ticks_usec() - t) / 1000.0)


func _measure_cues(events: Array[Dictionary], view: Dictionary) -> void:
	var t := Time.get_ticks_usec()
	_app._present_events(events, view)
	if _sampling:
		_cues_ms.append((Time.get_ticks_usec() - t) / 1000.0)
		_event_trace += JSON.stringify(events, "", true, true) + "\n"


func _on_render() -> void:
	if not _sampling:
		return
	var t := Time.get_ticks_usec()
	if _last_frame != 0:
		_frame_ms.append((t - _last_frame) / 1000.0)
	_last_frame = t
	var id := root.get_viewport_rid()
	var cpu := RenderingServer.viewport_get_measured_render_time_cpu(id)
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(id)
	if cpu > 0.0:
		_render_cpu.append(cpu)
	if gpu > 0.0:
		_render_gpu.append(gpu)
	var counters := _memory()
	for key in counters:
		_peaks[key] = maxi(int(_peaks[key]), int(counters[key]))


func _child_added(_node: Node, key: String) -> void:
	_nodes[_node_phase][key] += 1


func _memory() -> Dictionary:
	return {
		"tracked_cpu_bytes": int(Performance.get_monitor(Performance.MEMORY_STATIC)),
		"texture_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"draw_calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
	}


func _summary(samples: PackedFloat64Array) -> Dictionary:
	var n := samples.size()
	if n == 0:
		return {"n": 0}
	var sorted := samples.duplicate()
	sorted.sort()
	var slow := 0
	for ms in sorted:
		if ms > 50.0:
			slow += 1
	return {"n": n, "p50": sorted[ceili(n * 0.50) - 1], "p95": sorted[ceili(n * 0.95) - 1],
		"p99": sorted[ceili(n * 0.99) - 1], "max": sorted[-1], "over_50_ms": slow}


func _arg(args: PackedStringArray, key: String) -> String:
	for arg in args:
		if arg.begins_with(key):
			return arg.trim_prefix(key)
	return ""


func _frames(count: int) -> void:
	for i in range(count):
		await RenderingServer.frame_post_draw


func _enter_picker(seed_value: int, hero: String) -> Dictionary:
	# Same actual picker assembly and promotion as the shipping shell, with
	# no readback in the measuring region and no human reaction time.
	_app.set("_reference_seed", seed_value)
	Prefs.live().choose_identity_opening_redraw("disabled")
	_app._show_modes()
	await _frames(3)
	var start := Time.get_ticks_usec()
	var previous := start
	var largest := 0
	_app._settings_page.get_node("ModeStart").pressed.emit()
	var until := start + 3000000
	while _app.get("_page") != "picker" and Time.get_ticks_usec() < until:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		largest = maxi(largest, now - previous)
		previous = now
	var preview := _app.find_child("PickerBackdrop", true, false)
	if not _ok(preview != null and _app.get("_page") == "picker", "normal picker completes staged entry"):
		return {}
	var ready_ms := (previous - start) / 1000.0
	var choice := _app.find_child("Hero_" + hero, true, false) as Button
	if not _ok(choice != null and not choice.disabled, "pinned hero selectable"):
		return {}
	var confirmed := Time.get_ticks_usec()
	choice.pressed.emit()
	if not _ok(_app.get("_table") == preview, "promote prepared table rather than constructing at confirm"):
		return {}
	return {"start_to_picker_frame_ms": ready_ms, "picker_peak_frame_gap_ms": largest / 1000.0,
		"click_usec": confirmed}


func _ok(ok: bool, reason: String) -> bool:
	if not ok:
		push_error("LIULI_PERF " + reason)
		quit(1)
	return ok
