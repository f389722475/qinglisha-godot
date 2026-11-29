extends "res://appearance/pc_skill_spine_portrait.gd"
## Three authored portrait rigs; mission and 魏延 skill cut-ins are separate.
const ROOT := Rig.WEIYAN_EFFECT_ROOT + "skill_forms/"
const SKIN := "83502"
const PROFILE := {
	"entry": "ChuChang", "attack": "GongJi", "special": "TeShu",
	"min_show_range": Vector4(300, 450, 750, 800),
}
# skin.lua offsets are Y-up. 83502#1 alone has 28° of rotation.
const OFFSET := [Vector2(-98.553, 195.985), Vector2(31.227, 243.908), Vector2(138.056, 214.952)]


static func stem(at: int, part: String) -> String:
	return ROOT + ("83502_2/" + part if at == 0 else "83502_1/%s#%d" % [part, at])


static func presentable() -> bool:
	return available(stem(0, "XingXiang"), "2")


static func parts(at: int) -> PackedStringArray:
	return Rig.effect_paths(stem(at, "BeiJing")) + Rig.effect_paths(stem(at, "XingXiang"))


func build(at: int) -> bool:
	if at < 0 or at > 2: return false
	name = "SourceWeiYanDynamic"
	return build_layers(at, stem(at, "BeiJing"), stem(at, "XingXiang"), "2", OFFSET[at], 0.66, 28.0 if at == 1 else 0.0, "", PROFILE)
