extends Control
## Retail ActivityScene shell with a separately identified local Rule 68 card practice.
## No remote activity list, schedule, activity IDs or account entitlements are inferred.
signal back_requested
signal practice_requested(mode: String)

const A := "activity_hulao/"
const ROOM_ART := "activity_hulao_motion/"
const LIST_ART := "activity_hulao_front/"
const Brawl := preload("res://presentation/original_pc/front/midautumn_activity_room.gd")
const Mid := preload("res://content/pc_midautumn_cards.gd")
const Tiger := preload("res://content/pc_card_variants.gd")
const Guide := preload("res://presentation/original_pc/front/hulao_guide_view.gd")
const Enemy := preload("res://presentation/original_pc/front/hulao_enemy_view.gd")
const BRIGHTNESS := preload("res://presentation/original_pc/brightness_filter.gdshader")
const LIST_SEAT := Vector2(254,469)
const LIST_MOVE_END := 0.25
const LIST_CHROME_START := 0.40
const LIST_END := 0.60
const Film := preload("res://presentation/original_pc/front/hulao_room_film.gd")
const Spine := preload("res://presentation/original_pc/front/hulao_room_spine.gd")
const Prefs := preload("res://application/client_preferences.gd")
const ROOM_ENTER_WAIT := 73.0/30.0
const ROOM_ENTER_FADE := 20.0/30.0
const TITLE_CENTER := Vector2(203.5,115.0)
const PAGE_IMAGE := "hulaoguan_yindao_img_%02d.png"
const MID := "MidButton"
const CAPTION := "本地卡牌演练，不是原版当期虎牢关挑战。"

var _app
var _body: Control
var _paper: TextureRect
var _film: Film
var _title_image: TextureRect
var _title_spine: Spine
var _single_spine: Spine
var _room_tween: Tween
var _list_backdrop: Texture2D
var _room_backdrop: Texture2D
var _back: Button
var _back_frame: TextureRect
var _back_icon: TextureRect
var _area := Rect2(Vector2.ZERO,Vector2(1334,750))
var _page := "list"
var _guide_layer: Guide
var _enemy_layer: Enemy
var _list_tween: Tween
var _list_elapsed := LIST_END
var _list_cards: Array[Button] = []
var _brawl: Brawl
var _list_card: Button
var _held_card: Button
var _press_origin := Vector2.ZERO
var _card_dragged := false
var _pressed_art: ShaderMaterial

static func available(base: String) -> bool:
	for name in ["activity_mode_bg.png", "img_hlg_title_01.png", "img_hlg_title_02.png", "img_hlg_danren.png", "img_hlg_wanfa.png", "img_hlg_bg.jpg",
		"hlg_blue_dajiang.png","hlg_blue_xianfeng.png","hlg_red_lv.png","dead_dajiang.png","dead_xianfeng.png","dead_lvbu.png",
		PAGE_IMAGE%3,PAGE_IMAGE%4]:
		if not ResourceLoader.exists(base+A+name): return false
	for name in ["activity_mode_pic84.png","activity_mode_pic_title84.png","pub_btn_common2.png"]:
		if not ResourceLoader.exists(base+LIST_ART+name): return false
	return true

static func available_any(base: String) -> bool:
	return available(base) or Brawl.available(base)

static func available_midautumn(base: String) -> bool:
	return Brawl.available(base)

