extends Control
## HappyFightScene / HappyFightPartView room chrome; offline room selection and
## an explicitly separate bid exercise, not a matchmaking or game session.

const Local := preload("res://appearance/local_resources.gd")
const Prefs := preload("res://application/client_preferences.gd")
const BidRound := preload("res://rules/landlord_bid_round.gd")
const BidDialog := preload("res://presentation/original_pc/landlord/bid_dialog.gd")
const OpeningView := preload("res://presentation/original_pc/landlord/opening_view.gd")
const RoomBook := preload("res://presentation/original_pc/landlord/room_book_view.gd")
const DESIGN := Vector2(1334, 750)
const PART_SIZE := Vector2(1200, 600)
const ART_SIZE := Vector2(900, 554)
const ART_CENTER := DESIGN / 2 - Vector2(100, 0)
const ART_ORIGIN := ART_CENTER - ART_SIZE / 2
const TITLE_CENTER := ART_ORIGIN + Vector2(230, ART_SIZE.y - 495)
const START_CENTER := DESIGN / 2 + Vector2(PART_SIZE.x / 2 - 145, 0)
const TONE := preload("res://presentation/original_pc/corner_tone.gdshader")
const BRIGHTNESS := preload("res://presentation/original_pc/brightness_filter.gdshader")
const STOCK := "original_pc/classic/"
const ROOM_ART := "original_pc/landlord_room/"
const BID_ART := "original_pc/landlord_bid/"
const ROOM_ORDER := [3, 4, 7] # config3 and config12 sectionData2 visible entries.
const PROFILES := {
	3: {"title": "普通场", "rule": 55, "pic": 5},
	4: {"title": "至尊场", "rule": 35, "pic": 11},
	7: {"title": "时光场", "rule": 70, "pic": 5},
}
const SEAT_NAMES := ["你", "演练席一", "演练席二"]
const SCENARIO_LABELS := ["首叫", "已有一倍", "已有两倍"]

var _app: Control
var _background: TextureRect
var _corner: TextureRect
var _back: Button
var _section_card: TextureRect
var _title: Control
var _title_flash: Control
var _room: Control
var _tabs: Control
var _start: Button
var _start_layer: Control
var _rules_button: Button
var _practice_open: Button
var _opening_button: Button
var _opening: OpeningView
var _open_pool := PackedStringArray()
var _help: RoomBook
var _practice: Control
var _practice_state: Label
var _practice_bid: Label
var _seat_labels: Array[Label] = []
var _seat_figures: Array[TextureRect] = []
var _round := BidRound.new()
var _dialog: BidDialog
var _scenario := 0
var _bids := PackedInt32Array([-1, -1, -1])
var _motion: Tween
var _press_tone: ShaderMaterial
var _has_bid_art := false
var selected_section := 3


