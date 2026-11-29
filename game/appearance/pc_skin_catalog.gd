extends RefCounted
## UIChrSkinItem and DynamicSkinView use skinid/chrid, not extension display names.
## An official catalogue entry is not proof that its optional motion pack exists locally.
const ROOT:="res://assets/local/original_pc/qingli/"
const Roster:=preload("res://content/pc_hero_batch01.gd")
const ALIASES:={"caocao":15,"guanyu":2,"zhangfei":3,"zhaoyun":5,"huangyueying":7,"ganning":9,"simayi":16,"daqiao":13}
static var _data:Dictionary
static var _read:=false
static var _labels:Dictionary

static func data()->Dictionary:
	if not _read:
		_read=true
		var path:=ROOT+"skins.json"
		if FileAccess.file_exists(path):
			var v:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
			if v is Dictionary and v.get("format")==1:_data=v
	return _data

static func native_id(key:String)->int:
	if ALIASES.has(key):return ALIASES[key]
	if key.begins_with("pc_hero_") or key.begins_with("gz_"):
		var s:=key.get_slice("_",2) if key.begins_with("pc_hero_") else key.get_slice("_",1)
		if s.is_valid_int() and str(int(s))==s:return int(s)
	return 0

static func canonical(hero:String)->String:
	var n:=native_id(hero)
	return Roster.key(n) if n>0 else hero

static func hero_labels()->Dictionary:
	if _labels.is_empty():
		for key:String in data().get("heroes",{}):
			var id:=Roster.key(int(key))
			var p:=Roster.profile(id)
			if not p.is_empty():_labels[id]=str(p.name)+" · "+key
	return _labels

static func lookup(hero:String, skin:String)->Dictionary:
	if skin.is_empty() or not skin.is_valid_int() or str(int(skin))!=skin:return {}
	if skin not in data().get("heroes",{}).get(str(native_id(hero)),[]):return {}
	return _data.get("skins",{}).get(skin,{})

static func variants(hero:String,dynamic:=false)->Dictionary:
	var out:={}
	for skin:String in data().get("heroes",{}).get(str(native_id(hero)),[]):
		var r:Dictionary=_data.skins[skin]
		if (int(r.version)>0 if dynamic else not String(r.picture).is_empty()):
			out[skin]=str(r.name)+" · "+skin
	return out

static func motion_path(hero:String,skin:String)->String:
	var r:=lookup(hero,skin)
	if int(r.get("version",0))<=0:return ""
	var path:=ROOT+"motion/%s_%d/idle.res"%[skin,int(r.version)]
	return path if ResourceLoader.exists(path,"Resource") else ""

static func standard_pack_path(hero: String, skin: String) -> String:
	var cfg := lookup(hero, skin)
	var version := int(cfg.get("version", 0))
	if version <= 0: return ""
	var path := ROOT + "motion_packs/%s_%d.zip" % [skin, version]
	return path if FileAccess.file_exists(path) else ""

static func valid_static(hero:String, skin:String)->bool:
	return not String(lookup(hero,skin).get("picture","")).is_empty()
