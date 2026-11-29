extends Control
## UIPinDianDlg: two named card wells and the source result artwork.
## The public reveal is atomic; the pending view has no card fields at all.

signal cleared
signal chosen(option: String, request: int, revision: int)

const DialogButton := preload("res://presentation/original_pc/hand/decision_button.gd")
const TimeBar := preload("res://presentation/original_pc/hud/self_timebar.gd")
const BG := preload("res://assets/local/original_pc/harvest/wugu_background.png")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Art := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const Assets := preload("res://appearance/local_resources.gd")
const WELL := preload("res://assets/local/original_pc/response/card-well.png")
const RAIL := preload("res://assets/local/original_pc/response/vertical-label.png")
const DESIGN := Vector2(412, 253)
const TITLE_ROOT := "original_pc/hero_skill_titles/"
const ROOT := "original_pc/country_wei_completion/"

var _heading: Label
var _title_art: TextureRect
var _native_background: NinePatchRect
var _native_button: DialogButton
var _native_clock: TimeBar
var _native_prompt: Label
var _native_reply := {}
var _native := false
var _native_extra_stamps: Array[TextureRect] = []
var _names: Array[Label] = []
var _wells: Array[TextureRect] = []
var _plates: Array[TextureRect] = []
var _cards: Array[Tile] = []
var _stamps: Array[TextureRect] = []
var _timer: Timer
var _entry: Dictionary = {}
var _pending := false
var _cover := false
var _at_revision := -1
var _tween: Tween


func _ready() -> void:
	z_index = 3
	mouse_filter = MOUSE_FILTER_IGNORE
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	_native_background = NinePatchRect.new()
	_native_background.texture = BG
	_native_background.patch_margin_left = 659
	_native_background.patch_margin_right = 674
	_native_background.patch_margin_top = 72
	_native_background.patch_margin_bottom = 52
	_native_background.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_native_background)
	_native_background.hide()
	_heading = _label("CompareCaption")
	_title_art = _image("CompareTitleArt", null)
	_title_art.hide()
	for i: int in 2:
		_plates.append(_image("NamePlate%d" % i, RAIL))
		_names.append(_label("CompareName%d" % i))
		_wells.append(_image("CompareWell%d" % i, WELL))
		var tile := Tile.new()
		tile.name = "CompareFace%d" % i
		add_child(tile)
		_cards.append(tile)
		_stamps.append(_image("CompareStamp%d" % i, null))
		_native_extra_stamps.append(_image("CompareWinEcho%d" % i, null))
		_native_extra_stamps[i].hide()
	_native_button = DialogButton.make_dialog_confirm("CompareConfirm")
	_native_button.pressed.connect(func() -> void:
		if not _native_reply.is_empty():
			chosen.emit(_native_reply.id, _native_reply.request, _native_reply.revision))
	add_child(_native_button)
	_native_clock = TimeBar.new()
	_native_clock.name = "CompareClock"
	_native_clock.scale.x = 0.8
	add_child(_native_clock)
	_native_prompt = Art.overlay_caption("", 24, Color8(221, 187, 78))
	_native_prompt.add_theme_constant_override(&"outline_size", 0)
	add_child(_native_prompt)
	_timer = Timer.new()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(clear)
	hide()


func _image(key: String, texture: Texture2D) -> TextureRect:
	var art := TextureRect.new()
	art.name = key
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(art)
	return art


func _label(key: String) -> Label:
	var text := Art.overlay_caption("", 22, Color("#f7eacf"))
	text.add_theme_color_override(&"font_outline_color", Color("#32251a"))
	text.add_theme_constant_override(&"outline_size", 2)
	text.name = key
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.clip_text = true
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(text)
	return text


func pending(projection: Dictionary, who: Callable, skill_label := "") -> void:
	if _pending and _entry == projection:
		return
	reset()
	_pending = true
	_entry = projection.duplicate()
	var skill := _skill_label(projection, skill_label)
	_load_title(int(projection.get("spell", 0)))
	_heading.text = skill + " · " + ("发起方已选定，等待对方选牌" if projection.locked else "请选择用于拼点的手牌")
	_names[0].text = String(who.call(int(projection.actor)))
	_names[1].text = String(who.call(int(projection.target)))
	for text: Label in _names: text.set_meta("seat_name", text.text)
	for i: int in 2:
		_cards[i].hide()
		_stamps[i].hide()
		if _native and i == 0 and projection.locked:
			_cards[i].setup_back("已扣置的拼点牌")
			_cards[i].name = "CompareFace%d" % i
			_cards[i].show()
	accessibility_name = _heading.text + "：" + _names[0].text + "、" + _names[1].text
	_refresh()


