extends RefCounted
## Native GameTableScene::shakeScreen. Match-local, unrelated to damage shakes.
const STEP_SECONDS := 0.0167
const WOBBLE_STEPS := 20
const HALF_SPAN := 7.5

var _random := RandomNumberGenerator.new()
var _host: Control
var _rest := Vector2.ZERO
var _tween: Tween


func active() -> bool:
	return _tween != null and _tween.is_running()


func play(host: Control, unit: float) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	stop()
	_host = host
	_rest = host.position
	_tween = host.create_tween().set_trans(Tween.TRANS_LINEAR)
	for _i in WOBBLE_STEPS:
		var offset := Vector2(_random.randf_range(-HALF_SPAN, HALF_SPAN),
				_random.randf_range(-HALF_SPAN, HALF_SPAN))
		_tween.tween_property(host, ^"position", _rest + offset * unit, STEP_SECONDS)
	_tween.tween_property(host, ^"position", _rest, STEP_SECONDS)
	_tween.tween_callback(_finished)


func stop() -> void:
	if _tween != null:
		_tween.kill()
	if is_instance_valid(_host):
		_host.position = _rest
	_finished()


func _finished() -> void:
	_tween = null
	_host = null
