extends Button
## The face uses Cocos' 136x182 coordinate space. The hit/focus bounds are the
## exposed strip allocated by HandRow, not the overlapped face or its glow.

const Preferences := preload("res://application/client_preferences.gd")
const LocalStyle := "original_pc/five_star/"
const Art := preload("res://presentation/original_pc/hand/hand_art.gd")
const Supreme := preload("res://content/pc_native_1v1_table.gd")
const C := preload("res://content/identity_catalog.gd")
const M := preload("res://content/identity_military_deck.gd")
const Y := preload("res://content/pc_yongjian.gd")
const CountryArt := preload("res://presentation/original_pc/country/country_art.gd")
const Assets := preload("res://appearance/local_resources.gd")
const SANJUN_IMAGES := {"ys_jiguan":580,"ys_tengjia":88,"ys_liangcao":11093,"ys_shengyan":11094,"ys_fenbing":11095,"ys_jianyu":11096}
const FIERCE_ART := "original_pc/country_fierce/"
const PILE_TAG_ART := {1440: "original_pc/ze_rong/card_tag_1440.png"}
const RED_TAG_ART := {
	151: "original_pc/hand/card_tag_151.png",
	360: "original_pc/hand/card_tag_360.png",
	692: "original_pc/hand/card_tag_692.png",
	762: "original_pc/hand/card_tag_762.png",
	765: "original_pc/hand/card_tag_765.png",
	855: "original_pc/hand/card_tag_855.png",
	890: "original_pc/hand/card_tag_890.png",
	924: "original_pc/hand/card_tag_924.png",
	1005: "original_pc/hand/card_tag_1005.png",
	1113: "original_pc/hand/card_tag_1113.png",
	1179: "original_pc/hand/card_tag_1179.png",
	1192: "original_pc/hand/card_tag_1192.png",
	1214: "original_pc/hand/card_tag_1214.png",
	1315: "original_pc/hand/card_tag_1315.png",
	1371: "original_pc/hand/card_tag_1371.png",
	1387: "original_pc/hand/card_tag_1387.png",
	1391: "original_pc/hand/card_tag_1391.png",
	1392: "original_pc/hand/card_tag_1392.png",
	11135: "original_pc/hand/card_tag_11135.png",
}
const YINGJI_ART := "original_pc/hand/pj_jb_yj.png"
const PCSpine := preload("res://appearance/pc_spine36.gd")
const FujiWater := preload("res://presentation/original_pc/hand/fuji_water.gd")
const CardStyleMotion := preload("res://presentation/original_pc/hand/card_style_motion.gd")
const FACE := Vector2(136, 182)
const WUYI_ILLUSTRATIONS := {1: {"": "1_0", "fire": "1_6", "thunder": "1_7"}, 2: {"": "2_0"}}
const LIFT := 12.0
const SPELLS := {"sha": 1, "shan": 2, "tao": 3, "shunshou": 4, "guohe": 5, "wugu": 6, "wuzhong": 7,
	"juedou": 8, "nanman": 9, "wanjian": 10, "shandian": 11, "taoyuan": 12, "wuxie": 13,
	"jiedao": 14, "lebu": 15, "bagua": 16, "zhuge": 23, "qinggang": 25, "jiu": 82, "huogong": 83, "bingliang": 84, "tiesuo": 85}
const SUITS := {"heart": 0, "diamond": 1, "spade": 2, "club": 3}
# PlayCardUI.lua:83–84,365–384. Offset applies to the title center.
# Cards.lua physical IDs 5101–5117 and the group 202 variant spell rows.
const MID := {"ma_yutu":"11215", "ma_yueguijiu":"82_101", "ma_yuanrong":"11048", "ma_swap_skill":"11114", "ma_drop_skill":"11115"}
const SHA_TITLES := {"fire": [&"card_normal_1_6", Vector2(-1, -3)],
	"thunder": [&"card_normal_1_7", Vector2(0, -3)], "stab": [&"card_normal_1_10", Vector2(0, -3)]}

