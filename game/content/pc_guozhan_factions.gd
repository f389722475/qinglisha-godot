extends RefCounted
## Independent three-faction card laboratory. No retail matchmaking recipe implied.

const Base := preload("res://content/pc_guozhan_relics.gd")
const Guozhan := preload("res://content/pc_guozhan.gd")
const RULESET := "guozhan-factions-native-0.1"
const DECK_SHA := "260c49e7cad49baf65d426e7126326eb85c62b20d5323579569ce2277d44575c"
const PHYSICAL := 167
const FACES := 66
const ADDITIONS := [
	["heart", 1, "gz_guguoanbang"], ["spade", 12, "gz_haolingtianxia"],
	["diamond", 1, "gz_kefuzhongyuan"],
]
const CARDS := {
	"gz_haolingtianxia": {"name": "号令天下", "kind": "trick", "desc": "选一名体力不为最少的其他角色。其余角色依次可弃一张牌视为对其用杀，或弃置其一张牌。魏角色用此杀无需弃牌，或改为获得其牌。"},
	"gz_kefuzhongyuan": {"name": "克复中原", "kind": "trick", "desc": "选任意不为空的角色集合。每名角色可视为使用一张杀，或摸一张；蜀角色的杀伤害基数+1，或改摸两张。"},
	"gz_guguoanbang": {"name": "固国安邦", "kind": "trick", "desc": "对自己使用。摸八张，弃至少六张手牌。吴角色可以把这些弃牌分给其他明置吴势力者，每人至多两张，合计至多六张。"},
}
# The duplicate Wu camp is intentional, not an unknown identity hack. Neither
# the other printed recipe nor identity-mode character selection uses this pair.
const PAIRS := Guozhan.PAIRS + [["sunquan", "zhouyu"]]
const ORIGINS := Guozhan.ORIGINS + ["wu"]
const MAX_HP := Guozhan.MAX_HP + [3]
const HALF_FISH := Guozhan.HALF_FISH + [true]
const HEROES := {
	"sunquan": {"name": "孙权", "faction": "wu", "hp": 4, "female": false,
		"skill": "", "skill_name": "", "desc": "国战卡牌测试武将，未启用武将技能。"},
	"zhouyu": {"name": "周瑜", "faction": "wu", "hp": 3, "female": false,
		"skill": "", "skill_name": "", "desc": "国战卡牌测试武将，未启用武将技能。"},
}


static func deck() -> Array:
	return Base.deck() + ADDITIONS


static func has_face(type: String, nature: String) -> bool:
	return (nature.is_empty() and CARDS.has(type)) or Base.has_face(type, nature)
