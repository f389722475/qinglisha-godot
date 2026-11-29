extends Control
## HulaoResultDlg uses the dedicated 60/35-tick CSB, its JiangLi anchor,
## and an End + 0.5 s pointer lock. No server rewards or commands here.
signal leave_requested
const Assets := preload("res://appearance/local_resources.gd")
const C := preload("res://content/identity_catalog.gd")
const Roles := preload("res://presentation/original_pc/hud/hulao_roles.gd")
const U := preload("res://presentation/original_pc/layout.gd")
const ART := "original_pc/hulao_result/"
const GENERIC := "original_pc/result/"
const CLIP := &"result"
const SUMMARY := Vector2(548,183)
const SHEET := Vector2(1088,400)
const INK := Color("#f5ebd8")
const GOLD := Color("#e4c368")

var _art := Node2D.new()
var _pose: Node2D
var _timeline: AnimationPlayer
var _settle := Timer.new()
var _summary: Button
var _detail: Panel
var _actions: GridContainer
var _font: Font
var _unlocked := false
var _leaving := false


func prepare(view: Dictionary, outcome: String, font: Font, actions: GridContainer) -> void:
	_font = font
	_actions = actions
	mouse_filter = MOUSE_FILTER_STOP
	add_child(_art)
	_art.name = "HulaoOutcomeArt"
	_settle.name = "HulaoEndDelay"
	add_child(_settle)
	_settle.one_shot = true
	_settle.wait_time = 0.5
	_settle.timeout.connect(_unlock)
	var clip_name := "fail" if outcome=="fail" else "victory"
	var scene := Assets.get_local(ART+clip_name+".tscn") as PackedScene
	var award_parent: Node2D
	if scene != null:
		_pose = scene.instantiate() as Node2D
		_art.add_child(_pose)
		_timeline = _pose.get_node("AnimationPlayer") as AnimationPlayer
		award_parent = _pose.get_node("JiangLi") as Node2D
		if outcome!="draw":
			var title_anchor := _pose.get_node("ShengLi" if outcome=="victory" else "ShiBai")
			var glyph := Sprite2D.new()
			glyph.name = "HulaoResultGlyph"
			glyph.texture = Assets.get_local(ART+("general_win.png" if outcome=="victory" else "general_lose.png")) as Texture2D
			title_anchor.add_child(glyph)
	else:
		# Optional local art may be unmounted in a source-only installation.
		# Preserve usable settlement/exit without pretending to play the CSB.
		award_parent = Node2D.new()
		award_parent.position.y = 210.0
		_art.add_child(award_parent)

	_summary = Button.new()
	_summary.name = "HulaoResultSummary"
	_summary.accessibility_name = "查看虎牢关本局详细数据"
	_summary.mouse_filter = MOUSE_FILTER_IGNORE
	_summary.disabled = true
	_summary.add_theme_stylebox_override("normal",_texture_box(
		Assets.get_local(ART+"pub_dlg_bg_9.png") as Texture2D,Vector4(44,44,44,44)))
	_summary.add_theme_stylebox_override("disabled",_summary.get_theme_stylebox("normal"))
	_summary.add_theme_stylebox_override("focus",U.box(Color.TRANSPARENT,GOLD,8,0,2))
	award_parent.add_child(_summary)
	_summary.position = -SUMMARY/2
	_summary.size = SUMMARY
	_summary.pressed.connect(_show_detail)
	var title := "平局" if outcome=="draw" else "%s获胜" % Roles.winner_label(String(view.winner))
	_label(_summary,title,Rect2(0,51,SUMMARY.x,62),38,GOLD,Color("#694415")).name = "HulaoWinningSide"
	_label(_summary,"点击查看详细数据",Rect2(0,141,SUMMARY.x,38),24,Color("#ffd200"),Color("#432f1b"))
	_label(_art,"点击空白区域关闭",Rect2(-240,340,480,40),24,Color("#b5a284"))
	_make_detail(view)
	_actions.hide()
	if _timeline != null:
		_timeline.animation_finished.connect(_on_end,CONNECT_ONE_SHOT)
		_timeline.play(CLIP)
		_timeline.advance(0.0)
	else:
		_unlock()
	arrange()


func _on_end(name: StringName) -> void:
	if name==CLIP:
		_settle.start()


func skip_motion() -> void:
	if _unlocked:
		return
	if _timeline != null:
		_timeline.seek(_timeline.get_animation(CLIP).length,true)
		_timeline.pause()
	_settle.stop()
	_unlock()


func _unlock() -> void:
	_unlocked = true
	_summary.disabled = false
	if is_visible_in_tree():
		_summary.grab_focus()


