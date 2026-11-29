extends Control
## Local hand count/limit. cardleft carries the digits and slash; cardstack
## is a different bitmap font, drawn at the original seven-tenths scale.

const PanelArt := preload("res://presentation/original_pc/player_panel.gd")
const STACK := preload("res://assets/local/original_pc/hud/cardstack.fnt")
const BADGE := preload("res://assets/local/original_pc/player/game_hccnt_bg.png")
const DESIGN := Vector2(144, 40)

var held := -1
var limit := -1
var _held_text := ""
var _limit_text := ""
var _digits := FontVariation.new()
var _limit_digits := FontVariation.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	_digits.base_font = PanelArt.COUNT_FONT
	_digits.spacing_glyph = PanelArt.COUNT_KERNING
	_limit_digits.base_font = STACK
	_limit_digits.spacing_glyph = -3


func present(count: int, maximum: int) -> void:
	if count == held and maximum == limit:
		return
	held = count
	limit = maximum
	_held_text = "%d/" % count
	_limit_text = str(maximum)
	accessibility_name = "手牌 %d 张，手牌上限 %d 张" % [count, maximum]
	queue_redraw()


func _draw() -> void:
	if held < 0:
		return
	draw_texture(BADGE, Vector2.ZERO)
	var width := _held_text.length() * PanelArt.COUNT_ADVANCE - 1 + (_held_text.length() - 1) * PanelArt.COUNT_KERNING
	draw_string(_digits, Vector2(58, 30), _held_text, HORIZONTAL_ALIGNMENT_LEFT, -1, PanelArt.COUNT_SIZE)
	draw_set_transform(Vector2(55 + width, 20), 0.0, Vector2.ONE * 0.7)
	draw_string(_limit_digits, Vector2(0, 7.5), _limit_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 27)
