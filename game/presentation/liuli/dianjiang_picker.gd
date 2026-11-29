extends Control
## Action order -> own general -> distinct opponent, following modern single/dianjiang.

signal chosen(hero: String, opponent: String, goes_first: bool)
signal back_requested
signal replay_requested

const U := preload("res://presentation/ui_kit.gd")
const S := preload("res://presentation/liuli/skin.gd")
const C := preload("res://content/identity_catalog.gd")
const HERO := preload("res://presentation/liuli/hero.tscn")

var has_replay := false
var _stage := 0
var _goes_first := true
var _hero := ""
var _sheet: TextureRect
var _stack: VBoxContainer
var _status: Label
var _order: HBoxContainer
var _scroll: ScrollContainer
var _grid: GridContainer
var _footer: HBoxContainer


func _ready() -> void:
	theme = S.theme_resource()
	set_meta("ui_theme", true)
	var table := TextureRect.new()
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	table.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	table.set_meta("game_table", true)
	U.fit(table, self)
	S.bind(table)
	_sheet = S.image("picker.dialog")
	_sheet.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_sheet)
	_stack = U.vbox(15)
	add_child(_stack)
	_stack.add_child(S.text("点将单挑 · 单将", 32, Color("#f2d792"), true))
	_status = S.text("", 23, Color("#efdbb1"), true)
	_stack.add_child(_status)
	_order = U.hbox(18)
	_order.alignment = BoxContainer.ALIGNMENT_CENTER
	_stack.add_child(_order)
	for first in [true, false]:
		var b := S.button("先手" if first else "后手", "GoFirst" if first else "GoSecond", "button.primary", Vector2(138, 49))
		_order.add_child(b)
		b.pressed.connect(_pick_order.bind(first))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	_scroll.follow_focus = true
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stack.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 20)
	_grid.add_theme_constant_override("v_separation", 14)
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_scroll.add_child(_grid)
	_footer = U.hbox(13)
	_footer.alignment = BoxContainer.ALIGNMENT_CENTER
	_stack.add_child(_footer)
	var back := S.button("上一步", "DianjiangBack", "button.secondary", Vector2(126, 45))
	var replay := S.button("录像", "DianjiangReplay", "button.secondary", Vector2(116, 45))
	_footer.add_child(back)
	_footer.add_child(replay)
	replay.disabled = not has_replay
	back.pressed.connect(_back)
	replay.pressed.connect(func() -> void: replay_requested.emit())
	_stack.add_child(S.text("使用当前原生武将和牌池；双将、竞技和联机未接入。", 17, Color("#d6bd94"), true))
	resized.connect(_arrange)
	_refresh()


func _arrange() -> void:
	if size.y < 1.0:
		return
	var wide := size.aspect() >= 1.48
	var room := Vector2(minf(size.x * 0.88, 1120.0), size.y * (0.77 if wide else 0.65))
	S.rect(_sheet, Rect2((size - room) * 0.5, room))
	var padding := clampf(minf(room.x, room.y) * 0.065, 24.0, 42.0)
	S.rect(_stack, _sheet.get_rect().grow(-padding))
	_grid.columns = mini(6 if wide else 3, maxi(1, floori(_stack.size.x / 154.0)))


func _refresh() -> void:
	_status.text = ["请选择自己的行动顺序", "请选择自己的武将", "已选 %s · 请选择对手武将" % C.hero_name(_hero)][_stage]
	_order.visible = _stage == 0
	_scroll.visible = _stage > 0
	U.clear(_grid)
	if _stage > 0:
		for id: String in C.HERO_ORDER:
			if _stage == 2 and id == _hero:
				continue
			var tile := HERO.instantiate()
			tile.name = "Dianjiang_" + id
			tile.custom_minimum_size = Vector2(122, 166)
			_grid.add_child(tile)
			tile.show_candidate(id)
			tile.pressed.connect(_pick_hero.bind(id))
	_arrange()


func _pick_order(first: bool) -> void:
	_goes_first = first
	_stage = 1
	_refresh()


func _pick_hero(hero: String) -> void:
	if _stage == 1:
		_hero = hero
		_stage = 2
		_refresh()
	elif _stage == 2 and hero != _hero:
		chosen.emit(_hero, hero, _goes_first)


func _back() -> void:
	if _stage == 0:
		back_requested.emit()
	else:
		_stage -= 1
		_refresh()
