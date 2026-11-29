extends RefCounted
## Bundled PC 4.6.1.0 Model 47, Section 11. This is a supported local subset;
## do not use these entries as the production general-offer table.

const Classic := preload("res://content/pc_guozhan.gd")
const RULESET := "guozhan-standard-practice-native-0.1"
const FIERCE_RULESET := "guozhan-standard-practice-native-0.2"
const WEI_RULESET := "guozhan-standard-practice-native-0.3"
const WEI_COMPLETE_RULESET := "guozhan-standard-practice-native-0.4"
const SHU_RULESET := "guozhan-standard-practice-native-0.5"
const Wu := preload("res://content/pc_country_wu.gd")
const WU_RULESET := Wu.RULESET
const Qun := preload("res://content/pc_country_qun.gd")
const QUN_RULESET := Qun.RULESET
const RULESETS := [RULESET, FIERCE_RULESET, WEI_RULESET, WEI_COMPLETE_RULESET, SHU_RULESET, WU_RULESET, QUN_RULESET]
const Shu := preload("res://content/pc_country_shu.gd")
const Wei := preload("res://content/pc_country_wei.gd")
const WeiLegacy := preload("res://content/pc_country_wei_legacy.gd")
const SEATS := 6
const DECK := Classic.DECK
# SHA-256 of [native print, suit, rank, type, optional nature] rows in simulation order.
const DECK_SHA := "b0b193b7cbf3e2863a290f0396fa4b4f25a85f34bb94a226e80487baba6a086c"
const BONDS := [["gz_32046", "gz_32047"]]
const PRINT_IDS := [
	1001, 1002, 1004, 1003, 1005, 1007, 1006, 1009, 1008, 1011, 1010, 1012, 1013, 1014, 1015, 1016,
	1017, 1019, 1018, 1020, 1021, 1022, 1023, 1025, 1024, 1026, 1027, 1055, 1056, 1058, 1057, 1059,
	1060, 1061, 1062, 1063, 1064, 1065, 1066, 1067, 1068, 1069, 1070, 1071, 1073, 1072, 1075, 1074,
	1076, 1077, 1079, 1078, 1081, 1080, 1082, 1083, 1085, 1084, 1087, 1086, 1088, 1089, 1090, 1091,
	1093, 1092, 1094, 1095, 1096, 1097, 1099, 1098, 1101, 1100, 1103, 1102, 1104, 1105, 1106, 1108,
	1107, 1028, 1029, 1030, 1031, 1032, 1033, 1035, 1034, 1037, 1036, 1039, 1038, 1041, 1040, 1043,
	1042, 1045, 1044, 1047, 1046, 1049, 1048, 1051, 1050, 1052, 1053, 1054,
]

# Data keys preserve separately configured versions of these generals.
const HEROES := {
	"gz_32000": {"name": "曹操", "camp": "wei", "half_fish": 4, "female": false, "avatar": 15, "skills": ["jianxiong"]},
	"gz_32001": {"name": "司马懿", "camp": "wei", "half_fish": 3, "female": false, "avatar": 312, "skills": ["fankui", "guicai"]},
	"gz_32006": {"name": "甄姬", "camp": "wei", "half_fish": 3, "female": true, "avatar": 32006, "skills": ["luoshen", "qingguo"]},
	"gz_32009": {"name": "徐晃", "camp": "wei", "half_fish": 4, "female": false, "avatar": 42, "skills": ["duanliang"]},
	"gz_32017": {"name": "张飞", "camp": "shu", "half_fish": 4, "female": false, "avatar": 3, "skills": ["paoxiao"]},
	"gz_32021": {"name": "黄月英", "camp": "shu", "half_fish": 3, "female": true, "avatar": 32021, "skills": ["jizhi", "qicai"]},
	"gz_32023": {"name": "魏延", "camp": "shu", "half_fish": 4, "female": false, "avatar": 30009, "skills": ["kuanggu"]},
	"gz_32030": {"name": "孙权", "camp": "wu", "half_fish": 4, "female": false, "avatar": 8, "skills": ["zhiheng"]},
	"gz_32031": {"name": "甘宁", "camp": "wu", "half_fish": 4, "female": false, "avatar": 9, "skills": ["qixi", "fenwei"]},
	"gz_32033": {"name": "黄盖", "camp": "wu", "half_fish": 4, "female": false, "avatar": 307, "skills": ["kurou"]},
	"gz_32035": {"name": "大乔", "camp": "wu", "half_fish": 3, "female": true, "avatar": 13, "skills": ["guose", "liuli"]},
	"gz_32046": {"name": "吕布", "camp": "qun", "half_fish": 5, "female": false, "avatar": 32046, "skills": ["wushuang"]},
	"gz_32047": {"name": "貂蝉", "camp": "qun", "half_fish": 3, "female": true, "avatar": 32047, "skills": ["biyue", "lijian"]},
	"gz_32049": {"name": "颜良文丑", "camp": "qun", "half_fish": 4, "female": false, "avatar": 40, "skills": ["shuangxiong"]},
}

