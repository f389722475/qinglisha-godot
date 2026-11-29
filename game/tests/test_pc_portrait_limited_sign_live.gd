extends SceneTree
## Public, already-authoritative 863 sign in the production Army8 table.
const Scene := preload("res://presentation/original_pc/front/demo_match.tscn")
const App := preload("res://presentation/original_pc/front/demo_match.gd")
const Seat := preload("res://presentation/original_pc/table/seat.gd")
const Sign := preload("res://presentation/original_pc/table/portrait_spell_sign.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const Session := preload("res://application/match_session.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Ai := preload("res://rules/identity_ai.gd")
const RONG := "zhi_rongbei"
const ID := 863
const ART_SHA := "fd9c8d1d22902f118b438d794b7d1ae41c1c1c41b2a0ef03c9a2b6b415b0ff96"
const XIONG_ART_SHA := "84fa2cf9cd908de3e354f1ae9db142be7d8ddce7b46f538aa99a40e6d34b9c11"
const BASE := Vector2i(1334, 750)
const WIDE := Vector2i(1600, 720)

var _app: App
var _session: Session
var _sim: Session.Kernel
var _out := ""
var _checks: Array[Dictionary] = []
var _screens: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out)
			and DirAccess.get_files_at(_out).is_empty(), "fresh isolated Windows output"):
		quit(2)
		return
	var prefs := Prefs.live()
	prefs.choose_aspect("auto")
	prefs.choose_motion("off")
	for bus in ["music", "voice", "effects"]:
		prefs.choose_audio_level(bus, 0)
	root.size = BASE
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_app._rule_mode = Army.EIGHT
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_view: Dictionary) -> void: _session._timer.stop.call_deferred())
	if await _own() and await _other():
		var fallback := Sign.new()
		fallback.setup(999999) # Component-only fallback, not a synthetic battle state.
		fallback.present(true, Vector2(187, 45))
		_check(fallback.visible and fallback.texture.resource_path == Sign.FALLBACK
			and fallback.get_node("Used").visible, "isolated missing-specific-art fallback uses the real generic limited frame")
		fallback.free()
	await _finish()


func _fixture(holder: int) -> bool:
	var ids := [565, 914, 5, 7, 9, 11, 13, 16] if holder == 0 else [914, 565, 5, 7, 9, 11, 13, 16]
	var heroes := ids.map(func(n: int) -> String: return Heroes.key(n))
	var deck: Array = []
	# Identical legal prints, but identifiable physical cards of distinct IDs.
	var cards := [["club", 1, "zhuge"], ["club", 12, "tiesuo"], ["heart", 2, "huogong"], ["spade", 5, "sha"]]
	for i in 96:
		deck.append(cards[i % cards.size()])
	_sim = Session.Kernel.new()
	if not _check(_sim.start_military_hero_batch(278, heroes[0], Army.EIGHT,
			{"heroes": heroes, "roles": Army.roles(Army.EIGHT), "deck": deck},
			Heroes.REVISION_B5_V1), "start actual seeded Army8 kernel"):
		return false
	if holder == 1:
		if not _check(_seek(0, "pc_native_shi_zhouyu_choice"), "own passive skill reaches the existing preparation branch"):
			return false
		var d: Dictionary = _sim.view_for(0).decision
		var branch: Dictionary = {}
		for option: Dictionary in d.get("options", []):
			if option.action == "pick_branch" and int(option.get("branch", -1)) == 1:
				branch = option
				break
		if not _check(d.get("stage") == "xiong_branch" and not branch.is_empty()
				and _sim.submit(0, d.request_id, d.revision, branch.id).ok,
				"real passive 1646 branch is spent before rendering the next player"):
			return false
	if not _check(_seek(holder, "play"), "holder reaches real play"):
		return false
	_app._new_table()
	_session._begin_live(_sim, Army.EIGHT)
	await _frames()
	return true


