extends RefCounted
## Draw the reoriented, lossless frames from one texture, with no path lookup per tile.

const Atlas := preload("res://assets/local/original_pc/hand/hand_atlas.gd")
const AoeAtlas := preload("res://assets/local/original_pc/aoe/aoe_atlas.gd")
const SNATCH_ATLAS := "res://assets/local/original_pc/snatch/snatch_atlas.gd"
const COLLATERAL_ATLAS := "res://assets/local/original_pc/collateral/collateral_atlas.gd"
const FIRE_ATLAS := "res://assets/local/original_pc/fire_attack/fire_attack_atlas.gd"
const CHAIN_ATLAS := "res://assets/local/original_pc/chain/chain_atlas.gd"
const WINE_ATLAS := "res://assets/local/original_pc/wine/wine_atlas.gd"
const SANJUN_ATLAS := "res://assets/local/original_pc/sanjun_battle/sanjun_atlas.gd"
const MIDAUTUMN_ATLAS := "res://assets/local/original_pc/front/activity_midautumn/midautumn_card_atlas.gd"
const MIDAUTUMN_KEYS := [&"card_normal_82_101", &"card_texture_82_101", &"card_normal_11215", &"card_texture_11215",
	&"card_name_11048", &"card_texture_11048", &"card_name_11114", &"card_texture_11114", &"card_name_11115", &"card_texture_11115"]
const ELEMENTAL_SHA_ATLAS := "res://assets/local/original_pc/elemental_sha/elemental_sha_atlas.gd"
const HARVEST_ATLAS := "res://assets/local/original_pc/harvest/harvest_atlas.gd"
const TAOYUAN_ATLAS := "res://assets/local/original_pc/taoyuan/taoyuan_atlas.gd"
const LIGHTNING_ATLAS := "res://assets/local/original_pc/lightning/lightning_atlas.gd"
const INDL_ATLAS := "res://assets/local/original_pc/indulgence/indulgence_atlas.gd"
const SUPPLY_ATLAS := "res://assets/local/original_pc/supply/supply_atlas.gd"
const MILITARY_ATLAS := "res://assets/local/original_pc/military/military_atlas.gd"
const SPECIAL_ATLAS := "res://assets/local/original_pc/special/special_atlas.gd"
const SP := preload("res://content/pc_special_cards.gd")
const CountryArt := preload("res://presentation/original_pc/country/country_art.gd")
const YONGJIAN_ATLAS := "res://assets/local/original_pc/yongjian/yongjian_atlas.gd"
const Y := preload("res://content/pc_yongjian.gd")
const M := preload("res://content/identity_military_deck.gd")
const EMPTY := preload("res://presentation/original_pc/hand/no_button_style.tres")
const FONT := preload("res://assets/local/original_pc/player/wenq.ttf")
static var _equip_tag: StyleBoxTexture
static var _snatch_sheet: GDScript
static var _harvest_sheet: GDScript
static var _peach_garden_sheet: GDScript
static var _indulgence_sheet: GDScript
static var _lightning_sheet: GDScript
static var _supply_sheet: GDScript
static var _collateral_sheet: GDScript
static var _fire_sheet: GDScript
static var _chain_sheet: GDScript
static var _elemental_sha_sheet: GDScript
static var _wine_sheet: GDScript
static var _midautumn_sheet: GDScript
static var _military_sheet: GDScript
static var _special_sheet: GDScript
static var _yongjian_sheet: GDScript
static var _sanjun_sheet: GDScript
static var _country_sheet: GDScript


