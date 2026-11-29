extends Control
## Presents the terminal projection. No rules, saving, or commands run on the
## animation clock; the host owns all three buttons.

signal showcase_sound_requested(key: String)
signal single_leave_requested

const MvpData := preload("res://presentation/original_pc/result/mvp_data.gd")
const MvpOverlay := preload("res://presentation/original_pc/result/mvp_overlay.gd")
const C := preload("res://content/identity_catalog.gd")
const Duel := preload("res://rules/dianjiang_rules.gd")
const Supreme := preload("res://content/pc_native_1v1_table.gd")
const Army := preload("res://content/pc_military_identity.gd")
const CountryResult := preload("res://presentation/original_pc/result/country_result_data.gd")
const SingleResult := preload("res://presentation/original_pc/result/single_result_ui.gd")
const HulaoSettlement := preload("res://presentation/original_pc/result/hulao_settlement.gd")
const TONE := preload("res://presentation/original_pc/corner_tone.gdshader")
const Assets := preload("res://appearance/local_resources.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const U := preload("res://presentation/original_pc/layout.gd")
const ART := "original_pc/result/"
const DESIGN := Vector2(1334, 750)
const CLIP := &"result"
const TITLES := {"victory": "胜利", "fail": "失败", "draw": "平局"}
const STAMPS := {"victory": "win", "fail": "fail", "draw": "draw"}
const SIDE := {"lord": "主忠方", "fan": "反贼", "nei": "内奸"}
const INK := Color("#f5ebd8")
const GOLD := Color("#e8cb90")

@onready var _emblem: Node2D = $Emblem
@onready var _panel: Panel = $Panel
@onready var _content: VBoxContainer = $Panel/Content
@onready var _title: Label = $Panel/Content/Title
@onready var _detail: Label = $Panel/Content/Detail
@onready var _roster: ScrollContainer = $Panel/Content/Roster
@onready var _rows: VBoxContainer = $Panel/Content/Roster/Rows
@onready var _actions: GridContainer = $Actions
@onready var _replay_button: Button = $Actions/LastReplayResult
@onready var _restart_button: Button = $Actions/RestartMatch
@onready var _showcase_button: Button = $Actions/LocalShowcaseResult

var _outcome := ""
var _animation: AnimationPlayer
var _native_loops: Array[AnimationPlayer] = []
var _font: Font
var _body_font: Font
var _roster_has_scroll := false
var _stamps: Dictionary[String, Texture2D] = {}
var _row_text: Array[Label] = []
var _row_modes: Array[Dictionary] = []
var _fast := false
var _public_art := {}
var _report := {}
var _showcase: MvpOverlay
var _native_prelude := false
var _emblem_started := false
var _solo: SingleResult
var _hulao: HulaoSettlement
var _country := false
var _military := false
var _single_end := false
var _single_leaving := false
var _dead_crest: ShaderMaterial


func _ready() -> void:
	# Menu art and portraits are separate providers. This font is already part
	# of the original-PC presentation pack, not obtained from the active skin.
	_font = Assets.get_local("original_pc/player/wenq.ttf") as Font
	_body_font = _font
	for label in [_title, _detail]:
		_label_style(label, GOLD if label == _title else INK)
	_showcase_button.pressed.connect(func() -> void: _open_showcase(false))
	_roster.gui_input.connect(_scroll_key)
	_roster.get_v_scroll_bar().visibility_changed.connect(_update_focus_chain)
	_roster.accessibility_name = "结算名单；可用上下方向键滚动"
	resized.connect(_arrange)
	get_window().size_changed.connect(_arrange)
	set_notify_transform(true)
	Prefs.live().motion_changed.connect(_apply_motion)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_node_ready() and visible:
		_arrange()


const HulaoRoles := preload("res://presentation/original_pc/hud/hulao_roles.gd")


static func outcome_for(role: String, winner: String) -> String:
	if winner == "draw":
		return "draw"
	if (winner == "lord" and role in ["zhu", "zhong"]) or (winner in ["fan", "nei"] and winner == role):
		return "victory"
	return "fail"


func finish_sound_path() -> String:
	if _outcome.is_empty():
		return ""
	return ART + ("Fail.mp3" if _outcome == "fail" or (_solo != null and _outcome == "draw") else "Win.mp3")


func supply_settlement_art(players: Dictionary) -> void:
	_public_art = players


func result_sound_deferred() -> bool:
	return _native_prelude


func present(view: Dictionary) -> void:
	var winner := String(view.get("winner", ""))
	var players: Array = view.get("players", [])
	if visible or winner.is_empty() or players.is_empty():
		return
	var own_role := String(players[0].get("role", ""))
	var supreme:bool=view.get("mode_id")==Supreme.ID
	var duel: bool = supreme or view.get("mode_id") == Duel.ID
	var hulao: bool = view.get("mode_id") == HulaoRoles.MODE
	var brawl: bool = view.get("mode_id") == C.Midautumn.MODE
	var sanjun: bool = view.get("mode_id") == C.Events.YUANSHOU_MODE
	var replay := bool(view.get("replay", false))
	_country = view.get("mode_id") == CountryResult.MODE
	var viewer := int(view.get("viewer", 0))
	if _country:
		own_role = ""
		for p: Dictionary in players:
			if int(p.get("id", -1)) == viewer:
				own_role = String(p.get("role", ""))
				break
	_outcome = CountryResult.outcome_for(own_role, winner) if _country else outcome_for(own_role, winner)
	if hulao:_outcome=HulaoRoles.outcome(own_role,winner)
	if (brawl or sanjun) and winner!="draw":_outcome="victory" if own_role==winner else "fail"
	if supreme and winner!="draw":_outcome="victory" if Supreme.winner_seat(winner)==viewer else "fail"
	_fast = bool(view.get("fast", false))
	_title.text = TITLES[_outcome]
	var side: String = ("先手" if winner == "lord" else "后手") if duel else SIDE.get(winner, "")
	var mode := "至尊 1V1" if supreme else "点将单挑" if duel else "身份局"
	if supreme:side=Duel.role_label(players[Supreme.winner_seat(winner)].role) if Supreme.winner_seat(winner)>=0 else ""
	_military = Army.MODES.has(view.get("mode_id"))
	if _military:
		mode = Army.MODES[view.mode_id].label
	if _country:
		mode = CountryResult.mode_name(view)
		side = CountryResult.winner_label(winner)
	if hulao:
		mode = "虎牢关卡牌演练"
		side = HulaoRoles.winner_label(winner)
	if sanjun:
		mode = "统率三军·元狩"
		for p: Dictionary in players:
			if p.get("role") == winner and C.Events.is_commander(int(p.id)):
				side = C.player_name(p)
				break
	if brawl:
		mode = "幻化中秋 · 本地演练"
		for p: Dictionary in players:
			if p.get("role")==winner: side=C.player_name(p);break
	var caption := ("录像 · " if replay else "") + mode + " · 第%d轮" % int(view.get("round", 0))
	_detail.text = caption if winner == "draw" else "%s获胜 · %s" % [side, caption]
	_replay_button.visible = not replay
	_restart_button.disabled = (duel or _country or _military or hulao or brawl or sanjun) and replay
	_restart_button.tooltip_text = "回放中不能直接重开" if _restart_button.disabled else "按同样的开局种子和武将重来"
	_load_chrome()
	if hulao:
		_prepare_hulao(view)
		return
	if duel and not supreme and not replay:
		_prepare_single()
	else:
		var group := "势力" if _country else ("顺位" if duel else ("席位" if brawl or sanjun else "身份"))
		_row(["结果", group, "主将／副将" if _country else "武将", "体力", "手牌"], "", false)
		for p: Dictionary in players:
			var role: String = p.get("role", "")
			var own := int(p.get("id", -1)) == viewer
			var identity: String = Duel.role_label(role) if duel else C.ROLE_LABEL.get(role, "未知")
			if sanjun: identity=C.Events.position_label(int(p.id))
			if brawl: identity="第 %d 席" % (int(p.id)+1)
			var pair := {}
			var hero := C.player_name(p)
			if _country:
				identity = CountryResult.label_for(role)
				hero = CountryResult.generals(p)
				pair = {"crest": CountryResult.crest(role), "dead": not bool(p.get("alive", false))}
			var badge := CountryResult.outcome_for(role, winner) if _country else outcome_for(role, winner)
			if supreme and winner!="draw":badge="victory" if p.id==Supreme.winner_seat(winner) else "fail"
			if (brawl or sanjun) and winner!="draw":badge="victory" if role==winner else "fail"
			if brawl and p.get("npc",false):
				pair = {"npc":true}
				badge = ""
			_row(["NPC" if pair.get("npc",false) else "", identity, hero, "%d/%d" % [maxi(0, int(p.get("hp", 0))), int(p.get("max_hp", 0))],
				str(p.get("hand_count", 0))], badge, own, pair)
	_report = {} if brawl or sanjun else MvpData.from_notice(view)
	if _report.is_empty() and not brawl and not sanjun:
		_report = MvpData.from_local_events(view)
	var art: Dictionary = _public_art.get(_report.get("seat", -1), {})
	var paths := MvpOverlay.scene_paths(art.get("full") != null)
	_showcase_button.visible = not _report.is_empty() and ResourceLoader.exists(paths[0], "PackedScene") \
		and ResourceLoader.exists(paths[1], "PackedScene")
	_showcase_button.text = "查看 MVP" if _report.get("retail", false) else "本局表现"
	_showcase_button.tooltip_text = "查看原版通知的 MVP" if _report.get("retail", false) else "仅统计本局公开事件，不代表原版技术分"
	# Visible immediately: the host's existing focus/input blocker and
	# persistence apply even while an MVP panel temporarily covers the list.
	show()
	_arrange()
	if not (_report.get("retail", false) and _showcase_button.visible and _open_showcase(true)):
		_start_emblem()


func _prepare_hulao(view: Dictionary) -> void:
	$Veil.color = Color(0,0,0,166.0/255.0)
	_panel.hide()
	_emblem.hide()
	_hulao = HulaoSettlement.new()
	_hulao.name = "HulaoSettlement"
	U.fit(_hulao,self)
	move_child(_hulao,_actions.get_index())
	_hulao.prepare(view,_outcome,_font,_actions)
	_hulao.leave_requested.connect(single_leave_requested.emit)
	show()
	_arrange()
	_apply_motion()


func _prepare_single() -> void:
	# Local point duel uses the retail standalone visual route. It does
	# not run the original client login, reward, or online room logic.
	$Veil.color = Color(0, 0, 0, 128.0 / 255.0)
	_panel.hide()
	_actions.hide()
	_solo = SingleResult.new()
	_solo.name = "SingleModeResult"
	U.fit(_solo, self)
	_solo.prepare(_restart_button, _outcome, _title.text, _font)


func _reveal_single() -> void:
	if _solo == null or _single_end:
		return
	_single_end = true
	_solo.reveal(_animation != null)
	_actions.show()
	_arrange()
	focus_actions()


func _gui_input(event: InputEvent) -> void:
	if _solo == null or not _single_end or _single_leaving or _animation == null:
		return
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed
			or event is InputEventScreenTouch and not event.pressed):
		var art := _emblem_bounds()
		if art.has_area() and not art.has_point(event.position):
			_single_leaving = true
			accept_event()
			single_leave_requested.emit()


