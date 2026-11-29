extends Control
## Selection uses the current kernel's identity shuffle; it never edits the match state.

signal hero_chosen(seed_value: int, hero: String)
signal preview_role_changed(role: String)
signal back_requested
signal replay_requested

const C := preload("res://content/identity_catalog.gd")
const Kernel := preload("res://rules/match_kernel.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Rng := preload("res://rules/match_rng.gd")
const U := preload("res://presentation/ui_kit.gd")
const S := preload("res://presentation/liuli/skin.gd")
const HERO := preload("res://presentation/liuli/hero.tscn")

@export var base_seed: int = 1
@export var replay_available := false
var identity_mode := "identity"
var _seat_count := Kernel.SEATS
var _role := "random"
var _relative_seat := 0
var _free := false
var hero_pool: Array = C.HERO_ORDER
var pack_profiles := {}
var pack_portraits: Dictionary[String, Texture2D] = {}
var _pool: Array = []
var _next_swap := 5
@onready var _candidate_scroll: ScrollContainer = $CandidateScroll
@onready var _candidates: Control = $CandidateScroll/Candidates


func _ready() -> void:
	_pool = hero_pool.duplicate()
	S.bind(self)
	if Army.MODES.has(identity_mode):
		_seat_count = Army.seat_count(identity_mode)
		$Heading.text = Army.MODES[identity_mode].label + " · 选择武将"
		var example := $Seats/Position5 as Button
		for i in range(6, _seat_count + 1):
			var seat := example.duplicate() as Button
			seat.name = "Position%d" % i
			seat.text = ["六", "七", "八"][i - 6]
			$Seats.add_child(seat)
	for b: Button in $Roles.get_children():
		b.pressed.connect(_set_role.bind(String(b.name)))
	for i in range(2, maxi(5, _seat_count) + 1):
		var b := $Seats.get_node("Position%d" % i) as Button
		b.pressed.connect(_set_seat.bind(i))
	$FreeChoose.pressed.connect(func() -> void:
		_free = not _free
		$FreeChoose.text = "返回候选" if _free else "自由选将"
		_make_candidates())
	$PickerBack.pressed.connect(func() -> void: back_requested.emit())
	$LastReplay.disabled = not replay_available
	$LastReplay.pressed.connect(func() -> void: replay_requested.emit())
	for b in [$FreeChoose, $PickerBack, $LastReplay]:
		S.set_button(b, "button.primary")
	resized.connect(_arrange)
	_make_candidates()
	_refresh()


func _make_candidates() -> void:
	U.clear(_candidates)
	_candidate_scroll.scroll_vertical = 0
	var count := _pool.size() if _free else 5
	for i in range(count):
		var id := String(_pool[i])
		var tile := HERO.instantiate()
		tile.name = "Hero_" + id
		S.at(_candidates, tile, Rect2(0, 0, 122, 162))
		if pack_portraits.has(id):
			tile.portrait_overrides[id] = pack_portraits[id]
		tile.show_candidate(id, pack_profiles.get(id, {}))
		tile.pressed.connect(func() -> void: hero_chosen.emit(_resolve_seed(), id))
		if not _free:
			var swap := TextureButton.new()
			swap.name = "Swap_%d" % i
			swap.texture_normal = S.ui_texture("button.replace_candidate")
			swap.ignore_texture_size = true
			swap.stretch_mode = TextureButton.STRETCH_SCALE
			swap.tooltip_text = "更换这个候选"
			S.at(tile, swap, Rect2(tile.size.x - 27, 1, 39, 39))
			swap.pressed.connect(_swap.bind(i))
	_arrange()


func _arrange() -> void:
	var tiles := _candidates.get_children()
	if tiles.is_empty() or size.y < 1.0:
		return
	var compact := size.x / size.y < 1.47
	var gap := clampf(minf(size.x, size.y) * 0.025, 10.0, 24.0)
	var panel_w := minf(size.x - 3.0 * gap, size.x * (0.83 if compact else 0.72))
	var card_base := Vector2(122, 162)
	var viewport_w := panel_w * 0.92
	var row_w := viewport_w - _candidate_scroll.get_v_scroll_bar().get_combined_minimum_size().x
	var usable_w := row_w - gap * 1.8
	var cols := mini(tiles.size(), maxi(1, floori((usable_w + gap) / (card_base.x + gap))))
	if compact:
		cols = mini(cols, 3)
	var rows := ceili(float(tiles.size()) / cols)
	var fit_x := (usable_w - (cols - 1) * gap) / (cols * card_base.x)
	var unit := clampf(fit_x, 0.65, 1.12)
	var tile_size := card_base * unit
	var group_h := tile_size.y * rows + gap * (rows - 1)
	var visible_h := minf(group_h, size.y * 0.39)
	var panel_h := visible_h + gap * 12.7
	var panel_y := maxf(gap * 3.0, size.y - panel_h - gap * 4.2)
	var middle := size.x * 0.5
	S.rect($SelectionDialog, Rect2(middle - panel_w * 0.5, panel_y, panel_w, panel_h))
	S.rect($Heading, Rect2(middle - panel_w * 0.4, panel_y + gap * 0.25, panel_w * 0.8, gap * 2.45))
	var tiles_top := panel_y + gap * 3.45
	S.rect(_candidate_scroll, Rect2(middle - viewport_w * 0.5, tiles_top, viewport_w, visible_h))
	_candidates.custom_minimum_size.y = group_h
	for i in range(tiles.size()):
		var row := floori(float(i) / cols)
		var across := mini(cols, tiles.size() - row * cols)
		var width := across * tile_size.x + (across - 1) * gap
		var x := (row_w - width) * 0.5 + (i % cols) * (tile_size.x + gap)
		S.rect(tiles[i], Rect2(Vector2(x, row * (tile_size.y + gap)), card_base))
		tiles[i].scale = Vector2.ONE * unit
	var labels_y := tiles_top + visible_h + gap * 1.18
	var text_w := minf(420.0, panel_w - gap)
	var text_x := middle - text_w * 0.5
	S.rect($RoleCaption, Rect2(text_x, labels_y, text_w, gap * 1.6))
	S.rect($Roles, Rect2(text_x, labels_y + gap * 1.76, text_w, gap * 1.8))
	S.rect($SeatCaption, Rect2(text_x, labels_y + gap * 4.30, text_w, gap * 1.6))
	var seats_w := minf(panel_w - gap, 500.0) if _seat_count > 5 else text_w
	if _seat_count > 5:
		var slots := _seat_count - 1
		var separation := clampf(seats_w * 0.016, 3.0, 9.0)
		$Seats.add_theme_constant_override(&"separation", floori(separation))
		for seat: Button in $Seats.get_children():
			seat.custom_minimum_size.x = floorf((seats_w - separation * (slots - 1)) / slots)
			seat.add_theme_font_size_override(&"font_size", clampi(floori(seat.custom_minimum_size.x / 3.4), 12, 17))
	S.rect($Seats, Rect2(middle - seats_w * 0.5, labels_y + gap * 6.06, seats_w, gap * 1.8))
	S.rect($FreeChoose, Rect2(middle - 81.0, panel_y + panel_h + gap * 0.45, 162, gap * 2.7))
	var foot_left := maxf(gap, middle - panel_w * 0.575)
	var foot_y := minf(size.y - gap * 2.6, $FreeChoose.position.y + gap * 0.47)
	S.rect($PickerBack, Rect2(foot_left, foot_y, 73.0, gap * 1.94))
	S.rect($LastReplay, Rect2(foot_left + 73.0 + gap * 0.45, foot_y, 73.0, gap * 1.94))


func _swap(slot: int) -> void:
	var old: String = _pool[slot]
	_pool[slot] = _pool[_next_swap]
	_pool[_next_swap] = old
	_next_swap = 5 + (_next_swap - 4) % (_pool.size() - 5)
	_make_candidates()


func _set_role(role: String) -> void:
	_role = role
	if role == "zhu":
		_relative_seat = 0
	_refresh()


func _set_seat(relative: int) -> void:
	_relative_seat = 0 if _relative_seat == relative else relative
	_refresh()


func _refresh() -> void:
	for b: Button in $Roles.get_children():
		S.set_button(b, "button.pick_active" if String(b.name) == _role else "button.pick")
	for i in range(2, maxi(5, _seat_count) + 1):
		var b := $Seats.get_node("Position%d" % i) as Button
		b.disabled = i > _seat_count or _role == "zhu"
		b.tooltip_text = "当前规则为四人身份" if i > _seat_count else "相对主公的座次"
		S.set_button(b, "button.pick_active" if i == _relative_seat else "button.pick")
	preview_role_changed.emit(Kernel.identity_for_seed(_resolve_seed(), 0, identity_mode))


func current_seed() -> int:
	return _resolve_seed()


func _resolve_seed() -> int:
	if _role == "random" and _relative_seat == 0:
		return base_seed
	for step in range(4096):
		var candidate := 1 + posmod(base_seed + step - 1, Rng.STATE_COUNT)
		var role := Kernel.identity_for_seed(candidate, 0, identity_mode)
		if _role != "random" and role != _role:
			continue
		if _relative_seat > 0:
			var lord := -1
			for i in range(_seat_count):
				if Kernel.identity_for_seed(candidate, i, identity_mode) == "zhu":
					lord = i
					break
			if posmod(-lord, _seat_count) + 1 != _relative_seat:
				continue
		return candidate
	return base_seed
