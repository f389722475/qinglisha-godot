extends Control
## Native UIHuaShenDlg / CharaFace presentation. Only legal private option IDs reach the rules.
signal submitted(option:String, request:int, revision:int)
const Card := preload("res://presentation/original_pc/table/avatar_card.gd")
const Res := preload("res://appearance/local_resources.gd")
const Hud := preload("res://presentation/original_pc/hud/hud_art.gd")
const RootArt := "original_pc/avatar_cards/"
var _request:=-1
var _revision:=-1
var _stage:=""
var _options:Array=[]
var _forms:Array[Dictionary]=[]
var _matches:Array[Dictionary]=[]
var _verbs:Array[Dictionary]=[]
var _selected:Dictionary={}
var _pass:Dictionary={}
var _commit:Dictionary={}
var _page:=0
var _columns:=1
var _displayed_query:=""
var _remaining:=0
var _press_x:=0.0
var _swiped:=false
var _band:=NinePatchRect.new()
var _title:=TextureRect.new()
var _instructions:=Label.new()
var _summary:=Label.new()
var _index:=Label.new()
var _empty:=Label.new()
var _search_box:=TextureRect.new()
var _search:=LineEdit.new()
var _search_icon:=TextureButton.new()
var _cards:=Control.new()
var _commands:=Control.new()
var _previous:=TextureButton.new()
var _next:=TextureButton.new()
var _confirm:=TextureButton.new()
var _cancel:=TextureButton.new()

func _tex(key:String)->Texture2D:
	return Res.get_local(RootArt+key+".png") as Texture2D

func _place(c:Control,x:float,y:float,w:float,h:float)->void:
	c.position=Vector2(x,y);c.size=Vector2(maxf(1,w),maxf(1,h))

func _picture(node:TextureRect,texture:Texture2D,keep:=false)->void:
	node.texture=texture;node.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED if keep else TextureRect.STRETCH_SCALE
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE

func _ink(label:Label,ink:Color)->void:
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",Hud.FONT);label.add_theme_color_override("font_color",ink)
	label.add_theme_color_override("font_outline_color",Color("#261b12"));label.add_theme_constant_override("outline_size",3)
	label.clip_text=true

func _button(b:TextureButton, key:String, art:String, action:Callable, lettering:="")->void:
	b.name=key;b.ignore_texture_size=true;b.stretch_mode=TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.texture_normal=_tex(art);b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	if not lettering.is_empty():
		var letters:=TextureRect.new();letters.name="Lettering";_picture(letters,_tex(lettering),true);b.add_child(letters)
		letters.anchor_left=0.19;letters.anchor_right=0.81;letters.anchor_top=0.19;letters.anchor_bottom=0.81
	b.pressed.connect(action);add_child(b)

func _ready()->void:
	name="AvatarChoice";z_index=12;set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	var shade:=ColorRect.new();shade.color=Color(0.04,0.025,0.015,0.43);shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(shade);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_band.texture=_tex("game_skill_tittle_bg");_band.patch_margin_top=69;_band.patch_margin_bottom=32
	_band.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(_band)
	_picture(_title,_tex("huashen_title"),true);add_child(_title)
	for lab:Label in [_instructions,_summary,_index,_empty]:
		_ink(lab,Color("#f4deb0"));add_child(lab)
	_empty.text="未找到武将，请更换名称或编号"
	_picture(_search_box,_tex("pub_search_bg"));add_child(_search_box)
	_search.name="Search";_search.placeholder_text="搜武将名／编号";_search.clear_button_enabled=false;_search.context_menu_enabled=false
	for style:String in ["normal","focus","read_only"]:_search.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	_search.add_theme_font_override("font",Hud.FONT);_search.add_theme_color_override("font_color",Color("#fff1ce"))
	_search.add_theme_color_override("font_placeholder_color",Color("#d0b991"));_search.add_theme_color_override("caret_color",Color("#ffd068"))
	_search.text_changed.connect(_filter);add_child(_search)
	_button(_search_icon,"SearchButton","public_search_btn",func()->void:_search.grab_focus();_search.select_all());_search_icon.accessibility_name="搜索武将"
	_cards.name="GeneralCards";_commands.name="SkillChoices"
	for tray:Control in [_cards,_commands]:
		tray.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(tray)
	_button(_previous,"Previous","publicui_arrow_1",func()->void:_turn(-1));_previous.accessibility_name="上一页"
	_button(_next,"Next","publicui_arrow_1",func()->void:_turn(1));_next.accessibility_name="下一页"
	_button(_confirm,"Confirm","game_skill_confirm",_submit_selected,"game_skill_label_confirm");_confirm.accessibility_name="确定"
	_button(_cancel,"Pass","game_skill_btn_cancel",func()->void:_send(_pass),"game_skill_label_cancel");_cancel.accessibility_name="取消／保留现状"
	resized.connect(_arrange)
	set_process(false);hide()

