extends SceneTree
## Actual Windows DemoMatch / MatchSession from accepted Army8 commands to rendered table.

const App := preload("res://presentation/original_pc/front/demo_match.gd")
const Scene := preload("res://presentation/original_pc/front/demo_match.tscn")
const Army := preload("res://content/pc_military_identity.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const Session := preload("res://application/match_session.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Draw := preload("res://presentation/original_pc/hand/draw_motion.gd")
const BACK_RGBA := "adafb07c2a03c930920f89e71c3ebf5805f2d986d86380ea735556a1b1b533b7"
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")

var _app: App
var _session: Session
var _kernel: Session.Kernel
var _table: Control
var _batches: Array[Dictionary] = []
var _last_batch: Array[Dictionary] = []
var _checks: Array[Dictionary] = []
var _out := ""


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, title: String, evidence: Dictionary = {}) -> bool:
	_checks.append({"check": title, "ok": ok, "evidence": evidence})
	print("PC_DRAW ", "PASS " if ok else "FAIL ", title, " ", evidence)
	return ok


func _capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(_out.path_join(name + ".png")) == OK, "Windows frame " + name)


func _setup() -> bool:
	var deck: Array = []
	for i in 120: deck.append([["spade", "heart", "club", "diamond"][i % 4], 1 + i % 13, "sha"])
	var ids := [802, 3, 5, 10, 1, 4, 6, 12]
	var setup := {
		"heroes": ids.map(func(id: int) -> String: return Heroes.key(id)),
		"roles": ["zhu", "zhong", "fan", "nei", "fan", "fan", "zhong", "fan"],
		"deck": deck,
	}
	_kernel = Session.Kernel.new()
	return _kernel.start_military_hero_batch(278, Heroes.key(ids[0]), Army.EIGHT, setup, Heroes.REVISION_B5_V1)


func _progress() -> bool:
	var actor := _kernel.waiting_seat()
	if actor < 0: return false
	var decision: Dictionary = _kernel.view_for(actor).decision
	if decision.get("options", []).is_empty(): return false
	var option: Dictionary = decision.options[0]
	for op: Dictionary in decision.options:
		if op.action in ["pass", "end", "discard"]:
			option = op
			break
	if actor == 0:
		return _session.local_choice(decision.request_id, decision.revision, option.id)
	if not _kernel.submit(actor, decision.request_id, decision.revision, option.id).ok:
		return false
	_session._publish()
	return true


func _seek_draw(seat: int) -> Dictionary:
	for i in 130:
		_last_batch = []
		if not _progress(): break
		for d: Dictionary in Draw.ordinary_draws(_last_batch):
			if (d.actor == 0 if seat == 0 else d.actor != 0):
				return d
		# Let earlier remote holds retire before the next seat in the own-hand capture.
		if seat == 0 and not Draw.ordinary_draws(_last_batch).is_empty():
			await create_timer(1.75).timeout
		# Advance the real SceneTree and its deferred card layout between accepted commands.
		await process_frame
	return {}


func _test_remote(draw: Dictionary) -> void:
	if not _check(not draw.is_empty(), "real remote ordinary draw from session"):
		return
	var motion: Draw = _table._draw_motion
	var node_name := "RemoteDraw_%d" % int(draw.seq)
	var stage: Node2D = null if motion == null else motion.get_node_or_null(node_name)
	if not _check(stage != null and stage.visible, "remote layer started with published sequence", draw):
		return
	var unit: float = _table._ray_scale()
	var offset := Vector2(Draw.REMOTE_OFFSET * unit, 0)
	var from: Vector2 = _table.size * 0.5 + offset
	var to: Vector2 = _table._seat_origins()[draw.actor] + offset
	var duration := from.distance_to(to) / (Draw.REMOTE_SPEED * unit)
	_check(stage.position.is_equal_approx(from), "remote starts from offset desktop center",
		{"origin": str(from), "end": str(to), "seconds": duration})
	var backs_only := stage.get_child_count() == int(draw.amount)
	var rgba := ""
	for child: Node in stage.get_children():
		var texture := child.texture as AtlasTexture if child is Sprite2D else null
		if texture == null or texture.region.size != Tile.FACE:
			backs_only = false
			break
		var runtime := texture.atlas.get_image().get_region(Rect2i(texture.region))
		runtime.convert(Image.FORMAT_RGBA8)
		var png := Image.new()
		if png.load_png_from_buffer(FileAccess.get_file_as_bytes(texture.atlas.resource_path)) != OK:
			backs_only = false
			break
		var source := png.get_region(Rect2i(texture.region))
		source.convert(Image.FORMAT_RGBA8)
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(source.get_data())
		rgba = hash.finish().hex_encode()
		backs_only = backs_only and rgba == BACK_RGBA
		for y in source.get_height():
			for x in source.get_width():
				var exact := source.get_pixel(x, y)
				var painted := runtime.get_pixel(x, y)
				# fix_alpha_border only extrudes RGB at the faint alpha edge.
				if painted.a != exact.a or (exact.a >= 0.1 and painted != exact):
					backs_only = false
	if stage.get_child_count() > 1:
		backs_only = backs_only and is_equal_approx(stage.get_child(1).position.x - stage.get_child(0).position.x, 20.0 * unit)
	_check(backs_only, "remote only paints original card back and public count", {"source_rgba_sha256": rgba})
	var fingerprint := _kernel.fingerprint()
	_table.show_battle_events(_last_batch, false)
	_check(motion._runs.size() == 1 and _kernel.fingerprint() == fingerprint, "duplicate presentation batch is consumed without a rule mutation")
	await _capture("01-remote-flight")
	await create_timer(duration + 0.18).timeout
	if _check(is_instance_valid(stage), "remote stage remains during hold"):
		_check(stage.position.is_equal_approx(to) and is_equal_approx(stage.modulate.a, 1.0), "sine-out then full-bright at portrait offset")
		await _capture("02-remote-portrait-hold")
		await create_timer(0.30).timeout
		_check(is_instance_valid(stage) and stage.modulate.a > 0 and stage.modulate.a < 1, "hold then opacity decay")
		await create_timer(0.55).timeout
		_check(not is_instance_valid(stage) and motion._runs.is_empty(), "remote fade retires its layer")


