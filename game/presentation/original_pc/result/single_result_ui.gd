extends Control
## Layout of SingleGameResultDlg's local-only controls. The parent owns the
## source animation clock and the actual retry/replay/leave actions.

const Assets := preload("res://appearance/local_resources.gd")
const U := preload("res://presentation/original_pc/layout.gd")
const ART := "original_pc/mode_results/"
const AGAIN_SIZE := Vector2(296, 127)

var tip: TextureRect
var retry: Button
var _word: TextureRect
var _text_tip: Label
var _empty_emblem: Label
var _outcome := ""
var _tip_size := Vector2.ZERO


func prepare(button: Button, outcome: String, title: String, face: Font) -> void:
	_outcome = outcome
	mouse_filter = MOUSE_FILTER_IGNORE
	retry = button
	retry.reparent(self, false)
	retry.set_anchors_preset(Control.PRESET_TOP_LEFT)
	retry.tooltip_text = "用相同开局种子和原来的对手、先后手再打一局"
	retry.accessibility_name = "再来一局"
	retry.add_theme_font_size_override(&"font_size", 26)
	var plate := Assets.get_local("original_pc/result/game_result_btn_bg.png") as Texture2D
	if plate != null:
		for state in ["normal", "hover", "pressed", "disabled"]:
			var style := StyleBoxTexture.new()
			style.texture = plate
			if state == "pressed":
				style.modulate_color = Color(0.91, 0.91, 0.91)
			elif state == "hover":
				style.modulate_color = Color(1.12, 1.12, 1.12)
			retry.add_theme_stylebox_override(state, style)
	var glyph := Assets.get_local(ART + "game_one_again.png") as Texture2D
	retry.text = "再来一局" if glyph == null else ""
	if glyph != null:
		_word = _image(glyph, "RetryWord")
		retry.add_child(_word)
	if face != null:
		retry.add_theme_font_override(&"font", face)
		retry.add_theme_color_override(&"font_color", Color("#f5e5ab"))
	var win := _outcome == "victory"
	var advice := Assets.get_local(ART + ("game_sg_result_win.png" if win else "game_sg_result_fail.png")) as Texture2D
	var words := "恭喜你获得了胜利！" if win else "不要沮丧，再接再厉！"
	if advice != null:
		tip = _image(advice, "SourceSingleTip")
		_tip_size = advice.get_size()
		tip.accessibility_name = words
		add_child(tip)
	else:
		_text_tip = _label(words, 21, face)
		_tip_size = Vector2(345, 34)
	_empty_emblem = _label(title, 42, face)
	_empty_emblem.name = "MissingEmblemTitle"
	_empty_emblem.hide()
	hide()


func _image(texture: Texture2D, label: String) -> TextureRect:
	var art := TextureRect.new()
	art.name = label
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = MOUSE_FILTER_IGNORE
	return art


func _label(words: String, points: int, face: Font) -> Label:
	var label := U.label(words, points, Color("#ffe3a0"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if face != null:
		label.add_theme_font_override(&"font", face)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(label)
	return label


func reveal(clip_loaded: bool) -> void:
	_empty_emblem.visible = not clip_loaded
	show()


func arrange(panel_size: Vector2, art_scale: float, pixels: Vector2) -> void:
	var center := panel_size.x * 0.5
	var tip_size := _tip_size * art_scale
	var advice: Control = tip if tip != null else _text_tip
	advice.size = Vector2(minf(panel_size.x * 0.90, tip_size.x), maxf(tip_size.y, 30.0 / pixels.y))
	var advice_from_bottom := 335.0 if _outcome == "victory" else 305.0
	advice.position = Vector2(center - advice.size.x * 0.5,
		panel_size.y - art_scale * advice_from_bottom - advice.size.y * 0.5)
	# Preserve the original center-bottom anchoring. When the fitted surface
	# is small, maintain the button's physical hit area rather than shrinking it.
	retry.custom_minimum_size = Vector2.ZERO
	retry.size = Vector2(minf(panel_size.x * 0.9, AGAIN_SIZE.x * art_scale), maxf(AGAIN_SIZE.y * art_scale, 44.0 / pixels.y))
	retry.position = Vector2(center - retry.size.x * 0.5, panel_size.y - 160.0 * art_scale - retry.size.y)
	if _word != null:
		_word.size = Vector2(minf(retry.size.x * 0.75, 180.0 * art_scale), minf(retry.size.y * 0.56, 52.0 * art_scale))
		_word.position = (retry.size - _word.size) * 0.5 - Vector2(0, 5.0 * art_scale)
	_empty_emblem.size = Vector2(panel_size.x, 62.0)
	_empty_emblem.position = Vector2(0, panel_size.y * 0.50 - 40.0 * art_scale - 31.0)
