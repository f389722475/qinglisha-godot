extends SceneTree
## Windows production DemoMatch/Army8 acceptance; private deterministic deck.

const App := preload("res://presentation/original_pc/front/demo_match.gd")
const Scene := preload("res://presentation/original_pc/front/demo_match.tscn")
const Army := preload("res://content/pc_military_identity.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const Session := preload("res://application/match_session.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Cues := preload("res://presentation/public_battle_cues.gd")
const Rays := preload("res://presentation/original_pc/tricks/target_rays.gd")

var _app: App
var _session: Session
var _bad := 0
var _checks: Array[Dictionary] = []
var _out := ""
var _impact: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, description: String) -> bool:
	_checks.append({"check": description, "ok": ok})
	if not ok:
		_bad += 1
		printerr("PC_ATTACK_RAYS FAIL ", description)
	return ok


func _frames() -> void:
	for i in 4:
		await process_frame


func _tap(name: String) -> bool:
	await _frames()
	var control := _app.find_child(name, true, false) as BaseButton
	if not _check(control != null and control.is_visible_in_tree() and not control.disabled, "actual pointer target " + name):
		return false
	var position := control.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = position
	move.global_position = position
	root.push_input(move, true)
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = position
		click.global_position = position
		click.pressed = pressed
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(click, true)
	await _frames()
	return true


func _fixture(print_card: Array) -> Session.Kernel:
	var ids := [802, 3, 5, 10, 1, 4, 6, 12]
	var deck: Array = [print_card.slice(0, 3) if print_card[3] == "" else print_card, ["diamond", 1, "juedou"]]
	for i in 86:
		deck.append(["club", 2, "shan"])
	var setup := {
		"heroes": ids.map(func(id: int) -> String: return Heroes.key(id)),
		"roles": ["zhu", "zhong", "fan", "nei", "fan", "fan", "zhong", "fan"],
		"deck": deck,
	}
	var state := Session.Kernel.new()
	if not state.start_military_hero_batch(278, Heroes.key(ids[0]), Army.EIGHT, setup, Heroes.REVISION_B5_V1):
		return null
	for i in 32:
		var seat := state.waiting_seat()
		var d: Dictionary = state.view_for(seat).decision
		if seat == 0 and d.kind == "play":
			return state
		var option: Dictionary = d.options[0]
		for choice: Dictionary in d.options:
			if choice.action == "pass":
				option = choice
				break
		if not state.submit(seat, d.request_id, d.revision, option.id).ok:
			break
	return null


func _use_for(id: int) -> Dictionary:
	for event: Dictionary in _session.current_view().events:
		if event.kind == "use" and int(event.get("shown", {}).get("id", -1)) == id:
			return event
	return {}


func _select_target(id: int, target: int) -> bool:
	return await _tap("Hand_%d" % id) and await _tap("Seat_%d" % target)


func _reply_flash(state: Session.Kernel) -> bool:
	for i in 12:
		var actor := state.waiting_seat()
		if actor != 1:
			return false
		var decision: Dictionary = state.view_for(actor).decision
		var reply: Dictionary = {}
		for option: Dictionary in decision.options:
			if option.action == "respond" and option.get("effective") == "shan":
				reply = option
				break
			if option.action == "pass":
				reply = option
		if reply.is_empty() or not state.submit(actor, decision.request_id, decision.revision, reply.id).ok:
			return false
		_session._publish()
		if reply.get("effective") == "shan":
			return true
	return false


func _capture_hit(state: Session.Kernel, nature: String) -> void:
	await _frames() # Settle the earlier PNG write or resize before measuring.
	var table = _app._table
	var found := false
	for i in 12:
		var actor := state.waiting_seat()
		if actor != 1:
			break
		var decision: Dictionary = state.view_for(actor).decision
		var decline: Dictionary = {}
		for option: Dictionary in decision.options:
			if option.action == "pass":
				decline = option
				break
		if decline.is_empty() or not state.submit(actor, decision.request_id, decision.revision, decline.id).ok:
			break
		_session._publish()
		found = _session.current_view().events.any(func(event: Dictionary) -> bool:
			return event.kind == "damage" and event.get("card") == "sha" and event.get("nature") == nature and int(event.target) == 1)
		if found:
			break
	var pool: Dictionary = table._fire_sha_nodes if nature == "fire" else table._thunder_sha_nodes
	if not _check(found and pool.has(1) and pool[1].visible, "real declined Flash launches " + nature + " impact on target"):
		return
	var effect: Node2D = pool[1]
	var player := effect.get_node("AnimationPlayer") as AnimationPlayer
	var authored := player.current_animation_length
	var start := Time.get_ticks_msec()
	var natural_end := [false]
	effect.playback_finished.connect(func() -> void: natural_end[0] = true, CONNECT_ONE_SHOT)
	var image: Image
	var positions: Array[float] = []
	while effect.visible and Time.get_ticks_msec() - start < 850:
		await process_frame
		if effect.visible:
			positions.append(player.current_animation_position)
			if image == null and positions.back() >= 0.08:
				await RenderingServer.frame_post_draw
				if effect.visible:
					image = root.get_texture().get_image()
	var wall_ms := Time.get_ticks_msec() - start
	var saved := image != null and image.save_png(_out.path_join(nature + "-impact.png")) == OK
	_check(saved and not positions.is_empty() and positions.back() >= 0.15 and natural_end[0] and not effect.visible
		and absf(authored - 8.0 / 30.0) < 0.001,
		"ordinary impact advances its native clip and finishes itself, rather than being cleared " + nature)
	_impact.append({"nature": nature, "authored_seconds": authored, "positions_seconds": positions,
		"sample_wall_ms": wall_ms, "natural_end": natural_end[0]})