func _own() -> bool:
	if not await _fixture(0):
		return false
	var seat := _seat(0)
	var mark := _sign(0)
	var existing := _seat(1)._xiongzi_sign
	if not _check(mark != null and _layout(seat, mark, false) and _only_863_on(0)
			and _xiongzi(existing, 1) and _view().players[0].get("rongbei_spent") == false,
			"own ready sign at native portrait right/top with existing independent 1646 on the other player"):
		return false
	var before := await _photo(mark, "01-own-ready.png")
	if not _check(before.samples >= 8 and before.colored > before.gray, "own original ready art has color in viewport", before):
		return false
	var guard := _sim.fingerprint()
	var rows: Array = _view().players[0].native_skill_buttons
	var button_index := -1
	for i in rows.size():
		if int(rows[i].spell) == ID:
			button_index = i
	if not _check(button_index >= 0, "lookup own actual 863 control by native id"):
		return false
	var button := _button("NativeSkill%d" % button_index)
	if not await _tap(button):
		return false
	if not _check(_app._table._skill_input.key == RONG and _sim.fingerprint() == guard
			and _layout(seat, mark, false), "arming the existing target selector does not spend the sign"):
		return false
	if not await _tap(_button("SkillCancel")):
		return false
	if not _check(_sim.fingerprint() == guard and mark == _sign(0) and _layout(seat, mark, false),
			"cancel returns to the same gold record without a committed use"):
		return false
	if not await _tap(button) or not await _tap(_seat(2).face_hit) or not await _tap(_button("ConfirmAction")):
		return false
	if not _check(_view().players[0].get("rongbei_spent") == true and _sim.fingerprint() != guard
			and mark == _sign(0) and _layout(seat, mark, true) and _xiongzi(existing, 1)
			and _only_863_on(0), "accepted pointer command changes only the active holder to gray plus used cross"):
		return false
	var color := await _photo(mark, "02-own-spent.png")
	if not _check(color.samples >= 8 and color.gray > color.colored * 4, "own spent art visibly desaturates underneath independent cross", color):
		return false
	var used_id := mark.get_instance_id()
	_session._publish()
	root.size = WIDE
	await _frames()
	if not _check(_sign(0).get_instance_id() == used_id and _layout(seat, mark, true)
			and _xiongzi(existing, 1) and _sim.audit_zones().is_empty(),
			"same snapshot and wider window preserve one spent sign and the untouched 雄姿"):
		return false
	await _photo(mark, "03-own-spent-1600x720.png")
	return true


func _other() -> bool:
	root.size = BASE
	if not await _fixture(1):
		return false
	var seat := _seat(1)
	var mark := _sign(1)
	var own := _seat(0)._xiongzi_sign
	if not _check(mark != null and _layout(seat, mark, false) and _only_863_on(1) and _xiongzi(own, 0, true)
			and _view().decision.is_empty() and _view().players[1].role.is_empty()
			and not _view().players[1].has("native_skill_buttons"),
			"remote ready sign uses the public boolean, not the other player's private actions or role"):
		return false
	var color := await _photo(mark, "04-other-ready.png")
	if not _check(color.samples >= 8 and color.colored > color.gray, "remote original ready art is colored", color):
		return false
	var req: Dictionary = _sim.view_for(1).decision
	var offer: Dictionary = {}
	for o: Dictionary in req.get("options", []):
		if o.get("skill") == RONG and int(o.target) == 2:
			offer = o
			break
	if not _check(not offer.is_empty() and _sim.submit(1, req.request_id, req.revision, offer.id).ok,
			"another seat submits the actually offered play without fabricating public presentation"):
		return false
	_session._publish()
	await _frames()
	if not _check(_view().players[1].rongbei_spent == true and _view().players[1].role.is_empty()
			and not _view().players[1].has("native_skill_buttons") and _layout(seat, mark, true)
			and _xiongzi(own, 0, true) and _only_863_on(1), "remote spent sign updates with no private fields; own 1646 unchanged"):
		return false
	root.size = WIDE
	await _frames()
	var after := await _photo(mark, "05-other-spent-1600x720.png")
	return _check(after.samples >= 8 and after.gray > after.colored * 4 and _layout(seat, mark, true)
		and _sim.audit_zones().is_empty(), "remote spent art desaturates in the widened real window", after)


func _view() -> Dictionary:
	return _session.current_view()


func _seat(index_at: int) -> Seat:
	return _app._table._layout_seats[index_at] as Seat


func _sign(index_at: int) -> Sign:
	return _seat(index_at)._origin.get_node_or_null("SourceLimitedSpellSign_863") as Sign


func _only_863_on(holder: int) -> bool:
	for i in 8:
		var all := _seat(i)._origin.get_children().filter(func(n: Node) -> bool: return n is Sign and n.visible)
		if all.size() != (1 if i == holder else 0):
			return false
	return true


func _xiongzi(existing: Sprite2D, at: int, used := false) -> bool:
	return existing != null and is_instance_valid(existing) and existing.is_visible_in_tree() \
		and existing == _seat(at)._xiongzi_sign and existing.name == "SourceXiongZiSign" \
		and FileAccess.get_sha256(existing.texture.resource_path) == XIONG_ART_SHA \
		and existing.get_node("SourceXiongZiUsed").visible == used \
		and existing.material.get_shader_parameter("defeated") == used


