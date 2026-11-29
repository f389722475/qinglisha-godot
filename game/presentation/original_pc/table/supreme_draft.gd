extends ColorRect
## One renderer for the public draft, private opening pick and replacements.
## Input is a single viewer's projection: the opponent's unrevealed reserve is never received.
signal choose(request_id:int,revision:int,option_id:String)
signal leave
signal replay_advance
signal replay_play
const Profiles := preload("res://content/pc_native_1v1_profiles.gd")
var _body:=VBoxContainer.new()
var _title:=Label.new()
var _pool:=Label.new()
var _choice:=HFlowContainer.new()
var _stamp:=""
var _tools:=HBoxContainer.new()

func _ready()->void:
	color=Color(0.09,0.06,0.04,0.92)
	mouse_filter=Control.MOUSE_FILTER_STOP
	var scroll:=ScrollContainer.new();add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.anchor_left=0.09;scroll.anchor_right=0.91;scroll.anchor_top=0.12;scroll.anchor_bottom=0.92
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(_body);_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation",14)
	for label:Label in [_title,_pool]:
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;_body.add_child(label)
	_title.add_theme_font_size_override("font_size",26)
	_body.add_child(_choice);_choice.add_theme_constant_override("h_separation",10)
	_body.add_child(_tools)

func _clear_group(group:Container)->void:
	for node:Node in group.get_children():group.remove_child(node);node.queue_free()

func _names(ids:Array)->String:
	var names:=PackedStringArray()
	for id:int in ids:names.append(str(Profiles.ROWS[id][0]))
	return "、".join(names) if not names.is_empty() else "—"

func _button(parent:Container,title:String,action:Callable,tag:String="")->void:
	var b:=Button.new();b.text=title;b.custom_minimum_size=Vector2(104,42)
	if not tag.is_empty():b.set_meta("native_option",tag)
	b.pressed.connect(action);parent.add_child(b)

func present(view:Dictionary)->void:
	var stamp:="%s/%s/%s/%s"%[view.seed,view.revision,view.get("replay",false),view.get("playing",false)]
	show()
	if stamp==_stamp:return
	_stamp=stamp
	var v:Dictionary=view.duel_lineup;var d:Dictionary=view.decision
	var own:Dictionary=v.seats[int(view.viewer)]
	var who:=int(view.get("waiting_for",-1));var playing:bool=who==int(view.viewer) and d.has("options") and not view.get("replay",false)
	var action:="选择公开武将" if v.phase=="draft" else "选择登场武将"
	_title.text="至尊 1V1 · "+(action if playing else ("录像" if view.get("replay",false) else "对手正在"+action))
	_pool.text="公共将池："+_names(v.public_offer)+"\n你的暗将："+_names(own.private_ids)+"\n你的明选："+_names(own.public_picks)+"    对手明选："+_names(v.seats[1-int(view.viewer)].public_picks)
	_clear_group(_choice);_clear_group(_tools)
	if playing:
		for op:Dictionary in d.options:
			_button(_choice,op.label,choose.emit.bind(int(d.request_id),int(d.revision),String(op.id)),op.id)
	_button(_tools,"返回",leave.emit)
	if view.get("replay",false):
		_button(_tools,"单步",replay_advance.emit);_button(_tools,"暂停" if view.get("playing",false) else "播放",replay_play.emit)