func _emblem_bounds() -> Rect2:
	var bounds := Rect2()
	var inverse := get_global_transform().affine_inverse()
	for node: Node in _emblem.find_children("*", "Sprite2D", true, false):
		var sprite := node as Sprite2D
		if sprite.visible and sprite.is_visible_in_tree() and sprite.texture != null:
			var rect := (inverse * sprite.global_transform) * sprite.get_rect()
			if rect.has_area():
				bounds = bounds.merge(rect) if bounds.has_area() else rect
	return bounds


func _start_emblem() -> void:
	if _emblem_started:
		return
	_emblem_started = true
	var path := Assets.path_for(ART + _outcome + ".tscn")
	Loads.live().prepare(PackedStringArray([path]), _install_clip.bind(path))


func _open_showcase(automatic: bool) -> bool:
	if _showcase != null or _report.is_empty() or not _showcase_button.visible:
		return false
	var art: Dictionary = _public_art.get(_report.seat, {})
	var overlay := MvpOverlay.new()
	overlay.name = "SourceMvp"
	U.fit(overlay, self)
	if not overlay.present(_report, art.get("face"), art.get("full"), _fast, _showcase_button):
		overlay.hide()
		overlay.queue_free()
		_showcase_button.hide()
		return false
	_showcase = overlay
	_native_prelude = automatic
	overlay.dismissed.connect(dismiss_showcase)
	_set_result_contents(false)
	showcase_sound_requested.emit("mvp_open")
	return true


