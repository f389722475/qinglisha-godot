extends Node2D
## Ordinary PC GameAnimEffect:895, 940-999 (not the special 1v2 Spine).
## This component consumes public seat centers and never controls resolution.

const Prefs := preload("res://application/client_preferences.gd")
const Assets := preload("res://appearance/local_resources.gd")
const DRAGON := "original_pc/five_star/"
const ART := preload("res://assets/local/original_pc/taoyuan/target_ray.png")
const C := preload("res://content/identity_catalog.gd")
const EXTEND := 0.40
const HOLD := 0.20
const RETRACT := 0.30
const EMPTY_HOLD := 0.20
const END_FADE := 0.10
const TOTAL := EXTEND + HOLD + RETRACT + EMPTY_HOLD + END_FADE
const COLLATERAL_OFFSET := 0.60 # GameAnimLogic.lua:391 passes delayTime=0.6.

var _rays: Array[Sprite2D] = []
var _targets: Array[int] = []
var _origins: Dictionary = {}
var _sequence := -1
var _source := -1
var _second_target := -1
var _card := ""
var _unit := 1.0
var _timeline: Tween
var _style_art: Texture2D = ART
var preview_gold := false
var _dragon_flare: Node2D


func _ready() -> void:
	hide()
	_ensure_rays(3)


func _ensure_rays(count: int) -> void:
	# GameAnimEffect.lua:940 follows the complete public destination list.
	# Keep one sprite per required segment; later uses reuse these nodes.
	while _rays.size() < count:
		var ray := Sprite2D.new()
		ray.name = "Ray_%d" % _rays.size()
		ray.centered = false
		ray.offset.y = -0.5 * ART.get_height()
		ray.texture = ART
		ray.hide()
		add_child(ray)
		_rays.append(ray)


func relayout(origins: Dictionary, design_unit: float) -> void:
	if origins == _origins and is_equal_approx(design_unit, _unit):
		return
	# A resize changes endpoints, so discard a now-obsolete short trace.
	stop()
	_origins = origins
	_unit = design_unit


func offer(event: Dictionary) -> bool:
	var redirect: bool = event.get("kind") == "target_redirect" and event.get("card") == "sha"
	if (not redirect and (event.get("kind") != "use" or not supports(event.get("card", "")))) or int(event.seq) <= _sequence:
		return false
	_sequence = int(event.seq)
	stop()
	_source = int(event.source) if redirect else int(event.actor)
	_card = String(event.card)
	if not _origins.has(_source):
		return false
	for candidate: int in event.get("targets", [int(event.get("target", -1))]):
		if candidate != _source and _origins.has(candidate) and not _targets.has(candidate):
			_targets.append(candidate)
	if _targets.is_empty():
		return false
	if _card == "jiedao":
		var victim := int(event.get("collateral_victim", -1))
		if _origins.has(victim) and victim != _targets[0]:
			_second_target = victim
	_ensure_rays(maxi(_targets.size(), 2 if _second_target >= 0 else 0))
	_style_art = ART
	if preview_gold or Prefs.live().line_style == "gold":
		var gold := Assets.get_local(DRAGON+"action_point_dragon.png") as Texture2D
		if gold:
			_style_art = gold
			var fx := Assets.get_local(DRAGON+"longzhixiang.tscn") as PackedScene
			if fx and (preview_gold or Prefs.live().motion == "full"):
				_dragon_flare = fx.instantiate()
				_dragon_flare.name = "NativeDragonLineOrigin"
				add_child(_dragon_flare)
				_dragon_flare.position = _origins[_source]
				_dragon_flare.scale = Vector2.ONE*_unit
				_dragon_flare.get_node("AnimationPlayer").play(&"native")
	for ray: Sprite2D in _rays:
		ray.texture = _style_art
		ray.offset.y = -0.5*_style_art.get_height()
	show()
	_draw_pose(0.0)
	_timeline = create_tween()
	var duration := TOTAL + (COLLATERAL_OFFSET if _second_target >= 0 else 0.0)
	_timeline.tween_method(_draw_pose, 0.0, duration, duration)
	_timeline.finished.connect(_clear)
	return true


static func supports(card: String) -> bool:
	return card in ["taoyuan", "jiedao", "huogong", "tiesuo", "sha", "juedou", "guohe"] or C.DELAYED.has(card)


func _draw_pose(t: float) -> void:
	for i in _targets.size():
		_draw_ray(_rays[i], _origins[_source], _origins[_targets[i]], t)
	if _second_target >= 0:
		_draw_ray(_rays[1], _origins[_targets[0]], _origins[_second_target], t - COLLATERAL_OFFSET)


func _draw_ray(ray: Sprite2D, origin: Vector2, endpoint: Vector2, t: float) -> void:
	if t <= 0.0 or t >= TOTAL:
		ray.hide()
		return
	var cutting := t > EXTEND + HOLD
	var fraction := (1.0 - clampf((t - EXTEND - HOLD) / RETRACT, 0.0, 1.0)) if cutting else minf(t / EXTEND, 1.0)
	var ink := 1.0 - clampf((t - TOTAL + END_FADE) / END_FADE, 0.0, 1.0)
	var delta := endpoint - origin
	var width := delta.length() * fraction
	ray.visible = width > 0.005
	if not ray.visible:
		return
	ray.position = endpoint - delta * fraction if cutting else origin
	ray.rotation = delta.angle()
	ray.scale = Vector2(width / _style_art.get_width(), lerpf(0.01, 1.0, minf(t / EXTEND, 1.0)) * _unit)
	ray.modulate.a = ink


func stop() -> void:
	if _timeline != null:
		_timeline.kill()
		_timeline = null
	_clear()


func reset() -> void:
	stop()
	_sequence = -1


func _clear() -> void:
	if is_instance_valid(_dragon_flare):
		_dragon_flare.hide()
		_dragon_flare.queue_free()
		_dragon_flare = null
	_targets.clear()
	_source = -1
	_second_target = -1
	_card = ""
	for ray in _rays:
		ray.hide()
	hide()
