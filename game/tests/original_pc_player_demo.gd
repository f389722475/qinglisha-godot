extends Control
## A resizable exhibit, not the five-seat table or a rules simulator.

const PlayerPanel := preload("res://presentation/original_pc/player_panel.gd")
const PanelScene := preload("res://presentation/original_pc/player_panel.tscn")
const GUAN := preload("res://assets/local/original_pc/player/portrait_2.png")
const ZHANG := preload("res://assets/local/original_pc/player/portrait_3.png")
const GAP := 24
const TILE := Vector2(193, 307)
const STATES := [
	[{"role": "", "alive": true, "hp": 4, "max_hp": 4, "hand_count": 4}, "关羽", "shu", GUAN, "未亮身份 · 满体力"],
	[{"role": "zhu", "alive": true, "hp": 2, "max_hp": 4, "hand_count": 12}, "张飞", "shu", ZHANG, "主公 · 受伤"],
	[{"role": "fan", "alive": false, "hp": 0, "max_hp": 4, "hand_count": 0}, "关羽", "shu", GUAN, "反贼 · 阵亡"],
	[{"role": "", "alive": true, "hp": 1, "max_hp": 4, "hand_count": 0}, "未知将", "", null, "未知将 · 低体力"],
]

@onready var _content: Control = $Exhibits
@onready var _grid: GridContainer = $Exhibits/Grid

var panels: Array[PlayerPanel] = []
var _labels: Array[Label] = []
var _cycle_index := 0


func _ready() -> void:
	_grid.add_theme_constant_override(&"h_separation", GAP)
	_grid.add_theme_constant_override(&"v_separation", GAP)
	for i in range(STATES.size()):
		var tile := Control.new()
		tile.custom_minimum_size = TILE
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_grid.add_child(tile)
		var panel := PanelScene.instantiate() as PlayerPanel
		tile.add_child(panel)
		panels.append(panel)
		var caption := Label.new()
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.add_theme_font_override(&"font", PlayerPanel.NAME_FONT)
		caption.add_theme_font_size_override(&"font_size", 19)
		caption.add_theme_color_override(&"font_color", Color("#cdbb97"))
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.position.y = PlayerPanel.DESIGN_SIZE.y + 8
		caption.size.x = TILE.x
		tile.add_child(caption)
		_labels.append(caption)
		_set_fixture(i, i)
	_content.resized.connect(_layout)
	%Cycle.pressed.connect(_cycle_first)
	_layout()


func _set_fixture(tile: int, fixture: int) -> void:
	var data: Array = STATES[fixture]
	panels[tile].apply_public_state(data[0], data[1], data[2], data[3])
	_labels[tile].text = data[4]


func _cycle_first() -> void:
	_cycle_index = (_cycle_index + 1) % STATES.size()
	_set_fixture(0, _cycle_index)


func _grid_span(columns: int) -> Vector2:
	var rows := ceili(float(STATES.size()) / columns)
	return Vector2(TILE.x * columns + GAP * (columns - 1), TILE.y * rows + GAP * (rows - 1))


func _fit(span: Vector2, scale_limit: float) -> float:
	return minf(scale_limit, minf(_content.size.x / span.x, _content.size.y / span.y))


func _layout() -> void:
	var scale_limit := maxf(1.0, minf(size.x / 1334.0, size.y / 750.0))
	var row_span := _grid_span(4)
	var wrap_span := _grid_span(2)
	var row_scale := _fit(row_span, scale_limit)
	var wrap_scale := _fit(wrap_span, scale_limit)
	var wrap := wrap_scale > row_scale
	var span := wrap_span if wrap else row_span
	var factor := maxf(0.01, wrap_scale if wrap else row_scale)
	_grid.columns = 2 if wrap else 4
	_grid.size = span
	_grid.scale = Vector2.ONE * factor
	_grid.position = (0.5 * (_content.size - factor * span)).floor()
