extends RefCounted
## Resolve the native owner namespace, then an explicitly declared global namespace. No fuzzy filenames.
const Pins := preload("res://content/pc_hero_voice_pins.gd")
const Assets := preload("res://appearance/local_resources.gd")
# SoundCfg binds lines to the base skin and its moment, not the current
# Spine attachment. Each skin declares data; all use one resolver.
const TIMED_SKINS := {
	"81702": {
		"hero": "pc_hero_817", "folder": "shi_taishici",
		"spells": {1350: ["hanzhan", {0: [1, 2]}],
			1351: ["zhanlie", {1: [1], 2: [2, 3]}],
			1352: ["zhenfeng", {1: [1, 2], 2: [3, 4]}]},
	},
	"85102": {
		"hero": "pc_hero_851", "folder": "ze_rong",
		"spells": {1440: ["futu", {1: [1, 2], 2: [3, 4], 3: [5, 6], 4: [7, 8]}],
			1441: ["jingtu", {1: [1, 2], 2: [3, 4], 3: [5, 6]}],
			1442: ["jiebian", {0: [1, 2]}],
			1444: ["fozong", {1: [1, 2]}],
			1445: ["fozong", {2: [3, 4]}],
			1446: ["fozong", {3: [5, 6]}]},
	},
}

static func routes(hero: String, spell: int) -> Array:
	if not hero.begins_with("pc_hero_") or spell<=0:return []
	var token:=hero.trim_prefix("pc_hero_")
	if not token.is_valid_int() or str(int(token))!=token:return []
	var pair := "%s:%d"%[token,spell]
	return Pins.ROUTES.get(pair,Pins.ROUTES.get("0:%d"%spell,[]))

static func at_moment(hero: String, spell: int, play_time: int) -> Array:
	var all_takes := routes(hero,spell)
	if all_takes.is_empty():return []
	var pair := "%s:%d"%[hero.trim_prefix("pc_hero_"),spell]
	if not Pins.ROUTES.has(pair):pair = "0:%d"%spell
	var times: Dictionary = Pins.PLAY_TIMES.get(pair,{})
	return all_takes.filter(func(row: Array) -> bool:return int(times.get(row[0],0)) == play_time)

static func stream_for(rows: Array, sequence: int) -> AudioStream:
	for offset in range(rows.size()):
		var row: Array=rows[posmod(sequence+offset,rows.size())]
		var stream:=Assets.get_local("original_pc/hero_voices/"+String(row[0])) as AudioStream
		if stream!=null:return stream
	return null


static func timed_skin(hero: String, ev: Dictionary, skin: String, linked: bool) -> AudioStream:
	var profile: Dictionary = TIMED_SKINS.get(skin, {})
	if not linked or profile.is_empty() or profile.hero != hero:
		return null
	var cue: Array = profile.spells.get(int(ev.get("native_spell_id", -1)), [])
	if cue.is_empty(): return null
	var takes: Array = cue[1].get(int(ev.get("native_sound_time", 0)), [])
	for offset in takes.size():
		var take: int = takes[posmod(int(ev.seq) + offset, takes.size())]
		var stream := Assets.get_local("original_pc/%s/voice/SKILL_%s_%s_%d.mp3" %
			[profile.folder, skin, cue[0], take]) as AudioStream
		if stream != null: return stream
	return null

## MediaPlayer.spellSoundPlay: a normal, undisguised #822 reaches playSkillSound
## with soundId=0 (all base takes), not playSkillSoundAtPlayTime(0/1/2).
static func for_event(hero:String, ev:Dictionary)->Array:
	var spell:=int(ev.get("native_spell_id",-1))
	if hero=="pc_hero_117" and spell==822 and ev.get("native_sound_default_pool",false) and not ev.has("native_sound_time"):
		return routes(hero,spell)
	return at_moment(hero,spell,int(ev.get("native_sound_time",0)))
