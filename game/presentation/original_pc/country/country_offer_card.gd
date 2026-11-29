extends Button
## SelectChrGz candidates use UICharacterSelCard with isGz=true (132–133).
## UICharacterSelCard 418–473: country frame; 528–568: grayscale,
## with the "已被选择" mark only where the row is actually occupied.

const Country := preload("res://content/country_catalog.gd")
const Art := preload("res://presentation/original_pc/country/country_art.gd")
const U := preload("res://presentation/original_pc/layout.gd")
const Loc := preload("res://appearance/local_resources.gd")
const TONE := preload("res://presentation/original_pc/corner_tone.gdshader")
const UI := "original_pc/country_picker_ui_v1/"
const FRAME := Vector2(175, 233)

static var _gray: ShaderMaterial
var _portraits: Array[TextureRect] = []
var _stamp: TextureRect
var reason := ""


static func camp_for(hero: String) -> String:
	var data := Country.Practice.hero_for(hero)
	if not data.is_empty():
		return Country.camp_key(data.get("camp", ""))
	var legacy_group := Country.C.HEROES.get(hero, {}) as Dictionary
	return String({"魏": "wei", "蜀": "shu", "吴": "wu", "群": "qun"}.get(legacy_group.get("faction", ""), "unknow"))


static func table_frame(camp: String) -> Texture2D:
	if camp == "unknow":
		var neutral := Loc.get_local(UI + "chara_face_frame_unknow.png") as Texture2D
		if neutral != null:
			return neutral
	return Art.texture("chara_face_frame_gz_" + camp)


static func image(parent: Control, id: String, art: Texture2D, region: Rect2,
		stretch := TextureRect.STRETCH_SCALE) -> TextureRect:
	var pic := TextureRect.new()
	pic.name = id
	pic.texture = art
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = stretch
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(pic)
	pic.position = region.position
	pic.size = region.size
	return pic


static func show_health(bar: HBoxContainer, points: int, full: Texture2D, half: Texture2D, pixel: int) -> void:
	U.clear(bar)
	for i in ceili(points * 0.5):
		var partial := i == (points >> 1)
		var fish := image(bar, "HalfFish" if partial else "FullFish", half if partial else full,
			Rect2(Vector2.ZERO, Vector2.ONE * pixel))
		fish.custom_minimum_size = Vector2.ONE * pixel


func setup(heroes: Array, full_fish: Texture2D, half_fish: Texture2D) -> void:
	if _gray == null:
		_gray = ShaderMaterial.new()
		_gray.shader = TONE
		_gray.set_shader_parameter("disabled_tone", true)
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	toggle_mode = true
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var left := Control.new()
	left.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(left)
	for index in heroes.size():
		var hero: String = heroes[index]
		var camp := camp_for(hero)
		var column := Control.new()
		column.mouse_filter = MOUSE_FILTER_IGNORE
		var offset := Vector2(index * (FRAME.x + 4.0), 0)
		left.add_child(column)
		column.position = offset
		column.size = FRAME
		image(column, "CountryFrame", table_frame(camp), Rect2(Vector2.ZERO, FRAME))
		_portraits.append(image(column, "Portrait", Art.face(hero), Rect2(30, 5, 138, 222),
			TextureRect.STRETCH_KEEP_ASPECT_COVERED))
		var title := U.label("\n".join(Country.name_for(hero).split("", false)), 25, Color("#f3e3bd"))
		title.add_theme_color_override("font_outline_color", Color("#332619"))
		title.add_theme_constant_override("outline_size", 4)
		title.add_theme_constant_override("line_spacing", -8)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.position = Vector2(1, 47)
		title.size = Vector2(39, 171)
		column.add_child(title)
		if camp != "unknow":
			image(column, "CountryBadge", Art.texture("cntryGz_" + camp), Rect2(1, 7, 31, 31))
		var points := int(Country.Practice.hero_for(hero).get("half_fish", 0))
		if points > 0:
			var hp := HBoxContainer.new()
			hp.name = "OfferHealth"
			hp.position = Vector2(30, 207)
			hp.size = Vector2(138, 20)
			hp.alignment = BoxContainer.ALIGNMENT_CENTER
			hp.mouse_filter = MOUSE_FILTER_IGNORE
			column.add_child(hp)
			show_health(hp, points, full_fish, half_fish, 20)
	var width := FRAME.x * heroes.size() + 4.0 * (heroes.size() - 1)
	var stamp_size := Vector2(47, 173) * 0.76
	_stamp = image(left, "SelectedStamp", Loc.get_local(UI + "game_mark_selected.png") as Texture2D,
		Rect2(Vector2(width * 0.5, FRAME.y * 0.5) - stamp_size * 0.5, stamp_size))
	_stamp.hide()
	resized.connect(func() -> void: left.scale = size / Vector2(width, FRAME.y))


func set_offer_state(occupied: bool, blocked: String, moving := false) -> void:
	reason = blocked
	disabled = moving or not blocked.is_empty()
	set_pressed_no_signal(occupied)
	_stamp.visible = occupied
	for pic in _portraits:
		pic.material = _gray if not blocked.is_empty() or occupied else null
	tooltip_text = accessibility_name if reason.is_empty() else accessibility_name + "\n" + reason
	queue_redraw()


func _draw() -> void:
	if has_focus(true) and not disabled:
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), Color("#ebc47e"), false, 2.0)
