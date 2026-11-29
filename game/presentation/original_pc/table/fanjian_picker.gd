extends Control
## Retail UIFanjianDlg serves guesses (56), declarations (1104), and the
## mandatory remaining-suit choice for BingDe (1631).
signal submitted(id:String, request:int, revision:int)
signal declaration_canceled
const Art:=preload("res://presentation/original_pc/table/portrait_art.gd")
const Assets:=preload("res://appearance/local_resources.gd")
const DialogTime:=preload("res://presentation/original_pc/hud/self_timebar.gd")
const BASE:="original_pc/fanjian/"
const MOU:="original_pc/mou_fanjian/"
const BING_TITLE := "original_pc/skill_zone_titles/game_skill_tittle_1631.png"
const SUITS:=["heart","diamond","spade","club"]
const NAMES:=["红桃","方块","黑桃","梅花"]
const CONTENT_HEIGHT:=172.0
const CELL:=180.0
const TITLE_RUN:=35.0
const TIP_RUN:=40.0
const GAP:=20.0
var _band:=NinePatchRect.new()
var _title:TextureRect
var _clock:=DialogTime.new()
var _tip:Label
var _declare_tip:RichTextLabel
var _declare_cancel:TextureButton
var _buttons:Array[TextureButton]=[]
var _opts:Dictionary={}
var _stamp:=Vector2i(-1,-1)
var _sent:=false
var _declaring := false
var _bing_de := false

static func matches(d:Dictionary)->bool:
	if is_bing_de(d, "bing_suit"):
		var remaining: Array = d.get("options", [])
		if remaining.is_empty() or remaining.size() > SUITS.size(): return false
		var seen_suits := {}
		for op: Dictionary in remaining:
			var suit := String(op.get("suit", ""))
			if op.get("action") != "sp4_bing_suit" or suit not in SUITS or seen_suits.has(suit): return false
			seen_suits[suit] = true
		return true
	if d.get("kind")!="pc_hero_skill" or d.get("effect")!="fanjian":return false
	if d.get("options",[]).size()!=4 or int(d.get("target",-1))!=int(d.get("actor",-2)):return false
	var seen:={}
	for op:Dictionary in d.options:
		var suit:String=op.get("suit","")
		if op.get("action")!="guess" or op.get("skill")!="fanjian" or suit not in SUITS or seen.has(suit):return false
		seen[suit]=true
	return true


static func is_bing_de(d: Dictionary, stage: String) -> bool:
	return d.get("kind") == "pc_native_sp4_bureau_choice" and d.get("effect") == "sp4_bingde" and d.get("stage") == stage


func _ready()->void:
	name="PCFanjian56"
	z_index=32;mouse_filter=MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_band.name="SpellTitleBand"
	_band.texture=Assets.get_local("original_pc/avatar_cards/game_skill_tittle_bg.png") as Texture2D
	# UIGameBaseDlg._initUI: cap-inset {659,72,1,1} in the 1334x125 sprite.
	_band.patch_margin_left=659;_band.patch_margin_right=674
	_band.patch_margin_top=72;_band.patch_margin_bottom=52
	_band.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(_band)
	var tex:=Assets.get_local(BASE+"game_skill_tittle_56.png") as Texture2D
	_title=Art.pic(_band,tex,Vector2.ZERO)
	for i in SUITS.size():
		var icon:=Assets.get_local(BASE+"dialog_pokercolor%d.png"%i) as Texture2D
		if icon==null:push_error("Missing retail FanJian suit asset %d"%i);continue
		var b:=Art.hit(_band,"Suit_"+SUITS[i],NAMES[i],icon,Vector2.ZERO,icon.get_size())
		b.pressed.connect(_pick.bind(SUITS[i]))
		_buttons.append(b)
	_clock.scale.x=0.8;_band.add_child(_clock)
	_tip=Art.label(_band,"请选择你猜测的花色",Vector2.ZERO,Vector2(600,TIP_RUN),24,Color8(221,187,78))
	_tip.add_theme_constant_override("outline_size",0)
	var font:=FontVariation.new();font.base_font=Art.HUD.FONT;font.spacing_glyph=-2
	_tip.add_theme_font_override("font",font)
	_declare_tip = RichTextLabel.new()
	_declare_tip.name = "DeclareTip"
	_declare_tip.mouse_filter = MOUSE_FILTER_IGNORE
	_declare_tip.scroll_active = false
	_declare_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_declare_tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_declare_tip.add_theme_font_override("normal_font", font)
	_declare_tip.add_theme_font_size_override("normal_font_size", 24)
	_declare_tip.add_theme_color_override("default_color", Color8(221,187,78))
	Art.mount(_band, _declare_tip, Vector2.ZERO, Vector2(650, TIP_RUN))
	var cancel_tex := Assets.get_local("original_pc/avatar_cards/game_skill_btn_cancel.png") as Texture2D
	if cancel_tex != null:
		_declare_cancel = Art.hit(_band, "DeclareCancel", "取消", cancel_tex, Vector2.ZERO, cancel_tex.get_size())
		var cancel_word := Assets.get_local("original_pc/avatar_cards/game_skill_label_cancel.png") as Texture2D
		if cancel_word != null: Art.pic(_declare_cancel, cancel_word, (cancel_tex.get_size() - cancel_word.get_size()) * 0.5)
		_declare_cancel.pressed.connect(_back)
	resized.connect(_layout);hide()

