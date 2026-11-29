extends Control
## PC stock-theme path: login_bg → dengru → YianWu; StartGame consists of a ring and independent idle/click projects.
const Layer := preload("res://presentation/original_pc/front/csb_layer.gd")
const Clip := preload("res://presentation/original_pc/tricks/group_trick_clip.gd")
const Slot := preload("res://presentation/original_pc/tricks/group_trick_effect.gd").Slot
const BASE := Layer.BASE
signal entered
var _clip: Clip
var _skin := Node2D.new()
var _slots: Array[Node2D] = []
var _add := CanvasItemMaterial.new()
var _clock := 0.0
var _tick := -1
var _fog := Layer.new()
var _ring := Layer.new()
var _idle := Layer.new()
var _click := Layer.new()
var _button := Button.new()
var _sound := AudioStreamPlayer.new()
var _armed := false
var _released := false
var _ended := false
var _menu := true
var _animate := true
var _ring_box := Vector2.ZERO
var native_ready := false
var season := preload("res://presentation/original_pc/front/season_layer.gd").new()
var seasonal:=false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	var sky := TextureRect.new()
	sky.name = "LoginSky"; sky.mouse_filter = MOUSE_FILTER_IGNORE
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(sky); sky.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if not ResourceLoader.exists(BASE+"dengru.tres") or not FileAccess.file_exists(BASE+"timelines.json"): return
	sky.texture = load(BASE+"login-sky.jpg")
	_clip = load(BASE+"dengru.tres") as Clip
	var docs = JSON.parse_string(FileAccess.get_file_as_string(BASE+"timelines.json"))
	if _clip == null or not _clip.prepare_login_loop() or not docs is Dictionary: return
	# LoginScene measures getCascadeBoundingBox BEFORE playing the ring timeline:
	# the CSB sprite is rotated in the editor pose, not the unrotated frame 0.
	var sprite:Dictionary=docs["StartGame/zhuanquan.csb"].nodes[1]
	var t:=Transform2D(deg_to_rad(sprite.rotation[0]),Vector2.ZERO)
	_ring_box=(t*Rect2(Vector2.ZERO,Vector2(sprite.size[0],sprite.size[1]))).size
	_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add_child(_skin)
	for i in 3:
		var s := Slot.new(); _skin.add_child(s); _slots.append(s)
	for entry in [[_fog,"YianWu/YianWu.csb"],[_ring,"StartGame/zhuanquan.csb"],[_idle,"StartGame/Loop.csb"],[_click,"StartGame/Click.csb"]]:
		add_child(entry[0]);entry[0].configure(docs,entry[1],entry[0]==_click)
	season.name="SeasonalWelcome";add_child(season);move_child(season,_ring.get_index());season.set_anchors_and_offsets_preset(PRESET_FULL_RECT);season.hide()
	_click.frame_marker.connect(_marker)
	_sound.name="EnterSound";_sound.stream=load(BASE+"enter.mp3");add_child(_sound)
	_button.name="EnterGame"; _button.flat=true; _button.focus_mode=FOCUS_ALL; _button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	for st in ["normal","hover","pressed","disabled","focus"]:_button.add_theme_stylebox_override(st,StyleBoxEmpty.new())
	_button.accessibility_name="进入游戏";_button.gui_input.connect(_enter_input)
	add_child(_button);resized.connect(_layout)
	native_ready = true; _layout(); show_menu(true);_pose(0)

func show_menu(on: bool) -> void:
	_menu=on;_armed=false;_released=false;_ended=false
	_ring.visible=on;_idle.visible=on;_click.hide();_button.visible=on
	if not on:_sound.stop()

func set_animated(on: bool) -> void:
	_animate=on
	for x in [_fog,_ring,_idle]:x.moving=on;x.set_process(on)
	if not on: _pose(0)

func select_theme(id:String,on:bool)->bool:
	set_animated(on)
	seasonal=id!="stock"
	season.visible=seasonal;_skin.visible=not seasonal;_fog.visible=not seasonal
	return not seasonal or season.configure(id,"welcome",on)

func _layout() -> void:
	var rig_scale:=maxf(size.x/1625.0,size.y/750.0)
	_skin.position=size*0.5;_skin.scale=Vector2.ONE*rig_scale
	var cloud_scale:=size.x/1625.0
	_fog.position=size*0.5+Vector2(-667,375)*cloud_scale;_fog.scale=Vector2.ONE*cloud_scale
	var k:=minf(size.x/1334.0,size.y/750.0)
	var center:=Vector2(size.x-_ring_box.x*k*0.5+80*k,size.y/2-10*k)
	for a in [_ring,_idle,_click]:a.position=center;a.scale=Vector2.ONE*k
	_button.size=_ring_box*0.7*k;_button.position=center-_button.size/2

func _process(delta: float) -> void:
	if not native_ready or not is_visible_in_tree() or not _animate or seasonal: return
	_clock = fmod(_clock+delta,4.0);_pose(floori(_clock*60))

func _pose(tick: int) -> void:
	if not native_ready or _tick==tick:return
	_tick=tick;var runs:=_clip.frame(tick)
	for i in _slots.size():
		var s:Slot=_slots[i]
		if i>=runs.size():s.hide();continue
		s.show();s.page=_clip.atlas;s.pose=runs[i];s.material=_add if runs[i].blend==1 else null;s.queue_redraw()

func _down() -> void:
	if not _menu:return
	_armed=true;_ended=false;_released=false
	var prefs=get_node("/root/ClientPrefs")
	var vol:int=prefs.audio_level("effects")
	if vol>0:
		_sound.volume_db=linear_to_db(vol/100.0);_sound.play()
	_idle.hide();_click.show();_click.restart()
	if not _animate:_click._advance(35.0/60)

func _enter_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed: _down()
		elif Rect2(Vector2.ZERO,_button.size).has_point(event.position): _release()
		else: _armed=false;_released=false;_click.hide();_idle.visible=_menu
		_button.accept_event()
	elif event is InputEventKey and event.is_action("ui_accept") and not event.echo:
		if event.pressed: _down()
		else: _release()
		_button.accept_event()

func _marker(label: String) -> void:
	if label!="EndAnimation" or not _armed:return
	_ended=true;_click.hide();_idle.visible=_menu;_finish()

func _release() -> void:
	if not _armed or not _menu:return
	_released=true;_finish()

func _finish() -> void:
	if _ended and _released and _menu:
		show_menu(false);entered.emit()
