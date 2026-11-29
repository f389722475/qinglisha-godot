extends "res://tests/test_native_pc_judgment_dock.gd"
## Windows viewport proof using legal commands to install/remove seat 0's public delayed cards.


func _choose(k: Kernel, seat: int, action: String, card := -1, target := -1) -> bool:
	var decision: Dictionary = k.view_for(seat).decision
	for option: Dictionary in decision.get("options", []):
		if option.action == action and (card < 0 or int(option.card) == card) and (target < 0 or int(option.target) == target):
			return k.submit(seat, decision.request_id, decision.revision, option.id).ok
	return false


func _reach(k: Kernel, seat: int) -> bool:
	for attempt in 40:
		var actor := k.waiting_seat()
		if actor < 0:
			break
		var view := k.view_for(actor)
		var decision: Dictionary = view.decision
		if actor == seat and decision.kind == "play":
			return true
		if _choose(k, actor, "pass") or _choose(k, actor, "end"):
			continue
		var option := AI.pick(view)
		if option.is_empty() or not k.submit(actor, decision.request_id, decision.revision, option.id).ok:
			return false
	return false


func _push_public(arena: Table, k: Kernel) -> void:
	var ordinary := k.view_for(0)
	ordinary.replay = false
	ordinary.playing = false
	ordinary.fast = true # Static presentation, not a fake judgment zone or rule event.
	arena.apply_view(ordinary)
	for i in 4:
		await process_frame


func _measure_self(arena: Table, k: Kernel, kinds: Array[String], lift: float, tag: String) -> void:
	var seat: Control = arena._layout_seats[0]
	var face := (seat.get_node("PanelArt/FrameOrigin/FactionFrame") as Sprite2D)
	var frame_to_arena := arena.get_global_transform_with_canvas().affine_inverse() * face.get_global_transform_with_canvas()
	var plate := frame_to_arena * face.get_rect()
	var unit := frame_to_arena.get_scale().x
	var anchor := Vector2(plate.position.x, plate.end.y - lift * unit)
	var span := Vector2(47, 55) * unit
	var width := span.x + 40.0 * unit * (kinds.size() - 1)
	var visual_top_left := (anchor - Vector2(width, span.y)).clamp(Vector2.ZERO, (arena.size - Vector2(width, span.y)).max(Vector2.ZERO))
	var anchors := []
	var marks: Dictionary = arena._judgment_marks.get(0, {})
	var own_view := k.view_for(0)
	var visible_types: Array = own_view.players[0].judgment.map(func(entry: Dictionary) -> String: return entry.card.type)
	_check(visible_types == kinds, tag + " marker order is from the real public zone, not synthetic data")
	for i in kinds.size():
		var key := kinds[i]
		var mark := marks.get(key) as Button
		_check(mark != null and mark.is_visible_in_tree(), tag + " mounted visible self marker " + key)
		if mark == null:
			continue
		var expected := visual_top_left + Vector2(40 * i * unit, 0)
		_check(_near(mark.position, expected) and _near(mark.size, span), tag + " source rail anchor, 40-unit overlap and 47×55 size: " + key)
		_mouse(mark.get_global_transform_with_canvas() * (mark.size * 0.5))
		_check(root.gui_get_hovered_control() == mark, tag + " hit target follows apparent seal center: " + key)
		_check((mark.get_node("SealArt") as AnimatedSprite2D).position.is_equal_approx(span * 0.5), tag + " the real animation art is aligned in the hit target")
		anchors.append({"card": key,"position": [mark.position.x,mark.position.y], "expected": [expected.x,expected.y]})
	_facts.append({"case":tag, "viewport":[int(arena.size.x),int(arena.size.y)], "face":[plate.position.x,plate.position.y,plate.size.x,plate.size.y],
		"anchor":[anchor.x,anchor.y], "lift":lift, "marks":anchors, "revision":own_view.revision})