func _set_result_contents(active: bool) -> void:
	$Veil.visible = active
	_panel.visible = active
	_emblem.visible = active
	_actions.visible = active


func dismiss_showcase() -> bool:
	if _showcase == null:
		return false
	showcase_sound_requested.emit("mvp_close")
	_showcase.stop()
	_showcase.queue_free()
	_showcase = null
	_set_result_contents(true)
	_arrange()
	if _native_prelude:
		_native_prelude = false
		_start_emblem()
		showcase_sound_requested.emit("pc_finish_" + ("fail" if _outcome == "fail" else "win"))
		focus_actions()
	else:
		_showcase_button.grab_focus()
	return true


func _load_chrome() -> void:
	var frame := Assets.get_local(ART + "game_result_bg.png") as Texture2D
	if frame != null:
		_panel.add_theme_stylebox_override("panel", _patch(frame, Vector4(78, 66, 78, 30), Vector4.ZERO, Color.WHITE))
	else:
		push_error("Missing retail game_result_bg.png");_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var button := Assets.get_local(ART + "game_result_btn_bg.png") as Texture2D
	for b: Button in _actions.get_children():
		if _font != null:
			b.add_theme_font_override("font", _font)
		for state in ["normal", "hover", "pressed", "disabled"]:
			var tint: Color = {"normal": Color("#f0e5c5") if b == _restart_button else Color("#c8baa2"),
				"hover": Color("#fff1bd"), "pressed": Color("#aaa08b"), "disabled": Color("#726c63")}[state]
			var style: StyleBox
			if button != null:
				# The atlas frame includes a generous transparent padding and
				# an elongated drop shadow. Fit the real bevel to the target.
				var patch := _patch(button, Vector4(30, 16, 30, 17), Vector4(10, 0, 10, 0), tint)
				patch.region_rect = Rect2(16, 9, 264, 92)
				style = patch
			else:
				style = StyleBoxEmpty.new()
			b.add_theme_stylebox_override(state, style)
		b.add_theme_stylebox_override("focus", U.box(Color.TRANSPARENT, GOLD, 6, 0, 2))
		for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			b.add_theme_color_override(state, INK)
		b.add_theme_color_override("font_disabled_color", Color("#b2a58d"))
		b.add_theme_color_override("font_outline_color", Color("#211c16"))
		b.add_theme_constant_override("outline_size", 3)
	for id: String in STAMPS:
		_stamps[id] = Assets.get_local(ART + "game_result_pref_" + STAMPS[id] + ".png") as Texture2D


