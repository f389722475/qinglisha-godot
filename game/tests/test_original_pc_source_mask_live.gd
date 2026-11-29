extends SceneTree
## Production Army8 pointer -> accepted public use -> the native source/target portrait masks.

const App := preload("res://presentation/original_pc/front/demo_match.gd")
const Scene := preload("res://presentation/original_pc/front/demo_match.tscn")
const Army := preload("res://content/pc_military_identity.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const Session := preload("res://application/match_session.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Clip := preload("res://presentation/original_pc/table/interaction_clip.gd")
const PNG := "res://assets/local/original_pc/interaction/01zise--01zise_00.png"
const PNG_SHA := "619469158054c661c80ec0255e33fd66af70667444dd46f5637cae6208a72a84"

var _app: App
var _session: Session
var _out := ""
var _checks: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String, evidence: Dictionary = {}) -> bool:
	_checks.append({"check": label, "ok": ok, "evidence": evidence})
	if not ok:
		printerr("PC_SOURCE_MASK FAIL ", label, " ", evidence)
	return ok


func _frames(count := 3) -> void:
	for i in count:
		await process_frame


func _tap(name_at: String) -> bool:
	await _frames()
	var button := _app.find_child(name_at, true, false) as BaseButton
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled, "pointer target " + name_at):
		return false
	var p := button.get_global_rect().get_center()
	var curs := InputEventMouseMotion.new()
	curs.position = p
	curs.global_position = p
	root.push_input(curs, true)
	for pressed: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.global_position = p
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		e.pressed = pressed
		root.push_input(e, true)
	await _frames()
	return true


func _cue(seat: int, node_name: String) -> Clip:
	var button := _app.find_child("Seat_%d" % seat, true, false) as BaseButton
	return button.get_node_or_null("PanelArt/FrameOrigin/" + node_name) as Clip if button != null else null


func _fixture() -> Session.Kernel:
	var ids := [802, 3, 5, 10, 1, 4, 6, 12]
	var cards: Array = [["spade", 7, "sha"], ["spade", 9, "jiu"]]
	for i in 82:
		cards.append(["club", 5, "shan"])
	var state := Session.Kernel.new()
	if not state.start_military_hero_batch(278, Heroes.key(ids[0]), Army.EIGHT, {
		"heroes": ids.map(func(id: int) -> String: return Heroes.key(id)),
		"roles": ["zhu", "zhong", "fan", "nei", "fan", "fan", "zhong", "fan"],
		"deck": cards}, Heroes.REVISION_B5_V1):
		return null
	for i in 32:
		var seat := state.waiting_seat()
		var decision: Dictionary = state.view_for(seat).decision
		if seat == 0 and decision.kind == "play":
			return state
		var chosen: Dictionary = decision.options[0]
		for op: Dictionary in decision.options:
			if op.action == "pass":
				chosen = op
				break
		if not state.submit(seat, decision.request_id, decision.revision, chosen.id).ok:
			return null
	return null


