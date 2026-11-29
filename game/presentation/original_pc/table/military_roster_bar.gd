extends Control
## Free-choice tools for the *military* seats. The Huashen rules/private pool are never consulted.
signal page_changed
const R := preload("res://content/pc_hero_batch01.gd")
const C := preload("res://content/identity_catalog.gd")
const Art := preload("res://appearance/local_resources.gd")
const Hud := preload("res://presentation/original_pc/hud/hud_art.gd")
const KIT := "original_pc/avatar_cards/"
var _keys:Array[String]=[]
var _labels:Dictionary={}
var _found:Array[String]=[]
var _term:=""
var _page:=0
var _limit:=6
var _count:=Label.new()
var _box:=TextureRect.new()
var search:=LineEdit.new()
var _glass:=TextureButton.new()
var previous:=TextureButton.new()
var next:=TextureButton.new()

func _ready()->void:
	name="MilitaryRosterBar";mouse_filter=Control.MOUSE_FILTER_IGNORE
	_count.name="PageCount";_count.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;_count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_count.add_theme_font_override("font",Hud.FONT);_count.add_theme_color_override("font_color",Color("#f4deb0"))
	_count.add_theme_color_override("font_outline_color",Color("#271b11"));_count.add_theme_constant_override("outline_size",3);add_child(_count)
	_box.texture=_picture("pub_search_bg");_box.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;_box.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(_box)
	search.name="GeneralSearch";search.placeholder_text="武将名／#编号";search.clear_button_enabled=false;search.context_menu_enabled=false
	for key:String in ["normal","focus","read_only"]:search.add_theme_stylebox_override(key,StyleBoxEmpty.new())
	search.add_theme_font_override("font",Hud.FONT);search.add_theme_color_override("font_color",Color("#fff2cd"))
	search.add_theme_color_override("font_placeholder_color",Color("#d6c4a1"));search.add_theme_color_override("caret_color",Color("#f8cc78"))
	search.text_changed.connect(_search_for);add_child(search)
	_button(_glass,"SearchGeneral","public_search_btn","搜索武将",func()->void:search.grab_focus();search.select_all())
	_button(previous,"PreviousGenerals","publicui_arrow_1","上一页",turn.bind(-1))
	_button(next,"NextGenerals","publicui_arrow_1","下一页",turn.bind(1))
	resized.connect(_layout);visibility_changed.connect(func()->void:set_process(is_visible_in_tree()))
	set_process(is_visible_in_tree());_layout()

func _picture(key:String)->Texture2D:return Art.get_local(KIT+key+".png") as Texture2D

func _button(b:TextureButton,key:String,asset:String,title:String,fn:Callable)->void:
	b.name=key;b.texture_normal=_picture(asset);b.ignore_texture_size=true;b.stretch_mode=TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.accessibility_name=title;b.tooltip_text=title;b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.pressed.connect(fn);add_child(b)

func configure(compatibility:Array,profiles:Dictionary,excluded := "")->void:
	if not _keys.is_empty():return
	# Leave the previously offered two generals on the first page. ExType-23 duelists are not army seats.
	var keys:=R.roster(R.REVISION_B5_V1)
	keys.sort_custom(func(a:String,b:String)->bool:return int(a.trim_prefix("pc_hero_"))<int(b.trim_prefix("pc_hero_")))
	keys.push_front(R.key(480));keys.push_front(R.key(56));keys.append_array(compatibility)
	for k:String in keys:
		if k==excluded or _labels.has(k):continue
		var info:Dictionary=R.profile(k) if k.begins_with("pc_hero_") else profiles.get(k,C.HEROES.get(k,{}))
		if info.is_empty():continue
		_keys.append(k);_labels[k]=String(info.name)
	_find("")

func _process(_delta:float)->void:
	# Native IME commits need not send the keyboard signal on the same frame.
	if search.text!=_term:_search_for(search.text)

func _search_for(value:String)->void:
	if _term==value:return
	_find(value);page_changed.emit()

func _find(value:String)->void:
	_term=value;_page=0;_found.clear()
	var q:=value.strip_edges().to_lower();var digits:=q.trim_prefix("#")
	var numeric:=digits.is_valid_int();var similar:Array[String]=[]
	for k:String in _keys:
		var title:=String(_labels[k]).to_lower()
		if q.is_empty() or (numeric and k==R.key(int(digits))) or (not numeric and q==title):_found.append(k)
		elif not numeric and q in title:similar.append(k)
	_found.append_array(similar);_indicate()

func capacity(n:int)->bool:
	n=maxi(1,n)
	if n==_limit:return false
	var first:=_page*_limit;_limit=n;_page=mini(floori(float(first)/n),last_page());_indicate();return true

func last_page()->int:return maxi(0,ceili(float(_found.size())/_limit)-1)
func displayed()->Array[String]:return _found.slice(_page*_limit,(_page+1)*_limit)

func turn(step:int)->void:
	var dst:=clampi(_page+step,0,last_page())
	if dst!=_page:_page=dst;_indicate();page_changed.emit()

func _indicate()->void:
	_count.text="%d 位　%d / %d"%[_found.size(),_page+1,last_page()+1]
	previous.disabled=_page==0;next.disabled=_page==last_page()
	for b:TextureButton in [previous,next]:b.modulate=Color("#807766") if b.disabled else Color.WHITE

func _place(c:Control,x:float,y:float,w:float,h:float)->void:
	c.position=Vector2(x,y);c.size=Vector2(maxf(1,w),maxf(1,h))

func _layout()->void:
	if not is_inside_tree() or size.x<=2 or size.y<=2:return
	var w:=size.x;var h:=size.y;var field:=minf(w*0.42,h*7.2);var icon:=minf(h*1.43,w*0.1)
	_place(_box,0,0,field,h);_place(search,h*0.2,0,field-h*0.4,h);_place(_glass,field+2,0,icon,h)
	_place(_count,field+icon+5,0,w-field-icon-2*h-13,h)
	for b:TextureButton in [previous,next]:
		_place(b,w-(2.15 if b==previous else 1.0)*h,0,h,h)
		b.pivot_offset=b.size*0.5;b.rotation=PI*0.5 if b==previous else -PI*0.5
	for t:Control in [_count,search]:t.add_theme_font_size_override("font_size",clampi(roundi(h*0.59),13,27))
