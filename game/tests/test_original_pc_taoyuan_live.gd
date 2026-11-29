extends SceneTree
## Windows rendering, real table input, original cues, and recorded v5 play.

const Scene := preload("res://presentation/original_pc/table/peach_garden_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const C := preload("res://content/identity_catalog.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const BASE := Vector2i(1334, 750)
const NARROW := Vector2i(540, 420)
const SEED := 9114
const RAY := "res://assets/local/original_pc/taoyuan/target_ray.png"
const GARDEN := 81
var _app: App
var _session: Session
var _table: Control
var _out := ""
var _checks := 0
var _pixel_hits: Dictionary = {}
var _screens: Array[String] = []
var _heals: Array[Array] = []
var _errors: Array[String] = []
var _card: AudioStreamPlayer
var _impact: AudioStreamPlayer
var _cue_pcm := AudioEffectCapture.new()
var _impact_pcm := AudioEffectCapture.new()
var _peaks := {}
var _qa_bus := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=9114" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"isolated Windows scene, real rendered window and a fresh capture directory"):
		return
	root.size = BASE
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.replay_path = _out.path_join("v1-must-not-write.json")
	_session.pc_identity_replay_path = _out.path_join("v3-must-not-write.json")
	_session.harvest_replay_path = _out.path_join("v4-must-not-write.json")
	_session.taoyuan_replay_path = _out.path_join("identity-v5-live.json")
	_session.storage_error.connect(_errors.append)
	# Pause remote decisions, not the renderer or session choice handling.
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 80)
	Prefs.live().choose_identity_opening_redraw("disabled")
	_card = _app.find_child("CardFx", true, false) as AudioStreamPlayer
	_impact = _app.find_child("ImpactFx", true, false) as AudioStreamPlayer
	_qa_bus = AudioServer.bus_count
	_bind_capture(&"Garden QA Card", _card, _cue_pcm)
	_bind_capture(&"Garden QA Impact", _impact, _impact_pcm)
	if not await _enter() or not await _all_full() or not await _recover_then_counter():
		return
	var record := await _replay()
	if record.is_empty():
		return
	if not _ok(_errors.is_empty() and not FileAccess.file_exists(_session.replay_path)
			and not FileAccess.file_exists(_session.pc_identity_replay_path)
			and not FileAccess.file_exists(_session.harvest_replay_path), "no errors or legacy saves written"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	var deadline := Time.get_ticks_msec() + 3000
	while Loads.live().is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _settle()
	AudioServer.remove_bus(_qa_bus + 1)
	AudioServer.remove_bus(_qa_bus)
	if not _ok(not Loads.live().is_processing(), "drain presentation loads"):
		return
	var receipt := FileAccess.open(_out.path_join("taoyuan-live.json"), FileAccess.WRITE)
	if not _ok(receipt != null, "write receipt"):
		return
	receipt.store_string(JSON.stringify({"status": "PASS", "assertions": _checks, "seed": SEED,
		"engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method(),
		"screens": _screens, "phases": ["all_full", "recover_one", "nullify_one", "paused_replay"],
		"touch_hit_px": _pixel_hits, "pcm_peaks": _peaks, "replay_hash": record.hash,
		"replay_commands": record.commands.size(), "replay_winner": Replay.validate_replay(record, false).winner},
		"  ", true, true) + "\n")
	receipt.close()
	print("ORIGINAL_PC_TAOYUAN_LIVE PASS: %d assertions · %d Windows frames" % [_checks, _screens.size()])
	quit()


func _enter() -> bool:
	await _settle()
	if not _ok(not ResourceLoader.has_cached(RAY), "target ray does not load on the title"):
		return false
	for k in ["OfflineMode", "identity", "ModeStart"]:
		if not await _tap(k):
			return false
	var deadline := Time.get_ticks_msec() + 5000
	while _app._page != "picker" and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _ok(_app._page == "picker" and not ResourceLoader.has_cached(RAY), "picker reuses the empty board without the ray"):
		return false
	for k in ["FreeChoose", "Hero_zhangfei"]:
		if not await _tap(k):
			return false
	_attach()
	return _ok(_view().seed == SEED and _view().pc_identity_ruleset == C.PC_TAOYUAN_RULESET
		and _view().players[0].role == "zhu" and _hp() == [4, 4, 3, 4]
		and _view().decision.options.any(func(o: Dictionary) -> bool: return o.effective == "taoyuan" and o.card == GARDEN),
		"v5 shuffled ordinary identity game, full board, physical Peach Garden A-heart is playable")


func _attach() -> void:
	_heals.clear()
	_table = _app._table
	_table.source_heal_played.connect(func(seq: int, recipient: int, pip: int) -> void: _heals.append([seq, recipient, pip]))


func _all_full() -> bool:
	if not await _tap("DeckView"):
		return false
	var garden := _app.find_child("Catalog_taoyuan", true, false) as Label
	var harvest := _app.find_child("Catalog_wugu", true, false) as Label
	if not _ok(garden != null and garden.visible and garden.text.ends_with("×1")
			and harvest != null and harvest.visible and harvest.text.ends_with("×2"),
			"fixed deck reveals one Peach Garden and two Harvests, not hidden cards"):
		return false
	if not await _capture("01-deck-catalog.png") or not await _tap("ClosePCDeck") or not await _tap("Hand_81"):
		return false
	_impact.stop()
	_card.stop()
	await create_timer(0.05).timeout
	_cue_pcm.clear_buffer()
	_impact_pcm.clear_buffer()
	if not await _tap("ConfirmAction"):
		return false
	var rays: Node2D = _table._target_rays
	if not _ok(_view().decision.kind == "play" and _hp() == [4, 4, 3, 4] and _heals.is_empty()
			and _table._heal_nodes.is_empty() and _garden_events("heal").is_empty()
			and _garden_events("use").size() == 1 and _garden_events("use")[0].targets == [0, 1, 2, 3],
			"confirmed without a target click; full seats announce intent but do not receive Wuxie prompts or recovery"):
		return false
	if not _ok(rays != null and rays.visible and rays._targets == [1, 2, 3]
			and _card.stream != null and _card.stream.resource_path.ends_with("/taoyuan/card_12_1.mp3")
			and not _impact.playing, "three remote ray sprites; original spoken cue is not doubled"):
		return false
	await create_timer(0.34).timeout
	if not _check_rays(rays) or not await _capture("02-peach-garden-rays.png"):
		return false
	_peaks.full_board_card = _peak(_cue_pcm)
	_peaks.full_board_impact = _peak(_impact_pcm)
	if not _ok(_peaks.full_board_card > 0.0005 and _peaks.full_board_impact < 0.00001,
			"original card cue reaches PCM; impact bus stays silent"):
		return false
	var deadline := Time.get_ticks_msec() + 1800
	while rays.visible and Time.get_ticks_msec() < deadline:
		await process_frame
	return _ok(not rays.visible and rays._rays.all(func(r: Sprite2D) -> bool: return not r.visible),
		"transient ray settles without affecting the next action")


func _check_rays(rays: Node2D) -> bool:
	var origins: Dictionary = _table._seat_origins()
	for i in 3:
		var ray: Sprite2D = rays._rays[i]
		var dx: Vector2 = origins[i + 1] - origins[0]
		# Capture in extend/hold: the head points toward the current seat
		# and a clipped extension never over-runs the recipient.
		if not _ok(ray.visible and ray.position.is_equal_approx(origins[0])
				and ray.transform.x.normalized().dot(dx.normalized()) > 0.999
				and ray.texture.resource_path == RAY and ray.texture.get_width() * ray.scale.x <= dx.length() + 0.01,
				"ray %d uses public seat center, correct heading and source pixels" % i):
			return false
	return true


func _recover_then_counter() -> bool:
	_app._start_match(SEED, "zhangfei")
	_attach()
	# A real deck, not an injected wound: Zhang Fei can legally use both Sha.
	for k in ["Hand_1", "Seat_1", "ConfirmAction", "Hand_17", "Seat_3", "ConfirmAction"]:
		if not await _tap(k):
			return false
	if not _ok(_hp() == [4, 3, 3, 3] and _view().decision.kind == "play", "two real Sha wound seats 1 and 3"):
		return false
	await create_timer(0.65).timeout
	if not await _tap("Hand_81") or not await _tap("ConfirmAction"):
		return false
	var first := _view()
	if not _ok(first.decision.kind == "counter" and first.decision.target == 1 and first.decision.effect == "taoyuan"
			and _table._target_rays.visible and _heals.is_empty(),
			"the first eligible target waits for a real Wuxie decision"):
		return false
	Prefs.live().choose_aspect("9:20")
	root.size = NARROW
	await _settle()
	if not _ok(_view().revision == first.revision and _view().decision.card_use == first.decision.card_use
			and not _table._target_rays.visible and root.size == NARROW, "resize cancels stale geometry, not the pending decision"):
		return false
	if not _narrow_controls() or not await _capture("03-portrait-counter.png"):
		return false
	_impact.stop()
	await create_timer(0.05).timeout
	_impact_pcm.clear_buffer()
	if not await _tap("Action_pass", true):
		return false
	var next := _view()
	var recipient: Control = _table._layout_seats[1]
	var center: Node2D = _table._heal_nodes.get(1)
	if not _ok(_hp() == [4, 4, 3, 3] and next.decision.target == 3 and next.decision.card_use == first.decision.card_use
			and _heals.size() == 1 and _heals[0].slice(1) == [1, 3]
			and recipient.paper._hp_fills[3].visible and recipient._gain[3].visible
			and recipient._gain[3].position.is_equal_approx(recipient.paper.health_pip_center(3))
			and center != null and center.visible and center.position.is_equal_approx(_table._seat_origins()[1]),
			"touch passes seat 1; only its changed pip and center animate; full seat 2 is skipped"):
		return false
	if not await _capture("04-portrait-real-recovery.png"):
		return false
	_peaks.real_recovery_impact = _peak(_impact_pcm)
	if not _ok(_peaks.real_recovery_impact < 0.00001, "Peach Garden's actual recovery does not replay ordinary raw_addhp"):
		return false
	if not await _tap("Hand_74", true) or not await _tap("ConfirmAction", true):
		return false
	var off := _garden_events("nullified")
	if not _ok(off.size() == 1 and off[0].target == 3 and _hp() == [4, 4, 3, 3]
			and _view().decision.kind == "play" and _heals.size() == 1 and not _table._heal_nodes.has(3)
			and _garden_events("heal").size() == 1, "touch plays physical Wuxie only for seat 3, which cannot gain a pip"):
		return false
	Prefs.live().choose_aspect("auto")
	root.size = BASE
	await _settle()
	if not await _tap("MatchHistory"):
		return false
	var history: String = _table._board_history.history.get_parsed_text()
	if not _ok(history.contains("因【桃园结义】回复 1 点体力") and history.contains("的效果被无懈可击抵消"),
			"public log distinguishes the two seat outcomes"):
		return false
	return await _capture("05-public-history.png") and await _tap("ClosePCRecord")


func _narrow_controls() -> bool:
	var hand: Rect2 = _px(_table._scroll)
	for button: Control in _table._flow.get_children():
		var r := _px(button)
		if not _ok(r.size.x >= 43.5 and r.size.y >= 43.5 and not r.intersects(hand),
				"portrait response stays >=44 px outside the hand: " + String(button.name)):
			return false
		_pixel_hits[String(button.name)] = [r.size.x, r.size.y]
	return _ok(_pixel_hits.has("Action_pass") and _pixel_hits.has("SkipCurrentWuxie"), "separate narrow cancel and scoped ignore")


func _replay() -> Dictionary:
	# Finish from the actual physical deck and UI choices above. AI drives
	# only the remaining turns to keep this renderer test short.
	var sim: RefCounted = _session._kernel
	for i in 1600:
		if sim.finished():
			break
		var seat: int = sim.waiting_seat()
		var visible: Dictionary = sim.view_for(seat)
		var opt := Ai.pick(visible)
		if opt.is_empty() or not sim.submit(seat, visible.decision.request_id, visible.revision, opt.id).ok:
			_ok(false, "ordinary AI could not finish at step %d" % i)
			return {}
	if not _ok(sim.finished() and sim.audit_zones().is_empty(), "real deck reaches a consistent terminal state"):
		return {}
	_session._publish()
	var data := FileAccess.get_file_as_string(_session.taoyuan_replay_path)
	var record: Dictionary = JSON.parse_string(data) if not data.is_empty() else {}
	var result := Replay.validate_replay(record, false)
	if not _ok(result.ok and not result.winner.is_empty() and record.ruleset == C.PC_TAOYUAN_RULESET,
			"v5 on-disk recording reconstructs the terminal game"):
		return {}
	_app._open_replay()
	_attach()
	await _settle()
	if not _ok(_view().replay and _view().replay_index == 0, "same entry opens the saved game"):
		return {}
	for i in 4: # Sha, Sha, use Peach Garden, pass its first Wuxie round.
		if not await _tap("ReplayStep"):
			return {}
	var view := _view()
	if not _ok(view.replay_index == 4 and view.decision.is_empty() and not view.playing
			and _garden_events("use").size() == 1 and _garden_events("heal").size() == 1
			and _hp() == [4, 4, 3, 3] and _table._target_rays == null
			and _table._heal_nodes.is_empty() and _heals.is_empty(),
			"paused steps expose committed HP and no live prompt, ray, glow, or gain flash"):
		return {}
	if not await _capture("06-paused-replay.png") or not await _tap("ReplayStep"):
		return {}
	if not _ok(_garden_events("nullified").size() == 1 and FileAccess.get_file_as_string(_session.taoyuan_replay_path) == data,
			"original Wuxie outcome replays without rewriting stored bytes"):
		return {}
	return record


func _view() -> Dictionary:
	return _session.current_view()


func _hp() -> Array:
	return _view().players.map(func(p: Dictionary) -> int: return int(p.hp))


func _garden_events(kind: String) -> Array:
	return _view().events.filter(func(e: Dictionary) -> bool: return e.kind == kind and e.get("card") == "taoyuan")


func _bind_capture(bus: StringName, player: AudioStreamPlayer, capture: AudioEffectCapture) -> void:
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index, bus)
	capture.buffer_length = 0.60
	AudioServer.add_bus_effect(index, capture)
	player.bus = bus


