extends SceneTree

const Icon := preload("res://presentation/original_pc/table/wuyi_progress_icon.gd")
# Original 4.6.1.0 libSpine 3.6.38 sampled by its runtime at 60 Hz.
const SCALES := [
	[0.521627, 1.160838, 1.4, 1.077926],
	[1.933809, 1.083452, 0.85, 1.0],
	[1.7, 0.786750, 0.825185, 0.960066],
]
const ART_ORDER := [1, 3, 2, 4]
const SIZES := [Vector2(46, 44), Vector2(50, 48), Vector2(52, 50), Vector2(56, 54)]
const DURATIONS := [29.0 / 30.0, 19.0 / 30.0, 32.0 / 30.0]

var _presses := 0
var _ok := true


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var badge := Icon.new()
	root.add_child(badge)
	badge.position = Vector2(48, 25)
	badge.badge_pressed.connect(_on_badge_pressed)
	for index: int in range(1, 5):
		var tier := mini(index, 3) - 1
		var art: int = ART_ORDER[index - 1]
		if not _expect(badge.play_progress(index), "original atlas rig tier=%d" % index):
			break
		badge.set_process(false)
		_expect(absf(badge._spine.duration - DURATIONS[tier]) < 0.00001, "original play duration")
		_expect(badge.get_child_count() == 2 and badge.get_child(0) == badge._spine and badge.get_child(1) == badge._animated, "skeleton below its attached sprite")
		for frame: int in range(13):
			if frame > 0:
				badge.advance(1.0 / 60.0)
			var sample := [0, 3, 6, 12].find(frame)
			if sample < 0:
				continue
			var sprite := badge._animated
			var scale := float(SCALES[tier][sample])
			_expect(sprite != null and sprite.visible and sprite.position.is_zero_approx() and absf(sprite.scale.x - scale) < 0.00001 and absf(sprite.scale.y - scale) < 0.00001, "matching native pose tier=%d frame=%d" % [index, frame])
			_expect(_graphic(sprite.texture) == art and badge._static == null, "variant graphic and not clickable during motion")
		var ticks := 0
		while badge._settle_seconds < 0.0 and badge._spine != null and ticks < 120:
			badge.advance(1.0 / 60.0)
			ticks += 1
		_expect(ticks < 120 and is_equal_approx(badge._settle_seconds, 1.0 / 30.0), "native complete event followed by fixed delay")
		badge.advance(1.0 / 60.0)
		_expect(badge._spine != null and badge._static == null, "still dynamic after half native hold")
		badge.advance(1.0 / 60.0)
		if _expect(_static_matches(badge, art) and badge.get_child_count() == 1, "native graphic persists as exactly one clickable static badge"):
			badge._static.pressed.emit()
		print("PC_WUYI_PROGRESS_TIER spec=", index, " art=", art, " tier=", tier + 1)
	_expect(_presses == 4, "click routed to explicit owner once per static icon")

	# Original recovered state supplied a count, not spellIndex. No animation runs.
	_expect(badge.play_progress(2, false) and _static_matches(badge, 2) and not badge.is_processing(), "recovery count maps directly, avoids replaying transition")
	_expect(badge.play_progress(4) and badge.play_progress(1) and badge.get_child_count() == 2 and badge._settle_seconds < 0, "replace both the earlier clip and any pending static entrance")
	badge.clear()
	_expect(badge.get_child_count() == 0 and not badge.is_processing() and not badge.play_progress(0), "clear old film, click target and timer together")
	badge.queue_free()
	await process_frame
	if _ok:
		print("PC_WUYI_PROGRESS_ICON_PASS")
	quit(0 if _ok else 1)


func _static_matches(badge: Node2D, art: int) -> bool:
	var button: TextureButton = badge._static
	var size: Vector2 = SIZES[art - 1]
	return badge._spine == null and button != null and _graphic(button.texture_normal) == art and button.size == size and button.position == -size / 2.0 and button.mouse_filter == Control.MOUSE_FILTER_STOP


func _graphic(texture: Texture2D) -> int:
	return -1 if texture == null else int(texture.resource_path.get_file().get_basename().trim_prefix("jnmb_szy_icon"))


func _on_badge_pressed() -> void:
	_presses += 1


func _expect(condition: bool, reason: String) -> bool:
	if not condition:
		_ok = false
		push_error(reason)
	return condition
