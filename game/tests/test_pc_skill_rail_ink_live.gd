extends SceneTree
## Real Army8 rail state: type, arm, restricted by the existing rule, recover next turn.
const App := preload("res://presentation/original_pc/front/demo_match.gd")
const Scene := preload("res://presentation/original_pc/front/demo_match.tscn")
const Army := preload("res://content/pc_military_identity.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const Session := preload("res://application/match_session.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Skill := preload("res://presentation/original_pc/hud/skill_button.gd")
const Ai := preload("res://rules/identity_ai.gd")
const BASE := Vector2i(1334, 750)
const WIDE := Vector2i(1600, 720)
const DECLARE := "pc_native_mou_fanjian_declare"

var _app: App
var _session: Session
var _sim: Session.Kernel
var _out := ""
var _checks: Array[Dictionary] = []
var _captures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ck(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out)
			and DirAccess.get_files_at(_out).is_empty(), "Windows live and fresh evidence directory"):
		quit(2)
		return
	root.size = BASE
	var prefs := Prefs.live()
	prefs.choose_aspect("auto")
	prefs.choose_motion("off")
	for bus in ["music", "voice", "effects"]:
		prefs.choose_audio_level(bus, 0)
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_app._rule_mode = Army.EIGHT
	_app._new_table()
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_view: Dictionary) -> void: _session._timer.stop.call_deferred())
	if await _exercise_live():
		_ck(true, "completed live flow")
	_finish()


func _fixture() -> bool:
	_sim = Session.Kernel.new()
	_sim._military_form_revision = Session.Kernel.MOU_DECLARATION_RULES
	var ids := [662, 3, 5, 9, 13, 7, 11, 16]
	var heroes := ids.map(func(id: int) -> String: return Heroes.key(id))
	var deck: Array = [["club", 1, "zhuge"], ["heart", 7, "tao"], ["diamond", 7, "shan"], ["club", 2, "shan"]]
	deck.append_array(deck.duplicate())
	for i in 128:
		deck.append(["spade", 5, "sha"])
	if not _sim.start_military_hero_batch(278, heroes[0], Army.EIGHT, {
		"roles": Army.roles(Army.EIGHT), "heroes": heroes, "deck": deck,
		"hp": [2, 4, 4, 4, 4, 4, 4, 4]}, Heroes.REVISION_B5_V1):
		return false
	return _advance(0, -1)


