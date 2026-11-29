extends "res://tests/test_native_landlord_room_preview_live.gd"

const Book := preload("res://presentation/original_pc/landlord/room_book_view.gd")
const Prints := preload("res://content/pc_military_prints.gd")


func _run() -> void:
	create_timer(50).timeout.connect(func(): ck(false,"local landlord book timeout"))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out) and DirAccess.get_files_at(out).is_empty(),"isolated Windows capture"):return
	root.size=Vector2i(1334,750)
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	app=scene.instantiate()
	root.add_child(app)
	if not await wait_for("welcome",12) or not await tap("EnterGame") or not await wait_for("login") or not await signin("rule55-book-049",PASS_A):return
	Prefs.live().choose_motion("off")
	if not await tap("Landlord"):return
	room=app._overlay.get_node_or_null("NativeLandlordRoom")
	var layer := room.get_node("RoomControls") as Control
	if not await tap("LandlordHelp"):return
	var book: Book = room._help
	if not ck(book.visible and layer.visible and is_equal_approx(book._shade.color.a,178/255.0)
			and book._frame.texture!=null and book._frame.size==Vector2(808,520)
			and book._rules.size==Vector2(708,378)
			and layer.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED
			and layer.focus_behavior_recursive==Control.FOCUS_BEHAVIOR_DISABLED
			and btn("Close").disabled,"real help opens installed card-book geometry over the same inert room"):return
	if not _rules(book,3,"普通场","120欢乐豆","两个额外的武将"):return
	await _draw("01-book-ordinary-rules.png")
	var scroll := book._rules
	var bar := scroll.get_v_scroll_bar()
	if not ck(bar.visible and bar.max_value>bar.page,"installed full description exceeds viewport; native scrollbar visible"):return
	_wheel_at(_center(scroll),MOUSE_BUTTON_WHEEL_DOWN)
	await frames(4)
	var after_wheel := scroll.scroll_vertical
	if not ck(after_wheel>0,"wheel scrolls the real rule text"):return
	var at:=_center(scroll)
	await mouse(at,true)
	await mouse(at-Vector2(0,135),false)
	if not ck(book.visible,"content-origin release keeps modal open"):return
	await mouse(at,true)
	_drag(at-Vector2(0,135))
	await mouse(at-Vector2(0,135),false)
	if not ck(scroll.scroll_vertical>after_wheel,"drag scrolls without moving the frame"):return
	if not await tap("LandlordBookCardTab"):return
	proofs.append({"selected":book._selected,"shown":book._cards.is_visible_in_tree(),
		"description_visible":scroll.visible,"stock_nodes":book._stock.get_child_count() if book._stock else -1,
		"tab_tex":book._tab_art[1].texture.resource_path,"scope":book._scope.text})
	if not ck(book._cards.visible and not scroll.visible and book._stock!=null and book._scope.text.contains("仅基础")
			and book._title.text.contains("军争卡组")
			and book._tab_art[1].texture.resource_path.ends_with("public-tab-selected.png"),"original card-book tab switches to the underlying installed basic print inventory"):return
	var count := 0
	var faces := 0
	var fire := false
	var thunder := false
	for tile in book._stock.get_children():
		if tile.has_meta("stock_count"):
			faces += 1
			count += int(tile.get_meta("stock_count"))
			fire = fire or String(tile._caption).contains("火杀")
			thunder = thunder or String(tile._caption).contains("雷杀")
			if not ck(tile.disabled and tile.mouse_filter==Control.MOUSE_FILTER_IGNORE
					and tile.focus_mode==Control.FOCUS_NONE and not tile._layers.is_empty()
					and tile._layers.all(func(paint):return not String(paint.frame).begins_with("num_") and not String(paint.frame).begins_with("pokercolor")),
					"aggregate face %s has no printed corner and cannot be played" % tile.name):return
	if not ck(count==160 and count==Prints.ROWS.size() and faces>25 and fire and thunder,
			"aggregated base card universe is 160 and preserves elemental faces"):return
	var badge := book._stock.get_node("SourceCountBadge") as TextureRect
	if not ck(badge.texture!=null and badge.size==Vector2(53,22),"native aggregate number badge is mounted at its source extent"):return
	await _draw("02-book-ordinary-card-tab.png")
	if not await tap("LandlordBookRuleTab") or not ck(scroll.scroll_vertical>0,"tab switches preserve current scroll position"):return
	root.size=Vector2i(1024,768)
	await frames(6)
	if not ck(root.get_visible_rect().encloses(book._frame.get_global_rect()),"CardBook stays centered and visible in real 4:3"):return
	var blank := book.get_global_transform_with_canvas()*Vector2(7,8)
	await mouse(blank,true)
	await mouse(_center(btn("LandlordStart")),false)
	if not ck(book.visible and not is_instance_valid(app._board),"blank-origin release on covered Start cannot start anything"):return
	await mouse(blank,true)
	await mouse(blank,false)
	if not ck(not book.visible and layer.visible and not btn("Close").disabled and btn("Section3").has_focus(),
			"blank tap closes book, leaves actual room and restores selected tab focus"):return
	if not await tap("Section4") or not await tap("LandlordHelp") or not _rules(book,4,"至尊场","2000欢乐豆","荣耀开放"):return
	await _draw("03-book-supreme-rules-4x3.png")
	await _escape()
	if not ck(not book.visible and btn("Section4").has_focus(),"Escape closes the same book and returns to current section"):return
	if not await tap("Section7") or not await tap("LandlordHelp") or not _rules(book,7,"时光场","2020年","固定"):return
	await _draw("04-book-time-rules-4x3.png")
	await _escape()
	if not ck(btn("LandlordStart").disabled and not btn("LandlordOpening").is_visible_in_tree()
			and not is_instance_valid(app._board) and not app.accounts.current.progress.has("landlord"),"static book neither unlocks official play nor records awards"):return
	_write()
	print("NATIVE_LANDLORD_ROOM_BOOK_PASS ",proofs.size())
	app.queue_free()
	await frames(10)
	quit()


func _rules(book: Book, id: int, name_: String, first: String, second: String) -> bool:
	var raw := book._description.get_parsed_text()
	return ck(book.section==id and book._title.text.contains(name_) and book._rules.visible
		and book._rules.scroll_vertical==0 and raw.contains(first) and raw.contains(second)
		and book._scope.text.contains("非当前开放状态") and not raw.contains("[color="),
		"section %d loads actual differently authored historical text, starts at top" % id)


func _center(node: Control) -> Vector2:
	return node.get_global_transform_with_canvas()*(node.size/2)


func _wheel_at(position: Vector2, direction: int) -> void:
	var event := InputEventMouseButton.new()
	event.position=position
	event.global_position=position
	event.button_index=direction
	event.pressed=true
	root.push_input(event,true)


func _drag(position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position=position
	event.global_position=position
	event.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(event,true)
