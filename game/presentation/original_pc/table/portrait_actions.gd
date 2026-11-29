extends Control
## GeneralShortcutOpView.lua. Gameplay normally uses SingleMode; explicit reference
## previews may supply ordinary military room capabilities without switching rules.
## All displayed information is a projection handed to us by the board, never the rules kernel.
const A:=preload("res://presentation/original_pc/table/portrait_art.gd")
const Details:=preload("res://presentation/original_pc/table/portrait_details.gd")
const Skins:=preload("res://presentation/original_pc/table/portrait_skins.gd")
const P:=preload("res://application/client_preferences.gd")
const Army:=preload("res://content/pc_military_identity.gd")
const PC:=preload("res://appearance/pc_skin_catalog.gd")
const ORIGIN:=Vector2(87.5,87.375) # (w / 2, h * .625) in native bottom-up coordinates
const INFO:=["Info","武将信息","PJ_btn_wujiangxinxi"]
const SKIN:=["Skin","换肤","PJ_btn_huanpifu"]
const MUTE:=["Mute","屏蔽","PJ_btn_pinbi2"]
const WORDS:=["Phrase","台词","PJ_btn_taici"]
const EMOTE:=["Emote","动态表情","PJ_btn_dtbq"]
const FLOWER:=["Flower","送花","PJ_btn_songhua"]
const EGG:=["Egg","砸蛋","PJ_btn_zadan"]
const ALL_FLOWERS:=["AllFlowers","全场送花","PJ_btn_quanchangsonghua"]
signal tiny_button
signal skin_requested(hero: String, id: String)
signal tip_requested(value:String)
var stage:=""
var seat_index:=-1
var _source:Control
var _canvas:Control
var _p:Dictionary
var _mode:=""
var _present:Array[TextureButton]=[]
var _tween:Tween
var _lifetime:SceneTreeTimer
var _busy:=false
var _outside_down:=false

func _ready()->void:
	name="PCPortraitActions";z_index=36
	# For a modal, the board blocks gameplay input; this child remains clickable.
	mouse_behavior_recursive = MOUSE_BEHAVIOR_ENABLED
	focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
	mouse_filter=MOUSE_FILTER_STOP;set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_layout)
	hide()

func dismiss()->void:
	if _tween!=null:_tween.kill();_tween=null
	_stop_lifetime()
	if is_instance_valid(_canvas):
		remove_child(_canvas);_canvas.queue_free()
	_canvas=null;_present.clear();_outside_down=false;_busy=false
	stage="";seat_index=-1;_p={};_source=null;hide();set_process(false)

func _reset_canvas()->void:
	if _tween!=null:_tween.kill();_tween=null
	_stop_lifetime()
	if is_instance_valid(_canvas):
		remove_child(_canvas);_canvas.queue_free()
	_canvas=Control.new();_canvas.mouse_filter=MOUSE_FILTER_IGNORE;add_child(_canvas)
	_present.clear();_outside_down=false;_busy=false

static func entries(own:bool,chat:bool=false,praise:bool=false,free_flower:bool=false)->Array:
	# Positions are the native getTargetPos list, converted from bottom-left to top-left.
	var count:=2+(int(chat)*2+int(praise and free_flower) if own else int(praise)*2)
	var pos:=[Vector2(87.5,48),Vector2(155,123),Vector2(20,123),Vector2(87.5,188),Vector2(87.5,213)]
	if count==5:
		pos=[Vector2(87.5,48),Vector2(155,113),Vector2(20,113),Vector2(47.5,188),Vector2(127.5,188)]
	var list:Array=[[INFO,pos[0]]]
	if own:
		list.append([SKIN,pos[1]])
		if chat:list.append([WORDS,pos[2]]);list.append([EMOTE,pos[3] if count<=4 else pos[4]])
		if praise and free_flower:list.append([ALL_FLOWERS,pos[1] if count==4 else pos[3]])
	else:
		if praise:list.append([FLOWER,pos[2]]);list.append([EGG,pos[1]])
		list.append([MUTE,pos[3] if count<=4 else pos[4]])
	return list

func show_face(index:int,anchor:Control,player:Dictionary,mode:String,held:bool,room_preview:=false)->void:
	dismiss();_source=anchor;seat_index=index;_p=player.duplicate(true);_mode=mode
	show()
	focus_mode=FOCUS_ALL;grab_focus()
	if held:_open_info();return
	stage="shortcut";_reset_canvas();_canvas.size=Vector2(175,233)
	A.nine(_canvas,"game_player_mask_gray",Vector2(0,-5),Vector2(175,243))
	_busy=true;_tween=create_tween().set_parallel(true)
	for entry:Array in entries(index==0,room_preview,room_preview):
		var row:Array=entry[0]
		var tex:=A.texture(row[2]);var span:=tex.get_size()
		var b:=A.hit(_canvas,row[0],row[1],tex,ORIGIN-span*0.5,span)
		_present.append(b)
		if row[0] == "Mute" and mode == Army.EIGHT and not room_preview:
			# Retain the two-icon native layout without a fake chat action.
			b.disabled = true
			b.modulate = Color(0.64, 0.64, 0.64)
			b.tooltip_text = "本地对局无聊天"
			b.accessibility_name = "屏蔽（本地对局无聊天）"
		else:
			b.pressed.connect(_action.bind(String(row[0])))
		_tween.tween_property(b,"position",Vector2(entry[1])-span*0.5,0.25)
	_tween.chain().tween_callback(_entry_done)
	_layout();set_process(true)

