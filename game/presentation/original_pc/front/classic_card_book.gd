extends Control
## The offline MultiCardBookPanel branch. Data is a CardBook projection, not a
## dealable deck; no room, trial, privilege or generic card-action callback.

const Local := preload("res://appearance/local_resources.gd")
const ART := "res://assets/local/original_pc/classic_cardbooks/"
const LOCAL_ART := "original_pc/classic_cardbooks/"
const BOOK_ART := "original_pc/landlord_book/"
const TITLE := {0:"普通锦囊", 1:"武器", 2:"防具", 3:"坐骑", 5:"延时锦囊", 9:"宝物", 11:"势力锦囊"}
const CATEGORY := ["基本牌", "锦囊牌", "装备牌"]
const STEM := ["basic", "magic", "equip"]
const PAPER := Vector2(808,520)
const PAGE := Vector2(716,388)
const FACE := Vector2(136,182) * (135.0 / 136.0)
const PITCH := (PAGE.x - 46.0 - 36.0 - 135.0) / 3.0
const TIP_SIZE := Vector2(548,332)
const DRAG_SLOP := 50.0 # CtScrollView:739–745, per-axis on the pinned PC.
const LONG_PRESS_MS := 1500
# CtScrollView:21–28, 916, 945–968 and 1031–1079. Tween samples
# the constant deceleration continuously in Godot rather than at Lua ticks.
const COAST_MAX := 3750.0
const COAST_MIN := 500.0
const FRICTION := 200.0 / 0.04
const RELEASE_WINDOW_MS := 50
const EDGE_RETURN := 0.185 # 8 waits starting at 0.01s, adding 0.005s each.

static var _data: Dictionary = {}
static var _atlas: Texture2D
var _app: Control
var _scroll: ScrollContainer
var _group: Dictionary
var _section_key: String
var _cat := 0
var _buttons: Array[Button] = []
var _tab_paper: Array[TextureRect] = []
var _tab_glyph: Array[TextureRect] = []
var _cards: Array[TextureRect] = []
var _holder: Control
var _grid: Control
var _tip: NinePatchRect
var _tip_description: RichTextLabel
var _tip_closing := false
var _pressed := false
var _moved := false
var _down_at := Vector2.ZERO
var _last_y := 0.0
var _down_ms := 0
var _last_move_ms := 0
var _scroll_offset := 0.0
var _velocity := 0.0
var _release: Tween
var _tip_generation := 0


