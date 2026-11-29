extends Control
## The six original SelfPlayView phase images. Only the durable public phase
## for the local turn is shown. It never starts a rule step or a timeout.

const Art := preload("res://presentation/original_pc/hud/hud_art.gd")
const C := preload("res://content/identity_catalog.gd")
const DESIGN := Vector2(106, 50)

var stage := ""
var _frame := &""
var _ghost := &""
var _motion: Tween
var _enter := 1.0
var _leave := 1.0
var _old_alpha := 1.0
var _old_offset := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()


func present(phase: String, animate: bool) -> void:
	if phase == stage:
		if not animate:reset_motion()
		return
	var old:=_frame
	var old_progress:=_enter
	reset_motion()
	stage = phase
	_frame = Art.phase_art(phase)
	accessibility_name = "%s阶段" % C.PHASE_LABEL.get(phase, "") if _frame!=&"" else ""
	if animate and is_inside_tree():
		_ghost=old
		_leave=0.0
		_old_alpha=old_progress
		_old_offset=-60.0*(1.0-old_progress)
		_enter=0.0 if _frame!=&"" else 1.0
		if _ghost!=&"" or _frame!=&"":
			_motion=create_tween().set_parallel(true)
			if _ghost!=&"":_motion.tween_method(_set_leave,0.0,1.0,1.0)
			if _frame!=&"":_motion.tween_method(_set_enter,0.0,1.0,0.3)
			_motion.finished.connect(_finish_motion)
	visible=_frame!=&"" or _ghost!=&""
	queue_redraw()

func _set_enter(p:float)->void:
	_enter=p
	queue_redraw()

func _set_leave(p:float)->void:
	_leave=p
	queue_redraw()

func _finish_motion()->void:
	_ghost=&""
	_enter=1.0
	_leave=1.0
	_motion=null
	visible=_frame!=&""
	queue_redraw()


func reset_motion() -> void:
	if _motion!=null:_motion.kill()
	_finish_motion()


func _draw() -> void:
	var scale_x:=size.x/DESIGN.x
	if _ghost!=&"":
		Art.paint(self,_ghost,Vector2((_old_offset+120.0*_leave)*scale_x,0),size,Color(1,1,1,_old_alpha*(1.0-_leave)))
	if _frame!=&"":
		Art.paint(self,_frame,Vector2(-60.0*(1.0-_enter)*scale_x,0),size,Color(1,1,1,_enter))
