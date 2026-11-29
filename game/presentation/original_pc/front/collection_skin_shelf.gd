extends Control
## Collect_Detail_ChrAndSkin:L7490–7525,7560–7692,9082–9156: clipped skin table.
signal surface_clicked

# L7560/L7658–7670: the backdrop and the table are separate rects.
const BACKDROP := Rect2(647,415,630,272)
const VIEW := Rect2(25,-8,540,280)

const Skins := preload("res://appearance/pc_skin_catalog.gd")
const Assets := preload("res://appearance/local_resources.gd")
const Badge := preload("res://presentation/original_pc/front/collection_shelf_badge.gd")
const Prefs := preload("res://application/client_preferences.gd")
const ART := "lobby/skin_shelf/"
const CELL := 180.0
const CARD := Vector2(164,247)
const SCALE_SELECTED := 146.0/164.0
const SCALE_IDLE := 132.0/164.0
const DRAG_THRESHOLD := 7.0
static var _index: Dictionary
static var _loaded := false

var _lane: Control
var _row: Control
var _viewport: Control
var _badges: Array[Badge] = []
var _side_enabled := true
var _back_hint: TextureRect
var _forward_hint: TextureRect
var _entries: Array[Dictionary] = []
var _buttons: Array[Button] = []
var _current := ""
var _dragging := false
var _down := false
var _pressed := -1
var _origin := Vector2.ZERO
var _offset := 0.0
var _start_offset := 0.0


func build(host: Control, hero: String, selected: String, portrait: String, preview: Callable) -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	_current = selected
	# The viewport stays put; the original shelf skin and cards slide inside it.
	_lane = Control.new()
	_lane.name = "SkinShelfLane"
	_lane.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_lane)
	_lane.size = size
	var plate := NinePatchRect.new()
	plate.name = "SkinShelfBackdrop"
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	plate.texture = load(host.BASE+ART+"chr_detail_skin_list_bg.png")
	# Cocos default scale9 insets are the outer thirds of the stock sprite.
	plate.patch_margin_left = 51
	plate.patch_margin_right = 51
	plate.patch_margin_top = 31
	plate.patch_margin_bottom = 32
	_lane.add_child(plate)
	plate.size = size
	_viewport = Control.new()
	_viewport.name = "SkinShelfViewport"
	_viewport.mouse_filter = MOUSE_FILTER_IGNORE
	_viewport.clip_contents = true
	_lane.add_child(_viewport)
	_viewport.position = VIEW.position
	_viewport.size = VIEW.size
	_row = Control.new()
	_row.name = "SkinShelfCards"
	_row.mouse_filter = MOUSE_FILTER_IGNORE
	_viewport.add_child(_row)
	_row.size.y = VIEW.size.y
	if not portrait.is_empty():
		var label := "国战形象" if hero.begins_with("gz_") else "经典形象"
		_entries.append({"skin":"","title":label,"path":portrait,"grade":1})
	var available := Skins.variants(hero)
	var index := _read_index(host.BASE)
	var grades: Dictionary = index.get("grades",{})
	var rows: Dictionary = index.get("skins_by_hero",{})
	var ids: Array = available.keys() if index.is_empty() else rows.get(str(Skins.native_id(hero)),[])
	for key: String in ids:
		if not available.has(key): continue
		var skin := Skins.lookup(hero,key)
		var path := Assets.path_for(skin.get("picture",""))
		if path.is_empty() or not ResourceLoader.exists(path,"Texture2D"): continue
		var flags: Array = Badge.index(host.BASE).get("badges",{}).get(key,[0,0])
		_entries.append({"skin":key,"title":str(skin.get("name",key)),"path":path,
			"grade":int(grades.get(key,1)), "festival":int(flags[0]), "motion_version":int(flags[1])})
	var selected_index := 0
	for i in _entries.size():
		if str(_entries[i].skin)==_current: selected_index = i
		_mount_card(host,i,preview)
	_row.size.x = CELL*_entries.size()
	_back_hint = host._tex(_lane,ART+"chr_detail_skin_list_arrow.png",Vector2(16,136),Vector2(32,71))
	_back_hint.name = "SkinShelfLeftHint"
	_back_hint.flip_h = true
	_forward_hint = host._tex(_lane,ART+"chr_detail_skin_list_arrow.png",Vector2(size.x-16,136),Vector2(32,71))
	_forward_hint.name = "SkinShelfRightHint"
	# Native mask is on contentNode, not on the vertically moving background.
	host._tex(self,Badge.ART+"chr_detail_mark.png",Vector2(315,256),Vector2(629,33)).name = "SkinShelfFade"
	Prefs.live().motion_changed.connect(_sync_badges)
	visibility_changed.connect(_sync_badges)
	_move(CELL*selected_index)
	_sync_selection()


