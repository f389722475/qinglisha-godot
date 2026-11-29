extends Control
## Read-only local CardBookFrameLayer for Model 58, never a lobby request.
signal dismissed

const Local := preload("res://appearance/local_resources.gd")
const Archive := preload("res://presentation/original_pc/landlord/room_rules_archive.gd")
const Deal := preload("res://rules/landlord_deal_projection.gd")
const Catalog := preload("res://content/identity_catalog.gd")
const Prints := preload("res://content/pc_military_prints.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const HandArt := preload("res://presentation/original_pc/hand/hand_art.gd")
const Multi := preload("res://presentation/original_pc/front/classic_card_book.gd")
const ClassicInfo := preload("res://presentation/original_pc/front/classic_info.gd")
const BOOK_ART := "original_pc/landlord_book/"
const SET_ART := "original_pc/front_system_settings/"
const SCROLL_ART := "original_pc/front/recent_account/"
const PANE := Vector2(808,520)
const TAB := Vector2(204,106)
const BOOK := Vector2(PANE.x+TAB.x,PANE.y)
const CONTENT := Vector2(708,378)

var section := 0
var _app: Control
var _room_title := ""
var _shade: ColorRect
var _book: Control
var _frame: NinePatchRect
var _title: Label
var _scope: Label
var _tab_buttons: Array[Button] = []
var _tab_art: Array[TextureRect] = []
var _rules: ScrollContainer
var _cards: ScrollContainer
var _description: RichTextLabel
var _stock: Control
var _selected := 0
var _press_outside := false
var _pressed_tab := -1
var _drag_from: Vector2
var _drag_start_v := 0
var _drag_scroll: ScrollContainer
var _classic := false
var _group := 1
var _mode_cards: Dictionary = {}
var _multi: Multi
var _icon_count := 0
var _tab_texts: Array[Label] = []
var _tab_unselected := Color("#d7c09c")


func setup(app: Control, classic := false) -> void:
	_app = app
	_classic = classic
	name = "ClassicModeRules" if classic else "LandlordRules"
	mouse_filter = MOUSE_FILTER_STOP
	_shade = ColorRect.new()
	_shade.name = "CardBookShade"
	_shade.color = Color(0,0,0,178/255.0)
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_shade)
	_book = Control.new()
	_book.name = "CardBook"
	_book.mouse_filter = MOUSE_FILTER_IGNORE
	_book.size = BOOK
	add_child(_book)
	_frame = NinePatchRect.new()
	_frame.name = "SourceCardBookFrame"
	_frame.texture = _art(SET_ART+"public-dialog-bg.png")
	_frame.mouse_filter = MOUSE_FILTER_IGNORE
	_frame.position = Vector2(TAB.x,0)
	_frame.size = PANE
	for edge in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		_frame.set_patch_margin(edge,100)
	_book.add_child(_frame)
	for i in 2:
		var title := "模式说明" if i==0 else "军争卡组"
		var id := ("ClassicBook" if classic else "LandlordBook")+("RuleTab" if i==0 else "CardTab")
		var b := _app._hit(_book,id,title,Vector2(TAB.x/2,20+TAB.y/2+i*86),TAB,_select.bind(i),"Label" if classic else "MidButton",not classic) as Button
		_tab_buttons.append(b)
		var graphic := TextureRect.new()
		graphic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		graphic.size = TAB
		graphic.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(graphic)
		_tab_art.append(graphic)
		var caption := _app._label(b,title,30 if classic else 25,TAB/2,TAB) as Label
		caption.add_theme_color_override("font_color",_tab_unselected)
		_tab_texts.append(caption)
	_title = _app._label(_frame,"",30,Vector2(290,50),Vector2(480,44)) as Label
	_title.name = "CurrentSection"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title.add_theme_color_override("font_color",Color("#f5ffdf"))
	_title.add_theme_color_override("font_outline_color",Color("#432f1b"))
	_scope = _app._label(_frame,"原版安装资料 · 非当前开放状态／本地资格",19,Vector2(404,484),Vector2(708,36)) as Label
	_scope.name = "LocalRuleBoundary"
	_scope.add_theme_color_override("font_color",Color("#633416"))
	_scope.add_theme_constant_override("outline_size",0)
	_rules = _scroll("ModeDescriptionScroll")
	_description = RichTextLabel.new()
	_description.name = "ModeDescriptionRichText"
	_description.bbcode_enabled = not classic
	_description.fit_content = true
	_description.scroll_active = false
	_description.mouse_filter = MOUSE_FILTER_IGNORE
	_description.custom_minimum_size.x = CONTENT.x-23
	_description.add_theme_font_override("normal_font",load(_app.FONT) as Font)
	_description.add_theme_font_size_override("normal_font_size",24)
	_description.add_theme_color_override("default_color",Color("#773f1c"))
	_rules.add_child(_description)
	_cards = _scroll("MilitaryPrintsScroll")
	_cards.hide()
	visibility_changed.connect(func():
		if not visible: _clear_multi())
	hide()


