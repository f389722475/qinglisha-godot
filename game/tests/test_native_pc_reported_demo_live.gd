extends SceneTree
## Replays the exact reported commands through the live DemoMatch publication
## path, not through a synthetic terminal view or a stepped replay overlay.
const DemoScene := preload("res://presentation/original_pc/front/demo_match.tscn")
const Demo := preload("res://presentation/original_pc/front/demo_match.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Army := preload("res://content/pc_military_identity.gd")
var out := ""
var source := ""
var screen := Vector2i(1920, 1010)
var checks: Array[Dictionary] = []
var app: Demo


func _initialize() -> void:
	_run.call_deferred()


func _check(value: bool, label: String, data := {}) -> bool:
	checks.append({"ok": value, "check": label, "data": data})
	if not value:
		push_error(label + ": " + str(data))
	return value


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			out = arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--evidence-replay="):
			source = arg.trim_prefix("--evidence-replay=")
		elif arg.begins_with("--viewport="):
			var dimensions := arg.trim_prefix("--viewport=").split("x")
			if dimensions.size() == 2:
				screen = Vector2i(int(dimensions[0]), int(dimensions[1]))
	if not _check(DisplayServer.get_name() == "Windows" and DirAccess.dir_exists_absolute(out)
			and FileAccess.file_exists(source) and "--isolated-prefs" in OS.get_cmdline_user_args(), "real window and isolated reported replay"):
		quit(2)
		return
	var f := FileAccess.open(source, FileAccess.READ)
	var header: Variant = JSON.parse_string(f.get_line())
	var record: Variant = JSON.parse_string(f.get_line())
	f.close()
	if not _check(header is Dictionary and record is Dictionary, "archive and canonical replay parse"):
		_finish()
		return
	var validated := Replay.validate_replay(record, false)
	var sim := Replay.start_record(record, false)
	if not _check(validated.get("ok", false) and sim != null, "production replay policy and terminal hash", validated):
		_finish()
		return
	root.size = screen
	Prefs.live().choose_motion("full")
	app = DemoScene.instantiate() as Demo
	root.add_child(app)
	app._rule_mode = Army.EIGHT
	app._session.changed.connect(func(_view: Dictionary) -> void: app._session._timer.stop.call_deferred())
	app._new_table()
	var table: Control = app._table
	var impact_times: Dictionary = {}
	table.source_hit_played.connect(func(seq: int, _seat: int, _pip: int) -> void: impact_times[seq] = Time.get_ticks_msec())
	app._session._begin_live(sim, Army.EIGHT)
	_check(root.size == screen, "physical client area matches the requested test resolution",
		{"expected": str(screen), "actual": str(root.size)})
	var last_started := -1
	var last_public: Dictionary = {}
	var late_flight := false
	var terminal_pips: Array[int] = []
	var sounded_as_ordered: Array[int] = []
	table.ordered_card_damage.connect(func(event: Dictionary) -> void:
		sounded_as_ordered.append(int(event.seq)))
	var counter_checked := false
	for index in record.commands.size():
		var command: Dictionary = record.commands[index]
		var prior: Dictionary = app._session.current_view()
		if not counter_checked and prior.decision.get("kind") == "counter":
			for option: Dictionary in prior.decision.get("options", []):
				if option.action == "respond" and option.effective == "wuxie" and option.skill.is_empty():
					var tile: Control = table.find_child("Hand_%d" % int(option.card), true, false)
					if tile != null:
						table._pick_card(int(option.card))
						await process_frame
						var confirm: Control = table.find_child("Confirm", true, false)
						var popup: Control = tile._make_custom_tooltip(tile.tooltip_text)
						_check(table._selected_id == int(option.card) and not table._shows_inline_card_rules(prior.decision)
							and table.find_child("ClearSelection", true, false) == null
							and popup.name == "CardRulesTooltip", "plain counter has one cancel path and readable card rules")
						popup.free()
						await _save("counter.png")
						counter_checked = true
						break
		var from_seq := int(prior.events.back().seq) if not prior.events.is_empty() else -1
		var accepted := sim.submit(int(command.actor), int(command.request_id), int(command.revision), command.option)
		if not accepted.ok:
			_check(false, "same replay command commits", {"index": index, "option": command.option})
			_finish()
			return
		if index == record.commands.size() - 1:
			last_started = Time.get_ticks_msec()
		app._session._publish()
		var changed: Dictionary = app._session.current_view()
		for event: Dictionary in changed.events:
			if int(event.seq) <= from_seq:
				continue
			if event.kind in ["use", "respond"] and event.has("shown"):
				last_public = {"index": index, "seq": event.seq, "card": event.card, "actor": event.actor}
			if index >= record.commands.size() - 3 and event.kind == "damage":
				terminal_pips.append(int(event.seq))
		if index >= record.commands.size() - 8 and table.public_arrival_pending() and not table._result.visible:
			late_flight = true
			await _save("late-card-%d.png" % index)
		if index == record.commands.size() - 1:
			_check(not table._result.visible, "terminal publication does not cover the last action synchronously", last_public)
		await process_frame
	_check(late_flight and not last_public.is_empty(), "real late-game card visible in transit", last_public)
	_check(sim.fingerprint() == record.hash and sim.view_for(0).winner == validated.winner, "live publications end in the exact recorded state")
	var deadline := Time.get_ticks_msec() + 5000
	while table._result._animation == null and Time.get_ticks_msec() < deadline:
		await process_frame
	var result: Control = table._result
	if not _check(result._animation != null and result._outcome == "victory", "actual victory art loaded"):
		_finish()
		return
	var display_delay := Time.get_ticks_msec() - last_started
	var impact_precedes_result := false
	for seq: int in terminal_pips:
		if impact_times.has(seq) and impact_times[seq] <= last_started + display_delay:
			impact_precedes_result = true
	_check(display_delay >= 160 and impact_precedes_result, "final card impact feedback precedes visible result",
		{"ms": display_delay, "damage": terminal_pips, "observed": impact_times})
	_check(terminal_pips.any(func(seq: int) -> bool: return seq in sounded_as_ordered),
		"terminal damage sound is routed at the same ordered release as impact", {"ordered": sounded_as_ordered})
	await create_timer(1.85).timeout
	var first := await _late_frame("result-1850.png", result)
	await create_timer(0.42).timeout
	var second := await _late_frame("result-2270.png", result)
	await create_timer(0.75).timeout
	var third := await _late_frame("result-3020.png", result)
	_check(not result._animation.is_playing() and result._native_loops.size() == 3
		and result._native_loops.all(func(anim: AnimationPlayer) -> bool: return anim.is_playing()),
		"the one-shot plaque ended; three nested native loops continue")
	_check(first != second and second != third, "actual rendered emblem pixels change beyond 2 seconds",
		{"first": first, "second": second, "third": third})
	Prefs.live().choose_motion("off")
	await process_frame
	var frozen_a := await _late_frame("result-motion-off.png", result)
	await create_timer(0.45).timeout
	var frozen_b := await _late_frame("result-motion-off-450ms.png", result)
	_check(frozen_a == frozen_b and result._native_loops.all(func(anim: AnimationPlayer) -> bool: return not anim.is_playing()),
		"motion off keeps deterministic stationary result")
	Prefs.live().choose_motion("full")
	await create_timer(0.35).timeout
	var resumed := await _late_frame("result-motion-restored.png", result)
	_check(resumed != frozen_b, "full resumes decoration without replaying entry")
	_finish()


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name))


func _late_frame(name: String, result: Control) -> String:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(out.path_join(name))
	var box: Rect2 = result.get_global_transform_with_canvas() * result._emblem_bounds()
	var region := Rect2i(box).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if not region.has_area():
		return ""
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(image.get_region(region).get_data())
	return hash.finish().hex_encode()


func _finish() -> void:
	var errors := checks.filter(func(row: Dictionary) -> bool: return not row.ok).size()
	var file := FileAccess.open(out.path_join("receipt.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(checks, "  "))
		file.close()
	else:
		errors += 1
	print("REPORTED_DEMO_LIVE checks=%d failures=%d" % [checks.size(), errors])
	quit(int(errors > 0))
