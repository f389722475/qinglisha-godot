extends VideoStreamPlayer
## The original full-scene room video, under the interactive page.
const STREAM := "res://assets/local/original_pc/front/activity_hulao_motion/lobby-bg-loop.ogv"
const PIXELS := Vector2(2016,864)

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	expand = true
	loop = true
	volume_db = -80.0 # Original clip has no audio; independent lobby music is untouched.
	hide()

func fit(area: Rect2) -> void:
	# Utils L9397–9401, isFullScene: cover using the original aspect, never stretch.
	var k := maxf(area.size.x/PIXELS.x,area.size.y/PIXELS.y)
	size = PIXELS*k
	position = area.get_center()-size/2

func set_active(active: bool) -> bool:
	if not active:
		stop()
		hide()
		return false
	if stream==null and ResourceLoader.exists(STREAM,"VideoStream"):
		stream = load(STREAM) as VideoStream
	if stream==null:
		hide()
		return false
	if not is_playing(): play()
	visible = is_playing()
	return visible
