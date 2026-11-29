extends RefCounted
## Original PC 4.6.1.0 hidden/generated prints. These are not extra
## draw-pile cards in the existing identity, Hulao or Yuanshou rulesets.

const SIEGE := "identity-native-siege-equipment-lab-0.1"
const ARSENAL := "identity-native-advanced-armory-lab-0.1"
const MYTH := "hulao-native-mythic-equipment-lab-0.1"
const RULESETS := [SIEGE, ARSENAL, MYTH]
const JINJI := "ae_jinji"
const SHOUYU := "ae_shouyu"
const XUAN := "ae_xuanjian"
const TYRANT := "ae_bawang"
const BANNER := "ae_mengjun"
const RIBBON := "ae_huntian"
const RING := "ae_qiankun"
const FORGE_COSTS := [0, 2, 5, 5] # quchong1277: ordinary rooms, not shenfen
# Generated cards use the pre-match blueprint, not the hidden prototype print.
# gs_specialSpell_dagongche defaults use the 1-based gaipan suit icons.
const FORGE_DEFAULT_FACES := {JINJI: ["heart", 1], SHOUYU: ["diamond", 1]}
const VEHICLES := {JINJI: 2, SHOUYU: 3}
const IMMOBILE := [RIBBON, RING]
const REACH := {JINJI: 9, SHOUYU: 9, XUAN: 3, TYRANT: 2, RIBBON: 3, RING: 3}
const PRINTS := {
	SIEGE: [["heart", 1, JINJI], ["heart", 1, SHOUYU]], # native 423 / 433
	ARSENAL: [["spade", 9, XUAN], ["heart", 1, BANNER], ["diamond", 1, TYRANT]], # 443 / 1171 / 1175
	MYTH: [["heart", 1, RIBBON], ["heart", 1, RING]], # 5235 / 5236
}
const CARDS := {
	JINJI: {"name": "大攻车·进击", "kind": "weapon",
		"desc": "范围九，耐久二。清空并独占装备区。造成伤害时可耗一耐久增加当前轮数的伤害，最多三。"},
	SHOUYU: {"name": "大攻车·守御", "kind": "weapon",
		"desc": "范围九，耐久三。清空并独占装备区。用耐久抵消受到的伤害，耗尽即销毁。"},
	XUAN: {"name": "玄剑", "kind": "weapon", "desc": "范围三。可以将一种花色的全部手牌当普通杀使用或打出。"},
	TYRANT: {"name": "霸王凶刃", "kind": "weapon", "desc": "范围二。对其他角色造成伤害后，废除其一个装备栏至其下个回合开始。"},
	BANNER: {"name": "盟军大纛", "kind": "armor", "desc": "受到伤害时，可弃置两张手牌或装备，防止此伤害。"},
	RIBBON: {"name": "混天绫", "kind": "weapon", "desc": "范围三。你的回合内一名敌方角色每失去两张牌，其下个回合摸牌阶段少摸一张。无法移出装备区。"},
	RING: {"name": "乾坤圈", "kind": "weapon", "desc": "范围三。置入装备区时摸二。对敌方造成一点伤害后，下个回合摸牌阶段多摸一张。无法移出装备区。"},
}


static func allows_face(rule: String, type: String) -> bool:
	if not PRINTS.has(rule):
		return false
	return PRINTS[rule].any(func(row: Array) -> bool: return row[2] == type)