static func find_group(group: int) -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(ART+"groups.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ART+"groups.json"))
		if parsed is Dictionary:
			_data = parsed
	return _data.get("groups",{}).get(str(group),{})


func setup(app: Control, group: Dictionary, section_key: int, scroll: ScrollContainer) -> void:
	_app = app
	_group = group
	_section_key = str(section_key)
	_scroll = scroll
	name = "SourceMultiCardBook"
	size = PAPER
	mouse_filter = MOUSE_FILTER_IGNORE
	_nine(self, "SourceCardGridPaper", "original_pc/front/lobby/person_info/pub_dlg_content_bg.png",
		Rect2(41,77,726,388),20)
	for i in CATEGORY.size():
		var at := Vector2(77+i*151,21)
		_tab_paper.append(_sprite(self,"ActiveCategory",Local.get_local(LOCAL_ART+"public-label_tittle_bg.png"),Rect2(at,Vector2(151,56))))
		var button := _app._hit(self,"ClassicBookCategory%d" % i,CATEGORY[i],at+Vector2(75.5,41),
			Vector2(151,52),_choose.bind(i),"Label",false) as Button
		_buttons.append(button)
		_tab_glyph.append(_sprite(button,"SourceCategoryGlyph",null,Rect2(39.5,7,72,38)))
	_scroll.position = Vector2(41,77)
	_scroll.size = PAGE
	move_child(_scroll,1)
	_choose(0)


func _choose(cat: int) -> void:
	if _cat == cat and is_instance_valid(_holder):
		return
	stop_pointer()
	_cat = cat
	for i in CATEGORY.size():
		_tab_paper[i].visible = i==cat
		_tab_glyph[i].texture = Local.get_local(LOCAL_ART+"pub_cardType_%s_%s.png" % [STEM[i], "on" if i==cat else "off"])
	if is_instance_valid(_holder):
		_scroll.remove_child(_holder)
		_holder.queue_free()
	_holder = Control.new()
	_holder.mouse_filter = MOUSE_FILTER_IGNORE
	_scroll.add_child(_holder)
	_grid = Control.new()
	_grid.mouse_filter = MOUSE_FILTER_IGNORE
	_holder.add_child(_grid)
	_cards.clear()
	var index := 0
	var subgroup := -1
	var titles := 0
	for row: Dictionary in _group[str(cat+1)]:
		var sub := int(row.sub)
		if cat!=0 and sub!=subgroup and TITLE.has(sub):
			index = ceili(index/4.0)*4+4
			titles += 1
			var y := 106.0+((index>>2)-1)*190.0+60.0-(115.0*titles+(titles-1)*8.0)
			_sprite(_grid,"SourceGroupSeparator",Local.get_local(BOOK_ART+"pub_sub_title_bg.png"),Rect2(14.5,y,687,1))
			_label(_grid,TITLE[sub],24,Vector2(PAGE.x/2,y),Vector2(240,34),Color("#372b23"))
		subgroup = sub
		var at := Vector2(46+(index%4)*PITCH,106+(index>>2)*190-120*titles-FACE.y/2)
		var card := _face(_grid,row,at)
		card.set_meta("card_ids",row.ids)
		card.set_meta("stock_count",row.ids.size())
		card.set_meta("book_row",row)
		_cards.append(card)
		var badge := _sprite(card,"SourceCountBadge",Local.get_local(BOOK_ART+"pub_num_bg.png"),Rect2(4,115,53,22))
		var n := _label(badge,"x%d" % row.ids.size(),24,Vector2(29,11),Vector2(52,27),Color("#fff5b8"))
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		index += 1
	var height := 30.0+ceili(index/4.0)*190.0-8.0-titles*95.0
	_holder.custom_minimum_size = Vector2(PAGE.x-_scroll.get_v_scroll_bar().custom_minimum_size.x,height)
	_scroll.set_deferred("scroll_vertical",0)


func _face(parent: Control, row: Dictionary, at: Vector2) -> TextureRect:
	var rect: Array = _data.frames[row.art]
	if not is_instance_valid(_atlas):
		_atlas = Local.get_local(LOCAL_ART+"faces.png")
	var t := AtlasTexture.new()
	t.atlas = _atlas
	t.region = Rect2(rect[0],rect[1],rect[2],rect[3])
	t.filter_clip = true
	return _sprite(parent,"SourceBookCard%d" % int(row.ids[0]),t,Rect2(at,FACE))


func _show_tip(row: Dictionary) -> void:
	stop_pointer()
	_tip = _nine(self,"SourceCardBookTip","original_pc/skill_input/pubui_tip.9.png",
		Rect2((PAPER-TIP_SIZE)/2,TIP_SIZE),40)
	_tip.set_meta("print_id",int(row.ids[0]))
	_face(_tip,row,Vector2(43,36))
	var title := _label(_tip,row.name,32,Vector2(351,51),Vector2(318,45),Color.WHITE)
	title.add_theme_color_override("font_outline_color",Color.BLACK)
	title.add_theme_constant_override("outline_size",2)
	var desc := RichTextLabel.new()
	desc.name = "SourceCardBookDescription"
	desc.position = Vector2(201,92)
	desc.size = Vector2(300,160)
	desc.mouse_filter = MOUSE_FILTER_STOP
	desc.mouse_force_pass_scroll_events = false
	desc.add_theme_font_override("normal_font",load(_app.FONT) as Font)
	desc.add_theme_color_override("default_color",Color("#d7c09c"))
	desc.add_theme_font_size_override("normal_font_size",24)
	desc.text = row.desc[_section_key]
	_tip.add_child(desc)
	_tip_description = desc


func has_tip() -> bool:
	return is_instance_valid(_tip)


func close_tip() -> void:
	_tip_generation += 1
	_tip_closing = false
	if has_tip():
		remove_child(_tip)
		_tip.queue_free()
		_tip = null
		_tip_description = null


func _delayed_close() -> void:
	if _tip_closing: return
	_tip_closing = true
	var gen := _tip_generation
	await get_tree().create_timer(2.0/60.0).timeout
	if gen == _tip_generation: close_tip()


func route_input(event: InputEvent) -> bool:
	if has_tip():
		if event is InputEventMouseButton:
			if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and not event.canceled and not _inside(_tip,event.position):
				_delayed_close()
			# Retain wheel scrolling over the description, never the stock list.
			return event.button_index not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] or not _inside(_tip_description,event.position)
		return false

	if event is InputEventMouseMotion and _pressed:
		_drag(event.position)
		return true
	if not event is InputEventMouseButton: return false
	if event.button_index!=MOUSE_BUTTON_LEFT:
		if event.pressed and _inside(_scroll,event.position): stop_pointer()
		return false
	if event.pressed:
		if _buttons.any(func(b: Button): return _inside(b,event.position)) or not _inside(_scroll,event.position) or _inside(_scroll.get_v_scroll_bar(),event.position):
			stop_pointer()
			return false
		# Touching content catches a running fling before trying to select.
		var was_moving := _release!=null and _release.is_running()
		stop_pointer()
		_pressed = true
		_moved = was_moving
		_down_at = _local(event.position)
		_last_y = _down_at.y
		_down_ms = Time.get_ticks_msec()
		_last_move_ms = _down_ms
		_scroll_offset = _scroll.scroll_vertical
		return true
	if not _pressed: return false
	_drag(event.position)
	_pressed = false
	if _moved:
		_finish_scroll(event.canceled)
	elif not event.canceled and Time.get_ticks_msec()-_down_ms<=LONG_PRESS_MS and _inside(_scroll,event.position):
		# PC CardBookPanel looks up the release coordinate only after scroll's
		# clicked signal (not on press, long press or any moved sequence).
		for card in _cards:
			if _inside(card,event.position):
				_show_tip(card.get_meta("book_row"))
				break
	return true


