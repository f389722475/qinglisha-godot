extends Control
## The stock non-interactive UIJudgeSkillDlg result. Content fits a reserved
## strip; it cannot intercept an action or stand in for a rule request.

signal result_cleared

const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Art := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const Cards := preload("res://content/identity_catalog.gd")
const ROOT := "res://assets/local/original_pc/response/"
const CHECK := "res://presentation/original_pc/response/check.tscn"
const CROSS := "res://presentation/original_pc/response/judge_fail.tscn"
const HOLD := 2.0 # UIJudgeSkillDlg:278–286; ordinary result fallback (no early hide packet offline).
const WIDE := Vector2(500, 210)
const COMPACT := Vector2(411, 182)
const BAND_MIN_HEIGHT := 18.0
const BANNER_FILL := Rect2(100.0, 72.0, 1100.0, 25.0)

var _banner: TextureRect
var _banner_fill: AtlasTexture
var _band_back: Texture2D
var _well: TextureRect
var _badge: TextureRect
var _portrait: TextureRect
var _rail: TextureRect
var _title: Label
var _summary: Label
var _rules: Label
var _card: Tile
var _check: Node2D
var _cross: Node2D
var _mark: Node2D
var _timer: Timer
var _result := {}
var _motion := false
var _shown := false
var _wide := true
var _pixels := 1.0
var _art_unit := 1.0
var _close_at := -1
var _cover := false
var _mark_at := Vector2.ZERO
var _mark_unit := 1.0


func _ready() -> void:
	z_index = 3
	mouse_filter = MOUSE_FILTER_IGNORE
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	_banner = _sprite("JudgeBanner", "banner.png")
	_band_back = _banner.texture
	_banner_fill = AtlasTexture.new()
	_banner_fill.atlas = _band_back
	_banner_fill.region = BANNER_FILL
	_banner_fill.filter_clip = true
	_well = _sprite("JudgeWell", "card-well.png")
	_rail = _sprite("JudgeTitlePlate", "vertical-label.png")
	_badge = _sprite("JudgeOwnerPlate", "portrait-ring.png")
	_portrait = _sprite("JudgeOwner", "")
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_title = _label("JudgeTitle", "判\n定\n结\n果", 28, Color("#e2e1d9"))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_constant_override("line_spacing", -2)
	_summary = _label("JudgeOutcome", "", 29, Color("#ead8af"))
	_rules = _label("JudgeRule", "", 28, Color("#e2c79e"))
	_card = Tile.new()
	add_child(_card)
	_timer = Timer.new()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(clear)
	hide()


func _sprite(key: String, file: String) -> TextureRect:
	var node := TextureRect.new()
	node.name = key
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_SCALE
	node.mouse_filter = MOUSE_FILTER_IGNORE
	if not file.is_empty():
		node.texture = load(ROOT + file) as Texture2D
	add_child(node)
	return node


func _label(key: String, word: String, points: int, ink: Color) -> Label:
	var node := Art.caption(word, points, ink)
	node.name = key
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.add_theme_color_override("font_shadow_color", Color("#262019"))
	node.add_theme_constant_override("shadow_offset_y", 1)
	add_child(node)
	return node


func show_result(entry: Dictionary, portrait: Texture2D, animated: bool, closes_on: int) -> void:
	_result = entry
	_title.text = "判\n定\n结\n果"
	_close_at = closes_on
	_motion = animated
	_shown = false
	var face: Dictionary = entry.shown
	_card.setup(face, false, false, false, true)
	_card.name = "JudgeMaterial"
	var red := bool(entry.red)
	_portrait.texture = portrait
	_summary.text = "八卦阵 · %s" % ("判定生效" if red else "判定失效")
	_summary.add_theme_color_override("font_color", Color("#e2f0c6") if red else Color("#ffddbd"))
	_rules.text = "♥♦：视为出【闪】\n♠♣：八卦阵失效"
	accessibility_name = _summary.text + "：" + _card.accessibility_name + "；" + ("视为出闪" if red else "仍需响应")
	if _mark != null:
		_mark.stop_and_hide()
	_mark = null
	_timer.stop()
	if animated:
		_mark = _effect(red)
		_mark.position = _mark_at
		_mark.scale = Vector2.ONE * _mark_unit
		_timer.start(HOLD)
	_render_state()


