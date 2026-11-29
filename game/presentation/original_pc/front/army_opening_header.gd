extends Control
## SelectCharacter's already-public lord result and the public LittleMap widget.
const Local := preload("res://appearance/local_resources.gd")
const Hud := preload("res://presentation/original_pc/hud/hud_art.gd")
const Prefs := preload("res://application/client_preferences.gd")
const PortraitCard := preload("res://presentation/original_pc/table/avatar_card.gd")
const Generals := preload("res://content/pc_hero_batch01.gd")
const KIT := "original_pc/army_lord_select/"
const MAP_SIZE := Vector2(278,166)
const TOKEN := Vector2(38,58)
const LORD_CARD := Vector2(175,233)
const LORD_BODY := Vector2(788,273) # SelectCharacter L4087–4092, including the 43-wide badge.
const LORD_VIEW := Vector2(848,273)
const ROLE_NAMES := {"zhu":"主公","zhong":"忠臣","fan":"反贼","nei":"内奸"}
const ROLE_COLORS := {"zhu":Color("#df792f"),"zhong":Color("#f7df4b"),"fan":Color("#8ac768"),"nei":Color("#4eafec")}
const ROLE_ART := {"zhu":1,"zhong":2,"fan":3,"nei":4}
# Installed config5 CharacterData.lua L9/20, 136/147, 261/272.
const PUB_GUIDE := {
	"pc_hero_1": ["能够将手牌分配给队友，并以此回复自己的体力；做主公时可以保证输出能力。","诸葛连弩、桃"],
	"pc_hero_8": ["可以按照需要调整自己的手牌，自身能力很强；做主公时可以更快脱离濒死的危险状态。","各类装备牌"],
	"pc_hero_15": ["可以获得敌人的攻击牌；在做主公时可以保证防御能力。","桃、南蛮入侵、万箭齐发"],
}
const OTHER_DEPTH := [165.0,70.0,20.0,20.0,20.0,70.0,165.0]
var self_role := ""
var lord_seat := -1
var lord_hero := ""
var animate_map_entry := true
var _map_anchor: Control
var _map: Control
var _lord: Control
var _remote: Array[TextureRect] = []
var _map_tween: Tween
var _reveal_tween: Tween
var _card_face: Control
var _card_back: TextureRect
var _strategy: ScrollContainer
var _guide_tactics: Label
var _guide_keys: Control


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if not ROLE_NAMES.has(self_role) or lord_seat not in range(8):return
	name = "ArmyIdentityHint"
	accessibility_name = "我（%s）　主公：%d 号位" % [ROLE_NAMES[self_role],lord_seat + 1]
	if not lord_hero.is_empty():_build_lord()
	_build_map()
	resized.connect(_arrange)
	Prefs.live().motion_changed.connect(_motion_changed)
	_arrange()
	if animate_map_entry and Prefs.live().motion == "full":
		# SelectCharacter L2431–2438 enters from the right independently of the draft cards.
		_map.position.x = 50
		_map.modulate.a = 0.0
		_map_tween = create_tween().set_parallel()
		_map_tween.tween_property(_map,"position:x",0.0,0.4)
		_map_tween.tween_property(_map,"modulate:a",1.0,1.0/6.0)


func _art(where: Control, id: String, path: String, bounds: Rect2) -> TextureRect:
	var sprite := TextureRect.new()
	sprite.name = id
	sprite.mouse_filter = MOUSE_FILTER_IGNORE
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.texture = Local.get_local(path) as Texture2D
	where.add_child(sprite)
	sprite.position = bounds.position
	sprite.size = bounds.size
	return sprite


func _label(where: Control, id: String, text_here: String, bounds: Rect2, px: int, color: Color) -> Label:
	var label := Label.new()
	label.name = id
	label.text = text_here
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",Hud.FONT)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_outline_color",Color("#302925"))
	label.add_theme_constant_override("outline_size",3)
	where.add_child(label)
	label.position = bounds.position
	label.size = bounds.size
	return label