func present(section_id: int, room_title: String) -> void:
	if not Archive.INFO.has(section_id): return
	section = section_id
	_pressed_tab = -1
	_press_outside = false
	_drag_scroll = null
	_room_title = room_title
	_description.text = String(Archive.INFO[section_id]).strip_edges()
	_rules.scroll_vertical = 0
	_cards.scroll_vertical = 0
	_select(0)
	show()
	_tab_buttons[0].grab_focus()

func present_classic(mode: int, section_id: int, entry: Dictionary) -> void:
	section = section_id
	set_meta("mode_id", mode)
	_pressed_tab = -1
	_press_outside = false
	_drag_scroll = null
	var group_data := String(entry.get("cards_group", "")).split(",")
	var group := int(group_data[0])
	_mode_cards=Multi.find_group(group)
	if group!=_group and is_instance_valid(_stock):
		_cards.remove_child(_stock)
		_stock.queue_free()
		_stock=null
	_group=group
	_tab_buttons[1].visible=group in [1,3] or not _mode_cards.is_empty()
	if _tab_buttons[1].visible:
		var tab_name:=String(group_data[1])+"卡组"
		_tab_texts[1].text=tab_name
		_tab_buttons[1].accessibility_name=tab_name
	_icon_count=ClassicInfo.fill(_description,entry.get("desc", []))
	_rules.scroll_vertical=0
	_cards.scroll_vertical=0
	_select(0)
	show()
	_tab_buttons[0].grab_focus()


func fit(edges: Rect2) -> void:
	position = edges.position
	size = edges.size
	_shade.size = size
	_book.position = (size-BOOK)/2


func _scroll(id: String) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.name = id
	sc.position = Vector2(45,77)
	sc.size = CONTENT
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_frame.add_child(sc)
	var bar := sc.get_v_scroll_bar()
	bar.custom_minimum_size.x = 18
	var track := StyleBoxTexture.new()
	track.texture = _art(SCROLL_ART+"pubui_slider_bar.png")
	track.texture_margin_top = 6
	track.texture_margin_bottom = 6
	bar.add_theme_stylebox_override("scroll",track)
	var thumb := StyleBoxTexture.new()
	thumb.texture = _art(SCROLL_ART+"pubui_slider_tick.png")
	thumb.texture_margin_top = 11
	thumb.texture_margin_bottom = 11
	for style in ["grabber","grabber_highlight","grabber_pressed"]:
		bar.add_theme_stylebox_override(style,thumb)
	return sc


func _select(i: int) -> void:
	_selected = i
	for j in _tab_art.size():
		_tab_art[j].texture = _art(SET_ART+("public-tab-selected.png" if j==i else "public-tab-unselected.png"))
		if _classic: _tab_texts[j].add_theme_color_override("font_color",Color("#e8cd9d") if i==j else _tab_unselected)
	if i==0: _clear_multi()
	var use_multi := _classic and not _mode_cards.is_empty()
	if i==1:
		if use_multi and not is_instance_valid(_multi):
			_multi = Multi.new()
			_frame.add_child(_multi)
			var sc := _scroll("SourceCardGridScroll")
			sc.reparent(_multi,false)
			_multi.setup(_app,_mode_cards,int(get_meta("mode_id"))*100+section,sc)
		elif not use_multi and not is_instance_valid(_stock):
			_build_inventory()
	_rules.visible = i==0
	_cards.visible = i==1 and not use_multi
	if _classic:
		_title.hide()
		_scope.hide()
	else:
		_title.text = "%s　·　%s" % [_room_title,"模式说明" if i==0 else "军争卡组"]
		_scope.text = "原版安装资料 · 非当前开放状态／本地资格" if i==0 else "仅基础实体牌 · 不含游戏外或特权卡牌"


func close_tip() -> bool:
	if not is_instance_valid(_multi) or not _multi.has_tip(): return false
	_multi.close_tip()
	return true


func _clear_multi() -> void:
	if not is_instance_valid(_multi): return
	_multi.close_tip()
	_multi.stop_pointer()
	_frame.remove_child(_multi)
	_multi.queue_free()
	_multi = null