static func _sheet(key: StringName) -> GDScript:
	if Atlas.REGIONS.has(key):
		return Atlas
	if AoeAtlas.REGIONS.has(key):
		return AoeAtlas
	if key in [&"card0", &"card_name_4", &"card_texture_4"]:
		if _snatch_sheet == null:
			_snatch_sheet = load(SNATCH_ATLAS)
		return _snatch_sheet
	if key in [&"card_name_14", &"card_texture_14", &"paiju_txt_useSha", &"paiju_txt_beiSha"]:
		if _collateral_sheet == null:
			_collateral_sheet = load(COLLATERAL_ATLAS)
		return _collateral_sheet
	if key in [&"card_name_83", &"card_texture_83"]:
		if _fire_sheet == null:
			_fire_sheet = load(FIRE_ATLAS)
		return _fire_sheet
	if key in [&"card_name_85", &"card_texture_85", &"game_btn_txt_recast", &"tiesuo", &"tiesuo_light"]:
		if _chain_sheet == null:
			_chain_sheet = load(CHAIN_ATLAS)
		return _chain_sheet
	if key in MIDAUTUMN_KEYS:
		if _midautumn_sheet == null and ResourceLoader.exists(MIDAUTUMN_ATLAS,"GDScript"):
			_midautumn_sheet = load(MIDAUTUMN_ATLAS)
		if _midautumn_sheet != null and _midautumn_sheet.REGIONS.has(key):
			return _midautumn_sheet
	if key in [&"card_normal_82", &"card_texture_82"]:
		if _wine_sheet == null:
			_wine_sheet = load(WINE_ATLAS)
		return _wine_sheet
	if key in [&"card_normal_1_6", &"card_normal_1_7"]:
		if _elemental_sha_sheet == null:
			_elemental_sha_sheet = load(ELEMENTAL_SHA_ATLAS)
		return _elemental_sha_sheet
	# Candidate-only layers load at the first face, not at lobby entry.
	if key == &"card_name_12" or key == &"card_texture_12":
		if _peach_garden_sheet == null:
			_peach_garden_sheet = load(TAOYUAN_ATLAS)
		return _peach_garden_sheet
	if key == &"card_name_11" or key == &"card_texture_11":
		if _lightning_sheet == null:
			_lightning_sheet = load(LIGHTNING_ATLAS)
		return _lightning_sheet
	if key in [&"card_name_15", &"card_texture_15", &"card_type_name_4"]:
		if _indulgence_sheet == null:
			_indulgence_sheet = load(INDL_ATLAS)
		return _indulgence_sheet
	if key == &"card_name_84" or key == &"card_texture_84":
		if _supply_sheet == null:
			_supply_sheet = load(SUPPLY_ATLAS)
		return _supply_sheet
	var name := String(key)
	var suffix := name.get_slice("_", name.get_slice_count("_") - 1)
	if (name.begins_with("card_name_") or name.begins_with("card_texture_")) and CountryArt.CARDS.values().has(suffix.to_int()):
		if _country_sheet == null and ResourceLoader.exists(CountryArt.CARD_SHEET, "GDScript"):
			_country_sheet = load(CountryArt.CARD_SHEET)
		if _country_sheet != null and _country_sheet.REGIONS.has(key):
			return _country_sheet
	if suffix.to_int() in [580,11093,11095,11096] and (name.begins_with("card_name_") or name.begins_with("card_texture_")):
		if _sanjun_sheet==null and ResourceLoader.exists(SANJUN_ATLAS,"GDScript"):
			_sanjun_sheet=load(SANJUN_ATLAS)
		if _sanjun_sheet!=null and _sanjun_sheet.REGIONS.has(key):return _sanjun_sheet
	if SP.ART.values().has(suffix.to_int()) and (name.begins_with("card_name_") or name.begins_with("card_texture_")):
		if _special_sheet == null:
			_special_sheet = load(SPECIAL_ATLAS)
		return _special_sheet
	if (Y.RETAIL_ART.values().has(suffix.to_int())
			or key in [&"card_normal_1_10", &"card_distance_0", &"equip_range_0", &"horse_3_13"]):
		if _yongjian_sheet == null:
			_yongjian_sheet = load(YONGJIAN_ATLAS)
		return _yongjian_sheet
	if (name.begins_with("equip_") or name.begins_with("horse_") or name.begins_with("card_horse_")
			or name.begins_with("card_distance_") or M.RETAIL_ART.values().has(suffix.to_int())):
		if _military_sheet == null:
			_military_sheet = load(MILITARY_ATLAS)
		if _military_sheet.REGIONS.has(key):
			return _military_sheet
	if _harvest_sheet == null:
		_harvest_sheet = load(HARVEST_ATLAS)
	return _harvest_sheet


static func has_frame(key: StringName) -> bool:
	return _sheet(key).REGIONS.has(key)


static func extent(key: StringName) -> Vector2:
	var region: Rect2i = _sheet(key).REGIONS[key]
	return Vector2(region.size)


static func paint(item: CanvasItem, key: StringName, at: Vector2, span := Vector2.ZERO, ink := Color.WHITE) -> void:
	var atlas := _sheet(key)
	var region := Rect2(atlas.REGIONS[key])
	item.draw_texture_rect_region(atlas.TEXTURE, Rect2(at, region.size if span == Vector2.ZERO else span),
		region, ink, false, true)


static func frame_texture(key: StringName) -> AtlasTexture:
	var sheet := _sheet(key)
	var texture := AtlasTexture.new()
	texture.atlas = sheet.TEXTURE
	texture.region = Rect2(sheet.REGIONS[key])
	texture.filter_clip = true
	return texture


static func equipment_tag() -> StyleBoxTexture:
	if _equip_tag == null:
		_equip_tag = StyleBoxTexture.new()
		_equip_tag.texture = Atlas.TEXTURE
		_equip_tag.region_rect = Rect2(Atlas.REGIONS[&"card_content_biaoqian"])
		_equip_tag.set_texture_margin(SIDE_LEFT, 36)
		_equip_tag.set_texture_margin(SIDE_RIGHT, 30)
	return _equip_tag


static func replace_native_paint(button: Button) -> void:
	for key in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		button.add_theme_stylebox_override(key, EMPTY)
	for key in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color",
		&"font_disabled_color", &"font_focus_color", &"font_outline_color"]:
		button.add_theme_color_override(key, Color.TRANSPARENT)
