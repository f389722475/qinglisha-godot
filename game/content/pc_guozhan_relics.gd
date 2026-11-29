extends RefCounted
## The complete local printed "normal" recipe, with six formerly excluded slots.
## Do not amend the 108- or 158-card replay recipes in place.

const Base := preload("res://content/pc_shibei.gd")
const RULESET := "guozhan-shibei-relics-native-0.1"
const DECK_SHA := "bb145648ada03b08001ad6e3bb5db3f5920f250c037a8075ed2ac452709fda4b"
const PHYSICAL := 164
const FACES := 63
const MOUNT := "combined_mount"
const INSERTS := {
	2: ["spade", 2, "gz_feilong"],
	86: ["heart", 3, "gz_taiping"],
	152: ["diamond", 5, "gz_muniu"],
	161: ["diamond", 6, "gz_pearl"],
	162: ["heart", 13, "gz_liulong"],
	163: ["spade", 6, "gz_jilin"],
}
const CARDS := {
	"gz_feilong": {"name": "飞龙夺凤", "kind": "weapon", "desc": "范围2。杀直接造成伤害后，可获得受伤角色的一个阴阳鱼标记或一张手牌。"},
	"gz_taiping": {"name": "太平要术", "kind": "armor", "desc": "防止属性伤害；你的手牌上限增加在场同势力角色数（含自己）。失去此防具后摸两张，再在体力大于1时失去一点体力。"},
	"gz_muniu": {"name": "国战·木牛流马", "kind": "treasure", "desc": "结束阶段可将牌堆顶一张扣置于此，或拿回全部扣置牌。扣置牌不属于手牌。"},
	"gz_pearl": {"name": "定澜夜明珠", "kind": "treasure", "desc": "旧牌表版本：出牌阶段限一次，弃置最多等同体力上限的牌（不含装备中的本牌），摸等量牌。"},
	"gz_liulong": {"name": "六龙骖驾", "kind": MOUNT, "desc": "同时提供进攻、坐骑防御距离。装入时弃掉原坐骑；装备期间不能装入其他坐骑。"},
	"gz_jilin": {"name": "戢鳞潜翼", "kind": "weapon", "desc": "攻击范围等同已损失的体力。你的杀结算时，攻击范围内未被指定的角色不能使用牌。"},
}


static func deck() -> Array:
	var result: Array = []
	var i := 0
	for slot in PHYSICAL:
		if INSERTS.has(slot):
			result.append(INSERTS[slot])
		else:
			result.append(Base.DECK[i])
			i += 1
	return result


static func has_face(type: String, nature: String) -> bool:
	return (nature.is_empty() and CARDS.has(type)) or Base.has_face(type, nature)
