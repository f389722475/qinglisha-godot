extends Control
## WarrSearchDlg: separate query, result list and optional retained view.
const Book := preload("res://presentation/original_pc/front/collection_book_layout.gd")
const ROW := 52.0
var editor: LineEdit
var keep: bool
var _app: Control
var _panel: NinePatchRect
var _shade: ColorRect
var _list: ScrollContainer
var _results: Control
var _hint: Label
var _skin: bool
var _rows: Array[Dictionary]
var _phonetics: Dictionary
var _chosen: Callable
var _close: Callable
var _keep_button: Button


func build(host: Control, skin: bool, rows: Array[Dictionary], phonetics: Dictionary,
		remember: bool, query: String, chosen: Callable, closed: Callable) -> void:
	_app = host
	_skin = skin
	_rows = rows
	_phonetics = phonetics
	keep = remember
	_chosen = chosen
	_close = closed
	mouse_filter = MOUSE_FILTER_IGNORE
	_shade = ColorRect.new()
	_shade.color = Color(0,0,0,0.55)
	_shade.gui_input.connect(func(e: InputEvent)->void:
		if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT: _close.call())
	add_child(_shade)
	_panel = _paper("public-dialog-bg.png",Rect2(),85,self)
	_panel.name = "SearchPaper"
	# Build the controls once; relayout uses BaseDlg2's padding against the
	# actual FIXED_AUTO visible area, not the physical pixel window.
	editor = LineEdit.new()
	editor.name = "SearchQuery"
	editor.placeholder_text = "请输入%s汉字或拼音"%_kind()
	editor.accessibility_name = editor.placeholder_text
	editor.clear_button_enabled = true
	editor.max_length = 32
	editor.add_theme_font_override("font",load(host.FONT))
	editor.add_theme_font_size_override("font_size",24)
	editor.text_submitted.connect(func(_text: String)->void: _search())
	_panel.add_child(editor)
	host._image_button(_panel,"SearchRun","搜索",Book.ART+"pub_btn_a_001.png",
		Vector2.ZERO,Vector2(116,45),_search,"搜索")
	_keep_button = host._image_button(_panel,"SearchKeep","保留搜索结果",
		Book.ART+"checkbtn_unselected.png",Vector2.ZERO,Vector2(40,40),_toggle_keep)
	_keep_button.toggle_mode = true
	_sync_keep()
	_label("SearchPrefix","搜索"+_kind(),24,Vector2(112,42),Color("#35271e"))
	_label("SearchKeepLabel","保留搜索结果",24,Vector2(165,42),Color("#35271e"))
	_paper("pub_inner_bg.png",Rect2(),30,_panel).name = "SearchInset"
	_label("SearchNameHeading",_kind(),24,Vector2(100,40),Color("#f4daa8"))
	_label("SearchStatusHeading","状态",24,Vector2(100,40),Color("#f4daa8"))
	_list = ScrollContainer.new()
	_list.name = "SearchResults"
	_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.follow_focus = true
	_panel.add_child(_list)
	_results = Control.new()
	_results.size_flags_horizontal = SIZE_EXPAND_FILL
	_results.mouse_filter = MOUSE_FILTER_IGNORE
	_list.add_child(_results)
	_hint = _label("SearchHint","",24,Vector2(360,42),Color("#e7c894"))
	host._image_button(_panel,"SearchClose","关闭搜索","pubbtn_back.png",
		Vector2.ZERO,Vector2(44,44),_close)
	editor.text = query
	editor.grab_focus()


func _kind() -> String:
	return "皮肤" if _skin else "武将"


func _label(id: String, caption: String, font: int, extent: Vector2, color: Color) -> Label:
	var label: Label = _app._label(_panel,caption,font,extent/2,extent)
	label.name = id
	label.add_theme_color_override("font_color",color)
	label.add_theme_constant_override("outline_size",0)
	return label


func _paper(file: String, rect: Rect2, margin: int, parent: Control) -> NinePatchRect:
	var paper := NinePatchRect.new()
	paper.texture = load(_app.BASE+Book.ART+file)
	paper.position = rect.position
	paper.size = rect.size
	paper.mouse_filter = MOUSE_FILTER_IGNORE if parent==_panel else MOUSE_FILTER_STOP
	paper.patch_margin_left = margin
	paper.patch_margin_right = margin
	paper.patch_margin_top = margin
	paper.patch_margin_bottom = margin
	parent.add_child(paper)
	return paper


