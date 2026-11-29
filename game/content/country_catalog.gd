extends RefCounted
## Supported local configurations, not an online general-offer table.

const C := preload("res://content/identity_catalog.gd")
const Practice := preload("res://content/pc_country_practice.gd")
const ID := C.Guozhan.ID
const CLASSIC := C.Guozhan.RULESET
const STANDARD := Practice.RULESET
const FIERCE := Practice.FIERCE_RULESET
const WEI := Practice.WEI_RULESET
const WEI_COMPLETE := Practice.WEI_COMPLETE_RULESET
const SHU := Practice.SHU_RULESET
const WU := Practice.WU_RULESET
const QUN := Practice.QUN_RULESET
const JUNWEI := C.Junwei.RULESET
const OPTIONS := {
	CLASSIC: "经典国战",
	QUN: "国战标准演练 · 60 将完整",
	WU: "国战标准演练 · 吴将完整",
	SHU: "国战标准演练 · 蜀将完整",
	WEI_COMPLETE: "国战标准演练 · 魏将完整",
	WEI: "国战标准演练 · 魏将扩编",
	FIERCE: "国战标准演练 · 鏖战",
	STANDARD: "国战标准演练（旧规则）",
	C.Shibei.RULESET: "国战势备",
	C.Relics.RULESET: "国战势备 · 宝物",
	C.Factions.RULESET: "国战势力锦囊",
	C.Buchen.RULESET: "国战不臣篇",
	JUNWEI: "国战君威",
}
const RECORD_NAMES := {
	CLASSIC: "last-guozhan-classic-v1.json",
	STANDARD: "last-guozhan-standard-practice-v1.json",
	FIERCE: "last-guozhan-standard-practice-v2.json",
	WEI: "last-guozhan-standard-practice-v3.json",
	WEI_COMPLETE: "last-guozhan-standard-practice-v4.json",
	SHU: "last-guozhan-standard-practice-v5.json",
	WU: "last-guozhan-standard-practice-v6.json",
	QUN: "last-guozhan-standard-practice-v7.json",
	C.Shibei.RULESET: "last-guozhan-shibei-v1.json",
	C.Relics.RULESET: "last-guozhan-shibei-relics-v1.json",
	C.Factions.RULESET: "last-guozhan-factions-v1.json",
	C.Buchen.RULESET: "last-guozhan-buchen-v1.json",
	JUNWEI: "last-guozhan-junwei-v2.json",
}


static func pairs(ruleset: String) -> Array:
	match ruleset:
		JUNWEI: return C.Junwei.PAIRS
		C.Buchen.RULESET: return C.Buchen.PAIRS
		C.Factions.RULESET: return C.Factions.PAIRS
		CLASSIC, C.Shibei.RULESET, C.Relics.RULESET: return C.Guozhan.PAIRS
	return []


static func is_standard(ruleset: String) -> bool:
	return ruleset in Practice.RULESETS


static func seat_count(ruleset: String) -> int:
	if is_standard(ruleset):
		return Practice.SEATS
	return C.Junwei.SEATS if ruleset == JUNWEI else 4


static func deck(ruleset: String) -> Array:
	match ruleset:
		CLASSIC, STANDARD, FIERCE, WEI, WEI_COMPLETE, SHU, WU, QUN: return C.Guozhan.DECK
		C.Shibei.RULESET: return C.Shibei.DECK
		C.Relics.RULESET: return C.Relics.deck()
		C.Factions.RULESET: return C.Factions.deck()
		C.Buchen.RULESET, JUNWEI: return C.Buchen.DECK
	return []


static func can_reverse(ruleset: String) -> bool:
	# The current six-seat kernel accepts only the authored main candidates.
	return ruleset != JUNWEI


static func name_for(hero: String) -> String:
	if hero.is_empty():
		return "未明置"
	for roster: Dictionary in [Practice.HEROES, Practice.Wei.HEROES, Practice.WeiLegacy.HEROES, Practice.Shu.HEROES, Practice.Wu.HEROES, Practice.Qun.HEROES, C.Junwei.HEROES, C.Buchen.HEROES, C.Factions.HEROES, C.HEROES]:
		if roster.has(hero):
			return String(roster[hero].name)
	return "未知武将"


static func camp_key(role: String) -> String:
	if C.Guozhan.CAMP_LABELS.has(role):
		return role
	return "ye" if role.begins_with("wild_") and role.trim_prefix("wild_").is_valid_int() else "unknow"


static func camp_label(role: String) -> String:
	match camp_key(role):
		"ye": return "野心家"
		"unknow": return "暗置"
	return C.Guozhan.CAMP_LABELS[role]
