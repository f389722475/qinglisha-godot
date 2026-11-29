extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Production widgets with authorized-looking presentation fixtures. No fake gameplay receipts.
const Counsel := preload("res://presentation/original_pc/table/zhinang_dialog.gd")
const YinHui := preload("res://presentation/original_pc/table/xiaoqiao_skill_dialog.gd")
const Library := preload("res://presentation/original_pc/hud/card_library.gd")
const Title := preload("res://assets/local/original_pc/skill_zone_titles/game_skill_tittle_845.png")
const Comparison := preload("res://presentation/original_pc/table/daozhuan_material_dialog.gd")
const ComparisonTitle := preload("res://assets/local/original_pc/skill_zone_titles/game_skill_tittle_1540.png")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	var ok := check("--isolated-prefs" in OS.get_cmdline_user_args() and capture.is_absolute_path()
		and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750), "real Windows rendering at native size")
	if ok:
		DirAccess.make_dir_recursive_absolute(capture)
		ok = (await test_two_row()) and (await test_dense_dao_hits()) and (await test_well()) \
			and (await test_grid()) and (await test_dense_library())
	print("PC_SKILL_PICKER_ALIGNMENT_", "PASS" if ok and failures == 0 else "FAIL")
	quit(int(not ok or failures > 0))


func test_two_row() -> bool:
	var shell := Control.new()
	root.add_child(shell)
	var pop := Comparison.new()
	pop.read_only_comparison = true
	shell.add_child(pop)
	var face := {"id": 0, "type": "shan", "rank": 5, "suit": "heart"}
	var dense: Array[Dictionary] = []
	for i in 12:
		var card := face.duplicate()
		card.id = i
		card.rank = i + 1
		dense.append(card)
	var now := Time.get_ticks_msec()
	var window := {"start_ms": now, "deadline_ms": now + 20000, "duration_ms": 20000}
	var frame := 0
	for viewport: Vector2 in [Vector2(1334, 750), Vector2(1068, 600)]:
		shell.size = viewport
		await process_frame
		for case: Array in [[dense.slice(0, 2), dense.slice(2, 4)], [dense, []], [[], dense.slice(0, 3)],
				[dense.slice(0, 9), []], [dense.slice(0, 10), []], [dense, dense.slice(0, 3)]]:
			frame += 1
			pop.present_reveal(frame, [{"label": "张飞", "cards": case[0]},
				{"label": "谋朱然" if not case[0].is_empty() else "镇围技能拥有者", "cards": case[1]}], ComparisonTitle, window)
			await process_frame
			var total := maxi(case[0].size(), case[1].size())
			for row in 2:
				var well := pop._wells[row].get_global_rect()
				var label := pop._names[row].get_global_rect()
				var plate := (pop._names[row].get_parent() as Control).get_global_rect()
				if not check(label.get_center().is_equal_approx(plate.get_center()) and plate.grow(0.01).encloses(label)
						and is_equal_approx(plate.get_center().y, well.get_center().y)
						and pop._rows[row].size() == case[row].size(),
						"two-row name is centered and fits the plate, case %d row %d" % [frame, row]):
					shell.free()
					return false
				var previous := Rect2()
				var expected_pitch := 0.0
				for i in pop._rows[row].size():
					var tile: Tile = pop._rows[row][i]
					var xf := tile.get_global_transform_with_canvas()
					# Compare the full painted face; tile.size.x may only be a hit strip.
					var bounds := Rect2(xf.origin, Tile.FACE * tile._unit * xf.get_scale())
					if not check(well.encloses(bounds) and is_equal_approx(well.get_center().y, bounds.get_center().y),
							"two-row face is contained and centered vertically, case %d row %d" % [frame, row]):
						shell.free()
						return false
					if i == 0:
						var usable := well.size.x - (bounds.position.x - well.position.x) * 2.0
						expected_pitch = minf(bounds.size.x, (usable - bounds.size.x) / float(total - 1))
					elif not check(absf(bounds.position.x - previous.position.x - expected_pitch) < 0.02,
							"two-row pitch follows painted width, case %d row %d" % [frame, row]):
						shell.free()
						return false
					var hit_width := expected_pitch if i + 1 < pop._rows[row].size() else bounds.size.x
					if not check(absf(tile.get_global_rect().size.x - hit_width) < 0.02,
							"overlap exposes one hit strip and preserves the full last face, case %d row %d" % [frame, row]):
						shell.free()
						return false
					previous = bounds
			if frame == 1:
				await take_photo("00-zhenwei-two-row-alignment")
	shell.queue_free()
	await process_frame
	return true


func test_dense_dao_hits() -> bool:
	var pop := Comparison.new()
	root.add_child(pop)
	var stamp := Vector2i(792, 3)
	var source := {"key": "1:h", "payer": 1, "zone": "hidden", "offers": [{"form": "shan"}]}
	var spec := {"actor": 0, "turn_seat": 1, "amount": 1, "hidden_count": 12, "sources": [source]}
	var received: Array = []
	pop.confirmed.connect(func(key: String, at: Vector2i) -> void: received.append([key, at]))
	pop.present(spec, {0: "势于吉", 1: "张飞"}, "请选择一张", stamp, {})
	await process_frame
	var second := pop.find_child("DaoHidden_1", true, false) as Tile
	var last := pop.find_child("DaoHidden_11", true, false) as Tile
	var ok := check(second != null and last != null and second.size.x < Tile.FACE.x * second._unit
		and is_equal_approx(last.size.x, Tile.FACE.x * last._unit), "dense Daozhuan uses separate hit and painted widths")
	if ok: ok = await click(second) and check(second.selected, "middle card hits its own exposed strip")
	if ok: ok = await click(second) and check(not second.selected and received.is_empty(), "same strip reverses the draft")
	if ok: ok = await click(last) and check(last.selected, "the full final card is independently clickable")
	if ok: ok = await click(pop._ok) and check(received == [["1:h", stamp]], "spacing does not change the opaque receipt")
	pop.queue_free()
	await process_frame
	return ok