func relayout(area: Rect2) -> void:
	_shade.position = area.position
	_shade.size = area.size
	var extent := area.size*Vector2(0.54,0.70)
	_panel.size = extent
	_panel.position = area.get_center()-extent/2
	var right := extent.x-42
	_panel.get_node("SearchClose").position = Vector2(extent.x-49,16)
	_panel.get_node("SearchPrefix").position = Vector2(35,58)
	editor.position = Vector2(153,58)
	editor.size = Vector2(right-153-126,42)
	_panel.get_node("SearchRun").position = Vector2(right-116,56.5)
	_panel.get_node("SearchKeepLabel").position = Vector2(right-156,103)
	_keep_button.position = Vector2(right-184,104)
	var inset := _panel.get_node("SearchInset") as NinePatchRect
	inset.position = Vector2(41,150)
	inset.size = extent-Vector2(82,196)
	_panel.get_node("SearchNameHeading").position = Vector2(55,153)
	_panel.get_node("SearchStatusHeading").position = Vector2(right-188,153)
	_list.position = Vector2(56,193)
	_list.size = extent-Vector2(112,247)
	_hint.position = Vector2(extent.x/2-180,extent.y*0.56)
	for child: Control in _results.get_children(): _layout_result(child)


func _toggle_keep() -> void:
	keep = _keep_button.button_pressed
	_sync_keep()


func _sync_keep() -> void:
	_keep_button.set_pressed_no_signal(keep)
	var file := "checkbtn_selected.png" if keep else "checkbtn_unselected.png"
	(_keep_button.get_child(0) as TextureRect).texture = load(_app.BASE+Book.ART+file)


func _search() -> void:
	for child: Node in _results.get_children():
		_results.remove_child(child)
		child.queue_free()
	var query := editor.text.strip_edges().trim_prefix("#").to_lower().replace(" ","").replace("'","")
	var count := 0
	if not query.is_empty():
		for row: Dictionary in _rows:
			var spell := ""
			if not _matches(row.name,query) and row.id!=query:
				if _skin: continue
				for name: String in row.get("search_skills",[]):
					if _matches(name,query):
						spell = name
						break
				if spell.is_empty(): continue
			_mount_result(row,spell,count)
			count += 1
	_results.custom_minimum_size.y = count*ROW
	_list.scroll_vertical = 0
	_hint.text = ("请输入你要搜索的%s关键字或拼音"%_kind()) if query.is_empty() else ("抱歉找不到%s哦~"%_kind())
	_hint.visible = count==0


func _matches(label: String, query: String) -> bool:
	var text := label.get_slice("*",0).to_lower()
	if text.contains(query): return true
	var normal := ""
	var initials := ""
	var simple := ""
	for c in text:
		var py: String = _phonetics.get(c,c)
		var initial := py.left(2) if py.begins_with("zh") or py.begins_with("ch") or py.begins_with("sh") else py.left(1)
		normal += py
		initials += initial
		simple += py.left(1)
	return normal.contains(query) or initials.contains(query) or simple.contains(query)


func _mount_result(row: Dictionary, spell: String, i: int) -> void:
	var button: Button = _app._hit(_results,"SearchResult_"+row.id,row.name,Vector2.ZERO,
		Vector2(200,ROW),_choose_result.bind(row), "MidButton")
	# WarrSearchDlg L940–970 uses account ownership/crafting data. Leave
	# the status cell empty when there is no authoritative inventory.
	button.position = Vector2(0,i*ROW)
	var title: Label = _app._label(button,String(row.name).get_slice("*",0)+( " · "+spell if not spell.is_empty() else ""),
		24,Vector2(155,ROW/2),Vector2(285,ROW))
	title.name = "ResultName"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.clip_text = true
	_app._tex(button,Book.ART+"clt_check.png",Vector2.ZERO,Vector2(38,38)).name = "ResultView"
	_app._tex(button,Book.ART+"warr_sep.png",Vector2.ZERO,Vector2(300,2)).name = "ResultRule"
	_layout_result(button)


func _layout_result(button: Control) -> void:
	button.size.x = _list.size.x-12
	var right := button.size.x
	var title := button.get_node("ResultName") as Label
	title.size.x = right-184
	button.get_node("ResultView").position = Vector2(right-48,7)
	var line := button.get_node("ResultRule") as TextureRect
	line.position = Vector2(0,ROW-1)
	line.size.x = right


func _choose_result(row: Dictionary) -> void:
	_chosen.call(row,_results.get_node(NodePath("SearchResult_"+str(row.id))))