var selected := false
var match_hand_style := false:
	set(value):
		if match_hand_style == value: return
		match_hand_style = value
		_reconcile_card_style()
var _style_motion: CardStyleMotion
var _style_observed := ""
var _drag_pick := -1 # Presentation override: normal / temporarily unpicked / picked.
var _drag_detached := false
var _unit := 1.0
var _type := ""
var _back := false
var _description := ""
var _caption := ""
var _layers: Array[Dictionary] = []
var _equipment := false
var _judge_material := false
var _cargo := false
var _skill_virtual_mark: Texture2D
var _printed_label := ""
var _card_tip := ""
var _card_tip_center := 120.0
static var _card_tip_font: FontVariation
var _gift := false
var _bright := false
var _slot_at := Vector2.INF
var _lift_tween: Tween
var _fierce_face := false
var _pile_tag: Texture2D
var _hand_red_tags: Array[int] = []
const CONVERT_PATH := "original_pc/convert_names/"
const CONVERT_FRAMES := {"fire": "guhuotext1_6.png", "thunder": "guhuotext1_7.png"}
const CONVERT_SIZE := Vector2(136.0 * 0.85 + 20.0, 38.0)
static var _convert_bg: StyleBoxTexture
static var _convert_names: Dictionary = {}
var _native_convert_nature := ""
static var _red_tag_textures := {}
var _yingji := false
static var _yingji_badge: Texture2D
var _yanhui: PCSpine
var _yanhui_checked := false
var _fuji_water: FujiWater
var _fuji_water_checked := false
static var _fierce_images: Dictionary = {}
static var _tag_font: FontVariation


func _init() -> void:
	Art.replace_native_paint(self)
	set_process(false)


func set_fuji_water(marked: bool, animate: bool) -> void:
	if not marked or _back:
		if _fuji_water != null:
			remove_child(_fuji_water)
			_fuji_water.queue_free()
			_fuji_water = null
		_fuji_water_checked = false
		return
	if _fuji_water != null:
		_fuji_water.set_motion(animate)
		return
	if not _fuji_water_checked:
		_fuji_water_checked = true
		var effect := FujiWater.new()
		if not effect.begin(FACE, _unit, animate):
			effect.free()
			return
		_fuji_water = effect
		add_child(effect)
		# Cocos WATER=2 is local to one card (before SHI_YAN_LING=3).
		# Keep Godot z inherited so a later overlapping hand tile still wins.
		move_child(effect, 0)


func set_fuji_water_motion(animate: bool) -> void:
	if _fuji_water != null:
		_fuji_water.set_motion(animate)


func set_yanhui(marked: bool, animate: bool) -> void:
	if not marked or _back:
		if _yanhui != null:
			# Removing a qualification and restoring it in the same frame
			# must not leave two effects attached to one physical card.
			remove_child(_yanhui)
			_yanhui.queue_free()
			_yanhui = null
		_yanhui_checked = false
		set_process(false)
		return
	if not _yanhui_checked:
		_yanhui_checked = true
		var effect := PCSpine.new()
		if not effect.open(PCSpine.YANHUI_HAND, "play", {}):
			effect.free()
			return
		_yanhui = effect
		effect.name = "NativeYanHuiGlow"
		add_child(effect)
		_place_yanhui()
		if not animate: effect.advance(effect.duration * 0.32)
	set_process(_yanhui != null and animate)


func _place_yanhui() -> void:
	if _yanhui == null: return
	_yanhui.position = FACE * _unit * 0.5
	_yanhui.scale = Vector2.ONE * _unit


func _ready() -> void:
	Preferences.live().battle_style_changed.connect(_reconcile_card_style)
	Preferences.live().motion_changed.connect(_reconcile_card_style)
	_reconcile_card_style()


