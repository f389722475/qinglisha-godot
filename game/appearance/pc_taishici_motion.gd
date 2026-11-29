extends "res://appearance/pc_skill_spine_portrait.gd"
## 81702 and #1–#4 have authored ratios/offsets/rotation in skin.lua.
const SKIN := "81702"
const ROOT := Rig.TAISHICI_ROOT + "81702_1/"
const OFFSET := [Vector2(-42.644,157.046), Vector2(-148.473,188.993), Vector2(-27.671,152.057),
		Vector2(-134.494,219.945), Vector2(-1.72,157.047)]
const ZOOM := [0.63, 0.63, 0.63, 0.69, 0.63]
const ANGLE := [13.0, 0.0, 30.0, -8.0, 15.0]
const DEFAULT_ATTACK_RANGE := Vector4(400, 350, 750, 800)
const THIRD_ATTACK_RANGE := Vector4(350, 420, 750, 800)


static func stem(at: int, part: String) -> String:
	return ROOT + part + ("#%d" % at if at > 0 else "")


static func presentable() -> bool:
	return available(stem(0, "XingXiang"), "3")


static func parts(at: int) -> PackedStringArray:
	return Rig.effect_paths(stem(at, "BeiJing")) + Rig.effect_paths(stem(at, "XingXiang"))


func build(at: int) -> bool:
	if at < 0 or at >= OFFSET.size(): return false
	name = "SourceTaiShiCiDynamic"
	return build_layers(at, stem(at, "BeiJing"), stem(at, "XingXiang"), "3", OFFSET[at], ZOOM[at], ANGLE[at], "", {
		"entry": "ChuChang", "attack": "GongJi", "special": "TeShu",
		"min_show_range": THIRD_ATTACK_RANGE if at == 3 else DEFAULT_ATTACK_RANGE,
	})
