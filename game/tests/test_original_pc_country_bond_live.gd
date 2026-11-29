extends "res://tests/test_original_pc_country_practice_live.gd"
## Real picker input, plus separate deterministic frames to compare with Cocos.

const Picker := preload("res://presentation/original_pc/country/country_picker.gd")
const BASE := Vector2i(1334, 750)
const MATTE := Color(24.0 / 255, 22.0 / 255, 19.0 / 255)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args
			and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(), "fresh Windows run"):
		return
	if "--native-comparison" in args:
		await _reference_frames()
		return
	if not _ok("--seed=19" in args, "seed for the real room"):
		return
	Prefs.live().choose_aspect("20:9")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	root.size = WIDER
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.country_replay_root = _out
	_session.changed.connect(func(_next: Dictionary) -> void: _session._timer.stop.call_deferred())
	for key in ["OfflineMode", Country.ID, "ModeStart"]:
		if not await _tap(key):
			return
	var deadline := Time.get_ticks_msec() + 5600
	while _app._page != "picker" and Time.get_ticks_msec() < deadline:
		await process_frame
	var picker := _app.find_child("CountryPicker", true, false) as Picker
	if not _ok(picker != null and picker._bond_fx == null and _view().is_empty(), "real country picker, no loaded bond at entry"):
		return
	_choose_recipe(picker, Country.STANDARD)
	await _settle()
	if not await _choose(picker, "gz_32046"):
		return
	if not _ok(picker._start.disabled and picker._bond_fx == null, "not on the single general"):
		return
	if not await _choose(picker, "gz_32049"):
		return
	if not _ok(not picker._start.disabled and picker._bond_fx == null and not picker._status.text.contains("珠联璧合"),
			"legal but unrelated pair has no effect"):
		return
	if not await _choose(picker, "gz_32047"):
		return
	var fx := picker._bond_fx
	if not _ok(fx != null and fx.visible and fx.clip == &"bond" and picker._status.text.contains("珠联璧合"),
			"substituting a legal deputy completes the authored pair"):
		return
	if not await _wait_tick(fx, 10) or not await _capture("01-authored-picker-bond.png"):
		return
	var t := fx._player.current_animation_position
	root.size = Vector2i(1024,768)
	Prefs.live().choose_aspect("4:3")
	for i in 2:
		await process_frame
	if not _ok(fx.visible and fx.position.is_equal_approx(picker.size * 0.5)
			and fx.scale.is_equal_approx(Vector2.ONE * minf(picker.size.x / 1334.0, picker.size.y / 750.0))
			and fx._player.current_animation_position >= t, "resizes in place without restarting the clock"):
		return
	if not await _capture("02-bond-landscape-4x3.png"):
		return
	deadline = Time.get_ticks_msec() + 1500
	while fx.visible and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _ok(not fx.visible and not fx._player.is_playing() and _view().is_empty(),
			"native terminal tick ends once; it cannot open the room"):
		return
	if not await _tap("CountryReverse") or not _ok(not fx.visible and picker._main == "gz_32047",
			"swap the selected pair without replaying the effect"):
		return
	if not await _choose(picker, "gz_32046") or not await _choose(picker, "gz_32046"):
		return
	if not _ok(fx.visible and picker._vice == "gz_32046", "reselect in reverse order starts the same clip"):
		return
	if not await _tap("CountryClearPair") or not _ok(not fx.visible and picker._start.disabled, "clear passes pointer input and stops playback"):
		return
	Prefs.live().choose_motion("reduced")
	if not await _choose(picker, "gz_32047") or not await _choose(picker, "gz_32046"):
		return
	if not _ok(not fx.visible and picker._status.text.contains("珠联璧合") and not picker._start.disabled,
			"reduced motion keeps pair text and controls without overlay"):
		return
	Prefs.live().choose_motion("full")
	if not _ok(not fx.visible, "enabling motion does not replay a stale pair"):
		return
	if not await _choose(picker, "gz_32046") or not await _choose(picker, "gz_32046"):
		return
	_choose_recipe(picker, Country.CLASSIC)
	if not _ok(not fx.visible and picker._start.disabled and picker._ruleset == Country.CLASSIC,
			"changing rules immediately clears the standard chooser overlay"):
		return
	_choose_recipe(picker, Country.STANDARD)
	if not await _choose(picker, "gz_32046") or not await _choose(picker, "gz_32047"):
		return
	Prefs.live().choose_motion("off")
	if not _ok(not fx.visible, "disabling motion clears live playback"):
		return
	if not await _choose(picker,"gz_32047"):
		return
	Prefs.live().choose_motion("full")
	if not await _choose(picker,"gz_32047") or not _ok(fx.visible, "clip before committing a valid pair"):
		return
	if not await _tap("CountryStart"):
		return
	deadline = Time.get_ticks_msec() + 4500
	while _view().is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	var v := _view()
	if not _ok(not v.is_empty() and v.country_ruleset == Country.STANDARD and v.players[0].gz_main == "gz_32046"
			and v.players[0].gz_vice == "gz_32047" and (not is_instance_valid(fx) or not fx.is_inside_tree())
			and _app._table._country_marks._owners.is_empty(), "one real request starts the room and the selection FX never leaks into it"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	deadline = Time.get_ticks_msec() + 4500
	while Loads.live().is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _settle()
	_end_proof(false)


func _choose_recipe(picker: Picker, flavor: String) -> void:
	var i := Country.OPTIONS.keys().find(flavor)
	picker._rules.select(i)
	picker._rules.item_selected.emit(i)


func _wait_tick(fx: Picker.OneShot, tick: int) -> bool:
	var end := Time.get_ticks_msec() + 1250
	while fx.visible and fx._player.current_animation_position < tick / 60.0 and Time.get_ticks_msec() < end:
		await process_frame
	return _ok(fx.visible and fx._player.current_animation_position >= tick / 60.0, "sample original motion")


func _reference_frames() -> void:
	root.unresizable = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = BASE
	var ground := ColorRect.new()
	ground.size = BASE
	ground.color = MATTE
	root.add_child(ground)
	var art := load(Picker.BOND_SCENE) as PackedScene
	if not _ok(art != null, "derived native clip loads"):
		return
	var fx := art.instantiate() as Picker.OneShot
	ground.add_child(fx)
	if not _ok(fx.place_at(Vector2(BASE) * 0.5, BASE) and is_equal_approx(fx._player.get_animation(fx.clip).length, 0.75)
			and fx.get_node("particles1").get_child_count() == 6 and fx.get_node("particles2").get_child_count() == 6,
			"two nested timelines inside the 0.75-second native scene"):
		return
	await _settle()
	for i in range(46):
		fx.show_frame(i)
		if not await _capture("godot-f%02d.png" % i):
			return
	_end_proof(true)


func _end_proof(fixture: bool) -> void:
	var f := FileAccess.open(_out.path_join("country-picker-bond-live.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"status":"PASS", "fixture_notice":fixture, "checks":_checks, "captures":_frames,
		"landscapes":_capture_sizes, "renderer":RenderingServer.get_current_rendering_method()}, "  ", true, true) + "\n")
	f.close()
	print("PC_COUNTRY_PICKER_BOND PASS %s %d checks" % ["renderer" if fixture else "choice", _checks])
	quit()
