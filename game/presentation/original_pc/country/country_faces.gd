extends Node2D
## Only receives the viewer-filtered pair. The absent slot never asks the
## skin service for a hero, even in playbacks or before a frame is visible.

const Country := preload("res://content/country_catalog.gd")
const Art := preload("res://presentation/original_pc/country/country_art.gd")
const Paper := preload("res://presentation/original_pc/player_panel.gd")
const Gray := preload("res://presentation/original_pc/player_defeat.gdshader")
const FactionMarks := preload("res://presentation/original_pc/country/country_faction_marks.gd")
const SLOT := Vector2(69, 253)
const KEYS := ["gz_main", "gz_vice"]
const CAMPS := {"wei": 1, "shu": 2, "wu": 3, "qun": 4, "ye": 5}
var _faces: Array[Sprite2D] = []
var _names: Array[Label] = []
var _heroes: Array[String] = ["", ""]
var _rendered: Array[String] = ["-", "-"]
var _figures: Dictionary[String, Texture2D] = {}
var _divider: Sprite2D
var _fish: Sprite2D
var _labels := Node2D.new()
var _cam := "-"
var _dead := false
var _mask := 0
var _fish_count: Label
var faction_marks: FactionMarks
var _figure: Sprite2D
var _figure_home: Vector2


func _ready() -> void:
	_divider = _sprite(self, "Divider", Vector2(87, 7))
	for i in range(KEYS.size()):
		var head := _sprite(self, "MainPortrait" if i == 0 else "VicePortrait", Vector2(31 + i * 69, -25))
		var tone := ShaderMaterial.new()
		tone.shader = Gray
		head.material = tone
		move_child(head, i)
		_faces.append(head)
	_labels.name = "CountryNames"
	get_parent().add_child(_labels)
	# Both names are over the clipped faces/target tint, below the seat badge.
	get_parent().move_child(_labels, get_parent().get_node("Health").get_index())
	for i in range(KEYS.size()):
		var label := _label("MainName" if i == 0 else "ViceName", 19)
		label.position = Vector2(35 + i * 69, 42)
		label.size.x = 24
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_names.append(label)
	_fish = _sprite(_labels, "HalfFish", Vector2(138, 200))
	_fish.texture = Art.texture("gz_ic_yinyangyu_s")
	_fish_count = _label("FishCount", 19)
	_fish_count.position = Vector2(156, 216)
	faction_marks = FactionMarks.new()
	faction_marks.name = "CountryFactionMarks"
	add_child(faction_marks)
	hide_all()


func _label(id: String, points: int) -> Label:
	var label := Label.new()
	label.name = id
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font", Paper.NAME_FONT)
	label.add_theme_font_size_override(&"font_size", points)
	label.add_theme_color_override(&"font_color", Color("#faf0de"))
	label.add_theme_color_override(&"font_outline_color", Color("#211814"))
	label.add_theme_constant_override(&"outline_size", 5)
	label.add_theme_constant_override(&"line_spacing", -3)
	_labels.add_child(label)
	return label


func _sprite(parent: Node2D, id: String, at: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = id
	sprite.centered = false
	sprite.position = at
	parent.add_child(sprite)
	return sprite


func _texture(key: String) -> Texture2D:
	if not _figures.has(key):
		_figures[key] = Art.texture(key)
	return _figures[key]


func present(seat: Dictionary, frame: Sprite2D, figure: Sprite2D, stamp: Sprite2D, local: bool) -> void:
	_mask = int(seat.gz_revealed)
	_dead = not seat.alive
	var camp := Country.camp_key(seat.role)
	if camp != _cam or frame.texture == null or not frame.texture.resource_path.contains("/country/"):
		var art := _texture("chara_face_frame_gz_" + camp)
		if art != null:
			frame.texture = art
	_cam = camp
	if _figure == null:
		_figure = figure
		_figure_home = figure.position
	figure.texture = _texture("player_gz_cntry" if camp == "unknow" else "cntryGz_" + camp)
	figure.visible = figure.texture != null
	if figure.visible:
		# PlayerView:338–341 and PlayerLeftPanel:215–219. The
		# country badge is on the left, not in the identity-mode corner.
		figure.position = Vector2((43.0 - figure.texture.get_width()) / 2, -10)
	faction_marks.observe_seat(not local and not _dead and camp == "unknow")
	stamp.texture = (_texture("dead_me") if local else _texture("gz_dead_%d" % int(CAMPS.get(camp, 5)))) if _dead else null
	stamp.visible = stamp.texture != null
	_divider.texture = _texture("game_gz_sep_" + ("unknow" if _dead or not (_mask & 2) else camp))
	_divider.visible = _divider.texture != null
	for i in range(KEYS.size()):
		_heroes[i] = String(seat.get(KEYS[i], ""))
		_sync_face(i)
	var owned_fish := int(seat.get("gz_fish", 0))
	_fish.visible = not _dead and _fish.texture != null and owned_fish > 0
	_fish_count.visible = _fish.visible
	_fish_count.text = str(owned_fish)
	_labels.show()
	show()


func _sync_face(index: int, force := false) -> void:
	var id := _heroes[index]
	var head := _faces[index]
	if force or id != _rendered[index]:
		var picture := Art.face(id)
		var cropped: AtlasTexture = null
		if picture != null:
			var raw := picture.get_size()
			var width := minf(raw.x, raw.y * SLOT.x / SLOT.y)
			cropped = AtlasTexture.new()
			cropped.atlas = picture
			cropped.region = Rect2((raw.x - width) * 0.5, 0, width, raw.y)
			cropped.filter_clip = true
			head.scale = SLOT / cropped.region.size
		head.texture = cropped
		_rendered[index] = id
	head.visible = head.texture != null
	(head.material as ShaderMaterial).set_shader_parameter(&"defeated", _dead or not (_mask & (1 << index)))
	var label := _names[index]
	var text := Country.name_for(id)
	label.text = "\n".join(text.split("", false))
	label.visible = not id.is_empty()


func reskin(hero: String) -> void:
	for i in range(KEYS.size()):
		if _heroes[i] == hero:
			_sync_face(i, true)


func set_marking_context(live: bool, can_interact: bool) -> void:
	faction_marks.set_context(live, can_interact)


func hide_all() -> void:
	if _figure != null:
		_figure.position = _figure_home
		_figure = null
	faction_marks.reset()
	hide()
	_labels.hide()
	for i in range(KEYS.size()):
		_heroes[i] = ""
		_rendered[i] = "-"
		_faces[i].texture = null
		_names[i].text = ""
