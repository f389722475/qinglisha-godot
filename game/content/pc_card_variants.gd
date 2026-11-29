extends RefCounted
## Printed rows from native PC 4.6.1.0 Cards.lua. The local piles use the
## known identity baseline; group eligibility is not a retail room recipe.

const TREASURES := "identity-native-treasures-lab-0.1"
const MIAOHUI := "identity-native-miaohui-lab-0.1"
const HULAO := "hulao-native-cards-lab-0.1"
const HULAO_MODE := "hulao_cards_lab"
const RULESETS := [TREASURES, MIAOHUI, HULAO]
const HULAO_ROLES := ["hulao_lead", "hulao_ally", "hulao_ally", "hulao_boss"]
const TRICKS := ["pc_jinshangtianhua", "pc_luojingxiashi", "pc_zhenqianjiaofeng"]
const CARDS := {
	"pc_chuanguoyuxi": {"name": "传国玉玺", "kind": "treasure", "desc": "弃牌阶段开始时摸一张，手牌上限永久加二；若不是主公，则失去一点体力。"},
	"pc_qingnangshu": {"name": "青囊书", "kind": "treasure", "desc": "准备阶段增加一点体力上限并回复一点体力。消耗一点耐久；耐久为零时销毁。"},
	"pc_jinshangtianhua": {"name": "锦上添花", "kind": "trick", "desc": "对一名角色使用。其下一次获得牌时，额外摸等量牌（每层至多五张）。"},
	"pc_luojingxiashi": {"name": "落井下石", "kind": "trick", "desc": "对一名角色使用。其下一次受到伤害后，失去等量体力。"},
	"pc_zhenqianjiaofeng": {"name": "阵前交锋", "kind": "trick", "desc": "指定一名敌方角色。两方轮流按在场阵营人数打出杀。首先不足的一方主应答者，受对方已应答的各角色分别造成一点伤害。"},
	"pc_shufazijinguan": {"name": "束发紫金冠", "kind": "treasure", "desc": "准备阶段，可对另一名在场角色造成一点伤害。"},
	"pc_wushuangfangtianji": {"name": "无双方天戟", "kind": "weapon", "desc": "攻击范围四。杀对目标造成伤害后，可摸一张或弃置其一张牌。"},
	"pc_linglongshimandai": {"name": "玲珑狮蛮带", "kind": "armor", "desc": "成为其他角色使用的基本牌或普通锦囊的唯一目标后，可判定；红桃则该牌对你无效。"},
	"pc_shenjuchitu": {"name": "神驹赤兔", "kind": "offensive_mount", "desc": "你计算与其他角色的距离减二。"},
}
const PRINTED := {
	TREASURES: [["spade", 13, "pc_chuanguoyuxi"], ["heart", 9, "pc_qingnangshu"]],
	MIAOHUI: [
		["heart", 1, "pc_jinshangtianhua"], ["diamond", 12, "pc_jinshangtianhua"], ["club", 13, "pc_jinshangtianhua"],
		["spade", 10, "pc_luojingxiashi"], ["spade", 2, "pc_luojingxiashi"], ["spade", 9, "pc_luojingxiashi"],
	],
	HULAO: [["heart", 9, "pc_qingnangshu"]],
}
# The kit starts in enemy equipment, outside the shuffled pile.
const HULAO_KIT := [
	["club", 1, "pc_shufazijinguan"], ["diamond", 12, "pc_wushuangfangtianji"],
	["spade", 2, "pc_linglongshimandai"], ["heart", 5, "pc_shenjuchitu"],
]
const HULAO_CLASH := [
	["diamond", 1, "pc_zhenqianjiaofeng"], ["spade", 1, "pc_zhenqianjiaofeng"],
	["club", 1, "pc_zhenqianjiaofeng"],
]


static func deck(base: Array, ruleset: String) -> Array:
	if ruleset != HULAO:
		return base + PRINTED[ruleset]
	# Isolate the under-test Duel substitutions before the first draw.
	return base.filter(func(row: Array) -> bool: return row[2] != "juedou") + HULAO_CLASH + PRINTED[HULAO]


static func allows_face(ruleset: String, type: String) -> bool:
	if ruleset not in RULESETS:
		return false
	var rows: Array = PRINTED[ruleset]
	if ruleset == HULAO:
		rows = rows + HULAO_KIT + HULAO_CLASH
	return rows.any(func(row: Array) -> bool: return row[2] == type)


static func same_camp(a: int, b: int) -> bool:
	return (a == 3) == (b == 3)