func show_pending(entry: Dictionary, portrait: Texture2D) -> void:
	if _result.get("pending", false) and int(_result.id) == int(entry.id):
		return
	_result = entry.duplicate()
	_result.pending = true
	_close_at = -1
	_motion = false
	_title.text = "判\n定\n牌"
	_portrait.texture = portrait
	_card.setup(entry.shown, false, false, false, true)
	_card.name = "JudgeMaterial"
	_summary.add_theme_color_override("font_color", Color("#ead8af"))
	_rules.text = "已亮出判定牌，尚未结算"
	accessibility_name = Cards.card_name(entry.effect) + " · 判定待生效：" + _card.accessibility_name
	if _mark != null:
		_mark.stop_and_hide()
	_mark = null
	_timer.stop()
	_render_state()


func _effect(red: bool) -> Node2D:
	var effect := _check if red else _cross
	if effect == null:
		var scene := load(CHECK if red else CROSS) as PackedScene
		effect = scene.instantiate() as Node2D
		effect.name = "RedCheck" if red else "BlackCross"
		effect.z_index = 1
		add_child(effect)
		# Original CSB/one-shot Spine keeps its final mark on the result
		# until the dialogue itself is hidden. Do not keep a clock running.
		effect.playback_finished.connect(func() -> void:
			if _mark == effect and _motion and visible:
				effect.show())
		if red:
			_check = effect
		else:
			_cross = effect
	return effect


func _render_state() -> void:
	visible = not _result.is_empty() and not _cover and size.x > 1.0
	if visible and _motion and not _shown and _mark != null:
		_shown = true
		_mark.play_once()


func arrange(lane: Rect2, unit_pixels: float, art_unit: float) -> void:
	_pixels = unit_pixels
	_art_unit = art_unit
	# A visual-only strip can never invade the next choice. On narrow screens
	# use the same content in a compact band, not a modal over the buttons.
	if lane.size.y * _pixels < 70.0 and lane.size.y * _pixels >= BAND_MIN_HEIGHT:
		_arrange_band(lane)
		_render_state()
		return
	_wide = lane.size.y * _pixels >= 120.0 and lane.size.x * _pixels >= 400.0
	var design := WIDE if _wide else COMPACT
	var u := minf(_art_unit, minf(lane.size.x / design.x, lane.size.y / design.y))
	if u <= 0.0 or (u * _pixels * design.y < BAND_MIN_HEIGHT):
		size.x = 0.0
		_render_state()
		return
	var extent := design * u
	# Original reference is above table center (y-up +80); fit inside the cleared lane.
	var y := clampf(lane.get_center().y - 80.0 * u,
		lane.position.y + extent.y * 0.5, lane.end.y - extent.y * 0.5)
	position = Vector2(lane.get_center().x, y) - extent * 0.5
	size = extent
	for visual: Control in [_rail, _title, _badge, _portrait, _well]:
		visual.show()
	_layout(u, design)
	_render_state()


func _arrange_band(lane: Rect2) -> void:
	var band_height := minf(lane.size.y, 39.0 / _pixels)
	size = Vector2(minf(lane.size.x, 180.0 / _pixels), band_height)
	position = lane.get_center() - size * 0.5
	for visual: Control in [_rail, _title, _badge, _portrait, _rules]:
		visual.hide()
	_banner.texture = _band_back
	_banner.position = Vector2.ZERO
	_banner.size = size
	var pad := 3.0 / _pixels
	var h := band_height - 2.0 * pad
	var u := h / Tile.FACE.y
	var card_box := Rect2(Vector2(pad, pad), Tile.FACE * u)
	_place(_well, card_box.grow(1.0 / _pixels), 1.0)
	_card.set_slot(card_box.position, card_box.size.x, u)
	var text_left := card_box.end.x + pad
	var width := maxf(1.0, size.x - text_left - pad)
	var points := ceili((12.0 if size.y * _pixels >= 29.0 else 10.0) / _pixels)
	_summary.add_theme_font_size_override("font_size", points)
	_summary.clip_text = true
	var font := _summary.get_theme_font("font")
	var red := bool(_result.get("red", false))
	var face: Dictionary = _result.shown
	var rank := " %s%s" % [Cards.SUITS[face.suit], Cards.RANKS[face.rank]]
	if _result.get("pending", false):
		_summary.text = "判定待生效" + rank
	else:
		var full := "八卦阵 · " + ("视为闪" if red else "失效") + rank
		_summary.text = full if font.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x <= width \
			else ("八卦视为闪" if red else "八卦失效") + rank
	_place(_summary, Rect2(text_left, 0.0, width, band_height), 1.0)
	_place_mark(card_box.get_center(), u * Tile.FACE.x / 124.0)


