extends "res://tests/test_native_demo_front.gd"
## Live Windows client. Pausing delivery for this fixture models a slow local
## load; no artificial wait or test hook is added to production.
const Prep := preload("res://presentation/original_pc/front/army_prepare.gd")
const Sparks := preload("res://presentation/original_pc/front/army_wait_particles.gd")

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
		and out.is_absolute_path() and DirAccess.dir_exists_absolute(out), "isolated live Windows framebuffer"):return
	create_timer(38).timeout.connect(func() -> void: ck(false, "particle fixture deadline"))
	root.size = Vector2i(1334, 750)
	AudioServer.set_bus_mute(0, true)
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	app = scene.instantiate()
	root.add_child(app)
	if not await wait_for("welcome", 12) or not await tap("EnterGame") or not await wait_for("login"):return
	if not await signin("army-particles-025-fixture", PASS_A):return
	Prefs.live().choose_motion("full")
	if not await tap("Classic") or not await tap("Section_army8"):return
	var loader := Prep.Loads.live()
	loader.process_mode = Node.PROCESS_MODE_DISABLED
	if not await tap("StartGame"):return
	var wait := app._board._screen as Prep
	var particles := await _await_sparks(wait)
	if not ck(is_instance_valid(particles) and particles.get_index() == 5
		and wait.stage == "preparing" and particles._emitters.size() == 3,
		"ordinary Army8 launches the authentic three adjacent particle tracks inside clip 02"):return
	var count: Array = particles._emitters.map(func(e) -> int: return e.sparks.size())
	var captured := false
	# Random trajectories are not tied to the player's match seed. Try
	# different real drawn instants; some source frames occlude every spark.
	for i in 4:
		var timeline := wait._timeline
		timeline.pause()
		particles.set_process(false)
		await RenderingServer.frame_post_draw
		var with := root.get_texture().get_image()
		particles.hide()
		await RenderingServer.frame_post_draw
		var without := root.get_texture().get_image()
		var pixels := _positive_pixels(with, without)
		proofs.append({"native_clip_pos":timeline.current_animation_position,"particle_ticks":particles._ticks,
			"positive_pixels":pixels,"counts_at_first_measure":count})
		if pixels > 5:
			if not ck(with.save_png(out.path_join("01-army-wait-particles.png")) == OK
				and without.save_png(out.path_join("02-same-frame-hidden.png")) == OK,
				"actual positive spark pixels across the same rendered frame"):return
			captured = true
			particles.show()
			break
		particles.show()
		timeline.play(&"native")
		particles.set_process(true)
		await create_timer(0.11).timeout
	if not ck(captured and particles._ticks >= 36 and count.all(func(v): return v > 0 and v <= 20),
		"emission continues across multiple CSB loops with original capacity per emitter"):return
	loader.process_mode = Node.PROCESS_MODE_INHERIT
	wait._timeline.play(&"native")
	var deadline := Time.get_ticks_msec() + 5000
	while wait.stage == "preparing" and Time.get_ticks_msec() < deadline:await process_frame
	if not ck(wait.stage == "ready_motion" and wait._clip.name == "NativeWait_ready"
		and wait.find_child("NativeWaitParticles", true, false) == null,
		"real load completion removes the entire particle group before success clip 03"):return
	Prefs.live().choose_motion("off")
	if not await wait_for_army_picker():return
	# The newly mounted picker lays out hit targets on its first display frames.
	await frames(5)
	if not await tap("PickerBack") or not await wait_for("classic"):return
	if not await tap("StartGame") or not await wait_for_army_picker():return
	if not ck(app.find_child("NativeWaitParticles", true, false) == null,
		"motion off skips waiting emission without blocking the military picker"):return
	app.queue_free()
	await frames(20)
	_write()
	print("PC_NATIVE_ARMY_WAIT_PARTICLES_PASS ", proofs.size())
	quit(0)

func _await_sparks(wait: Prep) -> Sparks:
	var deadline := Time.get_ticks_msec() + 4500
	while is_instance_valid(wait) and Time.get_ticks_msec() < deadline:
		var node := wait.find_child("NativeWaitParticles", true, false) as Sparks
		if node != null and node._ticks >= 36:
			return node
		await process_frame
	return null

func _positive_pixels(a: Image, b: Image) -> int:
	if a.get_size() != b.get_size():return -1
	var w := a.get_width()
	var h := a.get_height()
	var count := 0
	for y in range(int(h * 0.64), int(h * 0.95)):
		for x in range(int(w * 0.36), int(w * 0.64)):
			var diff := a.get_pixel(x, y) - b.get_pixel(x, y)
			if maxf(diff.r, maxf(diff.g, diff.b)) > 0.025:count += 1
	return count
