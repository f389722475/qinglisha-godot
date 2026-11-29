extends Control
## Source intro + loop; templates supply art slots, not player/score data.
## This overlay never runs commands, saves, or plays a result from a timer.

signal dismissed
const ART := "original_pc/mvp/"
const Emblem := preload("res://presentation/original_pc/rank_emblem.gd")
const Assets := preload("res://appearance/local_resources.gd")
const Prefs := preload("res://application/client_preferences.gd")
const U := preload("res://presentation/original_pc/layout.gd")
const REF := Vector2(1334, 750)
const INK := Color("#f3ead8")
const GOLD := Color("#fce887")
const OUTLINE := Color("#510703")
const CAMPS := {"魏": ["wei", 1], "蜀": ["shu", 2], "吴": ["wu", 3], "群": ["qun", 4],
	"神": ["shen", 5], "魔": ["mo", 7]}

var _canvas: Node2D
var _intro: Node2D
var _loop: Node2D
var _intro_action: AnimationPlayer
var _loop_action: AnimationPlayer
var _close: Button
var _font: Font
var _family := ""
var _fast := false
var _opened := false
var _canvas_can_continue := false
var _continue_delay: Timer


static func scene_paths(full: bool) -> PackedStringArray:
	var folder := ART + ("full/" if full else "small/")
	return PackedStringArray([Assets.path_for(folder + "intro.tscn"), Assets.path_for(folder + "loop.tscn")])


func present(data: Dictionary, portrait: Texture2D, full_portrait: Texture2D, fast: bool, chrome: Button) -> bool:
	# Do not replace the ordinary outcome when either original clip is absent.
	var paths := scene_paths(full_portrait != null)
	var intro := load(paths[0]) as PackedScene if ResourceLoader.exists(paths[0], "PackedScene") else null
	var loop := load(paths[1]) as PackedScene if ResourceLoader.exists(paths[1], "PackedScene") else null
	if intro == null or loop == null:
		return false
	_family = "full" if full_portrait != null else "small"
	_fast = fast
	_font = Assets.get_local("original_pc/player/wenq.ttf") as Font
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	var dim := ColorRect.new()
	dim.name = "SourceMvpDim"
	dim.color = Color(0, 0, 0, 180.0 / 255.0)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	U.fit(dim, self)
	_canvas = Node2D.new()
	_canvas.name = "MvpArtwork"
	add_child(_canvas)
	_loop = loop.instantiate()
	_loop.name = "MvpLoop"
	_intro = intro.instantiate()
	_intro.name = "MvpIntro"
	_loop.hide()
	_canvas.add_child(_loop)
	_canvas.add_child(_intro)
	_intro_action = _intro.get_node("AnimationPlayer")
	_loop_action = _loop.get_node("AnimationPlayer")
	for layer in [_intro, _loop]:
		var art := full_portrait if full_portrait != null else portrait
		_make_card(layer.get_node("HeroCard"), art, data)
		if layer.has_node("HeroFlash"):
			_make_card(layer.get_node("HeroFlash"), art, data)
		_make_caption(layer, data)
	_close = Button.new();_close.name="MvpContinue";_close.text="继续结算"
	for state in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		_close.add_theme_stylebox_override(state, chrome.get_theme_stylebox(state))
	for ink in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_outline_color"]:
		_close.add_theme_color_override(ink, chrome.get_theme_color(ink))
	_close.add_theme_constant_override("outline_size", 3)
	_close.accessibility_name = "继续，返回胜负结算"
	if _font != null:
		_close.add_theme_font_override("font", _font)
	_close.add_theme_font_size_override("font_size", 22)
	_close.pressed.connect(dismissed.emit)
	add_child(_close)
	_close.focus_next = _close.get_path_to(_close)
	_close.focus_previous = _close.focus_next
	resized.connect(_arrange)
	get_window().size_changed.connect(_arrange)
	_intro_action.animation_finished.connect(_advance)
	_continue_delay = Timer.new()
	_continue_delay.one_shot = true
	_continue_delay.wait_time = 0.5
	_continue_delay.timeout.connect(func() -> void: _canvas_can_continue = true)
	add_child(_continue_delay)
	Prefs.live().motion_changed.connect(_update_motion)
	_opened = true
	_arrange()
	if _motion_enabled():
		# Let the loop share the authored clock, as the retail loop starts
		# behind the entry layer. Its content stays hidden until End.
		_loop_action.play(&"loop")
		_intro_action.play(&"intro")
		_intro_action.advance(0)
	else:
		_reveal_hold()
	focus_action()
	return true


