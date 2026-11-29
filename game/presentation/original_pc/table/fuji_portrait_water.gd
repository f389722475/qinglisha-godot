extends "res://appearance/pc_spine36.gd"
## PlayerView:updateWaterAnim, spell 1374: this is not the private hand-card rig.


func begin(center: Vector2, animate: bool) -> bool:
	name = "SourceFuJiPortraitWater"
	# Cocos faceNode, LAYER_ANIMATE+2, (offX, offY + 12).
	position = center - Vector2(0, 12)
	set_process(false)
	if not open_effect(FUJI_PORTRAIT_WATER, "play", true):
		return false
	if not animate:
		advance(duration * 0.32)
	return true


func present(show_fx: bool, animate: bool) -> void:
	visible = show_fx
	set_process(show_fx and animate)


func _process(dt: float) -> void:
	if is_visible_in_tree():
		advance(dt)
