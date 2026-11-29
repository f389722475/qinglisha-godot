extends Node2D
## UIDressingSelCard.isDynamicSkin is true; play the 0.7 s Spine (not the normal selection CSB).
## Vertices come from the shipped Spine 3.6.38 runtime; all 43 poses have one normal blend run.
const Shape:=preload("res://presentation/original_pc/tricks/group_trick_clip.gd")
const Assets:=preload("res://appearance/local_resources.gd")
var mesh:Shape
var tick:=0:
	set(v):
		tick=clampi(v,0,42);queue_redraw()
var _clock:=0.0
func _ready()->void:
	mesh=Assets.get_local("original_pc/cuifu_dialog/glow_mesh.tres") as Shape
	assert(mesh!=null and mesh.prepare(43,1,96,false),"Missing source Spine selection geometry")
	restart()
func restart()->void:
	_clock=0;tick=0
func _process(delta:float)->void:
	if is_visible_in_tree():
		_clock=fposmod(_clock+delta,0.7);tick=floori(_clock*60)
func _draw()->void:
	if mesh==null:return
	var rows:=mesh.frame(tick)
	if rows.is_empty():return
	var r:Dictionary=rows[0]
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),r.index,r.xy,r.ink,r.uv,PackedInt32Array(),PackedFloat32Array(),mesh.atlas.get_rid())
