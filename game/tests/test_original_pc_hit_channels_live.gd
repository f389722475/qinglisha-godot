extends SceneTree
## Windows/DemoMatch: genuine linked-seat hits from legal hand/portrait/Confirm input.

const Scene := preload("res://presentation/original_pc/front/demo_match.tscn")
const App := preload("res://presentation/original_pc/front/demo_match.gd")
const Session := preload("res://application/match_session.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Audio := preload("res://presentation/battle/battle_audio.gd")
var _app: App
var _session: Session
var _checks: Array[Dictionary] = []
var _errors := 0
var _output := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String, evidence := {}) -> bool:
	_checks.append({"check": label, "ok": ok, "evidence": evidence})
	if not ok:
		_errors += 1
		printerr("PC_HIT_CHANNELS FAIL: ", label, " ", evidence)
	return ok


func _frames(n := 2) -> void:
	for i in n:
		await process_frame


func _tap(name_at: String) -> bool:
	await _frames()
	var button := _app.find_child(name_at, true, false) as BaseButton
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled, "live control: " + name_at):
		return false
	var p := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = p; motion.global_position = p; root.push_input(motion, true)
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		e.position = p; e.global_position = p; e.pressed = pressed; root.push_input(e, true)
	await _frames()
	return true


func _fixture(nature: String) -> Session.Kernel:
	var ids := [802, 3, 5, 10, 1, 4, 6, 12]
	var deck: Array = [["club", 12, "tiesuo"], ["heart", 7, "sha", nature]]
	for i in range(2, 84):
		deck.append(["club", 5, "chitu"])
	var config := {"heroes": ids.map(func(id: int) -> String: return Heroes.key(id)),
		"roles": ["zhu", "zhong", "fan", "nei", "fan", "fan", "zhong", "fan"], "deck": deck}
	var state := Session.Kernel.new()
	if not state.start_military_hero_batch(278, Heroes.key(802), Army.EIGHT, config, Heroes.REVISION_B5_V1):
		return null
	for i in 36:
		var seat := state.waiting_seat()
		var d: Dictionary = state.view_for(seat).decision
		if seat == 0 and d.kind == "play":
			return state
		var pick := _pass(d)
		if pick.is_empty() or not state.submit(seat, int(d.request_id), int(d.revision), pick.id).ok:
			break
	return null


func _pass(d: Dictionary) -> Dictionary:
	for option: Dictionary in d.get("options", []):
		if option.action == "pass":
			return option
	return d.options[0] if d.has("options") and not d.options.is_empty() else {}


func _players() -> Array[AudioStreamPlayer]:
	var result: Array[AudioStreamPlayer] = []
	for child: Node in _app._battle_audio.get_children():
		if child is AudioStreamPlayer and child.stream != null and "/raw_hit_" in child.stream.resource_path:
			result.append(child)
	return result


func _matching(sound: String) -> Array[AudioStreamPlayer]:
	return _players().filter(func(player: AudioStreamPlayer) -> bool:
		return player.playing and player.stream.resource_path.ends_with("/" + sound))


func _measure_pair(sound: String, tag: String) -> void:
	var pair := _matching(sound)
	if not _check(pair.size() == 2, "two distinct voices for " + tag, {"active": pair.map(func(p): return String(p.name))}):
		return
	var zeros: Array[float] = [-200.0, -200.0]
	var ends: Array[float] = [0.0, 0.0]
	for i in pair.size():
		var bus_name := "HitTrack%d_%s" % [i, tag]
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
		pair[i].bus = bus_name
	var simultaneous := false
	var deadline := Time.get_ticks_msec() + 650
	while Time.get_ticks_msec() < deadline:
		await process_frame
		simultaneous = simultaneous or (pair[0].playing and pair[1].playing)
		for i in pair.size():
			var bus := AudioServer.get_bus_index(pair[i].bus)
			zeros[i] = maxf(zeros[i], maxf(AudioServer.get_bus_peak_volume_left_db(bus, 0), AudioServer.get_bus_peak_volume_right_db(bus, 0)))
			ends[i] = maxf(ends[i], pair[i].get_playback_position())
		if simultaneous and minf(ends[0], ends[1]) > 0.07 and minf(zeros[0], zeros[1]) > -72.0:
			break
	_check(simultaneous and minf(ends[0], ends[1]) > 0.07 and minf(zeros[0], zeros[1]) > -72.0,
		"both hardware-mixed branches audible: " + tag, {"peak_db": zeros, "positions_s": ends, "asset": pair[0].stream.resource_path})


func _live_chain(nature: String, sound: String) -> Array[Dictionary]:
	var empty: Array[Dictionary] = []
	var s := _fixture(nature)
	if not _check(s != null, "eight-seat legal start: " + nature):
		return empty
	_session.stop()
	_app._rule_mode = Army.EIGHT
	_app._new_table()
	_session._begin_live(s, Army.EIGHT)
	await _frames(5)
	for control in ["Hand_0", "Seat_0", "Seat_1", "ConfirmAction"]:
		if not await _tap(control):
			return empty
	var v := _session.current_view()
	if not _check(v.players[0].linked and v.players[1].linked, "public links exist before hit: " + nature):
		return empty
	for control in ["Hand_1", "Seat_1", "ConfirmAction"]:
		if not await _tap(control):
			return empty
	var hits: Array[Dictionary] = []
	for i in 12:
		hits.assign(_session.current_view().events.filter(func(e: Dictionary) -> bool: return e.kind == "damage"))
		if hits.size() >= 2:
			break
		var seat := s.waiting_seat()
		if seat < 0 or seat == 0:
			break
		var d: Dictionary = s.view_for(seat).decision
		var pick := _pass(d)
		if pick.is_empty() or pick.action != "pass" or not s.submit(seat, d.request_id, d.revision, pick.id).ok:
			break
		_session._publish()
	v = _session.current_view()
	if not _check(hits.size() == 2 and hits[0].target == 1 and hits[1].target == 0 and hits[1].get("chain_from") == 1
		and hits[0].get("nature") == nature and hits[1].get("nature") == nature
		and not v.players[0].linked and not v.players[1].linked,
		"two accepted damage notifications from ordinary elemental Slash: " + nature, {"events": hits, "decision": v.decision.get("kind")}):
		return empty
	await _measure_pair(sound, nature)
	_check(s.audit_zones().is_empty() and Replay.validate_replay(s.replay_record()).ok,
		"replay and legal zones intact: " + nature)
	return hits