func _case(hero: int, lift: float, with_active: bool, out: String) -> void:
	var keys := [hero, 17, 9, 7, 1, 4, 5, 21].map(func(id: int) -> String: return Roster.key(id))
	var deck := [["spade",1,"shandian"], ["club",3,"shan"], ["club",3,"shan"], ["club",3,"shan"],
		["heart",6,"lebu"], ["club",4,"bingliang"], ["club",3,"shan"], ["club",3,"shan"], ["club",12,"guohe"]]
	for i in range(deck.size(), 100):
		deck.append(["club",3,"shan"])
	var k := Kernel.new()
	if not k.start_military_hero_batch(2828, keys[0], Army.EIGHT,
			{"roles": Army.roles(Army.EIGHT), "heroes": keys, "deck": deck}, Roster.REVISION_B5_V1):
		_check(false, "valid dedicated Army8 match")
		return
	if not (_reach(k, 0) and _choose(k, 0, "use", 0, 0) and _reach(k, 1)
			and _choose(k, 1, "use", 4, 0) and _choose(k, 1, "use", 5, 0)):
		_check(false, "legal local Lightning and remote Indulgence/Supply on self seat: " + str(k.view_for(k.waiting_seat()).decision))
		return
	var arena := Arena.instantiate() as Table
	arena.assemble(8)
	root.add_child(arena)
	arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _push_public(arena, k)
	var button_heights: Array = arena._standard_skills.map(func(button: Button) -> Array: return [button.action_lane, button.source_size().y])
	_check(button_heights.has([false, 34.0]) and button_heights.has([true, 80.0]) == with_active,
		"ordinary 34-high passive and optional 80-high active source buttons, found " + str(button_heights))
	var revision := int(k.view_for(0).revision)
	for viewport: Vector2i in [Vector2i(1334, 750), Vector2i(1600, 720), Vector2i(1056, 768)]:
		root.size = viewport
		root.content_scale_size = viewport
		for i in 4:
			await process_frame
		var tag := "%d-%dx%d" % [hero, viewport.x, viewport.y]
		_measure_self(arena, k, ["shandian", "lebu", "bingliang"], lift, tag)
		if not out.is_empty():
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			_check(frame != null and frame.save_png(out.path_join("self-judge-" + tag + ".png")) == OK,
				"real Windows framebuffer " + tag)
	_check(int(k.view_for(0).revision) == revision, "viewport resize / hit tests did not commit a gameplay command")
	if _reach(k, 2) and _choose(k, 2, "use", 8, 0) and _choose(k, 2, "remove_judgment", 4, 0):
		await _push_public(arena, k)
		_measure_self(arena, k, ["shandian", "bingliang"], lift, "%d-compacted" % hero)
		_check(not arena._judgment_marks[0].lebu.visible and k.audit_zones().is_empty(), "only Indulgence disappears and no physical card is lost")
	else:
		_check(false, "actual dismantle legally removes the middle judgment card: " + str(k.view_for(k.waiting_seat()).decision))
	arena.queue_free()
	await process_frame


func _run() -> void:
	create_timer(36.0).timeout.connect(func() -> void: printerr("PC_SELF_JUDGMENT_DOCK TIMEOUT"); quit(1))
	var out := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			out = arg.trim_prefix("--capture-dir=")
	if DisplayServer.get_name() != "Windows" or out.is_empty():
		printerr("Native Windows framebuffer and evidence path required")
		quit(2)
		return
	root.size = Vector2i(1334, 750)
	root.content_scale_size = root.size
	# Original 35px base and +22 bias, portrait foot y=10; passive height
	# 34 contributes 29; active height 80 contributes 66 less the 10px overlap.
	await _case(3, 76.0, false, out)
	await _case(8, 132.0, true, out)
	var evidence := FileAccess.open(out.path_join("self-judgment-dock.json"), FileAccess.WRITE)
	_check(evidence != null and _facts.size() == 8, "all viewport and compaction evidence")
	if evidence != null:
		evidence.store_string(JSON.stringify(_facts, "  "))
	print("PC_SELF_JUDGMENT_DOCK fixtures=2 anchors=", _facts.size(), " issues=", _bad)
	quit(1 if _bad else 0)