func _layout(u: float, design: Vector2) -> void:
	var center_y := design.y * 0.5 + (3.0 if _wide else 0.0)
	# Original title art is a full-line nine-slice (solid center at y=72).
	# Reuse that fill behind the bounded card/text instead of squashing the
	# entire 1334px ornament into a tiny header that leaves text in the air.
	_banner.texture = _banner_fill
	_place(_banner, Rect2(12, 12, design.x - 24, design.y - 24), u)
	var art_start := 65.0 if _wide else 39.0
	_place(_rail, Rect2(Vector2(art_start, center_y - 82.0), Vector2(45, 164)), u)
	_place(_title, Rect2(Vector2(art_start, center_y - 81.0), Vector2(45, 162)), u)
	_place(_well, Rect2(Vector2(art_start + 53.0, center_y - 90.5), Vector2(129, 181)), u)
	var card_size := Tile.FACE * (124.0 / Tile.FACE.x)
	var middle := Vector2(art_start + 117.5, center_y)
	_card.set_slot((middle - card_size * 0.5) * u, card_size.x * u, u * 124.0 / Tile.FACE.x)
	_place(_badge, Rect2(Vector2(art_start - 15.0, 2.0), Vector2(36, 36)), u)
	_place(_portrait, Rect2(Vector2(art_start - 10.0, 7.0), Vector2(26, 26)), u)
	var text_left := art_start + 196.0
	_summary.clip_text = false
	var small := u * _pixels < 0.38
	if _result.get("pending", false):
		_summary.text = Cards.card_name(_result.effect) + ("\n判定待生效" if small else " · 判定待生效")
	elif small:
		_summary.text = "八卦阵\n" + ("红 · 视为闪" if _result.get("red", false) else "黑 · 失效")
	else:
		_summary.text = "八卦阵 · %s" % ("判定生效" if _result.get("red", false) else "判定失效")
	_rules.visible = not small
	# Grow text on tiny accepted canvases without leaking into the card or
	# the action rail. Long stock explanations have a two-line compact form.
	var font := _summary.get_theme_font("font")
	for label: Label in [_title, _summary, _rules]:
		var box := Rect2(text_left, 34, design.x - text_left - 10, design.y - 68 if small else 49)
		if label == _title:
			box = Rect2(art_start, center_y - 81.0, 45, 162)
		elif label == _rules:
			box = Rect2(text_left, 88, design.x - text_left - 10, 75)
		var text_size: int = 24 if label == _rules and not _wide else 28
		var points := maxi(roundi(text_size * u), ceili(10.0 / _pixels))
		var parts := Array(label.text.split("\n", false))
		while points > 1 and (font.get_height(points) * parts.size() > box.size.y * u
				or not parts.all(func(line: String) -> bool:
					return font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points).x <= box.size.x * u)):
			points -= 1
		label.add_theme_font_size_override("font_size", points)
		label.clip_text = true
		_place(label, box, u)
	_place_mark(middle * u, u)


func _place_mark(at: Vector2, scale_unit: float) -> void:
	_mark_at = at
	_mark_unit = scale_unit
	if _mark != null:
		_mark.position = _mark_at
		_mark.scale = Vector2.ONE * _mark_unit


func _place(control: Control, box: Rect2, u: float) -> void:
	control.position = box.position * u
	control.size = box.size * u


func suppress(blocked: bool, static_motion: bool) -> void:
	var changed := _cover != blocked
	_cover = blocked
	if _mark != null and (static_motion or blocked):
		_mark.stop_and_hide()
		_shown = true
	if static_motion:
		_timer.stop()
		_motion = false
	_render_state()
	if changed and not _result.is_empty():
		result_cleared.emit()


func result_active() -> bool:
	return not _cover and not _result.is_empty()


func on_revision(revision: int) -> void:
	if not _motion and _close_at >= 0 and revision > _close_at:
		clear()


func clear() -> void:
	var had_result := not _result.is_empty()
	_result = {}
	_close_at = -1
	_timer.stop()
	if _mark != null:
		_mark.stop_and_hide()
	_mark = null
	hide()
	if had_result:
		result_cleared.emit()
