extends Control
## Viewer-specific local projections of FigureHintDlg, PickSkinDlg(type=3)
## and ShowChrSkills. These pages have no MatchSession or opponent roster.
signal finished(skin: String)
signal canceled

const Ui := preload("res://presentation/original_pc/front/army_opening_ui.gd")
const ArmyHeader := preload("res://presentation/original_pc/front/army_opening_header.gd")
const Portrait := preload("res://presentation/original_pc/table/avatar_card.gd")
const Faces := preload("res://appearance/skin_library.gd")
const Avatar := preload("res://content/pc_avatar_card_faces.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const Skins := preload("res://appearance/pc_skin_catalog.gd")
const Spells := preload("res://content/pc_hero_skill_text.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Badge := preload("res://presentation/original_pc/front/collection_shelf_badge.gd")
const PortraitArt := preload("res://presentation/original_pc/table/portrait_art.gd")
const SkinPreview := preload("res://presentation/original_pc/table/skin_motion_preview.gd")

const SKIN_PICK_MS := 8000
const BRIEF_MS := 5500
const SKIN_FRAME := Vector2(164,247)
const SKIN_CELL := Vector2(184,275)
const SKIN_BAND := 325.0
const SKIN_LANE_HEIGHT := 347.0
const BRIEF_GUTTER := 22.0
const ROLE_TARGETS := {"zhu":["fan","nei"],"zhong":["fan","nei"],"fan":["zhu","nei","zhong"],"nei":["fan","zhong","zhu"]}
const ROLE_GOALS := {"zhu":"击败反贼和内奸获取最后胜利","zhong":"击败反贼和内奸获取胜利",
	"fan":"全力击败主公，如果内奸和忠臣碍事也可顺手击败","nei":"先击败反贼和忠臣，最后击败主公获取胜利"}

var phase := "identity"
var self_role := ""
var lord_seat := -1
var hero := ""
var skin := ""
var faction := ""
var identity_ms := 1250
var _deadline := -1
var _done := false
var _profile: Dictionary
var _clock: Ui.TimeBar
var _prompt: Label
var _page: Control
var _band: ColorRect
var _heading: TextureRect
var _skin_lane: Ui.OpeningLane
var _skin_row: HBoxContainer
var _marks: Dictionary = {}
var _badges: Array[Badge] = []
var _card: Portrait
var _text: RichTextLabel
var _scroll: ScrollContainer
var _guide_toggle: Button
var _guide_label: Label
var _guide := ""
var _guide_only := false
var _spell_positive: Dictionary


static func _data(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


static func skin_entries(key: String) -> Array[Dictionary]:
	var root := _data(Ui.BASE+"lobby/skin_shelf/shelf-index.json")
	var entries: Array[Dictionary] = [{"id":"","name":"经典形象","grade":1,"texture":Faces.portrait(key,"")}]
	var list: Array = root.get("skins_by_hero",{}).get(str(Skins.native_id(key)),[])
	for id: String in list:
		var cfg := Skins.lookup(key,id)
		var tex := Ui.Assets.get_local(str(cfg.get("picture",""))) as Texture2D
		if tex == null: continue # No dead options or wrong-hero substitution.
		entries.append({"id":id,"name":String(cfg.get("name","")).get_slice("*",0),
			"grade":int(root.get("grades",{}).get(id,1)),"texture":tex})
	return entries


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	Ui.background(self)
	_page = Control.new()
	_page.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_page)
	match phase:
		"identity": _build_identity()
		"skin": _build_skin()
		"brief": _build_brief()
	_clock = Ui.TimeBar.new()
	_clock.name = "OpeningTimeBar"
	add_child(_clock)
	var span := identity_ms if phase=="identity" else (SKIN_PICK_MS if phase=="skin" else BRIEF_MS)
	_clock.begin(span)
	_deadline = _clock.deadline_ms
	if phase=="brief":
		# Local opponents do not need a network-ready prompt.
		_prompt = null
	resized.connect(_arrange)
	_arrange()


func _process(_delta: float) -> void:
	if not _done and _deadline>=0 and Time.get_ticks_msec()>=_deadline:
		_finish()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_done = true
		canceled.emit()
	elif event.is_action_pressed("ui_accept") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _done: return
	_done = true
	finished.emit(skin)


func _mount_map() -> void:
	var map := ArmyHeader.new()
	# ShowChrSkills:185–187 directly aligns the already-known map.
	map.animate_map_entry = phase != "brief"
	map.self_role = self_role
	map.lord_seat = lord_seat
	add_child(map)
	map.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _build_identity() -> void:
	var wait := Ui.frame(_page,"LordPendingPanel",Rect2(150,20,725,293))
	var waiting := self_role!="zhu"
	if waiting:
		Ui.art(wait,"LordPendingBack",Ui.DRAFT+"game_chr_bk.png",Rect2(87,18,193,257))
		Ui.label(wait,"LordPendingText","主公正在选将\n请耐心等待",40,Rect2(305,75,390,140),Ui.PAPER,HORIZONTAL_ALIGNMENT_LEFT)
		_prompt = Ui.label(self,"IdentityPhasePrompt","请等待主公选将",25,Rect2())
	else:
		wait.hide()
	var goal := Ui.frame(_page,"NativeIdentityObjective",Rect2(0,338,1020,338))
	var badge := Ui.art(goal,"OwnRoleMedal",Ui.KIT+"fig_hint%d.png"%ArmyHeader.ROLE_ART[self_role],Rect2(126,103,122,124))
	badge.set_meta("public_viewer_role",self_role)
	Ui.art(goal,"YourRoleCaption",Ui.KIT+"fig_urs.png",Rect2(133,91,108,26))
	Ui.art(goal,"RoleObjectiveArrow",Ui.KIT+"fig_hint_kill1.png",Rect2(400,126,220,86))
	var targets: Array = ROLE_TARGETS[self_role]
	for i in targets.size():
		var pos := (Vector2(775,64) if i==0 and targets.size()==3 else Vector2(716+((i+int(targets.size()==3))%2)*123,171))
		Ui.art(goal,"RoleObjectiveMedal"+str(i),Ui.KIT+"fig_hint%d.png"%ArmyHeader.ROLE_ART[targets[i]],Rect2(pos,Vector2(112,114)))
	Ui.label(goal,"RoleObjective",ROLE_GOALS[self_role],25,Rect2(24,291,972,36))
	_mount_map()


func _build_skin() -> void:
	_profile = Heroes.profile(hero)
	_band = ColorRect.new()
	_band.name = "NativeSkinBand"
	_band.color = Color8(0,0,0,90)
	_band.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_band)
	_heading = Ui.art(self,"NativeSkinHeading",Ui.DRAFT+"game_sel_chr_list_header.png",Rect2(0,0,206,30))
	Ui.label(_heading,"SkinPhaseTitle","选择皮肤",26,Rect2(25,0,170,30),Ui.INK,HORIZONTAL_ALIGNMENT_LEFT)
	_skin_lane = Ui.OpeningLane.new()
	_skin_lane.name = "ArmySkinLane"
	add_child(_skin_lane)
	var inset := MarginContainer.new()
	inset.add_theme_constant_override("margin_right", 20)
	inset.add_theme_constant_override("margin_top", 45)
	_skin_lane.add_child(inset)
	_skin_row = HBoxContainer.new()
	_skin_row.add_theme_constant_override("separation",0)
	inset.add_child(_skin_row)
	for item: Dictionary in skin_entries(hero):
		_mount_skin(item)
	if not _skin_row.has_node("ArmySkin_" + ("base" if skin.is_empty() else skin)):
		skin = ""
	_sync_skin()
	_prompt = Ui.label(self,"SkinPhasePrompt","请选择你要使用的皮肤",26,Rect2())


func _mount_skin(item: Dictionary) -> void:
	var cell := Button.new()
	cell.name = "ArmySkin_"+("base" if item.id.is_empty() else str(item.id))
	cell.flat = true
	cell.accessibility_name = item.name
	cell.tooltip_text = item.name
	cell.custom_minimum_size = SKIN_CELL
	cell.pressed.connect(_choose_skin.bind(item.id))
	_skin_row.add_child(cell)
	var grade := int(item.grade)
	var frame := Ui.art(cell,"SkinFrame",Ui.HALL+"skin_shelf/skinFrm%d.png"%(grade if grade in [2,3,4,5] else 1),Rect2(Vector2(10,27),SKIN_FRAME))
	var camp: String = faction if not faction.is_empty() else _profile.faction
	var dynamic_frame := PortraitArt.dynamic_skin_frame(hero, item.id)
	if dynamic_frame != null:
		frame.texture = null
		var native_extent := dynamic_frame.get_size()
		Ui.art(frame, "NativeDynamicSkinFrame", "", Rect2(
			Vector2((SKIN_FRAME.x-native_extent.x)*0.5, SKIN_FRAME.y-native_extent.y), native_extent)).texture = dynamic_frame
	var tex: Texture2D = item.texture
	var face_width := 138.0
	if tex:
		var extent := tex.get_size()
		# Keep the native portrait proportions and any intentional hair/headgear
		# overhang. PickSkinDlg centers the portrait and insets its foot 13 units.
		var fit := minf(1.0, minf(138.0 / extent.x, 253.0 / extent.y))
		extent *= fit
		face_width = extent.x
		var at := Vector2((SKIN_FRAME.x - extent.x) / 2, SKIN_FRAME.y - 13.0 - extent.y)
		var face := Ui.art(frame,"SkinFace","",Rect2(at,extent))
		face.texture = tex
		SkinPreview.bind_card(face, hero, item.id, _skin_lane, camp)
	var native_camp := Portrait.CAMPS.get(camp,"unknow") as String
	if Portrait.CAMPS.has(camp):
		var emblem := Ui.Assets.get_local(Ui.KIT+"chrfrm_"+native_camp+"_country.png") as Texture2D
		if emblem:
			# This source sprite includes the tall name backing. Scaling both axes
			# together keeps the actual faction emblem from becoming a sliver.
			Ui.art(frame, "SkinFaction", "", Rect2(Vector2(0,0), emblem.get_size() * 0.40)).texture = emblem
	var words := "\n".join(String(_profile.name).split("",false))
	var vertical_name := Ui.label(frame,"SkinGeneralName",words,24,Rect2(12,50,30,178),Color.WHITE)
	vertical_name.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	vertical_name.add_theme_constant_override("outline_size",0)
	vertical_name.add_theme_constant_override("line_spacing",-4)
	var plate_size := Vector2(62,56)
	var plate_left := (SKIN_FRAME.x + face_width) / 2.0 + 2.0 - plate_size.x
	var plate := Ui.art(frame,"SkinCaptionPlate",Ui.HALL+"skin_shelf/skinNameBg.png",
		Rect2(Vector2(plate_left, SKIN_FRAME.y - 10.0 - plate_size.y), plate_size))
	var name_text := str(item.name).left(4)
	var formatted := name_text.left(2)+"\n"+name_text.substr(2) if name_text.length()>2 else name_text
	var name_label := Ui.label(plate,"SkinCaption",formatted,24,Rect2(0,0,62,56),Color("#cdb896"))
	name_label.clip_text = true
	name_label.add_theme_constant_override("outline_size",0)
	name_label.add_theme_constant_override("line_spacing",-2)
	if grade in [2,3]:
		var grade_path := Ui.HALL+"skin_shelf/skinGrade%d.png"%grade
		var icon := Ui.Assets.get_local(grade_path) as Texture2D
		if icon:
			Ui.art(frame,"SkinRarity",grade_path,Rect2(Vector2(116,-12),icon.get_size()*0.80))
	elif grade==4:
		var fx := Badge.new()
		if fx.mount(Ui.BASE,"shishi",true):
			fx.name = "SkinEpicGrade"
			frame.add_child(fx)
			fx.position = Vector2(143,16)
			fx.scale = Vector2.ONE*0.8
			fx.set_active(Prefs.live().motion=="full")
			_badges.append(fx)
		else:
			fx.free()
	# PickSkinDlg:1975–1979 uses the original-size equipped marker anchored
	# at the portrait's left edge and the frame's bottom, not a confirm effect.
	var check := Ui.Assets.get_local(Ui.HALL+"collection_upgrade/public_had_get_reawred.png") as Texture2D
	if check:
		var mark_at := Vector2((SKIN_FRAME.x - face_width) / 2, SKIN_FRAME.y - check.get_height())
		var checked := Ui.art(frame,"SkinInUse","",Rect2(mark_at,check.get_size()))
		checked.texture = check
		_marks[item.id] = checked


func _choose_skin(key: String) -> void:
	if _done or _skin_lane.blocks_card(): return
	skin = key
	# Type 3 submits directly. Do not replay a check-mark animation just before
	# removing the skin page; the check indicates the previously equipped skin.
	_finish.call_deferred()


func _sync_skin() -> void:
	for key: String in _marks:
		_marks[key].visible = key==skin


func _build_brief() -> void:
	_profile = Heroes.profile(hero)
	var doc := _data(Ui.BASE+"lobby/collection_modes/detail-index.json")
	for mode: Dictionary in doc.get(str(Skins.native_id(hero)),{}).get("modes",[]):
		if mode.group=="shenfen":
			_guide = str(mode.get("guide",""))
			break
	_page = Ui.frame(_page,"NativeShowChrSkills",Rect2(0,0,1055,393 if not _guide.is_empty() else 333))
	_card = Portrait.new()
	_card.name = "BriefGeneral"
	_card.configure(Skins.native_id(hero),hero)
	var texture := Faces.portrait(hero,skin)
	if not skin.is_empty() and texture!=null: _card._face = texture
	if not faction.is_empty() and Portrait.CAMPS.has(faction):
		var border := Ui.Assets.get_local("original_pc/avatar_cards/chara_face_frame_"+str(Portrait.CAMPS[faction])+".png") as Texture2D
		if border: _card._frame = border
	_card.select_face(true,false)
	_card.mouse_filter = MOUSE_FILTER_IGNORE
	_card.focus_mode = FOCUS_NONE
	Ui.put(_page,_card,Rect2(55,51,175,233))
	_hp(_card,int(_profile.get("hp",0))+int(self_role=="zhu"))
	_scroll = ScrollContainer.new()
	_scroll.name = "BriefSkillViewport"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Ui.put(_page,_scroll,Rect2(285,51,700,233))
	_text = RichTextLabel.new()
	_text.name = "BriefSkillText"
	_text.size_flags_horizontal = SIZE_EXPAND_FILL
	_text.fit_content = true
	_text.scroll_active = false
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_override("normal_font",Ui.HudArt.FONT)
	_text.add_theme_font_size_override("normal_font_size",24)
	_text.add_theme_color_override("default_color",Ui.PAPER)
	_text.add_theme_color_override("font_outline_color",Color("#302925"))
	_text.add_theme_constant_override("outline_size",3)
	_scroll.add_child(_text)
	_spell_positive = _data("res://assets/local/"+Ui.KIT+"spell-positive.json")
	_render_brief()
	if not _guide.is_empty():
		_guide_toggle = Button.new()
		_guide_toggle.name = "ArmyBriefGuide"
		_guide_toggle.flat = true
		Ui.put(_page,_guide_toggle,Rect2(423,328,209,54))
		Ui.art(_guide_toggle,"NativeGuideButton","original_pc/front/activity_hulao_front/pub_btn_common2.png",Rect2(0,0,209,54))
		_guide_label = Ui.label(_guide_toggle,"GuideCaption","点击查看简要攻略",24,Rect2(0,0,209,54),Color("#f5ffdf"))
		_guide_toggle.accessibility_name = _guide_label.text
		_guide_toggle.pressed.connect(_toggle_guide)
	_mount_map()


func _hp(card: Control, hp: int) -> void:
	for i in mini(5,hp):
		var height := 205.0-19*i
		Ui.art(card,"BriefHp%d"%i,"original_pc/player/game_blood_green.png",Rect2(8,height,18,17))


func _toggle_guide() -> void:
	_guide_only = not _guide_only
	_guide_label.text = "点击查看详细描述" if _guide_only else "点击查看简要攻略"
	_guide_toggle.accessibility_name = _guide_label.text
	_render_brief()
	_scroll.scroll_vertical = 0


func _render_brief() -> void:
	_text.clear()
	if _guide_only:
		_text.add_text(_guide)
		return
	var names: Array = _profile.get("skill_names",[])
	var ids: Array = _profile.get("spell_ids",[])
	for i in mini(names.size(),ids.size()):
		if i>0: _text.add_text("\n\n")
		var desc := str(Spells.DESCRIPTIONS.get(int(ids[i]),""))
		var positive := int(_spell_positive.get(str(ids[i]),0))
		if positive in [1,2]:
			var icon := Ui.Assets.get_local(Ui.KIT+("sp_zhu.png" if positive==1 else "sp_bei.png")) as Texture2D
			if icon: _text.add_image(icon,30,30)
		_text.push_color(Color("#ffdf57"))
		_text.add_text(str(names[i]))
		_text.pop()
		if not desc.is_empty(): _text.add_text(" "+desc)


func _arrange() -> void:
	if size.x<1.0 or size.y<1.0: return
	_clock.position = Vector2((size.x-Ui.BAR_SIZE.x)/2,size.y-(92 if phase=="brief" else 40))
	if _prompt:
		_prompt.position = Vector2(0,_clock.position.y-41)
		_prompt.size = Vector2(size.x,38)
	match phase:
		"identity": _page.position = Vector2((size.x-1020)/2,0)
		"skin":
			_band.position = Vector2(0,(size.y-SKIN_BAND)/2+15)
			_band.size = Vector2(size.x,SKIN_BAND)
			_heading.position.y = _band.position.y-30
			var width := maxf(1.0, minf(size.x - 140.0, _skin_row.get_child_count() * 196.0))
			_skin_lane.position = Vector2((size.x-width)/2, (size.y - SKIN_LANE_HEIGHT) / 2)
			_skin_lane.size = Vector2(width, SKIN_LANE_HEIGHT)
		"brief":
			var room := Vector2(size.x - BRIEF_GUTTER * 2.0, size.y - 190.0)
			var fit := clampf(minf(room.x / _page.size.x, room.y / _page.size.y), 0.01, 1.0)
			_page.scale = Vector2.ONE * fit
			_page.position = (size - _page.size * fit) / 2