func _drag(pointer: Vector2) -> void:
	var at := _local(pointer)
	var distance := (at-_down_at).abs()
	if distance.x>DRAG_SLOP or distance.y>DRAG_SLOP:
		_moved = true
	var delta := _last_y-at.y
	if not _moved or is_zero_approx(delta): return
	var now := Time.get_ticks_msec()
	var dt := maxf(float(now-_last_move_ms)/1000.0,1.0/60.0)
	_velocity = clampf(delta/dt,-COAST_MAX,COAST_MAX)
	_last_y = at.y
	_last_move_ms = now
	_set_offset(_scroll_offset+delta)


func _finish_scroll(canceled: bool) -> void:
	var limit := _limit()
	var edge := clampf(_scroll_offset,0,limit)
	if not is_equal_approx(_scroll_offset,edge):
		# Native overscroll springs back. Keep ticker and card hit boxes
		# attached to the same grid while the scrollbar remains at the edge.
		_release = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_release.tween_method(_set_offset,_scroll_offset,edge,EDGE_RETURN)
	elif not canceled and Time.get_ticks_msec()-_last_move_ms<=RELEASE_WINDOW_MS and absf(_velocity)>COAST_MIN:
		var duration := absf(_velocity)/FRICTION
		var slide := 0.5*_velocity*duration
		var target := clampf(edge+slide,0,limit)
		if not is_equal_approx(edge,target):
			_release = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_release.tween_method(_set_offset,edge,target,duration)


func _limit() -> float:
	var bar := _scroll.get_v_scroll_bar()
	return maxf(0,bar.max_value-bar.page)


func _set_offset(value: float) -> void:
	_scroll_offset = value
	var edge := clampf(value,0,_limit())
	_scroll.scroll_vertical = roundi(edge)
	_grid.position.y = (edge-value)*0.35 if _limit()>0 else 0


func stop_pointer() -> void:
	_pressed = false
	_moved = false
	_velocity = 0
	if _release!=null:
		_release.kill()
		_release = null
	if is_instance_valid(_grid): _grid.position.y = 0


func _local(p: Vector2) -> Vector2:
	return _scroll.get_global_transform_with_canvas().affine_inverse()*p


func _inside(control: Control, pointer: Vector2) -> bool:
	return control.visible and Rect2(Vector2.ZERO,control.size).has_point(control.get_global_transform_with_canvas().affine_inverse()*pointer)


func _nine(parent: Control,id: String,texture: String,rect: Rect2,margin: int) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.name = id
	n.texture = Local.get_local(texture)
	n.mouse_filter = MOUSE_FILTER_IGNORE
	n.position = rect.position
	n.size = rect.size
	for edge in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: n.set_patch_margin(edge,margin)
	parent.add_child(n)
	return n


func _sprite(parent: Control,id: String,texture: Texture2D,rect: Rect2) -> TextureRect:
	var n := TextureRect.new()
	n.name = id
	n.texture = texture
	n.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	n.mouse_filter = MOUSE_FILTER_IGNORE
	n.position = rect.position
	n.size = rect.size
	parent.add_child(n)
	return n


func _label(parent: Control,words: String,fs: int,at: Vector2,span: Vector2,ink: Color) -> Label:
	var n := _app._label(parent,words,fs,at,span) as Label
	n.add_theme_color_override("font_color",ink)
	n.add_theme_constant_override("outline_size",0)
	return n
