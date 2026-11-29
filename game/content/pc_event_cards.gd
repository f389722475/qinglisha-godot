extends RefCounted
## Native PC 4.6.1.0 group 40 is a complete, individually indexed recipe.
## Holiday/PvE and gear recipes only add the indicated native prints.

const YUANSHOU := "yuanshou-native-cards-0.1"
const PICKED := "yuanshou-picked-native-lab-0.1"
const BAOZHU := "identity-native-baozhu-lab-0.1"
const CHIZONG := "identity-native-chizong-lab-0.1"
const QINGGUO := "identity-native-qingguo-lab-0.1"
const SNOW := "identity-native-snow-lab-0.1"
const PVE := "identity-native-pve-tricks-lab-0.1"
const GEAR := "identity-native-equipment-lab-0.1"
const YUANSHOU_MODE := "yuanshou_cards"
const RULESETS := [YUANSHOU, PICKED, BAOZHU, CHIZONG, QINGGUO, SNOW, PVE, GEAR]
const LOCAL_SWITCH_SEATS := [4, 0, 2] # Commander, upper vanguard, lower vanguard.
const YUANSHOU_ROLES := ["ys_a", "ys_b", "ys_a", "ys_b", "ys_a", "ys_b"]
const PICK_TRICKS := ["ys_fenbing_pick", "ys_jianyu_pick"]
const ALLY_TRICKS := ["ys_liangcao", "ys_shengyan"]
const ENEMY_TRICKS := ["ys_fenbing", "ys_jianyu"]
const SHA_TRICKS := ["ys_fenbing", "ys_fenbing_pick"]
const DODGE_TRICKS := ["ys_jianyu", "ys_jianyu_pick"]
const GROUP_TRICKS := ALLY_TRICKS + ENEMY_TRICKS + PICK_TRICKS + ["ec_snow"]
const FOOD := {"ec_chizong": "zongzi", "ec_qingguo": "xinghua"}
const SELF_TRICKS := ["ec_lianji", "ec_wuku"]
const PICK_VARIANTS := {"ys_fenbing": "ys_fenbing_pick", "ys_jianyu": "ys_jianyu_pick"}
# Card spell config 23298: eligible weapon types and lottery weights.
const WUKU_WEIGHTS := {"zhuge": 1, "fangtian": 3, "qinggang": 3, "zhangba": 3, "guanshi": 3,
	"qilin": 2, "zhuque": 3, "guding": 2, "qinglong": 2, "hanbing": 3}
const CARDS := {
	"ys_jiguan": {"name": "机关弩", "kind": "weapon", "desc": "攻击范围一。出牌阶段可使用至多四张杀。"},
	"ys_tengjia": {"name": "藤甲", "kind": "armor", "desc": "分兵搦战、箭如雨发和普通杀对你无效；受到火焰伤害时伤害加一。"},
	"ys_liangcao": {"name": "调度粮草", "kind": "trick", "desc": "我方在场角色各摸一张。"},
	"ys_shengyan": {"name": "联军盛宴", "kind": "trick", "desc": "我方在场角色各回复一点体力。"},
	"ys_fenbing": {"name": "分兵搦战", "kind": "trick", "desc": "所有敌方在场角色依次打出杀，否则各受一点伤害。"},
	"ys_jianyu": {"name": "箭如雨发", "kind": "trick", "desc": "所有敌方在场角色依次打出闪，否则各受一点伤害。"},
	"ys_fenbing_pick": {"name": "分兵搦战", "kind": "trick", "desc": "指定一至三名其他角色，依次打出杀，否则各受一点伤害。"},
	"ys_jianyu_pick": {"name": "箭如雨发", "kind": "trick", "desc": "指定一至三名其他角色，依次打出闪，否则各受一点伤害。"},
	"ec_baozhu": {"name": "爆竹", "kind": "basic", "desc": "令一名其他角色获得一个爆标记。累积三个即移除标记并受到三点火焰伤害。"},
	"ec_chizong": {"name": "吃粽", "kind": "basic", "desc": "对自己使用，回复一点；满体力改得两个粽子。自救同时获得一个粽子。"},
	"ec_qingguo": {"name": "青粿", "kind": "basic", "desc": "对自己使用，回复一点；满体力改得两个杏花。自救同时获得一个杏花。"},
	"ec_snow": {"name": "瑞雪丰年", "kind": "trick", "desc": "在场角色依次摸一张并获得一份雪花。"},
	"ec_lianji": {"name": "连击", "kind": "trick", "desc": "每回合限用一次。结束当前出牌阶段，再开始一个出牌阶段；不刷新灵器。可以重铸。"},
	"ec_wuku": {"name": "武库", "kind": "trick", "desc": "开局获得此牌。出牌阶段对自己用，按配置的权重从牌堆中获得一张武器。"},
	"ec_xiantian_bagua": {"name": "先天八卦阵", "kind": "armor", "desc": "需要闪时可判定，非黑桃则视为使用或打出闪。"},
	"ec_piliche": {"name": "霹雳车", "kind": "weapon", "desc": "攻击范围九。对另一角色造成伤害后，可弃置其装备区全部牌。"},
}

