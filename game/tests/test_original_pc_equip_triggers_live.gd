extends SceneTree
## Windows/WASAPI native Army8 commands through DemoMatch and MatchSession events.
const Demo := preload("res://presentation/original_pc/front/demo_match.tscn")
const App := preload("res://presentation/original_pc/front/demo_match.gd")
const Session := preload("res://application/match_session.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Trigger := preload("res://presentation/original_pc/equipment/trigger.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Kernel := preload("res://rules/match_kernel.gd")
const Replay := preload("res://rules/replay_codec.gd")
var results: Array[Dictionary] = []
var route: Array[Dictionary] = []
var failed := false
var _app: App
var _session: Session
var _out := ""
var _meter := -1
var _av: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _require(ok: bool, detail: String) -> bool:
	if not ok:
		failed = true
		printerr("EQUIP_TRIGGER_EVIDENCE FAIL: ", detail)
	return ok


func _make(kind: String, judge_color := "club", owner := 0) -> Kernel:
	var ids := [802, 3, 5, 10, 1, 4, 6, 12]
	if kind == "cixiong":
		ids[1] = 7 # Publicly known opposite sexes; no special continuation is selected.
	var cards: Array = []
	for i in 84:
		cards.append([judge_color, 5, "chitu"])
	cards[4 * owner] = ["spade", 2, kind]
	cards[(4 if owner == 0 else 48) if kind == "bagua" else 4 * owner + 1] = ["spade", 7, "sha"]
	if kind == "guanshi":
		cards[4 * (1 - owner) + 2] = ["heart", 2, "shan"]
	var match_state := Kernel.new()
	if not _require(match_state.start_military_hero_batch(278, Heroes.key(ids[0]), Army.EIGHT, {
		"heroes": ids.map(func(id: int) -> String: return Heroes.key(id)),
		"roles": ["zhu", "zhong", "fan", "nei", "fan", "fan", "zhong", "fan"],
		"deck": cards,
	}, Heroes.REVISION_B5_V1), "fixed source-shaped Army8 match starts"):
		return null
	_app._new_table()
	_session._begin_live(match_state, Army.EIGHT)
	_session._timer.stop()
	# Wait for the actual newly mounted table resize before a burst of fixed commands.
	for i in 5:
		await process_frame
	var deadline := Time.get_ticks_msec() + 4000
	while _app._table._opening != null and Time.get_ticks_msec() < deadline:
		await process_frame
	return match_state


func _commit(state: Kernel, actor: int, d: Dictionary, id: String) -> bool:
	# Local actors use the production session input; fixed remote commands
	# are sent through its own real kernel request followed by the same publisher.
	var ok := false
	if actor == 0:
		ok = _session.local_choice(d.request_id, d.revision, id)
	else:
		ok = bool(state.submit(actor, d.request_id, d.revision, id).ok)
		if ok: _session._publish()
	_session._timer.stop()
	return ok


func _submit(state: Kernel, actor: int, action: String, card := -10000, target := -10000) -> bool:
	var view: Dictionary = state.view_for(actor)
	var d: Dictionary = view.decision
	if not _require(state.waiting_seat() == actor and not d.is_empty(), "active request %d %s" % [actor, action]):
		return false
	for op: Dictionary in d.options:
		if op.action != action or (card > -10000 and op.card != card) or (target > -10000 and op.target != target):
			continue
		var ok := _commit(state, actor, d, op.id)
		route.append({"seat": actor, "kind": d.kind, "request": d.request_id, "revision": d.revision, "action": op.id, "accepted": ok})
		return _require(ok, "accept " + op.id)
	return _require(false, "option not present: " + action + " " + str(d))


func _to_play(state: Kernel, actor: int) -> bool:
	for i in 200:
		var a := state.waiting_seat()
		if a < 0:
			break
		var d: Dictionary = state.view_for(a).decision
		if a == actor and d.kind == "play":
			return true
		var action: Dictionary = d.options[0]
		for op: Dictionary in d.options:
			if op.action in ["pass", "end"]:
				action = op
				break
		var ok := _commit(state, a, d, action.id)
		route.append({"seat": a, "kind": d.kind, "request": d.request_id, "revision": d.revision, "action": action.id, "accepted": ok})
		if not _require(ok, "walk " + action.id):
			return false
	return _require(false, "could not reach actor %d play" % actor)


func _events(state: Kernel, predicate: Callable) -> Array:
	return state.view_for(0).events.filter(predicate)


func _record(state: Kernel, tag: String, key: String, expected: int, evidence: Dictionary) -> void:
	var activations := _events(state, func(e: Dictionary) -> bool:
		return e.kind == "skill" and e.get("skill") == key)
	var landings := _events(state, func(e: Dictionary) -> bool:
		return e.kind == "equip" and e.get("card") == key)
	var supplemental := _events(state, func(e: Dictionary) -> bool:
		return (e.kind in ["judge", "respond", "damage", "damage_prevented", "discard", "judge_begin"]
			and (e.get("actor", -1) in [0, 1] or e.get("target", -1) in [0, 1])))
	var actor_observed := {}
	for i in 8:
		var viewer_copy: Array = state.view_for(i).events.filter(func(e: Dictionary) -> bool:
			return e.kind == "skill" and e.get("skill") == key)
		_require(viewer_copy == activations, "identical public activation for every viewer")
		actor_observed[i] = viewer_copy.map(func(e: Dictionary) -> Array: return [e.actor, e.seq])
	var replay_ok: bool = Replay.validate_replay(state.replay_record()).ok
	_require(landings.size() == 1 and activations.size() == expected and replay_ok and state.audit_zones().is_empty(),
		"only accepted %s activation plus independent landing (%d expected)" % [key, expected])
	results.append({"case":tag,"route":route.duplicate(true),"landing":landings,
		"activation":activations,"actor_and_seq_by_viewer":actor_observed,"related_public_events":supplemental,"zone_audit":state.audit_zones(),"replay_valid":replay_ok,
		"observations":evidence})


func _active(key: String) -> bool:
	var lane := _app._battle_audio._equip_triggers.get(key) as AudioStreamPlayer
	var holder: Node2D = _app._table._equip_trigger_fx
	return (lane != null and lane.playing) or (holder != null and holder.get_child_count() > 0)


func _verify_av(key: String, actor: int, tag: String) -> void:
	var lane := _app._battle_audio._equip_triggers.get(key) as AudioStreamPlayer
	var holder: Node2D = _app._table._equip_trigger_fx
	if not _require(lane != null and lane.playing and holder != null and holder.get_child_count() == 1, tag + " actual audio and visual node"):
		return
	var clip := holder.get_child(0) as AnimatedSprite2D
	var mapped := Vector2(_app._table._seat_origins()[actor])
	_require(clip.position.distance_to(mapped) < 0.25 and clip.sprite_frames.get_animation_speed(&"default") == 25.0,
		tag + " animated at the real actor viewport anchor and retail 25 fps")
	_require(lane.stream.resource_path == "res://assets/local/" + Trigger.sound_path(key), tag + " runtime uses pinned equip SFX file")
	var frames := [clip.frame]
	# Fixed source steps belong to the animation, not the PNG encoder.
	# Record actual advancement on frame_changed, take one framebuffer
	# witness, then write it after the clip exits instead of stalling it.
	clip.frame_changed.connect(func() -> void: frames[0] = maxi(int(frames[0]), clip.frame))
	var last_frame := clip.sprite_frames.get_frame_count(&"default") - 1
	var peak := -200.0
	var seconds := 0.0
	var proof: Image
	var timeout := Time.get_ticks_msec() + 1750
	while is_instance_valid(clip) and Time.get_ticks_msec() < timeout:
		peak = maxf(peak, AudioServer.get_bus_peak_volume_left_db(_meter, 0))
		peak = maxf(peak, AudioServer.get_bus_peak_volume_right_db(_meter, 0))
		if lane.playing:
			seconds = maxf(seconds, lane.get_playback_position())
		if proof == null and int(frames[0]) >= (last_frame / 3.0):
			await RenderingServer.frame_post_draw
			proof = root.get_texture().get_image()
		await process_frame
	var captured := proof != null and not proof.is_empty() and proof.save_png(_out.path_join(tag + ".png")) == OK
	var max_frame := int(frames[0])
	_require(captured and max_frame == last_frame and not is_instance_valid(clip), tag + " captures real frame and naturally removes completed clip")
	_require(peak > -70.0 and seconds > 0.08, tag + " PCM appears on the independent effects bus")
	_av.append({"key":key,"actor":actor,"tag":tag,"frames_seen":max_frame+1,"last_frame":last_frame,
		"peak_db":peak,"seconds":seconds,"captured":captured})


func _ice(use: bool, owner := 0) -> void:
	route.clear()
	var target := 1 - owner
	var s := await _make("hanbing", "club", owner)
	if s == null or not _to_play(s, owner) or not _submit(s, owner, "use", 4 * owner):
		return
	await create_timer(0.45).timeout # Separate the real landing from the later attack.
	if not _submit(s, owner, "use", 4 * owner + 1, target):
		return
	if s.waiting_seat() == target and not _submit(s, target, "pass"):
		return
	var opening: Dictionary = s.view_for(owner).decision
	_require(opening.kind == "ice_offer" and _events(s, func(e: Dictionary) -> bool: return e.get("skill") == "hanbing").is_empty(),
		"offer alone is not an activation")
	_require(not _active("hanbing"), "weapon landing or pending offer does not start equipment trigger")
	if not _submit(s, owner, "invoke" if use else "pass"):
		return
	if use:
		await _verify_av("hanbing", owner, "ice-accepted-seat%d" % owner)
		if not _submit(s, owner, "hidden") or not _submit(s, owner, "hidden"):
			return
	else:
		_require(not _active("hanbing"), "decline never starts the trigger")
	var prevented := _events(s, func(e: Dictionary) -> bool: return e.kind == "damage_prevented" and e.get("skill") == "hanbing")
	var discards := _events(s, func(e: Dictionary) -> bool: return e.kind == "discard" and e.get("reason") == "hanbing")
	var damage := _events(s, func(e: Dictionary) -> bool: return e.kind == "damage" and e.target == target)
	_require(prevented.size() == int(use) and discards.size() == 2 * int(use) and damage.size() == int(not use),
		"normal Slash is prevented only when Ice Sword confirmed")
	_record(s, ("ice-accepted" if use else "ice-declined") + "-seat%d" % owner, "hanbing", int(use),
		{"offer_kind":opening.kind,"prevented":prevented.size(),"discard_count":discards.size(),"damage":damage.size()})


func _bagua(suit: String, owner := 0) -> void:
	route.clear()
	var attacker := 1 - owner
	var s := await _make("bagua", suit, owner)
	if s == null or not _to_play(s, owner) or not _submit(s, owner, "use", 4 * owner):
		return
	await create_timer(0.45).timeout
	if not _to_play(s, attacker) or not _submit(s, attacker, "use", 4 if owner == 0 else 48, owner):
		return
	var waiting: Dictionary = s.view_for(owner).decision
	_require(waiting.kind == "dodge" and _events(s, func(e: Dictionary) -> bool: return e.get("skill") == "bagua").is_empty(),
		"wearing armor and opening dodge request are not activation")
	_require(not _active("bagua"), "wearing armor or pending response does not start a trigger")
	if not _submit(s, owner, "armor"):
		return
	await _verify_av("bagua", owner, "bagua-%s-seat%d" % [suit, owner])
	var judge := _events(s, func(e: Dictionary) -> bool: return e.kind == "judge" and e.get("effect") == "bagua")
	_require(judge.size() == 1 and judge[0].red == (suit == "heart"), "real judgment color")
	var virtuals := _events(s, func(e: Dictionary) -> bool:
		return e.kind == "respond" and e.get("card") == "shan" and e.get("virtual", false))
	_require(virtuals.size() == int(suit == "heart"), "red only creates virtual Dodge")
	_record(s, "bagua-" + suit + "-seat%d" % owner, "bagua", 1,
		{"dodge_kind":waiting.kind,"judgment_red":judge[0].red,"virtual_dodge_count":virtuals.size()})


func _weapon_triggers(key: String, state: Kernel) -> Array:
	return _events(state, func(e: Dictionary) -> bool:
		return e.kind == "skill" and e.get("skill") == key)


func _discarded_for(key: String, state: Kernel) -> Array:
	return _events(state, func(e: Dictionary) -> bool:
		return e.kind == "discard" and e.get("reason") == key)


func _observe_restored(state: Kernel, key: String) -> void:
	var fingerprint := state.fingerprint()
	var cursor: int = _session._last_seq
	_app._battle_audio.stop_battle()
	_session._publish() # Actual restored live snapshot contains the accepted event in its history.
	_session._timer.stop()
	_require(_session._last_seq == cursor and not _active(key) and state.fingerprint() == fingerprint,
		key + " restoring the committed snapshot does not mount or replay the former cue")
	var stopped_view: Dictionary = _session.current_view().duplicate(true)
	stopped_view.replay = true
	stopped_view.playing = false
	stopped_view.decision = {}
	stopped_view.replay_size = state.replay_record().commands.size()
	stopped_view.replay_index = stopped_view.replay_size
	stopped_view.replay_speed = 1.0
	_app._table.apply_view(stopped_view)
	var published: Array[Dictionary] = []
	published.assign(_weapon_triggers(key, state))
	_app._present_events(published, stopped_view)
	_require(not _active(key), key + " paused replay rejects even the genuine accepted event batch")
	_app._table.apply_view(_session.current_view())


func _axe(use: bool, owner := 0) -> void:
	route.clear()
	var key := "guanshi"
	var target := 1 - owner
	var tag := ("axe-accepted" if use else "axe-partial-cancel") + "-seat%d" % owner
	var state := await _make(key, "club", owner)
	if state == null or not _to_play(state, owner) or not _submit(state, owner, "use", 4 * owner):
		return
	_require(not _active(key), tag + " equipment landing is not an activation")
	await create_timer(0.43).timeout
	if not _submit(state, owner, "use", 4 * owner + 1, target) or not _submit(state, target, "respond", 4 * target + 2):
		return
	_require(state.view_for(owner).decision.kind == "axe_pay" and _weapon_triggers(key, state).is_empty()
		and not _active(key), tag + " genuine physical Dodge opened both payments without playing any trigger")
	if not _submit(state, owner, "discard"):
		return
	_require(state.view_for(owner).decision.kind == "axe_pay" and _weapon_triggers(key, state).is_empty()
		and _discarded_for(key, state).is_empty() and not _active(key),
		tag + " selecting only the first payment makes neither a discard nor an equip activation")
	if not _submit(state, owner, "discard" if use else "pass"):
		return
	var payments := _discarded_for(key, state)
	var damages := _events(state, func(e: Dictionary) -> bool: return e.kind == "damage" and e.target == target)
	_require(payments.size() == int(use) * 2 and damages.size() == int(use), tag + " only committed pair pays and hits")
	if use:
		await _verify_av(key, owner, tag)
		_observe_restored(state, key)
	else:
		_require(not _active(key), tag + " backing out of the pair never plays the trigger")
	_record(state, tag, key, int(use), {"payments":payments.size(),"damage":damages.size()})


func _swords(use: bool, owner := 0) -> void:
	route.clear()
	var key := "cixiong"
	var target := 1 - owner
	var tag := ("swords-accepted" if use else "swords-declined") + "-seat%d" % owner
	var state := await _make(key, "club", owner)
	if state == null or not _to_play(state, owner) or not _submit(state, owner, "use", 4 * owner):
		return
	_require(not _active(key), tag + " equipment landing is not an activation")
	await create_timer(0.43).timeout
	if not _submit(state, owner, "use", 4 * owner + 1, target):
		return
	_require(state.view_for(owner).decision.kind == "swords_offer" and not _active(key)
		and _weapon_triggers(key, state).is_empty(), tag + " attack trigger offer alone does not play")
	if not _submit(state, owner, "invoke" if use else "pass"):
		return
	if use:
		_require(state.view_for(target).decision.kind == "swords_choice", tag + " accept opens the real defender choice")
		await _verify_av(key, owner, tag)
		_observe_restored(state, key)
		if not _submit(state, target, "let_draw" if owner == 0 else "discard"):
			return
		_require(not _active(key), tag + " defender's decision does not emit a second activation")
	else:
		_require(not _active(key), tag + " decline never plays the trigger")
	var defended: Dictionary = state.view_for(target).decision
	_record(state, tag, key, int(use), {"defender_next":defended.get("kind", "")})


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _require(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() == "WASAPI"
		and "--isolated-prefs" in args and _out.is_absolute_path(), "Windows hardware-audio surface and isolated prefs"):
		quit(2)
		return
	root.size = Vector2i(1334, 750)
	var prefs := Prefs.live()
	prefs.choose_motion("full")
	prefs.choose_audio_level("music", 0)
	prefs.choose_audio_level("voice", 0)
	prefs.choose_audio_level("effects", 100)
	AudioServer.set_bus_mute(0, true)
	AudioServer.add_bus()
	_meter = AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(_meter, "EquipTriggerMeter")
	_app = Demo.instantiate() as App
	root.add_child(_app)
	_app._battle_audio.child_entered_tree.connect(func(node: Node) -> void:
		if node is AudioStreamPlayer and String(node.name).begins_with("EquipTrigger_"):
			node.bus = "EquipTriggerMeter")
	_session = _app.get_node("MatchSession") as Session
	_app._rule_mode = Army.EIGHT
	_require(Trigger.event_key({"kind":"skill","actor":0,"skill":"bazhen"}, 8).is_empty()
		and Trigger.event_key({"kind":"judge","actor":0,"effect":"bagua"}, 8).is_empty(),
		"eight formations and judgment outcome are not substituted for physical armor triggers")
	await _ice(true)
	await _ice(false)
	await _bagua("heart")
	await _bagua("club")
	await _ice(true, 1)
	await _bagua("heart", 1)
	await _axe(true)
	await _axe(false)
	await _axe(true, 1)
	await _swords(true)
	await _swords(false)
	await _swords(true, 1)
	_require(results.size() == 12 and _av.size() == 9, "all local/remote and fail/pass scenarios observed")
	var file := FileAccess.open(_out.path_join("receipt.json"), FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_string(JSON.stringify({"mode":Army.EIGHT,"driver":AudioServer.get_driver_name(),
		"cases":results,"av":_av,"ok":not failed}, "  "))
	file.close()
	_session.stop()
	print("EQUIP_TRIGGER_LIVE mode=", Army.EIGHT, " cases=", results.size(), " av=", _av.size(), " ok=", not failed)
	quit(1 if failed else 0)
