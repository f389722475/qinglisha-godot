extends RefCounted
## PC 4.6.1.0 standard country, Model 47 / Section 11. General pool
## 32015–32029, with three already in the baseline in pc_country_practice.gd.

const HEROES := {
	"gz_32015": {"name": "刘备", "camp": "shu", "half_fish": 4, "female": false, "avatar": 299, "skills": ["rende"]},
	"gz_32016": {"name": "关羽", "camp": "shu", "half_fish": 5, "female": false, "avatar": 2, "skills": ["wusheng"]},
	"gz_32018": {"name": "诸葛亮", "camp": "shu", "half_fish": 3, "female": false, "avatar": 32018, "skills": ["guanxing", "kongcheng"]},
	"gz_32019": {"name": "赵云", "camp": "shu", "half_fish": 4, "female": false, "avatar": 302, "skills": ["longdan"]},
	"gz_32020": {"name": "马超", "camp": "shu", "half_fish": 4, "female": false, "avatar": 303, "skills": ["tieqi", "mashu"]},
	"gz_32022": {"name": "黄忠", "camp": "shu", "half_fish": 4, "female": false, "avatar": 26, "skills": ["liegong"]},
	"gz_32024": {"name": "庞统", "camp": "shu", "half_fish": 3, "female": false, "avatar": 36, "skills": ["lianhuan", "niepan"]},
	"gz_32025": {"name": "卧龙诸葛", "camp": "shu", "half_fish": 3, "female": false, "avatar": 32025, "skills": ["bazhen", "huoji", "kanpo"]},
	"gz_32026": {"name": "刘禅", "camp": "shu", "half_fish": 3, "female": false, "avatar": 53, "skills": ["xiangle", "fangquan"]},
	"gz_32027": {"name": "孟获", "camp": "shu", "half_fish": 4, "female": false, "avatar": 47, "skills": ["huoshou", "zaiqi"]},
	"gz_32028": {"name": "祝融", "camp": "shu", "half_fish": 4, "female": true, "avatar": 46, "skills": ["juxiang", "lieren"]},
	"gz_32029": {"name": "甘夫人", "camp": "shu", "half_fish": 3, "female": true, "avatar": 32029, "skills": ["shushen", "shenzhi"]},
}
const SPELLS := {
	"rende": {"id": 699, "name": "仁德", "desc": "出牌阶段，你可以将任意张手牌交给一名本阶段未获得过“仁德”牌的其他角色。当你于本阶段给出第二张“仁德”牌时，你可以视为使用一张基本牌。"},
	"wusheng": {"id": 685, "name": "武圣", "desc": "你可以将一张红色牌当普通【杀】使用或打出。你使用方块【杀】无距离限制。"},
	"guanxing": {"id": 35, "name": "观星", "desc": "准备阶段，你可以观看牌堆顶的X张牌（X为全场角色数且最多为5），然后将其中任意数量的牌置于牌堆顶，将其余的牌置于牌堆底。"},
	"kongcheng": {"id": 2116, "name": "空城", "desc": "锁定技，若你没有手牌：1.当你成为【杀】或【决斗】的目标时，取消之；2.你的回合外，其他角色交给你的牌置于你的武将牌上。摸牌阶段开始时，你获得因“空城”置于武将牌上的牌。"},
	"longdan": {"id": 12004, "name": "龙胆", "desc": "你可以将【杀】当【闪】、【闪】当普通【杀】使用或打出。你发动“龙胆”时：若你的【杀】被【闪】抵消，则你可以对另一名角色造成1点伤害；若你的【闪】抵消了【杀】，则你可以令一名其他角色回复1点体力（不能是【杀】的使用者）。"},
	"tieqi": {"id": 12005, "name": "铁骑", "desc": "当你使用【杀】指定一个目标后，你可以进行判定，然后令其本回合一张明置的武将牌的非锁定技失效，除非该角色弃置与结果花色相同的一张牌，否则不能使用【闪】。"},
	"mashu": {"id": 70, "name": "马术", "desc": "锁定技，你计算与其他角色的距离-1。"},
	"liegong": {"id": 2143, "name": "烈弓", "desc": "当你于出牌阶段内使用【杀】指定目标后，若该角色的手牌数：大于等于你的体力值，或小于等于你的攻击范围，你可以令其不能响应此【杀】。乘势：若你发动此技能，此【杀】对其造成的伤害+1。"},
	"lianhuan": {"id": 94, "name": "连环", "desc": "你可以将一张梅花手牌当【铁索连环】使用或重铸。"},
	"niepan": {"id": 95, "name": "涅槃", "desc": "涅槃[niè pán]，限定技，当你处于濒死状态时，你可以弃置你的区域里的所有牌，然后复原你的武将牌，摸三张牌，将体力回复至3点。"},
	"bazhen": {"id": 96, "name": "八阵", "desc": "锁定技，当你装备区没有防具牌时，你视为装备着【八卦阵】。"},
	"huoji": {"id": 97, "name": "火计", "desc": "你可以将一张红色手牌当【火攻】使用。"},
	"kanpo": {"id": 98, "name": "看破", "desc": "你可以将一张黑色手牌当【无懈可击】使用。"},
	"xiangle": {"id": 127, "name": "享乐", "desc": "锁定技，当你成为一名角色使用【杀】的目标后，除非该角色弃置一张基本牌，否则此【杀】对你无效。"},
	"fangquan": {"id": 128, "name": "放权", "desc": "你可以跳过出牌阶段，然后此回合结束后，你可以弃置一张手牌并令一名其他获得一个额外的回合。"},
	"huoshou": {"id": 115, "name": "祸首", "desc": "锁定技，【南蛮入侵】对你无效；当其他角色使用【南蛮入侵】指定目标后，你代替其成为此牌造成的伤害的来源。"},
	"zaiqi": {"id": 116, "name": "再起", "desc": "摸牌阶段，若你已受伤，你可以改为亮出牌堆顶的X张牌（X为你已损失的体力值），然后回复等同于其中红桃牌数量的体力，并获得其余的牌。"},
	"juxiang": {"id": 113, "name": "巨象", "desc": "锁定技，【南蛮入侵】对你无效；当其他角色使用的【南蛮入侵】结算结束后，你获得之。"},
	"lieren": {"id": 114, "name": "烈刃", "desc": "当你使用【杀】对目标角色造成伤害后，你可以与其拼点，若你赢，你获得其一张牌。"},
	"shushen": {"id": 2144, "name": "淑慎", "desc": "当你回复1点体力或单次失去大于X张牌时（X为你的当前体力值），你可以令一名与你势力相同的其他角色摸一张牌。"},
	"shenzhi": {"id": 2102, "name": "神智", "desc": "准备阶段，你可以弃置所有手牌，若你以此法弃置的手牌数大于等于你的体力值，你回复1点体力。"},
}
# SoundCfg.lua base skin aliases keyed by the actual national spell ID.
const VOICES := {699: "699_299", 685: "33_32016", 35: "35_4", 2116: "36_4", 12004: "37_302",
	12005: "704_303", 2143: "71_26", 94: "94_36", 95: "95_36", 96: "96_37", 97: "97_37", 98: "98_37",
	127: "127_53", 128: "128_53", 115: "115_47", 116: "116_47", 113: "113_46", 114: "114_46",
	2144: "2101_2029", 2102: "2102_2029"}
const LOCKED := ["paoxiao", "qicai", "fenwei", "wushuang", "mashu", "bazhen", "kongcheng", "xiangle", "huoshou", "juxiang", "keji", "yingzi", "qianxun", "hongyan", "buqu"]
const BONDS := [
	["gz_32015", "gz_32016"], ["gz_32015", "gz_32017"], ["gz_32015", "gz_32029"],
	["gz_32018", "gz_32021"], ["gz_32019", "gz_32026"], ["gz_32022", "gz_32023"],
	["gz_32025", "gz_32021"], ["gz_32025", "gz_32024"], ["gz_32027", "gz_32028"],
]


static func blocked(player: Dictionary, bit: int, skill: String) -> bool:
	return (int(player.get("shu_sealed", 0)) & bit) != 0 and skill not in LOCKED
