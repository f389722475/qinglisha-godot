extends RefCounted
## Metrics and slices of the lossless locally derived PC HUD.

const Atlas := preload("res://assets/local/original_pc/hud/hud_atlas.gd")
const FONT := preload("res://assets/local/original_pc/player/wenq.ttf")


static func paint(on: CanvasItem, key: StringName, at: Vector2, size_hint := Vector2.ZERO,
		tint := Color.WHITE) -> void:
	var rect := Rect2(Atlas.REGIONS[key])
	on.draw_texture_rect_region(Atlas.TEXTURE, Rect2(at, rect.size if size_hint == Vector2.ZERO else size_hint),
		rect, tint, false, true)


static func phase_art(phase: String) -> StringName:
	match phase:
		"prepare": return &"phase_1"
		"judge": return &"phase_2"
		"draw": return &"phase_3"
		"play": return &"phase_4"
		"discard": return &"phase_5"
		"end": return &"phase_6"
	return &""