const DECK_SHA := {YUANSHOU: "58eee91f7921c1bc2faaa91491314d74422b0023a6bab4527dc9138b52f438bc", PICKED: "5acc53098036d1a45994d9bdd09a0b5ec90a4ef1036c8732e3e9cc76eedc41d6"}
const YUANSHOU_DECK := [
	["heart", 3, "huogong"], # 2055
	["diamond", 12, "huogong"], # 2077
	["diamond", 1, "juedou"], # 4001
	["diamond", 2, "shan"], # 4002
	["diamond", 3, "shunshou"], # 4003
	["diamond", 4, "shunshou"], # 4004
	["diamond", 5, "guanshi"], # 4005
	["diamond", 6, "sha"], # 4006
	["diamond", 7, "sha"], # 4007
	["diamond", 8, "sha"], # 4008
	["diamond", 9, "sha"], # 4009
	["diamond", 10, "sha"], # 4010
	["diamond", 11, "shan"], # 4011
	["diamond", 13, "fangtian"], # 4012
	["diamond", 1, "ys_jiguan"], # 4013
	["diamond", 2, "shan"], # 4014
	["diamond", 3, "shan"], # 4015
	["diamond", 4, "shan"], # 4016
	["diamond", 5, "shan"], # 4017
	["diamond", 6, "shan"], # 4018
	["diamond", 7, "shan"], # 4019
	["diamond", 8, "shan"], # 4020
	["diamond", 9, "shan"], # 4021
	["diamond", 10, "shan"], # 4022
	["diamond", 11, "shan"], # 4023
	["diamond", 12, "tao"], # 4024
	["diamond", 13, "sha"], # 4025
	["heart", 1, "ys_jianyu"], # 4026
	["heart", 2, "shan"], # 4027
	["heart", 3, "ys_liangcao"], # 4028
	["heart", 4, "ys_liangcao"], # 4029
	["heart", 5, "ys_jianyu"], # 4030
	["heart", 6, "lebu"], # 4031
	["heart", 7, "wuzhong"], # 4032
	["heart", 8, "wuzhong"], # 4033
	["heart", 9, "wuzhong"], # 4034
	["heart", 10, "sha"], # 4035
	["heart", 11, "wuzhong"], # 4036
	["heart", 12, "guohe"], # 4037
	["heart", 13, "shan"], # 4038
	["heart", 1, "ys_shengyan"], # 4039
	["heart", 2, "shan"], # 4040
	["heart", 3, "tao"], # 4041
	["heart", 4, "tao"], # 4042
	["heart", 5, "ys_shengyan"], # 4043
	["heart", 6, "tao"], # 4044
	["heart", 7, "tao"], # 4045
	["heart", 8, "tao"], # 4046
	["heart", 9, "tao"], # 4047
	["heart", 10, "sha"], # 4048
	["heart", 11, "sha"], # 4049
	["heart", 12, "tao"], # 4050
	["club", 1, "juedou"], # 4051
	["club", 3, "sha"], # 4052
	["club", 4, "sha"], # 4053
	["club", 5, "sha"], # 4054
	["club", 6, "sha"], # 4055
	["club", 7, "sha"], # 4056
	["club", 8, "sha"], # 4057
	["club", 9, "sha"], # 4058
	["club", 10, "sha"], # 4059
	["club", 11, "sha"], # 4060
	["club", 12, "wuxie"], # 4061
	["club", 13, "wuxie"], # 4062
	["club", 1, "ys_jiguan"], # 4063
	["club", 2, "bagua"], # 4064
	["club", 3, "guohe"], # 4065
	["club", 4, "guohe"], # 4066
	["club", 5, "sha"], # 4067
	["club", 6, "lebu"], # 4068
	["club", 7, "ys_fenbing"], # 4069
	["club", 8, "sha"], # 4070
	["club", 9, "sha"], # 4071
	["club", 10, "sha"], # 4072
	["club", 11, "sha"], # 4073
	["club", 12, "jiedao"], # 4074
	["club", 13, "jiedao"], # 4075
	["spade", 1, "juedou"], # 4076
	["spade", 2, "cixiong"], # 4077
	["spade", 3, "shunshou"], # 4078
	["spade", 4, "shunshou"], # 4079
	["spade", 5, "sha"], # 4080
	["spade", 6, "qinggang"], # 4081
	["spade", 7, "sha"], # 4082
	["spade", 8, "sha"], # 4083
	["spade", 9, "sha"], # 4084
	["spade", 10, "sha"], # 4085
	["spade", 11, "shunshou"], # 4086
	["spade", 12, "guohe"], # 4087
	["spade", 13, "ys_fenbing"], # 4088
	["spade", 2, "bagua"], # 4089
	["spade", 3, "guohe"], # 4090
	["spade", 4, "guohe"], # 4091
	["spade", 5, "qinglong"], # 4092
	["spade", 6, "lebu"], # 4093
	["spade", 7, "ys_fenbing"], # 4094
	["spade", 8, "sha"], # 4095
	["spade", 9, "sha"], # 4096
	["spade", 10, "sha"], # 4097
	["spade", 11, "wuxie"], # 4098
	["spade", 12, "zhangba"], # 4099
	["diamond", 12, "wuxie"], # 4100
	["club", 2, "renwang"], # 4101
	["spade", 2, "hanbing"], # 4102
	["heart", 1, "wuxie"], # 4103
	["heart", 2, "huogong"], # 4104
	["heart", 3, "huogong"], # 4105
	["heart", 4, "sha", "fire"], # 4106
	["heart", 5, "tao"], # 4107
	["heart", 6, "tao"], # 4108
	["heart", 7, "sha", "fire"], # 4109
	["heart", 8, "shan"], # 4110
	["heart", 9, "shan"], # 4111
	["heart", 10, "sha", "fire"], # 4112
	["heart", 11, "shan"], # 4113
	["heart", 12, "shan"], # 4114
	["heart", 13, "wuxie"], # 4115
	["diamond", 1, "zhuque"], # 4116
	["diamond", 2, "tao"], # 4117
	["diamond", 3, "tao"], # 4118
	["diamond", 4, "sha", "fire"], # 4119
	["diamond", 5, "sha", "fire"], # 4120
	["diamond", 6, "shan"], # 4121
	["diamond", 7, "shan"], # 4122
	["diamond", 8, "shan"], # 4123
	["diamond", 9, "jiu"], # 4124
	["diamond", 10, "shan"], # 4125
	["diamond", 11, "shan"], # 4126
	["diamond", 12, "huogong"], # 4127
	["spade", 1, "guding"], # 4128
	["spade", 2, "ys_tengjia"], # 4129
	["spade", 3, "jiu"], # 4130
	["spade", 4, "sha", "thunder"], # 4131
	["spade", 5, "sha", "thunder"], # 4132
	["spade", 6, "sha", "thunder"], # 4133
	["spade", 7, "sha", "thunder"], # 4134
	["spade", 8, "sha", "thunder"], # 4135
	["spade", 9, "jiu"], # 4136
	["spade", 10, "bingliang"], # 4137
	["spade", 11, "tiesuo"], # 4138
	["spade", 12, "tiesuo"], # 4139
	["spade", 13, "wuxie"], # 4140
	["club", 1, "baiyin"], # 4141
	["club", 2, "ys_tengjia"], # 4142
	["club", 3, "jiu"], # 4143
	["club", 4, "bingliang"], # 4144
	["club", 5, "sha", "thunder"], # 4145
	["club", 6, "sha", "thunder"], # 4146
	["club", 7, "sha", "thunder"], # 4147
	["club", 8, "sha", "thunder"], # 4148
	["club", 9, "jiu"], # 4149
	["club", 10, "tiesuo"], # 4150
	["club", 11, "tiesuo"], # 4151
	["club", 12, "tiesuo"], # 4152
	["club", 13, "tiesuo"], # 4153
]
const ADDITIONS := {
	BAOZHU: [
		["heart", 10, "ec_baozhu"], ["heart", 10, "ec_baozhu"], ["diamond", 9, "ec_baozhu"], # 5011, 5012, 5013
		["diamond", 10, "ec_baozhu"], ["diamond", 13, "ec_baozhu"], ["spade", 7, "ec_baozhu"], # 5014, 5015, 5016
		["spade", 10, "ec_baozhu"], ["spade", 10, "ec_baozhu"], ["club", 2, "ec_baozhu"], # 5017, 5018, 5019
		["club", 3, "ec_baozhu"], ["club", 8, "ec_baozhu"], ["club", 8, "ec_baozhu"], # 5020, 5021, 5022
		["club", 9, "ec_baozhu"], ["club", 9, "ec_baozhu"], # 5023, 5024
	],
	CHIZONG: [
		["spade", 3, "ec_chizong"], ["club", 3, "ec_chizong"], ["heart", 3, "ec_chizong"], # 5025, 5026, 5027
		["heart", 4, "ec_chizong"], ["heart", 12, "ec_chizong"], ["diamond", 12, "ec_chizong"], # 5028, 5029, 5030
	],
	QINGGUO: [
		["spade", 3, "ec_qingguo"], ["club", 3, "ec_qingguo"], ["heart", 3, "ec_qingguo"], # 5051, 5052, 5053
		["heart", 4, "ec_qingguo"], ["heart", 12, "ec_qingguo"], ["diamond", 12, "ec_qingguo"], # 5054, 5055, 5056
	],
	SNOW: [
		["heart", 3, "ec_snow"], ["heart", 4, "ec_snow"], # 5231, 5232
	],
	PVE: [
		["spade", 1, "ec_lianji"], ["spade", 6, "ec_lianji"], ["spade", 10, "ec_lianji"], # 9001, 9002, 9003
		["club", 3, "ec_lianji"], ["club", 9, "ec_lianji"], ["heart", 5, "ec_lianji"], # 9005, 9007, 9009
		["heart", 8, "ec_lianji"], ["diamond", 2, "ec_lianji"], ["heart", 6, "ec_wuku"], # 9010, 9011, 9013
	],
	GEAR: [
		["club", 2, "ec_xiantian_bagua"], ["spade", 2, "ec_xiantian_bagua"], ["diamond", 9, "ec_piliche"], # 199, 200, 205
	],
}