func _build_map() -> void:
	# SgsApp L9884–9902: 278×166 with extra four pixels on each side of the black.
	_map_anchor = Control.new()
	_map_anchor.name = "ArmyLittleMap"
	_map_anchor.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_map_anchor)
	_map = Control.new()
	_map.name = "MapPaint"
	_map.mouse_filter = MOUSE_FILTER_IGNORE
	_map_anchor.add_child(_map)
	_map.size = MAP_SIZE
	var under := ColorRect.new()
	under.name = "MapBackdrop"
	under.mouse_filter = MOUSE_FILTER_IGNORE
	under.color = Color8(0,0,0,75)
	_map.add_child(under)
	under.position = Vector2(-4,0)
	under.size = Vector2(286,166)
	for opponent in range(1,8):
		var number := posmod(opponent-lord_seat,8)+1 # Number 1 is always the public lord.
		var art := "little_map_emperor" if number == 1 else "little_map_other"
		_remote.append(_seat_token("Seat_%d"%opponent,art,number))
	var self_number := posmod(-lord_seat,8)+1
	var own := _seat_token("OwnSeat","little_map_fig%d"%int(ROLE_ART[self_role]),self_number)
	own.position = Vector2(275,162) - TOKEN
	_label(_map,"LocalIdentityAndPublicLord","我（%s）"%ROLE_NAMES[self_role],Rect2(0,126,278,39),30,ROLE_COLORS[self_role])


func _seat_token(id: String, art: String, number: int) -> TextureRect:
	var sprite := _art(_map,id,KIT+art+".png",Rect2(Vector2.ZERO,TOKEN))
	sprite.set_meta("position_number",number)
	_label(sprite,"SeatNumber",str(number),Rect2(-2 if number==1 else 0,31,38,29),19,Color("#d7c09c"))
	return sprite


func _build_lord() -> void:
	_lord = Control.new()
	_lord.name = "ConfirmedLord"
	_lord.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_lord)
	_lord.size = LORD_VIEW
	var back := NinePatchRect.new()
	back.name = "NativeLordInfoFrame"
	back.texture = Local.get_local(KIT+"game_chr_info_bg.png") as Texture2D
	back.mouse_filter = MOUSE_FILTER_IGNORE
	if back.texture:
		var border := back.texture.get_size()/3
		back.patch_margin_left = int(border.x)
		back.patch_margin_right = int(border.x)
		back.patch_margin_top = int(border.y)
		back.patch_margin_bottom = int(border.y)
	_lord.add_child(back)
	back.position = Vector2(30,0)
	back.size = LORD_BODY
	_card_face = Control.new()
	_card_face.name = "LordFaceLayer"
	_card_face.mouse_filter = MOUSE_FILTER_IGNORE
	back.add_child(_card_face)
	_card_face.position = Vector2(87,20)
	_card_face.size = LORD_CARD
	_card_face.pivot_offset = LORD_CARD/2
	var card := PortraitCard.new()
	card.name = "LordPortrait"
	card.configure(int(lord_hero.trim_prefix("pc_hero_")),lord_hero)
	card.mouse_filter = MOUSE_FILTER_IGNORE
	card.focus_mode = FOCUS_NONE
	_card_face.add_child(card)
	card.size = LORD_CARD
	card.select_face(true,false)
	# This preview is already public, never a candidate or another seat's selection.
	_art(card,"PublicLordBadge","original_pc/player/game_figure_zhu.png",Rect2(132,-4,43,47))
	for i in int(Generals.profile(lord_hero).hp):
		var y := LORD_CARD.y - 10.0 - 19.0*i
		_art(card,"LordHpSlot_%d"%i,"original_pc/player/game_blood_gray.png",Rect2(9,y-19,20,19))
		_art(card,"LordHpPip_%d"%i,"original_pc/player/game_blood_green.png",Rect2(11,y-18,18,17))
	_art(back,"LordTitlePlate",KIT+"game_chr_info_title_bg.png",Rect2((LORD_BODY.x-280)/2,4,280,41))
	_label(back,"LordChosen","主公已选将",Rect2(225,2,338,44),40,Color("#f8f2d5"))
	_build_guide(back)
	_card_back = _art(back,"LordSelectionBack","original_pc/army_draft/game_chr_bk.png",Rect2(94,8,193,257))
	_card_back.pivot_offset = _card_back.size/2
	if Prefs.live().motion == "full":
		_play_reveal()
	else:
		_settle_reveal()


