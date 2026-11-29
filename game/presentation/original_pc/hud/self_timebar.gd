extends Control
## SelfPlayView 416–440 / UITimeBar 24–39,122–155. An input clock, not a tween started by a widget.
const BG := preload("res://assets/local/original_pc/board_controls/game_timebar_me_bg.png")
const FILL := preload("res://assets/local/original_pc/board_controls/game_timebar_me.png")
const DESIGN := Vector2(785,27)
var backdrop := NinePatchRect.new()
var clipping := Control.new()
var fill := NinePatchRect.new()
var deadline_ms := -1
var duration_ms := 0
var fraction := 0.0

func _init()->void:
	name="NativeSelfTimeBar"
	mouse_filter=MOUSE_FILTER_IGNORE
	for n in [backdrop,clipping,fill]: n.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(backdrop)
	add_child(clipping)
	clipping.add_child(fill)
	clipping.clip_contents=true
	_patch(backdrop,BG);_patch(fill,FILL)
	size=DESIGN
	backdrop.size=DESIGN
	clipping.position=Vector2(6,6)
	fill.size=DESIGN-Vector2(12,12)
	hide()
	set_process(false)

func _patch(n:NinePatchRect,tex:Texture2D)->void:
	n.texture=tex
	for side in [SIDE_LEFT,SIDE_RIGHT]: n.set_patch_margin(side,roundi(tex.get_width()/3.0))
	for side in [SIDE_TOP,SIDE_BOTTOM]: n.set_patch_margin(side,roundi(tex.get_height()/3.0))

func bind_window(window:Dictionary)->void:
	deadline_ms=int(window.get("deadline_ms",-1))
	duration_ms=int(window.get("duration_ms",0))
	if deadline_ms<0 or duration_ms<=0:
		hide(); set_process(false)
		return
	_tick()
	set_process(visible)

func _process(_dt:float)->void: _tick()

func _tick()->void:
	fraction=clampf(float(deadline_ms-Time.get_ticks_msec())/maxi(1,duration_ms),0,1)
	if fraction<=0:
		hide();set_process(false)
		return
	clipping.size=Vector2(fill.size.x*fraction,fill.size.y)
	show()
