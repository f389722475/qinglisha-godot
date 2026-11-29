extends Button
## Official PC skin selection / motion only, no gameplay or button chrome.
const C := preload("res://content/identity_catalog.gd")
const U := preload("res://presentation/original_pc/layout.gd")
const Assets := preload("res://appearance/local_resources.gd")
const Portraits := preload("res://appearance/skin_library.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Motion := preload("res://appearance/motion_library.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const MotionPlayer := preload("res://presentation/dynamic_portrait.gd")
const NativeSkin := preload("res://presentation/original_pc/table/standard_skin_portrait.gd")
const PCSkins := preload("res://appearance/pc_skin_catalog.gd")
const CAMPS := {"魏": "wei", "蜀": "shu", "吴": "wu", "群": "qun", "神": "shen", "魔": "mo"}
const NativeSkillText := preload("res://content/pc_hero_skill_text.gd")

@export var portrait_overrides: Dictionary[String, Texture2D] = {}
@export var frame_overrides: Dictionary[String, Texture2D] = {}

@onready var _portrait: TextureRect = $Portrait

var _hero_id := ""
var _motion: Control
var _motion_id := ""
var _motion_faction := ""
var _motion_attempted := false
var _motion_onscreen := false
var _motion_ticket := 0

func _ready()->void:
	Prefs.live().skin_changed.connect(_on_skin_changed)


func _on_skin_changed(hero: String) -> void:
	if hero == _hero_id:
		_update_portrait()


func _update_portrait() -> void:
	var id: String = Prefs.live().skin_for(_hero_id)
	var texture := Portraits.portrait(_hero_id, id)
	_portrait.texture = portrait_overrides.get(_hero_id, texture) as Texture2D \
		if id.is_empty() or not texture else texture


func settlement_art() -> Dictionary:
	var picture := _portrait.texture
	var skin_id: String = Prefs.live().skin_for(_hero_id)
	var chosen := Portraits.lookup(_hero_id, skin_id)
	var path := Assets.path_for(chosen.get("picture", ""))
	# A selected, installed static illustration is a better result image
	# than stretching the small retail board thumbnail. Never grab a frame
	# from the skin animator or misidentify the catalogue's fallback.
	var use_full := picture != null and not path.is_empty() and picture.resource_path == path \
		and picture.get_width() >= 300 and picture.get_height() >= 400
	return {"face": picture, "full": picture if use_full else null}


func display_dynamic(variant: String, onscreen: bool) -> void:
	_motion_onscreen = onscreen
	if variant != _motion_id:
		_motion_id = variant
		_motion_attempted = false
		_motion_ticket += 1
		if _motion != null:
			_portrait.remove_child(_motion)
			_motion.queue_free()
			_motion = null
	if onscreen and not _motion_id.is_empty() and not _motion_attempted:
		_motion_attempted = true
		var path := Motion.clip_path(_hero_id, _motion_id)
		if not path.is_empty():
			Loads.live().prepare(PackedStringArray([path]), _finish_motion.bind(path, _motion_ticket))
		elif not PCSkins.standard_pack_path(_hero_id, _motion_id).is_empty():
			_finish_standard_motion.call_deferred(_motion_ticket)
	_sync_motion_visibility()


func _finish_motion(art: Dictionary, path: String, ticket: int) -> void:
	if ticket != _motion_ticket or not is_inside_tree():
		return
	if not _motion_onscreen:
		_motion_attempted = false
		return
	var clip := Motion.as_clip(art.get(path), _hero_id, _motion_id)
	if clip != null:
		var player := MotionPlayer.new()
		_motion = player
		_motion.name = "DynamicPortrait"
		U.fit(_motion, _portrait)
		player.set_motion(clip)
		_sync_motion_visibility()

func _finish_standard_motion(ticket: int) -> void:
	if ticket != _motion_ticket or not is_inside_tree(): return
	if not _motion_onscreen:
		_motion_attempted = false
		return
	var player := NativeSkin.new()
	if not player.build(_hero_id, _motion_id, _motion_faction):
		player.free()
		return
	_motion = player
	player.name = "DynamicPortrait"
	_portrait.add_child(player)
	player.position = Vector2(2, 13) # Native dynamic face, not static 138x253 bounds.
	player.size = NativeSkin.EXTENT
	player.playback_failed.connect(_sync_motion_visibility)
	_sync_motion_visibility()


func _sync_motion_visibility() -> void:
	var live := _motion_onscreen and _motion != null
	if _motion is NativeSkin and _motion.failed:
		live = false
	if _motion != null:
		_motion.visible = live
	_portrait.self_modulate.a = 0.0 if live else 1.0
