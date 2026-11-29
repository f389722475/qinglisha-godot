extends RefCounted
## Standard country (PC 4.6.1.0, Mode 47 / Section 11). Supplemental national IDs are not dealt by this rehearsal.

const RULESET := "guozhan-standard-practice-native-0.6"
const HEROES := {
	"gz_32032": {"name": "吕蒙", "camp": "wu", "half_fish": 4, "female": false, "avatar": 306, "skills": ["keji", "mouduan"]},
	"gz_32034": {"name": "周瑜", "camp": "wu", "half_fish": 3, "female": false, "avatar": 32034, "skills": ["yingzi", "fanjian"]},
	"gz_32036": {"name": "陆逊", "camp": "wu", "half_fish": 3, "female": false, "avatar": 32036, "skills": ["qianxun", "dushi"]},
	"gz_32037": {"name": "孙尚香", "camp": "wu", "half_fish": 3, "female": true, "avatar": 25, "skills": ["xiaoji", "jieyin"]},
	"gz_32038": {"name": "孙坚", "camp": "wu", "half_fish": 5, "female": false, "avatar": 44, "skills": ["yinghun"]},
	"gz_32039": {"name": "小乔", "camp": "wu", "half_fish": 3, "female": true, "avatar": 32039, "skills": ["tianxiang", "hongyan"]},
	"gz_32040": {"name": "太史慈", "camp": "wu", "half_fish": 4, "female": false, "avatar": 38, "skills": ["tianyi"]},
	"gz_32041": {"name": "周泰", "camp": "wu", "half_fish": 4, "female": false, "avatar": 210, "skills": ["buqu", "fenji"]},
	"gz_32042": {"name": "鲁肃", "camp": "wu", "half_fish": 3, "female": false, "avatar": 49, "skills": ["haoshi", "dimeng"]},
	"gz_32043": {"name": "张昭张纮", "camp": "wu", "half_fish": 3, "female": false, "avatar": 55, "skills": ["zhijian", "guzheng"]},
	"gz_32044": {"name": "丁奉", "camp": "wu", "half_fish": 4, "female": false, "avatar": 32044, "skills": ["duanbing", "fenxun"]},
}
const SPELLS := {
	"keji": {"id": 12007, "name": "克己", "desc": "锁定技，若你没有在出牌阶段内使用过颜色不同的牌，则本回合弃牌阶段你手牌上限+4。"},
	"mouduan": {"id": 12008, "name": "谋断", "desc": "结束阶段，若你于出牌阶段内使用过四种花色或三种类别的牌，则你可以移动场上的一张牌。"},
	"yingzi": {"id": 712, "name": "英姿", "desc": "锁定技，摸牌阶段，你多摸一张牌；你的手牌上限等于X（X为你的体力上限）。"},
	"fanjian": {"id": 713, "name": "反间", "desc": "出牌阶段限一次，你可以展示一张手牌并将之交给一名其他角色，该角色选择一项：1.展示所有手牌，然后弃置与此牌花色相同的所有牌；2.失去1点体力。"},
	"qianxun": {"id": 2145, "name": "谦逊", "desc": "锁定技，当你成为其他角色使用的锦囊牌的唯一目标时，若你武将牌上的“节”数小于3，你取消之并将此牌置于你的武将牌上，称为“节”。"},
	"dushi": {"id": 2146, "name": "度势", "desc": "出牌阶段限一次，你可以选择一项：1.将一张红色手牌当【以逸待劳】使用；2.将三张“节”置入弃牌堆，视为使用一张造成火焰伤害的牌。"},
	"xiaoji": {"id": 41, "name": "枭姬", "desc": "当你失去装备区里的牌后，你可以摸两张牌。"},
	"jieyin": {"id": 69, "name": "结姻", "desc": "出牌阶段限一次，你可以弃置两张手牌并选择一名已受伤的男性角色，然后你与其各回复1点体力。"},
	"yinghun": {"id": 108, "name": "英魂", "desc": "准备阶段，若你已受伤，你可以选择一名其他角色并选择一项：1.令其摸X张牌，然后弃置一张牌；2.令其摸一张牌，然后弃置X张牌。（X为你已损失的体力值）"},
	"tianxiang": {"id": 382, "name": "天香", "desc": "当你受到伤害时，你可以弃置一张红桃手牌,防止此次伤害并选择一名其他角色，你选择一项：令其受到1点伤害，然后摸X张牌（X为其已损失体力值且至多为5）；令其失去1点体力，然后其获得你弃置的牌。"},
	"hongyan": {"id": 76, "name": "红颜", "desc": "锁定技，你的黑桃牌只能当做红桃牌。"},
	"tianyi": {"id": 99, "name": "天义", "desc": "出牌阶段限一次，你可以与一名角色拼点。若你赢，直到此阶段结束，你可以多使用一张【杀】、使用【杀】无距离限制且可以多选择一个目标；若你没赢，此阶段你不能使用【杀】。"},
	"buqu": {"id": 466, "name": "不屈", "desc": "锁定技，当你处于濒死状态时，你将牌堆顶的一张牌置于你的武将牌上，称为\"创\"：若此牌点数与已有的\"创\"点数均不同，你将体力回复至1点；若点数相同，将此牌置入弃牌堆。"},
	"fenji": {"id": 467, "name": "奋激", "desc": "一名角色的回合结束后，若其没有手牌，你可以令其摸两张牌，然后你失去1点体力。"},
	"haoshi": {"id": 120, "name": "好施", "desc": "摸牌阶段，你可以多摸两张牌，然后若你的手牌数大于5，则你将一半的手牌（向下取整）交给手牌最少的一名其他角色。"},
	"dimeng": {"id": 121, "name": "缔盟", "desc": "出牌阶段限一次，你可以选择两名其他角色并弃置X张牌（X为这两名角色手牌数的差），然后令这两名角色交换手牌。"},
	"zhijian": {"id": 133, "name": "直谏", "desc": "出牌阶段，你可以将手牌中的一张装备牌置于一名其他角色的装备区里，然后摸一张牌。"},
	"guzheng": {"id": 134, "name": "固政", "desc": "其他角色的弃牌阶段结束时，你可以将该角色此阶段弃置的一张手牌交给该角色，然后你可以获得其余此阶段弃置的牌。"},
	"duanbing": {"id": 2103, "name": "短兵", "desc": "你使用【杀】可以多选择一名距离为1的角色为目标。"},
	"fenxun": {"id": 12139, "name": "奋迅", "desc": "出牌阶段开始时，你可选择一名其他角色，本回合你计算与其的距离视为1。"},
}
# Native SoundCfg also names Lu Xun's 2114_2036 / 2115_2036; this PC install has no corresponding MP3s.
const VOICES := {
	41: "41_25",
	69: "69_25",
	99: "99_38",
	108: "108_44",
	120: "120_49",
	121: "121_49",
	133: "133_55",
	134: "134_55",
	382: "382_30012",
	466: "466_210",
	467: "467_210",
	712: "712_308",
	713: "713_308",
	2103: "2103_126",
	12007: "63_306",
	12008: "12008_32032",
	12139: "2104_126",
}
const BONDS := [["gz_32030", "gz_32041"], ["gz_32034", "gz_32033"], ["gz_32034", "gz_32039"], ["gz_32035", "gz_32039"]]
