extends Control
## Local LuckCard strip: no inventory, price or server entitlement.
signal submitted(option: String, request: int, revision: int)
const ButtonArt := preload("res://presentation/original_pc/hand/decision_button.gd")
const Art := preload("res://presentation/original_pc/hand/hand_art.gd")
const Hud := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const TimeBar := preload("res://presentation/original_pc/hud/self_timebar.gd")
const HandScore := preload("res://presentation/original_pc/hud/opening_hand_score_badge.gd")

var _meter := TimeBar.new()
var _score := HandScore.new()
var _caption := Label.new()
var _replace := ButtonArt.new()
var _keep := ButtonArt.new()
var _stamp := Vector2i(-1,-1)
var _options := {}
var _font := FontVariation.new()


func _init() -> void:
	name = "OpeningHandStrip"
	mouse_filter = MOUSE_FILTER_IGNORE
	for node in [_meter, _caption, _replace, _keep, _score]:
		add_child(node)
	_button(_replace, "NativeOpeningRedraw", "换牌", true, &"game_btn_txt_change", "redraw")
	_button(_keep, "NativeOpeningKeep", "取消", false, &"game_btn_txt_cancel", "pass")
	_caption.name = "LuckCardCaption"
	_caption.mouse_filter = MOUSE_FILTER_IGNORE
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.clip_text = true
	_font.base_font = Hud.FONT
	_font.spacing_glyph = -2
	_caption.add_theme_font_override(&"font", _font)
	_caption.add_theme_color_override(&"font_color", Color("#fdd494"))
	_caption.add_theme_color_override(&"font_outline_color", Color("#302925"))
	hide()


func _button(button: ButtonArt, key: String, title: String, major: bool, word: StringName, action: String) -> void:
	button.name = key
	button.text = title
	button.set_art(major, word)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.pressed.connect(_resolve.bind(action))


func bind_request(decision: Dictionary, clock: Dictionary) -> void:
	_options.clear()
	if decision.is_empty():
		_stamp = Vector2i(-1,-1)
		_meter.bind_window({})
		_score.bind_hand([], -1)
		hide()
		return
	_stamp = Vector2i(int(decision.request_id), int(decision.revision))
	for op: Dictionary in decision.options:
		if op.action in ["redraw", "pass"]: _options[op.action] = op.id
	_replace.disabled = not _options.has("redraw")
	_keep.disabled = not _options.has("pass")
	_caption.text = "本局还可免费换牌 %d 次，取消保留当前手牌" % int(decision.get("redraw_left",0))
	_meter.bind_window(clock)
	show()


func bind_score(hand: Array, native_character: int) -> void:
	_score.bind_hand(hand, native_character)


func _resolve(action: String) -> void:
	if visible and _options.has(action):
		submitted.emit(_options[action],_stamp.x,_stamp.y)


func arrange(bounds: Vector2, hand_top: float, hand_right: float, unit: float) -> void:
	size = bounds
	var factor := minf(bounds.x/1334.0,bounds.y/750.0)
	var button_height := maxf(76.0*factor,44.0/unit)
	var major := Art.extent(&"game_btn_bg1")
	var minor := Art.extent(&"game_btn_bg2")
	var button_w := Vector2(button_height*major.x/major.y,button_height*minor.x/minor.y)
	var bar := TimeBar.DESIGN*factor
	var strip_bottom := minf(bounds.y-187.0*factor,hand_top-6.0*factor)
	# At the retail aspect, LuckCard.lua:128/139 use centers -42/+235
	# above the native caption (200 from bottom, bar center at 200.5).
	var strip_center := strip_bottom-bar.y/2.0
	var button_y := strip_center-49.5*factor-button_height/2.0
	button_y = minf(button_y,strip_center-bar.y/2.0-button_height-4.0*factor)
	var centers := Vector2(bounds.x/2.0-42.0*factor,bounds.x/2.0+235.0*factor)
	if centers.y+button_w.y/2.0 > bounds.x-8.0 or centers.y-centers.x < (button_w.x+button_w.y)/2.0+8.0:
		var gap := maxf(8.0,16.0*factor)
		var left := (bounds.x-button_w.x-button_w.y-gap)/2.0
		centers = Vector2(left+button_w.x/2.0,left+button_w.x+gap+button_w.y/2.0)
	_replace.position = Vector2(centers.x-button_w.x/2.0,button_y)
	_keep.position = Vector2(centers.y-button_w.y/2.0,button_y)
	_replace.size = Vector2(button_w.x,button_height)
	_keep.size = Vector2(button_w.y,button_height)
	_meter.scale = Vector2.ONE*factor
	_meter.position = Vector2((bounds.x-bar.x)/2.0,strip_center-bar.y/2.0)
	var points := maxi(1,roundi(24.0*factor))
	if _caption.get_theme_font_size(&"font_size") != points:
		_caption.add_theme_font_size_override(&"font_size",points)
	_caption.add_theme_constant_override(&"outline_size",maxi(1,roundi(2.0*factor)))
	var h := maxf(bar.y,_font.get_height(points)+2.0*factor)
	_caption.position = Vector2(5.0*factor,strip_center-h/2.0+0.5*factor)
	_caption.size = Vector2(bounds.x-10.0*factor,h)
	_score.arrange(bounds, hand_right, button_y, factor)
