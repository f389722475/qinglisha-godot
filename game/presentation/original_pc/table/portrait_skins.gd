extends Control
## PickSkinDlg type 2: installed local art only; it is not a lobby inventory or a purchase flow.
const A:=preload("res://presentation/original_pc/table/portrait_art.gd")
const C:=preload("res://content/identity_catalog.gd")
const PC:=preload("res://appearance/pc_skin_catalog.gd")
const Faces:=preload("res://appearance/skin_library.gd")
const P:=preload("res://application/client_preferences.gd")
const Badge:=preload("res://presentation/original_pc/table/portrait_badge.gd")
const SkinPreview:=preload("res://presentation/original_pc/table/skin_motion_preview.gd")
const CAMPS:={"魏":"wei","蜀":"shu","吴":"wu","群":"qun","神":"shen","野":"ye","魔":"mo"}
signal chosen(id:String)
const CARD:=Vector2(164,247)
const STEP:=184.0 # UITableView cell width plus 10 on either side
var _scroll:=ScrollContainer.new()
var _items:=Control.new()
var _hint:Label
var _left:TextureButton
var _right:TextureButton
var _entry:Tween
var _hero:=""
var _profile:Dictionary
var _ids:Array[String]=[]
var _started:=false
var _from_shortcut:=true
var _down_x:=0.0
var _dragged:=false
var _dragging:=false
var _at_scroll:=0

static func available(hero:String)->Array[String]:
	var keys:Array[String]=[]
	for id:String in PC.variants(hero):
		var path:=A.Res.path_for(PC.lookup(hero,id).get("picture",""))
		if not path.is_empty() and ResourceLoader.exists(path):keys.append(id)
	return keys

func present(player:Dictionary,ids:Array[String],from_shortcut:=true)->void:
	name="PCPickSkin";mouse_filter=MOUSE_FILTER_IGNORE
	_hero=player.hero;_profile=C.player_profile(player);_from_shortcut=from_shortcut
	_ids.assign(ids)
	var grades:Dictionary=A.catalog().get("skins",{})
	var index:Dictionary={}
	for i in _ids.size():index[_ids[i]]=i
	_ids.sort_custom(func(x:String,y:String)->bool:
		var a:Array=grades.get(x,[1,0,0]);var b:Array=grades.get(y,[1,0,0])
		var aw:=int(a[0])*100+int(a[1])*10;var bw:=int(b[0])*100+int(b[1])*10
		return aw>bw if aw!=bw else index[x]<index[y])
	_ids.append("") # 原画／经典皮肤，local skin id 0
	add_child(_scroll);_scroll.name="SkinStrip"
	_scroll.mouse_filter=MOUSE_FILTER_STOP;_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	_scroll.add_child(_items);_items.mouse_filter=MOUSE_FILTER_PASS
	_items.custom_minimum_size=Vector2(_ids.size()*STEP,317)
	for i in _ids.size():
		var b:=_card(_items,_ids[i],Vector2(10+i*STEP,47))
		b.pressed.connect(_pick.bind(_ids[i]))
	_scroll.get_h_scroll_bar().value_changed.connect(func(_v:float)->void:_arrows())
	var arrow:=A.texture("personui_tag")
	_left=A.hit(self,"Previous","向前翻页",arrow,Vector2.ZERO,arrow.get_size()*0.6)
	_right=A.hit(self,"Next","向后翻页",arrow,Vector2.ZERO,arrow.get_size()*0.6)
	_right.flip_h=true
	_left.pressed.connect(_step.bind(-1));_right.pressed.connect(_step.bind(1))
	_hint=A.label(self,"请选择你要使用的皮肤",Vector2.ZERO,Vector2(500,33),22,Color("fdf4e6"))
	resized.connect(_layout);_layout()
	_start.call_deferred()

