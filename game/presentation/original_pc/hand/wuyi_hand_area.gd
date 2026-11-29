extends "res://appearance/pc_spine36.gd"
## 自己的手牌区演出，不是某张手牌的贴图或武将头像粒子。
const DESIGN := Vector2(1334, 750)
const STEM := WUYI_HAND_ROOT + "SS_szy_longlin"


func begin(canvas_size: Vector2) -> bool:
	name = "PCWuYiHandLonglin"
	set_process(false)
	place(canvas_size)
	return open_effect(STEM, "play", true)


func place(canvas_size: Vector2) -> void:
	# SelfPlayView.lua:3334–3339 only uses 270/2-20 for the anchor.
	# The drawn region is 1334 pixels wide, not stretched to 948.
	var unit := minf(canvas_size.x / DESIGN.x, canvas_size.y / DESIGN.y)
	position = Vector2(canvas_size.x * 0.5, canvas_size.y - 115.0 * unit)
	scale = Vector2.ONE * unit


func _process(delta: float) -> void:
	advance(delta)