func _make_detail(view: Dictionary) -> void:
	_detail = Panel.new()
	_detail.name = "HulaoResultDetail"
	_detail.mouse_filter = MOUSE_FILTER_IGNORE
	_detail.add_theme_stylebox_override("panel",_texture_box(
		Assets.get_local(GENERIC+"game_result_bg.png") as Texture2D, Vector4(78,66,78,30)))
	add_child(_detail)
	_detail.size = SHEET
	_detail.hide()
	var caption := "虎牢关卡牌演练 · 第%d轮" % int(view.get("round",0))
	if view.get("replay",false): caption = "录像 · "+caption
	_label(_detail,caption,Rect2(109,7,870,35),23,GOLD)
	var columns := [70.0,280.0,150.0,150.0,135.0]
	var headers := ["阵营","玩家","座位","武将","体力／手牌"]
	var left := 109.0
	for i in headers.size():
		_label(_detail,headers[i],Rect2(left,48,columns[i],40),23,GOLD)
		left += columns[i]
	var winner: String = view.winner
	var viewer := int(view.get("viewer",0))
	var line := 0
	for condition: String in ["victory","fail","draw"]:
		for p: Dictionary in view.players:
			var id := int(p.get("id",-1))
			var role := String(p.get("role",""))
			if Roles.outcome(role,winner)!=condition:
				continue
			var row := Panel.new()
			row.name = "HulaoResultSeat_%d"%id
			row.set_meta("seat",id)
			row.set_meta("outcome",condition)
			row.mouse_filter = MOUSE_FILTER_IGNORE
			var tint: String = {"victory":"green","fail":"red","draw":"blue"}[condition]
			row.add_theme_stylebox_override("panel",
				_texture_box(Assets.get_local(ART+"game_settlement_"+tint+"bg.png") as Texture2D,Vector4(20,20,20,20)))
			_detail.add_child(row)
			row.position = Vector2(99,98+60*line)
			row.size = Vector2(825,60)
			var stamp := {"victory":"win","fail":"fail","draw":"draw"}
			var badge := TextureRect.new()
			badge.texture = Assets.get_local(GENERIC+"game_result_pref_"+stamp[condition]+".png") as Texture2D
			badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			badge.accessibility_name = {"victory":"胜利","fail":"失败","draw":"平局"}[condition]
			badge.mouse_filter = MOUSE_FILTER_IGNORE
			row.add_child(badge)
			badge.position = Vector2(11,8)
			badge.size = Vector2(68,44)
			var values := [
				"本机玩家" if id==viewer else "演练席 %d" % (id+1),
				Roles.role_label(role),
				C.player_name(p),
				"%d/%d · %d" % [maxi(0,int(p.hp)),int(p.max_hp),int(p.hand_count)],
			]
			left = 10.0+columns[0]
			for i in values.size():
				var label := _label(row,values[i],Rect2(left,0,columns[i+1],60),21,INK)
				label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				left += columns[i+1]
			line += 1
	_label(_detail,"本地演练不计活动积分",Rect2(109,346,870,32),19,Color("#b5a284"))


func arrange() -> void:
	if size.x<1.0 or size.y<1.0:
		return
	var art_scale := minf(size.x/1334.0,size.y/700.0)
	_art.position = size*0.5-Vector2(0,135.0*art_scale)
	_art.scale = Vector2.ONE*art_scale
	var detail_scale := minf(size.x/(SHEET.x+24.0),size.y/510.0)
	_detail.scale = Vector2.ONE*detail_scale
	_detail.position = (size-SHEET*detail_scale)*0.5-Vector2(0,24*detail_scale)
	_actions.columns = 3
	var buttons := [_actions.get_node("RestartMatch"),_actions.get_node("LastReplayResult"),_actions.get_node("FinishedLeave")]
	for b: Button in buttons:
		b.custom_minimum_size = Vector2(145,48)
		b.add_theme_font_size_override("font_size",22)
	_actions.scale = Vector2.ONE*detail_scale
	_actions.size = Vector2(470,48)
	_actions.position = Vector2((size.x-470*detail_scale)*0.5,
		_detail.position.y+(SHEET.y+10)*detail_scale)


func detail_open() -> bool:
	return _detail.visible


func focus_summary() -> void:
	if _unlocked and not detail_open():
		_summary.grab_focus()


func _show_detail() -> void:
	if not _unlocked or _leaving or detail_open():
		return
	_art.hide()
	_detail.show()
	_actions.show()
	_actions.get_node("FinishedLeave").grab_focus()


func _contains(node: Control, at: Vector2) -> bool:
	var local := (get_global_transform().affine_inverse()*node.get_global_transform()).affine_inverse()*at
	return Rect2(Vector2.ZERO,node.size).has_point(local)


func _gui_input(event: InputEvent) -> void:
	if not _unlocked or _leaving:
		return
	if not (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed
			or event is InputEventScreenTouch and not event.pressed):
		return
	accept_event()
	if detail_open():
		if _contains(_detail,event.position):
			return
	elif _contains(_summary,event.position):
		_show_detail()
		return
	_leaving = true
	leave_requested.emit()


func _texture_box(texture: Texture2D, border: Vector4) -> StyleBox:
	if texture==null:
		return U.box(Color("#2e2118"),GOLD,5,0,1)
	var style := StyleBoxTexture.new()
	style.texture = texture
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		style.set_texture_margin(side,border[side])
	return style


func _label(parent: Node, words: String, rect: Rect2, px: int, color: Color, outline := Color("#251c15")) -> Label:
	var l := Label.new()
	l.text = words
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE
	if _font!=null:
		l.add_theme_font_override("font",_font)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	l.add_theme_color_override("font_outline_color",outline)
	l.add_theme_constant_override("outline_size",2)
	parent.add_child(l)
	l.position = rect.position
	l.size = rect.size
	return l
