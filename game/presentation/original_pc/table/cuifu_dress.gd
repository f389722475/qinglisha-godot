extends Control
## UIXiChangDlg(1476), UIDressingSelCard and UICharacterSelCard, PC 4.6.1.0.
## Owns the outfit chooser and forwards the authoritatively offered 1475/1477 dialogs.
signal submitted(id: String, request: int, revision: int)
const Assets := preload("res://appearance/local_resources.gd")
const HUD := preload("res://presentation/original_pc/hud/hud_art.gd")
const Rules := preload("res://rules/pc_native_cuifu_rules.gd")
const Text := preload("res://content/pc_hero_skill_text.gd")
const Glow := preload("res://presentation/original_pc/table/cuifu_glow.gd")
const CaiQiu := preload("res://presentation/original_pc/table/cuifu_caiqiu.gd")
const SelectString := preload("res://presentation/original_pc/table/select_string_dialog.gd")
const GuiDianTitle := preload("res://assets/local/original_pc/cuifu_dialog/guidian_title.png")
const StatPlate := preload("res://assets/local/original_pc/cuifu_dialog/game_item_txt_bg_short.png")
const LiveOutfit := preload("res://appearance/pc_cuifu_portrait.gd")
const DIR := "original_pc/cuifu_dialog/"
const CARD := Vector2(175, 233)
const GAP := 46 # UIDressingSelCard.ctor: hPadding=23 on each side
var _canvas:=Control.new()
var buttons:Array[TextureButton]=[]
var _fx:Glow
var _confirm:Node2D
var _tip:=NinePatchRect.new()
var _description:=RichTextLabel.new()
var _hint:Label
var _ops:Dictionary={}
var _stamp:=Vector2i(-1,-1)
var selected:=0
var _sent:=false
var _caiqiu: CaiQiu
var _guidian: SelectString

static func matches(d:Dictionary)->bool:
	return _matches_dress(d) or owns_reply_clock(d)

static func owns_reply_clock(d: Dictionary) -> bool:
	return CaiQiu.matches(d) or Rules.is_guidian_stat(d)

static func _matches_dress(d:Dictionary)->bool:
	if d.get("kind")!=Rules.ASK or d.get("options",[]).size()!=3:return false
	var seen:={}
	for op:Dictionary in d.options:
		if op.get("action")!="cx_dress" or op.get("effective") not in Rules.STYLES or seen.has(op.effective):return false
		seen[op.effective]=true
	return true

func pic(parent:Control,key:String,center:Vector2,span:=Vector2.ZERO)->TextureRect:
	var n:=TextureRect.new()
	n.texture=Assets.get_local(key) as Texture2D
	n.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	n.stretch_mode=TextureRect.STRETCH_SCALE
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	n.size=n.texture.get_size() if span==Vector2.ZERO and n.texture!=null else span
	n.position=center-n.size*0.5
	parent.add_child(n)
	return n

func label(parent:Control,value:String,at:Vector2,span:Vector2,point:int)->Label:
	var n:=Label.new();n.text=value;n.position=at;n.size=span
	n.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	n.add_theme_font_override("font",HUD.FONT);n.add_theme_font_size_override("font_size",point)
	n.add_theme_color_override("font_outline_color",Color("#42332b"));n.add_theme_constant_override("outline_size",2)
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(n);return n

func clip(key:String)->Node2D:
	var scene:=Assets.get_local(DIR+key+".tscn") as PackedScene
	assert(scene!=null,"Missing PC outfit selection animation "+key)
	var obj:=scene.instantiate() as Node2D
	return obj

func midpoint(slot:int)->Vector2:
	return Vector2(667+(slot-2)*(CARD.x+GAP),415)

func _ready()->void:
	name="PCXiShang1476"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP;z_index=35;clip_contents=true
	add_child(_canvas);_canvas.size=Vector2(1334,750);_canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pic(_canvas,DIR+"tc_bg.png",Vector2(667,375))
	pic(_canvas,DIR+"title.png",Vector2(668.5,204))
	for i in range(1,4):
		var center:=midpoint(i)
		pic(_canvas,"original_pc/army_draft/game_chr_bg_selectable.png",center+Vector2(0,-4))
		pic(_canvas,"original_pc/avatar_cards/chara_face_frame_wei.png",center)
		var pose:=pic(_canvas,LiveOutfit.STATIC_FACE,center) # getFacePath(860, 86001), below the dressing mask.
		pose.position=center+CARD*0.5-Vector2(5,5)-pose.size
		var live:=LiveOutfit.new()
		_canvas.add_child(live)
		if live.configure(i):
			live.position=center+CARD*0.5-Vector2(5,5)-live.size
		else:
			live.queue_free()
			push_warning("Missing verified PC outfit rig %d; showing the underlying static face."%i)
		pic(_canvas,"original_pc/avatar_cards/brand_kun.png",center+Vector2(CARD.x/2-20,CARD.y/2-18),Vector2(28,28))
		var nm:=String(Rules.DRESSES[i-1])
		var top:=center-CARD*0.5
		for j in nm.length():
			label(_canvas,nm[j],top+Vector2(3,34+j*21),Vector2(28,25),23)
		var btn:=TextureButton.new();btn.name="Dress%d"%i;btn.position=top;btn.size=CARD;btn.ignore_texture_size=true
		btn.focus_mode=Control.FOCUS_ALL;btn.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND;btn.accessibility_name=nm
		btn.pressed.connect(choose.bind(i));_canvas.add_child(btn);buttons.append(btn)
	_fx=Glow.new();_canvas.add_child(_fx)
	_confirm=clip("QueRenAnNiu1");_fx.add_child(_confirm);_confirm.position=Vector2(0,60)
	_fx.hide()
	_hint=label(_canvas,"",Vector2(267,578),Vector2(800,54),24)
	_tip.texture=Assets.get_local("original_pc/skill_input/pubui_tip.9.png") as Texture2D # same RGBA as lobby_help_bg
	_tip.patch_margin_left=35;_tip.patch_margin_right=35;_tip.patch_margin_top=30;_tip.patch_margin_bottom=30
	_tip.mouse_filter=Control.MOUSE_FILTER_IGNORE;_canvas.add_child(_tip)
	_description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;_description.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_description.fit_content=true;_description.scroll_active=false
	_description.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	_description.add_theme_font_override("normal_font",HUD.FONT);_description.add_theme_font_size_override("normal_font_size",26)
	_description.add_theme_constant_override("line_separation",0)
	_description.add_theme_color_override("default_color",Color8(222,213,167))
	_tip.add_child(_description);_tip.hide()
	resized.connect(_layout);_layout();hide()

