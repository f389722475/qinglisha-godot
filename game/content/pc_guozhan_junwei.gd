extends RefCounted
## PC 4.6.1.0 GuozhanCfg (君威 12156), six-seat rehearsal, group 12.
## The shared lifecycle is separate from the original names' older printed cards.

const B := preload("res://content/pc_buchen.gd")
const A := preload("res://content/pc_advanced_equipment.gd")
const RULESET_V1 := "guozhan-buchen-junwei-native-0.1"
const RULESET := "guozhan-buchen-junwei-native-0.2"
const RULESETS := [RULESET_V1, RULESET]
const DECK_SHA := B.DECK_SHA
const SEATS := 6
const SIX := "gz_jun_liulong"
const DRAGON := "gz_jun_feilong"
const PEARL := "gz_jun_dinglan"
const PANLONG := "gz_jun_panlong"
const BANNER := A.BANNER
const TYRANT := A.TYRANT
const YAZI := "gz_jun_zhenchao"
const BOOK := "gz_jun_chushibiao"
const CALL := "gz_junwei"
# [native character, native item, print]. The last two are available
# only in the 0.2 rehearsal; 0.1 still uses the original eight pairs.
const SPECIALS := {
	"gz_jun_caocao": [32151, 1168, ["heart", 13, SIX]],
	"gz_jun_liubei": [32152, 1169, ["spade", 2, DRAGON]],
	"gz_jun_sunquan": [32153, 1170, ["diamond", 6, PEARL]],
	"gz_jun_yuanshao": [32154, 1171, ["heart", 1, BANNER]],
	"gz_jun_sunce": [32157, 1174, ["club", 6, PANLONG]],
	"gz_jun_dongzhuo": [32158, 1175, ["diamond", 1, TYRANT]],
	"gz_jun_caopi": [32155, 1172, ["diamond", 13, YAZI]],
	"gz_jun_liushan": [32156, 1173, ["heart", 2, BOOK]],
}
const WEAPON_RANGE := {DRAGON: 2, PANLONG: 2, TYRANT: 2}
const CARDS := {
	SIX: {"name": "六龙骖驾", "kind": "offensive_mount", "desc": "君威版：你计算与其他角色的距离时始终-3。"},
	DRAGON: {"name": "飞龙夺凤", "kind": "weapon", "desc": "君威版：范围2。每回合首次以杀对目标造成伤害后，可获得其一个阴阳鱼或一张手牌。"},
	PEARL: {"name": "定澜夜明珠", "kind": "treasure", "desc": "君威版：锁定技，你每回合首次弃置牌后，摸一张牌。"},
	YAZI: {"name": "镇朝睚眦", "kind": "treasure", "desc": "锁定技，你成为【杀】的目标后，若使用者的武将牌状态与你不同，其弃置一张牌。"},
	BOOK: {"name": "出师表", "kind": "treasure", "desc": "准备阶段，你获得一张残留的锦囊牌。"},
	PANLONG: {"name": "盘龙双震", "kind": "weapon", "desc": "范围2。你使用的杀结算后，若最后一个目标响应此杀，你对第一个目标造成一点伤害。"},
}
const HEROES := {
	"gz_jun_caocao": {"name": "君曹操", "faction": "wei", "hp": 4, "female": false},
	"gz_jun_liubei": {"name": "君刘备", "faction": "shu", "hp": 4, "female": false},
	"gz_jun_sunquan": {"name": "君孙权", "faction": "wu", "hp": 4, "female": false},
	"gz_jun_yuanshao": {"name": "君袁绍", "faction": "qun", "hp": 4, "female": false},
	"gz_jun_sunce": {"name": "君孙策", "faction": "wu", "hp": 4, "female": false},
	"gz_jun_dongzhuo": {"name": "君董卓", "faction": "qun", "hp": 4, "female": false},
	"gz_jun_caopi": {"name": "君曹丕", "faction": "wei", "hp": 4, "female": false},
	"gz_jun_liushan": {"name": "君刘禅", "faction": "shu", "hp": 4, "female": false},
	"xiahou_dun": {"name": "夏侯惇", "faction": "wei", "hp": 4, "female": false},
	"zhenji": {"name": "甄姬", "faction": "wei", "hp": 3, "female": true},
}
# Restricted same-faction rehearsal pairs. The Jun character always
# occupies the first index; these are not a server general-offer table.
const PAIRS := [
	["gz_jun_caocao", "simayi"], ["gz_jun_liubei", "guanyu"],
	["gz_jun_sunquan", "ganning"], ["gz_jun_yuanshao", "lvbu"],
	["gz_jun_sunce", "daqiao"], ["gz_jun_dongzhuo", "diaochan"],
	["zhaoyun", "huangyueying"], ["xiahou_dun", "zhenji"],
	["gz_jun_caopi", "zhangliao"], ["gz_jun_liushan", "zhangfei"],
]
const V1_PAIR_COUNT := 8
const ORIGINS := ["wei", "shu", "wu", "qun", "wu", "qun", "shu", "wei", "wei", "shu"]
const HP := [4, 4, 4, 4, 4, 4, 3, 3, 4, 4]
const HALF := [false, false, false, false, false, false, true, true, false, false]