func _motion_enabled() -> bool:
	return not _fast and Prefs.live().motion == "full"


func _advance(clip: StringName) -> void:
	if clip == &"intro" and _opened:
		_intro.hide()
		_loop.show()
		_continue_delay.start()


func _gui_input(event: InputEvent) -> void:
	if not _opened or not _canvas_can_continue:
		return
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed
			or event is InputEventScreenTouch and not event.pressed):
		accept_event()
		dismissed.emit()


func _reveal_hold() -> void:
	_canvas_can_continue = true
	_continue_delay.stop()
	_intro_action.stop()
	_intro.hide()
	_loop_action.play(&"loop")
	# Midway pose avoids the authored first-frame flash under text.
	_loop_action.seek(0.4, true)
	_loop_action.pause()
	_loop.show()


func _update_motion() -> void:
	if not _opened:
		return
	var emblem := _loop.get_node_or_null("RankSlot/RankEmblem") as Emblem
	if emblem != null:
		emblem.set_animated(_motion_enabled())
	if not _motion_enabled():
		_reveal_hold()
	elif _loop.visible and not _loop_action.is_playing():
		_loop_action.play(&"loop")


func stop() -> void:
	_opened = false
	if _intro_action != null:
		_intro_action.stop()
		_loop_action.stop()
	var rank := _loop.get_node_or_null("RankSlot/RankEmblem") as Emblem if _loop != null else null
	if rank != null:
		rank.set_process(false)
	hide()


func focus_action() -> void:
	if _opened:
		_close.grab_focus()


func _arrange() -> void:
	if not _opened or minf(size.x, size.y) < 1.0:
		return
	var fit := minf(size.x / REF.x, size.y / REF.y)
	_canvas.position = size * 0.5
	_canvas.scale = Vector2.ONE * fit
	var pixels := (get_viewport().get_stretch_transform() * get_global_transform()).get_scale().abs()
	var unit := maxf(0.1, minf(pixels.x, pixels.y))
	var dims := Vector2(maxf(180.0 * fit, 160.0 / unit), maxf(48.0 * fit, 44.0 / unit))
	_close.custom_minimum_size = Vector2.ZERO
	_close.size = dims
	_close.position = Vector2((size.x - dims.x) * 0.5, size.y - dims.y - maxf(12.0 * fit, 6.0 / unit))
	_close.add_theme_font_size_override("font_size", maxi(roundi(22.0 * fit), ceili(16.0 / unit)))


func _tex(parent: Node, value: Texture2D, rect: Rect2, cover := false) -> TextureRect:
	var node := TextureRect.new()
	node.texture = value
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_SCALE
	node.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size
	return node


func _label(parent: Node, value: String, points: int, pigment: Color, rect: Rect2) -> Label:
	var node := Label.new()
	node.text = value
	node.add_theme_font_size_override("font_size", points)
	if _font != null:
		node.add_theme_font_override("font", _font)
	node.add_theme_color_override("font_color", pigment)
	node.add_theme_color_override("font_outline_color", OUTLINE)
	node.add_theme_constant_override("outline_size", 3)
	node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	node.clip_text = true
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size
	return node


