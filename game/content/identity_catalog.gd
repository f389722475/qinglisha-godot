extends RefCounted
## Local data for the first identity ruleset. See docs/05-native-prototype.md for sources.

const RULESET := "identity-native-0.1"
const OPENING_RULESET := "identity-native-0.2"
const PC_AOE_RULESET := "identity-native-0.3"
const PC_HARVEST_RULESET := "identity-native-0.4"
const PC_TAOYUAN_RULESET := "identity-native-0.5"
const PC_DELAY_RULESET := "identity-native-0.6"
const PC_SUPPLY_RULESET := "identity-native-0.7"
const PC_LIGHTNING_RULESET := "identity-native-0.8"
const PC_SNATCH_RULESET := "identity-native-0.9"
const PC_COLLATERAL_RULESET := "identity-native-0.10"
const PC_FIRE_ATTACK_RULESET := "identity-native-0.11"
const PC_CHAIN_RULESET := "identity-native-0.12"
const PC_ELEMENTAL_SHA_RULESET := "identity-native-0.13"
const PC_WINE_RULESET := "identity-native-0.14"
const PC_MILITARY_RULESET := "identity-native-0.15"
const PC_SKILLS_RULESET := "identity-native-0.16"
const PC_CARD_RULES := "identity-native-0.17"
const PC_PACKS_RULESET := "identity-native-0.18"
const Advanced := preload("res://content/pc_advanced_equipment.gd")
const Events := preload("res://content/pc_event_cards.gd")
const Variants := preload("res://content/pc_card_variants.gd")
const Duel30Table := preload("res://content/pc_native_1v1_table.gd")
const Special := preload("res://content/pc_special_cards.gd")
const Yongjian := preload("res://content/pc_yongjian.gd")
const Military := preload("res://content/identity_military_deck.gd")
const SHA_NATURES := {"fire": "火杀", "thunder": "雷杀"}
# Retail client SpellId 9/10; target and response shapes from its two card modules.
# Physical deck multiplicities are a compatibility fixture, not a retail matchmaking deck.
const PC_AOE_RESPONSES := {"nanman": "sha", "wanjian": "shan"}
const PC_AOE_DECK := [["spade", 7, "nanman"], ["spade", 13, "nanman"], ["club", 7, "nanman"],
	["heart", 1, "wanjian"]]
# Retail SpellId 6; physical multiplicities from the local NoName standard subset.
const PC_HARVEST_DECK := [["heart", 3, "wugu"], ["heart", 4, "wugu"]]
# SpellId 12. The heart ace comes from the standard deck, not an online-room config.
const PC_TAOYUAN_DECK := [["heart", 1, "taoyuan"]]
# Retail SpellId 15; physical cards follow the local standard deck subset.
const PC_DELAY_DECK := [["spade", 6, "lebu"], ["club", 6, "lebu"], ["heart", 6, "lebu"]]
# Retail SpellId 84, with the military expansion's physical cards.
const PC_SUPPLY_DECK := [["spade", 10, "bingliang"], ["club", 4, "bingliang"]]
# Retail SpellId 11; the physical Spade Ace and Heart Queen use the local standard table.
const PC_LIGHTNING_DECK := [["spade", 1, "shandian"], ["heart", 12, "shandian"]]
# Retail SpellId 4. Standard physical multiplicities are the local deck fixture.
const PC_SNATCH_DECK := [["spade", 3, "shunshou"], ["spade", 4, "shunshou"], ["spade", 11, "shunshou"],
	["diamond", 3, "shunshou"], ["diamond", 4, "shunshou"]]
