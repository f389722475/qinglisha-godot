extends Control
## Uses the configured 手杀MVP settlement table and ribbon; it reports only available offline stats.

const C := preload("res://content/identity_catalog.gd")
const Duel := preload("res://rules/dianjiang_rules.gd")
const S := preload("res://presentation/liuli/skin.gd")
const U := preload("res://presentation/ui_kit.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Chrome := preload("res://appearance/ui_theme_library.gd")
const Loads := preload("res://presentation/visual_loads.gd")

var _word_tween: Tween


func _ready() -> void:
	S.bind(self)
	for b in $Actions.get_children():
		S.set_button(b, "button.primary")
	resized.connect(_arrange)
	Prefs.live().motion_changed.connect(_clear_word)
	_arrange()


func _arrange() -> void:
	if size.y < 1.0:
		return
	var compact := size.x / size.y < 1.42
	var panel_w := size.x * (0.88 if compact else 0.67)
	var panel_h := minf(size.y * 0.81, panel_w * (0.96 if compact else 0.70))
	var area := Rect2((size.x - panel_w) * 0.5, maxf(size.y * 0.031, (size.y - panel_h) * 0.17), panel_w, panel_h)
	S.rect($Panel, area)
	var rail := panel_w * (0.18 if compact else 0.285)
	S.rect($Panel/Ribbon, Rect2(panel_w * 0.025, -panel_h * 0.012, rail - panel_w * 0.035, panel_h * 0.94))
	S.rect($Panel/RibbonInfo, Rect2(panel_w * 0.05, panel_h * 0.08, rail - panel_w * 0.06, panel_h * 0.38))
	$Panel/RibbonInfo.visible = rail > 184
	S.rect($Panel/Title, Rect2(rail + panel_w * 0.022, panel_h * 0.057, panel_w - rail - panel_w * 0.07, panel_h * 0.08))
	S.rect($Panel/Rows, Rect2(rail + panel_w * 0.022, panel_h * 0.16, panel_w - rail - panel_w * 0.07, panel_h * 0.68))
	var effect := Vector2(panel_w * 0.78, panel_h * 0.49)
	S.rect($Panel/ResultWord, Rect2((area.size - effect) * 0.5, effect))
	S.rect($Actions, Rect2(size.x * 0.18, minf(size.y * 0.904, size.y - 52.0), size.x * 0.64, 49.0))


func present(view: Dictionary) -> void:
	var win: String = view.winner
	var role: String = view.players[0].role
	var draw := win == "draw"
	var duel: bool = view.get("mode_id") == Duel.ID
	var won := _on_winning_side(role, win)
	var side: String = ("先手" if win == "lord" else "后手") if duel else {"lord": "主忠方", "fan": "反贼", "nei": "内奸"}.get(win, "")
	$Panel/Title.text = "对局平局" if draw else "%s胜利 · 你%s" % [side, "获胜" if won else "落败"]
	$Panel/ResultWord.texture = S.ui_texture("result.emblem.tie" if draw else ("result.emblem.victory" if won else "result.emblem.fail"))
	$Panel/RibbonInfo.text = "%s\n\n对局轮次：%s\n你的身份：%s" % [
		"点将单挑" if duel else "单机身份", view.round, Duel.role_label(role) if duel else C.ROLE_LABEL.get(role, "未知")]
	$Actions/LastReplayResult.disabled = bool(view.replay)
	$Actions/RestartMatch.disabled = duel and bool(view.replay)
	get_viewport().gui_release_focus()
	U.clear($Panel/Rows)
	_row(["顺序" if duel else "阵营", "玩家", "武将", "体力", "手牌"], "", Color("#302921a0"))
	for p: Dictionary in view.players:
		var colour := Color("#514536da") if draw else (Color("#146473da") if _on_winning_side(p.role, win) else Color("#601f19cd"))
		_row([Duel.role_label(p.role) if duel else "", "本人" if int(p.id) == 0 else "人机%d号" % int(p.id), C.player_name(p), "%d/%d" % [maxi(0, int(p.hp)), p.max_hp], str(p.hand_count)], "" if duel else p.role, colour)
	show()
	_prepare_art()
	_clear_word()
	var motion: String = Prefs.live().motion
	if motion == "off":
		return
	var lite := motion == "reduced" or bool(view.fast)
	$Panel/ResultWord.modulate.a = 1.0
	$Panel/ResultWord.show()
	_word_tween = create_tween()
	_word_tween.tween_interval(0.32 if lite else 0.85)
	_word_tween.tween_property($Panel/ResultWord, "modulate:a", 0.0, 0.20 if lite else 0.40)
	_word_tween.tween_callback($Panel/ResultWord.hide)


func _prepare_art() -> void:
	var theme_id: String = Prefs.live().ui_theme
	var frame := Chrome.asset_path("result.Panel.Frame", theme_id) if $Panel/Frame.texture == null else ""
	var ribbon := Chrome.asset_path("result.Panel.Ribbon", theme_id) if $Panel/Ribbon.texture == null else ""
	$Panel/FrameFallback.visible = $Panel/Frame.texture == null
	Loads.live().prepare(PackedStringArray([frame, ribbon]), _finish_art.bind(frame, ribbon))


func _finish_art(art: Dictionary, frame: String, ribbon: String) -> void:
	if not is_inside_tree():
		return
	if not frame.is_empty():
		$Panel/Frame.texture = art.get(frame) as Texture2D
	if not ribbon.is_empty():
		$Panel/Ribbon.texture = art.get(ribbon) as Texture2D
	$Panel/FrameFallback.visible = $Panel/Frame.texture == null


func _clear_word() -> void:
	if _word_tween != null and _word_tween.is_valid():
		_word_tween.kill()
	$Panel/ResultWord.hide()


func _row(cells: Array[String], role: String, colour: Color) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.y = 37
	panel.add_theme_stylebox_override("panel", U.box(colour, Color.TRANSPARENT, 5))
	$Panel/Rows.add_child(panel)
	var row := U.hbox(5)
	panel.add_child(row)
	for i in range(cells.size()):
		var cell: Control
		if i == 0 and not role.is_empty():
			cell = S.image("role.%s" % role, Vector2(30, 33))
		else:
			cell = S.text(cells[i], 18, Color("#ebddba"), true)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_stretch_ratio = 1.5 if i == 1 or i == 2 else 1.0
		row.add_child(cell)


func _on_winning_side(role: String, winner: String) -> bool:
	return (winner == "lord" and role in ["zhu", "zhong"]) or (winner != "draw" and winner == role)