func _build_inventory() -> void:
	# ModeCfg cardsGroup=1 (军争), not an in-match deck. Present a stable
	# counted reference over the translated physical card rows, not the
	# original online privilege/game-out card resolver.
	_stock = Control.new()
	_stock.name = "MilitaryPrints"
	_stock.mouse_filter = MOUSE_FILTER_IGNORE
	_stock.custom_minimum_size.x = CONTENT.x-23
	_cards.add_child(_stock)
	var groups := {"basic":{}, "trick":{}, "equip":{}}
	# The pinned CardsExtype group 3 contains IDs 1 through 108.
	for id in range(1,109 if _group==3 else Prints.ROWS.size()+1):
		var card := Deal.printed_card(id)
		var kind: String = Catalog.definition(card.type).kind
		var items: Dictionary = groups.get("trick" if kind=="delayed" else kind,groups.equip)
		var key: String = card.type+":"+card.nature
		if not items.has(key):
			items[key] = {"print":card, "count":0}
		items[key].count += 1
	var y := 15.0
	var cell_w := Tile.FACE.x
	var pitch := (CONTENT.x-23.0-46.0-36.0-cell_w)/3.0
	for kind in ["basic","trick","equip"]:
		var entries: Dictionary = groups[kind]
		var caption: String = {"basic":"基本牌","trick":"锦囊牌","equip":"装备牌"}[kind]
		var group := _app._label(_stock,caption,25,Vector2(111,y+16),Vector2(130,32)) as Label
		group.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		group.add_theme_color_override("font_color",Color("#372b23"))
		group.add_theme_constant_override("outline_size",0)
		_sprite(_stock,"GroupSeparator",BOOK_ART+"pub_sub_title_bg.png",Rect2(0,y+33,687,1))
		y += 38
		var i := 0
		for key: String in entries:
			var entry: Dictionary = entries[key]
			var at := Vector2(46+(i%4)*pitch,y+(i>>2)*204)
			var card := Tile.new()
			_stock.add_child(card)
			card.setup(entry.print,false,false,false,true)
			# Native CardBookPanel 170–172 hides the physical corner and
			# PlayCardUI 668–677 centers name art on the aggregate display.
			card._layers.assign(card._layers.filter(func(layer): return not String(layer.frame).begins_with("pokercolor") and not String(layer.frame).begins_with("num_")))
			for face: Dictionary in card._layers:
				var frame_name := String(face.frame)
				if frame_name.begins_with("card_name_") or frame_name.begins_with("card_normal_"):
					var dx := 0.0
					if frame_name in ["card_normal_1_6","card_normal_1_7"]:
						dx = -1.0 if frame_name=="card_normal_1_6" else 0.0
					face.at.x = Tile.FACE.x/2.0 + dx - HandArt.extent(face.frame).x/2.0
			card.set_meta("stock_count",entry.count)
			card.set_slot(at,cell_w,1.0)
			var badge := _sprite(_stock,"SourceCountBadge",BOOK_ART+"pub_num_bg.png",Rect2(at+Vector2(4,115),Vector2(53,22)))
			var n := _app._label(badge,"x%d" % entry.count,24,Vector2(31,11),Vector2(56,27)) as Label
			n.name = "BookCount_"+str(entry.print.id)
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			n.add_theme_color_override("font_color",Color("#fff5b8"))
			i += 1
		y += ceili(i/4.0)*204.0
	_stock.custom_minimum_size.y = y+10


func _art(relative: String) -> Texture2D:
	return Local.get_local(relative) as Texture2D


func _sprite(parent: Control, id: String, relative: String, rect: Rect2) -> TextureRect:
	var sprite := TextureRect.new()
	sprite.name = id
	sprite.texture = _art(relative)
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.position = rect.position
	sprite.size = rect.size
	sprite.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(sprite)
	return sprite


func _inside(control: Control, pointer: Vector2) -> bool:
	return Rect2(Vector2.ZERO,control.size).has_point(control.get_global_transform_with_canvas().affine_inverse()*pointer)


func _tab_at(pointer: Vector2) -> int:
	for i in range(_tab_buttons.size()-1,-1,-1):
		if _tab_buttons[i].visible and _inside(_tab_buttons[i],pointer):return i
	return -1


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():return
	if is_instance_valid(_multi) and _multi.route_input(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and is_instance_valid(_drag_scroll):
		var local: Vector2 = _drag_scroll.get_global_transform_with_canvas().affine_inverse()*event.position
		var dy: float = local.y-_drag_from.y
		if absf(dy)>=10.0:
			_drag_scroll.scroll_vertical = roundi(_drag_start_v-dy)
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT:return
	if event.pressed:
		_pressed_tab = _tab_at(event.position)
		_press_outside = not _inside(_book,event.position)
		var sc := _rules if _selected==0 else _cards
		if _pressed_tab>=0 or _press_outside:
			get_viewport().set_input_as_handled()
		elif sc.visible and _inside(sc,event.position) and not _inside(sc.get_v_scroll_bar(),event.position):
			_drag_scroll = sc
			_drag_from = sc.get_global_transform_with_canvas().affine_inverse()*event.position
			_drag_start_v = sc.scroll_vertical
			get_viewport().set_input_as_handled()
	else:
		if is_instance_valid(_drag_scroll):get_viewport().set_input_as_handled()
		_drag_scroll = null
		if _pressed_tab>=0:
			get_viewport().set_input_as_handled()
			var tab := _pressed_tab
			_pressed_tab = -1
			if not event.canceled and tab==_tab_at(event.position):
				_tab_buttons[tab].grab_focus()
				_tab_buttons[tab].pressed.emit()
		if _press_outside:
			_press_outside = false
			get_viewport().set_input_as_handled()
			if not event.canceled and not _inside(_book,event.position):dismissed.emit()