# Full-mode descriptions: section-specific first, then model 47, then generic.
const SPELLS := {
	"biyue": {"id": 67, "name": "闭月", "desc": "结束阶段，你可以摸一张牌。"},
	"duanliang": {"id": 12002, "name": "断粮", "desc": "出牌阶段，你可以将一张黑色基本牌或黑色装备牌当一张无视距离的【兵粮寸断】使用。若使用【兵粮寸断】后，你对该目标距离超过2，则本回合不能再发动“断粮”。"},
	"fankui": {"id": 47, "name": "反馈", "desc": "当你受到伤害后，你可以获得伤害来源的一张牌。"},
	"fenwei": {"id": 12136, "name": "奋威", "desc": "锁定技，你首次明置此武将牌后，令所有同势力角色各获得1个阴阳鱼标记。"},
	"guicai": {"id": 719, "name": "鬼才", "desc": "当一名角色的判定牌生效前，你可以打出一张牌代替之。"},
	"guose": {"id": 60, "name": "国色", "desc": "你可以将一张方块牌当【乐不思蜀】使用。"},
	"gz_bond": {"id": 10013, "name": "珠联璧合", "desc": "出牌阶段, 你可以弃置此标记, 摸2张牌. 你可以将此标记当【桃】使用。"},
	"gz_fish": {"id": 10012, "name": "阴阳鱼", "desc": "出牌阶段，你可以弃置此标记，摸一张牌；或者弃牌阶段，你可以弃置此标记，令本回合手牌上限+2。"},
	"gz_vanguard": {"id": 10011, "name": "先驱", "desc": "出牌阶段，你可以弃置此标记，然后将手牌摸至四张并观看一名其他角色的一张武将牌。"},
	"jianxiong": {"id": 42, "name": "奸雄", "desc": "当你受到伤害后，你可以获得造成此伤害的牌。"},
	"jizhi": {"id": 1469, "name": "集智", "desc": "当你使用非转化、非虚拟的锦囊牌时，你可以摸一张牌。"},
	"kuanggu": {"id": 1399, "name": "狂骨", "desc": "当你对距离1以内的一名角色造成伤害后，你可以选择一项：1.回复1点体力；2.摸一张牌。"},
	"kurou": {"id": 12009, "name": "苦肉", "desc": "出牌阶段限一次，你可以弃一张牌，然后你失去1点体力并摸三张牌，本回合你可以多使用一张【杀】。"},
	"lijian": {"id": 68, "name": "离间", "desc": "出牌阶段限一次，你可以弃置一张牌并选择两名其他男性角色，然后令其中一名男性角色视为对另一名男性角色使用一张【决斗】。"},
	"liuli": {"id": 61, "name": "流离", "desc": "当你成为【杀】的目标时，你可以弃置一张牌并选择你攻击范围内的一名其他角色（不能是此【杀】的使用者），然后将此【杀】转移给该角色。"},
	"luoshen": {"id": 45, "name": "洛神", "desc": "准备阶段，你可以进行判定，若结果为黑色，你可以继续判定。然后你获得所有的黑色判定牌。"},
	"paoxiao": {"id": 34, "name": "咆哮", "desc": "锁定技，你使用【杀】无次数限制；你在一回合内使用第二张【杀】时，摸一张牌。"},
	"qicai": {"id": 40, "name": "奇才", "desc": "锁定技，你使用锦囊牌无距离限制。"},
	"qingguo": {"id": 46, "name": "倾国", "desc": "你可以将一张黑色手牌当【闪】使用或打出。"},
	"qixi": {"id": 57, "name": "奇袭", "desc": "你可以将一张黑色牌当【过河拆桥】使用。"},
	"shuangxiong": {"id": 101, "name": "双雄", "desc": "摸牌阶段，你可以改为进行一次判定，你获得生效后的判定牌，然后本回合你可以将与判定结果颜色不同的一张手牌当【决斗】使用。"},
	"wushuang": {"id": 66, "name": "无双", "desc": "锁定技，你使用的【杀】需两张【闪】才能抵消；与你进行【决斗】的角色每次需打出两张【杀】。"},
	"zhiheng": {"id": 53, "name": "制衡", "desc": "出牌阶段限一次，你可以弃置至多X张牌（X为你的体力上限），然后摸等量的牌。"},
}


