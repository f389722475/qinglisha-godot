extends SceneTree
## Windows hardware-audio check, routed from real production pointer input.
const App := preload("res://presentation/original_pc/front/demo_match.gd")
const Scene := preload("res://presentation/original_pc/front/demo_match.tscn")
const Army := preload("res://content/pc_military_identity.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const Session := preload("res://application/match_session.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Replay := preload("res://rules/replay_codec.gd")
const SOUND := "res://assets/local/original_pc/equip_landing/raw_equip.mp3"
const SHA := "9e1e1d6db751a7539f24bf27a7afa2ce88d54c792bc17dcbe1e520ce8911daa2"
var _app: App
var _session: Session
var _fx: AudioStreamPlayer
var _meter := -1
var _checks: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, text: String, evidence: Dictionary = {}) -> bool:
	_checks.append({"check": text, "ok": ok, "evidence": evidence})
	if not ok:
		printerr("PC_EQUIP_SOUND FAIL ", text)
	return ok


func _frames() -> void:
	for i in 4:
		await process_frame


func _tap(key: String) -> bool:
	await _frames()
	var button := _app.find_child(key, true, false) as BaseButton
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled, "pointer target " + key):
		return false
	var pos := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	root.push_input(motion, true)
	for state: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = pos
		click.global_position = pos
		click.pressed = state
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if state else 0
		root.push_input(click, true)
	await _frames()
	return true


func _fixture() -> Session.Kernel:
	var ids := [802, 3, 5, 10, 1, 4, 6, 12]
	var cards: Array = [["spade", 6, "qinggang"], ["diamond", 5, "guanshi"]]
	for i in 82: cards.append(["club", 5, "chitu"])
	var setup := {
		"heroes": ids.map(func(id: int) -> String: return Heroes.key(id)),
		"roles": ["zhu", "zhong", "fan", "nei", "fan", "fan", "zhong", "fan"],
		"deck": cards
	}
	var match_state := Session.Kernel.new()
	if not match_state.start_military_hero_batch(278, Heroes.key(ids[0]), Army.EIGHT, setup, Heroes.REVISION_B5_V1):
		return null
	for i in 32:
		var seat := match_state.waiting_seat()
		var decision: Dictionary = match_state.view_for(seat).decision
		if seat == 0 and decision.kind == "play":
			return match_state
		var choice: Dictionary = decision.options[0]
		for op: Dictionary in decision.options:
			if op.action == "pass":
				choice = op
				break
		if not match_state.submit(seat, decision.request_id, decision.revision, choice.id).ok:
			return null
	return null


func _position() -> Dictionary:
	var peak := -200.0
	var seconds := 0.0
	var until := Time.get_ticks_msec() + 950
	while Time.get_ticks_msec() < until:
		await process_frame
		if not _fx.playing:
			continue
		seconds = maxf(seconds, _fx.get_playback_position())
		peak = maxf(peak, maxf(AudioServer.get_bus_peak_volume_left_db(_meter, 0),
			AudioServer.get_bus_peak_volume_right_db(_meter, 0)))
		if seconds > 0.06 and peak > -75.0:
			break
	return {"seconds": seconds, "peak_db": peak, "file": _fx.stream.resource_path if _fx.stream != null else ""}


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var receipt := ""
	for arg in args:
		if arg.begins_with("--receipt="): receipt = arg.trim_prefix("--receipt=")
	if not _check(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() != "Dummy"
			and "--isolated-prefs" in args and receipt.is_absolute_path(), "isolated Windows live audio"):
		quit(2)
		return
	root.size = Vector2i(1334, 750)
	var prefs := Prefs.live()
	prefs.choose_motion("off")
	prefs.choose_audio_level("music", 0)
	prefs.choose_audio_level("voice", 0)
	prefs.choose_audio_level("effects", 100)
	AudioServer.set_bus_mute(0, true) # Mute output; still measure on the independent pre-master bus.
	AudioServer.add_bus()
	_meter = AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(_meter, "EquipMeter")
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_view: Dictionary) -> void: _session._timer.stop.call_deferred())
	_app._rule_mode = Army.EIGHT
	_app._new_table()
	var state := _fixture()
	if not _check(state != null, "real deck reaches local play"):
		_finish(receipt)
		return
	_session._begin_live(state, Army.EIGHT)
	await _frames()
	_fx = _app.find_child("EquipLandingFx", true, false) as AudioStreamPlayer
	if _fx != null: _fx.bus = "EquipMeter"
	var before := state.fingerprint()
	if not await _tap("Hand_0"):
		_finish(receipt)
		return
	_check(state.fingerprint() == before and (_fx == null or not _fx.playing), "selecting equipment does not make the landing sound")
	if not await _tap("ConfirmAction"):
		_finish(receipt)
		return
	var first := _session.current_view()
	var events: Array[Dictionary] = []
	for ev: Dictionary in first.events:
		if ev.kind == "equip" and ev.actor == 0 and ev.card == "qinggang":
			events.append(ev)
	_check(events.size() == 1 and int(first.players[0].weapon.get("id", -1)) == 0,
		"local accepted command lands the physical weapon exactly once")
	if not _check(_fx != null, "production equip channel exists"):
		_finish(receipt)
		return
	var measurement := await _position()
	_check(measurement.file == SOUND and FileAccess.get_sha256(SOUND) == SHA
		and measurement.seconds > 0.06 and measurement.peak_db > -75.0,
		"accepted equip plays verified retail SFX with voice and motion off", measurement)
	_app._battle_audio.stop_battle()
	_check(not _fx.playing, "battle teardown clears equip SFX")
	var browsing := first.duplicate()
	browsing.replay = true
	browsing.playing = false
	_app._battle_audio.present(events, browsing, "", true)
	_check(not _fx.playing, "replay scrub cannot play a historical equip")
	prefs.choose_audio_level("effects", 0)
	if not await _tap("Hand_1") or not await _tap("ConfirmAction"):
		_finish(receipt)
		return
	var next := _session.current_view()
	_check(int(next.players[0].weapon.get("id", -1)) == 1 and not _fx.playing,
		"real replacement fits its slot silently when effects are disabled")
	_check(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok, "no rules, card zone or replay corruption")
	_finish(receipt)


func _finish(receipt: String) -> void:
	var errors := _checks.filter(func(check: Dictionary) -> bool: return not check.ok).size()
	var file := FileAccess.open(receipt, FileAccess.WRITE)
	if file == null:
		printerr("Unable to write receipt ", receipt)
		quit(2)
		return
	file.store_string(JSON.stringify({"driver": AudioServer.get_driver_name(), "checks": _checks, "errors": errors}, "  "))
	file.close()
	if _session != null: _session.stop()
	print("PC_EQUIP_SOUND_LIVE checks=%d failures=%d" % [_checks.size(), errors])
	quit(1 if errors else 0)
