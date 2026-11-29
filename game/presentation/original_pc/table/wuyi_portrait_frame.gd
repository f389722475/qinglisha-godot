extends "res://appearance/pc_spine36.gd"
## PlayerView.lua:14336–14356: frame and particles are separate from the portrait rig.
const FRAME := WUYI_PORTRAIT_ROOT + "chara_face_frame_925.png"
const PARTICLES := WUYI_PORTRAIT_ROOT + "SS_szy_kuanglizi"


static func frame_texture() -> Texture2D:
	return load(FRAME) as Texture2D if ResourceLoader.exists(FRAME, "Texture2D") else null


func begin(frame_rect: Rect2) -> bool:
	name = "PCWuYiFrameParticles"
	set_process(false)
	position = frame_rect.get_center()
	return open_effect(PARTICLES, "play", true)


func _process(delta: float) -> void:
	advance(delta)
