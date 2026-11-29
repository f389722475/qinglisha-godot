extends Control
## Ordinary single-general opponent panel. Receives a viewer-filtered seat,
## and independent art from its host. Never decides who can see an identity.

const HulaoRoles := preload("res://presentation/original_pc/hud/hulao_roles.gd")
const DESIGN_SIZE := Vector2(193, 271)
const ShieldBadge := preload("res://presentation/original_pc/hit/shield_badge.gd")
const NUM_GREEN := preload("res://assets/local/original_pc/shield/blood_green.fnt")
const NUM_RED := preload("res://assets/local/original_pc/shield/blood_red.fnt")
const NUM_YELLOW := preload("res://assets/local/original_pc/shield/blood_yellow.fnt")
const NAME_SIZE := 24
const NAME_STEP := 19
# The visible faction characters in chara_face_frame_* share this x-axis
# in FrameOrigin coordinates; the backing's translucent bounds do not.
const FACTION_NAME_X := 18.0
const HP_STEP := 19
const MAX_PIPS := 5
const COUNT_SIZE := 32
const COUNT_ADVANCE := 23
const COUNT_KERNING := -3
const COUNT_LINE_HEIGHT := 32
const COUNT_ASCENT := 26

const FRAMES := {
	"": preload("res://assets/local/original_pc/player/chara_face_frame_unknow.png"),
	"wei": preload("res://assets/local/original_pc/player/chara_face_frame_wei.png"),
	"shu": preload("res://assets/local/original_pc/player/chara_face_frame_shu.png"),
	"wu": preload("res://assets/local/original_pc/player/chara_face_frame_wu.png"),
	"qun": preload("res://assets/local/original_pc/player/chara_face_frame_qun.png"),
	"shen": preload("res://assets/local/original_pc/player/chara_face_frame_shen.png"),
	"mo": preload("res://assets/local/original_pc/player/chara_face_frame_mo.png"),
}
const ROLES := {
	"": preload("res://assets/local/original_pc/player/game_figure_unknow.png"),
	"zhu": preload("res://assets/local/original_pc/player/game_figure_zhu.png"),
	"zhong": preload("res://assets/local/original_pc/player/game_figure_zhong.png"),
	"fan": preload("res://assets/local/original_pc/player/game_figure_fan.png"),
	"nei": preload("res://assets/local/original_pc/player/game_figure_nei.png"),
}
const DEATHS := {
	"zhu": preload("res://assets/local/original_pc/player/dead_zhu.png"),
	"zhong": preload("res://assets/local/original_pc/player/dead_zhong.png"),
	"fan": preload("res://assets/local/original_pc/player/dead_fan.png"),
	"nei": preload("res://assets/local/original_pc/player/dead_nei.png"),
}
const EMPTY_PIP := preload("res://assets/local/original_pc/player/game_blood_gray.png")
const GREEN_PIP := preload("res://assets/local/original_pc/player/game_blood_green.png")
const YELLOW_PIP := preload("res://assets/local/original_pc/player/game_blood_yellow.png")
const RED_PIP := preload("res://assets/local/original_pc/player/game_blood_red.png")
const DEFAULT_PORTRAIT := preload("res://assets/local/original_pc/player/portrait_default.png")
const NAME_FONT := preload("res://assets/local/original_pc/player/wenq.ttf")
const COUNT_FONT := preload("res://assets/local/original_pc/player/cardleft.fnt")

@onready var _base: Node2D = $FrameOrigin
@onready var _frame: Sprite2D = $FrameOrigin/FactionFrame
@onready var _portrait: Sprite2D = $FrameOrigin/Portrait
@onready var _name_background: NinePatchRect = $FrameOrigin/NameBackground
@onready var _name_text: Node2D = $FrameOrigin/Name
@onready var _hp_bar: Node2D = $FrameOrigin/Health
@onready var _hand_badge: Sprite2D = $FrameOrigin/HandBadge
@onready var _hand_text: Node2D = $FrameOrigin/HandBadge/Number
@onready var _stamp: Sprite2D = $FrameOrigin/DeathStamp
var _death_pending := false
var _seat_alive := true
@onready var _role: Sprite2D = $FrameOrigin/Role

var _name_labels: Array[Label] = []
var _hp_slots: Array[Sprite2D] = []
var _hp_fills: Array[Sprite2D] = []
var _count_font := FontVariation.new()
var _count_text := ""
var _shield_badge: ShieldBadge
var _hp_numbers := Node2D.new()
var _hp_number_font := FontVariation.new()
var _paint_hp := 0
var _paint_cap := 1
const COMPACT_PIP := Vector2(0, -78)
const COMPACT_SHIELD := Vector2(10, -100)
const COMPACT_NUMBER_SIZE := 28
const COMPACT_NUMBER_TOP := -55.0
const COMPACT_NUMBER_STEP := 17.0