func _patch(texture: Texture2D, cut: Vector4, inset: Vector4, tint: Color) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.modulate_color = tint
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, cut[side])
		style.set_content_margin(side, inset[side])
	return style


func _label_style(label: Label, colour: Color) -> void:
	if _font != null:
		label.add_theme_font_override("font", _font)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_color_override("font_shadow_color", Color("#19140f"))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _row(cells: Array[String], badge: String, own: bool, pair := {}) -> void:
	var header := badge.is_empty() and not bool(pair.get("npc",false))
	var plate := PanelContainer.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", U.box(Color("#1c1812b8") if header else
		(Color("#6a543ccf") if own else Color("#4c4033a3")), Color.TRANSPARENT, 3))
	_rows.add_child(plate)
	var row := U.hbox(3)
	plate.add_child(row)
	var ratios := [0.7, 1.30, 1.45, 0.76, 0.68]
	var columns: Array[Control] = []
	var labels: Dictionary[int, Label] = {}
	for i in range(cells.size()):
		var cell := Control.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		cell.size_flags_stretch_ratio = ratios[i]
		row.add_child(cell)
		columns.append(cell)
		if i == 0 and _stamps.get(badge) != null:
			var art := TextureRect.new()
			art.texture = _stamps[badge]
			art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			art.accessibility_name = TITLES[badge]
			U.fit(art, cell)
		else:
			var label := Label.new()
			label.text = TITLES[badge].left(1) if i == 0 and not badge.is_empty() else cells[i]
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			label.accessibility_name = ("体力 " if i == 3 else ("手牌 " if i == 4 else "")) + cells[i]
			_label_style(label, GOLD if header else INK)
			U.fit(label, cell)
			_row_text.append(label)
			labels[i] = label
	if pair.has("crest") and not String(pair.crest).is_empty():
		var crest := Assets.get_local(pair.crest) as Texture2D
		if crest != null:
			var figure := TextureRect.new()
			figure.name = "CountryCrest"
			figure.texture = crest
			figure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			figure.mouse_filter = MOUSE_FILTER_IGNORE
			figure.accessibility_name = "势力 " + cells[1]
			columns[1].add_child(figure)
			figure.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
			figure.offset_left = 3
			figure.offset_right = 35
			figure.offset_top = -18
			figure.offset_bottom = 18
			(labels[1] as Label).offset_left = 36
			if pair.dead:
				if _dead_crest == null:
					_dead_crest = ShaderMaterial.new()
					_dead_crest.shader = TONE
					_dead_crest.set_shader_parameter("disabled_tone", true)
				figure.material = _dead_crest
	var stats := U.label("体力/手牌" if header else "%s · %s" % [cells[3], cells[4]], 18, GOLD if header else INK)
	stats.accessibility_name = stats.text if header else "体力 %s，手牌 %s" % [cells[3], cells[4]]
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stats.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stats.hide()
	U.fit(stats, columns[3])
	_row_text.append(stats)
	_row_modes.append({"columns": columns, "labels": labels, "stats": stats, "row": plate,
		"identity": cells[1] + ("·我" if own else ""), "compact": (cells[1] + " " + cells[2] if not header
			else ("势力/武将" if _country else "身份/武将"))})


