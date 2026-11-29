extends "res://presentation/original_pc/corner_button.gd"
## Only the gold button is actionable, not the ornamental/overhanging plate.

const HIT := Rect2(34, 20, 71, 71)


func _has_point(point: Vector2) -> bool:
	return HIT.has_point(point)
