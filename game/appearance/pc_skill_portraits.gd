extends RefCounted
## skin.lua motionMode (83501/83502/91401) and PlayerView:13938–13974.
## An in-match form is not a different selected skin and is never saved to preferences.
const Assets := preload("res://appearance/local_resources.gd")
const WeiRig := preload("res://appearance/pc_weiyan_motion.gd")
const TaiRig := preload("res://appearance/pc_taishici_motion.gd")
const ZeRig := preload("res://appearance/pc_zerong_motion.gd")
const SKINS := "original_pc/qingli/skin/"
const WEIYAN := "pc_hero_835"
const ZHOUYU := "pc_hero_914"
const TAISHICI := "pc_hero_817"
const ZERONG := "pc_hero_851"
const ZHUJI := "pc_hero_890"
const CONCURRENT := {WEIYAN: WeiRig, TAISHICI: TaiRig, ZERONG: ZeRig}


static func state(hero: String, view: Dictionary) -> int:
	match hero:
		WEIYAN:
			return int({"success": 1, "failed": 2}.get(view.get("zhongao", {}).get("status", ""), 0))
		ZHOUYU:
			return int(view.get("zhouyu_limited", 0) > 0)
		TAISHICI:
			return int(view.get("zhenfeng", {}).get("form", 0))
		ZERONG:
			return int(view.get("stupa_face", 0))
		ZHUJI:
			# skin.lua:89001 motionMode reads field [6], not the mission result [1].
			var form: Variant = view.get("pc_huanshi_form")
			return 1 if form is int and form == 1 else 0
	return 0


static func skin(hero: String, selected: String) -> String:
	if not selected.is_empty(): return selected
	match hero:
		WEIYAN: return "83501"
		ZHOUYU: return "91401"
		TAISHICI: return "81701"
		ZERONG: return "85101"
		ZHUJI: return "89001"
	return ""


static func portrait(hero: String, selected: String, form: int) -> Texture2D:
	var id := skin(hero, selected)
	if not ((hero == WEIYAN and id in ["83501", "83502"] and form in [1, 2])
			or (hero == ZHOUYU and id == "91401" and form == 1)
			or (hero == TAISHICI and id in ["81701", "81702"] and form >= 1 and form <= 4)
			or (hero == ZERONG and id == "85101" and form in [1, 2, 3])
			or (hero == ZHUJI and id == "89001" and form == 1)):
		return null
	return Assets.get_local(SKINS + "%s#%d.png" % [id, form]) as Texture2D


static func display_name(hero: String, ordinary: String, view: Dictionary) -> String:
	# HuanShi_1571.getNameByChrId: installed chrCfg[890] reaches the replacement
	# both with and without true names; a missing character definition is a distinct fallback.
	if hero == ZHUJI and view.get("pc_huanshi_name") == "施绩":
		return "施绩"
	return ordinary


static func motion_for(hero: String, selected: String) -> GDScript:
	var profile: GDScript = CONCURRENT.get(hero)
	if profile != null and selected == profile.SKIN and profile.presentable():
		return profile
	return null


static func local_attack_skins() -> Dictionary[String, String]:
	var choices: Dictionary[String, String] = {}
	for hero: String in CONCURRENT:
		var profile: GDScript = CONCURRENT[hero]
		if profile.presentable():
			choices[hero] = profile.SKIN
	return choices