func _capture(name_at: String) -> void:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_check(frame.get_size() == root.size and frame.save_png(_out.path_join(name_at)) == OK, "capture " + name_at,
		{"width": frame.get_width(), "height": frame.get_height()})


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out)
			and DirAccess.get_files_at(_out).is_empty(), "Windows renderer and fresh isolated capture directory"):
		quit(2)
		return
	root.size = Vector2i(1334, 750)
	_app = Scene.instantiate() as App
	root.add_child(_app)
	var prefs := Prefs.live()
	prefs.choose_aspect("auto")
	prefs.choose_motion("full")
	for bus in ["music", "voice", "effects"]:
		prefs.choose_audio_level(bus, 0)
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_view_at: Dictionary) -> void: _session._timer.stop.call_deferred())
	_app._rule_mode = Army.EIGHT
	_app._new_table()
	var state := _fixture()
	if not _check(state != null, "real eight-seat fixture reaches local play"):
		_finish()
		return
	_session._begin_live(state, Army.EIGHT)
	await _frames()
	var until := Time.get_ticks_msec() + 3000
	while _app.find_child("SourceOpening", true, false) != null and Time.get_ticks_msec() < until:
		await process_frame
	var violet := _cue(0, "SourceUseActor")
	var red := _cue(1, "SourceUseTarget")
	var wrong_red := _cue(0, "SourceUseTarget")
	var wrong_violet := _cue(1, "SourceUseActor")
	var swords := _cue(1, "SourceTargetSwords")
	if not _check(violet != null and red != null and wrong_red != null and wrong_violet != null and swords != null,
			"production mounts distinct source/target masks and legal-target cue"):
		_finish()
		return
	var s0 := violet.get_node("NativeInteractionArt/S00") as Sprite2D
	var s1 := violet.get_node("NativeInteractionArt/S01") as Sprite2D
	_check(s0 != null and s1 != null and s0.texture == s1.texture and s0.texture.get_size() == Vector2(191, 237)
		and FileAccess.get_sha256(PNG) == PNG_SHA, "both portrait layers use the byte-verified retail texture")
	var before := state.fingerprint()
	if not await _tap("Hand_0"):
		_finish()
		return
	_check(swords.visible and not violet.visible and not red.visible and state.fingerprint() == before,
		"preview displays swords, not committed masks")
	if not await _tap("Seat_1"):
		_finish()
		return
	_check(not violet.visible and not red.visible and state.fingerprint() == before,
		"picking the legal target alone does not show committed masks")
	if not await _tap("ConfirmAction"):
		_finish()
		return
	var announced: Array = _session.current_view().events.filter(func(e: Dictionary) -> bool:
		return e.kind == "use" and e.actor == 0 and e.target == 1 and e.card == "sha")
	var committed := state.fingerprint()
	_check(announced.size() == 1 and not announced[0].virtual and announced[0].shown.id == 0
		and committed != before, "ordinary physical Slash accepted exactly once")
	_check(violet.visible and violet.player.is_playing() and red.visible
		and not wrong_red.visible and not wrong_violet.visible and not swords.visible,
		"only actor is violet and only receiver is red")
	var native := violet.player.get_animation(&"native")
	_check(native != null and is_equal_approx(native.length, 61.0 / 60.0)
		and is_equal_approx(native.step, 1.0 / 60.0) and native.loop_mode == Animation.LOOP_LINEAR,
		"native inclusive 0–60 tick portrait loop at 60Hz",
		{"ticks": 61, "duration": native.length, "step": native.step})
	var start := s0.transform
	var initial_alpha := s1.modulate.a
	await create_timer(0.21).timeout
	_check(violet.visible and not s0.transform.is_equal_approx(start)
		and not is_equal_approx(s1.modulate.a, initial_alpha) and state.fingerprint() == committed,
		"both decoded pose and opacity advance without advancing game rules", {
		"seconds": violet.player.current_animation_position, "alpha_at_start": initial_alpha, "alpha": s1.modulate.a})
	await _capture("01-physical-slash-source-and-target.png")
	prefs.choose_motion("off")
	root.size = Vector2i(1600, 720)
	await _frames()
	var still := violet.player.current_animation_position
	await create_timer(0.14).timeout
	_check(violet.visible and red.visible and not violet.player.is_playing()
		and is_equal_approx(still, 20.1 / 60.0) and is_equal_approx(still, violet.player.current_animation_position),
		"motion off retains the native still mask at a different viewport aspect",
		{"tick": still * 60.0})
	await _capture("02-motion-off-source-mask-wide.png")
	_app._table.set_settings_open(true)
	await _frames()
	_check(not violet.visible and not violet.player.is_playing() and not red.visible,
		"settings hide both visual cues")
	_app._table.set_settings_open(false)
	_session.set_fast(true)
	await _frames()
	_check(not violet.visible and not red.visible and state.fingerprint() == committed and state.audit_zones().is_empty(),
		"fast mode leaves historical masks off without affecting gameplay")
	_session.set_fast(false)
	if not _finish_response(state):
		_finish()
		return
	if not await _tap("Hand_1") or not await _tap("ConfirmAction"):
		_finish()
		return
	var self_uses: Array = _session.current_view().events.filter(func(e: Dictionary) -> bool:
		return e.kind == "use" and e.actor == 0 and e.target == 0 and e.card == "jiu")
	_check(self_uses.size() == 1 and not self_uses[0].virtual and self_uses[0].shown.id == 1,
		"accepted ordinary Wine publicly targets its own actor")
	_check(wrong_red.visible and not violet.visible and not red.visible and not wrong_violet.visible,
		"TARGET replaces SOURCE on the same avatar and clears the previous receiver")
	await _capture("03-self-wine-target-mask-only.png")
	await create_timer(1.10).timeout
	_check(not violet.visible and not wrong_red.visible and not red.visible and not wrong_violet.visible,
		"finite presentation hold expires after the card leaves ordering")
	_finish()


func _finish_response(state: Session.Kernel) -> bool:
	for i in 16:
		var seat := state.waiting_seat()
		var waiting: Dictionary = state.view_for(seat).decision
		if seat == 0 and waiting.get("kind") == "play":
			_session._publish()
			return true
		var options: Array = waiting.get("options", [])
		var choices := options.filter(func(op: Dictionary) -> bool: return op.action == "pass")
		if choices.is_empty() or not state.submit(seat, waiting.request_id, waiting.revision, choices[0].id).ok:
			return _check(false, "fixture safely passes outstanding response", {"seat": seat, "kind": waiting.get("kind")})
	return _check(false, "fixture returns to local play")


func _finish() -> void:
	var errors := _checks.filter(func(item: Dictionary) -> bool: return not item.ok).size()
	var file := FileAccess.open(_out.path_join("source-mask-live.json"), FileAccess.WRITE)
	if file == null:
		printerr("Cannot write source-mask live receipt")
		quit(2)
		return
	file.store_string(JSON.stringify({"renderer": DisplayServer.get_name(), "seed": 278,
		"checks": _checks, "errors": errors}, "  ") + "\n")
	file.close()
	if _session != null:
		_session.stop()
	print("PC_SOURCE_MASK_LIVE checks=%d failures=%d" % [_checks.size(), errors])
	quit(1 if errors else 0)
