extends RefCounted
## Ordinary PC equipped skill activation, not a card declaration, landing or judgment.
## GameAnimLogic.lua:848–850,1742–1756 / GameAnimEffect.lua:15,17,19,21,24–26,36–37,532–542.

const Army := preload("res://content/pc_military_identity.gd")
const Country := preload("res://content/country_catalog.gd")
const Spine := preload("res://appearance/pc_spine36.gd")
const SANJIAN := "gz_sanjian"
const BASE := "original_pc/equip_triggers/"
const ART := {
	"bagua": [16, Vector2i(200, 200), 17, 5],
	"cixiong": [24, Vector2i(300, 300), 18, 6],
	"zhangba": [27, Vector2i(250, 250), 18, 6],
	"fangtian": [29, Vector2i(200, 200), 27, 6],
	"tengjia_fire": ["88_0", Vector2i(170, 210), 18, 6],
	"tengjia_guard": ["88_1", Vector2i(150, 150), 18, 6],
	"baiyin": [89, Vector2i(230, 230), 18, 6],
	"guanshi": [28, Vector2i(230, 230), 18, 6],
	"qinglong": [26, Vector2i(260, 220), 18, 6],
	"qilin": [30, Vector2i(320, 220), 27, 6],
	"guding": [86, Vector2i(320, 320), 18, 6],
	"zhuque": [87, Vector2i(150, 150), 18, 6],
	"renwang": [200, Vector2i(230, 230), 24, 6],
	"hanbing": [201, Vector2i(110, 220), 18, 6],
}
const RATE := 25.0
const SOUND_BY_KEY := {"tengjia_fire": "88_1", "tengjia_guard": "88_0"}
static var _frames: Dictionary[String, SpriteFrames] = {}


static func accepts(view: Dictionary) -> bool:
	return (view.get("mode_id") == Army.EIGHT and not view.get("fast", false)
		and (not view.get("replay", false) or view.get("playing", false)))


static func event_key(event: Dictionary, seat_count: int, view := {}) -> String:
	if event.get("kind") != "skill":
		return ""
	var actor := int(event.get("actor", -1))
	var key := String(event.get("skill", ""))
	if key == "tengjia":
		var branch := String(event.get("native_equip_branch", ""))
		if branch not in ["guard", "fire"]:
			return ""
		key += "_" + branch
	if actor < 0 or actor >= seat_count or not ART.has(key):
		return ""
	# Old shared multi-target logs can name Fangtian for a different
	# source of extra targets. Do not play its equipment cue without it.
	if key == "fangtian" and not view.is_empty() \
			and view.players[actor].get("weapon", {}).get("type") != "fangtian":
		return ""
	return key


static func visual_key(event: Dictionary, view: Dictionary, seat_count: int, motion: String) -> String:
	if accepts(view):
		return event_key(event, seat_count, view)
	# The same equip declaration path uses the original Spine entry for spell 2050.
	# Keep this separate from the existing bitmap/audio map: equip/2050.mp3 is absent.
	if (view.get("mode_id") == Country.ID and Country.is_standard(view.get("country_ruleset", ""))
			and motion == "full" and not view.get("fast", false)
			and (not view.get("replay", false) or view.get("playing", false))
			and event.get("kind") == "skill" and event.get("skill") == SANJIAN
			and int(event.get("actor", -1)) in range(seat_count)):
		return SANJIAN
	return ""


static func follows_impact(event: Dictionary, view: Dictionary, seats: int) -> bool:
	return accepts(view) and event_key(event, seats, view) in ["baiyin", "renwang", "tengjia_fire", "tengjia_guard"]


static func cue(key: String) -> Node2D:
	if key != SANJIAN:
		return sprite(key)
	var rig := Spine.new()
	if not rig.open_effect(Spine.SANJIAN_EFFECT, "play", false):
		rig.free()
		return null
	return rig


static func play_cue(node: Node2D) -> void:
	if node is AnimatedSprite2D:
		node.play()
		return
	var rig := node as Spine
	var previous := [0.0]
	var tween := rig.create_tween()
	tween.tween_method(func(at: float) -> void:
		rig.advance(at - previous[0])
		previous[0] = at, 0.0, rig.duration, rig.duration)
	tween.tween_callback(rig.queue_free)


static func sound_path(key: String) -> String:
	return BASE + "%s.mp3" % str(SOUND_BY_KEY.get(key, ART[key][0]))


static func sprite(key: String) -> AnimatedSprite2D:
	if not _frames.has(key):
		var desc: Array = ART[key]
		var path := "res://assets/local/" + BASE + "%s.png" % str(desc[0])
		var sheet := load(path) as Texture2D if ResourceLoader.exists(path) else null
		if sheet == null:
			return null
		var extent := Vector2i(desc[1])
		var columns := int(desc[3])
		var strip := SpriteFrames.new()
		strip.set_animation_speed(&"default", RATE)
		strip.set_animation_loop(&"default", false)
		for i in int(desc[2]):
			var tile := AtlasTexture.new()
			tile.atlas = sheet
			tile.filter_clip = true
			@warning_ignore("integer_division")
			tile.region = Rect2(Vector2i(i % columns, i / columns) * extent, extent)
			strip.add_frame(&"default", tile)
		_frames[key] = strip
	var node := AnimatedSprite2D.new()
	node.sprite_frames = _frames[key]
	node.animation_finished.connect(node.queue_free, CONNECT_ONE_SHOT)
	return node
