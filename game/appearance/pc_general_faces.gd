extends RefCounted
## One artwork resolver for native general cards and battle seats. Art aliases never change a rules ID.
const Supreme := preload("res://content/pc_native_1v1_profiles.gd")
const Faces := preload("res://content/pc_avatar_card_faces.gd")

static func art_id(hero:int)->int:
	return int(Supreme.AVATARS.get(hero,Faces.REDIRECT.get(hero,hero)))

static func relative(hero:int)->String:
	var art:=art_id(hero)
	if Faces.EXTRA.has(art):return "original_pc/avatar_cards/"+String(Faces.EXTRA[art])
	return "original_pc/native_roster/portrait_%d.png"%art
