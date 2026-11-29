extends RefCounted
## Native 4.6.1.0 group 202. Keep the original .1 card recipe for existing replays.
## [native CardId, physical face]. Do not put the hidden Rabbits in the opening deck.

const RULESET := "midautumn-cards-native-0.1"
const SKILL_RULESET := "midautumn-cards-native-0.2"
const RULESETS := [RULESET, SKILL_RULESET]
const MODE := "midautumn_cards_lab"
const DECK_SHA := "cf762f020939300c3b914d9963ebca9105a2daf62dfb6cec49396e54ca50c314"
const SKILL_DECK_SHA := "f2eb5cb7fbb066cf79b64e20ffb499e643fee010543c4ad8093b7c02d5e0cbd3"
const SEATS := 8
const RABBIT := "ma_yutu"
const LAUREL_WINE := "ma_yueguijiu"
const CROSSBOW := "ma_yuanrong"
const SWAP_SKILL := "ma_swap_skill"
const DROP_SKILL := "ma_drop_skill"
const SKILL_TRICKS := [SWAP_SKILL, DROP_SKILL]
const WUGANG := "ma_wugang"
const WUGANG_ID := 4017
const WUGANG_PROFILE := {"name": "吴刚", "faction": "群", "hp": 2, "skill": "", "skill_name": "坚躯／赍怒",
	"desc": "坚躯：受到的伤害减一；进入濒死时回复至一点体力。赍怒：实际受到伤害后，在该回合的结束阶段反击。"}
