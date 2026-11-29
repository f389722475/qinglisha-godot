extends RefCounted
## The selected official skin ID must own the versioned, locally cooked PC motion.

const Clip := preload("res://appearance/motion_clip.gd")
const PC := preload("res://appearance/pc_skin_catalog.gd")
const Forms := preload("res://appearance/pc_skill_portraits.gd")


static func clip_path(hero: String, variant: String) -> String:
	return PC.motion_path(hero,variant)


static func available(hero: String, variant: String) -> bool:
	return not clip_path(hero, variant).is_empty()

static func can_present(hero: String, variant: String) -> bool:
	return not variant.is_empty() and (Forms.motion_for(PC.canonical(hero), variant) != null
		or available(hero, variant) or not PC.standard_pack_path(hero, variant).is_empty())


static func as_clip(asset: Resource, hero: String, variant: String) -> Clip:
	var clip := asset as Clip
	var info:=PC.lookup(hero,variant)
	return clip if clip!=null and clip.variant==variant and clip.hero==str(int(info.get("hero",0))) and not clip.tracks.is_empty() else null
