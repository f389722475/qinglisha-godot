extends Node2D
## GameAnimEffect L3579-L3709: strong hit lines and numbers, independent of
## the HP/sound timer. The callback starts the recipient impact artwork.

const ROOT := "res://assets/local/original_pc/wine/"
const TRAVEL := 0.30
const GLYPHS := preload("res://assets/local/original_pc/wine/redfont_0.png")
const GLYPH := Vector2(87, 112) # redfont.fnt width, height and advance
const ALPHABET := "-0123456789"

var source := -1
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _unit := 1.0
var _progress := 0.0
var _ray: Sprite2D
var _splash: Sprite2D
var _number: Node2D
var _number_glyphs: Array[Sprite2D] = []
var _number_scale := 1.0
var _clock: Tween


func _ready() -> void:
	_ray = _sprite("BlastRay", "blast_zhixiang_shandian.png")
	_ray.centered = false
	_ray.offset.y = -_ray.texture.get_height() * 0.5
	_splash = _sprite("BloodBackdrop", "blast_anim_xuedi.png")
	_number = Node2D.new()
	_number.name = "DamageNumber"
	add_child(_number)
	hide()


func _sprite(label: String, file: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = label
	sprite.texture = load(ROOT + file)
	add_child(sprite)
	return sprite


func relayout(origin: Vector2, target: Vector2, unit: float) -> void:
	_from = origin
	_to = target
	_unit = unit
	position = target
	scale = Vector2.ONE * unit
	_ray.position = (origin - target) / unit
	_draw_ray(_progress)


func play(actor: int, origin: Vector2, target: Vector2, unit: float, amount: int, impact: Callable) -> void:
	stop()
	source = actor
	_set_number(amount)
	relayout(origin, target, unit)
	show()
	if not origin.is_equal_approx(target):
		_ray.show()
		_clock = create_tween()
		_clock.tween_method(_draw_ray, 0.0, 1.0, TRAVEL).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_IN)
		_clock.tween_callback(_impact.bind(impact))
	else:
		_impact(impact)


func _set_number(amount: int) -> void:
	var ink := str(-amount)
	while _number_glyphs.size() < ink.length():
		var glyph := Sprite2D.new()
		glyph.texture = AtlasTexture.new()
		glyph.texture.atlas = GLYPHS
		glyph.texture.filter_clip = true
		_number.add_child(glyph)
		_number_glyphs.append(glyph)
	for i in _number_glyphs.size():
		var glyph := _number_glyphs[i]
		glyph.visible = i < ink.length()
		if not glyph.visible:
			continue
		var index := ALPHABET.find(ink[i])
		var page_at := Vector2(index % 5, floori(index / 5.0)) * GLYPH
		glyph.texture.region = Rect2(page_at, GLYPH)
		glyph.position.x = (i + 0.5 - ink.length() * 0.5) * GLYPH.x
	_number_scale = {2: 0.6, 3: 0.7, 4: 0.8}.get(amount, 0.5)


func _draw_ray(fraction: float) -> void:
	_progress = fraction
	var delta := _to - _from
	_ray.rotation = delta.angle()
	var length := delta.length() / _unit + 50.0
	_ray.scale = Vector2(maxf(0.001, fraction * length / _ray.texture.get_width()), fraction)


func _impact(impact: Callable) -> void:
	_ray.hide()
	impact.call()
	_splash.show()
	_splash.scale = Vector2.ZERO
	_splash.modulate.a = 0.0
	_number.show()
	_number.scale = Vector2.ONE * _number_scale
	_number.position = Vector2(0, 20)
	_number.modulate.a = 0.0
	_clock = create_tween().set_parallel()
	_clock.tween_property(_splash, ^"scale", Vector2.ONE, 0.14)
	_clock.tween_property(_splash, ^"modulate:a", 1.0, 0.14)
	_clock.tween_property(_splash, ^"scale", Vector2.ZERO, 0.63).from(Vector2.ONE).set_delay(0.14)
	_clock.tween_property(_splash, ^"modulate:a", 0.0, 0.63).from(1.0).set_delay(0.14)
	_clock.tween_property(_number, ^"modulate:a", 1.0, 0.27).set_delay(0.23)
	_clock.tween_property(_number, ^"modulate:a", 0.0, 0.20).from(1.0).set_delay(0.50)
	_clock.tween_property(_number, ^"position:y", -93.0, 0.57).set_delay(0.23)
	_clock.finished.connect(hide)


func stop() -> void:
	if _clock != null:
		_clock.kill()
		_clock = null
	_progress = 0.0
	_ray.hide()
	_splash.hide()
	_number.hide()
	hide()
