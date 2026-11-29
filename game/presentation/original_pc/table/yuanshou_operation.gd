extends Control
## SJOperationView:41–44,65–90; SanJunController:152–157.
## Passive decoration: the table retains ownership of hand input, clock and effects.

const CountArt := preload("res://presentation/original_pc/player_panel.gd")
const PLATE := preload("res://assets/local/original_pc/sanjun_switch/game_handlimit_ng.png")
const BADGE := preload("res://assets/local/original_pc/player/game_hccnt_bg.png")

const HAND_LEFT := 150.0 + 92.0
const HAND_RIGHT := 300.0
const HAND_HEIGHT := 138.0
const SHADE_HEIGHT := 300.0

var shade := ColorRect.new()
var counter := NinePatchRect.new()
var numbers := CounterDigits.new()


class CounterDigits extends Control:
	var held := ""
	var limit := ""
	var _digits := FontVariation.new()

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		_digits.base_font = CountArt.COUNT_FONT
		_digits.spacing_glyph = CountArt.COUNT_KERNING

	func _draw() -> void:
		draw_texture(BADGE, Vector2(50, 25 - 40) - BADGE.get_size() * 0.5)
		var points := CountArt.COUNT_SIZE
		var baseline := _digits.get_ascent(points) - _digits.get_height(points) * 0.5
		var width := _digits.get_string_size(held, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
		draw_string(_digits, Vector2(64 - width, 25 - 10 + baseline), held, HORIZONTAL_ALIGNMENT_LEFT, -1, points)
		draw_set_transform(Vector2(60, 25 - 8), 0.0, Vector2.ONE * 0.7)
		draw_string(_digits, Vector2(0, baseline), limit, HORIZONTAL_ALIGNMENT_LEFT, -1, points)


func _init() -> void:
	name = "YuanshouOperation"
	mouse_filter = MOUSE_FILTER_IGNORE
	shade.name = "FooterShade"
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	shade.color = Color(0, 0, 0, 0.3)
	add_child(shade)
	counter.name = "HandCounter"
	counter.mouse_filter = MOUSE_FILTER_IGNORE
	counter.texture = PLATE
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		counter.set_patch_margin(side, roundi(PLATE.get_width() / 3.0))
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		counter.set_patch_margin(side, roundi(PLATE.get_height() / 3.0))
	counter.size = Vector2(100, 25)
	add_child(counter)
	counter.add_child(numbers)
	counter.hide()


static func hand_rect(canvas: Vector2, unit: float, minimum_height: float) -> Rect2:
	# Keep the native gutters, but don't clip the shared row's lifted/dragged cards.
	var height := maxf(HAND_HEIGHT * unit, minimum_height)
	return Rect2(HAND_LEFT * unit, canvas.y - height, canvas.x - (HAND_LEFT + HAND_RIGHT) * unit, height)


func arrange(canvas: Vector2, unit: float) -> void:
	shade.position = Vector2(0, canvas.y - SHADE_HEIGHT * unit)
	shade.size = Vector2(canvas.x, SHADE_HEIGHT * unit)
	counter.position = Vector2(190.0 * unit, canvas.y - 115.0 * unit) - counter.size * unit * 0.5
	counter.scale = Vector2.ONE * unit


func present(held: int, limit: int) -> void:
	var held_text := "%d/" % held
	var limit_text := str(limit)
	if numbers.held == held_text and numbers.limit == limit_text:
		return
	numbers.held = held_text
	numbers.limit = limit_text
	counter.accessibility_name = "手牌 %d 张，手牌上限 %d 张" % [held, limit]
	numbers.queue_redraw()