func _build_guide(back: Control) -> void:
	var guide: Array = PUB_GUIDE.get(lord_hero,[])
	if guide.size() != 2: return
	_strategy = ScrollContainer.new()
	_strategy.name = "PublicLordGuide"
	_strategy.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_strategy.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	back.add_child(_strategy)
	_strategy.position = Vector2(272,45)
	_strategy.size = Vector2(420,200)
	var scroll_content := Control.new()
	scroll_content.mouse_filter = MOUSE_FILTER_IGNORE
	_strategy.add_child(scroll_content)
	# Shape to the actual pane before assigning minimums. A Label initialized
	# with the long unwrapped text can retain its original width after autowrap.
	var ink := Hud.FONT.get_multiline_string_size(guide[0],HORIZONTAL_ALIGNMENT_LEFT,420,26).y
	var line_count := maxi(1,roundi(ink/Hud.FONT.get_height(26)))
	var text_height := ceilf(ink+float(line_count-1)*3.0)
	_guide_tactics = _label(scroll_content,"LordStrategy","",Rect2(0,4,420,text_height),26,Color("#f8f2d5"))
	_guide_tactics.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide_tactics.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_guide_tactics.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_guide_tactics.text = guide[0]
	_guide_keys = Control.new()
	_guide_keys.mouse_filter = MOUSE_FILTER_IGNORE
	scroll_content.add_child(_guide_keys)
	_guide_keys.position.y = text_height+8
	_guide_keys.size = Vector2(420,36)
	_label(_guide_keys,"LordKeyLabel","关键卡牌：",Rect2(0,0,130,36),26,Color("#ffd163"))
	var cards := _label(_guide_keys,"LordKeyCards",guide[1],Rect2(130,0,290,36),26,Color("#f8f2d5"))
	cards.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	scroll_content.custom_minimum_size = Vector2(420,text_height+48)


func _play_reveal() -> void:
	# SelectCharacter L4257–4330. Its un-cascaded Cocos card root can itself
	# be transparent without fading child sprites. Only the back fades visibly.
	_card_face.hide()
	if _strategy: _strategy.hide()
	_reveal_tween = create_tween()
	_reveal_tween.tween_interval(0.3)
	_reveal_tween.tween_property(_card_back,"scale",Vector2.ONE*1.6,0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_reveal_tween.parallel().tween_property(_card_back,"modulate:a",0.0,0.2)
	_reveal_tween.tween_callback(func() -> void:
		_card_back.hide()
		_card_face.scale = Vector2.ONE*1.6
		_card_face.show())
	_reveal_tween.tween_property(_card_face,"scale",Vector2.ONE,0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	if _strategy:
		_reveal_tween.tween_callback(func() -> void:
			_guide_tactics.position.x = LORD_BODY.x-_strategy.position.x
			_guide_keys.position.x = _guide_tactics.position.x
			_strategy.show())
		_reveal_tween.tween_property(_guide_tactics,"position:x",0.0,0.1)
		_reveal_tween.parallel().tween_property(_guide_keys,"position:x",0.0,0.1).set_delay(0.05)
	_reveal_tween.finished.connect(_settle_reveal)


func _settle_reveal() -> void:
	if _card_back:
		_card_back.hide()
		_card_face.scale = Vector2.ONE
		_card_face.show()
	if _strategy:
		_guide_tactics.position.x = 0
		_guide_keys.position.x = 0
		_strategy.show()


func _arrange() -> void:
	if not _map_anchor or size.x<1 or size.y<1:return
	_map_anchor.position = Vector2(size.x-MAP_SIZE.x,0)
	# SgsConfig PlayerPos[7], projected by SgsApp L10459–64 into the minimap.
	var space := (size.x-1225.0-20.0)/6.0 + 175.0
	for i in _remote.size():
		var px := size.x - 97.5 - space*i
		var down: float = 116.5 + OTHER_DEPTH[i]
		_remote[i].position = Vector2(MAP_SIZE.x*px/size.x,MAP_SIZE.y*down/size.y+6.0) - TOKEN/2
	if _lord: _lord.position = Vector2((size.x-LORD_VIEW.x)/2,20)


func _motion_changed() -> void:
	if Prefs.live().motion == "full":return
	if _map_tween and _map_tween.is_valid():
		_map_tween.kill()
		_map.position.x = 0
		_map.modulate.a = 1.0
	if _reveal_tween and _reveal_tween.is_valid():
		_reveal_tween.kill()
		_settle_reveal()
