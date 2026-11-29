extends SceneTree
## Actual military-table renderer and public delayed-card rules, with an
## isolated fixed deck so multiple pending types coexist on two remote seats.

const Arena := preload("res://presentation/original_pc/table/arena.tscn")
const Kernel := preload("res://rules/match_kernel.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Roster := preload("res://content/pc_hero_batch01.gd")
const AI := preload("res://rules/identity_ai.gd")
const Table := preload("res://presentation/original_pc/table/table.gd")

var _bad := 0
var _facts: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		_bad += 1
		printerr("PC_JUDGMENT_DOCK FAIL: ", message)

func _submit(k: Kernel, effect: String, seat: int, action := "use") -> bool:
	for attempt in 24:
		var actor := k.waiting_seat()
		if actor < 0:
			return false
		var view := k.view_for(actor)
		var decision: Dictionary = view.decision
		var candidates: Array = decision.get("options", [])
		var choice: Dictionary = {}
		if actor == 0:
			for candidate: Dictionary in candidates:
				if candidate.action == action and int(candidate.get("target", -1)) == seat \
						and candidate.get("effective") == effect:
					choice = candidate
					break
			if choice.is_empty():
				return false
		else:
			choice = AI.pick(view)
		if choice.is_empty() or not k.submit(actor, decision.request_id, decision.revision, choice.id).ok:
			return false
		if actor == 0:
			return true
	return false

func _near(a: Vector2, b: Vector2) -> bool:
	return a.distance_to(b) <= 0.1

func _mouse(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	root.push_input(event, true)

func _measure(table: Table, at: int, kinds: Array[String], baseline: bool) -> void:
	var state: Dictionary = table._judgment_marks.get(at, {})
	var frame_origin := table._layout_seats[at].get_node("PanelArt/FrameOrigin") as Node2D
	var source_transform := table.get_global_transform_with_canvas().affine_inverse() \
		* frame_origin.get_global_transform_with_canvas()
	var face_origin: Vector2 = source_transform.origin
	var source_scale := source_transform.get_scale().x
	var step := 30.0 * source_scale
	var span := Vector2(35.25, 41.25) * source_scale
	var width := span.x + step * (kinds.size() - 1)
	# Original standard portrait is 175×233; native row right x=205 and
	# top y=228, so marker top=241.75 after alignment inside the 55 high row.
	var expected := (face_origin + Vector2(205.0, 283.0) * source_scale - Vector2(width, span.y)) \
		.clamp(Vector2.ZERO, (table.size - Vector2(width, span.y)).max(Vector2.ZERO))
	var mark_facts: Array[Dictionary] = []
	for i in kinds.size():
		var kind := kinds[i]
		var mark := state.get(kind) as Button
		_check(mark != null and mark.is_visible_in_tree(), "seat %d exposes public %s mark" % [at, kind])
		if mark == null:
			continue
		var origin := expected + Vector2(i * step, 0.0)
		_check(_near(mark.size, span), "original 47×55 marker rect, scaled by the mounted seat")
		if not baseline:
			_check(_near(mark.position, origin), "seat %d %s: frame anchor and 40×.75 advance" % [at, kind])
		_check(mark.get_rect().end.x <= table.size.x + 0.1 and mark.get_rect().end.y <= table.size.y + 0.1,
			"remote edge marker inside viewport")
		var art := mark.get_node("SealArt") as AnimatedSprite2D
		var frame_count := art.sprite_frames.get_frame_count(StringName(kind))
		_check(_near(art.position, mark.size / 2.0) and frame_count == (26 if kind == "lebu" else 31),
			"the authored animation fits its interactive rectangle")
		_mouse(mark.get_global_transform_with_canvas() * (mark.size / 2.0))
		var hover := root.gui_get_hovered_control()
		_check(hover == mark, "real viewport hit testing at the visible %s marker center" % kind)
		mark_facts.append({"kind": kind, "at": [mark.position.x, mark.position.y], "size": [mark.size.x, mark.size.y]})
	if mark_facts.size() > 1 and not baseline:
		_check(is_equal_approx(float(mark_facts[1].at[0]) - float(mark_facts[0].at[0]), step)
			and span.x > step, "latest is rightmost; original slight overlap, not a synthetic gap")
	_facts.append({"seat": at, "view_width": table.size.x, "face_origin": [face_origin.x, face_origin.y],
		"face_scale": source_scale, "marks": mark_facts})

func _run() -> void:
	create_timer(30.0).timeout.connect(func() -> void: printerr("PC_JUDGMENT_DOCK TIMEOUT"); quit(1))
	var baseline := "--baseline" in OS.get_cmdline_user_args()
	var out := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			out = arg.trim_prefix("--capture-dir=")
	root.size = Vector2i(1334, 750)
	root.content_scale_size = root.size
	var arena := Arena.instantiate() as Table
	arena.assemble(8)
	root.add_child(arena)
	arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var keys := [15, 161, 2, 5, 9, 11, 16, 18].map(func(id: int) -> String: return Roster.key(id))
	var deck := [["heart", 6, "lebu"], ["club", 4, "bingliang"], ["spade", 6, "lebu"], ["club", 12, "guohe"]]
	for i in range(4, 100):
		deck.append(["club", 3, "shan"])
	var k := Kernel.new()
	if not k.start_military_hero_batch(2828, keys[0], Army.EIGHT,
			{"roles": Army.roles(Army.EIGHT), "heroes": keys, "deck": deck}, Roster.REVISION_B5_V1):
		_check(false, "valid live army fixture")
		quit(1)
		return
	for command: Array in [["lebu", 1], ["bingliang", 1], ["lebu", 7]]:
		if not _submit(k, command[0], command[1]):
			_check(false, "successful actual card use " + str(command) + ": " + str(k.view_for(0).decision))
			quit(1)
			return
	var view := k.view_for(0)
	view.replay = false
	view.playing = false
	view.fast = true
	var revision := int(view.revision)
	arena.apply_view(view)
	for viewport: Vector2i in [Vector2i(1334, 750), Vector2i(1600, 720), Vector2i(1056, 768)]:
		root.size = viewport
		root.content_scale_size = viewport
		for i in 4:
			await process_frame
		_measure(arena, 1, ["lebu", "bingliang"], baseline)
		_measure(arena, 7, ["lebu"], baseline)
		if not out.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			_check(frame != null and frame.save_png(out.path_join("judgment-%dx%d.png" % [viewport.x, viewport.y])) == OK,
				"real Windows framebuffer")
	_check(int(k.view_for(0).revision) == revision, "layout and hit inspection never submit a gameplay command")
	if _submit(k, "guohe", 1) and _submit(k, "bingliang", 1, "remove_judgment"):
		var changed := k.view_for(0)
		changed.replay = false
		changed.playing = false
		changed.fast = true
		arena.apply_view(changed)
		await process_frame
		_measure(arena, 1, ["lebu"], baseline)
		_check(not arena._judgment_marks[1].bingliang.visible and arena._judgment_marks[7].lebu.visible,
			"remove only the selected public artifact, then compact the remaining row")
	else:
		_check(false, "actual dismantle can remove an installed marker")
	if not out.is_empty():
		var report := FileAccess.open(out.path_join("judgment-dock-geometry.json"), FileAccess.WRITE)
		_check(report != null, "geometry receipt")
		if report != null:
			report.store_string(JSON.stringify(_facts, "  "))
	if _bad == 0:
		print("PC_JUDGMENT_DOCK BASELINE" if baseline else "PC_JUDGMENT_DOCK PASS")
	quit(1 if _bad else 0)