func _reconcile_card_style() -> void:
	if not is_inside_tree(): return
	var prefs := Preferences.live()
	var held_style: String = prefs.hand_style if match_hand_style and not _back else "normal"
	var next := held_style if prefs.motion == "full" else "normal"
	if next != _style_observed:
		_style_observed = next
		if is_instance_valid(_style_motion):
			remove_child(_style_motion)
			_style_motion.queue_free()
			_style_motion = null
		if next in ["1001","1011"]:
			var art := style_face(next)
			if art != null:
				var layer := CardStyleMotion.new()
				layer.name = "NativeCardStyleMotion"
				if layer.build(next, art):
					_style_motion = layer
					add_child(layer)
				else:
					layer.free()
	_place_card_style()
	queue_redraw()


func _place_card_style() -> void:
	if not is_instance_valid(_style_motion): return
	_style_motion.scale = Vector2.ONE*_unit
	_style_motion.visible = not _drag_detached
	_style_motion.present_selected(visually_selected())


func _process(dt: float) -> void:
	if _yanhui != null and is_visible_in_tree():
		_yanhui.advance(dt)


func setup(card: Dictionary, allowed: bool, picked: bool, equipment_material := false,
		read_only := false, bright_preview := false) -> void:
	name = "Hand_%s" % card.id
	_back = false
	_hand_red_tags.clear()
	_native_convert_nature = ""
	_yingji = false
	_type = str(card.type)
	_fierce_face = false
	var definition: Dictionary = C.definition(_type)
	var corner: Dictionary = card.get("pc_corner", {})
	var suit := String(corner.get("suit", card.suit))
	var ink_suit := String(corner.get("ink_suit", suit))
	var rank := int(card.rank)
	var nature: String = card.get("nature", "")
	_description = C.card_description(_type, nature)
	var spell := int(SPELLS.get(_type, M.RETAIL_ART.get(_type, Y.RETAIL_ART.get(_type, C.Special.ART.get(_type, CountryArt.CARDS.get(_type, 0))))))
	if _type==Supreme.FLOOD: spell = CountryArt.CARDS.gz_shuiyan
	if SANJUN_IMAGES.has(_type): spell = int(SANJUN_IMAGES[_type])
	var marked := SUITS.has(suit) and rank > 0 and rank < C.RANKS.size()
	# A locally inserted, untaken virtual card has art but neither a
	# physical suit nor a printed rank; a hidden/unknown face stays back-only.
	var known_face: bool = spell != 0 and (marked or (definition.get("kind") in ["basic", "trick"] and card.get("local_virtual_face", false)))
	if MID.has(_type):
		var image: String = MID[_type]
		var title := "card_normal_" if definition.kind=="basic" else "card_name_"
		known_face = marked and Art.has_frame(StringName(title+image)) and Art.has_frame(StringName("card_texture_"+image))
	if known_face and (_type in CountryArt.CARDS or SANJUN_IMAGES.has(_type)):
		known_face = Art.has_frame(StringName("card_name_%d" % spell)) and Art.has_frame(StringName("card_texture_%d" % spell))
	var label := C.card_name(_type, nature)
	_printed_label = label if not known_face and marked else ""
	_caption = "%s%s %s" % [C.SUITS[suit], C.RANKS[rank], label] if marked else label
	_cargo = card.get("is_cargo", false)
	_skill_virtual_mark = (Assets.get_local("original_pc/game_card_virtual.png") as Texture2D
		if card.get("local_virtual_face", false) and card.get("skill_virtual_mark", false) else null)
	_gift = card.get("gift", false)
	if _gift:
		_caption += " · 赠"
	if _cargo:
		_caption = "粮 · " + _caption
	mouse_filter = Control.MOUSE_FILTER_IGNORE if read_only else Control.MOUSE_FILTER_STOP
	_layers.clear()
	if known_face:
		var qice: bool = card.get("local_virtual_face", false) and card.get("skill_virtual_mark", false)
		# Only WuYi's private Dodge carries both native source fields.
		var special := wuyi_illustration(spell, nature) if qice and _type == "shan" and card.get("pc_wuyi_private_face", false) else null
		_build_face(spell, str(definition.kind), suit, rank, nature, special, qice, ink_suit)
	elif marked:
		_push(&"card_name_bg", Vector2(28, 15))
		_push_corner(suit, rank, ink_suit)
	set_interaction(allowed and not read_only, picked, equipment_material, bright_preview or read_only)
	queue_redraw()


