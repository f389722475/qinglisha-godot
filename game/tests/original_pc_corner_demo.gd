extends Control
## Isolated preview. No autoload calls, rules, save, audio or network.

signal sample_activated

const BASE := Vector2(1334, 750) # config.lua:47–51 (official reference, not a fixed window).
const CornerScene := preload("res://presentation/original_pc/corner_button.tscn")
const CornerButton := preload("res://presentation/original_pc/corner_button.gd")

@export var start_with_back := false
@onready var _canvas: Control = $SampleCanvas
@onready var _safe: Control = $SampleCanvas/SafeArea
@onready var _description: Label = $Status/Description
@onready var _status: VBoxContainer = $Status
var corner: CornerButton
var safe_insets := Vector4.ZERO # left, top, right, bottom in host logical units
var menu_open := false
var activations := 0
var _busy_until := 0


func _ready() -> void:
	corner = CornerScene.instantiate() as CornerButton
	corner.glyph = CornerButton.Glyph.BACK if start_with_back else CornerButton.Glyph.MENU
	_safe.add_child(corner)
	corner.pressed.connect(_activate)
	resized.connect(_arrange)
	_arrange()
	_update_status()


func set_safe_insets(value: Vector4) -> void:
	safe_insets = value
	if is_node_ready():
		_arrange()


func _arrange() -> void:
	var outer := Rect2(Vector2(safe_insets.x, safe_insets.y),
		(size - Vector2(safe_insets.x + safe_insets.z, safe_insets.y + safe_insets.w)).max(Vector2.ONE))
	var unit := minf(outer.size.x / BASE.x, outer.size.y / BASE.y)
	_canvas.position = outer.position
	_canvas.scale = Vector2.ONE * unit
	_canvas.size = outer.size / unit
	_status.size.x = maxf(minf(350.0, outer.size.x - 40.0), 120.0)
	_status.position = outer.position + (outer.size - _status.size) * 0.5


func set_menu_preview(open: bool, animated: bool = false) -> void:
	menu_open = open
	corner.set_menu_open(menu_open, animated)
	_update_status()


func _activate() -> void:
	if Time.get_ticks_msec() < _busy_until:
		return
	activations += 1
	if corner.glyph == CornerButton.Glyph.MENU:
		_busy_until = Time.get_ticks_msec() + int(CornerButton.MENU_ROTATE_SECONDS * 1000.0)
		set_menu_preview(not menu_open, true)
	sample_activated.emit()
	_update_status()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_TAB:
		corner.glyph = CornerButton.Glyph.MENU if corner.glyph == CornerButton.Glyph.BACK else CornerButton.Glyph.BACK
		set_menu_preview(false)
		_busy_until = 0
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE and menu_open:
		set_menu_preview(false, true)
		get_viewport().set_input_as_handled()


func _update_status() -> void:
	var state := ("加号 · 展开" if menu_open else "加号 · 收起") if corner.glyph == CornerButton.Glyph.MENU else "返回"
	_description.text = "%s   /   触发 %d 次\n点击右上角 · Tab 切换图标" % [state, activations]
