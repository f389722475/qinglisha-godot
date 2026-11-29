extends Control
## UiCltWarr:L1039–1242,1544–1913. Original tag ordering, no simulated inventory.
const ART := "lobby/collection_catalog/"
const TINT := Color("#d7c09c")
const TOP := Vector2(100,230)
const LARGE := Vector2(248,141)
const SMALL := Vector2(240,116)
const RIGHT := Vector2(159,129)
const LEFT_RAIL := Rect2(0,383,220,367)
const RIGHT_RAIL := Rect2(1169,156,165,558)

var tags: Dictionary = {}
var conditions: Dictionary = {}
var book: Dictionary = {}
var _country_available: Dictionary = {}
var family := "all"
var chosen := "all"
var _available: Dictionary = {}
var _hero_counts: Dictionary = {}
var _app: Control
var _changed: Callable
var _skin := false
var _rail: ScrollContainer
var _right: ScrollContainer
var _left_top: Control
var _rows: Dictionary = {}
var _tabs: Dictionary = {}


func build(host: Control, changed: Callable) -> void:
	_app = host
	_changed = changed
	var path: String = host.BASE+ART+"catalog-index.json"
	if FileAccess.file_exists(path):
		var source: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if source is Dictionary and int(source.get("schema",0))==1:
			tags = source.get("tags",{})
			conditions = source.get("conditions",{})
	book = preload("res://presentation/original_pc/front/collection_book_layout.gd").read(host.BASE)
	if not book.is_empty(): tags = book.tags
	size = host.DESIGN
	mouse_filter = MOUSE_FILTER_IGNORE
	_left_top = Control.new()
	_left_top.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_left_top)
	_rail = _scroll("CollectionPackages",LEFT_RAIL)
	_right = _scroll("CollectionSubgroups",RIGHT_RAIL)


func relayout(area: Rect2) -> void:
	# Native UiCltWarr:L1041,1171,1854–1880. The two lists are independent
	# rails, not columns inside one centered 1334pt plane.
	_left_top.position = area.position
	_rail.position = area.position+LEFT_RAIL.position
	_rail.size.y = area.size.y-LEFT_RAIL.position.y
	_right.position = Vector2(area.end.x-RIGHT_RAIL.size.x,RIGHT_RAIL.position.y)



func open_book(skin: bool, rows: Array[Dictionary], country: Dictionary) -> void:
	_skin = skin
	family = "all"
	chosen = "all"
	_available.clear()
	_country_available = country
	_hero_counts.clear()
	for row in rows:
		_available[str(row.id)] = true
		var hero := str(row.hero_id)
		_hero_counts[hero] = int(_hero_counts.get(hero,0))+1
	_rebuild_left()
	_rebuild_right()


func country_view(tag: String) -> bool:
	for id: String in tags:
		var spec: Dictionary = tags[id]
		if spec.get("country",false) and (id==tag or tag in spec.children):
			return true
	return false


func ordered_ids(tag: String) -> Array[String]:
	var seen: Dictionary = {}
	_add_ids(tag,seen)
	var result: Array[String] = []
	result.assign(seen.keys())
	return result


func _add_ids(tag: String, seen: Dictionary) -> void:
	var item: Dictionary = tags.get(tag,{})
	if item.is_empty() or item.remote: return
	for id: String in item.ids: seen[id] = true
	for group: Dictionary in item.groups:
		for id: String in group.ids: seen[id] = true
	for sub: String in item.children: _add_ids(sub,seen)


func _scroll(id: String, rect: Rect2) -> ScrollContainer:
	var n := ScrollContainer.new()
	n.name = id
	n.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	n.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	n.follow_focus = true
	add_child(n)
	n.position = rect.position
	n.size = rect.size
	return n


func _content(scroller: ScrollContainer, height: float) -> Control:
	for c: Node in scroller.get_children():
		if c is Control and not c is ScrollBar:
			scroller.remove_child(c)
			c.queue_free()
	var inner := Control.new()
	inner.mouse_filter = MOUSE_FILTER_IGNORE
	inner.custom_minimum_size = Vector2(scroller.size.x,height)
	scroller.add_child(inner)
	scroller.scroll_vertical = 0
	return inner