static func _read_index(base: String) -> Dictionary:
	if not _loaded:
		_loaded = true
		var path := base + ART + "shelf-index.json"
		if FileAccess.file_exists(path):
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if v is Dictionary and int(v.get("schema",0))==1: _index = v
	return _index


func _mount_card(host: Control, i: int, preview: Callable) -> void:
	var entry := _entries[i]
	var title: String = entry.title
	var key: String = entry.skin
	var extent := Vector2(CELL,VIEW.size.y)
	var button: Button = host._hit(_row,"CollectionSwatch_"+("base" if key.is_empty() else key),
		title,Vector2(CELL*(i+0.5),VIEW.size.y*0.5),extent,_pick.bind(i,preview),"",false)
	button.tooltip_text = title
	var art := Control.new()
	art.name = "SwatchArt"
	art.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(art)
	art.size = CARD
	# Native cell origin is centered. Frame CENTER_BOTTOM is (0,-124).
	art.pivot_offset = Vector2(CARD.x/2,CARD.y-124)
	art.position = extent/2-art.pivot_offset
	var grade := clampi(int(entry.grade),1,5)
	host._tex(art,ART+"skinFrm%d.png"%grade,CARD/2,CARD).name = "SwatchFrame"
	var texture := load(entry.path) as Texture2D
	var native_face := texture.get_size()
	# Child FACE center-bottom +12, exact original small-picture extent.
	var portrait: TextureRect = host._tex(art,"",Vector2(CARD.x/2,CARD.y-12-native_face.y/2),native_face)
	portrait.texture = texture
	portrait.name = "SwatchPortrait"
	var caption_center := CARD - Vector2(10+31,10+28)
	var name_plate: TextureRect = host._tex(art,ART+"skinNameBg.png",caption_center,Vector2(62,56))
	name_plate.name = "SwatchNamePlate"
	name_plate.clip_contents = true
	var face_name := title.get_slice("*",0).left(4)
	if face_name.length()>2: face_name = face_name.left(2)+"\n"+face_name.substr(2)
	var caption: Label = host._label(name_plate,face_name,24,name_plate.size/2,name_plate.size)
	caption.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	caption.grow_vertical = GROW_DIRECTION_BOTH
	caption.name = "CardCaption"
	caption.clip_text = true
	caption.add_theme_constant_override("line_spacing",-2)
	caption.add_theme_constant_override("outline_size",0)
	caption.add_theme_color_override("font_color",Color8(205,184,150))
	if not key.is_empty():
		_grade_badge(host,art,i,grade,int(entry.get("festival",0)))
		# This is the original availability mark, not the owned/live skin renderer.
		if int(entry.get("motion_version",0))>0:
			_animated_badge(host,art,i,"dongtai","SwatchDynamicMark",Vector2(144,CARD.y/2-20),1.0,false)
	var mask: TextureRect = host._tex(art,ART+"chr_detail_skin_selected_mask.png",CARD/2,CARD)
	mask.name = "SelectionMask"
	mask.visible = false
	button.focus_entered.connect(_reveal.bind(i))
	_buttons.append(button)


func _grade_badge(host: Control, art: Control, cell: int, grade: int, festival: int) -> void:
	if festival>0:
		var name := Badge.ART+"skinFestivalIcon%d.png" % festival
		if not ResourceLoader.exists(host.BASE+name,"Texture2D"): return
		var texture: Texture2D = load(host.BASE+name)
		var span := texture.get_size()*0.65
		var plate: TextureRect = host._tex(art,name,Vector2(120,13),span)
		plate.name = "SwatchFestivalGrade"
		var effect := Badge.new()
		art.add_child(effect)
		effect.position = Vector2(120,13)
		effect.scale *= 0.65
		effect.add_festival_particles(host.BASE)
		_register_badge(effect,cell)
	elif grade in [2,3]:
		var path := ART+"skinGrade%d.png" % grade
		var texture: Texture2D = load(host.BASE+path)
		var span := texture.get_size()*0.65
		host._tex(art,path,Vector2(100,7)+span/2,span).name = "SwatchGrade"
	elif grade==4:
		_animated_badge(host,art,cell,"shishi","SwatchGrade",Vector2(130,39),0.65,true)