func setup_qice_trick_name(spell: int, sub_type: int) -> bool:
	# PlayCardUI:initQiCeUI:805–878 when only the ordinary trick name is
	# carried. This fresh tile never receives a physical ID, rank, suit,
	# hand-status flag, or the "virtual card" badge.
	var key: Variant = SPELLS.find_key(spell)
	if key == null and spell == C.Special.ART.binglinchengxiax:
		# WeiPo appends 848 to the room's ordinary QiCe trick-name list.
		key = "binglinchengxiax"
	if sub_type != 0 or not key is String or C.definition(key).kind != "trick":
		return false
	if not Art.has_frame(StringName("card_texture_%d" % spell)) or not Art.has_frame(StringName("card_name_%d" % spell)):
		return false
	_type = key
	_caption = C.card_name(key)
	_description = C.card_description(key)
	_layers.clear()
	_build_face(spell, "trick", "", 0, "", null, true)
	set_interaction(true, false, false, true)
	return true


func setup_back(label: String) -> void:
	# No physical card or face payload is supplied for a concealed tile.
	_back = true
	_skill_virtual_mark = null
	_pile_tag = null
	_hand_red_tags.clear()
	_native_convert_nature = ""
	_yingji = false
	set_yanhui(false, false)
	set_fuji_water(false, false)
	_type = ""
	_description = ""
	_caption = label
	_layers.clear()
	set_interaction(true, false, false, true)


func set_interaction(allowed: bool, picked: bool, equipment_material: bool, bright_preview := false) -> void:
	selected = picked
	_equipment = equipment_material
	_bright = bright_preview
	disabled = not allowed
	focus_mode = Control.FOCUS_ALL if allowed else Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if allowed else Control.CURSOR_ARROW
	_update_hint()
	_reconcile_card_style()
	queue_redraw()


func set_judge_material(marked: bool) -> void:
	if _judge_material == marked:
		return
	_judge_material = marked
	queue_redraw()


func set_fierce_face(active: bool) -> void:
	var relevant := active and _type == "tao"
	if _fierce_face == relevant:
		return
	_fierce_face = relevant
	if relevant and _fierce_images.is_empty():
		_fierce_images[&"card_normal_3"] = Assets.get_local(FIERCE_ART + "gz_txt_aozhantao.png") as Texture2D
		_fierce_images[&"card_texture_3"] = Assets.get_local(FIERCE_ART + "gz_ic_card_aozhantao.png") as Texture2D
	_update_hint()
	queue_redraw()


func set_pile_tag(spell: int) -> void:
	var art := String(PILE_TAG_ART.get(spell, ""))
	if (_pile_tag == null and art.is_empty()) or (_pile_tag != null and _pile_tag.resource_path == Assets.path_for(art)):
		return
	_pile_tag = Assets.get_local(art) as Texture2D
	queue_redraw()