func setup(host, detail := false, mode := "") -> void:
	_app = host
	mouse_filter = MOUSE_FILTER_IGNORE
	# ActivityScene L254–260 uses the stock lobby still, not the current themed video.
	_paper = _app._tex(self,"lobby.jpg",Vector2.ZERO,Vector2.ZERO)
	_paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_list_backdrop = _paper.texture
	# HulaoLobbyView L27/L144–154 uses its own stock background.
	if ResourceLoader.exists(_app.BASE+A+"img_hlg_bg.jpg"):
		_room_backdrop = load(_app.BASE+A+"img_hlg_bg.jpg") as Texture2D
	_film = Film.new()
	_film.name = "HulaoRoomFilm"
	add_child(_film)
	visibility_changed.connect(_sync_motion)
	Prefs.live().motion_changed.connect(_sync_motion)
	_back_frame = _app._tex(self,"lobby/ui/pub_corner_bg.png",Vector2.ZERO,Vector2(214,134))
	_back_frame.name = "HulaoBackCorner"
	_back_frame.flip_v = true
	_back = _app._hit(self,"ActivityBack","返回",Vector2(53,49),Vector2(64,64),go_back,MID,false)
	_back_icon = _app._tex(_back,"pubbtn_back.png",_back.size/2,Vector2(64,64))
	_pressed_art=ShaderMaterial.new()
	_pressed_art.shader=BRIGHTNESS
	# ActivityScene uses a one-image UIPushButton; only its frame is filterable.
	_back.draw.connect(func()->void:
		var tone := _pressed_art if _back.get_draw_mode() in [Button.DRAW_PRESSED,Button.DRAW_HOVER_PRESSED] else null
		if _back_frame.material!=tone: _back_frame.material=tone)
	_render(("brawl" if mode==Mid.MODE else "hulao") if detail else "list")
	if not detail and Prefs.live().motion=="full": _begin_list_reveal()

func relayout(area: Rect2) -> void:
	_area = area
	_paper.position = area.position; _paper.size = area.size
	_film.fit(area)
	_fit_back()
	_fit_room_art()
	_fit_list()
	if is_instance_valid(_brawl): _brawl.fit(area)
	if is_instance_valid(_guide_layer): _guide_layer.fit(area)
	if is_instance_valid(_enemy_layer): _enemy_layer.fit(area)

func _fit_back()->void:
	# Both ActivityScene L319–350 and HulaoLobbyView L327–342 use the
	# flipped native top-right corner (PC no notch).
	_back_frame.visible = true
	_back.size = Vector2(84,88)
	_back_icon.size = Vector2(42,44)
	_back_icon.position = (_back.size-_back_icon.size)/2
	var dy := _list_top_offset() if _page=="list" else 0.0
	_back_frame.position = Vector2(_area.end.x-114.0,_area.position.y+dy)
	var center := Vector2(_area.end.x-45.0,_area.position.y+55.0+dy)
	_back.position = center - _back.size/2

func _fit_room_art() -> void:
	if _page!="hulao" or not is_instance_valid(_body):return
	# L214–221/L251–266 anchors these controls to the expanded design edge.
	var start := _body.get_node("HulaoStart") as Button
	var caption := _body.get_node("PracticeLabel") as Label
	var guide := _body.get_node("HulaoGuide") as Button
	var enemy := _body.get_node_or_null("HulaoEnemyInfo") as Button
	# L301–305 is the single-section variant of the original placement.
	start.position = Vector2(_area.end.x - 300.0,_area.end.y - 288.0) - start.size/2
	caption.position = Vector2(_area.end.x - 300.0,start.position.y + start.size.y + 22.0) - caption.size/2
	guide.position = Vector2(_area.end.x - 529.0,_area.end.y - 68.0) - guide.size/2
	if enemy: enemy.position = guide.position + Vector2(2.0*114.0, 0.0)
	var header := _body.get_node("HulaoTitleArea") as Control
	header.position = _area.position
	if is_instance_valid(_single_spine): _single_spine.position = start.size/2 + Vector2(15,0)
	if is_instance_valid(_title_spine): _title_spine.position = TITLE_CENTER

func go_back() -> void:
	if is_instance_valid(_guide_layer):
		_close_guide()
	elif is_instance_valid(_enemy_layer):
		_close_enemy()
	elif _page=="brawl" and _brawl.close_help():
		return
	elif _page in ["hulao","brawl"]:
		_render("list")
	elif _list_tween==null:
		back_requested.emit()