func result(entry: Dictionary, who: Callable, animated: bool, revision: int, skill_label := "") -> void:
	reset()
	_entry = entry
	_at_revision = revision
	var skill := _skill_label(entry, skill_label)
	_load_title(int(entry.get("native_compare_spell", 0)))
	_heading.text = skill + (" · 拼点结果" if int(entry.winner) >= 0 else " · 同点数，发起方没赢")
	for i: int in 2:
		var seat := int(entry.actor) if i == 0 else int(entry.target)
		_names[i].text = String(who.call(seat))
		_names[i].set_meta("seat_name", _names[i].text)
		_cards[i].setup(entry.cards[i], false, false, false, true)
		_cards[i].name = "CompareFace%d" % i
		_cards[i].show()
		_stamps[i].texture = Assets.get_local(ROOT + ("pd_result_win00.png" if seat == int(entry.winner) else
			"pd_result_lose00.png")) as Texture2D
		_stamps[i].show()
		_stamps[i].modulate.a = 0.0 if animated else 1.0
		var echo := _native_extra_stamps[i]
		echo.texture = _stamps[i].texture if _native and seat == int(entry.winner) and animated else null
		echo.visible = echo.texture != null
		echo.modulate.a = 0.0
	accessibility_name = "%s：%s；%s" % [_heading.text, _cards[0].accessibility_name, _cards[1].accessibility_name]
	if animated:
		_tween = create_tween().set_parallel(true)
		for i in _stamps.size():
			var stamp: TextureRect = _stamps[i]
			var echo := _native_extra_stamps[i]
			# Original win00/win01 alias the same atlas rect; the former
			# reaches 125 in 1s, then the latter brightens from 125 to 255.
			if echo.visible:
				_tween.tween_property(stamp, "modulate:a", 125.0 / 255.0, 1.0)
				_tween.tween_property(echo, "modulate:a", 1.0, 1.0).from(125.0 / 255.0).set_delay(1.0)
			else:
				_tween.tween_property(stamp, "modulate:a", 1.0, 2.0 if _native else 0.18)
		_timer.start(2.1 if _native else 2.0)
	_refresh()


static func _skill_label(entry: Dictionary, supplied: String) -> String:
	if (entry.has("spell") or entry.has("native_compare_spell")) and not supplied.is_empty(): return supplied
	return String({"lieren": "烈刃", "tianyi": "天义", "shuangren": "双刃"}.get(entry.get("skill"), "驱虎"))


func bind_input(d: Dictionary, chosen_id: int, window: Dictionary, enabled: bool) -> void:
	var local := _native and _pending and d.has("pc_compare") and enabled
	_native_reply = {}
	if local:
		for op: Dictionary in d.options:
			if int(op.card) == chosen_id and chosen_id >= 0:
				_native_reply = {"id": String(op.id), "request": int(d.request_id), "revision": int(d.revision)}
				break
	mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED if local else MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED if local else FOCUS_BEHAVIOR_DISABLED
	_native_button.visible = local
	_native_button.disabled = _native_reply.is_empty()
	_native_clock.bind_window(window if local else {})
	_native_prompt.visible = local
	_native_prompt.text = String(d.get("hint", "")) if local else ""


func _load_title(spell: int) -> void:
	_native = spell > 0
	_native_background.visible = _native
	_title_art.texture = Assets.get_local(TITLE_ROOT + "%d.png" % spell) as Texture2D if spell > 0 else null
	_title_art.visible = _title_art.texture != null
	_heading.visible = not _title_art.visible


func observe_revision(revision: int) -> void:
	if not _entry.is_empty() and (_pending or (_timer.is_stopped() and revision != _at_revision)):
		clear()


func reset() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	_timer.stop()
	_entry = {}
	_at_revision = -1
	_pending = false
	for stamp: TextureRect in _native_extra_stamps:
		stamp.hide()
	bind_input({}, -1, {}, false)
	hide()


func clear() -> void:
	reset()
	cleared.emit()


func suppress(cover: bool) -> void:
	_cover = cover
	_refresh()


func _refresh() -> void:
	visible = not _cover and not _entry.is_empty() and size.x > 1.0


