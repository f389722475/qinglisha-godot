extends RefCounted
## Generated and event tricks. The practice material rows demonstrate the card
## effects; they do not add these cards to the standard physical deck or port the generating skills.

const RULESET := "identity-special-tricks-lab-0.1"
const CARDS := {
	"binglinchengxiax": {"name": "兵临城下", "kind": "trick", "desc": "亮出牌堆顶至多四张牌，依次对一名其他角色使用其中的杀；其余按原顺序置回。"},
	"xiaolicangdao": {"name": "笑里藏刀", "kind": "trick", "desc": "令一名其他角色摸其已损失体力数（最多5）的牌，再对其造成1点伤害。"},
	"meirenji": {"name": "美人计", "kind": "trick", "desc": "对有手牌的其他男性角色使用。其他女性依次获得其一张手牌并给你一张手牌。然后你与目标手牌数较少的一方对另一方造成1点伤害。"},
	"tiaojiyanmei": {"name": "调剂盐梅", "kind": "trick", "desc": "选两名手牌数不同的角色，多的弃一张牌、少的摸一张。若结算后等数，可令一名角色获得此次弃置的牌。可重铸。"},
	"mantianguohai": {"name": "瞒天过海", "kind": "trick", "desc": "选一至两名有区域牌的其他角色，各获得其一张区域牌，再各给出一张手牌或装备牌。"},
	"qizhengxiangsheng": {"name": "奇正相生", "kind": "trick", "desc": "暗选奇兵或正兵，令目标打出杀或闪。奇兵遇非杀则造成伤害；正兵遇非闪则获得其一张手牌或装备。"},
	"putiantongqing": {"name": "普天同庆", "kind": "trick", "desc": "对所有存活角色使用，各选择回复1点体力或摸一张牌。"},
}
const ART := {"binglinchengxiax": 848, "xiaolicangdao": 368, "meirenji": 369, "tiaojiyanmei": 851,
	"mantianguohai": 1373, "qizhengxiangsheng": 899, "putiantongqing": 884}
const MULTI_PICK := ["mantianguohai", "tiaojiyanmei"]
const GROUP := ["mantianguohai", "tiaojiyanmei", "putiantongqing"]
const PRACTICE_ADDITIONS := [
	["spade", 1, "binglinchengxiax"], ["diamond", 2, "xiaolicangdao"], ["heart", 3, "meirenji"],
	["club", 4, "tiaojiyanmei"], ["spade", 5, "mantianguohai"], ["club", 6, "qizhengxiangsheng"],
	["heart", 7, "putiantongqing"],
]