func _render(next: String, from_list_click := false) -> void:
	_clear_card_press()
	_end_list_reveal()
	_close_guide()
	_close_enemy()
	_end_room_reveal()
	_title_image = null
	_title_spine = null
	_single_spine = null
	_page = next
	_paper.texture = _room_backdrop if next=="hulao" else _list_backdrop
	_brawl = null
	_list_cards.clear()
	if is_instance_valid(_body):
		remove_child(_body)
		_body.queue_free()
	_body = Control.new(); _body.name = "GameHulaoScene" if next=="hulao" else "ActivityList"
	_body.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_body)
	match next:
		"hulao": _detail()
		"brawl":
			_brawl = Brawl.new()
			_brawl.name = "BrawlScene"
			_body.add_child(_brawl)
			_brawl.setup(_app,func()->void: practice_requested.emit(Mid.MODE),from_list_click)
			_brawl.fit(_area)
		_: _list()
	_sync_motion()
	_fit_room_art()
	_fit_back()
	move_child(_back_frame,-1)
	move_child(_back,-1)
	if from_list_click and _film.is_playing():
		_begin_room_reveal()

func _begin_room_reveal() -> void:
	# L1091–1112: two UI roots share a delayed linear cascade fade.
	# No blind pointer targets while the actual rendered controls are still entering.
	_body.modulate.a = 0.0
	_body.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_body.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_back.modulate.a = 0.0
	_back_frame.modulate.a = 0.0
	_back.disabled = true
	_room_tween = create_tween().set_trans(Tween.TRANS_LINEAR)
	_room_tween.tween_interval(ROOM_ENTER_WAIT)
	_room_tween.tween_property(_body,"modulate:a",1.0,ROOM_ENTER_FADE)
	_room_tween.parallel().tween_property(_back,"modulate:a",1.0,ROOM_ENTER_FADE)
	_room_tween.parallel().tween_property(_back_frame,"modulate:a",1.0,ROOM_ENTER_FADE)
	_room_tween.finished.connect(_end_room_reveal)

func _end_room_reveal() -> void:
	if _room_tween!=null and _room_tween.is_valid(): _room_tween.kill()
	_room_tween = null
	if is_instance_valid(_body):
		_body.modulate.a = 1.0
		_body.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
		_body.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if is_instance_valid(_back):
		_back.disabled = false
		_back.modulate.a = 1.0
	if is_instance_valid(_back_frame):_back_frame.modulate.a = 1.0
	if _room_modal_open(): _lock_room_for_modal()

func _sync_motion() -> void:
	if not is_instance_valid(_film):return
	if Prefs.live().motion!="full" and _list_tween!=null: _end_list_reveal()
	var motion: bool = is_visible_in_tree() and Prefs.live().motion=="full" and _page=="hulao"
	_film.set_active(motion)
	if not motion:
		_end_room_reveal()
		_dispose_spine()
	elif _page=="hulao" and is_instance_valid(_title_image):
		_start_spine()

func _dispose_spine() -> void:
	for rig in [_title_spine,_single_spine]:
		if is_instance_valid(rig):
			rig.get_parent().remove_child(rig)
			rig.queue_free()
	_title_spine = null
	_single_spine = null
	if is_instance_valid(_title_image):_title_image.show()

func _mount_track(parent: Control,key: String,id: String,at: Vector2) -> Spine:
	var rig := Spine.new()
	if not rig.setup(key):
		rig.free()
		return null
	rig.name = id
	rig.position = at
	parent.add_child(rig)
	return rig

func _start_spine() -> void:
	if _title_spine==null:
		_title_spine = _mount_track(_title_image.get_parent(),Spine.TITLE,"HulaoTitleSpine",TITLE_CENTER)
		_title_image.visible = _title_spine==null
		if _title_spine!=null: _title_image.get_parent().move_child(_title_spine,_title_image.get_index()+1)
	if _single_spine==null:
		var start := _body.get_node("HulaoStart") as Button
		_single_spine = _mount_track(start,Spine.SINGLE,"HulaoSingleSpine",start.size/2+Vector2(15,0))

func _list() -> void:
	if available(_app.BASE):
		_list_card = _add_card("HulaoActivity","虎牢关","hulao",LIST_ART,84,84)
	if Brawl.available(_app.BASE):
		_add_card("MidautumnActivity","幻化中秋","brawl",Brawl.ART,21,15)
	_fit_list()

