extends RefCounted
## Mobile-PC Yongjian card contract. The lab recipe is deliberately not a retail room deck.
## Rules: pinned PC 4.6.1.0 card modules / SpellId; mobile rules notice 882 for server-side effects.

const RULESET := "identity-yongjian-lab-0.1"
const GIFT := "yongjian_gift"
const CARDS := {
	"du": {"name": "毒", "kind": "basic", "desc": "正面失去手牌中的此牌时失去1点体力。分到或摸到时，可展示并交给其他角色，不因此失去体力。"},
	"kaihua": {"name": "树上开花", "kind": "trick", "desc": "对自己使用。弃一至两张牌并摸等量牌；弃过装备牌则额外摸一张。"},
	"guaguliaodu": {"name": "刮骨疗毒", "kind": "trick", "desc": "对一名受伤角色使用。其回复1点体力，然后可无伤弃置一张手牌中的毒。"},
	"tuixinzhifu": {"name": "推心置腹", "kind": "trick", "desc": "对距离1内的其他角色使用。获得其区域内至多两张牌，再交给其等量手牌。"},
	"chenghuodajie": {"name": "趁火打劫", "kind": "trick", "desc": "展示另一名角色的一张手牌，其选择交出该牌或受你造成的1点伤害。"},
	"zheji": {"name": "折戟", "kind": "weapon", "desc": "攻击范围0，无附加技能。"},
	"qixingbaodao": {"name": "七星宝刀", "kind": "weapon", "desc": "攻击范围2。进入装备区后，弃掉此角色判定区和装备区的所有其他牌。"},
	"yitianjian": {"name": "倚天剑", "kind": "weapon", "desc": "攻击范围2。杀造成伤害后，可弃一张手牌并回复1点体力。"},
	"yinfengyi": {"name": "引蜂衣", "kind": "armor", "desc": "受到锦囊造成的伤害和因毒失去的体力各增加1。"},
	"nvzhuang": {"name": "女装", "kind": "armor", "desc": "男性装备者成为杀的目标后判定；若为黑色，此杀对其伤害+1。"},
	"numa": {"name": "驽马", "kind": "offensive_mount", "desc": "通常的减一坐骑。其他角色计算与你的距离时始终为1。"},
	"zhanxiang": {"name": "战象", "kind": "defensive_mount", "desc": "通常的加一坐骑。其他角色对你的赠予失败，赠出的牌置入弃牌堆。"},
}
const RETAIL_ART := {"du": 11223, "kaihua": 11224, "guaguliaodu": 11225, "tuixinzhifu": 11226,
	"chenghuodajie": 11227, "zheji": 11228, "qixingbaodao": 11229, "yitianjian": 11230,
	"yinfengyi": 11231, "nvzhuang": 11232, "numa": 11233, "zhanxiang": 11234}
const WEAPON_RANGES := {"zheji": 0, "qixingbaodao": 2, "yitianjian": 2}
# Explicit local practice additions (skin-independent): standard military deck is not changed.
# The optional fifth field is the physical card's gift mark, not a name-wide capability.
const PRACTICE_ADDITIONS := [
	["spade", 6, "sha", "stab"], ["spade", 7, "sha", "stab"], ["spade", 8, "sha", "stab"],
	["club", 2, "sha", "stab"], ["club", 6, "sha", "stab"], ["club", 7, "sha", "stab"],
	["club", 8, "sha", "stab"], ["club", 9, "sha", "stab"], ["club", 10, "sha", "stab"], ["diamond", 13, "sha", "stab"],
	["spade", 4, "du", "", true], ["spade", 5, "du", "", true], ["spade", 9, "du", "", true],
	["spade", 10, "du", "", true], ["club", 4, "du"],
	["diamond", 3, "kaihua", "", true], ["diamond", 4, "kaihua", "", true],
	["spade", 1, "guaguliaodu"], ["heart", 1, "guaguliaodu"],
	["diamond", 9, "tuixinzhifu"], ["diamond", 10, "tuixinzhifu"],
	["spade", 12, "chenghuodajie"], ["spade", 13, "chenghuodajie"], ["heart", 6, "chenghuodajie"],
	["club", 1, "zheji", "", true], ["spade", 2, "qixingbaodao", "", true], ["club", 5, "yitianjian"],
	["club", 3, "yinfengyi", "", true], ["heart", 9, "nvzhuang", "", true],
	["club", 13, "numa", "", true], ["heart", 13, "zhanxiang", "", true],
]
