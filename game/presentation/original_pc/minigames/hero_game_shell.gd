extends Control
## Responsive blocking surface for skill minigames. Child game draws only
## its logical field and emits a command; the enclosing battle owns the request.
signal command_ready(value: String)

const Art := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const FIELD := Vector2(1280, 600)

class Surface extends Control:
	var host: Control
	func _draw() -> void:
		host.paint(self)

var field: Surface
var stats: Label
var caption: Label
var action: Button
var textures: Dictionary = {}


func _ready() -> void:
	z_index = 60
	mouse_filter = MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.06, 0.04, 0.81)
	dim.mouse_filter = MOUSE_FILTER_STOP
	add_child(dim)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	field = Surface.new()
	field.name = "HeroGameField"
	field.host = self
	field.size = FIELD
	field.mouse_filter = MOUSE_FILTER_STOP
	field.clip_contents = true
	add_child(field)
	stats = _label(Rect2(28, 12, 1224, 47), 26)
	caption = _label(Rect2(150, 414, 980, 49), 26)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	action = Button.new()
	action.name = "HeroGameAction"
	action.position = Vector2(525, 476)
	action.size = Vector2(230, 64)
	action.add_theme_font_override("font", Art.FONT)
	action.add_theme_font_size_override("font_size", 27)
	field.add_child(action)
	resized.connect(_place)
	_place()


func _place() -> void:
	var ratio := maxf(0.05, minf((size.x - 24) / FIELD.x, (size.y - 24) / FIELD.y))
	field.position = (size - FIELD * ratio) * 0.5
	field.scale = Vector2.ONE * ratio


func _label(rect: Rect2, points: int) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", Art.FONT)
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", Color("#ffe5ad"))
	label.add_theme_color_override("font_outline_color", Color("#20170c"))
	label.add_theme_constant_override("outline_size", 5)
	field.add_child(label)
	return label


func mount_art(folder: String, files: Array[String]) -> void:
	for file: String in files:
		var path := "res://assets/local/original_pc/%s/%s" % [folder, file]
		var texture: Texture2D
		if ResourceLoader.exists(path):
			texture = load(path) as Texture2D
		elif FileAccess.file_exists(path):
			var image := Image.load_from_file(path)
			if image != null and not image.is_empty():
				texture = ImageTexture.create_from_image(image)
		if texture != null:
			textures[file] = texture


func print_at(canvas: Control, text: String, at: Vector2, font_size: int, ink := Color("#ffebbd")) -> void:
	canvas.draw_string_outline(Art.FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color("#25160b"))
	canvas.draw_string(Art.FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


func draw_art(canvas: Control, file: String, bounds: Rect2) -> bool:
	var art: Texture2D = textures.get(file)
	if art == null:
		return false
	canvas.draw_texture_rect(art, bounds, false)
	return true


func paint(_canvas: Control) -> void:
	pass