static func hero_for(id: String) -> Dictionary:
	return HEROES.get(id, Wei.HEROES.get(id, WeiLegacy.HEROES.get(id, Shu.HEROES.get(id, Wu.HEROES.get(id, Qun.HEROES.get(id, {}))))))


static func spell(id: String) -> Dictionary:
	return SPELLS.get(id, Wei.SPELLS.get(id, WeiLegacy.SPELLS.get(id, Shu.SPELLS.get(id, Wu.SPELLS.get(id, Qun.SPELLS.get(id, {}))))))


static func available(ruleset: String) -> Array:
	var ids := HEROES.keys()
	if has_wei(ruleset):
		ids.append_array(Wei.HEROES.keys())
		if has_wei_completion(ruleset):
			ids.append_array(WeiLegacy.HEROES.keys())
	if has_shu(ruleset):
		ids.append_array(Shu.HEROES.keys())
	if has_wu(ruleset):
		ids.append_array(Wu.HEROES.keys())
	if ruleset == QUN_RULESET:
		ids.append_array(Qun.HEROES.keys())
	if has_wei(ruleset):
		ids.sort()
	return ids


static func has_fierce(ruleset: String) -> bool:
	return ruleset == FIERCE_RULESET or has_wei(ruleset)


static func has_wei(ruleset: String) -> bool:
	return ruleset == WEI_RULESET or has_wei_completion(ruleset)


static func has_wei_completion(ruleset: String) -> bool:
	return ruleset == WEI_COMPLETE_RULESET or has_shu(ruleset)


static func has_shu(ruleset: String) -> bool:
	return ruleset == SHU_RULESET or has_wu(ruleset)


static func has_wu(ruleset: String) -> bool:
	return ruleset in [WU_RULESET, QUN_RULESET]


static func bond(main: String, vice: String, ruleset: String) -> bool:
	if BONDS.any(func(pair: Array) -> bool: return main in pair and vice in pair):
		return main != vice
	if main == vice or not has_wei(ruleset):
		return false
	var records := Wei.BONDS + WeiLegacy.BONDS if has_wei_completion(ruleset) else Wei.BONDS
	if has_shu(ruleset):
		records.append_array(Shu.BONDS)
	if has_wu(ruleset):
		records.append_array(Wu.BONDS)
	if ruleset == QUN_RULESET:
		records.append_array(Qun.BONDS)
	return records.any(func(pair: Array) -> bool: return main in pair and vice in pair)


static func valid_pair(main: Variant, vice: Variant, ruleset := RULESET) -> bool:
	if not main is String or not vice is String or main == vice:
		return false
	var left := _enabled_hero(main, ruleset)
	var right := _enabled_hero(vice, ruleset)
	return not left.is_empty() and not right.is_empty() and left.camp == right.camp


static func _enabled_hero(id: String, ruleset: String) -> Dictionary:
	if ruleset == QUN_RULESET:
		return hero_for(id)
	if ruleset == WU_RULESET:
		return {} if Qun.HEROES.has(id) else hero_for(id)
	if ruleset == SHU_RULESET:
		return {} if Wu.HEROES.has(id) or Qun.HEROES.has(id) else hero_for(id)
	if has_wei_completion(ruleset):
		return HEROES.get(id, Wei.HEROES.get(id, WeiLegacy.HEROES.get(id, {})))
	return HEROES.get(id, Wei.HEROES.get(id, {}) if ruleset == WEI_RULESET else {})


static func valid_roster(pairs: Variant, first: Array, ruleset := RULESET) -> bool:
	if not pairs is Array or pairs.size() != SEATS or pairs[0] != first:
		return false
	var seen := {}
	for pair: Variant in pairs:
		if not pair is Array or pair.size() != 2 or not valid_pair(pair[0], pair[1], ruleset):
			return false
		for id: String in pair:
			if seen.has(id):
				return false
			seen[id] = true
	return true


static func deal(first: Array, rng: RefCounted, ruleset := RULESET) -> Array:
	var by_camp := {"wei": [], "shu": [], "wu": [], "qun": []}
	for id: String in available(ruleset):
		if id not in first:
			by_camp[hero_for(id).camp].append(id)
	var other: Array = []
	for camp: String in by_camp:
		var candidates: Array = by_camp[camp]
		rng.shuffle(candidates)
		for i in range(0, candidates.size() - 1, 2):
			other.append([candidates[i], candidates[i + 1]])
	rng.shuffle(other)
	return [first.duplicate()] + other.slice(0, SEATS - 1)


static func half_points(pair: Array) -> int:
	return int(hero_for(pair[0]).half_fish) + int(hero_for(pair[1]).half_fish)


static func spell_name(id: String) -> String:
	return String(spell(id).get("name", ""))