func _rebuild_left() -> void:
	for button: Button in _rows.values():
		if button.get_parent()==_left_top:
			_left_top.remove_child(button)
			button.queue_free()
	_rows.clear()
	var families: Array = tags.get("all",{}).get("children",[])
	var rail := _content(_rail,families.size()*83+16)
	var hot := "skinhot" if _skin else "hot"
	if tags.has(hot):
		_rows[hot] = _tab(_left_top,hot,TOP,LARGE,Vector2(204,105),1,_select_family.bind(hot))
		_app._tex(_rows[hot],ART+"tag_hot.png",Vector2(50,31),Vector2(100,78)).name = "CollectionHotRibbon"
	_rows["all"] = _tab(_left_top,"all",TOP+Vector2(0,105),LARGE,Vector2(204,105),1,_select_family.bind("all"))
	for i in families.size():
		var id: String = families[i]
		_rows[id] = _tab(rail,id,Vector2(100,42+i*83),SMALL,Vector2(212,83),2,_select_family.bind(id))
	_sync(_rows,family)


func _select_family(id: String) -> void:
	if family==id:
		_sync(_rows,family)
		return
	family = id
	var subs: Array = tags.get(id,{}).get("children",[])
	chosen = id
	if id!="all":
		for sub: String in subs:
			if not tags[sub].remote:
				chosen = sub
				break
	_sync(_rows,family)
	_rebuild_right()
	_changed.call()


func _rebuild_right() -> void:
	_tabs.clear()
	var subs: Array = ["all"] if family=="all" else tags.get(family,{}).get("children",[])
	var inner := _content(_right,maxf(subs.size()*82+12,_right.size.y))
	for i in subs.size():
		var id: String = subs[i]
		var y := 55.0+i*82 if subs.size()>1 else 219.0
		_tabs[id] = _tab(inner,id,Vector2(82,y),RIGHT,Vector2(154,78),3,_select_tab.bind(id))
	_sync(_tabs,chosen)


func _select_tab(id: String) -> void:
	if id==chosen:
		_sync(_tabs,chosen)
		return
	chosen = id
	_sync(_tabs,chosen)
	_changed.call()


func _tab(parent: Control, id: String, center: Vector2, extent: Vector2, touch: Vector2,
		level: int, click: Callable) -> Button:
	var tag: Dictionary = tags.get(id,{})
	var title := str(tag.get("name","全部"))
	var b: Button = _app._hit(parent,"CollectionTag%d_%s"%[level,id],title,center,touch,click,"MidButton")
	_app._tex(b,"",touch/2,extent).name = "TagPlate"
	b.set_meta("level",level)
	b.toggle_mode = true
	b.disabled = bool(tag.get("remote",false))
	var label := title.get_slice("·",1) if level==3 and "·" in title else title
	var single := level==2
	_text(b,label,29 if level==1 else (26 if single else 23),
		touch/2-Vector2(0,14 if not single else 0),Vector2(touch.x-6,39)).name = "TagCaption"
	if not single:
		_text(b,_count_line(id),18,touch/2+Vector2(0,19),Vector2(touch.x-10,27)).name = "TagCount"
	b.tooltip_text = title + (" · 未连接推荐数据" if b.disabled else (" · 本机可预览总数" if id=="all" else " · 本机预览 / 原版目录"))
	return b


func _count_line(id: String) -> String:
	if tags.get(id,{}).get("remote",false): return "未同步"
	if id=="all": return str(_available.size())+(" 款" if _skin else " 名")
	var sequence := ordered_ids(id)
	var present := 0
	var hot := id=="skinhot" or (family=="skinhot" and id!="all")
	for member in sequence:
		present += int(_hero_counts.get(member,0)) if _skin and not hot else int((_country_available if country_view(id) else _available).has(member))
	return str(present)+" 款" if _skin and not hot else "%d / %d"%[present,sequence.size()]


func _sync(buttons: Dictionary, selected: String) -> void:
	for id: String in buttons:
		var button := buttons[id] as Button
		var active := id==selected
		var level := int(button.get_meta("level"))
		var file := ("clt_lvl3_btn_fg" if active and id!="all" else "clt_lvl3_btn_off") if level==3 \
			else "btn_lvl%d_%d"%[level,2 if active else 1]
		var path: String = _app.BASE+ART+file+".png"
		var plate := button.get_node("TagPlate") as TextureRect
		plate.texture = load(path) if ResourceLoader.exists(path,"Texture2D") else null
		button.set_pressed_no_signal(active)
		button.modulate = Color(0.66,0.64,0.60) if button.disabled else Color.WHITE


func _text(parent: Control, title: String, fs: int, center: Vector2, span: Vector2) -> Label:
	var n: Label = _app._label(parent,title,fs,center,span)
	n.add_theme_color_override("font_color",TINT)
	n.add_theme_constant_override("outline_size",1)
	return n