func _arrange() -> void:
	if not visible or size.x < 1.0 or size.y < 1.0:
		return
	if _hulao != null:
		_hulao.arrange()
		return
	var pixels := (get_viewport().get_stretch_transform() * get_global_transform()).get_scale().abs()
	var drawn := size * pixels
	if minf(drawn.x, drawn.y) < 1.0:
		return
	if _solo != null:
		_arrange_single(pixels, drawn)
		return
	# Constrain the panel in fitted-surface pixels so labels and actions don't
	# collapse with the desktop table scale in a narrow aspect preset.
	var density := clampf(drawn.y / DESIGN.y, 0.78, 2.6)
	var unit := Vector2.ONE * density / pixels
	var space := size / unit
	var narrow := space.x < 444.0
	var side_margin := 5.0 if narrow else 16.0
	var panel_w := minf(space.x - side_margin * 2.0, 690.0)
	var left := (space.x - panel_w) * 0.5
	var action_w := minf(panel_w, 590.0 if _showcase_button.visible else 486.0)
	var action_count := (2 if not _replay_button.visible else 3) + int(_showcase_button.visible)
	var columns := mini(action_count, clampi(floori((action_w + 8.0) / 128.0), 1, 4))
	var action_h := maxf(52.0, ceilf(44.0 / density))
	var action_rows := ceili(float(action_count) / columns)
	var actions_top := space.y - 9.0 - (action_h * action_rows + 7.0 * (action_rows - 1))
	_actions.scale = unit
	_actions.columns = columns
	for b: Button in _actions.get_children():
		b.custom_minimum_size = Vector2(floorf((action_w - 8.0 * (columns - 1)) / columns), action_h)
		b.add_theme_font_size_override("font_size", 21 if not narrow else 19)
		_set_font(b, _body_font if narrow else _font, "font")
	_actions.position = Vector2((space.x - action_w) * 0.5, actions_top) * unit
	_actions.size = Vector2(action_w, space.y - 9.0 - actions_top)

	var emblem_scale := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	var emblem_at := Vector2(size.x * 0.5, size.y * 0.5 - emblem_scale * 115.0)
	var body_top := emblem_at.y / unit.y + 124.0 * emblem_scale / unit.y
	if _country:
		# Two generals per seat take more vertical space than the identity
		# rows. Give the roster more of the fitted surface before scrolling.
		body_top = minf(space.y * 0.365, maxf(space.y * 0.22, actions_top - 386.0))
		var full_span := 760.0 if _outcome == "victory" else 448.0
		emblem_scale = minf(emblem_scale, minf(size.x * 0.67 / full_span, body_top * unit.y / 365.0))
		emblem_at.y = body_top * 0.63 * unit.y
	elif _military:
		# Prefer enough rows to show both camps at once; the existing
		# scroll area handles windows with less vertical room.
		var wanted := _rows.get_child_count() * 35.0 + 115.0
		body_top = minf(body_top, maxf(space.y * 0.22, actions_top - wanted - 10.0))
		var full_span := 760.0 if _outcome == "victory" else 448.0
		emblem_scale = minf(emblem_scale, minf(size.x * 0.67 / full_span, body_top * unit.y / 278.0))
		emblem_at.y = body_top * 0.53 * unit.y
	elif narrow or actions_top - body_top < 290.0:
		body_top = clampf(actions_top - 255.0, space.y * 0.22, space.y * 0.36)
		var full_span := 760.0 if _outcome == "victory" else 448.0 # the terminal ribbon / plaque at native unit size
		emblem_scale = minf(size.x * 0.67 / full_span, body_top * unit.y / 278.0)
		emblem_at.y = body_top * 0.53 * unit.y
	_emblem.position = emblem_at
	_emblem.scale = Vector2.ONE * emblem_scale
	_panel.scale = unit
	_panel.position = Vector2(left, body_top) * unit
	var trim := maxf(12.0, minf(28.0, panel_w * 0.055))
	_content.offset_left = trim
	_content.offset_right = -trim
	var roster_wanted := _rows.get_child_count() * (56.0 if _country else 35.0)
	var available_h := actions_top - body_top - 10.0
	var body_height := minf(available_h, roster_wanted + (96.0 if narrow else 115.0))
	_panel.size = Vector2(panel_w, maxf(92.0, body_height))
	_title.add_theme_font_size_override("font_size", 28 if not narrow else 25)
	_detail.add_theme_font_size_override("font_size", 18 if not narrow else 17)
	_set_font(_title, _body_font if narrow else _font, "font")
	_set_font(_detail, _body_font, "font")
	for data in _row_modes:
		var row: PanelContainer = data.row
		var cells: Array = data.columns
		var labels: Dictionary = data.labels
		var stat: Label = data.stats
		cells[2].visible = not narrow
		cells[4].visible = not narrow
		cells[0].size_flags_stretch_ratio = 0.56 if narrow else 0.70
		cells[1].size_flags_stretch_ratio = 1.48 if narrow else 1.30
		cells[3].size_flags_stretch_ratio = 1.0 if narrow else 0.76
		labels[1].text = data.compact if narrow else data.identity
		labels[1].accessibility_name = data.identity + " " + labels[2].text if narrow else data.identity
		stat.visible = narrow
		labels[3].visible = not narrow
		row.custom_minimum_size.y = 54 if _country else 33
	for text in _row_text:
		text.add_theme_font_size_override("font_size", 18 if not narrow else 17)
		_set_font(text, _body_font, "font")
	_update_focus_chain.call_deferred()