func _layout()->void:
	var factor:=minf(size.y/750.0,size.x/1334.0)
	_canvas.scale=Vector2.ONE*factor;_canvas.position=(size-_canvas.size*factor)*0.5

func show_decision(d:Dictionary, window:Dictionary = {})->void:
	if _guidian != null and _guidian.visible and not Rules.is_guidian_stat(d):
		_guidian.dismiss()
	if CaiQiu.matches(d):
		if _caiqiu == null:
			_caiqiu = CaiQiu.new()
			add_child(_caiqiu)
			_caiqiu.submitted.connect(submitted.emit)
		_canvas.hide()
		show()
		_caiqiu.show_decision(d, window)
		return
	if _caiqiu != null and _caiqiu.visible:
		_caiqiu.show_decision({}, {})
	if Rules.is_guidian_stat(d):
		_show_guidian(d, window)
		return
	_canvas.show()
	if not _matches_dress(d):
		_stamp=Vector2i(-1,-1);_ops.clear();selected=0;_sent=false;hide();return
	var now:=Vector2i(int(d.request_id),int(d.revision))
	show()
	if _stamp==now:return
	_stamp=now;selected=0;_ops.clear();_sent=false;_tip.hide();_fx.hide()
	_hint.text="你已触发袭裳，请选择一个形象，并获得对应技能"
	for op:Dictionary in d.options:
		_ops[Rules.STYLES.find(op.effective)+1]=String(op.id)

func _show_guidian(d: Dictionary, window: Dictionary) -> void:
	if _guidian == null:
		_guidian = SelectString.new()
		add_child(_guidian)
		_guidian.submitted.connect(submitted.emit)
	var options: Array[Dictionary] = []
	var cancel := ""
	for op: Dictionary in d.options:
		if op.action == "cx_stat":
			var index := int(op.effective)
			options.append({"index": index, "caption": Rules.STATS[index], "id": op.id})
		elif op.action == "pass":
			cancel = String(op.id)
	var hint := "你可以发动褽装，令其中1项数值-1以发动裁裘" if d.stage == "lower" else "你已触发褽装，请令其中1项数值+1"
	_canvas.hide()
	show()
	_guidian.present(GuiDianTitle, StatPlate, options, hint, cancel, Vector2i(int(d.request_id), int(d.revision)), window)

func choose(slot:int)->void:
	if not is_visible_in_tree() or _sent or not _ops.has(slot):return
	if selected==slot:
		_sent=true
		submitted.emit(_ops[slot],_stamp.x,_stamp.y)
		return
	selected=slot;_fx.position=midpoint(slot)+Vector2(0,-10);_fx.restart();_fx.show()
	var p:=_confirm.get_node("AnimationPlayer") as AnimationPlayer
	p.stop();p.play(&"native");p.advance(0)
	_hint.text="你已触发袭裳，获得当前形象，并获得技能褽装"
	# ChrTip L8,18,40–62. The PNG's shadow margins (18,10,29,39)
	# are in addition to its text padding (30,20,30,20), not part of it.
	_description.clear()
	_description.position=Vector2(48,30);_description.size=Vector2(400,0)
	_description.push_color(Color("#fcff0a"));_description.add_text("褽装(%s)"%Rules.DRESSES[slot-1]);_description.pop()
	_description.add_text(": "+str(Text.DESCRIPTIONS[1476+slot])) # Keep literal [wèi]; no BBCode parsing.
	_description.size.y=_description.get_content_height()
	_tip.size=Vector2(507,_description.size.y+89)
	var left:=midpoint(slot).x+CARD.x/2
	if slot==3:left=midpoint(slot).x-CARD.x/2-_tip.size.x
	_tip.position=Vector2(clampf(left,0,1334-_tip.size.x),clampf(425-_tip.size.y/2,0,750-_tip.size.y))
	_tip.show()