func setup(host: Control) -> void:
	name = "NativeLandlordRoom"
	_app = host
	size = DESIGN
	mouse_filter = MOUSE_FILTER_IGNORE
	_press_tone = ShaderMaterial.new()
	_press_tone.shader = BRIGHTNESS
	_background = _image(self, STOCK + "lobby_bg.jpg", DESIGN / 2, DESIGN)
	_background.name = "RoomBackdrop"
	_room = _layer(self, "RoomControls")
	_room.pivot_offset = DESIGN / 2
	# L8, L25–26, L233–234: 1200×600 part plate behind the 900×554
	# section illustration that is offset 100 left of the part center.
	var plate := NinePatchRect.new()
	plate.name = "NativePartPlate"
	plate.texture = Local.get_local(STOCK + "pub_inner_bg.png") as Texture2D
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	plate.size = PART_SIZE
	plate.position = (DESIGN - PART_SIZE) / 2
	if plate.texture:
		var border := plate.texture.get_size()/3
		for side in [SIDE_LEFT, SIDE_RIGHT]: plate.set_patch_margin(side, int(border.x))
		for side in [SIDE_TOP, SIDE_BOTTOM]: plate.set_patch_margin(side, int(border.y))
	_room.add_child(plate)
	_section_card = _image(_room, ROOM_ART + "table_activity_bg5.png", ART_CENTER, ART_SIZE)
	_section_card.name = "SectionArt"
	_title = _layer(_room, "RoomTitle")
	var title_plate := _image(_title, ROOM_ART + "mode_sec_ttl_bg2.png", TITLE_CENTER, Vector2(425, 83))
	var title := _image(_title, ROOM_ART + "lobby_activityname5.png", TITLE_CENTER - Vector2(75, 0), Vector2(282, 100))
	title.name = "ActivityTitle5"
	if title_plate.texture == null or title.texture == null:
		_label(_title, "欢乐斗地主", 33, TITLE_CENTER - Vector2(75, 0), Vector2(282, 64))
	_rules_button = _button(_title, "LandlordHelp", "查看场次规则", TITLE_CENTER + Vector2(90, 0), Vector2(54, 48), _show_help, "")
	var question := _image(_rules_button, STOCK + "pub_btn_qmark.png", _rules_button.size / 2, _rules_button.size)
	_bind_native_press(_rules_button, question)
	if question.texture == null:
		_label(_rules_button, "？", 32, _rules_button.size / 2, _rules_button.size)
	_tabs = _layer(_room, "SectionButtons")
	# Original has a server-authorized Start and alternate stock art at this
	# right-side anchor (L375–410, L805–847). Neither may start a local match.
	_start_layer = _layer(_room, "NativeStartLayer")
	_start = _button(_start_layer, "LandlordStart", "开战", START_CENTER, Vector2(288, 336), Callable())
	_start.disabled = true
	_start.tooltip_text = "未连接原服在线匹配；可使用下方的本地演练入口。"
	# L839–845: when disabled the fallback base and word use GrayFilter.
	var gray := ShaderMaterial.new()
	gray.shader = TONE
	gray.set_shader_parameter("disabled_tone", true)
	for asset in ["lobbyui_quickbtn_norma_bg.png", "lobbyui_quickbtn_normal_label.png"]:
		_image(_start, STOCK + asset, _start.size / 2, _start.size).material = gray
	_practice_open = _text_button(_start_layer, "LandlordPractice", "本地叫倍演练", Vector2(START_CENTER.x, 582), Vector2(222, 50), _show_practice)
	_open_pool = OpeningView.local_pool()
	_opening_button = _text_button(_start_layer, "LandlordOpening", "本地开局准备", Vector2(START_CENTER.x, 636), Vector2(222, 47), _show_opening)
	_build_practice()
	_corner = _image(self, STOCK + "pub_corner_bg.png", Vector2.ZERO, Vector2(214, 134))
	_corner.flip_v = true # HappyFightScene L695-719
	_back = _button(self, "Close", "返回", Vector2.ZERO, Vector2(114, 134), _go_back)
	_image(_back, STOCK + "pubbtn_back.png", Vector2(69, 55), Vector2(49, 49))
	_bind_native_press(_back, _corner)
	_help = RoomBook.new()
	add_child(_help)
	_help.setup(_app)
	_help.dismissed.connect(_go_back)
	_app.resized.connect(_relayout)
	Prefs.live().motion_changed.connect(_motion_changed)
	_relayout()
	_refresh_room(true)


func _relayout() -> void:
	var edges: Rect2 = _app._visible_area
	_background.position = edges.position
	_background.size = edges.size
	_corner.position = Vector2(edges.end.x - 114, edges.position.y)
	_back.position = _corner.position
	_help.fit(edges)


func _layer(parent: Control, id: String) -> Control:
	var layer := Control.new()
	layer.name = id
	layer.size = DESIGN
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(layer)
	return layer


func _image(parent: Control, path: String, at: Vector2, extent: Vector2) -> TextureRect:
	var image := TextureRect.new()
	image.texture = Local.get_local(path) as Texture2D
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.position = at - extent / 2
	image.size = extent
	parent.add_child(image)
	return image


func _label(parent: Control, value: String, fs: int, at: Vector2, extent: Vector2) -> Label:
	return _app._label(parent, value, fs, at, extent) as Label


func _button(parent: Control, id: String, label: String, at: Vector2, extent: Vector2, callback: Callable, cue := "MidButton") -> Button:
	return _app._hit(parent, id, label, at, extent, callback if callback.is_valid() else func(): pass,
		cue if callback.is_valid() else "", false) as Button


func _paint_button(button: Button, path: String) -> void:
	var image := _image(button, path, button.size / 2, button.size)
	image.name = "Face"
	button.button_down.connect(func(): image.modulate = Color(1.2, 1.2, 1.2))
	button.button_up.connect(func(): image.modulate = Color.WHITE)

