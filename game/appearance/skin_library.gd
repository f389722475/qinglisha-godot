extends RefCounted
## Static official-PC skins only. Portrait selection does not change chrome, motion or rules.

const C := preload("res://content/identity_catalog.gd")
const PC := preload("res://appearance/pc_skin_catalog.gd")
const Faces := preload("res://appearance/pc_general_faces.gd")
const Assets := preload("res://appearance/local_resources.gd")



static func variants(hero: String) -> PackedStringArray:
	return PackedStringArray(PC.variants(hero).keys())


static func lookup(hero: String, skin_id: String) -> Dictionary:
	return PC.lookup(hero,skin_id)


static func portrait(hero: String, skin_id: String) -> Texture2D:
	var path:=portrait_path(hero,skin_id)
	return load(path) as Texture2D if not path.is_empty() else null


static func portrait_path(hero: String, skin_id: String) -> String:
	# A loading hint only. portrait() still handles unreadable files and fallbacks.
	var id:=PC.native_id(hero)
	for relative: String in [lookup(hero, skin_id).get("picture", ""), Faces.relative(id) if id>0 else "",
		"original_pc/player/portrait_%d.png"%id if id>0 else "",C.PC_SKILL_PORTRAITS.get(hero,"")]:
		var path := Assets.path_for(relative)
		if not path.is_empty() and ResourceLoader.exists(path):
			return path
	return ""