func _animated_badge(host: Control, art: Control, cell: int, clip: String, id: String,
		origin: Vector2, zoom: float, repeats: bool) -> void:
	var effect := Badge.new()
	effect.name = id
	if not effect.mount(host.BASE,clip,repeats):
		effect.free()
		return
	art.add_child(effect)
	effect.position = origin
	effect.scale = Vector2.ONE*zoom
	_register_badge(effect,cell)


func _register_badge(effect: Badge, cell: int) -> void:
	effect.set_meta("shelf_cell",cell)
	_badges.append(effect)


func _sync_badges() -> void:
	if not is_instance_valid(_lane): return
	var run: bool = _side_enabled and is_visible_in_tree() and Prefs.live().motion=="full"
	for effect: Badge in _badges:
		var left := float(effect.get_meta("shelf_cell"))*CELL-_offset
		effect.set_active(run and left+CELL>0.0 and left<VIEW.size.x)


func _pick(i: int, preview: Callable) -> void:
	surface_clicked.emit()
	var entry := _entries[i]
	if _current==entry.skin: return
	_current = entry.skin
	_sync_selection()
	preview.call(entry.skin,entry.path,entry.title)


func _sync_selection() -> void:
	for i in _buttons.size():
		var art := _buttons[i].get_node("SwatchArt") as Control
		var selected: bool = _entries[i].skin==_current
		art.scale = Vector2.ONE * (SCALE_SELECTED if selected else SCALE_IDLE)
		art.get_node("SelectionMask").visible = selected and not _current.is_empty()


func _limit() -> float:
	return maxf(0.0,CELL*_entries.size()-VIEW.size.x)


func _move(target: float) -> void:
	_offset = clampf(target,0,_limit())
	_row.position.x = -_offset
	_back_hint.visible = _offset>0.01
	_forward_hint.visible = _offset<_limit()-0.01
	_sync_badges()


func _reveal(i: int) -> void:
	# Keyboard focus can reach a clipped entry; keep enough of its hit box visible.
	var start := CELL*i
	var stop := start+CELL
	if start<_offset:
		_move(start)
	elif stop>_offset+VIEW.size.x:
		_move(stop-VIEW.size.x)


func set_fold_drop(drop: float) -> void:
	_lane.position.y = drop


func set_surface_enabled(enabled: bool) -> void:
	_side_enabled = enabled
	set_process_input(enabled)
	_sync_badges()
	if not enabled:
		_down = false
		_dragging = false
		_pressed = -1


func _on_surface(pointer: Vector2) -> bool:
	return Rect2(Vector2.ZERO,size).has_point(pointer) and pointer.y>=_lane.position.y


func _which(pointer: Vector2) -> int:
	if not _on_surface(pointer):return -1
	var lane_point := pointer-_lane.position
	if _back_hint.visible and _back_hint.get_rect().has_point(lane_point):return -1
	if _forward_hint.visible and _forward_hint.get_rect().has_point(lane_point):return -1
	if not _viewport.get_rect().has_point(lane_point):return -1
	var row_point := lane_point-_viewport.position-_row.position
	var i := floori(row_point.x/CELL)
	return i if i>=0 and i<_buttons.size() and _buttons[i].get_rect().has_point(row_point) else -1


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():return
	if not (event is InputEventMouseMotion or event is InputEventMouseButton):return
	var pointer: Vector2 = get_global_transform_with_canvas().affine_inverse()*event.position
	if event is InputEventMouseMotion:
		if not _down:return
		var dx := pointer.x-_origin.x
		if pointer.distance_to(_origin)>=DRAG_THRESHOLD: _dragging=true
		if _dragging:
			_move(_start_offset-dx)
			get_viewport().set_input_as_handled()
		return
	if event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed and _on_surface(pointer):
			_down=true
			_dragging=false
			_pressed=_which(pointer)
			_origin=pointer
			_start_offset=_offset
			get_viewport().set_input_as_handled()
		elif not event.pressed and _down:
			var click: bool = not _dragging and pointer.distance_to(_origin)<DRAG_THRESHOLD and not event.canceled and _on_surface(pointer)
			var pick := _pressed if click and _pressed==_which(pointer) else -1
			_down=false
			get_viewport().set_input_as_handled()
			if pick>=0:
				_buttons[pick].grab_focus()
				_buttons[pick].pressed.emit()
			elif click:
				surface_clicked.emit()
	elif event.pressed and _on_surface(pointer):
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_LEFT,MOUSE_BUTTON_WHEEL_RIGHT]:
			var step := -CELL if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_LEFT] else CELL
			_move(_offset+step)
			get_viewport().set_input_as_handled()