func _arrange_single(pixels: Vector2, drawn: Vector2) -> void:
	var art_scale := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	_emblem.position = size * 0.5 - Vector2(0, 40.0 * art_scale)
	_emblem.scale = Vector2.ONE * art_scale
	_solo.arrange(size, art_scale, pixels)
	# Replay and explicit exit are local additions, not part of the
	# retail "join online" prompt. Keep them below the native retry art.
	var density := clampf(drawn.y / DESIGN.y, 0.78, 1.22)
	var unit := Vector2.ONE * density / pixels
	var space := size / unit
	var width := minf(326.0, space.x - 16.0)
	var height := maxf(46.0, ceilf(44.0 / density))
	var columns := 2 if width >= 230.0 else 1
	var stack := height * (3 - columns) + (7.0 if columns == 1 else 0.0)
	_actions.columns = columns
	_actions.scale = unit
	for b: Button in [_replay_button, $Actions/FinishedLeave]:
		b.custom_minimum_size = Vector2(floorf((width - 8.0 * (columns - 1)) / columns), height)
		b.add_theme_font_size_override(&"font_size", 19)
	_actions.position = Vector2((space.x - width) * 0.5, space.y - stack - 14.0) * unit
	_actions.size = Vector2(width, stack)
	_update_focus_chain.call_deferred()