func arrange(lane: Rect2, pixels: float, board: Vector2) -> void:
	if _native:
		_arrange_native(board, lane.end.y)
		return
	scale = Vector2.ONE
	var u := minf(lane.size.x / DESIGN.x, minf(lane.size.y / DESIGN.y, 1.13))
	# A result layer never covers the next decision or extends into the hand.
	if u * DESIGN.y * pixels < 28.0:
		size = Vector2.ZERO
		_refresh()
		return
	size = DESIGN * u
	position = lane.get_center() - size * 0.5
	_heading.position = Vector2.ZERO
	_heading.size = Vector2(DESIGN.x, 32.0) * u
	_title_art.size = Vector2(DESIGN.x, 32.0) * u
	_heading.add_theme_font_size_override(&"font_size", maxi(1, roundi(28.0 * u)))
	for i: int in 2:
		var left := 39.0 + float(i) * 197.0
		var card_at := Vector2(left, 65.0) * u
		_plates[i].position = Vector2(left, 32.0) * u
		_plates[i].size = Vector2(Tile.FACE.x, 34.0) * u
		_plates[i].stretch_mode = TextureRect.STRETCH_SCALE
		_names[i].position = _plates[i].position
		_names[i].size = _plates[i].size
		_names[i].add_theme_font_size_override(&"font_size", maxi(1, roundi(22.0 * u)))
		_wells[i].position = card_at
		_wells[i].size = Tile.FACE * u
		_cards[i].set_slot(card_at, Tile.FACE.x * u, u)
		_stamps[i].position = card_at + Vector2(13.0, 71.0) * u
		_stamps[i].size = Vector2(110.0, 90.0) * u
	_refresh()

func _arrange_native(board: Vector2, free_bottom: float) -> void:
	# UIPinDianDlg 140–217: two 136×182 cards, with the 28px vertical
	# names to their left. The two-seat content rect is 1000×200.
	var fit := minf(board.x / 1334.0, board.y / 750.0)
	var width := board.x / fit
	var clock_height := TimeBar.DESIGN.y if _native_clock.visible else 0.0
	var input_height := (66.0 + 40.0 + clock_height) if _native_button.visible else 0.0
	var height := 290.0 + input_height
	scale = Vector2.ONE * fit
	size = Vector2(width, height)
	var top := (board.y - height * fit) * 0.5
	if not _pending:
		# Keep post-compare choices readable rather than drawing the
		# authored backdrop or the fading stamp over actionable buttons.
		top = clampf(free_bottom - height * fit, 0.0, top)
	position = Vector2(0, top)
	_native_background.size = size
	var center := width * 0.5
	_title_art.position = Vector2(center - 40, 0)
	_title_art.size = Vector2(80, 35)
	for i in 2:
		var name_x := center + (-Tile.FACE.x - 52.0 if i == 0 else 52.0)
		var at := Vector2(name_x + RAIL.get_width(), 35.0 + 16.0)
		var raw_name := _names[i].get_meta("seat_name", _names[i].text) as String
		_names[i].set_meta("seat_name", raw_name)
		_names[i].text = "\n".join(raw_name.split(""))
		_plates[i].position = Vector2(name_x - RAIL.get_width() * 0.5, at.y)
		_plates[i].size = RAIL.get_size()
		_plates[i].stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_names[i].position = _plates[i].position
		_names[i].size = _plates[i].size
		_names[i].add_theme_font_size_override(&"font_size", 28)
		_wells[i].position = at
		_wells[i].size = Tile.FACE
		_cards[i].set_slot(at, Tile.FACE.x, 1.0)
		for stamp: TextureRect in [_stamps[i], _native_extra_stamps[i]]:
			if stamp.texture == null: continue
			stamp.size = stamp.texture.get_size()
			stamp.position = at + Tile.FACE - Vector2(30, 30) - stamp.size * 0.5
	var btn_top := 35.0 + 200.0 + 20.0
	_native_button.size = _native_button.custom_minimum_size
	_native_button.position = Vector2(center - _native_button.size.x * 0.5, btn_top + (66.0 - _native_button.size.y) * 0.5)
	_native_clock.position = Vector2(center - TimeBar.DESIGN.x * 0.4, btn_top + 66.0)
	_native_prompt.position = Vector2(0, btn_top + 66.0 + clock_height)
	_native_prompt.size = Vector2(width, 40)
	_refresh()