func set_hand_convert_nature(nature: String) -> void:
	var next := nature if not _back and CONVERT_FRAMES.has(nature) else ""
	if next == _native_convert_nature: return
	_native_convert_nature = next
	if not next.is_empty():
		if _convert_bg == null:
			var texture := Assets.get_local(CONVERT_PATH + "guhuotextbg.png") as Texture2D
			if texture != null:
				_convert_bg = StyleBoxTexture.new()
				_convert_bg.texture = texture
				var margins := (texture.get_size() / 3.0).floor()
				_convert_bg.texture_margin_left = margins.x
				_convert_bg.texture_margin_right = margins.x
				_convert_bg.texture_margin_top = margins.y
				_convert_bg.texture_margin_bottom = margins.y
		if not _convert_names.has(next):
			var text := Assets.get_local(CONVERT_PATH + CONVERT_FRAMES[next]) as Texture2D
			if text != null: _convert_names[next] = text
	queue_redraw()


func set_hand_red_tags(spells: Array) -> void:
	var wanted: Array[int] = []
	if not _back:
		for spell in spells:
			if spell is int and RED_TAG_ART.has(spell) and not wanted.has(spell):
				wanted.append(spell)
	if _hand_red_tags == wanted: return
	_hand_red_tags = wanted
	for spell in _hand_red_tags:
		if not _red_tag_textures.has(spell):
			var texture := Assets.get_local(RED_TAG_ART[spell]) as Texture2D
			if texture != null: _red_tag_textures[spell] = texture
	queue_redraw()


func set_card_tip(value: String, center_y := 120.0) -> void:
	if _card_tip == value and _card_tip_center == center_y: return
	_card_tip = value
	_card_tip_center = center_y
	queue_redraw()


func set_yingji(marked: bool) -> void:
	var show_badge := marked and not _back
	if _yingji == show_badge: return
	_yingji = show_badge
	if _yingji and _yingji_badge == null:
		_yingji_badge = Assets.get_local(YINGJI_ART) as Texture2D
	queue_redraw()


func _update_hint() -> void:
	accessibility_name = ("已装备 · " if _equipment else "") + _caption
	var description := "鏖战：这张桃只能当杀或闪使用或打出。" if _fierce_face else _description
	tooltip_text = accessibility_name + ("\n" + description if not description.is_empty() else "")


func _make_custom_tooltip(value: String) -> Object:
	var viewport_size := get_viewport_rect().size
	var points := clampi(roundi(viewport_size.y / 48.0), 16, 44)
	var parts := value.split("\n", true, 1)
	var panel := PanelContainer.new()
	panel.name = "CardRulesTooltip"
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#292019f7")
	style.border_color = Color("#94754a")
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = points * 0.65
	style.content_margin_right = points * 0.65
	style.content_margin_top = points * 0.45
	style.content_margin_bottom = points * 0.45
	panel.add_theme_stylebox_override(&"panel", style)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = minf(viewport_size.x * 0.75, points * 22.0)
	rows.add_theme_constant_override(&"separation", maxi(4, points / 4))
	panel.add_child(rows)
	for i in parts.size():
		var label := Label.new()
		label.text = parts[i]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override(&"font_size", points + 2 if i == 0 else points)
		label.add_theme_color_override(&"font_color", Color("#ffde9c") if i == 0 else Color("#f6efe3"))
		rows.add_child(label)
	return panel


func set_drag_pick(pick: int) -> void:
	if _drag_pick != pick:
		_drag_pick = pick
		_place_card_style()
		queue_redraw()


func visually_selected() -> bool:
	return selected if _drag_pick < 0 else _drag_pick == 1


func set_drag_detached(detached: bool) -> void:
	if _drag_detached != detached:
		_drag_detached = detached
		_place_card_style()
		queue_redraw()


func drag_face_center() -> Vector2:
	# A compressed row's hit button is only the exposed strip of the face.
	return get_global_transform_with_canvas() * (FACE * _unit * 0.5)


