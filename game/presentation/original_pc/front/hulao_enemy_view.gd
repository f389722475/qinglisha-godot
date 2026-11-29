extends Control
## HulaoEnemyInfoDlg layout and card expansion, showing one installed historical
## configuration only. No server-season state, hero rule or match integration.
signal dismissed

const Archive := preload("res://presentation/original_pc/front/hulao_enemy_archive.gd")
const Prefs := preload("res://application/client_preferences.gd")
const ART := "activity_hulao_enemy/"
const CARD := Vector2(208,518)
const CARD_GAP := 10.0
const PANEL_X := 436.0
const PANEL_GAP := -20.0
const EXTRA_X := PANEL_X + PANEL_GAP
const BASE_ROW := 862.0 # 4*208 + 3*10
const TITLE := Vector2(464,99)
const CLOSE_HEIGHT := 40.0
const DURATION := 0.30
const DRAG_THRESHOLD := 10.0

var _app
var _shade: ColorRect
var _title: TextureRect
var _clip: Control
var _row: Control
var _scope: Label
var _hint: Label
var _cards: Array[Button] = []
var _panel: Control
var _expanded := -1
var _tween: Tween
var _goal_x := 0.0
var _blank_down := false
var _row_down := false
var _pressed_card := -1
var _origin := Vector2.ZERO
var _row_start_x := 0.0
var _dragged := false


static func available(base: String) -> bool:
	for name_ in ["img_hlg_qingdi.png","img_hlg_lvbu_bg.png","chr_detail_hp_4.png"]:
		if not ResourceLoader.exists(base+ART+name_):return false
	for entry: Dictionary in Archive.ROWS:
		if not ResourceLoader.exists(base+ART+entry.picture):return false
	return true


func setup(host) -> void:
	_app = host
	mouse_filter = MOUSE_FILTER_STOP
	_shade = ColorRect.new()
	_shade.name = "EnemyShade"
	_shade.color = Color(0,0,0,0.75)
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_shade)
	_title = _app._tex(self,"activity_hulao/img_hlg_title_02.png",Vector2.ZERO,TITLE)
	_title.name = "EnemyTitle"
	_label(_title,"敌情",32,TITLE/2,TITLE,"#ffeac9").add_theme_color_override("font_outline_color",Color("#6f2d06"))
	_clip = Control.new()
	_clip.name = "EnemyCardClip"
	_clip.clip_contents = true
	_clip.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_clip)
	_row = Control.new()
	_row.name = "EnemyCards"
	_row.mouse_filter = MOUSE_FILTER_IGNORE
	_clip.add_child(_row)
	for i in Archive.ROWS.size():
		_create_card(i)
	_hint = _label(self,"点击空白区域关闭",22,Vector2.ZERO,Vector2(620,CLOSE_HEIGHT),"#b1a79a")
	_hint.name = "EnemyCloseHint"
	_scope = _label(self,"原版 2026.10 虎牢关历史资料 · 不代表当前活动或本地演练规则",19,
		Vector2.ZERO,Vector2(950,28),"#f0d3ad")
	_scope.name = "EnemyArchiveScope"
	Prefs.live().motion_changed.connect(_reduce_motion)


func fit(area: Rect2) -> void:
	position = area.position
	size = area.size
	_shade.size = size
	var top := (size.y-TITLE.y-CARD.y-10.0-CLOSE_HEIGHT)/2.0
	_title.position = Vector2((size.x-TITLE.x)/2.0,top)
	_clip.position = Vector2(0.0,top+TITLE.y)
	_clip.size = Vector2(size.x,CARD.y)
	_hint.position = Vector2((size.x-_hint.size.x)/2.0,_clip.position.y+CARD.y+10.0)
	_scope.position = Vector2((size.x-_scope.size.x)/2.0,minf(size.y-_scope.size.y,_hint.position.y+CLOSE_HEIGHT))
	_reset_pointer()
	_finish_motion()


func _create_card(i: int) -> void:
	var info: Dictionary = Archive.ROWS[i]
	var face := _app._image_button(_row,"HulaoEnemyCard%d" % info.id,"%s，历史资料" % info.name,
		ART+info.picture,CARD/2,CARD,_toggle.bind(i)) as Button
	_cards.append(face)
	var vertical := "\n".join(String(info.name).split("",false))
	var name_label := _label(face,vertical,25,Vector2(176,22+47.5),Vector2(60,95),"#fff7e0")
	name_label.add_theme_color_override("font_outline_color",Color("#62351a"))
	name_label.add_theme_constant_override("line_spacing",-7)
	name_label.name = "EnemyPrintedName"
	var art := load(_app.BASE+ART+"chr_detail_hp_4.png") as Texture2D
	var icon_size := art.get_size()*0.7
	_app._tex(face,ART+"chr_detail_hp_4.png",Vector2(175,127+icon_size.y/2),icon_size).name = "EnemyPrintedHpIcon"
	_label(face,"x%d" % info.hp,25,Vector2(175,127+icon_size.y+13),Vector2(55,28),"#32ff21").name = "EnemyPrintedHp"


func _toggle(i: int) -> void:
	if _tween != null:return
	if _expanded==i:
		_expanded = -1
		_begin_motion()
		return
	# expandMode 2: switching entries collapses the old one instantly.
	if _expanded>=0:
		_expanded = -1
		_finish_motion()
	_expanded = i
	_build_panel(i)
	_begin_motion()