func _peak(capture: AudioEffectCapture) -> float:
	var peak := 0.0
	for s: Vector2 in capture.get_buffer(capture.get_frames_available()):
		peak = maxf(peak, maxf(absf(s.x), absf(s.y)))
	return peak


func _tap(key: String, touch := false) -> bool:
	await _settle()
	var button := _app.find_child(key, true, false) as BaseButton
	if not _ok(button != null and not button.disabled and button.is_visible_in_tree(), "enabled widget: " + key):
		return false
	var hit := button.get_global_rect()
	var parent: Node = button.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			parent.ensure_control_visible(button)
			await _settle()
			hit = button.get_global_rect().intersection(parent.get_global_rect())
			break
		parent = parent.get_parent()
	if not _ok(hit.size.x > 3.0 and hit.size.y > 3.0, "real visible hit: " + key):
		return false
	var at := hit.get_center()
	for pressed in [true, false]:
		if touch:
			var touch_event := InputEventScreenTouch.new()
			touch_event.window_id = root.get_window_id()
			touch_event.index = 0
			touch_event.position = root.get_stretch_transform() * at
			touch_event.pressed = pressed
			Input.parse_input_event(touch_event)
			Input.flush_buffered_events()
			await process_frame
		else:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
			mouse.pressed = pressed
			mouse.position = at
			mouse.global_position = at
			root.push_input(mouse, true)
	await _settle()
	return true


func _px(c: Control) -> Rect2:
	return root.get_stretch_transform() * (c.get_global_transform() * Rect2(Vector2.ZERO, c.size))


func _settle() -> void:
	for i in 4:
		await process_frame


func _capture(name_at: String) -> bool:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if not _ok(frame.get_size() == root.size and frame.save_png(_out.path_join(name_at)) == OK, "capture " + name_at):
		return false
	_screens.append(name_at)
	return true


func _ok(ok: bool, message: String) -> bool:
	_checks += 1
	if not ok:
		push_error("ORIGINAL_PC_TAOYUAN_LIVE FAIL [%d] %s" % [_checks, message])
		quit(1)
	return ok