func set_slot(at: Vector2, exposed_width: float, card_unit: float, lift_seconds := 0.0, lift_selected := true) -> void:
	var geometry_changed := not is_equal_approx(_unit, card_unit)
	_unit = card_unit
	var target := at - Vector2(0, LIFT * _unit if visually_selected() and lift_selected else 0.0)
	size = Vector2(exposed_width, FACE.y * _unit)
	if not _slot_at.is_equal_approx(target) or geometry_changed:
		var first_layout := not _slot_at.is_finite()
		_slot_at = target
		if _lift_tween != null:
			_lift_tween.kill()
			_lift_tween = null
		if first_layout or geometry_changed or lift_seconds <= 0.0:
			position = target
		else:
			# SelfCardsArea:L870–874 moves both axes together. A play,
			# discard or sort must not teleport the remaining cards in X.
			_lift_tween = create_tween()
			_lift_tween.tween_property(self, ^"position", target, lift_seconds)
	elif lift_seconds <= 0.0 and _lift_tween != null:
		_lift_tween.kill()
		_lift_tween = null
		position = target
	if geometry_changed:
		_place_card_style()
		_place_yanhui()
		if _fuji_water != null: _fuji_water.place(FACE, _unit)
		queue_redraw()


static func wuyi_illustration(spell: int, nature: String) -> Texture2D:
	var suffix := String(WUYI_ILLUSTRATIONS.get(spell, {}).get(nature, ""))
	if suffix.is_empty(): return null
	return Assets.get_local("original_pc/wuyi_cards/card_texture_925_%s.png" % suffix) as Texture2D


func _push_corner(suit: String, rank: int, ink_suit: String) -> void:
	_push(StringName("pokercolor%d" % int(SUITS[suit])), Vector2(5, 30))
	_push(StringName("num_%s_%d" % ["r" if C.is_red(ink_suit) else "b", rank]), Vector2(7, 7))


func _build_face(spell: int, kind: String, suit := "", rank := 0, nature := "",
		illustration_override: Texture2D = null, qice_center := false, ink_suit := "") -> void:
	var face_id: String = MID.get(_type,str(spell))
	if kind == "basic":
		if MID.has(_type):
			# PlayCardUI:174–181, 369–384, basic title center with no offset override.
			var face := StringName("card_normal_"+face_id)
			_push(face, Vector2(FACE.x*0.5,40)-Art.extent(face)*0.5)
		elif spell == 1 and SHA_TITLES.has(nature):
			var art: Array = SHA_TITLES[nature]
			_push(art[0], Vector2(FACE.x * 0.5, 40) + Vector2(art[1].x, -art[1].y) - Art.extent(art[0]) * 0.5)
		else:
			_push(StringName("card_normal_%d" % spell), Vector2(36, 4))
	else:
		var name_only := qice_center and rank == 0
		var name_center := Vector2(68 if name_only else 78, 30)
		var plate_at := name_center - Art.extent(&"card_name_bg") * 0.5 if name_only else Vector2(28, 15)
		_push(&"card_name_bg", plate_at)
		var title := StringName("card_name_"+face_id)
		_push(title, name_center - Art.extent(title) * 0.5)
	# PlayCardUI:415 gets the texture name from the same spell/subtype.
	var illustration := StringName("card_texture_"+face_id)
	var span := Art.extent(illustration) if illustration_override == null else illustration_override.get_size()
	var y := FACE.y - 11.0 - span.y
	if qice_center:
		# PlayCardUI:initQiCeUI:878 uses CENTER alignment at y=-30 (Cocos).
		y = (FACE.y - span.y) * 0.5 + 30.0
	var at := Vector2((FACE.x - span.x) * 0.5, y)
	if illustration_override == null:
		_push(illustration, at)
	else:
		_layers.append({"frame": illustration, "at": at, "texture": illustration_override})
	if kind != "basic":
		var badge := &"card_type_name_4" if kind == "delayed" else (&"card_type_name_2" if kind == "trick" else &"card_type_name_3")
		_push(badge, Vector2((FACE.x - Art.extent(badge).x) * 0.5, 48))
	if rank > 0 and SUITS.has(suit):
		_push_corner(suit, rank, suit if ink_suit.is_empty() else ink_suit)
	if kind == "weapon":
		_push(&"wuqi_distance", Vector2(45, 144))
		_push(StringName("card_distance_%d" % (3 if _type == C.Midautumn.CROSSBOW else int(M.RANGES.get(_type, Y.WEAPON_RANGES.get(_type, CountryArt.RANGE.get(_type, 1)))))), Vector2(93, 128))
	elif kind in ["offensive_mount", "defensive_mount"]:
		var mark := &"card_horse_att" if kind == "offensive_mount" else &"card_horse_def"
		# PlayCardUI.lua:530–540: Cocos top-right anchors (convert to top-left).
		_push(mark, Vector2(FACE.x - 28.0 - Art.extent(mark).x, 119.0))
		var number := &"card_distance_3" if _type == "gz_jun_liulong" else &"card_distance_1"
		_push(number, Vector2(FACE.x - 13.0 - Art.extent(number).x, 117.0))