func _bind_native_press(button: Button, image: TextureRect) -> void:
	# The original framework widget changes the filter on its face, not the label.
	button.draw.connect(func():
		var tone := _press_tone if button.get_draw_mode() in [Button.DRAW_PRESSED, Button.DRAW_HOVER_PRESSED] else null
		if image.material != tone: image.material = tone)


func _text_button(parent: Control, id: String, label: String, at: Vector2, extent: Vector2, callback: Callable) -> Button:
	var button := _button(parent, id, label, at, extent, callback)
	_paint_button(button, "original_pc/front/lobby/ui/publicui_setting_btn_bg.png")
	var text := _label(button, label, 23, extent / 2, extent)
	text.name = "Caption"
	return button


func _select(id: int) -> void:
	if id == selected_section or not PROFILES.has(id) or not _room.visible or _motion!=null:
		return
	selected_section = id
	_refresh_room(false)


func _refresh_room(first: bool) -> void:
	var cfg: Dictionary = PROFILES[selected_section]
	var art := Local.get_local(ROOM_ART + "table_activity_bg%d.png" % int(cfg.pic)) as Texture2D
	_section_card.texture = art
	set_meta("mode_id", 58)
	set_meta("rule_id", int(cfg.rule))
	_practice_open.visible = selected_section == 3
	_opening_button.visible = selected_section == 3
	_opening_button.disabled = not _has_bid_art or not OpeningView.resources_ready() or _open_pool.size() < OpeningView.MIN_POOL
	_opening_button.tooltip_text = "本机独立入座、叫倍、选将和三席牌桌预览；不联网、不自动发牌。" if not _opening_button.disabled else "本机开局素材或武将池不完整"
	_practice_open.disabled = not _has_bid_art
	_practice_open.tooltip_text = "仅单独练习叫倍，不选将、不发牌、不计入战绩。" if _has_bid_art else "本机未导入原版叫倍按钮图集"
	_practice_open.get_node("Caption").text = "本地叫倍演练" if _has_bid_art else "演练素材未导入"
	for old in _tabs.get_children():
		_tabs.remove_child(old)
		old.queue_free()
	for i in ROOM_ORDER.size():
		var id: int = ROOM_ORDER[i]
		var active := id == selected_section
		var at := Vector2(ART_ORIGIN.x + 110, 271 + 83 * i) # L497, L511, L520: 652 - (600 + 30 - (3+i)*83)
		# The selected plate overhangs its 83 px row; don't let its fade rim
		# steal input from the neighboring row.
		var hit := _button(_tabs, "Section%d" % id, PROFILES[id].title, at, Vector2(252, 79), _select.bind(id), "Label")
		hit.set_meta("section_id", id)
		hit.set_meta("selected", active)
		var face := _image(hit, STOCK + ("mode_sec_bg_on.png" if active else "mode_sec_bg_off.png"),
			hit.size / 2, Vector2(288, 119) if active else Vector2(252, 71))
		face.name = "SectionTabFace"
		_bind_native_press(hit, face)
		var word := _label(hit, PROFILES[id].title, 30, hit.size / 2, hit.size)
		word.add_theme_color_override("font_color", Color("#f5ffdf") if active else Color("#d7c09c"))
	_animate_room(first)


func _animate_room(first: bool) -> void:
	_finish_room_motion()
	if Prefs.live().motion != "full": return
	_lock_entrance(true)
	_tabs.modulate.a = 0.0
	_start_layer.modulate.a = 0.0
	if first:
		_room.modulate.a = 0.0
		_room.scale = Vector2.ONE * 0.7
		_title.modulate.a = 0.0
	_motion = create_tween().set_parallel(true)
	_motion.tween_property(_tabs, "modulate:a", 1.0, 0.2)
	# HappyFightScene L597/L610 calls the full entrance once; L316
	# enters the second beat directly when a new section is shown.
	if first:
		_motion.tween_property(_room, "modulate:a", 1.0, 0.18)
		_motion.tween_property(_room, "scale", Vector2.ONE * 1.1, 0.18)
		_motion.tween_property(_room, "scale", Vector2.ONE, 0.02).from(Vector2.ONE * 1.1).set_delay(0.18)
		_motion.chain().tween_callback(_mount_title_flash)
		_motion.parallel().tween_property(_start_layer, "modulate:a", 1.0, 0.2)
	else:
		_mount_title_flash()
		_motion.tween_property(_start_layer, "modulate:a", 1.0, 0.2)
	_motion.finished.connect(_finish_room_motion, CONNECT_ONE_SHOT)


