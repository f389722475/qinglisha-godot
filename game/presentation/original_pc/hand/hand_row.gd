extends Control
## Runs on hand diffs, selection changes and scroll viewport resize, not per frame.

const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const UNIT := 0.77
const PAD := 10.0
const REST_Y := (Tile.LIFT + 13.0 + 2.0) * UNIT
const HEIGHT := REST_Y + (Tile.FACE.y + 8.0) * UNIT
const PANEL_HEIGHT := ceilf(HEIGHT + 61.0) # Hand count, margins and the optional scrollbar.
const MIN_SCREEN_HIT := 36.0 # Physical viewport pixels when the table is scaled down.

var lift_seconds := 0.15 # SelfCardsArea.lua:21, host can reduce or turn it off.
var unit := UNIT
var _scroll: ScrollContainer
var _drag_tile: Tile


func _ready() -> void:
	_scroll = get_parent() as ScrollContainer
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_scroll.resized.connect(reflow)
	reflow()


func present_drag(tile: Tile) -> void:
	if _drag_tile != tile:
		_drag_tile = tile
		reflow()


func reflow() -> void:
	var count := get_child_count()
	var face_width := Tile.FACE.x * unit
	var source_step := (Tile.FACE.x - 5.0) * unit
	var step := source_step
	if count > 1:
		var scale_x := absf((get_viewport().get_stretch_transform() * _scroll.get_global_transform_with_canvas()).x.x)
		# Keep both printed corners readable. A narrow viewport may require more
		# than that, but never demands more than an entire unobscured face.
		var safe := minf(step, maxf(42.0 * unit, MIN_SCREEN_HIT / maxf(scale_x, 0.001)))
		step = clampf((_scroll.size.x - 2.0 * PAD - face_width) / float(count - 1), safe, step)
	var width := 0.0 if count == 0 else PAD * 2.0 + face_width + step * (count - 1)
	custom_minimum_size = Vector2(width, HEIGHT * (unit / UNIT))
	for i in range(count):
		var tile := get_child(i) as Tile
		tile.set_drag_pick(int(tile == _drag_tile) if is_instance_valid(_drag_tile) else -1)
		tile.set_slot(Vector2(PAD + i * step, REST_Y * (unit / UNIT)), step if i + 1 < count else face_width, unit, lift_seconds)
		# Preserve the original selected foreground only at natural spacing.
		# In a compressed row it would hide the next card's input and rank.
		tile.z_index = 1 if tile.visually_selected() and is_equal_approx(step, source_step) else 0
