extends SceneTree
## Widget contract only; real military-game flows use the separate table fixture.
const Dao := preload("res://presentation/original_pc/table/select_string_dialog.gd")
const Zhi := preload("res://presentation/original_pc/table/zhinang_dialog.gd")
const TitleDing := preload("res://assets/local/original_pc/skill_zone_titles/game_skill_tittle_1675.png")
const TitleZui := preload("res://assets/local/original_pc/skill_zone_titles/game_skill_tittle_1676.png")
const TitleFu := preload("res://assets/local/original_pc/skill_zone_titles/game_skill_tittle_1677.png")
const Plate := preload("res://assets/local/original_pc/cuifu_dialog/game_item_txt_bg_short.png")
var _sent: Array[Array] = []
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _expect(ok: bool, note: String) -> void:
	if ok:
		print("PASS ", note)
	else:
		_failures += 1
		push_error(note)


func _click(control: Control) -> void:
	var at := control.get_global_transform_with_canvas() * (control.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.global_position = at
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(e, true)
		await process_frame


func _run() -> void:
	root.size = Vector2i(1334, 750)
	var dao := Dao.new()
	root.add_child(dao)
	dao.submitted.connect(func(id: String, request: int, revision: int) -> void:
		_sent.append([id, request, revision]))
	var rows: Array[Dictionary] = [
		{"index": 1, "caption": "摸牌阶段摸牌数+1", "id": "banned-token", "disabled": true},
		{"index": 2, "caption": "手牌上限+2", "id": "cap"},
		{"index": 3, "caption": "攻击范围+1", "id": "range"},
		{"index": 4, "caption": "脱离濒死回血", "id": "recover"}]
	dao.present(TitleFu, Plate, rows, "请选择一项定仪效果", "", Vector2i(6, 8), {})
	await process_frame
	_expect(dao._buttons.size() == 4 and not dao._cancel.visible and dao._title.texture == TitleFu,
		"all four UIDaoShu slots stay present, without a fallback Cancel")
	var used := dao._buttons[0]
	var neighbor := dao._buttons[1]
	_expect(used.name == "DaoShuOption_1" and used.disabled and used.material is ShaderMaterial
		and (used.get_child(0) as CanvasItem).use_parent_material
		and neighbor.position.x - used.position.x == 340,
		"an owned effect remains a gray plate and caption in the original column")
	await _click(used)
	_expect(_sent.is_empty(), "a disabled UIDaoShu slot sends no receipt")
	await _click(neighbor)
	await _click(dao._buttons[2])
	_expect(_sent == [["cap", 6, 8]], "one permitted string click sends exactly its stamp and token")
	dao.dismiss()
	rows[0] = {"index": 1, "caption": "摸牌阶段摸牌数+1", "id": "draw"}
	dao.present(TitleDing, Plate, rows, "", "", Vector2i(6, 8), {})
	await _click(dao._buttons[0])
	_expect(_sent.back() == ["draw", 6, 8] and dao._title.texture == TitleDing,
		"dismiss permits a new local stage even on an unchanged authority request")
	dao.dismiss()
	dao.queue_free()
	await process_frame
	_sent.clear()

	var pick := Zhi.new()
	root.add_child(pick)
	var was_hidden: Array[bool] = []
	pick.submitted.connect(func(id: String, request: int, revision: int) -> void:
		_sent.append([id, request, revision])
		was_hidden.append(not pick.visible))
	var names: Array[Dictionary] = [
		{"spell": 7, "sub_type": 0, "id": "token_7"},
		{"spell": 5, "sub_type": 0, "id": "token_5"},
		{"spell": 13, "sub_type": 0, "id": "token_13"},
		{"spell": 1, "sub_type": 7, "id": "not_a_trick"}]
	pick.present(TitleZui, names, "back", Vector2i(21, 11))
	await process_frame
	_expect(pick._cards.size() == 3 and pick._title.texture == TitleZui and pick._cancel.visible
		and pick._band.get_rect() == Rect2(0, 181, 1334, 388)
		and pick._well.size == Vector2(448, 202)
		and pick._cancel.get_global_rect().get_center() == Vector2(667, 504),
		"the native full-size three-card well and extra Cancel match the 1334x750 design")
	for i in pick._cards.size():
		var card := pick._cards[i]
		var spell := int(names[i].spell)
		var art: Array = card._layers.map(func(layer: Dictionary) -> StringName: return layer.frame)
		_expect(card.get_global_rect() == Rect2(453 + 146 * i, 256, 136, 182)
			and art == [&"card_name_bg", StringName("card_name_%d" % spell), StringName("card_texture_%d" % spell), &"card_type_name_2"]
			and card._skill_virtual_mark == null and card._hand_red_tags.is_empty(),
			"candidate %d is an ordinary QiCe name face, no ID, corner point/suit, or extra badge" % spell)
	if pick._cards.size() >= 2:
		await _click(pick._cards[1])
	pick.present(TitleZui, names, "back", Vector2i(21, 11))
	_expect(_sent == [["token_5", 21, 11]] and was_hidden == [true] and not pick.visible,
		"selection hides the dialog before emitting a single authorized name receipt")
	pick.dismiss()
	pick.present(TitleZui, names, "back", Vector2i(21, 11))
	await _click(pick._cancel)
	_expect(_sent == [["token_5", 21, 11], ["back", 21, 11]] and was_hidden == [true, true],
		"cancel closes and emits only the original local back token; the same request can reopen")
	pick.dismiss()
	pick.queue_free()
	await process_frame
	print("PC_SUN_SHAO_089_WIDGETS_PASS" if _failures == 0 else "PC_SUN_SHAO_089_WIDGETS_FAIL")
	quit(int(_failures > 0))