func _test_own(draw: Dictionary) -> void:
	if not _check(not draw.is_empty(), "real local ordinary draw from session", draw):
		return
	var motion: Draw = _table._draw_motion
	var stage: Node2D = null if motion == null else motion._local
	if not _check(stage != null and stage.name == StringName("OwnDraw_%d" % int(draw.seq)), "local exact hand diff resolves visible slots"):
		return
	var muted := motion._muted_faces.keys()
	var authorized := {}
	for face: Dictionary in _session.current_view().hand: authorized["Hand_%d" % int(face.id)] = face
	_check(muted.size() == int(draw.amount) and stage.get_child_count() == muted.size(), "one paint per genuine own face")
	var origin: Vector2 = _table.size * 0.5
	var planes_ok := true
	var first_muted := true
	for actor: Node2D in stage.get_children():
		var visual := actor.get_child(0) as Tile
		planes_ok = planes_ok and visual != null and visual.mouse_filter == Control.MOUSE_FILTER_IGNORE
		planes_ok = planes_ok and (actor.position + Tile.FACE * actor.scale * 0.5).is_equal_approx(origin)
	for live: Tile in muted:
		first_muted = first_muted and authorized.has(String(live.name)) and is_zero_approx(live.modulate.a) and live.is_visible_in_tree()
	_check(planes_ok and first_muted, "local fly starts at center; painters ignore input, real authorized tiles remain mounted")
	var fingerprint := _kernel.fingerprint()
	await _capture("03-own-flying-faces")
	await create_timer(0.20).timeout
	var restored := not is_instance_valid(stage) and motion._muted_faces.is_empty()
	for live: Tile in muted:
		restored = restored and is_instance_valid(live) and is_equal_approx(live.modulate.a, 1.0)
	_check(restored and _kernel.fingerprint() == fingerprint, "0.15s own flight restores the real tiles without rule changes")
	await _capture("04-own-hand-settled")
	var live := muted[0] as Tile
	var point := live.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	root.push_input(move, true)
	for state: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if state else 0
		click.position = point
		click.global_position = point
		click.pressed = state
		root.push_input(click, true)
	await process_frame
	_check(_table._selected_id == int(String(live.name).trim_prefix("Hand_")) and _kernel.fingerprint() == fingerprint,
		"real pointer selects received Sha through unchanged input path")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): _out = arg.trim_prefix("--capture-dir=")
	if DisplayServer.get_name() != "Windows" or not "--isolated-prefs" in args or not _out.is_absolute_path():
		quit(2)
		return
	root.size = Vector2i(1334, 750)
	Prefs.live().choose_motion("full")
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_view: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.presentation_events.connect(func(events: Array[Dictionary], _view: Dictionary) -> void:
		_last_batch = events
		_batches.append_array(events))
	_app._rule_mode = Army.EIGHT
	_app._new_table()
	_table = _app._table
	if _check(_setup(), "real Army8 kernel setup"):
		_session._begin_live(_kernel, Army.EIGHT)
		_check(_last_batch.any(func(ev: Dictionary) -> bool: return ev.kind == "match_start")
			and _table._draw_motion == null, "no guessed start-hand animation")
		for i in 6: await process_frame
		await create_timer(1.20).timeout
		await _test_remote(await _seek_draw(1))
		await _test_own(await _seek_draw(0))
		var remote := await _seek_draw(1)
		var motion: Draw = _table._draw_motion
		if _check(not remote.is_empty() and motion != null and not motion._runs.is_empty(), "cleanup fixture has a real running draw"):
			_table.set_settings_open(true)
			_check(motion._runs.is_empty(), "settings kills in-flight draws")
			_table.set_settings_open(false)
			Prefs.live().choose_motion("reduced")
			var suppressed := await _seek_draw(1)
			_check(not suppressed.is_empty() and motion._runs.is_empty(), "reduced motion suppresses new ordinary draws")
			Prefs.live().choose_motion("full")
			var resizing := await _seek_draw(1)
			_check(not resizing.is_empty() and not motion._runs.is_empty(), "resize fixture has a real running draw")
			root.size = Vector2i(1200, 675)
			for i in 5: await process_frame
			_check(motion._runs.is_empty(), "resize clears obsolete positions")
	var file := FileAccess.open(_out.path_join("receipt.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"checks": _checks, "events": _batches, "engine": Engine.get_version_info()}, "\t"))
		file.close()
	quit(0 if _checks.all(func(t: Dictionary) -> bool: return t.ok) else 1)