func test_well() -> bool:
	var shell := Control.new()
	root.add_child(shell)
	var pop := Counsel.new()
	shell.add_child(pop)
	var options: Array[Dictionary] = [
		{"spell": 7, "sub_type": 0, "id": "wuzhong"}, {"spell": 5, "sub_type": 0, "id": "guohe"},
		{"spell": 13, "sub_type": 0, "id": "wuxie"}, {"spell": 848, "sub_type": 0, "id": "siege"},
	]
	for viewport: Vector2 in [Vector2(1334, 750), Vector2(1068, 600)]:
		shell.size = viewport
		await process_frame
		if not check(pop.size == viewport, "chooser inherits its parent scale fixture"):
			shell.free()
			return false
		for n in range(1, 5):
			pop.present(Title, options.slice(0, n), "back", Vector2i(n, 0), "选择一个牌名。")
			var fit := pop._canvas.get_global_transform_with_canvas().get_scale().y
			var box := pop._well.get_global_rect()
			var a := pop._cards.front().get_global_rect() as Rect2
			var b := pop._cards.back().get_global_rect() as Rect2
			if not check(is_equal_approx(a.position.y - box.position.y, 10 * fit)
					and is_equal_approx(box.end.y - a.end.y, 10 * fit)
					and is_equal_approx(a.position.x - box.position.x, 10 * fit)
					and is_equal_approx(box.end.x - b.end.x, 10 * fit),
					"QiCe well margins agree with native at %s, %d cards" % [viewport, n]):
				shell.free()
				return false
			pop.dismiss()
	shell.size = Vector2(1334, 750)
	await process_frame
	pop.present(Title, options, "back", Vector2i(4, 1), "选择一个牌名。")
	await take_photo("01-counsel-card-well")
	shell.queue_free()
	await process_frame
	return true


func test_grid() -> bool:
	var panel := YinHui.new()
	root.add_child(panel)
	panel.size = Vector2(root.size)
	var options: Array[Dictionary] = []
	var ids := [31, 699, 845, 846, 847, 985, 1647, 1648]
	var names := ["仁德", "界仁德", "危迫", "陈势", "谋识", "生息", "合韵", "音洄"]
	for i in ids.size():
		options.append({"id": str(ids[i]), "spell_id": ids[i], "label": names[i]})
	panel.show_choice({"request_id": 5, "revision": 1, "pc_xiaoqiao_stage": "gain"}, 1, options, "选择一项技能", {})
	await create_timer(0.75).timeout
	var first: Control = panel._cards[31]
	var fifth: Control = panel._cards[847]
	var second: Control = panel._cards[699]
	var plate := first.get_child(0) as TextureRect
	if not check(first.size == Vector2(324, 176) and plate.position == Vector2.ZERO and plate.size == first.size
			and is_equal_approx(second.position.x - first.position.x, 335.0)
			and is_equal_approx(fifth.position.y - first.position.y, 188.0),
			"4×2 skill grid keeps native pitch and uses exact art for the card and hit rectangle"):
		panel.free()
		return false
	if not await click(fifth):
		panel.free()
		return false
	if not check(panel._selected == 847 and is_instance_valid(panel._selection)
			and panel._selection.position == fifth.size / 2.0 + Vector2(4, -7),
			"real click in second row anchors the original active Spine frame to the same artwork"):
		panel.free()
		return false
	await create_timer(0.4).timeout
	await take_photo("02-yinhui-grid-active-frame")
	panel.queue_free()
	await process_frame
	return true


func test_dense_library() -> bool:
	var widget := Library.new()
	root.add_child(widget)
	widget.size = Vector2(root.size)
	for n in [7, 8, 9]:
		var faces: Array = []
		for i in n:
			faces.append({"id": i, "type": "sha", "rank": i + 1, "suit": "heart"})
		widget.show_player(0, {"alive": true, "general_piles": {"set":{
			"faces": faces, "library": {"label": "存牌"}}}})
		var well := widget._cards.get_child(0) as NinePatchRect
		var first := widget._cards.get_child(2) as Tile
		var last := widget._cards.get_child(n + 1) as Tile
		var expected: float = Tile.FACE.x if n <= 7 else Library.CONTENT_WIDTH / n - 7.0
		if not check(first.position - well.position == Vector2(2, 3)
				and is_equal_approx((last.position.x - first.position.x) / (n - 1), expected)
				and (n <= 7 or last.position.x + last.size.x <= well.position.x + well.size.x),
				"native library pitch %d, preserves original vertical 3px and contains dense last-card edge" % n):
			widget.free()
			return false
	await take_photo("03-nine-card-library-row")
	widget.queue_free()
	await process_frame
	return true
