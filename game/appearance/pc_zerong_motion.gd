extends "res://appearance/pc_skill_spine_portrait.gd"
## 85102 spineMode=1. Four named skins on one XingXiang rig, not four atlas sets.
const SKIN := "85102"
const ROOT := Rig.ZERONG_ROOT + "85102_2/"
const FIGURE := ROOT + "XingXiang"
const BACKGROUND := ROOT + "BeiJing"
const PROFILE := {
	"entry": "ChuChang", "attack": "GongJi", "special": "TeShu",
	"min_show_range": Vector4(450, 350, 750, 800),
}


static func presentable() -> bool:
	return available(FIGURE, "5")


static func parts(_at: int) -> PackedStringArray:
	return Rig.effect_paths(BACKGROUND) + Rig.effect_paths(FIGURE)


func build(at: int) -> bool:
	if at < 0 or at > 3: return false
	name = "SourceZeRongDynamic"
	return build_layers(at, BACKGROUND, FIGURE, "5", Vector2(-58.623, 198.981), 0.66, 0.0, _skin_name(at), PROFILE)


func switch_form(at: int) -> bool:
	if at < 0 or at > 3 or not switch_named_skin(_skin_name(at)):
		return false
	form = at
	return true


static func _skin_name(at: int) -> String:
	return "skin_%d" % at