func _process(_delta:float)->void:
	# Native IME / virtual-keyboard commits need not emit Godot's ordinary key signal.
	if _search.visible and _search.text!=_displayed_query:_filter(_search.text)

func _clear(tray:Control)->void:
	for n:Node in tray.get_children():tray.remove_child(n);n.queue_free()

func show_decision(d:Dictionary)->void:
	var req:=int(d.get("request_id",-1));var rev:=int(d.get("revision",-1))
	if req<0 or d.get("kind")!="pc_native_avatar_choice":
		if _request>=0:
			hide();set_process(false);_request=-1;_options=[];_forms.clear();_matches.clear();_verbs.clear();_selected={};_pass={};_commit={}
			_clear(_cards);_clear(_commands)
		return
	if visible and req==_request and rev==_revision:return
	_request=req;_revision=rev;_stage=String(d.avatar_stage);_remaining=int(d.get("remaining",0))
	_options=d.options;_forms.clear();_verbs.clear();_pass={};_commit={};_selected={};_page=0;_swiped=false
	var effect:=""
	for op:Dictionary in _options:
		if effect.is_empty():effect=String(op.get("skill",""))
		match String(op.action):
			"avatar_obtain","avatar_drop","avatar_select":_forms.append(op)
			"pass":_pass=op
			"commit":_commit=op
			_:_verbs.append(op)
	_title.texture=Res.get_local("original_pc/hero_skill_titles/%d.png"%(11130 if effect=="jie_xinsheng" else 136)) as Texture2D if _stage=="birth" else _tex("huashen_title")
	_instructions.text={"choose_deal":"全扩化身 · 选取武将牌（还可获得 %d 张）"%_remaining,
		"identity":"请选择要亮出的化身牌","skill":"请选择此化身的一项技能","menu":"请选择回合边界的化身操作",
		"replacement":"选取未亮出的旧化身，再确认等量换牌","birth":"是否发动新生，获得一张化身牌？"}.get(_stage,"化身")
	_search.visible=_stage=="choose_deal" or _forms.size()>8
	_search_box.visible=_search.visible;_search_icon.visible=_search.visible
	set_process(_search.visible);_search.text="";show();_filter("")

func _filter(term:String)->void:
	_displayed_query=term;_page=0;_selected={};_matches.clear()
	var needle:=term.strip_edges().to_lower();var digits:=needle.trim_prefix("#");var numeric:=digits.is_valid_int()
	var similar:Array[Dictionary]=[]
	for op:Dictionary in _forms:
		var tag:=String(op.avatar_name).to_lower()
		if needle.is_empty() or tag==needle or (numeric and int(op.avatar_id)==int(digits)):_matches.append(op)
		elif not numeric and needle in tag:similar.append(op)
	_matches.append_array(similar);_arrange()

func _turn(by:int)->void:
	var last:=maxi(0,ceili(float(_matches.size())/_columns)-1)
	var next:=clampi(_page+by,0,last)
	if next!=_page:_page=next;_selected={};_render_choices()

func _caption(op:Dictionary)->String:
	match String(op.action):
		"avatar_pick_skill":return String(op.avatar_skill_name)
		"avatar_change":return "更换化身或技能"
		"avatar_reset":return "更换未亮出的化身牌"
		"invoke":return "发动新生"
	return String(op.action)