func _exercise_live() -> bool:
	if not _ck(_fixture(), "Army8 existing hero fixture enters legal ordinary play without data or rule changes"):
		return false
	_session._begin_live(_sim, Army.EIGHT)
	await _frames()
	var active := _button("NativeSkill1") as Skill
	var passive := _button("NativeSkill0") as Skill
	if not _ck(active != null and passive != null and active.text == "反间" and passive.text == "英姿"
			and active.active_style and not passive.active_style and active.plate == &"skill_2"
			and active.caption_texture != null and not active.restricted
			and active.get_global_rect().get_center().y < passive.get_global_rect().get_center().y,
			"ordinary active rail above passive with original title/plate"):
		return false
	var original_fingerprint := _sim.fingerprint()
	var before := await _observe(active, "01-active-normal.png")
	if not _ck(before.samples >= 10 and before.colored > before.gray, "normal title is visibly colored", before):
		return false
	if not await _tap(active):
		return false
	if not _ck(active.chosen and active.plate == &"skill_3" and not active.restricted
			and _sim.fingerprint() == original_fingerprint, "short click arms selected art, not a command"):
		return false
	var selected := await _observe(active, "02-active-selected.png")
	if not _ck(selected.samples >= 10 and selected.colored > selected.gray, "selected title remains colored", selected):
		return false
	var seat: Control = _app._table._layout_seats[1].face_hit
	if not await _tap(seat) or not await _tap(_button("Hand_0")) or not await _tap(_button("ConfirmAction")):
		return false
	if not await _tap(_button("Suit_club")):
		return false
	if not _ck(_sim.waiting_seat() == 1 and active.plate == &"skill_1" and not active.restricted,
			"waiting for the opponent produces the ordinary unavailable plate, not the restriction"):
		return false
	var unavailable := await _observe(active, "03-ordinary-unavailable.png")
	if not _ck(unavailable.samples >= 10 and unavailable.colored > unavailable.gray,
			"unavailable title keeps its color while the opponent decides", unavailable):
		return false
	if not _ck(_submit_first("guess_same"), "actual receiver correctly guesses shown declaration"):
		return false
	_session._publish()
	await _frames()
	var own: Dictionary = _session.current_view()
	if not _ck(own.decision.get("kind") == "play" and not own.players[0].native_skill_buttons[1].enabled
			and _button("NativeSkill1") == active and active.restricted and not active.chosen and active.plate == &"skill_1"
			and _sim.waiting_seat() == 0,
			"restricted state uses same slot: disabled plate/locked title, not selected after authoritative command"):
		return false
	var support := await _observe(active, "04-active-restricted.png")
	# Sample the actual rendered glyph away from the center lock and drawn plate.
	if not _ck(support.samples >= 10 and support.gray > support.colored * 4 and support.gray >= support.samples / 2.0,
			"restricted title ink is gray in the rendered viewport", support):
		return false
	var lock_art := active.get_node_or_null("NativeSkillLock") as Sprite2D
	var ink := active.get_node_or_null("NativeSkillTitleInk") as Node2D
	if not _ck(lock_art != null and lock_art.visible and lock_art.material == null
			and lock_art.texture.resource_path.ends_with("/game_spellbtn_lock.png") and ink != null and ink.material != null
			and is_equal_approx(ink.scale.x, active.size.y / 80.0)
			and lock_art.position.is_equal_approx(active.size * 0.5 - Vector2(0, 7) * ink.scale.x),
			"native lock remains an independent image, a normally sized title alone is filtered"):
		return false
	var guard := _sim.fingerprint()
	if not await _tap(active):
		return false
	if not _ck(_sim.fingerprint() == guard and _app._table._skill_input.key.is_empty(),
			"clicking the restricted rail cannot cast the skill"):
		return false
	var turn := int(own.turn)
	if not _ck(_advance(0, turn), "normal turn advance returns to the existing next legal play"):
		return false
	_session._publish()
	root.size = WIDE
	await _frames()
	if not _ck(_button("NativeSkill1") == active and not active.restricted and active.plate == &"skill_2"
			and active.get_global_rect().get_center().y < passive.get_global_rect().get_center().y
			and _sim.audit_zones().is_empty(), "next turn reuses same rail, restores the skill and preserves layout on resize"):
		return false
	var again := await _observe(active, "05-active-recovered-1600x720.png")
	return _ck(again.samples >= 10 and again.colored > again.gray, "recovered title renders in original color again", again)