## Cocos UIHpBar mounts its effect at the center of the depleted gray slot.
## Return this in FrameOrigin coordinates, even when a defeated seat hides HP.
func health_pip_center(index: int) -> Vector2:
	if uses_numeric_health():
		return _hp_bar.position + COMPACT_PIP + EMPTY_PIP.get_size() * 0.5
	var slot := _hp_slots[index]
	return _hp_bar.position + slot.position + EMPTY_PIP.get_size() * slot.scale * 0.5


func _ready() -> void:
	_count_font.base_font = COUNT_FONT
	_count_font.spacing_glyph = COUNT_KERNING
	_hand_text.draw.connect(_draw_count)
	_ensure_name_slots(3)
	_ensure_hp_slots(MAX_PIPS)
	_hp_numbers.name = "NumericHealth"
	_hp_numbers.hide()
	_hp_numbers.draw.connect(_draw_numeric_hp)
	_hp_bar.add_child(_hp_numbers)
	_hp_number_font.spacing_glyph = -10
	hide()


func _ensure_name_slots(count: int) -> void:
	for i in range(_name_labels.size(), count):
		var glyph := Label.new()
		glyph.name = "Glyph%d" % i
		glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		glyph.position.y = i * NAME_STEP
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glyph.add_theme_font_override(&"font", NAME_FONT)
		glyph.add_theme_font_size_override(&"font_size", NAME_SIZE)
		_name_text.add_child(glyph)
		# Use a fixed-width advance box around the badge's optical axis, not a
		# left-aligned 24 px advance or the asymmetrically shaded backdrop.
		glyph.size.x = _name_background.size.x
		glyph.position.x = FACTION_NAME_X - _name_text.position.x - glyph.size.x / 2.0
		_name_labels.append(glyph)


func _ensure_hp_slots(count: int) -> void:
	for i in range(_hp_slots.size(), count):
		var slot := Sprite2D.new()
		slot.name = "Slot%d" % i
		slot.texture = EMPTY_PIP
		slot.centered = false
		slot.position = Vector2(0, -(i + 1) * HP_STEP)
		_hp_bar.add_child(slot)
		_hp_slots.append(slot)
		var fill := Sprite2D.new()
		fill.name = "Fill"
		fill.centered = false
		fill.position = Vector2(2, 1)
		slot.add_child(fill)
		_hp_fills.append(fill)


## Call once ready, only with view_for(viewer)["players"][i] or its equivalent.
## Regular panels preserve the original 2–3 glyph / 1–5 pip geometry.
## Native hero profiles fit their measured glyphs and pips into the same rails.
## 0–99 hand cards and 138×253 portraits; null art uses the local default.
## On bad data, fail closed rather than showing the previous seat's identity.
func apply_public_state(seat: Dictionary, character_name: String, faction: String,
		portrait: Texture2D = null, local := false) -> bool:
	var role: Variant = seat.get("role", "")
	var alive: Variant = seat.get("alive")
	var hp: Variant = seat.get("hp")
	var max_hp: Variant = seat.get("max_hp")
	var count: Variant = seat.get("hand_count")
	var native_profile: bool = seat.get("profile", {}).has("native_id")
	var glyph_count := character_name.length()
	var valid_name := (glyph_count >= 1 and glyph_count <= 16) if native_profile else glyph_count in [2, 3]
	var hulao := role is String and HulaoRoles.LABELS.has(role)
	var valid := role is String and (ROLES.has(role) or hulao) and alive is bool \
		and hp is int and max_hp is int and count is int
	if not valid or max_hp < 1 or max_hp > (32 if native_profile else MAX_PIPS) or hp > max_hp \
			or count < 0 or count > 99 or not valid_name \
			or not FRAMES.has(faction) or (portrait != null and portrait.get_size() != Vector2(138, 253)):
		_role.texture = null
		_stamp.texture = null
		hide()
		return false

	_frame.texture = FRAMES[faction]
	_portrait.texture = portrait if portrait != null else DEFAULT_PORTRAIT
	_role.texture = HulaoRoles.art_for(role) if hulao else ROLES[role]
	_seat_alive = alive
	# PlayerView.lua:2569, 2608, 2635–2640, 2664 and 2670.
	_name_background.size.y = mini(glyph_count, 3) * NAME_SIZE + 10
	_ensure_name_slots(glyph_count)
	var name_fit := minf(1.0, float(2 * NAME_STEP + NAME_SIZE) / ((glyph_count - 1) * NAME_STEP + NAME_SIZE))
	for i in range(_name_labels.size()):
		var glyph := _name_labels[i]
		glyph.position.y = i * NAME_STEP * name_fit
		glyph.add_theme_font_size_override(&"font_size", roundi(NAME_SIZE * name_fit))
		glyph.text = character_name.substr(i, 1)
		glyph.visible = not glyph.text.is_empty()

	_hand_badge.visible = alive
	display_health(int(hp), int(max_hp))
	var next_count := str(count) if alive else ""
	if _count_text != next_count:
		_count_text = next_count
		_hand_text.queue_redraw()
	# PlayerView.lua:11242–11267: apply the revealed figure's stamp only.
	_stamp.texture = (HulaoRoles.art_for(role, true) if hulao else (preload("res://assets/local/original_pc/country/dead_me.png") if local else DEATHS.get(role))) \
		if not alive and not seat.get("attendant_resting", false) else null
	_sync_death_paint()
	show()
	return true