func _case(card: Array, label: String) -> void:
	var state := _fixture(card)
	if not _check(state != null, "valid Army8 physical fixture " + label):
		return
	_session.stop()
	_app._rule_mode = Army.EIGHT
	_app._new_table()
	_session._begin_live(state, Army.EIGHT)
	await _frames()
	var table = _app._table
	var until := Time.get_ticks_msec() + 2900
	while is_instance_valid(table._opening) and Time.get_ticks_msec() < until:
		await process_frame
	if not _check(not is_instance_valid(table._opening), "capture starts after the opening overlay " + label):
		return
	var before := state.fingerprint()
	if not await _select_target(0, 1):
		return
	_check(table._attack_rays == null and before == state.fingerprint(), "selection alone neither draws a committed line nor mutates rules " + label)
	if not await _tap("ConfirmAction"):
		return
	var notice := _use_for(0)
	if not _check(notice.get("card") == card[2] and notice.get("nature", "") == card[3] and Cues.has_ordinary_committed_ray(notice),
			"accepted real use with physical identity and correct element " + label):
		return
	var display: Node2D = table._attack_rays
	if not _check(display != null and display._lanes.size() == 1, "production notice spawns one independent attack trace " + label):
		return
	var lane: Rays = display._lanes[0]
	_check(lane.visible and lane._source == 0 and lane._targets == [1] and lane._sequence == int(notice.seq), "published source/target pair and serial " + label)
	var repeated: Array[Dictionary] = [notice]
	display.offer(repeated, table._seat_origins(), table._ray_scale())
	_check(display._lanes.size() == 1, "repeated notice cannot create another trace")
	if label == "plain":
		var response := _reply_flash(state)
		_check(response and display._lanes.size() == 1 and display._seen == int(notice.seq),
			"real Flash response doesn't start a ray or replace the accepted Slash trace")
	await create_timer(0.18).timeout
	var a: Vector2 = table._seat_origins()[0]
	var b: Vector2 = table._seat_origins()[1]
	var ray := lane._rays[0]
	if not _check(ray.visible and ray.position.distance_to(a) < 0.25 and absf(angle_difference(ray.rotation, (b-a).angle())) < 0.001
			and ray.texture.get_width() * ray.scale.x > 5 and ray.texture.get_width() * ray.scale.x <= a.distance_to(b) + 0.01,
			"native textured ray extends toward the actual seat " + label):
		return
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	_check(capture != null and capture.save_png(_out.path_join(label + ".png")) == OK, "Windows framebuffer " + label)
	if label == "plain":
		if not await _select_target(1, 7) or not await _tap("ConfirmAction"):
			return
		var duel := _use_for(1)
		_check(duel.get("card") == "juedou" and display._lanes.size() == 2 and lane.visible
			and display._lanes[1]._targets == [7], "second real use starts separately without replacing the first trace")
		table.set_settings_open(true)
		_check(display._lanes.all(func(active: Rays) -> bool: return not active.visible), "settings clears all current attack traces")
		table.set_settings_open(false)
	elif label == "fire":
		root.size = Vector2i(1600, 720)
		root.content_scale_size = root.size
		await _frames()
		_check(not lane.visible, "resize discards the old endpoints")
		root.size = Vector2i(1334, 750)
		root.content_scale_size = root.size
		await _frames()
		await _capture_hit(state, label)
	else:
		if label == "thunder":
			await _capture_hit(state, label)
		await create_timer(Rays.TOTAL + 0.05).timeout
		_check(not lane.visible, "normal timeline retires the trace")
	_check(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok,
		"zone conservation and deterministic native replay " + label)


func _run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			_out = argument.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out), "isolated Windows renderer"):
		quit(2)
		return
	create_timer(40.0).timeout.connect(func() -> void: printerr("PC_ATTACK_RAYS TIMEOUT"); quit(1))
	root.size = Vector2i(1334, 750)
	root.content_scale_size = root.size
	var prefs := Prefs.live()
	prefs.choose_motion("full")
	prefs.choose_audio_level("music", 0)
	prefs.choose_audio_level("voice", 0)
	prefs.choose_audio_level("effects", 0)
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.changed.connect(func(_view: Dictionary) -> void: _session._timer.stop.call_deferred())
	await _case(["spade", 7, "sha", ""], "plain")
	await _case(["heart", 7, "sha", "fire"], "fire")
	await _case(["spade", 6, "sha", "thunder"], "thunder")
	await _case(["club", 12, "guohe", ""], "dismantle")
	var out := FileAccess.open(_out.path_join("committed-attack-rays.json"), FileAccess.WRITE)
	if out != null:
		out.store_string(JSON.stringify({"checks": _checks, "failures": _bad, "elemental_impact_observations": _impact}, "  "))
		out.close()
	_session.stop()
	print("PC_ATTACK_RAYS_LIVE checks=%d failures=%d" % [_checks.size(), _bad])
	quit(int(_bad != 0))