func _layout(seat: Seat, mark: Sign, spent: bool) -> bool:
	if mark == null or not mark.is_visible_in_tree() or mark.texture == null:
		return false
	var cross := mark.get_node("Used") as Sprite2D
	var view_rect := root.get_stretch_transform() * mark.get_global_transform() * mark.get_rect()
	return mark.get_parent() == seat._origin \
		and mark.position == Vector2(seat.native_frame_rect().size.x + 12.0 - 55.0, 45.0) \
		and Rect2(Vector2.ZERO, Vector2(root.size)).grow(1).encloses(view_rect) \
		and mark.texture.get_size() == Vector2(55, 34) \
		and FileAccess.get_sha256(mark.texture.resource_path) == ART_SHA \
		and bool(mark.material.get_shader_parameter("defeated")) == spent \
		and cross.visible == spent and cross.position == Vector2.ZERO and cross.material == null


func _photo(mark: Sign, entry: String) -> Dictionary:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if _check(frame.get_size() == root.size and frame.save_png(_out.path_join(entry)) == OK, "capture " + entry):
		_screens.append(entry)
	var source := mark.texture.get_image()
	var cross: Sprite2D = mark.get_node("Used")
	var cross_image := cross.texture.get_image()
	var basis := root.get_stretch_transform() * mark.get_global_transform()
	var visited := {}
	var colored := 0
	var gray := 0
	for y in range(1, 33):
		for x in range(1, 54):
			var pixel := source.get_pixel(x, y)
			if pixel.a < 0.99 or pixel.s < 0.25 or cross_image.get_pixel(x, y).a > 0.03:
				continue
			if source.get_pixel(x + 1, y).a < 0.90 or source.get_pixel(x - 1, y).a < 0.90 \
					or source.get_pixel(x, y + 1).a < 0.90 or source.get_pixel(x, y - 1).a < 0.90:
				continue
			var xy := Vector2i(basis * Vector2(x + 0.5, y + 0.5))
			if not Rect2i(Vector2i.ZERO, frame.get_size()).has_point(xy) or visited.has(xy):
				continue
			visited[xy] = true
			var c := frame.get_pixelv(xy)
			var s := maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
			colored += int(s > 0.13)
			gray += int(s < 0.055)
	return {"samples": visited.size(), "colored": colored, "gray": gray, "viewport": str(root.size)}


func _seek(seat: int, kind: String) -> bool:
	for i in 180:
		var peer := _sim.waiting_seat()
		if peer < 0:
			return false
		var view := _sim.view_for(peer)
		var d: Dictionary = view.decision
		if peer == seat and d.get("kind") == kind:
			return true
		var op: Dictionary = {}
		for choice: Dictionary in d.get("options", []):
			if choice.action in ["pass", "end"]:
				op = choice
				break
		if op.is_empty():
			op = Ai.pick(view)
		if op.is_empty() or not _sim.submit(peer, d.request_id, d.revision, op.id).ok:
			return false
	return false


func _button(key: String) -> BaseButton:
	return _app.find_child(key, true, false) as BaseButton


func _tap(at: Control) -> bool:
	if not _check(at != null and at.is_visible_in_tree(), "actual pointer target " + String(at.name) if at != null else "actual pointer target"):
		return false
	var p := at.get_global_transform_with_canvas() * (at.size * 0.5)
	var cursor := InputEventMouseMotion.new()
	cursor.position = p
	cursor.global_position = p
	root.push_input(cursor, true)
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = p
		click.global_position = p
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		click.pressed = pressed
		root.push_input(click, true)
	await _frames()
	return true


func _frames() -> void:
	for i in 4:
		await process_frame


func _check(ok: bool, label: String, extra: Dictionary = {}) -> bool:
	_checks.append({"check": label, "ok": ok, "evidence": extra})
	if not ok:
		printerr("PC_LIMITED_SIGN_FAIL ", label, " ", extra)
	return ok


func _finish() -> void:
	var errors := _checks.filter(func(c: Dictionary) -> bool: return not c.ok).size()
	var f := FileAccess.open(_out.path_join("portrait-limit-live.json"), FileAccess.WRITE)
	if f == null:
		quit(2)
		return
	f.store_string(JSON.stringify({"checks": _checks, "errors": errors, "screens": _screens,
		"renderer": RenderingServer.get_current_rendering_method(), "host": DisplayServer.get_name()}, "  ") + "\n")
	f.close()
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	await _frames()
	print("PC_LIMITED_SIGN_LIVE checks=%d failures=%d" % [_checks.size(), errors])
	quit(int(errors != 0))