func _push(frame: StringName, at: Vector2) -> void:
	_layers.append({"frame": frame, "at": at})


func _draw_red_tag(texture: Texture2D) -> void:
	# PlayCardUI:1096–1112 RED root. Multiple tags use the same anchor,
	# not three invented rows; the texture retains its natural dimensions.
	if texture != null:
		draw_texture(texture, Vector2(0, FACE.y * 0.5 + 25.0 - texture.get_height() * 0.5))


static func style_face(style: String) -> Texture2D:
	match style:
		"1001": return Assets.get_local(LocalStyle+"card3.png") as Texture2D
		"1011": return Assets.get_local(LocalStyle+"paiju_card_hejinshoupai.png") as Texture2D
	return null


func _draw() -> void:
	if _drag_detached:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _unit)
	var style: String = Preferences.live().hand_style
	var base := style_face(style) if match_hand_style and not _back else null
	if base:
		if not is_instance_valid(_style_motion):
			draw_texture_rect(base, CardStyleMotion.face_rect(base, style), false)
	else:
		Art.paint(self, &"card0" if _back else &"card1", Vector2.ZERO)
	for layer: Dictionary in _layers:
		if layer.has("texture"):
			draw_texture(layer.texture, layer.at)
			continue
		var replace_with := _fierce_images.get(layer.frame) as Texture2D if _fierce_face else null
		if replace_with == null:
			Art.paint(self, layer.frame, layer.at)
		elif layer.frame == &"card_normal_3":
			# PlayCardUI:81,2013 uses the basic 桃 center with offset (4,4).
			draw_texture(replace_with, Vector2(FACE.x * 0.5 + 4, 36) - replace_with.get_size() * 0.5)
		else:
			var extent := replace_with.get_size()
			draw_texture(replace_with, Vector2((FACE.x - extent.x) * 0.5, FACE.y - 11.0 - extent.y))
	if not _back and _skill_virtual_mark != null:
		# PlayCardUI:455–458 aligns this icon to LEFT_TOP + (7, 7).
		draw_texture(_skill_virtual_mark, Vector2(7, 7))
	if not _printed_label.is_empty():
		const TITLE_WIDTH := 101.0
		var points := 26
		while points > 8 and Art.FONT.get_string_size(_printed_label, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > TITLE_WIDTH:
			points -= 1
		var baseline := 36.0 + (Art.FONT.get_ascent(points) - Art.FONT.get_descent(points)) * 0.5
		draw_string(Art.FONT, Vector2(78.0 - TITLE_WIDTH * 0.5, baseline), _printed_label,
			HORIZONTAL_ALIGNMENT_CENTER, TITLE_WIDTH, points, Color("#2b2018"))
	if _type == "gz_wuxie":
		draw_string(Art.FONT, Vector2(110, 72), "国", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#4c423a"))
	if _equipment or _judge_material:
		# PlayCardUI.setEquiped / setJudgeShow: right-aligned native banner.
		var caption := "延时锦囊" if _judge_material else "已装备"
		var width_at := 145.0 if _judge_material else 118.0
		draw_style_box(Art.equipment_tag(), Rect2(FACE.x - width_at, 69.25, width_at, 43.5))
		if _tag_font == null:
			_tag_font = FontVariation.new()
			_tag_font.base_font = Art.FONT
			_tag_font.spacing_glyph = -2
		var width := _tag_font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var baseline := 91.0 + (_tag_font.get_ascent(30) - _tag_font.get_descent(30)) / 2.0
		draw_string(_tag_font, Vector2(123.0 - width, baseline), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
	if not _back and not _native_convert_nature.is_empty() and _convert_bg != null:
		var convert_name := _convert_names.get(_native_convert_nature) as Texture2D
		if convert_name != null:
			# PlayCardUI:addConvertTag centers a Scale9 plus the original
			# GuHuo card-name sprite; rank, suit and underlying face stay put.
			draw_style_box(_convert_bg, Rect2((FACE - CONVERT_SIZE) * 0.5, CONVERT_SIZE))
			draw_texture(convert_name, (FACE - convert_name.get_size()) * 0.5)
	if disabled and not _bright:
		# Source disabled overlay is centered on the logical card, without
		# enlarging its rounded plate outside the artwork.
		var shaded := FACE if base == null else Vector2(FACE.x, FACE.y + 1.0)
		var center := FACE * 0.5 if base == null else CardStyleMotion.center(style)
		Art.paint(self, &"card_disabled", center - shaded * 0.5, shaded)
	if _gift:
		draw_rect(Rect2(5, 152, 25, 24), Color("#282018de"))
		draw_string(Art.FONT, Vector2(9, 170), "赠", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#ffe4a6"))
	if _cargo:
		# Keep the private zone marker inside even a compressed exposed strip.
		draw_rect(Rect2(6, 63, 28, 27), Color("#241b11dd"))
		draw_string(Art.FONT, Vector2(9, 84), "粮", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color("#ffd892"))
	_draw_red_tag(_pile_tag)
	for spell in _hand_red_tags:
		_draw_red_tag(_red_tag_textures.get(spell) as Texture2D)
	if _yingji and _yingji_badge != null:
		# PlayCardUI:602–604: LEFT_BOTTOM, +4 x/+9 y in Cocos coordinates,
		# on ZORDER_TAG_ROOT. Draw at the source texture's natural size.
		draw_texture(_yingji_badge, Vector2(4, FACE.y - 9.0 - _yingji_badge.get_height()))
	if not _card_tip.is_empty():
		# PlayCardUI setCardTips: the native pale label is distinct from the
		# equipment slot tag; the unused selectedNameBg sprite isn't forced on.
		const POINTS := 20
		if _card_tip_font == null:
			_card_tip_font = FontVariation.new()
			_card_tip_font.base_font = Art.FONT
			_card_tip_font.spacing_glyph = -3
		var baseline := _card_tip_center + (_card_tip_font.get_ascent(POINTS) - _card_tip_font.get_descent(POINTS)) * 0.5
		var at := Vector2(0, baseline)
		draw_string_outline(_card_tip_font, at, _card_tip, HORIZONTAL_ALIGNMENT_CENTER, FACE.x, POINTS, 3, Color8(67, 47, 27))
		draw_string(_card_tip_font, at, _card_tip, HORIZONTAL_ALIGNMENT_CENTER, FACE.x, POINTS, Color8(245, 255, 223))
	# Keep the native selection glow for a real pick or visible keyboard focus.
	# A mouse click can retain focus after deselection; it must not draw a second frame.
	var native_selection := is_instance_valid(_style_motion) and _style_motion.uses_selection_art()
	if not native_selection and (visually_selected() or (_drag_pick < 0 and not disabled and has_focus(true))):
		Art.paint(self, &"cardselected", Vector2(-10, -13))
	draw_set_transform(Vector2.ZERO)