func _entry_done()->void:
	_busy=false
	_lifetime=get_tree().create_timer(3,false)
	_lifetime.timeout.connect(_exit_shortcut,CONNECT_ONE_SHOT)

func _stop_lifetime()->void:
	if _lifetime!=null and _lifetime.timeout.is_connected(_exit_shortcut):
		_lifetime.timeout.disconnect(_exit_shortcut)
	_lifetime=null

func _exit_shortcut()->void:
	if stage!="shortcut" or _busy:return
	_stop_lifetime()
	_busy=true;_tween=create_tween().set_parallel(true)
	for b:TextureButton in _present:_tween.tween_property(b,"position",ORIGIN-b.size*0.5,0.25)
	_tween.chain().tween_callback(dismiss)

func _action(key:String)->void:
	if stage!="shortcut" or _busy:return
	tiny_button.emit()
	match key:
		"Info":_open_info()
		"Skin":_open_skin()
		_:dismiss();tip_requested.emit("暂未开放") # Local AI rooms provide neither chat nor network props.

func _open_info()->void:
	stage="info";_reset_canvas()
	var detail:=Details.new();_canvas.add_child(detail);detail.present(_p,seat_index==0,_mode)
	detail.skin_requested.connect(_open_skin);_layout();set_process(false)

func _open_skin()->void:
	var from_face:=stage=="shortcut"
	if seat_index!=0 or stage=="skins":return
	var hero:=str(_p.get("hero",""))
	if A.is_dressing(PC.native_id(hero)):
		dismiss();tip_requested.emit("此武将无法换肤");return
	var ids:=Skins.available(hero)
	if ids.is_empty():
		dismiss();tip_requested.emit("此武将暂无皮肤");return
	stage="skins";_reset_canvas()
	var pick:=Skins.new();_canvas.add_child(pick);pick.present(_p,ids,from_face)
	pick.chosen.connect(_applied);_layout();set_process(false)

func _applied(id:String)->void:
	if stage!="skins" or seat_index!=0:return
	var hero:=str(_p.hero)
	if id!="" and id not in Skins.available(hero):return
	if id==P.live().skin_for(hero):
		dismiss();tip_requested.emit("当前形象已经被设为形象");return
	skin_requested.emit(hero,id)
	dismiss()

func _draw()->void:
	if stage=="info":draw_rect(Rect2(Vector2.ZERO,size),Color8(0,0,0,128))
	elif stage=="skins":draw_rect(Rect2(Vector2.ZERO,size),Color8(0,0,0,200))

func _layout()->void:
	queue_redraw()
	if not is_instance_valid(_canvas) or _source==null:return
	if stage=="shortcut":
		var xf:=get_global_transform_with_canvas().affine_inverse()*_source.get_global_transform_with_canvas()
		_canvas.position=xf*Vector2(9,25);_canvas.scale=xf.get_scale()
	else:
		var scale_at:=maxf(0.001,minf(size.x/1334.0,size.y/750.0))
		_canvas.scale=Vector2.ONE*scale_at
		_canvas.position=Vector2.ZERO;_canvas.size=size/scale_at
		var content:=_canvas.get_child(0) as Control
		content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _process(_dt:float)->void:
	if stage=="shortcut" and is_instance_valid(_source):
		var xf:=get_global_transform_with_canvas().affine_inverse()*_source.get_global_transform_with_canvas()
		_canvas.position=xf*Vector2(9,25);_canvas.scale=xf.get_scale()

func _gui_input(e:InputEvent)->void:
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		if e.pressed:_outside_down=true
		elif _outside_down:
			_outside_down=false
			if stage=="shortcut":_exit_shortcut()
			else:dismiss()
		accept_event()

func _input(e:InputEvent)->void:
	if not is_visible_in_tree():return
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled();dismiss();return
	if e.is_action_pressed("ui_focus_next") or e.is_action_pressed("ui_focus_prev"):
		var active:Array=[]
		for b:Node in _canvas.find_children("*","BaseButton",true,false):
			if b.is_visible_in_tree() and not b.disabled and b.focus_mode!=FOCUS_NONE and b.get_mouse_filter_with_override()!=MOUSE_FILTER_IGNORE:
				active.append(b)
		if not active.is_empty():
			var old:=active.find(get_viewport().gui_get_focus_owner())
			var step:=-1 if e.is_action_pressed("ui_focus_prev") else 1
			active[posmod(old+step,active.size()) if old>=0 else (0 if step==1 else active.size()-1)].grab_focus()
		get_viewport().set_input_as_handled()
