extends RefCounted
## A source-ID lookup only. Static skin selection remains in the skin service.

const Assets := preload("res://appearance/local_resources.gd")
const SkinLibrary := preload("res://appearance/skin_library.gd")
const Prefs := preload("res://application/client_preferences.gd")
const ROOT := "original_pc/country/"
const STANDARD_ROOT := "original_pc/country_standard/"
const WEI_ROOT := "original_pc/country_wei/"
const WEI_COMPLETE_ROOT := "original_pc/country_wei_completion/"
const SHU_ROOT := "original_pc/country_shu/"
const WU_ROOT := "original_pc/country_wu/"
const QUN_ROOT := "original_pc/country_qun/"
const Practice := preload("res://content/pc_country_practice.gd")
const CARD_SHEET := "res://assets/local/original_pc/country/country_card_atlas.gd"
const CARDS := {
	"gz_yiyi": 2020,
	"gz_yuanjiao": 2021,
	"gz_zhibi": 2022,
	"gz_wuxie": 13,
	"gz_sanjian": 2050,
	"gz_wuliu": 2051,
	"gz_xietianzi": 12127,
	"gz_diaohu": 12092,
	"gz_huoshao": 1149,
	"gz_luli": 11245,
	"gz_feast": 11094,
	"gz_shuiyan": 4001,
	"gz_mingguang": 4003,
	"gz_huxin": 11180,
	"gz_qinglong": 26,
	"gz_fangtian": 1407,
	"gz_yuxi": 11200,
	"gz_jingfan": 1150,
	"gz_feilong": 12153,
	"gz_taiping": 12052,
	"pc_taiping_yaoshu": 12052,
	"gz_muniu": 700,
	"gz_pearl": 11179,
	"gz_liulong": 1495,
	"gz_haolingtianxia": 12088,
	"gz_kefuzhongyuan": 12089,
	"gz_guguoanbang": 12090,
	"gz_wenheluanwu": 12091,
	"gz_jun_liulong": 1495,
	"gz_jun_feilong": 12153,
	"gz_jun_dinglan": 11179,
	"gz_jun_zhenchao": 12167,
	"gz_jun_chushibiao": 12168,
	"gz_jun_panlong": 12169,
	"ae_mengjun": 12155,
	"ae_bawang": 12170,
}
const RANGE := {"gz_sanjian": 3, "gz_wuliu": 2, "gz_qinglong": 3, "gz_fangtian": 4,
	"gz_feilong": 2, "gz_jun_feilong": 2, "gz_jun_panlong": 2, "ae_bawang": 2}
const PORTRAITS := {
	"caocao": 15,
	"simayi": 16,
	"guanyu": 2,
	"zhangfei": 3,
	"zhaoyun": 5,
	"huangyueying": 7,
	"ganning": 9,
	"daqiao": 13,
	"sunquan": 8,
	"zhouyu": 12,
	"lvbu": 23,
	"diaochan": 24,
	"xiahou_dun": 17,
	"zhenji": 21,
	"zhangliao": 18,
	"gz_jun_caocao": 32151,
	"gz_jun_liubei": 32152,
	"gz_jun_sunquan": 32153,
	"gz_jun_yuanshao": 32154,
	"gz_jun_caopi": 32155,
	"gz_jun_liushan": 32156,
	"gz_jun_sunce": 32157,
	"gz_jun_dongzhuo": 32158,
}


static func texture(name: String) -> Texture2D:
	return Assets.get_local(ROOT + name + ".png") as Texture2D


static func face(hero: String) -> Texture2D:
	if hero.is_empty():
		return Assets.get_local("original_pc/player/portrait_default.png") as Texture2D
	var choice: String = Prefs.live().skin_for(hero)
	if not choice.is_empty():
		var skin := SkinLibrary.lookup(hero, choice)
		var image := Assets.get_local(String(skin.get("picture", ""))) as Texture2D
		if image != null:
			return image
	var path := _native_face_path(hero)
	if not path.is_empty():
		var original := Assets.get_local(path) as Texture2D
		if original != null:
			return original
	return SkinLibrary.portrait(hero, choice)


static func preview_paths(heroes: Array) -> PackedStringArray:
	var paths := PackedStringArray()
	for hero: String in heroes:
		var path := _native_face_path(hero)
		if not path.is_empty():
			paths.append(Assets.path_for(path))
	return paths


static func _native_face_path(hero: String) -> String:
	if Practice.Qun.HEROES.has(hero):
		return QUN_ROOT + "portrait_%d.png" % int(Practice.Qun.HEROES[hero].avatar)
	if Practice.Wu.HEROES.has(hero):
		return WU_ROOT + "portrait_%d.png" % int(Practice.Wu.HEROES[hero].avatar)
	if Practice.Shu.HEROES.has(hero):
		return SHU_ROOT + "portrait_%d.png" % int(Practice.Shu.HEROES[hero].avatar)
	if Practice.WeiLegacy.HEROES.has(hero):
		return WEI_COMPLETE_ROOT + "portrait_%d.png" % int(Practice.WeiLegacy.HEROES[hero].avatar)
	if Practice.Wei.HEROES.has(hero):
		return WEI_ROOT + "portrait_%d.png" % int(Practice.Wei.HEROES[hero].avatar)
	if Practice.HEROES.has(hero):
		var avatar := int(Practice.HEROES[hero].avatar)
		var original_root := ROOT if PORTRAITS.values().has(avatar) else STANDARD_ROOT
		return original_root + "portrait_%d.png" % avatar
	if PORTRAITS.has(hero):
		return ROOT + "portrait_%d.png" % int(PORTRAITS[hero])
	return ""


static func mark(key: String) -> Texture2D:
	var icon := String({"gz_vanguard": "gz_ic_xianqu", "gz_fish": "gz_ic_yinyangyu",
		"gz_bond": "gz_ic_zhulianbihe"}.get(key, ""))
	return Assets.get_local(STANDARD_ROOT + icon + ".png") as Texture2D if not icon.is_empty() else null


static func mark_button(lit: bool) -> Texture2D:
	return Assets.get_local(STANDARD_ROOT + ("gz_btn_biaoji01.png" if lit else "gz_btn_biaoji00.png")) as Texture2D
