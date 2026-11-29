extends RefCounted
## PC 4.6.1.0 MediaPlayer.playCardSound: resolve the *effective* card at use/response.
## These are the spoken standard military cards. Peach has a recovery SFX, and an
## equipment trigger is not a spoken card name. Neither belongs in this lookup.
const C := preload("res://content/identity_catalog.gd")
const Supreme := preload("res://content/pc_native_1v1_table.gd")
const STEM := {
	"sha":"card_calls/card_1_", "shan":"played/card_2_", "shunshou":"snatch/card_4_",
	"guohe":"card_calls/card_5_", "wugu":"harvest/card_6_", "wuzhong":"card_calls/card_7_",
	"juedou":"card_calls/card_8_", "nanman":"aoe/card_9_", "wanjian":"aoe/card_10_",
	"shandian":"lightning/card_11_", "taoyuan":"taoyuan/card_12_", "wuxie":"response/card_13_",
	"jiedao":"collateral/card_14_", "lebu":"indulgence/card_15_", "jiu":"wine/card_82_",
	"huogong":"fire_attack/card_83_", "bingliang":"supply/card_84_", "tiesuo":"chain/card_85_",
}

const SANJUN_CALLS := {"ys_liangcao":11093,"ys_fenbing":11095,"ys_jianyu":11096}
const EXTRA:="res://assets/local/original_pc/demo_card_sounds/calls.json"
static var _extra:Dictionary
static var _scanned:=false
static func additional()->Dictionary:
	if not _scanned:
		_scanned=true
		if FileAccess.file_exists(EXTRA):
			var index=JSON.parse_string(FileAccess.get_file_as_string(EXTRA))
			if index is Dictionary:_extra=index.get("spells",{})
	return _extra

static func path(card:String, nature:String, speaker:Dictionary)->String:
	if card==Supreme.FLOOD:card="gz_shuiyan" # same printed spell 4001; the effect remains mode-specific
	if card=="ys_shengyan":card="gz_feast" # same 11094 card call
	var stem:=String(STEM.get(card,""))
	if SANJUN_CALLS.has(card):stem="sanjun_battle/card_%d_" % int(SANJUN_CALLS[card])
	if stem.is_empty():
		if not additional().has(card):return ""
		stem="demo_card_sounds/card_%d_"%int(_extra[card])
	if card=="sha" and nature in ["fire","thunder"]:
		stem="elemental_sha/card_1_%d_"%(6 if nature=="fire" else 7)
	var female:bool=speaker.get("avatar",{}).get("female",C.player_is_female(speaker))
	return "original_pc/%s%d.mp3"%[stem,2 if female else 1]
