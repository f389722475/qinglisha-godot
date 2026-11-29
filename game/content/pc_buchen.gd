extends RefCounted
## The 160 non-hidden records of native PC 4.6.1.0 group 12 (不臣篇).
## Four-seat rules laboratory; hidden skill-generated cards are not draw-pile slots.

const Base := preload("res://content/pc_guozhan_factions.gd")
const RULESET := "guozhan-buchen-cards-native-0.1"
const DECK_SHA := "2679b8e1e3bc237fd7824fc34ea78527b6f43232a0556ac1a5656f4adebba6a0"
const WENHE := "gz_wenheluanwu"
const CARDS := {WENHE: {"name": "文和乱武", "kind": "trick",
	"desc": "所有在场角色依次展示手牌。对每人，令其弃两张不同类型的手牌，或由你弃其一张。你为已确定的群势力时，执行后无手牌的目标摸至其体力值。"}}
const PAIRS := Base.PAIRS + [["lvbu", "diaochan"]]
const ORIGINS := Base.ORIGINS + ["qun"]
const MAX_HP := Base.MAX_HP + [3]
const HALF_FISH := Base.HALF_FISH + [true]
const HEROES := {
	"lvbu": {"name": "吕布", "faction": "qun", "hp": 4, "female": false,
		"skill": "", "skill_name": "", "desc": "国战卡牌测试席，不启用武将技能。"},
	"diaochan": {"name": "貂蝉", "faction": "qun", "hp": 3, "female": true,
		"skill": "", "skill_name": "", "desc": "国战卡牌测试席，不启用武将技能。"},
}
const DECK := [
	["spade", 1, "juedou"], # 1001
	["spade", 1, "shandian"], # 1002
	["spade", 2, "bagua"], # 1003
	["spade", 2, "cixiong"], # 1004
	["spade", 2, "hanbing"], # 1005
	["spade", 3, "shunshou"], # 1006
	["spade", 3, "guohe"], # 1007
	["spade", 4, "shunshou"], # 1008
	["spade", 4, "guohe"], # 1009
	["spade", 5, "jueying"], # 1010
	["spade", 5, "sha"], # 1011
	["spade", 6, "qinggang"], # 1012
	["spade", 6, "sha", "thunder"], # 1013
	["spade", 7, "sha"], # 1014
	["spade", 7, "sha", "thunder"], # 1015
	["spade", 8, "sha"], # 1016
	["spade", 8, "sha"], # 1017
	["spade", 9, "jiu"], # 1018
	["spade", 9, "sha"], # 1019
	["spade", 10, "sha"], # 1020
	["spade", 10, "bingliang"], # 1021
	["spade", 11, "sha"], # 1022
	["spade", 11, "wuxie"], # 1023
	["spade", 12, "tiesuo"], # 1024
	["spade", 12, "zhangba"], # 1025
	["spade", 13, "nanman"], # 1026
	["spade", 13, "dawan"], # 1027
	["heart", 1, "taoyuan"], # 1028
	["heart", 1, "wanjian"], # 1029
	["heart", 2, "shan"], # 1030
	["heart", 2, "huogong"], # 1031
	["heart", 3, "wugu"], # 1032
	["heart", 3, "huogong"], # 1033
	["heart", 4, "sha", "fire"], # 1034
	["heart", 4, "tao"], # 1035
	["heart", 5, "chitu"], # 1036
	["heart", 5, "qilin"], # 1037
	["heart", 6, "lebu"], # 1038
	["heart", 6, "tao"], # 1039
	["heart", 7, "wuzhong"], # 1040
	["heart", 7, "tao"], # 1041
	["heart", 8, "wuzhong"], # 1042
	["heart", 8, "tao"], # 1043
	["heart", 9, "gz_yuanjiao"], # 1044
	["heart", 9, "tao"], # 1045
	["heart", 10, "sha"], # 1046
	["heart", 10, "tao"], # 1047
	["heart", 11, "gz_yiyi"], # 1048
	["heart", 11, "shan"], # 1049
	["heart", 12, "sha"], # 1050
	["heart", 12, "tao"], # 1051
	["heart", 12, "guohe"], # 1052
	["heart", 13, "shan"], # 1053
	["heart", 13, "zhuahuang"], # 1054
	["club", 1, "juedou"], # 1055
	["club", 1, "baiyin"], # 1056
	["club", 2, "tengjia"], # 1057
	["club", 2, "sha"], # 1058
	["club", 2, "renwang"], # 1059
	["club", 3, "sha"], # 1060
	["club", 3, "gz_zhibi"], # 1061
	["club", 4, "sha"], # 1062
	["club", 4, "gz_zhibi"], # 1063
	["club", 5, "sha"], # 1064
	["club", 5, "dilu"], # 1065
	["club", 6, "lebu"], # 1066
	["club", 6, "sha", "thunder"], # 1067
	["club", 7, "nanman"], # 1068
	["club", 7, "sha", "thunder"], # 1069
	["club", 8, "sha"], # 1070
	["club", 8, "sha", "thunder"], # 1071
	["club", 9, "jiu"], # 1072
	["club", 9, "sha"], # 1073
	["club", 10, "bingliang"], # 1074
	["club", 10, "sha"], # 1075
	["club", 11, "sha"], # 1076
	["club", 11, "sha"], # 1077
	["club", 12, "tiesuo"], # 1078
	["club", 12, "jiedao"], # 1079
	["club", 13, "tiesuo"], # 1080
	["club", 13, "gz_wuxie"], # 1081
	["diamond", 1, "zhuge"], # 1082
	["diamond", 1, "zhuque"], # 1083
	["diamond", 2, "tao"], # 1084
	["diamond", 2, "shan"], # 1085
	["diamond", 3, "shunshou"], # 1086
	["diamond", 3, "shan"], # 1087
	["diamond", 4, "gz_yiyi"], # 1088
	["diamond", 4, "sha", "fire"], # 1089
	["diamond", 5, "guanshi"], # 1090
	["diamond", 5, "sha", "fire"], # 1091
	["diamond", 6, "gz_wuliu"], # 1092
	["diamond", 6, "shan"], # 1093
	["diamond", 7, "shan"], # 1094
	["diamond", 7, "shan"], # 1095
	["diamond", 8, "shan"], # 1096
	["diamond", 8, "shan"], # 1097
	["diamond", 9, "jiu"], # 1098
	["diamond", 9, "shan"], # 1099
	["diamond", 10, "sha"], # 1100
	["diamond", 10, "shan"], # 1101
	["diamond", 11, "sha"], # 1102
	["diamond", 11, "shan"], # 1103
	["diamond", 12, "sha"], # 1104
	["diamond", 12, "gz_sanjian"], # 1105
	["diamond", 12, "gz_wuxie"], # 1106
	["diamond", 13, "zixin"], # 1107
	["diamond", 13, "shan"], # 1108
	["spade", 12, "gz_luli"], # 1110
	["club", 10, "gz_luli"], # 1111
	["club", 1, "gz_yuxi"], # 1112
	["heart", 3, "gz_taiping"], # 1113
	["spade", 12, "gz_haolingtianxia"], # 1114
	["diamond", 1, "gz_kefuzhongyuan"], # 1115
	["heart", 1, "gz_guguoanbang"], # 1116
	["club", 12, "gz_wenheluanwu"], # 1117
	["heart", 2, "gz_diaohu"], # 1118
	["diamond", 10, "gz_diaohu", "", true], # 1119
	["heart", 13, "gz_shuiyan"], # 1120
	["club", 12, "gz_shuiyan"], # 1121
	["heart", 12, "gz_huoshao", "", true], # 1122
	["spade", 3, "gz_huoshao", "", true], # 1123
	["club", 11, "gz_huoshao", "", true], # 1124
	["heart", 3, "gz_jingfan", "", true], # 1125
	["spade", 4, "sha"], # 1126
	["spade", 6, "jiu", "", true], # 1127
	["spade", 7, "sha"], # 1128
	["spade", 8, "sha"], # 1129
	["spade", 8, "sha", "thunder"], # 1130
	["spade", 10, "sha", "thunder"], # 1131
	["spade", 11, "sha", "thunder", true], # 1132
	["spade", 13, "wuxie"], # 1133
	["heart", 4, "shan"], # 1134
	["heart", 5, "shan"], # 1135
	["heart", 6, "shan"], # 1136
	["heart", 7, "shan"], # 1137
	["heart", 8, "tao"], # 1138
	["heart", 9, "tao"], # 1139
	["heart", 10, "sha"], # 1140
	["heart", 11, "sha"], # 1141
	["club", 4, "sha"], # 1142
	["club", 5, "sha", "thunder", true], # 1143
	["club", 6, "sha"], # 1144
	["club", 7, "sha"], # 1145
	["club", 8, "sha"], # 1146
	["club", 9, "jiu"], # 1147
	["club", 13, "gz_wuxie"], # 1148
	["diamond", 2, "tao"], # 1149
	["diamond", 3, "tao", "", true], # 1150
	["diamond", 6, "shan"], # 1151
	["diamond", 7, "shan"], # 1152
	["diamond", 8, "sha", "fire"], # 1153
	["diamond", 9, "sha", "fire"], # 1154
	["diamond", 11, "gz_wuxie"], # 1155
	["diamond", 13, "shan"], # 1156
	["spade", 2, "gz_mingguang"], # 1157
	["diamond", 12, "gz_fangtian"], # 1158
	["diamond", 1, "gz_xietianzi"], # 1159
	["diamond", 4, "gz_xietianzi"], # 1160
	["spade", 1, "gz_xietianzi"], # 1161
]


static func has_face(type: String, nature: String) -> bool:
	for row: Array in DECK:
		if row[2] == type and (row[3] if row.size() > 3 else "") == nature:
			return true
	return false
