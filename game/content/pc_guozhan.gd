extends RefCounted
## Classic 108-card reference. The deck is not a dump of the current server's matchmaking table.
## Keep this name/type table separate from identity card lots.

const ID := "guozhan"
const RULESET := "guozhan-classic-native-0.1"
const DECK_SHA := "e0881356311aa1112785e9a868c7d89b7cb2e574ebb891ea43ecd9189c2651ba"
const CAMP_LABELS := {"wei": "魏", "shu": "蜀", "wu": "吴", "qun": "群"}
const PAIRS := [["caocao", "simayi"], ["guanyu", "zhangfei"], ["zhaoyun", "huangyueying"], ["ganning", "daqiao"]]
const ORIGINS := ["wei", "shu", "shu", "wu"]
# Pairs use floor(sum of the two cards' printed yin-yang fish). Characters'
# own skills and partner/half-fish awards are intentionally not imported here.
const MAX_HP := [3, 4, 3, 3]
const HALF_FISH := [true, false, true, true]
const CARDS := {
	"gz_yiyi": {"name": "以逸待劳", "kind": "trick", "desc": "对你及与已确定的你同势力的其他角色使用。每名目标各摸两张，然后弃置两张手牌或装备。"},
	"gz_yuanjiao": {"name": "远交近攻", "kind": "trick", "desc": "你和目标均须确定势力且不同势力。该目标摸一张，你摸三张；被抵消则两方都不摸。"},
	"gz_zhibi": {"name": "知己知彼", "kind": "trick", "desc": "私下观看另一名角色的手牌或一张暗置武将牌，也可重铸。"},
	"gz_wuxie": {"name": "无懈可击·国", "kind": "trick", "desc": "抵消一个目标的锦囊效果，或在适用时抵消其与同势力尚未结算的目标。也可抵消另一张无懈。"},
	"gz_sanjian": {"name": "三尖两刃刀", "kind": "weapon", "desc": "范围3。用杀对存活的目标造成伤害后，可弃一张手牌，对距离该目标1的另一名角色造成1点伤害。"},
	"gz_wuliu": {"name": "吴六剑", "kind": "weapon", "desc": "范围2。与你同势力的其他角色攻击范围加1。"},
}
# Original PC SpellId 2020–2022 and 2050–2051. 国无懈 shares 13 with a distinct subtype.
const ART := {"gz_yiyi": 2020, "gz_yuanjiao": 2021, "gz_zhibi": 2022, "gz_wuxie": 13,
	"gz_sanjian": 2050, "gz_wuliu": 2051}
const RANGE := {"gz_sanjian": 3, "gz_wuliu": 2}
const DECK := [
	["spade", 1, "juedou"],
	["spade", 1, "shandian"],
	["spade", 2, "cixiong"],
	["spade", 2, "bagua"],
	["spade", 2, "hanbing"],
	["spade", 3, "guohe"],
	["spade", 3, "shunshou"],
	["spade", 4, "guohe"],
	["spade", 4, "shunshou"],
	["spade", 5, "sha"],
	["spade", 5, "jueying"],
	["spade", 6, "qinggang"],
	["spade", 6, "sha", "thunder"],
	["spade", 7, "sha"],
	["spade", 7, "sha", "thunder"],
	["spade", 8, "sha"],
	["spade", 8, "sha"],
	["spade", 9, "sha"],
	["spade", 9, "jiu"],
	["spade", 10, "sha"],
	["spade", 10, "bingliang"],
	["spade", 11, "sha"],
	["spade", 11, "wuxie"],
	["spade", 12, "zhangba"],
	["spade", 12, "tiesuo"],
	["spade", 13, "nanman"],
	["spade", 13, "dawan"],

	["club", 1, "juedou"],
	["club", 1, "baiyin"],
	["club", 2, "sha"],
	["club", 2, "tengjia"],
	["club", 2, "renwang"],
	["club", 3, "sha"],
	["club", 3, "gz_zhibi"],
	["club", 4, "sha"],
	["club", 4, "gz_zhibi"],
	["club", 5, "sha"],
	["club", 5, "dilu"],
	["club", 6, "lebu"],
	["club", 6, "sha", "thunder"],
	["club", 7, "nanman"],
	["club", 7, "sha", "thunder"],
	["club", 8, "sha"],
	["club", 8, "sha", "thunder"],
	["club", 9, "sha"],
	["club", 9, "jiu"],
	["club", 10, "sha"],
	["club", 10, "bingliang"],
	["club", 11, "sha"],
	["club", 11, "sha"],
	["club", 12, "jiedao"],
	["club", 12, "tiesuo"],
	["club", 13, "gz_wuxie"],
	["club", 13, "tiesuo"],

	["diamond", 1, "zhuge"],
	["diamond", 1, "zhuque"],
	["diamond", 2, "shan"],
	["diamond", 2, "tao"],
	["diamond", 3, "shan"],
	["diamond", 3, "shunshou"],
	["diamond", 4, "gz_yiyi"],
	["diamond", 4, "sha", "fire"],
	["diamond", 5, "guanshi"],
	["diamond", 5, "sha", "fire"],
	["diamond", 6, "shan"],
	["diamond", 6, "gz_wuliu"],
	["diamond", 7, "shan"],
	["diamond", 7, "shan"],
	["diamond", 8, "shan"],
	["diamond", 8, "shan"],
	["diamond", 9, "shan"],
	["diamond", 9, "jiu"],
	["diamond", 10, "shan"],
	["diamond", 10, "sha"],
	["diamond", 11, "shan"],
	["diamond", 11, "sha"],
	["diamond", 12, "sha"],
	["diamond", 12, "gz_sanjian"],
	["diamond", 12, "gz_wuxie"],
	["diamond", 13, "shan"],
	["diamond", 13, "zixin"],

	["heart", 1, "taoyuan"],
	["heart", 1, "wanjian"],
	["heart", 2, "shan"],
	["heart", 2, "huogong"],
	["heart", 3, "wugu"],
	["heart", 3, "huogong"],
	["heart", 4, "tao"],
	["heart", 4, "sha", "fire"],
	["heart", 5, "qilin"],
	["heart", 5, "chitu"],
	["heart", 6, "tao"],
	["heart", 6, "lebu"],
	["heart", 7, "tao"],
	["heart", 7, "wuzhong"],
	["heart", 8, "tao"],
	["heart", 8, "wuzhong"],
	["heart", 9, "tao"],
	["heart", 9, "gz_yuanjiao"],
	["heart", 10, "tao"],
	["heart", 10, "sha"],
	["heart", 11, "shan"],
	["heart", 11, "gz_yiyi"],
	["heart", 12, "tao"],
	["heart", 12, "sha"],
	["heart", 12, "guohe"],
	["heart", 13, "shan"],
	["heart", 13, "zhuahuang"],
]


static func has_face(type: String, nature: String) -> bool:
	for row: Array in DECK:
		if row[2] == type and (row[3] if row.size() == 4 else "") == nature:
			return true
	return false


static func pair_index(hero: String, pairs: Array = PAIRS) -> int:
	for i in pairs.size():
		if hero in pairs[i]:
			return i
	return -1


static func heroes_for(main: String, pairs: Array = PAIRS) -> Array:
	var pair := pair_index(main, pairs)
	if pair < 0:
		return []
	var row: Array = pairs[pair]
	return [main, row[1] if row[0] == main else row[0]]


static func label(camp: String) -> String:
	return "野心家" if camp.begins_with("wild_") else CAMP_LABELS.get(camp, "未亮将")
