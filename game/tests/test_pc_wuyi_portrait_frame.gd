extends "res://tests/test_pc_wuyi_hand_area.gd"
## Checks the public portrait layer in the same genuine four-basic sequence as the private hand effect.
const Portrait := preload("res://presentation/original_pc/table/wuyi_portrait_frame.gd")
const FACE := "pc_wuyi_face_frame"


func qualified() -> bool:
	return super.qualified() and check(k.view_for(0).players[0].get(FACE, false)
		and k.view_for(1).players[0].get(FACE, false) and not k.view_for(1).players[1].has(FACE)
		and k.view_for(1).players[0].pc_wuyi_library == ["jiu","sha","shan","tao"],
		"public frame is scoped to the actual four-name Shi Zhao Yun, not his viewer")


func run_window() -> void:
	if not through_three(): return
	await begin_table()
	var panel = table._layout_seats[0]
	var original: Texture2D = panel.paper._frame.texture
	var face: Texture2D = panel._portrait.texture
	var shadow: Texture2D = panel._origin.get_node("FrameShadow").texture
	check(not k.view_for(0).players[0].has(FACE) and panel._wuyi_frame_particles == null,
		"three basic names leave the public portrait unchanged")
	var progress = panel._wuyi_progress
	if not check(is_instance_valid(progress) and not progress.is_animating() and progress._static != null
			and progress.position == Vector2(48,25) and progress._image.get_size() == Vector2(52,50),
			"initial delivery of count three has a static source marker, without replaying a notice"):
		await end_table()
		return
	await take_photo("01-wuyi-portrait-three")
	if not play("use", 2, 0):
		await end_table()
		return
	await publish()
	if not qualified():
		await end_table()
		return
	var effect = panel._wuyi_frame_particles
	var frame: Sprite2D = panel.paper._frame
	var ink := panel._origin.get_node("Portrait") as Sprite2D
	if not check(is_instance_valid(effect) and effect.position == Vector2(87.5,116.5)
			and effect.get_index() == frame.get_index() + 1 and effect.get_index() < ink.get_index()
			and effect._pages.size() == 1 and is_equal_approx(effect.duration, 49.0 / 30.0),
			"source particle after frame, before portrait: center and original timeline"):
		await end_table()
		return
	check(frame.texture == Portrait.frame_texture() and frame.texture.get_size() == Vector2(175, 233)
		and frame.texture != original and panel._portrait.texture == face
		and panel._origin.get_node("FrameShadow").texture == shadow,
		"switch just the internal authored frame; shadow and portrait are unchanged")
	if not check(panel._wuyi_progress == progress and progress.is_animating() and progress.get_index() > ink.get_index(),
			"new physical Peach starts the original fourth-step Spine above the portrait, not another skill button"):
		await end_table()
		return
	await take_photo("06-wuyi-progress-live")
	await create_timer(maxf(1.05, progress._spine.duration + 0.25)).timeout
	check(not progress.is_animating() and progress._static != null and progress._image.get_size() == Vector2(56,54),
		"original completion leaves the fourth static clickable image")
	effect.set_process(false)
	var showing := await take_photo("02-wuyi-portrait-four")
	check(effect.advance(0.29), "official particle track advances")
	var next := await take_photo("03-wuyi-portrait-next-pose")
	effect.hide()
	var control := await take_photo("04-wuyi-portrait-only-frame")
	effect.show()
	var at := Vector2i(frame.get_global_transform_with_canvas().origin)
	var band := Rect2i(at - Vector2i(15,15), Vector2i(208,260)).intersection(Rect2i(0,0,1334,750))
	var timeline_diff := diff_pixels(showing, next, band)
	var visual_diff := diff_pixels(next, control, band)
	check(timeline_diff > 40 and visual_diff > 40,
		"portrait viewport: %d moving pixels, %d contributed by the official particles" % [timeline_diff,visual_diff])
	var regular := host.current_view()
	table.apply_view(regular)
	check(panel._wuyi_frame_particles == effect, "same-seat refresh does not restart or double the particle rig")
	check(panel._wuyi_progress == progress and not progress.is_animating(), "same revision never replays progress")
	await click(progress._static)
	if check(table._card_library != null and table._card_library.visible and table._card_library.seat == 0
			and table._card_library._rows.size() == 1 and table._card_library._rows[0].label == "武翊" and sends == 0,
			"clicking the static source badge opens the shared read-only library without a game command"):
		await take_photo("07-wuyi-progress-library")
		table._card_library.dismiss()
	Prefs.live().choose_motion("off")
	check(panel._wuyi_frame_particles == null and frame.texture == Portrait.frame_texture(),
		"motion off removes the animation, not the qualified source frame")
	Prefs.live().choose_motion("full")
	check(is_instance_valid(panel._wuyi_frame_particles), "motion on resumes a qualified seat")
	table.apply_view(k.view_for(1).merged({"replay": false, "fast": false, "playing": false}, true))
	check(is_instance_valid(panel._wuyi_frame_particles) and table._wuyi_hand == null,
		"another viewer sees Shi Zhao Yun's public effect but no private hand dragon scales")
	await take_photo("05-wuyi-portrait-other-view")
	var stripped := regular.duplicate(true)
	stripped.players[0].erase(FACE)
	table.apply_view(stripped)
	check(panel._wuyi_frame_particles == null and frame.texture == original, "state loss restores the stock frame")
	table.apply_view(regular)
	table.prepare_picker("zhu")
	Prefs.live().choose_motion("off")
	Prefs.live().choose_motion("full")
	check(panel._wuyi_frame_particles == null and table._wuyi_hand == null and panel._wuyi_progress == null,
		"picker and subsequent preference changes cannot revive match effects")
	await end_table()
