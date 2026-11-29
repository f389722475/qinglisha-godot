extends "res://tests/test_original_pc_fire_attack_live.gd"
## Same natural v11 shuffled match; only the public input/renderer paths.
## The original Fire Attack test can still be used independently.

const Clip := preload("res://presentation/original_pc/table/interaction_clip.gd")
const Board := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const ULTRAWIDE := Vector2i(1600, 720)
var _capture_pixels := {}


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and "--seed=135" in args
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"Windows renderer, isolated profile and fresh landscape captures"):
		return
	root.size = WIDE
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.fire_attack_replay_path = _out.path_join("identity-v11-live.json")
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_storage_errors.append)
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("effects", 80)
	Prefs.live().choose_identity_opening_redraw("disabled")
	_app._open_menu("options", "display")
	await _settle()
	var opening_setting := _button("SourceOpeningEffect") as OptionButton
	if not _ok(opening_setting != null and opening_setting.get_item_count() == 4,
			"source table exposes the four opening styles under Display"):
		return
	opening_setting.select(3)
	opening_setting.item_selected.emit(3)
	if not _ok(Prefs.live().opening_effect == "axes", "changing the option saves the local axes style"):
		return
	_app._close_settings()
	await _settle()
	if not _ok([Clip.opening_style("auto", 0, 0), Clip.opening_style("auto", 5, 0),
			Clip.opening_style("auto", 8, 3), Clip.opening_style("auto", 9, 0),
			Clip.opening_style("standard", 9, 1), Clip.opening_style("blades", 9, 1)] == [1, 2, 3, 3, 1, 2],
			"native route thresholds and explicit offline visual overrides"):
		return
	if not await _enter() or not await _opening_once() or not await _interact():
		return
	if not _ok(_storage_errors.is_empty(), "no storage error in isolated local match"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	var deadline := Time.get_ticks_msec() + 3000
	while Loads.live().is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _settle()
	var file := FileAccess.open(_out.path_join("interaction-live.json"), FileAccess.WRITE)
	if not _ok(file != null and not Loads.live().is_processing(), "write Windows evidence"):
		return
	file.store_string(JSON.stringify({
		"status": "PASS", "seed": SEED, "assertions": _checks, "screens": _frames,
		"capture_pixels": _capture_pixels, "engine": Engine.get_version_info().string,
		"renderer": RenderingServer.get_current_rendering_method(),
	}, "  ", true, true) + "\n")
	file.close()
	print("PC_INTERACTION_LIVE PASS: %d assertions, %d captures" % [_checks, _frames.size()])
	quit()


func _opening_once() -> bool:
	var opening: Clip = _table.get_node_or_null("SourceOpening") as Clip
	var impact := _app.find_child("ImpactFx", true, false) as AudioStreamPlayer
	if not _ok(opening != null and opening.visible and opening.player.is_playing()
			and opening.get_meta("opening_style") == 3
			and is_equal_approx(opening.player.current_animation_length, 111.0 / 60.0)
			and opening.position.is_equal_approx(_table.size * 0.5)
			and impact.stream != null and impact.stream.resource_path.ends_with("/interaction/fight.mp3")
			and not _view().players[0].has("officiallevel"),
			"the real match starts a single 111-tick native double-axe board animation with native Fight sound, no fake rank"):
		return false
	var blade := opening.get_node("NativeInteractionArt/S02") as Sprite2D
	var early := blade.transform
	var revision := int(_view().revision)
	var deadline := Time.get_ticks_msec() + 3300
	while is_instance_valid(opening) and opening.player.current_animation_position < 0.58 and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _ok(is_instance_valid(opening) and not blade.transform.is_equal_approx(early),
			"native blade basis moved while the public request stayed live"):
		return false
	if not await _capture("00-opening-double-axes.png"):
		return false
	while is_instance_valid(opening) and Time.get_ticks_msec() < deadline:
		await process_frame
	if not _ok(not is_instance_valid(opening) and _view().revision == revision,
			"one-shot removes its node without submitting, timing out, or repeating"):
		return false
	_table.apply_view(_view())
	return _ok(_table.get_node_or_null("SourceOpening") == null, "same-view repaint cannot replay the opening")


func _seat_cue(seat: int, name_at: String) -> Clip:
	return _button("Seat_%d" % seat).get_node_or_null("PanelArt/FrameOrigin/" + name_at) as Clip


func _interact() -> bool:
	if not _remote(3, "use", 96, 0):
		return false
	var red := _seat_cue(0, "SourceUseTarget")
	var piece := red.get_node("NativeInteractionArt/S00") as Sprite2D
	var first := piece.transform
	await create_timer(0.22).timeout
	if not _ok(red.visible and red.player.is_playing() and not first.is_equal_approx(piece.transform)
			and not _seat_cue(1, "SourceUseTarget").visible
			and not _seat_cue(0, "SourceTargetSwords").visible and _view().decision.kind == "fire_show",
			"real public declaration pulses red only on its target, no swords when merely responding"):
		return false
	if not await _capture("01-fire-declaration-red-mask.png"):
		return false
	if not await _tap("Hand_57") or not await _tap("ConfirmAction") or not _remote(3, "discard", 76) or not _remote_end(3):
		return false
	# Wait for the earlier attack artwork to clear; captures should isolate
	# the specific UI component whose behavior was asserted.
	await create_timer(1.5).timeout
	var prompt: Label = _table._prompt
	var face := prompt.get_theme_font("font") as FontVariation
	var caption := _button("SkillCaption")
	if not _ok(prompt.text == "出牌阶段，请选择1张卡牌" and face != null and face.base_font == Board.FONT
			and face.spacing_glyph == -3 and prompt.get_theme_color("font_color") == Board.INK
			and caption.text == "咆哮" and caption.caption_texture != null
			and caption.caption_texture.resource_path.ends_with("/interaction/skill-34.png"),
			"native OperateTip string/face/spacing and pinned 34.png skill bitmap in the live HUD"):
		return false
	if not await _capture("02-skill-and-hand-prompt.png"):
		return false
	Prefs.live().choose_aspect("20:9")
	root.size = ULTRAWIDE
	await _settle()
	if not await _tap("Hand_98"):
		return false
	var sword := _seat_cue(1, "SourceTargetSwords")
	var spark := sword.get_node("NativeInteractionArt/S00") as Sprite2D
	var texture := spark.texture
	if not _ok(sword.visible and sword.player.is_playing() and _seat_cue(0, "SourceTargetSwords").visible
			and not _seat_cue(1, "SourceUseTarget").visible and prompt.text.begins_with("选择1名有手牌")
			and not _pixels(prompt).intersects(_pixels(_table._scroll)) and _button("ConfirmAction").disabled,
			"legal Fire Attack seats (including self) carry gold swords, no premature red and no prompt overlap"):
		return false
	await create_timer(0.21).timeout
	if not _ok(spark.texture != texture, "swords advance through the texture keys in the real renderer"):
		return false
	if not await _capture("03-selectable-swords-20x9.png"):
		return false
	Prefs.live().choose_motion("off")
	var still := spark.texture
	await _settle()
	if not _ok(sword.visible and not sword.player.is_playing() and spark.texture == still
			and still.resource_path.ends_with("kegongjiwujiang_00003.png"),
			"motion-off keeps the original still sword glyph without a hidden loop"):
		return false
	Prefs.live().choose_motion("full")
	if not await _tap("Seat_1"):
		return false
	var picked := _button("Seat_1").get_node("PanelArt/FrameOrigin/NativeSeatFlames/PickedFlame") as AnimatedSprite2D
	if not _ok(picked.is_playing() and not sword.visible and not sword.player.is_playing()
			and not _seat_cue(1, "SourceUseTarget").visible,
			"click replaces the eligible cue with the separate selected frame, still no public mask"):
		return false
	if not await _tap("ClearSelection"):
		return false
	if not _ok(not sword.visible and not picked.is_playing() and not sword.player.is_playing(),
			"cancel clears all pre-confirm visual state"):
		return false
	for key in ["Hand_98", "Seat_1", "ConfirmAction"]:
		if not await _tap(key):
			return false
	return _ok(_seat_cue(1, "SourceUseTarget").visible and not _seat_cue(0, "SourceUseTarget").visible
			and not sword.visible and _view().public_ordering_ids.has(98),
			"actual confirmed Fire Attack moves its material to the public lane and marks only the announced target")



func _capture(name_at: String) -> bool:
	if not await super._capture(name_at):
		return false
	_capture_pixels[name_at] = [root.size.x, root.size.y]
	return _ok(root.size.x > root.size.y, "landscape snapshot " + name_at)