func _build_panel(i: int) -> void:
	_panel = Control.new()
	_panel.name = "EnemyExpandedPanel"
	_panel.mouse_filter = MOUSE_FILTER_IGNORE
	_panel.size = Vector2(PANEL_X,CARD.y)
	_panel.position.x = _panel_x(i)
	_row.add_child(_panel)
	_row.move_child(_panel,0) # Native panel is below the overlapping portrait.
	_app._tex(_panel,ART+"img_hlg_lvbu_bg.png",_panel.size/2,_panel.size).name = "EnemyExpandedBackdrop"
	var sc := ScrollContainer.new()
	sc.name = "EnemyDescriptionScroll"
	sc.position = Vector2(23,10)
	sc.size = Vector2(400,CARD.y-20)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_panel.add_child(sc)
	var texts := VBoxContainer.new()
	texts.name = "EnemySpellDescriptions"
	texts.custom_minimum_size.x = sc.size.x
	texts.add_theme_constant_override("separation",30)
	sc.add_child(texts)
	for entry: Dictionary in Archive.ROWS[i].spells:
		var group := VBoxContainer.new()
		group.add_theme_constant_override("separation",0)
		texts.add_child(group)
		_label(group,"【%s】" % entry.name,24,Vector2.ZERO,Vector2.ZERO,"#ff9d1d").horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var desc := _label(group,entry.description,24,Vector2.ZERO,Vector2.ZERO,"#f0d3ad")
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.scale.x = 0.001


func _begin_motion() -> void:
	_goal_x = _focus_x()
	if Prefs.live().motion != "full":
		_finish_motion()
		return
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_LINEAR)
	for i in _cards.size():
		_tween.tween_property(_cards[i],^"position:x",_card_x(i),DURATION)
	_tween.tween_property(_row,^"position:x",_goal_x,DURATION)
	_tween.tween_property(_panel,^"scale:x",1.0 if _expanded>=0 else 0.001,DURATION)
	_tween.finished.connect(_finish_motion)


func _finish_motion() -> void:
	if _tween!=null:
		_tween.kill()
		_tween = null
	if _expanded<0 and is_instance_valid(_panel):
		_row.remove_child(_panel)
		_panel.queue_free()
		_panel = null
	if is_instance_valid(_panel):
		_panel.position.x = _panel_x(_expanded)
		_panel.scale.x = 1.0
	for i in _cards.size():
		_cards[i].position.x = _card_x(i)
	_row.position.x = _focus_x()


func _reduce_motion() -> void:
	if Prefs.live().motion!="full" and _tween!=null:
		_finish_motion()


func _row_width() -> float:
	return BASE_ROW+(EXTRA_X if _expanded>=0 else 0.0)


func _card_x(i: int) -> float:
	return i*(CARD.x+CARD_GAP)+(EXTRA_X if _expanded>=0 and i>_expanded else 0.0)


func _panel_x(i: int) -> float:
	return _card_x(i)+CARD.x+PANEL_GAP


func _focus_x() -> float:
	# HulaoEnemyInfoDlg:223–255 computes center or minimum scroll necessary
	# to keep the selected portrait and its panel inside the clipped view.
	if _row_width()<=_clip.size.x:
		return (_clip.size.x-_row_width())/2.0
	if _expanded<0:return 0.0
	return clampf(minf(-_card_x(_expanded),_clip.size.x-_panel_x(_expanded)-PANEL_X-10.0),
		_clip.size.x-_row_width(),0.0)


func _label(parent: Control, value: String, pixels: int, center: Vector2, extent: Vector2, ink: String) -> Label:
	var label := _app._label(parent,value,pixels,center,extent) as Label
	label.add_theme_color_override("font_color",Color(ink))
	label.add_theme_constant_override("outline_size",2)
	return label


func _reset_pointer() -> void:
	_blank_down = false
	_row_down = false
	_pressed_card = -1
	_dragged = false


func _over(node: Control, pointer: Vector2) -> bool:
	return Rect2(Vector2.ZERO,node.size).has_point(node.get_global_transform_with_canvas().affine_inverse()*pointer)


func _card_at(pointer: Vector2) -> int:
	if _over(_clip,pointer):
		for i in range(_cards.size()-1,-1,-1):
			if _over(_cards[i],pointer):return i
	return -1


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():return
	if event is InputEventMouseMotion and _row_down:
		var dx: float = (get_global_transform_with_canvas().affine_inverse()*event.position).x-_origin.x
		if absf(dx)>=DRAG_THRESHOLD: _dragged = true
		if _dragged and _tween==null and _row_width()>_clip.size.x:
			_row.position.x = clampf(_row_start_x+dx,_clip.size.x-_row_width(),0.0)
		return
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT:return
	var pointer: Vector2 = event.position
	if event.pressed:
		_reset_pointer()
		_pressed_card = _card_at(pointer)
		var in_panel := is_instance_valid(_panel) and _over(_clip,pointer) and _over(_panel,pointer)
		_blank_down = _pressed_card<0 and not in_panel and not _over(_title,pointer) and not _over(_scope,pointer)
		_row_down = _pressed_card>=0
		_origin = get_global_transform_with_canvas().affine_inverse()*pointer
		_row_start_x = _row.position.x
		if _row_down or _blank_down:get_viewport().set_input_as_handled()
	elif _blank_down or _row_down:
		get_viewport().set_input_as_handled()
		var close := _blank_down
		var pick := _pressed_card if not _dragged and _pressed_card==_card_at(pointer) else -1
		_reset_pointer()
		if event.canceled:return
		if close:
			dismissed.emit()
		elif pick>=0:
			_cards[pick].grab_focus()
			_toggle(pick)
