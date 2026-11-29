extends Control
## 如真似幻 offline mode page. Unported modes can be previewed, but cannot start a match.

signal identity_requested
signal dianjiang_requested
signal title_requested

const S := preload("res://presentation/liuli/skin.gd")
var _mode := "identity"


func _ready() -> void:
	S.bind(self)
	for row in $ModesScroll/Rows.get_children():
		row.pressed.connect(_choose.bind(String(row.name)))
	$ModeStart.pressed.connect(func() -> void:
		if _mode == "identity":
			identity_requested.emit()
		elif _mode == "single":
			dianjiang_requested.emit())
	$BackToTitle.pressed.connect(func() -> void: title_requested.emit())
	resized.connect(_arrange)
	_choose(_mode)


func refresh_theme() -> void:
	_choose(_mode)


func _choose(id: String) -> void:
	_mode = id
	$Backdrop.texture = S.ui_texture("mode.banner." + id)
	for row in $ModesScroll/Rows.get_children():
		var selected := String(row.name) == id
		var plate: TextureRect = row.get_node("Plate")
		plate.texture = S.ui_texture("mode.option_active" if selected else "mode.option")
	var playable := id in ["identity", "single"]
	$ModeStart.disabled = not playable
	$StartArt.self_modulate = Color.WHITE if playable else Color(0.68, 0.65, 0.59)
	$Unavailable.visible = id != "identity"
	$Unavailable.text = "点将单挑 · 单将验证版" if id == "single" else "此模式只移植了入口，暂未接入玩法。"
	_arrange()


func _arrange() -> void:
	if size.y < 1.0:
		return
	var compact := size.x / size.y < 1.46
	var gap := minf(size.x, size.y) * 0.035
	var list_w := clampf(size.x * (0.48 if compact else 0.273), 255.0, 450.0)
	var unit := list_w / 348.0
	var list_y := size.y * (0.15 if compact else 0.281)
	var list_left := (size.x - list_w) * 0.5 if compact else size.x * 0.084
	var list_bottom := size.y * (0.69 if compact else 1.0)
	S.rect($ModesScroll, Rect2(list_left, list_y, list_w, maxf(96.0, list_bottom - list_y)))
	$ModesScroll/Rows.add_theme_constant_override("separation", roundi(gap * 0.96))
	for row in $ModesScroll/Rows.get_children():
		var picked := String(row.name) == _mode
		row.custom_minimum_size = Vector2(0, 80.0 * unit)
		S.rect(row.get_node("Plate"), Rect2(Vector2(-4 if picked else 0, 0) * unit, Vector2(342 if picked else 320, 80) * unit))
		S.rect(row.get_node("Thumbnail"), Rect2(Vector2(13, 6) * unit, Vector2(176, 68) * unit))
		S.rect(row.get_node("Frame"), Rect2(Vector2(-1, -1) * unit, Vector2(200, 80) * unit))
		var label := row.get_node("Caption") as Label
		S.rect(label, Rect2(Vector2(202 if picked else 185, 7) * unit, Vector2(132, 64) * unit))
		label.add_theme_font_size_override("font_size", roundi(34.0 * unit))
	var center := Vector2(size.x * (0.5 if compact else 0.737), size.y * (0.83 if compact else 0.322))
	var art_size := minf(size.y * (0.60 if compact else 1.112), size.x * 0.68)
	S.rect($StartArt, Rect2(center - Vector2.ONE * art_size * 0.5, Vector2.ONE * art_size))
	S.rect($ModeStart, Rect2(center - Vector2.ONE * art_size * 0.165, Vector2.ONE * art_size * 0.33))
	S.rect($Unavailable, Rect2(center + Vector2(-185.0, art_size * 0.18), Vector2(370.0, 40.0)))
