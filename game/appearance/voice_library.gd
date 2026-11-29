extends RefCounted
## Only the caller can opt into same-character skin audio. No UI theme or layout dependency.

const Portraits := preload("res://appearance/skin_library.gd")
const Catalog := preload("res://appearance/pc_skin_catalog.gd")
const Assets := preload("res://appearance/local_resources.gd")


static func skill(hero: String, cue: String, skin_id: String, linked: bool, sequence: int) -> AudioStream:
	var skin:=linked_skill(hero,cue,skin_id,linked,sequence)
	return skin # Native default spell takes are resolved by pc_hero_voice; no extension fallback.


static func linked_skill(hero: String, cue: String, skin_id: String, linked: bool, sequence: int) -> AudioStream:
	if linked:
		var list: Array = Portraits.lookup(hero,skin_id).get("voices",{}).get(cue,[])
		for offset in range(list.size()):
			var stream := Assets.get_local(list[posmod(sequence + offset, list.size())]) as AudioStream
			if stream != null:
				return stream
	return null


static func skill_id(hero: String) -> String:
	var row:=Catalog.Roster.profile(Catalog.canonical(hero))
	var keys:Array=row.get("skills",[])
	return str(keys[0]) if not keys.is_empty() else ""


static func death(hero: String, skin_id: String, linked: bool) -> AudioStream:
	if linked:
		var stream := Assets.get_local(Portraits.lookup(hero, skin_id).get("death", "")) as AudioStream
		if stream != null:
			return stream
	return null # Missing retail death takes must not select an unrelated extension recording.
