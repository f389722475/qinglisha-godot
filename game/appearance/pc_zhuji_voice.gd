extends RefCounted
## Exact retail SoundCfg owner 890 (L19201–19220, L37120/37480).
## #1 is a rule-driven form, not an optional selected skin or voice pack.

const Assets := preload("res://appearance/local_resources.gd")
const ROOT := "original_pc/zhuji_voice/"
const HERO := "pc_hero_890"
const FORM_FIELD := "native_voice_form"
const SPELLS := [1570, 1571, 1572]
const STEMS := {1570: "jiezhu", 1571: "huanshi", 1572: "jianlv"}
const TAKES := {
	0: {1570: {1: [1], 2: [2]}, 1571: {1: [1], 2: [2], 3: [3]}},
	1: {1570: {1: [3], 2: [4]}, 1571: {1: [1], 2: [2], 3: [3]},
		1572: {1: [1, 2], 2: [3]}},
}


static func claims(hero: String, event: Dictionary) -> bool:
	# Historic replies had no event-time form. Preserve their old voice path
	# rather than retroactively reading the last (possibly changed) seat state.
	return (hero == HERO and event.has(FORM_FIELD) and (event.kind == "death"
		or (event.kind == "skill" and int(event.get("native_spell_id", -1)) in SPELLS)))


static func stream(event: Dictionary) -> AudioStream:
	var form: Variant = event.get(FORM_FIELD, null)
	if not form is int or form not in [0, 1]:
		return null
	if event.kind == "death":
		return Assets.get_local(ROOT + ("dieskin_89001#1.mp3" if form == 1 else "dieskin_89001.mp3")) as AudioStream
	var moment: Variant = event.get("native_sound_time", null)
	if not moment is int or event.get("native_voice_unmapped", false):
		return null
	var sp := int(event.get("native_spell_id", -1))
	var takes: Array = TAKES[form].get(sp, {}).get(moment, [])
	if takes.is_empty():
		return null # Normalized mission success 201 is NOT a moment 3.
	var at := posmod(int(event.get("seq", 0)), takes.size())
	var key := "SKILL_89001_%s_%d.mp3" % [STEMS[sp], takes[at]]
	return Assets.get_local(ROOT + key) as AudioStream
