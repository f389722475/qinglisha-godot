extends Control
const Score := preload("res://presentation/original_pc/hud/opening_hand_grade.gd")
const PLATE := preload("res://assets/local/original_pc/opening_score/game_1v1_sel_avt_bg.png")
const TITLE := preload("res://assets/local/original_pc/opening_score/game_handcard_score.png")
const DIGITS := preload("res://assets/local/original_pc/opening_score/handcardscore_0.png")
const NATIVE_SIZE := Vector2(126,134)

var value := -1
var _prints: Array[int] = []
var _character := -1
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	name = "OpeningHandScore"
	mouse_filter = MOUSE_FILTER_IGNORE
	size = NATIVE_SIZE
	_rng.randomize()
	hide()


func bind_hand(hand: Array, native_character: int) -> void:
	var prints: Array[int] = []
	for card: Dictionary in hand:
		prints.append(int(card.get("native_card_id", -1)))
	if native_character == _character and prints == _prints:
		return
	_character = native_character
	_prints = prints
	value = Score.evaluate(prints, native_character, _rng.randi_range) if native_character >= 0 else -1
	visible = value >= 0
	accessibility_name = "手牌分 %d" % value if visible else ""
	queue_redraw()


func arrange(bounds: Vector2, hand_right: float, button_top: float, factor: float) -> void:
	scale = Vector2.ONE*factor
	var extent := NATIVE_SIZE*factor
	# LuckCard:L570,573,577: right edge width-400, bottom 30.
	position = Vector2(bounds.x-400.0*factor-extent.x,bounds.y-30.0*factor-extent.y)
	if position.x < hand_right+8.0*factor:
		position.y = minf(position.y,button_top-extent.y-8.0*factor)


func _draw() -> void:
	if value < 0:
		return
	draw_texture(PLATE, Vector2.ZERO)
	draw_texture(TITLE, Vector2((NATIVE_SIZE.x-TITLE.get_width())/2.0, 25.0))
	var text := str(value)
	var left := (NATIVE_SIZE.x - text.length()*25.0)/2.0
	# Original font/handcardscore.fnt: 25x30 glyphs, 25px advances.
	for i in text.length():
		var digit := text.unicode_at(i)-48
		var region := Rect2((digit%6)*25, 0 if digit<6 else 30, 25, 30)
		draw_texture_rect_region(DIGITS,Rect2(left+i*25.0,NATIVE_SIZE.y-40.0-36.0,25,30),region)