func _spell_texture(op:Dictionary)->Texture2D:
	if op.get("action")!="avatar_pick_skill" or String(op.avatar_ability).is_empty():return null
	var profile:=Card.Forms.profile(Card.Forms.key(int(op.avatar_id)));var n:int=profile.skills.find(op.avatar_ability)
	return Res.get_local("original_pc/hero_skill_titles/%d.png"%int(profile.spell_ids[n])) as Texture2D if n>=0 else null

func _card(op:Dictionary,pickable:bool)->Card:
	var tile:=Card.new();tile.configure(int(op.avatar_id),String(op.id));tile.name="Form_%d"%int(op.avatar_id)
	_cards.add_child(tile);tile.disabled=not pickable
	if pickable:tile.pressed.connect(_select.bind(op))
	return tile

func _command(op:Dictionary)->TextureButton:
	var b:=TextureButton.new();b.name="Option"+str(_commands.get_child_count())
	b.ignore_texture_size=true;b.stretch_mode=TextureButton.STRETCH_SCALE;b.texture_normal=_tex("game_spellbtn_bg1")
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND;b.set_meta("option_id",op.id)
	b.accessibility_name=_caption(op);b.pressed.connect(_select.bind(op));_commands.add_child(b)
	var pic:=_spell_texture(op)
	if pic!=null:
		var lt:=TextureRect.new();_picture(lt,pic,true);b.add_child(lt)
		lt.anchor_left=0.12;lt.anchor_right=0.88;lt.anchor_top=0.17;lt.anchor_bottom=0.81
	else:
		var l:=Label.new();_ink(l,Color("#f4ca73"));l.text=_caption(op);b.add_child(l)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.add_theme_font_size_override("font_size",clampi(roundi(minf(size.y/750,size.x/1100)*21),12,26))
	return b

func _arrange()->void:
	if _request<0 or size.x<40 or size.y<60:return
	var w:=size.x;var h:=size.y;var u:=minf(h/750.0,w/1080.0)
	var top:=h*0.17;var bottom:=h*0.84
	_place(_band,0,top,w,bottom-top)
	_place(_title,w*0.5-65*u,top+2*u,130*u,54*u)
	_place(_instructions,w*0.07,top+58*u,w*0.86,39*u)
	if _search.visible:
		var sx:=w-344*u;var sy:=top+11*u
		_place(_search_box,sx,sy,235*u,45*u);_place(_search,sx+12*u,sy+2*u,210*u,40*u)
		_place(_search_icon,sx+238*u,sy,62*u,45*u)
	_search.add_theme_font_size_override("font_size",maxi(14,roundi(21*u)))
	for l:Label in [_instructions,_index,_summary,_empty]:
		l.add_theme_font_size_override("font_size",maxi(14,roundi((25 if l==_instructions else 20)*u)))
	_place(_cards,0,top+104*u,w,bottom-top-234*u)
	_place(_commands,0,_cards.position.y,w,_cards.size.y)
	_place(_empty,w*0.14,_cards.position.y,w*0.72,_cards.size.y)
	_place(_summary,w*0.13,bottom-109*u,w*0.74,35*u)
	var split:=not _pass.is_empty()
	_place(_confirm,w*0.5-(161 if split else 81)*u,bottom-67*u,162*u,62*u)
	_place(_cancel,w*0.5+24*u,bottom-59*u,126*u,48*u)
	_cancel.visible=split
	_place(_index,w*0.06,bottom-62*u,w*0.24,48*u)
	var arrow:=46*u
	for b:TextureButton in [_previous,_next]:
		_place(b,29*u if b==_previous else w-75*u,_cards.position.y+0.50*_cards.size.y-arrow*0.5,arrow,arrow)
		b.pivot_offset=b.size*0.5;b.rotation=-PI*0.5 if b==_next else PI*0.5
	_columns=clampi(floori((w-178*u)/(160*u)),2,8)
	_page=clampi(_page,0,maxi(0,ceili(float(_matches.size())/_columns)-1))
	_render_choices()