func _card(parent:Control,id:String,at:Vector2)->TextureButton:
	var meta:Dictionary=PC.lookup(_hero,id);var grades:Dictionary=A.catalog().get("skins",{})
	var grade:=clampi(int(grades.get(id,[1,0,0])[0]),1,6)
	var nm:=str(meta.get("name","经典形象")).get_slice("*",0)
	var b:=A.hit(parent,"Skin_"+("default" if id=="" else id),nm,A.texture("skinFrm%d"%grade),at,CARD)
	var dynamic_frame := A.dynamic_skin_frame(_hero, id)
	if dynamic_frame != null:
		b.texture_normal = null
		var extent := dynamic_frame.get_size()
		A.pic(b, dynamic_frame, Vector2((CARD.x-extent.x)*0.5, CARD.y-extent.y)).name = "NativeDynamicSkinFrame"
	var tex:=Faces.portrait(_hero,id)
	if tex!=null:
		var face:=A.pic(b,tex,Vector2((CARD.x-tex.get_width())*0.5,CARD.y-13-tex.get_height()))
		SkinPreview.bind_card(face,_hero,id,_scroll,str(_profile.get("faction","")))
	var emblem:=A.texture("chrfrm_"+str(CAMPS.get(_profile.get("faction",""),"qun"))+"_country")
	if emblem!=null:A.pic(b,emblem,Vector2.ZERO,emblem.get_size()*0.4)
	var who:=str(_profile.get("name",""))
	for i in who.length():A.label(b,who[i],Vector2(11,48+i*23),Vector2(28,29),24)
	var badge:=Badge.new();badge.name="SourceBadge";b.add_child(badge)
	badge.show_badge(grade,int(grades.get(id,[1,0,0])[2]))
	var plate:=A.texture("skinNameBg")
	if tex!=null:
		var right:=(CARD.x+tex.get_width())/2+2
		var pos:=Vector2(right-plate.get_width(),CARD.y-10-plate.get_height())
		A.pic(b,plate,pos)
		var short_name:=nm.left(4)
		var stamp:=A.label(b,short_name.left(2)+("\n"+short_name.substr(2) if short_name.length()>2 else ""),pos,plate.get_size(),24,Color("cdb896"))
		stamp.add_theme_constant_override("line_spacing",-3);stamp.add_theme_constant_override("outline_size",0)
	if id==P.live().skin_for(_hero):
		var check:=A.texture("public_had_get_reawred")
		A.pic(b,check,Vector2((CARD.x-(tex.get_width() if tex else CARD.x))*0.5,CARD.y-check.get_height()))
	return b

func _pick(id:String)->void:
	if _started and not _dragged:chosen.emit(id)

func _layout()->void:
	if _hint==null:return
	var span:=minf(maxf(size.x-140,164),_ids.size()*(CARD.x+32))
	_scroll.size=Vector2(span,317);_scroll.position=(size-_scroll.size)*0.5
	_left.position=Vector2(12,(size.y-_left.size.y)/2)
	_right.position=Vector2(size.x-12-_right.size.x,(size.y-_right.size.y)/2)
	_hint.position=Vector2((size.x-_hint.size.x)/2,size.y-50-_hint.size.y)
	_arrows()

func _start()->void:
	if not is_inside_tree():return
	if P.live().motion != "full":
		_started = true
		return
	# Animate the real cards. A second static strip used to sit above them
	# after the entrance, then disappear and look like a second refresh.
	var start:=size-Vector2(200,200) if _from_shortcut else size*0.5+Vector2(-200,100)
	_entry=create_tween().set_parallel(true)
	for i in mini(_items.get_child_count(),7):
		var card := _items.get_child(i) as Control
		var target := card.position
		card.position = start - _scroll.position - CARD * 0.5
		card.modulate.a = 0
		_entry.tween_property(card,"position",target,0.3)
		_entry.tween_property(card,"modulate:a",1.0,0.3)
	_entry.chain().tween_callback(func()->void:
		_started = true
		for preview: Control in _items.find_children("SkinMotionPreview", "", true, false):
			preview._refresh())

func _arrows()->void:
	if _left==null:return
	var max_scroll:=_items.custom_minimum_size.x-_scroll.size.x
	_left.visible=max_scroll>0 and _scroll.scroll_horizontal>0
	_right.visible=max_scroll>0 and _scroll.scroll_horizontal<max_scroll-1

func _step(dir:int)->void:
	_scroll.scroll_horizontal+=roundi(dir*maxf(STEP,_scroll.size.x-STEP))

func _input(e:InputEvent)->void:
	if not is_visible_in_tree():return
	var point:=_scroll.get_local_mouse_position()
	var inside:=Rect2(Vector2.ZERO,_scroll.size).has_point(point)
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed:
				_dragging=inside;_dragged=false;_down_x=point.x;_at_scroll=_scroll.scroll_horizontal
			else:_dragging=false
		elif e.pressed and inside and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_scroll.scroll_horizontal+=roundi((-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1)*STEP)
			get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion and _dragging:
		var dx:=point.x-_down_x
		if absf(dx)>8:_dragged=true
		if _dragged:_scroll.scroll_horizontal=_at_scroll-roundi(dx)