func _verify_hurt_routes() -> void:
	# Branch samples exercise the renderer classifier only. They are not
	# claims that a specific shield/virtual damage rule fired in Army8.
	var domain: Array[Dictionary] = [
		{"kind": "damage", "card": "sha", "amount": 1, "virtual_damage": true, "hp_loss": 0},
		{"kind": "damage", "card": "sha", "amount": 1, "shield_absorbed": 1, "hp_loss": 0},
		{"kind": "damage", "card": "sha", "amount": 2, "shield_absorbed": 2, "hp_loss": 0, "nature": "fire"},
		{"kind": "damage", "card": "sha", "amount": 1, "shield_absorbed": 1, "hp_loss": 0, "nature": "thunder"},
		{"kind": "damage", "card": "sha", "amount": 2, "shield_absorbed": 1, "hp_loss": 1, "nature": "fire"},
		{"kind": "damage", "card": "sha", "amount": 1},
		{"kind": "damage", "card": "sha", "amount": 2, "wine_boost": 1, "military": true},
		{"kind": "damage_prevented", "card": "sha", "amount": 1},
		{"kind": "damage", "card": "sha", "amount": 0},
	]
	var expected: Array[String] = ["raw_hit_virtual.mp3", "raw_hit_shield_normal.mp3", "raw_hit_shield_huo2.mp3",
		"raw_hit_shield_lei.mp3", "raw_hit_huo2.mp3", "raw_hit_new.mp3", "raw_hit_new2.mp3", "", ""]
	for i in domain.size():
		var path := Audio.pc_hit_path(domain[i])
		_check(path.get_file() == expected[i], "isolated hurt route %d" % i, {"path": path})


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_output = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() != "Dummy"
		and "--isolated-prefs" in args and _output.is_absolute_path()
		and DirAccess.dir_exists_absolute(_output), "isolated Windows and hardware audio"):
		quit(1)
		return
	root.size = Vector2i(1334, 750)
	Prefs.live().choose_motion("off")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("voice", 0)
	Prefs.live().choose_audio_level("effects", 85)
	AudioServer.set_bus_mute(0, true) # No audible output on the user's desktop; per-track meters remain real.
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.military_identity_replay_root = _output
	var fire := await _live_chain("fire", "raw_hit_huo.mp3")
	var thunder := await _live_chain("thunder", "raw_hit_lei.mp3")
	var bus := _app._battle_audio
	var view := _session.current_view()
	_verify_hurt_routes()
	if not thunder.is_empty():
		Prefs.live().choose_audio_level("effects", 0)
		_check(_matching("raw_hit_lei.mp3").is_empty(), "effects mute immediately stops all active impacts")
		bus.present(thunder, view, "", true)
		_check(_matching("raw_hit_lei.mp3").is_empty(), "no impact while effects are off")
		Prefs.live().choose_audio_level("effects", 85)
		var paused := view.duplicate()
		paused.replay = true; paused.playing = false
		bus.present(thunder, paused, "", true)
		_check(_matching("raw_hit_lei.mp3").is_empty(), "paused replay and scrub stay silent")
		var playing := paused.duplicate()
		playing.playing = true
		bus.present(thunder, playing, "", true)
		_check(_matching("raw_hit_lei.mp3").size() == 2, "playing replay preserves both genuine hits")
		bus.sync_hit_transport(paused)
		_check(_matching("raw_hit_lei.mp3").is_empty(), "a paused view without an event batch clears both active clips")
		bus.present(thunder, playing, "", true)
		bus.stop_battle()
		_check(_matching("raw_hit_lei.mp3").is_empty(), "leaving the table stops all hit audio")
	if not fire.is_empty():
		# Present the genuine notification with the explicit result handoff flag.
		# This is playback-route regression, not a simulated finished battle.
		var terminal: Array[Dictionary] = [fire[0], {"kind": "match_end", "seq": 900, "winner": "lord"}]
		bus.present(terminal, view, "", true, true)
		_check(_matching("raw_hit_huo.mp3").size() == 1, "MVP handoff does not swallow a committed impact")
		if not thunder.is_empty():
			var next: Array[Dictionary] = [thunder[0]]
			bus.present(next, view, "", true)
			_check(_matching("raw_hit_huo.mp3").size() == 1 and _matching("raw_hit_lei.mp3").size() == 1,
				"different accepted hits on successive broadcasts do not cut one another")
		bus.stop_battle()
	_session.stop()
	_app.queue_free()
	await _frames(4)
	var file := FileAccess.open(_output.path_join("hit-channels-live.json"), FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_string(JSON.stringify({"checks": _checks, "driver": AudioServer.get_driver_name(), "failures": _errors}, "  "))
	file.close()
	print("PC_HIT_CHANNELS checks=%d failures=%d" % [_checks.size(), _errors])
	quit(int(_errors != 0))