func _observe(button: Skill, filename: String) -> Dictionary:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if _ck(image.get_size() == root.size and image.save_png(_out.path_join(filename)) == OK, "capture " + filename):
		_captures.append(filename)
	var title := button.caption_texture.get_image()
	var bitmap_size := Vector2(title.get_size())
	var basis := root.get_stretch_transform() * button.get_global_transform()
	var factor := minf(button.size.x / 150.0, button.size.y / 80.0)
	var center := button.size * 0.5 - Vector2(0, 7.0 * factor)
	var label_factor := factor * (1.2 if button.chosen else 1.0)
	var lock_texture := load(Skill.HUD_PATH + "game_spellbtn_lock.png") as Texture2D
	var lock_pixels := lock_texture.get_image()
	var lock_size := Vector2(lock_pixels.get_size())
	var checked := 0
	var colored := 0
	var gray := 0
	var visited := {}
	for y in range(1, title.get_height() - 1):
		for x in range(1, title.get_width() - 1):
			var reference := title.get_pixel(x, y)
			if reference.a < 0.98 or reference.s < 0.25:
				continue
			# Avoid filtered transparent/glyph boundaries and the lock's painted pixels.
			if title.get_pixel(x + 1, y).a < 0.87 or title.get_pixel(x - 1, y).a < 0.87 \
					or title.get_pixel(x, y + 1).a < 0.87 or title.get_pixel(x, y - 1).a < 0.87:
				continue
			var local := center + (Vector2(x + 0.5, y + 0.5) - bitmap_size * 0.5) * label_factor
			var lock := Vector2i((local - center) / factor + lock_size * 0.5)
			if Rect2i(Vector2i.ZERO, lock_pixels.get_size()).has_point(lock) and lock_pixels.get_pixelv(lock).a > 0.03:
				continue
			var pixel := Vector2i(basis * local)
			if not Rect2i(Vector2i.ZERO, image.get_size()).has_point(pixel) or visited.has(pixel):
				continue
			visited[pixel] = true
			var c := image.get_pixelv(pixel)
			var chroma := maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
			checked += 1
			colored += int(chroma > 0.13)
			gray += int(chroma < 0.055)
	return {"samples": checked, "colored": colored, "gray": gray, "viewport": str(image.get_size())}


func _submit_first(action: String) -> bool:
	var actor := _sim.waiting_seat()
	if actor < 0:
		return false
	var d: Dictionary = _sim.view_for(actor).decision
	for op: Dictionary in d.get("options", []):
		if op.action == action:
			return _sim.submit(actor, d.request_id, d.revision, op.id).ok
	return false


func _advance(seat: int, after_turn: int) -> bool:
	for i in 250:
		var actor := _sim.waiting_seat()
		if actor < 0:
			return false
		var view := _sim.view_for(actor)
		var d: Dictionary = view.decision
		if d.kind == "play":
			if actor == seat and int(view.turn) > after_turn:
				return true
			if not _submit_first("end"):
				return false
		else:
			var option := Ai.pick(view)
			if option.is_empty() or not _sim.submit(actor, d.request_id, d.revision, option.id).ok:
				return false
	return false


func _button(key: String) -> BaseButton:
	return _app.find_child(key, true, false) as BaseButton


func _tap(control: Control) -> bool:
	if not _ck(control != null and control.is_visible_in_tree(), "real pointer target " + String(control.name) if control != null else "real pointer target"):
		return false
	var point := control.get_global_transform_with_canvas() * (control.size * 0.5)
	if String(control.name).begins_with("Hand_"):
		point.x = control.get_global_rect().position.x + 11.0
	var pointer := InputEventMouseMotion.new()
	pointer.position = point
	pointer.global_position = point
	root.push_input(pointer, true)
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		click.pressed = down
		click.position = point
		click.global_position = point
		root.push_input(click, true)
	await _frames()
	return true


func _frames() -> void:
	for i in 4:
		await process_frame


func _ck(value: bool, label: String, evidence: Dictionary = {}) -> bool:
	_checks.append({"ok": value, "check": label, "evidence": evidence})
	if not value:
		printerr("PC_SKILL_INK FAIL ", label, " ", evidence)
	return value


func _finish() -> void:
	var errors := _checks.filter(func(result: Dictionary) -> bool: return not result.ok).size()
	var f := FileAccess.open(_out.path_join("skill-rail-ink-live.json"), FileAccess.WRITE)
	if f == null:
		quit(2)
		return
	f.store_string(JSON.stringify({"checks": _checks, "errors": errors, "screens": _captures,
		"renderer": RenderingServer.get_current_rendering_method(), "windows": DisplayServer.get_name()}, "  ") + "\n")
	f.close()
	_session.stop()
	print("PC_SKILL_INK_LIVE checks=%d failures=%d" % [_checks.size(), errors])
	quit(1 if errors else 0)
