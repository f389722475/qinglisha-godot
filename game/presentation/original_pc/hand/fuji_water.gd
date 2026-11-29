extends "res://appearance/pc_spine36.gd"
## Single private physical card, not the PlayerView skyline or whole hand rail.
var _animate := false


func _ready() -> void:
	# A script with _process is automatically enabled on its first entry.
	# Honor the requested reduced-motion state before the first frame.
	set_process(_animate)


func begin(face: Vector2, unit: float, animate: bool) -> bool:
	name = "NativeFuJiWater"
	set_process(false)
	place(face, unit)
	if not open_effect(FUJI_WATER, "play", true):
		return false
	# Reduced-motion display samples an authored visible pose once.
	if not animate:
		advance(duration * 0.32)
	set_motion(animate)
	return true


func place(face: Vector2, unit: float) -> void:
	# PlayCardUI:156,2362–2364. Card's entire 136x182 canvas (not hit bounds);
	# author gave zero center offset and the parent supplies its uniform scale.
	position = face * (unit * 0.5)
	scale = Vector2.ONE * unit


func set_motion(animate: bool) -> void:
	_animate = animate
	set_process(animate)


func _process(dt: float) -> void:
	if is_visible_in_tree():
		advance(dt)
