extends Button
## Shared visual seat marker from JudgeCard.lua:38–61.
## Decorative source particles never participate in deterministic play.

const ROOT := "res://assets/local/original_pc/indulgence/"
const STRIP := preload(ROOT + "seal_strip.png")
const FLAKE := preload(ROOT + "seal_particle.png")
const SUPPLY := "res://assets/local/original_pc/supply/"
const LIGHTNING := "res://assets/local/original_pc/lightning/"
const C := preload("res://content/identity_catalog.gd")
const FACE := Vector2(47, 55)
static var _frames: Dictionary[StringName, SpriteFrames] = {}
var _art: AnimatedSprite2D
var _flakes: CPUParticles2D
var _material_id := -1
var _type := &""
var _animated := false


func _ready() -> void:
	theme_type_variation = &"Flat"
	flat = true
	focus_mode = FOCUS_NONE
	mouse_filter = MOUSE_FILTER_PASS
	for state in [&"normal", &"pressed", &"hover", &"focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_art = AnimatedSprite2D.new()
	_art.name = "SealArt"
	_art.centered = true
	add_child(_art)
	resized.connect(_place)
	hide()


static func _sheet(type: StringName) -> SpriteFrames:
	if not _frames.has(type):
		var sheet := SpriteFrames.new()
		sheet.add_animation(type)
		sheet.set_animation_loop(type, true)
		sheet.set_animation_speed(type, 30.0)
		var strip: Texture2D = STRIP
		var poses := 26
		match type:
			&"bingliang":
				strip = load(SUPPLY + "seal_strip.png")
				poses = 31
			&"shandian":
				strip = load(LIGHTNING + "seal_strip.png")
				poses = 51
		for tick in poses:
			var cell := AtlasTexture.new()
			cell.atlas = strip
			cell.region = Rect2(tick % 7 * 49 + 1, floori(tick / 7.0) * 57 + 1, FACE.x, FACE.y)
			cell.filter_clip = true
			sheet.add_frame(type, cell)
		_frames[type] = sheet
	return _frames[type]


func present(face: Dictionary, animate: bool) -> void:
	visible = not face.is_empty()
	var next_id := int(face.get("id", -1))
	if visible and StringName(face.type) != _type:
		_art.stop()
		_type = face.type
		_art.sprite_frames = _sheet(_type)
		_art.animation = _type
		if _flakes != null:
			_configure_flakes()
	if next_id != _material_id:
		_art.stop()
		_material_id = next_id
		if visible:
			accessibility_name = "判定区 · %s%s %s" % [C.SUITS[face.suit], C.RANKS[face.rank], C.card_name(face.type)]
			tooltip_text = accessibility_name + "\n" + C.CARDS[face.type].desc
	_animated = animate and visible
	if _animated:
		if not _art.is_playing():
			_art.play()
		if _flakes == null and _type != &"shandian":
			_mount_flakes()
	else:
		_art.pause()
		# A still frame retains the clearest source calligraphy.
		if visible:
			var pose := 25 if _type == &"shandian" else (0 if _type == &"bingliang" else 13)
			_art.set_frame_and_progress(pose, 0.0)
	if _flakes != null:
		_flakes.emitting = _animated and _type != &"shandian"
		_flakes.visible = _flakes.emitting


func _place() -> void:
	var unit := minf(size.x / FACE.x, size.y / FACE.y)
	_art.position = size * 0.5
	_art.scale = Vector2.ONE * unit
	if _flakes != null:
		_flakes.position = _art.position + Vector2(0, -11 if _type == &"bingliang" else -12) * unit
		_flakes.scale = _art.scale


func _mount_flakes() -> void:
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_flakes = CPUParticles2D.new()
	_flakes.name = "SealParticles"
	_flakes.material = add
	_flakes.lifetime = 1.0
	_flakes.local_coords = true
	_flakes.gravity = Vector2(0, -120)
	_flakes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_flakes.emission_rect_extents = Vector2(20, 12)
	_flakes.spread = 180
	_flakes.initial_velocity_max = 0.2
	add_child(_flakes)
	_configure_flakes()


func _configure_flakes() -> void:
	var supply := _type == &"bingliang"
	_flakes.texture = load(SUPPLY + "seal_particle.png") if supply else FLAKE
	_flakes.amount = 4 if supply else 3
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0, 0.211765, 0.403922), Color(0, 0, 0.419608, 0.364706)]
		if supply else [Color(0.8, 0.137255, 0.666667), Color(0, 0, 0)])
	var sizing := Curve.new()
	sizing.add_point(Vector2(0, 1.0 if supply else 0.5))
	sizing.add_point(Vector2(1, 0.25 if supply else 1.0))
	_flakes.scale_amount_min = (8.0 if supply else 20.0) / 64.0
	_flakes.scale_amount_max = (37.0 if supply else 40.0) / 64.0
	_flakes.scale_amount_curve = sizing
	_flakes.color_ramp = gradient
	_place()