func _mount_title_flash() -> void:
	# L908–919, L950–957: a visual-only copy includes the question mark.
	_title.modulate.a = 1.0
	_title_flash = _layer(_room, "TitleFlash")
	_title_flash.pivot_offset = TITLE_CENTER
	_image(_title_flash, ROOM_ART + "mode_sec_ttl_bg.png", TITLE_CENTER, Vector2(390, 70))
	_image(_title_flash, ROOM_ART + "lobby_activityname5.png", TITLE_CENTER - Vector2(75, 0), Vector2(282, 100))
	_image(_title_flash, STOCK + "pub_btn_qmark.png", TITLE_CENTER + Vector2(90, 0), _rules_button.size)
	var tween := _title_flash.create_tween().set_parallel(true)
	tween.tween_property(_title_flash, "modulate:a", 0.0, 0.2)
	tween.tween_property(_title_flash, "scale", Vector2(2, 2), 0.2)
	tween.finished.connect(_clear_title_flash, CONNECT_ONE_SHOT)


func _clear_title_flash() -> void:
	if is_instance_valid(_title_flash):
		_room.remove_child(_title_flash)
		_title_flash.queue_free()
	_title_flash = null


func _lock_entrance(locked: bool) -> void:
	for layer: Control in [_tabs, _start_layer, _title]:
		layer.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED if locked else MOUSE_BEHAVIOR_INHERITED
		layer.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if locked else FOCUS_BEHAVIOR_INHERITED


func _finish_room_motion() -> void:
	if _motion and _motion.is_running(): _motion.kill()
	_motion = null
	_clear_title_flash()
	_room.modulate.a = 1.0
	_room.scale = Vector2.ONE
	_title.modulate.a = 1.0
	_tabs.modulate.a = 1.0
	_start_layer.modulate.a = 1.0
	_lock_entrance(false)
	if not _help.visible and _room.visible:
		var current := _tabs.get_node_or_null("Section%d" % selected_section) as Button
		if current: current.grab_focus()


func _motion_changed() -> void:
	if Prefs.live().motion != "full" and _motion: _finish_room_motion()


func _sheet(parent: Control, extent: Vector2) -> void:
	var paper := _image(parent, "original_pc/front/login-bg.png", DESIGN / 2, extent)
	if paper.texture == null:
		var solid := ColorRect.new()
		solid.position = paper.position
		solid.size = paper.size
		solid.color = Color("#cbb790")
		solid.mouse_filter = MOUSE_FILTER_IGNORE
		parent.add_child(solid)


func _ink(parent: Control, value: String, fs: int, at: Vector2, extent: Vector2) -> Label:
	var text := _label(parent, value, fs, at, extent)
	text.add_theme_color_override("font_color", Color("#382317"))
	text.add_theme_color_override("font_outline_color", Color("#e6cf9f"))
	text.add_theme_constant_override("outline_size", 1)
	return text


func _show_help() -> void:
	var info: Dictionary = PROFILES[selected_section]
	_room.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_room.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_back.disabled = true
	_help.present(selected_section, String(info.title))


func _build_practice() -> void:
	_practice = _layer(self, "LandlordBidPractice")
	_sheet(_practice, Vector2(1050, 612))
	_ink(_practice, "本地叫倍演练", 31, Vector2(667, 158), Vector2(620, 52))
	_ink(_practice, "只练叫倍：两个演练席按预设行动，不启动牌局。", 20, Vector2(667, 208), Vector2(730, 38))
	for i in SEAT_NAMES.size():
		var x: float = 420 + i * 247.0
		_ink(_practice, SEAT_NAMES[i], 24, Vector2(x, 285), Vector2(180, 42))
		_seat_figures.append(_image(_practice, ROOM_ART + "game_figure_nong.png", Vector2(x-73, 327), Vector2(43, 47)))
		_seat_labels.append(_ink(_practice, "", 21, Vector2(x, 327), Vector2(168, 48)))
	_practice_state = _ink(_practice, "", 23, Vector2(667, 399), Vector2(720, 50))
	_practice_state.name = "BidState"
	_practice_bid = _ink(_practice, "", 21, Vector2(667, 450), Vector2(600, 47))
	_practice_bid.name = "CurrentBid"
	_dialog = BidDialog.new()
	_practice.add_child(_dialog)
	_dialog.size = DESIGN
	_dialog.chosen.connect(_commit_bid)
	for i in SCENARIO_LABELS.size():
		var x: float = 464 + i * 203.0
		_text_button(_practice, "BidCase%d" % i, SCENARIO_LABELS[i], Vector2(x, 661), Vector2(171, 47), _begin_bid.bind(i))
	_has_bid_art = true
	for asset: String in BidDialog.ART:
		if not Local.get_local(BID_ART + asset + ".png") is Texture2D:
			_has_bid_art = false
	_practice.hide()