func _add_card(id: String, title: String, page: String, art: String, pic: int, title_id: int) -> Button:
	var button: Button = _app._hit(_body,id,title,Vector2.ZERO,LIST_SEAT,
		_open_activity_card.bind(page),"",false)
	button.button_down.connect(_press_card.bind(button))
	button.button_up.connect(_clear_card_press)
	_app._tex(button,A+"activity_mode_bg.png",LIST_SEAT/2,LIST_SEAT).name = "ActivityCardFrame"
	_app._tex(button,art+"activity_mode_pic%d.png"%pic,LIST_SEAT/2+Vector2(4,2),Vector2(288,427)).name = "ActivityCardPicture"
	_app._tex(button,art+"activity_mode_pic_title%d.png"%title_id,LIST_SEAT/2+Vector2(4,2),Vector2(288,427)).name = "ActivityCardTitle"
	_list_cards.append(button)
	return button

# ActivityModeItem L511–552: brighten only the portrait, invalidate a drag
# over 50 design pixels, and play HugeButtom only on a valid in-card release.
func _press_card(card: Button) -> void:
	_clear_card_press()
	if _page!="list" or _list_tween!=null: return
	_held_card = card
	_press_origin = get_local_mouse_position()
	_card_dragged = false
	(_held_card.get_node("ActivityCardPicture") as TextureRect).material=_pressed_art


func _clear_card_press() -> void:
	if is_instance_valid(_held_card):
		(_held_card.get_node("ActivityCardPicture") as TextureRect).material=null
	_held_card=null


func _open_activity_card(page: String) -> void:
	if _page!="list" or _list_tween!=null or _card_dragged: return
	_clear_card_press()
	_app._front_audio.play_cue("HugeButtom")
	_render(page,true)


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_held_card):return
	if event is InputEventMouseMotion and (event.button_mask&MOUSE_BUTTON_MASK_LEFT)!=0:
		var motion := event as InputEventMouseMotion
		var at := get_global_transform_with_canvas().affine_inverse()*motion.position
		var delta := (at-_press_origin).abs()
		if delta.x>50.0 or delta.y>50.0: _card_dragged=true


func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_card_dragged=true
		_clear_card_press()


func _begin_list_reveal() -> void:
	for card: Button in _list_cards: card.disabled = true
	_back.disabled = true
	_advance_list(0.0)
	_list_tween = create_tween().set_trans(Tween.TRANS_LINEAR)
	_list_tween.tween_method(_advance_list,0.0,LIST_END,LIST_END)
	_list_tween.finished.connect(_end_list_reveal)

func _advance_list(elapsed: float) -> void:
	_list_elapsed = elapsed
	_fit_list()
	_fit_back()

func _end_list_reveal() -> void:
	if _list_tween!=null and _list_tween.is_valid(): _list_tween.kill()
	_list_tween = null
	_list_elapsed = LIST_END
	if _page=="list" and not _list_cards.is_empty():
		for card: Button in _list_cards: card.disabled = false
		_back.disabled = false
		_fit_list()
		_fit_back()

func _list_top_offset() -> float:
	return -136.0*(1.0-clampf((_list_elapsed-LIST_CHROME_START)/(LIST_END-LIST_CHROME_START),0.0,1.0))

func _fit_list() -> void:
	if _page!="list" or _list_cards.is_empty():return
	var c := _area.get_center()
	# ActivityScene L594–608 and L1230–1256: 5 px between plates, 0.05 s stagger.
	var pitch := LIST_SEAT.x+5.0
	for i in _list_cards.size():
		var target := c.x + pitch*(float(i)-(_list_cards.size()-1)*0.5)
		var local := maxf(0.0,_list_elapsed-0.05*i)
		var x := target
		if local<LIST_MOVE_END:
			x = lerpf(_area.end.x+144.0,target,local/LIST_MOVE_END)
		elif local<LIST_MOVE_END+0.10:
			x -= 10.0*(1.0-absf((local-LIST_MOVE_END)/0.05-1.0))
		_list_cards[i].position = Vector2(x,c.y)-LIST_SEAT/2