func _make_card(parent: Node, texture: Texture2D, data: Dictionary) -> void:
	var frame: Array = CAMPS.get(data.camp, ["unknow", 0])
	var card := Node2D.new()
	card.name = "PresentedPortrait"
	parent.add_child(card)
	var hero: String = data.hero_name
	if _family == "small":
		# UIChrSkinItem uses the same faction plate plus the selected small
		# portrait. Source combined scale: 1.65 × FRAME_SCALE (0.62).
		card.scale = Vector2.ONE * (1.65 * 0.62)
		var frame_tex := Assets.get_local("original_pc/player/chara_face_frame_%s.png" % frame[0]) as Texture2D
		_tex(card, frame_tex, Rect2(-87.5, -116.5, 175, 233))
		_tex(card, texture, Rect2(-55, -108, 135, 216), true).name = "Face"
		_label(card, "\n".join(hero.split("")), 18, INK, Rect2(-83, -90, 28, 166)).vertical_alignment = VERTICAL_ALIGNMENT_TOP
		if frame_tex == null:
			_label(card, data.camp, 18, GOLD, Rect2(-83, -116, 28, 24))
	else:
		card.scale = Vector2.ONE * 0.62
		# The active picture window inside the 572×742 Scale9 plate,
		# not its transparent padding or outside the colored line.
		_tex(card, texture, Rect2(-236, -336, 478, 669), true).name = "Face"
		var frame_tex := Assets.get_local(ART + "chr_detail_frame_%d.png" % int(frame[1])) as Texture2D
		if frame_tex != null:
			var patch := NinePatchRect.new()
			patch.texture = frame_tex
			patch.patch_margin_left = 120
			patch.patch_margin_right = 102
			patch.patch_margin_top = 370
			patch.patch_margin_bottom = 370
			patch.mouse_filter = MOUSE_FILTER_IGNORE
			card.add_child(patch)
			patch.position = Vector2(-286, -371)
			patch.size = Vector2(572, 742)
		_label(card, "\n".join(hero.split("")), 47, INK, Rect2(-262, -221, 62, 329)).vertical_alignment = VERTICAL_ALIGNMENT_TOP
	for i in int(data.max_stars):
		var icon := "chr_star_on.png" if i < int(data.stars) else "chr_star_off.png"
		var rect := Rect2(-76, 88 - i * 22, 21, 22) if _family == "small" else Rect2(-250, 322 - i * 47, 52, 54)
		_tex(card, Assets.get_local(ART + icon) as Texture2D, rect)


func _make_caption(layer: Node2D, data: Dictionary) -> void:
	var slot := layer.get_node("NameSlot") as Node2D
	var full := _family == "full"
	var left := -150.0 if full else -50.0
	if layer == _loop and data.has("rank_kind"):
		var rank := Emblem.mount(layer.get_node("RankSlot"), data.rank_kind, _motion_enabled()) as Emblem
		if rank != null and not full:
			rank.position.x = 50.0
	if data.has("rank_icon"):
		var rank_slot := layer.get_node("RankSlot") as Node2D
		var badge := Assets.get_local(ART + "offical_icon_%d.png" % int(data.rank_icon)) as Texture2D
		if badge != null:
			var span := badge.get_size()
			var at := Vector2.ZERO if full else Vector2(50, 0)
			_tex(rank_slot, badge, Rect2(at - span * 0.5, span)).name = "RankBadge"
	_label(slot, "玩家昵称" if data.retail else "仅统计本局公开事件", 28, Color("#d7c479"), Rect2(left, -51, 295, 33))
	var nickname := _label(slot, data.name, 43, GOLD, Rect2(left, -18, 261, 52))
	nickname.name = "PlayerName"
	if data.own:
		var span := nickname.get_theme_font("font").get_string_size(data.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 43).x
		var at := left + minf(span, 261) + 6.0
		_tex(slot, Assets.get_local(ART + "mvp_me_tag.png") as Texture2D, Rect2(at, -9, 70, 41)).name = "OwnBadge"
	if data.has("score"):
		_label(slot, "技术分：%d" % int(data.score), 32, Color("#ffd303"), Rect2(left, 35, 330, 43)).name = "TechScore"
	var y := 115.0 if full else 103.0
	for row: Dictionary in data.rows:
		_label(slot, row.label, 28, INK, Rect2(left - 42, y, 160, 36))
		var suffix := " · 遥遥领先" if row.get("best", false) else ""
		_label(slot, "%d%s" % [row.value, suffix], 28, GOLD, Rect2(left + 123, y, 250, 36))
		y += 36.0
	if not data.retail:
		# Do not announce an official winner or official score offline.
		for key in ["TitleArt", "TitleFlash"]:
			if layer.has_node(key):
				(layer.get_node(key) as CanvasItem).self_modulate.a = 0.0
		var label := _label(layer, "本局表现", 58, GOLD, Rect2(20 if full else -201, -199, 470, 108))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