# Retail SpellId 14, with the local standard deck's two physical cards.
const PC_COLLATERAL_DECK := [["club", 12, "jiedao"], ["club", 13, "jiedao"]]
# Retail SpellId 83; the military expansion's three physical copies.
const PC_FIRE_ATTACK_DECK := [["heart", 2, "huogong"], ["heart", 3, "huogong"], ["diamond", 12, "huogong"]]
# Retail SpellId 85; the six military expansion copies from the local deck fixture.
const PC_CHAIN_DECK := [["spade", 11, "tiesuo"], ["spade", 12, "tiesuo"],
	["club", 10, "tiesuo"], ["club", 11, "tiesuo"], ["club", 12, "tiesuo"], ["club", 13, "tiesuo"]]
# SpellId 1; preserve the physical suit/rank independently of its subtype.
# Standard military Wine, SpellId 82. Added only to the v14 candidate.
const PC_WINE_DECK := [["diamond", 9, "jiu"], ["spade", 3, "jiu"], ["spade", 9, "jiu"],
	["club", 3, "jiu"], ["club", 9, "jiu"]]
const PC_ELEMENTAL_SHA_DECK := [
	["heart", 4, "sha", "fire"], ["heart", 7, "sha", "fire"], ["heart", 10, "sha", "fire"],
	["diamond", 4, "sha", "fire"], ["diamond", 5, "sha", "fire"],
	["spade", 4, "sha", "thunder"], ["spade", 5, "sha", "thunder"], ["spade", 6, "sha", "thunder"],
	["spade", 7, "sha", "thunder"], ["spade", 8, "sha", "thunder"],
	["club", 5, "sha", "thunder"], ["club", 6, "sha", "thunder"], ["club", 7, "sha", "thunder"],
	["club", 8, "sha", "thunder"],
]
const DELAYED := {
	"lebu": {"safe_suit": "heart", "skip_phase": "play", "short": "乐", "range": 0},
	"bingliang": {"safe_suit": "club", "skip_phase": "draw", "short": "粮", "range": 1},
	"shandian": {"short": "电"},
}
# "unlimited" follows the old config key; the local recording has a safety ceiling.
const OPENING_REDRAW_LIMITS := {"disabled": 0, "once": 1, "twice": 2, "unlimited": 256}
const ROLES := ["zhu", "zhong", "nei", "fan"]
const Shibei := preload("res://content/pc_shibei.gd")
const Relics := preload("res://content/pc_guozhan_relics.gd")
const Factions := preload("res://content/pc_guozhan_factions.gd")
const Buchen := preload("res://content/pc_buchen.gd")
const Junwei := preload("res://content/pc_guozhan_junwei.gd")
const Lantern := preload("res://content/pc_lantern_cards.gd")
const Midautumn := preload("res://content/pc_midautumn_cards.gd")
const Guozhan := preload("res://content/pc_guozhan.gd")
const HERO_ORDER := ["caocao", "guanyu", "zhangfei", "zhaoyun", "ganning", "huangyueying"]
# Preserve roster/RNG for v15 and earlier records.
const PC_SKILL_HEROES := ["simayi", "daqiao"]
const PC_SKILL_PORTRAITS := {"simayi": "original_pc/skill_windows/simayi.png", "daqiao": "original_pc/skill_windows/daqiao.png"}
const PC_SKILL_VOICES := {"fankui": "47_16", "guicai": "48_16", "guose": "60_13", "liuli": "61_13"}
const HEROES := {
	"caocao": {"name": "曹操", "faction": "魏", "hp": 4, "skill": "jianxiong",
		"skill_name": "奸雄", "desc": "受到伤害后，你可以获得仍在处理区的伤害牌。"},
	"guanyu": {"name": "关羽", "faction": "蜀", "hp": 4, "skill": "wusheng",
		"skill_name": "武圣", "desc": "你可以将一张红色手牌或装备牌当作杀使用或打出。"},
	"zhangfei": {"name": "张飞", "faction": "蜀", "hp": 4, "skill": "paoxiao",
		"skill_name": "咆哮", "desc": "出牌阶段，你使用杀无次数限制。"},
	"zhaoyun": {"name": "赵云", "faction": "蜀", "hp": 4, "skill": "longdan",
		"skill_name": "龙胆", "desc": "你可以将杀当闪、或将闪当杀使用或打出。"},
	"ganning": {"name": "甘宁", "faction": "吴", "hp": 4, "skill": "qixi",
		"skill_name": "奇袭", "desc": "你可以将一张黑色手牌或装备牌当作过河拆桥使用。"},
	"huangyueying": {"name": "黄月英", "faction": "蜀", "hp": 3, "skill": "jizhi",
		"skill_name": "集智", "female": true, "desc": "当你使用普通锦囊牌时，可以摸一张牌。奇才的距离修正对本版牌池无额外效果。"},
	"simayi": {"name": "司马懿", "faction": "魏", "hp": 3, "skill": "guicai", "skill_name": "鬼才",
		"secondary": "fankui", "secondary_name": "反馈",
		"desc": "鬼才：判定牌生效前，你可打出一张手牌代替它。\n反馈：受到伤害后，你可获得伤害来源的一张手牌或装备。"},
	"daqiao": {"name": "大乔", "faction": "吴", "hp": 3, "skill": "guose", "skill_name": "国色", "female": true,
		"secondary": "liuli", "secondary_name": "流离",
		"desc": "国色：可将一张方块牌当乐不思蜀使用。\n流离：成为杀的目标时，可弃一张牌，将这张杀转给你攻击范围内的另一名合法角色。"},
}
const ART_PREVIEWS := [
	{"id": "xusheng", "name": "徐盛", "pack": "一将成名"},
	{"id": "yujin", "name": "于禁", "pack": "一将成名"},
	{"id": "ol_re_yujin", "name": "OL界于禁", "pack": "OL"},
	{"id": "ol_sb_jiangwei", "name": "OL谋姜维", "pack": "OL"},
]
const JX_RENWANG := "jx_renwang"
const JX_LION := "jx_zhaoyue"
const JX_RATTAN := "jx_tongyou"

