extends RefCounted
## The three public Model 47 marks. Assets do not contain any seat data.

const Assets := preload("res://appearance/local_resources.gd")
const ROOT := "original_pc/country_marks/"
const INFO := {
	&"gz_vanguard": ["xianqu", "先驱", 4],
	&"gz_fish": ["yinyangyu", "阴阳鱼", 4],
	&"gz_bond": ["zhulianbihe", "珠联璧合", 5],
}
const TICKS := 81


static func clip_path(key: StringName) -> String:
	return Assets.path_for(ROOT + INFO[key][0] + ".tres")


static func small_path(key: StringName) -> String:
	return Assets.path_for(ROOT + "gz_ic_" + INFO[key][0] + "_s.png")


static func card(key: StringName) -> Texture2D:
	return Assets.get_local(ROOT + INFO[key][0] + "_card.png") as Texture2D


static func event_matches(event: Dictionary, seats: int, amount: int) -> bool:
	return (event.get("kind") == "gz_mark" and event.get("amount") == amount
		and INFO.has(StringName(event.get("mark", ""))) and int(event.get("actor", -1)) in range(seats))