func _detail() -> void:
	# SgsConfig L384 and HulaoLobbyView L173–190: 407×200 left area,
	# top margin 15, title centred inside; below sits the original 320×37 plate.
	var header := Control.new()
	header.name = "HulaoTitleArea"
	header.mouse_filter = MOUSE_FILTER_IGNORE
	_body.add_child(header)
	_title_image = _app._tex(header,A+"img_hlg_title_01.png",TITLE_CENTER,Vector2(407,195))
	_title_image.name = "HulaoTitleStill"
	_app._tex(header,ROOM_ART+"img_hlg_title_bg.png",Vector2(203.5,200),Vector2(320,37))
	_app._label(header,"本地卡牌演练",26,Vector2(203.5,200),Vector2(320,38))
	for row in [[CAPTION,247],["联军对首领，四席公开；使用本地演练牌组。",284],
		["不含原服赛季、组队、体力奖励或首领转阶段。",320]]:
		var description: Label = _app._label(header,row[0],20,Vector2(274,row[1]),Vector2(476,36))
		description.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	# L87–89 swaps the base to exactly the 开战 image for the single section.
	# Do not draw the old 单人挑战 lettering under the native Spine's 开战.
	var start_art := ROOM_ART+"img_hlg_kaizhan.png"
	var start_size := Vector2(254,229)
	if not ResourceLoader.exists(_app.BASE+start_art,"Texture2D"):
		start_art = A+"img_hlg_danren.png"
		start_size = Vector2(420,125)
	_app._image_button(_body,"HulaoStart","开始本地虎牢关卡牌演练",start_art,Vector2.ZERO,start_size,func()->void:practice_requested.emit(Tiger.HULAO_MODE),"",MID)
	_app._label(_body,"开始本地演练",20,Vector2(1124,587),Vector2(390,35)).name="PracticeLabel"
	var guide: Button = _app._image_button(_body,"HulaoGuide","玩法图示",A+"img_hlg_wanfa.png",Vector2(805,682),Vector2(78,78),_show_guide,"",MID)
	guide.tooltip_text = "查看本机附带的原版图示（不是此局实时画面）"
	if Enemy.available(_app.BASE):
		# Native HulaoLobbyView:230–233, the original third slot in the bottom group.
		var enemy: Button = _app._image_button(_body,"HulaoEnemyInfo","敌情 · 原版历史资料",
			Enemy.ART+"img_hlg_qingdi.png",Vector2.ZERO,Vector2(78,78),_show_enemy,"",MID)
		enemy.tooltip_text = "查看本机原版 2026 年 10 月虎牢关资料；不影响本地演练"

func _show_guide() -> void:
	if _page!="hulao" or _room_tween!=null or _room_modal_open():return
	_guide_layer = Guide.new()
	_guide_layer.name = "HulaoGuideDlg"
	add_child(_guide_layer)
	_guide_layer.setup(_app)
	_guide_layer.fit(_area)
	_guide_layer.dismissed.connect(_close_guide)
	_lock_room_for_modal()
	_guide_layer.get_node("GuideContent/HulaoGuideNext").grab_focus()

func _room_modal_open() -> bool:
	return is_instance_valid(_guide_layer) or is_instance_valid(_enemy_layer)

func _lock_room_for_modal() -> void:
	_body.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_body.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_back.disabled = true

func _close_guide() -> void:
	if not is_instance_valid(_guide_layer):return
	remove_child(_guide_layer)
	_guide_layer.queue_free()
	_guide_layer = null
	_end_room_reveal()
	var trigger := _body.get_node_or_null("HulaoGuide") as Button
	if trigger: trigger.grab_focus()

func _show_enemy() -> void:
	if _page!="hulao" or _room_tween!=null or _room_modal_open():return
	_enemy_layer = Enemy.new()
	_enemy_layer.name = "HulaoEnemyInfoDlg"
	add_child(_enemy_layer)
	_enemy_layer.setup(_app)
	_enemy_layer.fit(_area)
	_enemy_layer.dismissed.connect(_close_enemy)
	_lock_room_for_modal()
	_enemy_layer.get_node("EnemyCardClip/EnemyCards/HulaoEnemyCard7151").grab_focus()

func _close_enemy() -> void:
	if not is_instance_valid(_enemy_layer):return
	remove_child(_enemy_layer)
	_enemy_layer.queue_free()
	_enemy_layer = null
	_end_room_reveal()
	var trigger := _body.get_node_or_null("HulaoEnemyInfo") as Button
	if trigger: trigger.grab_focus()