const CARDS := {
	JX_RENWANG: {"name": "仁王金刚盾", "kind": "armor", "desc": "黑色【杀】以及红桃【杀】对你无效。"},
	JX_LION: {"name": "照月狮子盔", "kind": "armor", "desc": "你每次受到的伤害至多为1。失去装备区内此牌时回复1点体力并摸两张牌。"},
	JX_RATTAN: {"name": "桐油百韧甲", "kind": "armor", "desc": "【南蛮入侵】、【万箭齐发】和普通【杀】对你无效；受到火焰伤害+1；防止进入连环。"},
	"pc_taiping_yaoshu": {"name": "太平要术", "kind": "armor", "desc": "防止属性伤害；手牌上限增加场上当前势力数减一。失去装备区内的此牌后摸两张，若体力大于1则失去1点体力。"},
	"sha": {"name": "杀", "kind": "basic", "desc": "对攻击范围内的另一名角色使用。其须使用一张闪，否则受到 1 点伤害。通常每阶段限一次。"},
	"jiu": {"name": "酒", "kind": "basic", "desc": "出牌阶段限一次，对自己使用。本回合下一张使用的杀基础伤害 +1；自己濒死时也可使用，回复 1 点体力。"},
	"shan": {"name": "闪", "kind": "basic", "desc": "响应杀，抵消这次杀。"},
	"tao": {"name": "桃", "kind": "basic", "desc": "出牌阶段回复自己 1 点体力，或在濒死响应窗口救援一名角色。"},
	"wuzhong": {"name": "无中生有", "kind": "trick", "desc": "对自己使用，摸两张牌。可被无懈可击抵消。"},
	"shunshou": {"name": "顺手牵羊", "kind": "trick", "desc": "对距离为 1 且区域里有牌的一名其他角色使用，获得其一张牌。选择手牌区时随机获得。"},
	"jiedao": {"name": "借刀杀人", "kind": "trick", "desc": "令一名装备武器的其他角色对你指定的合法目标使用杀，否则将其装备区里的武器牌交给你。"},
	"huogong": {"name": "火攻", "kind": "trick", "desc": "令一名有手牌的角色展示一张手牌。你可弃置同花色的手牌，令其受到你造成的 1 点火焰伤害。"},
	"tiesuo": {"name": "铁索连环", "kind": "trick", "desc": "选择一至两名角色，分别横置或重置其武将牌。也可重铸：将此牌置入弃牌堆，然后摸一张牌。"},
	"guohe": {"name": "过河拆桥", "kind": "trick", "desc": "对一名区域内有牌的其他角色使用，弃置其一张牌。选择暗手牌区时随机弃置。"},
	"juedou": {"name": "决斗", "kind": "trick", "desc": "目标先出杀，双方交替打出杀；最先放弃的一方受到对方造成的 1 点伤害。"},
	"nanman": {"name": "南蛮入侵", "kind": "trick", "desc": "其他角色依次打出一张杀，否则各受到你造成的 1 点伤害。"},
	"wanjian": {"name": "万箭齐发", "kind": "trick", "desc": "其他角色依次打出一张闪，否则各受到你造成的 1 点伤害。"},
	"wugu": {"name": "五谷丰登", "kind": "trick", "desc": "亮出等同于存活角色数的牌。从你开始，各角色依次获得其中一张；剩余牌置入弃牌堆。"},
	"taoyuan": {"name": "桃园结义", "kind": "trick", "desc": "对所有角色使用。从你开始，已受伤的角色依次回复 1 点体力；对未受伤的角色无效。"},
	"lebu": {"name": "乐不思蜀", "kind": "delayed", "desc": "置于一名其他角色的判定区。同名牌不能重复放置；其判定阶段若判定结果不为红桃，则跳过出牌阶段。"},
	"bingliang": {"name": "兵粮寸断", "kind": "delayed", "desc": "置于距离 1 的一名其他角色的判定区。同名牌不能重复放置；其判定阶段若判定结果不为梅花，则跳过摸牌阶段。"},
	"shandian": {"name": "闪电", "kind": "delayed", "desc": "置于自己的判定区。黑桃 2～9 生效，受到 3 点无来源的雷电伤害；否则传给下一个可放置的角色。"},
	"wuxie": {"name": "无懈可击", "kind": "trick", "desc": "在普通锦囊生效前，或延时锦囊的判定牌翻开前，使当前效果在生效和失效间切换。"},
	"zhuge": {"name": "诸葛连弩", "kind": "weapon", "desc": "攻击范围 1。出牌阶段，你使用杀无次数限制。"},
	"qinggang": {"name": "青釭剑", "kind": "weapon", "desc": "攻击范围 2。你使用的杀无视目标防具。"},
	"bagua": {"name": "八卦阵", "kind": "armor", "desc": "需要使用闪时可判定：若为红色，视为使用一张闪。"},
	"cixiong": {"name": "雌雄双股剑", "kind": "weapon", "desc": "范围 2。杀指定异性后，可令其弃一张手牌，或令你摸一张牌。"},
	"qinglong": {"name": "青龙偃月刀", "kind": "weapon", "desc": "范围 3。杀被闪抵消时，可无距离及次数限制地对该目标再使用杀。"},
	"zhangba": {"name": "丈八蛇矛", "kind": "weapon", "desc": "范围 3。可将两张手牌当杀使用或打出。"},
	"guanshi": {"name": "贯石斧", "kind": "weapon", "desc": "范围 3。杀被闪抵消时，可弃两张其他牌，令该杀仍对目标生效。"},
	"fangtian": {"name": "方天画戟", "kind": "weapon", "desc": "范围 4。以最后的手牌使用杀时，可多指定至多两名目标。"},
	"qilin": {"name": "麒麟弓", "kind": "weapon", "desc": "范围 5。杀对其目标造成伤害时，可弃置其装备区的一匹坐骑。"},
	"hanbing": {"name": "寒冰剑", "kind": "weapon", "desc": "范围 2。杀即将造成伤害时，可防止伤害，改为依次弃置目标至多两张手牌或装备牌。"},
	"guding": {"name": "古锭刀", "kind": "weapon", "desc": "范围 2。你的杀即将对没有手牌的目标造成伤害时，伤害 +1。"},
	"zhuque": {"name": "朱雀羽扇", "kind": "weapon", "desc": "范围 4。使用普通杀时，可将本次使用改为火杀。"},
	"renwang": {"name": "仁王盾", "kind": "armor", "desc": "黑色的杀对你无效。"},
	"tengjia": {"name": "藤甲", "kind": "armor", "desc": "普通杀、南蛮入侵和万箭齐发对你无效；你受到的火焰伤害 +1。"},
	"baiyin": {"name": "白银狮子", "kind": "armor", "desc": "将你受到的大于 1 点的伤害改为 1；失去装备区里的白银狮子后回复 1 点体力。"},
	"chitu": {"name": "赤兔", "kind": "offensive_mount", "desc": "你计算与其他角色的距离 -1。"},
	"zixin": {"name": "紫骍", "kind": "offensive_mount", "desc": "你计算与其他角色的距离 -1。"},
	"dawan": {"name": "大宛", "kind": "offensive_mount", "desc": "你计算与其他角色的距离 -1。"},
	"jueying": {"name": "绝影", "kind": "defensive_mount", "desc": "其他角色计算与你的距离 +1。"},
	"dilu": {"name": "的卢", "kind": "defensive_mount", "desc": "其他角色计算与你的距离 +1。"},
	"zhuahuang": {"name": "爪黄飞电", "kind": "defensive_mount", "desc": "其他角色计算与你的距离 +1。"},
	"hualiu": {"name": "骅骝", "kind": "defensive_mount", "desc": "其他角色计算与你的距离 +1。"},
	"muniu": {"name": "木牛流马", "kind": "treasure", "desc": "出牌阶段限一次，扣置一张手牌为粮，可将木牛流马连同粮移给他人。持有者可使用或打出粮；木牛离开装备区时弃置其中的粮。"},
}
const ROLE_LABEL := {"zhu": "主公", "zhong": "忠臣", "fan": "反贼", "nei": "内奸", "": "暗置"}
const PHASE_LABEL := {
	"setup": "开局", "hero_setup":"开局准备", "native_reseat":"调整座次", "opening_hand": "开局换牌", "prepare": "准备", "judge": "判定", "draw": "摸牌",
	"play": "出牌", "discard": "弃牌", "end": "结束", "finished": "结算",
}
const SUITS := {"spade": "♠", "heart": "♥", "club": "♣", "diamond": "♦"}
const RANKS := ["", "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const DECK := preload("res://content/standard_subset.gd")

static func phase_caption(phase:String)->String:
	return str(PHASE_LABEL.get(phase,"行动中")) if not phase.is_empty() else ""

static func identity_heroes(with_pc_skills := false) -> Array:
	return HERO_ORDER + PC_SKILL_HEROES if with_pc_skills else HERO_ORDER.duplicate()


static func hero_skill_name(skill: String) -> String:
	for hero: Dictionary in HEROES.values():
		if hero.skill == skill:
			return hero.skill_name
		if hero.has("secondary") and hero.secondary == skill:
			return hero.secondary_name
	return skill


static func hero_is_female(id: String) -> bool:
	if Junwei.HEROES.has(id):
		return Junwei.HEROES[id].female
	if Buchen.HEROES.has(id):
		return Buchen.HEROES[id].female
	return HEROES.get(id, {}).get("female", false)


static func has_group_targets(card: String) -> bool:
	return card in ["wugu", "taoyuan"] or PC_AOE_RESPONSES.has(card) or card in Special.GROUP

static func identity_deck(ruleset: String) -> Array:
	if ruleset in Midautumn.RULESETS:
		return Midautumn.deck(ruleset)
	if ruleset == Lantern.RULESET:
		return identity_deck(PC_CARD_RULES) + Lantern.PRINTS
	if ruleset in Advanced.RULESETS:
		return identity_deck(PC_CARD_RULES) + ([] if ruleset == Advanced.SIEGE else Advanced.PRINTS[ruleset])
	if ruleset in Events.RULESETS:
		return Events.deck(ruleset, [] if Events.is_yuanshou(ruleset) else identity_deck(PC_CARD_RULES))
	if ruleset in Variants.RULESETS:
		return Variants.deck(identity_deck(PC_CARD_RULES), ruleset)
	match ruleset:
		Special.RULESET: return identity_deck(PC_CARD_RULES) + Special.PRACTICE_ADDITIONS
		Yongjian.RULESET: return identity_deck(PC_CARD_RULES) + Yongjian.PRACTICE_ADDITIONS
		PC_SKILLS_RULESET, PC_CARD_RULES, PC_PACKS_RULESET: return identity_deck(PC_MILITARY_RULESET)
		PC_MILITARY_RULESET: return identity_deck(PC_WINE_RULESET) + Military.COMPLEMENT
		PC_WINE_RULESET: return identity_deck(PC_ELEMENTAL_SHA_RULESET) + PC_WINE_DECK
		PC_ELEMENTAL_SHA_RULESET: return identity_deck(PC_CHAIN_RULESET) + PC_ELEMENTAL_SHA_DECK
		PC_CHAIN_RULESET: return identity_deck(PC_FIRE_ATTACK_RULESET) + PC_CHAIN_DECK
		PC_FIRE_ATTACK_RULESET: return identity_deck(PC_COLLATERAL_RULESET) + PC_FIRE_ATTACK_DECK
		PC_COLLATERAL_RULESET: return identity_deck(PC_SNATCH_RULESET) + PC_COLLATERAL_DECK
		PC_SNATCH_RULESET: return identity_deck(PC_LIGHTNING_RULESET) + PC_SNATCH_DECK
		PC_LIGHTNING_RULESET: return identity_deck(PC_SUPPLY_RULESET) + PC_LIGHTNING_DECK
		PC_SUPPLY_RULESET: return identity_deck(PC_DELAY_RULESET) + PC_SUPPLY_DECK
		PC_DELAY_RULESET: return DECK.SPECS + PC_AOE_DECK + PC_HARVEST_DECK + PC_TAOYUAN_DECK + PC_DELAY_DECK
		PC_TAOYUAN_RULESET: return DECK.SPECS + PC_AOE_DECK + PC_HARVEST_DECK + PC_TAOYUAN_DECK
		PC_HARVEST_RULESET: return DECK.SPECS + PC_AOE_DECK + PC_HARVEST_DECK
		PC_AOE_RULESET: return DECK.SPECS + PC_AOE_DECK
	return DECK.SPECS

static func is_card_lab(ruleset: String) -> bool:
	return (ruleset in [Yongjian.RULESET, Special.RULESET] or ruleset in Variants.RULESETS
		or ruleset in Events.RULESETS or ruleset in Advanced.RULESETS or ruleset in Midautumn.RULESETS or ruleset == Lantern.RULESET)

static func card_lab_mode(ruleset: String) -> String:
	if ruleset in Midautumn.RULESETS:
		return Midautumn.MODE
	if ruleset == Lantern.RULESET:
		return Lantern.MODE
	if Events.is_yuanshou(ruleset):
		return Events.YUANSHOU_MODE
	return Variants.HULAO_MODE if ruleset in [Variants.HULAO, Advanced.MYTH] else "identity"

static func has_delayed_zone(ruleset: String) -> bool:
	return ruleset == PC_DELAY_RULESET or has_qicai_range(ruleset)

static func has_qicai_range(ruleset: String) -> bool:
	return ruleset in [Special.RULESET, Yongjian.RULESET, PC_SUPPLY_RULESET, PC_LIGHTNING_RULESET, PC_SNATCH_RULESET,
		PC_COLLATERAL_RULESET, PC_FIRE_ATTACK_RULESET, PC_CHAIN_RULESET, PC_ELEMENTAL_SHA_RULESET, PC_WINE_RULESET, PC_MILITARY_RULESET, PC_SKILLS_RULESET, PC_CARD_RULES, PC_PACKS_RULESET]

static func has_zone_picker(ruleset: String) -> bool:
	return ruleset in [Special.RULESET, Yongjian.RULESET, PC_SNATCH_RULESET, PC_COLLATERAL_RULESET, PC_FIRE_ATTACK_RULESET, PC_CHAIN_RULESET, PC_ELEMENTAL_SHA_RULESET, PC_WINE_RULESET, PC_MILITARY_RULESET, PC_SKILLS_RULESET, PC_CARD_RULES, PC_PACKS_RULESET]

static func skill_description(hero: String, ruleset: String) -> String:
	if hero == "huangyueying" and has_qicai_range(ruleset):
		return "集智：使用普通锦囊时，可以摸一张牌。\n奇才：使用锦囊牌无距离限制。"
	return HEROES[hero].desc

static func definition(id: String) -> Dictionary:
	if id==Duel30Table.FLOOD:return {"name":"水淹七军","kind":"trick","desc":"对对手使用；其弃置装备区里的所有牌，或受到你造成的1点普通伤害。"}
	if Junwei.CARDS.has(id):
		return Junwei.CARDS[id]
	if Midautumn.CARDS.has(id):
		return Midautumn.CARDS[id]
	if Lantern.CARDS.has(id):
		return Lantern.CARDS[id]
	if Buchen.CARDS.has(id):
		return Buchen.CARDS[id]
	if Advanced.CARDS.has(id):
		return Advanced.CARDS[id]
	if Events.CARDS.has(id):
		return Events.CARDS[id]
	if Variants.CARDS.has(id):
		return Variants.CARDS[id]
	return CARDS.get(id, Yongjian.CARDS.get(id, Special.CARDS.get(id, Guozhan.CARDS.get(id, Shibei.CARDS.get(id, Relics.CARDS.get(id, Factions.CARDS.get(id, {})))))))

static func is_red(suit: String) -> bool:
	return suit == "heart" or suit == "diamond"

static func card_name(id: String, nature := "") -> String:
	if id == "sha" and SHA_NATURES.has(nature):
		return SHA_NATURES[nature]
	if id == "sha" and nature == "stab":
		return "刺杀"
	return String(definition(id).get("name", id))

static func card_description(id: String, nature := "") -> String:
	if id == "sha" and SHA_NATURES.has(nature):
		var damage := "火焰" if nature == "fire" else "雷电"
		return "对攻击范围内的另一名角色使用。其须使用闪，否则受到 1 点%s伤害。与普通杀共用出牌次数。" % damage
	if id == "sha" and nature == "stab":
		return "闪抵消后，若目标仍有手牌，须再弃置一张手牌，否则仍受到伤害。"
	return String(definition(id).get("desc", ""))

static func player_profile(seat: Dictionary) -> Dictionary:
	return seat.get("profile", HEROES.get(seat.get("hero", ""), {}))

static func player_name(seat: Dictionary) -> String:
	return player_profile(seat).get("name", seat.get("hero", ""))

static func player_is_female(seat: Dictionary) -> bool:
	return player_profile(seat).get("female", false)

static func player_skill_description(seat: Dictionary, ruleset: String) -> String:
	return String(seat.profile.get("desc", "")) if seat.has("profile") else skill_description(seat.hero, ruleset)

static func hero_name(id: String) -> String:
	return String(HEROES.get(id, {}).get("name", id))