func defer_death_paint(pending: bool) -> void:
	if _death_pending == pending:
		return
	_death_pending = pending
	_sync_death_paint()


func _sync_death_paint() -> void:
	var defeated_now := not _seat_alive and not _death_pending
	(_base.material as ShaderMaterial).set_shader_parameter(&"defeated", defeated_now)
	_name_text.modulate = Color(0.8, 0.8, 0.8) if defeated_now else Color.WHITE
	_hp_bar.visible = not defeated_now
	if defeated_now and _shield_badge != null:
		_shield_badge.present(0, false)
	_stamp.visible = defeated_now and _stamp.texture != null


## Paint only the health strip. Presentation can hold the old fill while
## the portrait Spine is starting; the private/public rule view is unchanged.
func display_health(hp: int, max_hp: int) -> void:
	_paint_hp = hp
	_paint_cap = max_hp
	_render_health()


func display_shield(shield: int, animate: bool, transition := false) -> void:
	if _shield_badge == null:
		if shield <= 0:
			return
		_shield_badge = ShieldBadge.new()
		_shield_badge.name = "SourceShield"
		_shield_badge.position = COMPACT_SHIELD
		_hp_bar.add_child(_shield_badge)
		_shield_badge.compact_changed.connect(_render_health)
	_shield_badge.present(shield, animate, transition)


func uses_numeric_health() -> bool:
	return _shield_badge != null and _shield_badge.visible


func _draw_numeric_hp() -> void:
	# One emblem above vertical numerator/slash/denominator: UIHpBar L424–457.
	var font: Font = _hp_number_font
	var words: Array[String] = [str(maxi(0, _paint_hp)), "/", str(_paint_cap)]
	for i in words.size():
		var ink := words[i]
		var width := font.get_string_size(ink, HORIZONTAL_ALIGNMENT_LEFT, -1, COMPACT_NUMBER_SIZE).x
		var baseline := COMPACT_NUMBER_TOP + COMPACT_NUMBER_STEP * i + font.get_ascent(COMPACT_NUMBER_SIZE)
		_hp_numbers.draw_string(font, Vector2(10 - width * 0.5, baseline), ink,
			HORIZONTAL_ALIGNMENT_LEFT, -1, COMPACT_NUMBER_SIZE)


func _render_health() -> void:
	var hp := _paint_hp
	var max_hp := _paint_cap
	# UIHpBar.lua:190–198 uses strict > at both boundaries; compare exactly.
	var fill: Texture2D = GREEN_PIP if hp * 3 > max_hp * 2 else (
		YELLOW_PIP if hp * 3 > max_hp else RED_PIP)
	var compact := uses_numeric_health()
	_hp_numbers.visible = compact
	if compact:
		_hp_number_font.base_font = NUM_GREEN if fill == GREEN_PIP or hp <= 0 else (NUM_YELLOW if fill == YELLOW_PIP else NUM_RED)
		_hp_numbers.queue_redraw()
	_ensure_hp_slots(max_hp)
	var pip_fit := minf(1.0, float(MAX_PIPS) / maxi(1, max_hp))
	for i in range(_hp_slots.size()):
		_hp_slots[i].position = COMPACT_PIP if compact and i == 0 else Vector2(0, -(i + 1) * HP_STEP * pip_fit)
		_hp_slots[i].scale = Vector2.ONE if compact else Vector2.ONE * pip_fit
		_hp_slots[i].visible = i == 0 if compact else i < max_hp
		_hp_fills[i].texture = fill
		_hp_fills[i].visible = hp > 0 and i == 0 if compact else i < hp


func _draw_count() -> void:
	if _count_text.is_empty():
		return
	# Additional kerning affects interior gaps, not the last glyph's advance.
	var digits := _count_text.length()
	var width := digits * COUNT_ADVANCE + (digits - 1) * COUNT_KERNING
	# Compute the centered baseline in badge-local space. Splitting half a
	# pixel between the node and the text would be rounded twice at unit scale.
	var pad := (_hand_badge.texture.get_size() - Vector2(width, COUNT_LINE_HEIGHT)) * 0.5
	var baseline := pad + Vector2(0, COUNT_ASCENT)
	_hand_text.draw_string(_count_font, baseline, _count_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, COUNT_SIZE)