func _show_practice() -> void:
	if selected_section != 3 or not _has_bid_art:
		return
	_room.hide()
	_practice.show()
	_begin_bid(0)


func _begin_bid(scenario: int) -> void:
	if not _practice.visible or scenario < 0 or scenario >= SCENARIO_LABELS.size():
		return
	_round.abort()
	_scenario = scenario
	_bids = PackedInt32Array([-1, -1, -1])
	var order := PackedInt32Array([0, 1, 2] if _scenario == 0 else [1, 0, 2])
	if _round.begin(order):
		_render_bid()


func _render_bid() -> void:
	var view: Dictionary = _round.view_for(0)
	var winner: int = view.landlord_seat
	var seat: int = view.active_seat
	var resolved: bool = view.phase == BidRound.Phase.RESOLVED
	var active_bid: int = view.highest_bid
	for i in SEAT_NAMES.size():
		var text := "尚未叫倍" if _bids[i] < 0 else ("放弃" if _bids[i] == 0 else "%d 倍" % _bids[i])
		if resolved:
			text = "地主" if winner == i else "农民"
		_seat_labels[i].text = text
		if resolved:
			_seat_figures[i].texture = Local.get_local(ROOM_ART + ("game_figure_zhu.png" if winner == i else "game_figure_nong.png")) as Texture2D
		_seat_figures[i].visible = resolved and _seat_figures[i].texture != null
	_practice_state.text = ("%s成为地主 · 演练结束" % SEAT_NAMES[winner]) if resolved else ("轮到你叫倍" if seat == 0 else "等待%s叫倍" % SEAT_NAMES[seat])
	_practice_bid.text = "当前最高：%d 倍" % active_bid if active_bid else "当前尚无人叫倍"
	_dialog.present(view)
	if not resolved and seat != 0:
		# A deterministic exercise, not a guess about the original server's
		# timer, first seat selection, or matchmaking.
		get_tree().create_timer(0.38).timeout.connect(_simulate_bid.bind(seat, int(view.revision), active_bid))


func _commit_bid(revision: int, value: int) -> void:
	if _practice.visible and _round.apply(0, revision, value):
		_bids[0] = value
		_render_bid()


func _simulate_bid(seat: int, revision: int, highest: int) -> void:
	if not is_inside_tree() or not _practice.visible:
		return
	var value := (_scenario if _scenario > 0 else 1) if highest == 0 else 0
	if _round.apply(seat, revision, value):
		_bids[seat] = value
		_render_bid()


func _show_opening() -> void:
	if selected_section != 3 or _opening_button.disabled or is_instance_valid(_opening):
		return
	var seed_value := randi()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			seed_value = arg.trim_prefix("--seed=").to_int()
	var page := OpeningView.new()
	add_child(page)
	move_child(page, _corner.get_index())
	if not page.setup(_app, seed_value, _open_pool):
		page.queue_free()
		return
	_opening = page
	_room.hide()


func _go_back() -> void:
	if is_instance_valid(_opening):
		if _opening.dismiss_inspection() or _opening.back_from_deal_table():
			return
		var previous := _opening
		_opening = null
		remove_child(previous)
		previous.queue_free()
		_room.show()
		_opening_button.grab_focus()
		return
	if _help.visible:
		_help.hide()
		_room.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
		_room.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		_back.disabled = false
		(_tabs.get_node("Section%d" % selected_section) as Button).grab_focus()
		return
	if _practice.visible:
		_practice.hide()
		_round.abort()
		_dialog.dismiss()
		_room.show()
		var button := _tabs.get_node("Section%d" % selected_section) as Button
		button.grab_focus()
	else:
		_app._close_overlay()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo() and (_help.visible or _practice.visible or is_instance_valid(_opening)):
		_go_back()
		get_viewport().set_input_as_handled()