static func is_yuanshou(rule: String) -> bool:
	return rule in [YUANSHOU, PICKED]


static func allied(a: int, b: int) -> bool:
	return a % 2 == b % 2


static func is_commander(seat: int) -> bool:
	return seat >= 4


static func position_label(seat: int) -> String:
	if seat < 0 or seat >= YUANSHOU_ROLES.size():
		return ""
	if is_commander(seat):
		return "主帅"
	return "上先锋" if native_seat(seat) in [1, 3] else "下先锋"


# Protocol seat IDs are separate from local turn-order slots. Both
# vanguard pairs retain their original position before the commander.
static func native_seat(seat: int) -> int:
	return [1, 3, 2, 4, 0, 5][seat]


static func yuanshou_has_face(rule: String, type: String, nature: String) -> bool:
	return YUANSHOU_DECK.any(func(row: Array) -> bool:
		var face: String = PICK_VARIANTS.get(row[2], row[2]) if rule == PICKED else row[2]
		return face == type and (row[3] if row.size() > 3 else "") == nature)


static func deck(rule: String, base: Array) -> Array:
	if rule == YUANSHOU:
		return YUANSHOU_DECK
	if rule == PICKED:
		var rows := YUANSHOU_DECK.duplicate(true)
		for row: Array in rows:
			if PICK_VARIANTS.has(row[2]):
				row[2] = PICK_VARIANTS[row[2]]
		return rows
	return base + ADDITIONS[rule]


static func allows_face(rule: String, type: String) -> bool:
	if is_yuanshou(rule):
		if type in ALLY_TRICKS + ["ys_jiguan", "ys_tengjia"]:
			return true
		return type in (ENEMY_TRICKS if rule == YUANSHOU else PICK_TRICKS)
	if not ADDITIONS.has(rule):
		return false
	return ADDITIONS[rule].any(func(row: Array) -> bool: return row[2] == type)
