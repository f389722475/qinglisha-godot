extends Control
## Transparent hit area on the actual PC face, below equipment and judgment controls.
## Mouse events also cover Godot's emulated primary touch; the native Button still owns keyboard focus.
signal face_released(target_was_enabled:bool)
signal inspect_held
var was_target:=false
var _tracking:=false
var _since:=0
var cooldown:=ColorRect.new()
var _sweep:=ShaderMaterial.new()

func _ready()->void:
	name="PCFaceHit"
	mouse_filter=MOUSE_FILTER_STOP
	mouse_exited.connect(cancel)
	visibility_changed.connect(cancel)
	var shader:=Shader.new()
	shader.code="shader_type canvas_item; uniform float remaining=1.; void fragment(){ float angle=mod(atan(0.5-UV.x,0.5-UV.y)+TAU,TAU)/TAU; COLOR=vec4(0.,0.,0.,step(angle,remaining)*(125./255.)); }"
	_sweep.shader=shader
	cooldown.name="PCHoldCountdown";cooldown.material=_sweep;cooldown.mouse_filter=MOUSE_FILTER_IGNORE
	# face_bg is 175 x 233; the input hotspot omits the kingdom/name strip, the radial does not.
	cooldown.position=Vector2(-32,0);cooldown.size=Vector2(175,233);cooldown.z_index=10
	add_child(cooldown);cooldown.hide()
	set_process(false)

func cancel()->void:
	_tracking=false
	cooldown.hide()
	set_process(false)

func _notification(what:int)->void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:cancel()

func _process(_delta:float)->void:
	if not _tracking:return
	var elapsed:=Time.get_ticks_usec()-_since
	if elapsed>=600000:
		cancel()
		inspect_held.emit()
	elif elapsed>=500000:
		cooldown.show()
		_sweep.set_shader_parameter("remaining",float(600000-elapsed)/100000.0)

func _gui_input(e:InputEvent)->void:
	if e is InputEventMouseMotion and _tracking and not Rect2(Vector2.ZERO,size).has_point(e.position):cancel()
	if not e is InputEventMouseButton or e.button_index!=MOUSE_BUTTON_LEFT:return
	accept_event()
	if e.pressed:
		_tracking=true
		_since=Time.get_ticks_usec()
		set_process(true)
	elif _tracking:
		var long_enough:=Time.get_ticks_usec()-_since>600000
		cancel()
		if Rect2(Vector2.ZERO,size).has_point(e.position):
			if long_enough:inspect_held.emit()
			else:face_released.emit(was_target)