const CARDS := {
	RABBIT: {"name": "玉兔", "kind": "basic", "desc": "出牌阶段交给在场的吴刚：一张可令吴刚对指定角色造成一点伤害，每回合限一次。也可交三张手牌令吴刚附体。"},
	LAUREL_WINE: {"name": "月桂酒", "kind": "basic", "desc": "用法同酒。实际使用后获得一个月饼。"},
	CROSSBOW: {"name": "元戎精械弩", "kind": "weapon", "desc": "攻击范围 3。出牌阶段使用杀无次数限制。"},
	SWAP_SKILL: {"name": "偷梁换柱", "kind": "trick", "desc": "对一名有可调整技能的角色使用。以一个随机技能替换其随机一个可调整技能。也可重铸。"},
	DROP_SKILL: {"name": "釜底抽薪", "kind": "trick", "desc": "对一名有可调整技能的其他角色使用。令其随机失去一个可调整技能。也可重铸。"},
}
const PRINTS := [
	[1, ["diamond", 1, "juedou"]],
	[2, ["diamond", 2, "shan"]],
	[3, ["diamond", 3, "shunshou"]],
	[4, ["diamond", 4, "shunshou"]],
	[5, ["diamond", 5, "guanshi"]],
	[6, ["diamond", 6, "sha"]],
	[7, ["diamond", 7, "sha"]],
	[8, ["diamond", 8, "sha"]],
	[9, ["diamond", 9, "sha"]],
	[10, ["diamond", 10, "sha"]],
	[11, ["diamond", 11, "shan"]],
	[12, ["diamond", 12, "fangtian"]],
	[13, ["heart", 5, "chitu"]],
	[15, ["diamond", 2, "shan"]],
	[16, ["diamond", 3, "shan"]],
	[26, ["diamond", 13, "sha"]],
	[27, ["heart", 1, "wanjian"]],
	[31, ["diamond", 13, "zixin"]],
	[32, ["heart", 6, "lebu"]],
	[33, ["heart", 7, "wuzhong"]],
	[34, ["heart", 8, "wuzhong"]],
	[35, ["heart", 9, "wuzhong"]],
	[37, ["heart", 11, "wuzhong"]],
	[38, ["heart", 12, "guohe"]],
	[42, ["heart", 3, "tao"]],
	[43, ["heart", 4, "tao"]],
	[44, ["heart", 5, "qilin"]],
	[45, ["heart", 6, "tao"]],
	[46, ["heart", 7, "tao"]],
	[47, ["heart", 8, "tao"]],
	[48, ["heart", 9, "tao"]],
	[52, ["heart", 13, "zhuahuang"]],
	[53, ["club", 1, "juedou"]],
	[54, ["club", 2, "sha"]],
	[55, ["club", 3, "sha"]],
	[59, ["club", 7, "sha"]],
	[60, ["club", 8, "sha"]],
	[61, ["club", 9, "sha"]],
	[62, ["club", 10, "sha"]],
	[63, ["club", 11, "sha"]],
	[64, ["club", 12, "wuxie"]],
	[65, ["club", 13, "wuxie"]],
	[67, ["club", 2, "bagua"]],
	[68, ["club", 3, "guohe"]],
	[69, ["club", 4, "guohe"]],
	[70, ["club", 5, "dilu"]],
	[71, ["club", 6, "lebu"]],
	[72, ["club", 7, "nanman"]],
	[73, ["club", 8, "sha"]],
	[74, ["club", 9, "sha"]],
	[75, ["club", 10, "sha"]],
	[76, ["club", 11, "sha"]],
	[77, ["club", 12, "jiedao"]],
	[78, ["club", 13, "jiedao"]],
	[79, ["spade", 1, "juedou"]],
	[80, ["spade", 2, "cixiong"]],
	[81, ["spade", 3, "shunshou"]],
	[82, ["spade", 4, "shunshou"]],
	[83, ["spade", 5, "jueying"]],
	[84, ["spade", 6, "qinggang"]],
	[85, ["spade", 7, "sha"]],
	[86, ["spade", 8, "sha"]],
	[87, ["spade", 9, "sha"]],
	[88, ["spade", 10, "sha"]],
	[89, ["spade", 11, "shunshou"]],
	[90, ["spade", 12, "guohe"]],
	[91, ["spade", 13, "nanman"]],
	[92, ["spade", 1, "shandian"]],
	[93, ["spade", 2, "bagua"]],
	[94, ["spade", 3, "guohe"]],
	[95, ["spade", 4, "guohe"]],
	[96, ["spade", 5, "qinglong"]],
	[97, ["spade", 6, "lebu"]],
	[98, ["spade", 7, "nanman"]],
	[99, ["spade", 8, "sha"]],
	[100, ["spade", 9, "sha"]],
	[101, ["spade", 10, "sha"]],
	[102, ["spade", 11, "wuxie"]],
	[103, ["spade", 12, "zhangba"]],
	[104, ["spade", 13, "dawan"]],
	[105, ["heart", 12, "shandian"]],
	[106, ["diamond", 12, "wuxie"]],
	[107, ["club", 2, "renwang"]],
	[108, ["spade", 2, "hanbing"]],
	[110, ["heart", 2, "huogong"]],
	[111, ["heart", 3, "huogong"]],
	[112, ["heart", 4, "sha", "fire"]],
	[115, ["heart", 7, "sha", "fire"]],
	[118, ["heart", 10, "sha", "fire"]],
	[122, ["diamond", 1, "zhuque"]],
	[125, ["diamond", 4, "sha", "fire"]],
	[126, ["diamond", 5, "sha", "fire"]],
	[133, ["diamond", 12, "huogong"]],
	[134, ["diamond", 13, "hualiu"]],
	[135, ["spade", 1, "guding"]],
	[136, ["spade", 2, "tengjia"]],
	[138, ["spade", 4, "sha", "thunder"]],
	[139, ["spade", 5, "sha", "thunder"]],
	[140, ["spade", 6, "sha", "thunder"]],
	[141, ["spade", 7, "sha", "thunder"]],
	[142, ["spade", 8, "sha", "thunder"]],
	[144, ["spade", 10, "bingliang"]],
	[145, ["spade", 11, "tiesuo"]],
	[146, ["spade", 12, "tiesuo"]],
	[147, ["spade", 13, "wuxie"]],
	[148, ["club", 1, "baiyin"]],
	[149, ["club", 2, "tengjia"]],
	[151, ["club", 4, "bingliang"]],
	[152, ["club", 5, "sha", "thunder"]],
	[153, ["club", 6, "sha", "thunder"]],
	[154, ["club", 7, "sha", "thunder"]],
	[155, ["club", 8, "sha", "thunder"]],
	[157, ["club", 10, "tiesuo"]],
	[158, ["club", 11, "tiesuo"]],
	[159, ["club", 12, "tiesuo"]],
	[160, ["club", 13, "tiesuo"]],
	[5001, ["diamond", 9, "ec_piliche"]],
	[5002, ["diamond", 1, "ma_yuanrong"]],
	[5113, ["diamond", 9, "ma_yueguijiu"]],
	[5114, ["spade", 3, "ma_yueguijiu"]],
	[5115, ["spade", 9, "ma_yueguijiu"]],
	[5116, ["club", 3, "ma_yueguijiu"]],
	[5117, ["club", 9, "ma_yueguijiu"]],
]
const SKILL_PRINTS := [
	[5003, ["heart", 3, SWAP_SKILL]],
	[5004, ["heart", 12, SWAP_SKILL]],
	[5005, ["spade", 12, SWAP_SKILL]],
	[5006, ["spade", 12, SWAP_SKILL]],
	[5007, ["diamond", 3, SWAP_SKILL]],
	[5008, ["club", 4, SWAP_SKILL]],
	[5009, ["club", 12, DROP_SKILL]],
	[5010, ["diamond", 13, DROP_SKILL]],
]
const RABBITS := [
	[5101, ["heart", 10, "ma_yutu"]],
	[5102, ["heart", 10, "ma_yutu"]],
	[5103, ["heart", 11, "ma_yutu"]],
	[5104, ["diamond", 4, "ma_yutu"]],
	[5105, ["diamond", 5, "ma_yutu"]],
	[5106, ["diamond", 6, "ma_yutu"]],
	[5107, ["diamond", 7, "ma_yutu"]],
	[5108, ["diamond", 8, "ma_yutu"]],
	[5109, ["diamond", 9, "ma_yutu"]],
	[5110, ["club", 4, "ma_yutu"]],
	[5111, ["club", 5, "ma_yutu"]],
	[5112, ["club", 6, "ma_yutu"]],
]


static func native_prints(ruleset: String) -> Array:
	if ruleset != SKILL_RULESET:
		return PRINTS
	var rows := PRINTS + SKILL_PRINTS
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	return rows


static func deck(ruleset: String) -> Array:
	return native_prints(ruleset).map(func(row: Array) -> Array: return row[1])


static func deck_pin(ruleset: String) -> String:
	return SKILL_DECK_SHA if ruleset == SKILL_RULESET else DECK_SHA


static func has_face(ruleset: String, type: String, nature: String) -> bool:
	if type in SKILL_TRICKS:
		return ruleset == SKILL_RULESET and nature.is_empty()
	for row: Array in PRINTS:
		var face: Array = row[1]
		if face[2] == type and (face[3] if face.size() == 4 else "") == nature:
			return true
	return false
