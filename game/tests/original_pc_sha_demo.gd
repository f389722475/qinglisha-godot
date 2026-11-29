extends Control
## Local visual fixture. All controls are outside the effect's input path.

const Effect := preload("res://presentation/original_pc/sha/sha_effect.gd")
const FONT := preload("res://assets/local/original_pc/player/wenq.ttf")

@onready var effect: Effect = $Effects/OriginalPCShaEffect
@onready var _slider: HSlider = %Frame
@onready var _side: Button = %Side
@onready var _readout: Label = %Readout


func _ready() -> void:
	%Title.add_theme_font_override(&"font", FONT)
	%Play.add_theme_font_override(&"font", FONT)
	_side.add_theme_font_override(&"font", FONT)
	_readout.add_theme_font_override(&"font", FONT)
	resized.connect(_relayout)
	_side.toggled.connect(func(_on: bool) -> void: _relayout())
	_slider.value_changed.connect(show_frame)
	%Play.pressed.connect(_play_once)
	effect.playback_finished.connect(func() -> void:
		_readout.text = "播放完毕"
		_slider.set_value_no_signal(Effect.LAST_FRAME))
	_relayout()
	show_frame(6)


func show_frame(frame: float) -> void:
	effect.show_frame(roundi(frame))
	_readout.text = "第 %02d / %d 帧" % [roundi(frame), Effect.LAST_FRAME]


func _play_once() -> void:
	_slider.set_value_no_signal(0)
	_readout.text = "播放中…"
	effect.play_once()


func _relayout() -> void:
	effect.place_at(size * (Vector2(0.68, 0.52) if _side.button_pressed else Vector2(0.5, 0.5)), size)