func present(d:Dictionary,window:Dictionary)->void:
	if not matches(d):
		_stamp=Vector2i(-1,-1);_opts.clear();_sent=false;_clock.bind_window({});hide()
		return
	_bind(d, d.options, "suit", false, is_bing_de(d, "bing_suit"))
	show();_clock.bind_window(window);_layout()


func present_declaration(d: Dictionary, options: Array[Dictionary], card_name: String) -> void:
	_bind(d, options, "declared_suit", true)
	# This color dialog is opened on the existing play request, not a fresh timed reply.
	_clock.bind_window({})
	_declare_tip.clear()
	_declare_tip.add_text("你可宣言此")
	_declare_tip.push_color(Color("#8ffff6"))
	_declare_tip.add_text(card_name)
	_declare_tip.pop()
	_declare_tip.add_text("的花色，并令目标猜测正误")
	show()
	_layout()


func _bind(d: Dictionary, options: Array, suit_key: String, declare: bool, bing_de := false) -> void:
	var stamp:=Vector2i(int(d.request_id),int(d.revision))
	if stamp!=_stamp or _declaring != declare or _bing_de != bing_de:
		_stamp=stamp;_opts.clear();_sent=false
		for op:Dictionary in options:_opts[op[suit_key]]=String(op.id)
	_declaring = declare
	_bing_de = bing_de
	name = "PCBingDe1631" if bing_de else ("PCFanjian1104" if declare else "PCFanjian56")
	var path := BING_TITLE if bing_de else ((MOU + "game_skill_tittle_1104.png") if declare else (BASE + "game_skill_tittle_56.png"))
	var tex := Assets.get_local(path) as Texture2D
	if _title.texture != tex:
		_title.texture = tex
		if tex != null: _title.size = tex.get_size()
	_tip.visible = not declare
	_tip.text = "请选择1种花色" if bing_de else "请选择你猜测的花色"
	_declare_tip.visible = declare
	if _declare_cancel != null: _declare_cancel.visible = declare

func _layout()->void:
	if _tip==null:return
	var clock_h:=DialogTime.DESIGN.y if _clock.visible else 0.0
	# UIGameBaseDlg.onLayout: titleHeight=50, contentHeight=172,
	# no cancel row, timebar (27 if present), tips=40, plus 40.
	var dialog_h:=50.0+CONTENT_HEIGHT+clock_h+TIP_RUN+40.0
	_band.size=Vector2(size.x,dialog_h)
	_band.position=Vector2(0,(size.y-dialog_h)/2.0)
	_title.position=Vector2((size.x-_title.size.x)/2.0,0)
	# Native UIFanjianDlg L94: bottom-up y=(172-119)/2 at a centered content layer.
	var y:=TITLE_RUN+CONTENT_HEIGHT-(CONTENT_HEIGHT-119.0)/2.0
	# UIFanjianDlg 70–77 removes used BingDe suits before laying out the
	# remaining positions. Source-image index/receipt do not change.
	var shown := _buttons.size() if not _bing_de else _opts.size()
	var column := 0
	for button: TextureButton in _buttons:
		button.visible = not _bing_de or _opts.has(String(button.name).trim_prefix("Suit_"))
		if not button.visible: continue
		var center:=Vector2(size.x/2.0+(column-(shown-1)*0.5)*CELL,y)
		button.position=center-button.size/2.0
		column += 1
	_clock.position=Vector2((size.x-DialogTime.DESIGN.x*0.8)/2,TITLE_RUN+CONTENT_HEIGHT+GAP)
	_tip.position=Vector2((size.x-_tip.size.x)/2,_clock.position.y+clock_h)
	_declare_tip.position = Vector2((size.x-_declare_tip.size.x)/2, _clock.position.y)
	if _declare_cancel != null:
		# UIFanjianDlg L107 uses TOP_CENTER's child at (cx+400,-15), not a center-row button.
		_declare_cancel.position = Vector2(size.x/2 + 400, _clock.position.y + 15) - _declare_cancel.size/2.0

func _pick(suit:String)->void:
	if not visible or _sent or not _opts.has(suit):return
	_sent=true
	submitted.emit(_opts[suit],_stamp.x,_stamp.y)

func _back() -> void:
	if visible and _declaring and not _sent: declaration_canceled.emit()

func _input(e:InputEvent)->void:
	if not is_visible_in_tree():return
	if e.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_focus_next") or e.is_action_pressed("ui_focus_prev"):
		if _buttons.is_empty():return
		var keys := _buttons.filter(func(button: TextureButton) -> bool: return button.visible)
		if _declaring and _declare_cancel != null: keys.append(_declare_cancel)
		if keys.is_empty(): return
		var owner:=get_viewport().gui_get_focus_owner()
		var i:=keys.find(owner)
		var step:=1 if e.is_action_pressed("ui_focus_next") else -1
		keys[posmod(i+step,keys.size()) if i>=0 else (0 if step==1 else keys.size()-1)].grab_focus()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_accept") and get_viewport().gui_get_focus_owner() not in _buttons and (not _declaring or get_viewport().gui_get_focus_owner() != _declare_cancel):
		get_viewport().set_input_as_handled()