func _set_font(control: Control, font: Font, key: StringName) -> void:
	if font != null:
		control.add_theme_font_override(key, font)


func _install_clip(loaded: Dictionary, path: String) -> void:
	if not is_visible_in_tree() or is_queued_for_deletion():
		return
	var scene := loaded.get(path) as PackedScene
	if scene == null:
		_reveal_single()
		return
	var pose := scene.instantiate()
	_emblem.add_child(pose)
	_animation = pose.get_node("AnimationPlayer") as AnimationPlayer
	if _solo != null:
		_animation.animation_finished.connect(func(clip: StringName) -> void:
			if clip == CLIP:
				_reveal_single(), CONNECT_ONE_SHOT)
	_animation.play(CLIP)
	_animation.advance(0)
	_native_loops.clear()
	for child in pose.get_children():
		if child is AnimationPlayer and child.is_in_group(&"result_native_loop"):
			_native_loops.append(child)
			child.play(&"idle")
			child.advance(0)
	_apply_motion()


func _apply_motion() -> void:
	if _hulao != null and (_fast or Prefs.live().motion != "full"):
		_hulao.skip_motion()
	if _animation != null and (_fast or Prefs.live().motion != "full"):
		var duration := _animation.get_animation(CLIP).length
		_animation.seek(duration, true)
		_animation.pause()
		_reveal_single()
	for loop in _native_loops:
		if not is_instance_valid(loop):
			continue
		if _fast or Prefs.live().motion != "full":
			loop.seek(fposmod(1.5, loop.get_animation(&"idle").length), true)
			loop.pause()
		elif not loop.is_playing():
			loop.play(&"idle")


func _update_focus_chain() -> void:
	if not is_visible_in_tree():
		return
	var scroll := _solo == null and _roster.get_v_scroll_bar().visible
	if _roster_has_scroll and not scroll and _roster.has_focus():
		focus_actions()
	_roster_has_scroll = scroll
	_roster.focus_mode = FOCUS_ALL if scroll else FOCUS_NONE
	_roster.get_v_scroll_bar().focus_mode = FOCUS_NONE
	var enabled: Array[Control] = []
	if scroll:
		enabled.append(_roster)
	enabled.append_array(_enabled_actions())
	for i in range(enabled.size()):
		var b := enabled[i]
		b.focus_next = b.get_path_to(enabled[(i + 1) % enabled.size()])
		b.focus_previous = b.get_path_to(enabled[posmod(i - 1, enabled.size())])
		b.focus_neighbor_left = b.focus_previous
		b.focus_neighbor_right = b.focus_next
		b.focus_neighbor_top = b.focus_previous
		b.focus_neighbor_bottom = b.focus_next


func _scroll_key(event: InputEvent) -> void:
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		_roster.scroll_vertical += -33 if event.is_action_pressed("ui_up") else 33
		_roster.accept_event()


func _enabled_actions() -> Array[Button]:
	var enabled: Array[Button] = []
	if _solo != null:
		if not _single_end:
			return enabled
		if _restart_button.is_visible_in_tree() and not _restart_button.disabled:
			enabled.append(_restart_button)
	for b: Button in _actions.get_children():
		if b.visible and not b.disabled:
			enabled.append(b)
	return enabled


func focus_actions() -> void:
	if _hulao != null and not _hulao.detail_open():
		_hulao.focus_summary()
		return
	if _showcase != null:
		_showcase.focus_action()
		return
	var enabled := _enabled_actions()
	if not enabled.is_empty():
		enabled.front().grab_focus()
