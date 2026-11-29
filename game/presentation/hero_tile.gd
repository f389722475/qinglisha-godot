extends Button
## Layout lives in hero_tile.tscn; role and equipment come only from the projected player view.

const C := preload("res://content/identity_catalog.gd")
const U := preload("res://presentation/ui_kit.gd")
const FACTIONS := {"魏": "wei", "蜀": "shu", "吴": "wu"}

@export var portraits: Dictionary[String, Texture2D] = {}
@export var faction_frames: Dictionary[String, Texture2D] = {}

@onready var _portrait: TextureRect = $Portrait
@onready var _frame: TextureRect = $FactionFrame
@onready var _label: Label = $Name
@onready var _health: VBoxContainer = $Health
@onready var _badge: TextureRect = $Identity
@onready var _count: Control = $CardCount
@onready var _number: Label = $CardCount/Number
@onready var _equipment: Label = $Equipment
@onready var _equipment_shade: TextureRect = $EquipmentShade
@onready var _dead_stamp: TextureRect = $DefeatStamp
@onready var _target_glow: TextureRect = $TargetGlow
@onready var _turn_glow: TextureRect = $TurnGlow
@onready var _turn_tag: Control = $TurnTag
@onready var _turn_caption: Label = $TurnTag/Caption


func choose_profile(hero: String, selected: bool) -> void:
	var data: Dictionary = C.HEROES[hero]
	_set_profile(portraits.get(hero), data.name, FACTIONS.get(data.faction, "unknow"))
	_show_health(data.hp, data.hp)
	_badge.hide()
	_count.hide()
	_show_gear(data.skill_name)
	tooltip_text = String(data.desc)
	_set_target(selected, true, false)
	_turn_glow.hide()


func preview_profile(data: Dictionary) -> void:
	var group := "ol" if data.pack == "OL" else "yjcm"
	_set_profile(U.asset(group + "/" + String(data.id) + ".jpg") as Texture2D, data.name, "unknow")
	_show_health(0, 0)
	_badge.hide()
	_count.hide()
	_show_gear(data.pack)
	_set_target(false, false, false)


func show_player(p: Dictionary, active: bool, selectable: bool, selected: bool, local: bool, phase: String) -> void:
	var data: Dictionary = C.HEROES[p.hero]
	var alive := bool(p.alive)
	var role := String(p.role)
	_set_profile(portraits.get(p.hero), data.name, FACTIONS.get(data.faction, "unknow"))
	(_portrait.material as ShaderMaterial).set_shader_parameter("defeated", not alive)
	_frame.self_modulate = Color.WHITE if alive else Color(0.53, 0.53, 0.53)
	_show_health(maxi(0, int(p.hp)), int(p.max_hp))
	_badge.texture = U.asset("shousha/game_figure_%s.png" % ("unknow" if role.is_empty() else role)) as Texture2D
	_badge.visible = true
	_badge.self_modulate = Color.WHITE if alive else Color(0.73, 0.73, 0.73)
	_count.visible = alive and not local
	_number.text = str(p.hand_count)
	var gear: Array[String] = []
	for slot in ["weapon", "armor"]:
		if not p[slot].is_empty():
			var kind := String(p[slot].type)
			var info := "  %d" % (1 if kind == "zhuge" else 2) if slot == "weapon" else ""
			gear.append(("⚔ " if slot == "weapon" else "◈ ") + C.card_name(kind) + info)
	_show_gear("\n".join(gear))
	_dead_stamp.visible = not alive
	if not alive:
		var stamp := U.asset("shousha/dead_%s.png" % role) as Texture2D
		if stamp == null:
			stamp = U.asset("shousha/dead_normal.png") as Texture2D
		_dead_stamp.texture = stamp
	_turn_glow.visible = active and alive
	_turn_tag.visible = active and alive and not local
	_turn_caption.text = "%s  思考中…" % phase
	tooltip_text = "%s  %s  体力 %s/%s\n%s：%s" % [
		data.faction, C.ROLE_LABEL.get(role, "暗置"), maxi(0, int(p.hp)), p.max_hp, data.skill_name, data.desc
	]
	_set_target(selected, selectable, true)


func _set_profile(texture: Texture2D, title: String, faction: String) -> void:
	_portrait.texture = texture
	_frame.texture = faction_frames.get(faction, faction_frames.get("unknow"))
	_label.text = "\n".join(title.split(""))
	_label.add_theme_font_size_override("font_size", 15 if title.length() > 3 else 17)


func _show_health(hp: int, capacity: int) -> void:
	U.clear(_health)
	var color := "green" if hp > 2 else ("yellow" if hp == 2 else "red")
	for i in range(capacity - 1, -1, -1):
		var pip := U.texture("shousha/game_blood_%s.png" % (color if i < hp else "gray"), Vector2(13, 15))
		_health.add_child(pip)


func _show_gear(text: String) -> void:
	_equipment.text = text
	_equipment.visible = not text.is_empty()
	_equipment_shade.visible = _equipment.visible


func _set_target(selected: bool, selectable: bool, in_match: bool) -> void:
	_target_glow.visible = selected or (in_match and selectable)
	_target_glow.self_modulate.a = 1.0 if selected else 0.58
	disabled = not selectable
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if selectable else Control.CURSOR_ARROW