func _render_choices()->void:
	_clear(_cards);_clear(_commands)
	if _request<0 or _cards.size.y<2:return
	var u:=minf(size.y/750.0,size.x/1080.0);var row_h:=_cards.size.y;var w:=size.x
	var displayed:=_matches.slice(_page*_columns,(_page+1)*_columns)
	var cw:=minf(181*u,minf((w-150*u)/_columns,row_h*175/250));var ch:=cw*233/175
	var center:=row_h*0.5+6*u
	for i:int in displayed.size():
		var tile:=_card(displayed[i],true)
		_place(tile,w*0.5+(i-displayed.size()*0.5)*cw,center-ch*0.5,cw,ch)
	if _stage=="skill" and not _verbs.is_empty():
		var tile:=_card(_verbs[0],false);tile.select_face(true,false)
		_place(tile,w*0.39-cw,center-ch*0.5,cw,ch)
	var nw:=_verbs.size();var skill:=_stage=="skill"
	var left:=w*0.43 if skill else w*0.12;var right:=w*0.845 if skill else w*0.88
	if nw>0:
		var cols:=mini(nw,3);var rows:=ceili(float(nw)/cols);var bw:=minf(211*u,(right-left)/cols)
		var bh:=minf(82*u,row_h/rows)
		for i:int in nw:
			var b:=_command(_verbs[i]);var row:=floori(float(i)/cols);var n:=mini(cols,nw-row*cols)
			_place(b,(left+right)*0.5+(i%cols-n*0.5)*bw,center+(row-rows*0.5)*bh,bw,bh)
	_previous.visible=_matches.size()>_columns;_next.visible=_previous.visible
	_previous.disabled=_page<=0;_next.disabled=(_page+1)*_columns>=_matches.size()
	for b:TextureButton in [_previous,_next]:b.modulate=Color(0.4,0.38,0.35) if b.disabled else Color.WHITE
	_empty.visible=_matches.is_empty() and _verbs.is_empty() and _commit.is_empty()
	_index.text="%d 位武将　%d / %d"%[_matches.size(),_page+1,maxi(1,ceili(float(_matches.size())/_columns))] if not _forms.is_empty() else ""
	_mark()

func _select(op:Dictionary)->void:
	if _swiped:return
	_selected=op;_mark()

func _mark()->void:
	var id:=String(_selected.get("id",""))
	for tile:Card in _cards.get_children():
		if not tile.disabled:tile.select_face(tile.option_id==id)
	for b:TextureButton in _commands.get_children():
		b.texture_normal=_tex("game_spellbtn_bg2" if b.get_meta("option_id")==id else "game_spellbtn_bg1")
	_confirm.disabled=id.is_empty() and _commit.is_empty()
	_confirm.modulate=Color(0.48,0.46,0.42) if _confirm.disabled else Color.WHITE
	if not id.is_empty():
		if _selected.has("avatar_name") and _stage!="skill":_summary.text="%s　·　#%d"%[_selected.avatar_name,int(_selected.avatar_id)]
		else:_summary.text=_caption(_selected)
	elif not _commit.is_empty():_summary.text="已选旧化身：可以确认换牌，或再选一张"
	elif _stage=="replacement":_summary.text="选择旧牌后按确定；亮出的化身不可弃置"
	elif _stage=="skill":_summary.text="选择技能后按确定"
	else:_summary.text=""

func _submit_selected()->void:
	if not _selected.is_empty():_send(_selected)
	elif not _commit.is_empty():_send(_commit)

func _send(op:Dictionary)->void:
	if visible and not op.is_empty():submitted.emit(String(op.id),_request,_revision)

func _input(e:InputEvent)->void:
	if not is_visible_in_tree() or _matches.size()<=_columns:return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
		_turn(-1 if e.keycode==KEY_PAGEUP else 1);get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if _cards.get_global_rect().has_point(e.position):
			_turn(-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1);get_viewport().set_input_as_handled()
	elif e is InputEventScreenTouch:
		if e.pressed:
			_swiped=false;_press_x=e.position.x if _cards.get_global_rect().has_point(e.position) else -1.0
		elif _swiped:
			_press_x=-1;get_viewport().set_input_as_handled()
		else:_press_x=-1
	elif e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		_swiped=false
	elif e is InputEventScreenDrag and _press_x>=0 and absf(e.position.x-_press_x)>size.x*0.08:
		_turn(1 if e.position.x<_press_x else -1);_press_x=-1.0;_swiped=true;get_viewport().set_input_as_handled()
