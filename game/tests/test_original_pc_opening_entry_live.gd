extends SceneTree
## Actual Army8 host, input and frame samples, plus boundary-step verification.
const App := preload("res://presentation/original_pc/front/demo_match.gd")
const Scene := preload("res://presentation/original_pc/front/demo_match.tscn")
const Table := preload("res://presentation/original_pc/table/table.gd")
const Clip := preload("res://presentation/original_pc/table/interaction_clip.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")
const Session := preload("res://application/match_session.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const ENDS := [60, 93, 110]
const FIGHT := "res://assets/local/original_pc/interaction/fight.mp3"

var _app: App
var _table: Table
var _state: Session.Kernel
var _session: Session
var _opening_batch: Array[Dictionary] = []
var _sent: Array[Dictionary] = []
var _checks: Array[Dictionary] = []
var _out := ""


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String, data: Dictionary = {}) -> bool:
	_checks.append({"check": what, "ok": ok, "data": data})
	print("PC_ENTRY ", "PASS " if ok else "FAIL ", what, " ", data)
	return ok


func _paint(frames := 3) -> void:
	for i in frames: await process_frame


func _capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	var bitmap := root.get_texture().get_image()
	_check(bitmap.save_png(_out.path_join(name + ".png")) == OK, "Windows frame " + name)


func _pointer(loc: Vector2, event_type: int) -> void:
	if event_type in [0,1]:
		var e := InputEventMouseMotion.new()
		e.position = loc
		e.global_position = loc
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if event_type == 1 else 0
		root.push_input(e, true)
	else:
		var e := InputEventMouseButton.new()
		e.position = loc
		e.global_position = loc
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = event_type == 2
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if e.pressed else 0
		root.push_input(e, true)


func _center(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


func _fixture() -> Session.Kernel:
	var ids := [802,3,5,10,1,4,6,12]
	var deck: Array = [["spade",7,"sha"], ["diamond",6,"qinggang"]]
	for i in 82: deck.append(["club",5,"chitu"])
	var rules := {
		"heroes":ids.map(func(id: int) -> String: return Heroes.key(id)),
		"roles":["zhu","zhong","fan","nei","fan","fan","zhong","fan"],
		"deck":deck,
	}
	var state := Session.Kernel.new()
	if not state.start_military_hero_batch(278,Heroes.key(ids[0]),Army.EIGHT,rules,Heroes.REVISION_B5_V1):
		return null
	for i in 32:
		var actor := state.waiting_seat()
		var request: Dictionary = state.view_for(actor).decision
		if actor == 0 and request.kind == "play":
			return state
		var choice: Dictionary = request.options[0]
		for op: Dictionary in request.options:
			if op.action == "pass":
				choice = op
				break
		if not state.submit(actor,request.request_id,request.revision,choice.id).ok:
			return null
	return null


func _open(style: String, motion := "full") -> bool:
	Prefs.live().choose_opening_effect(style)
	Prefs.live().choose_motion(motion)
	_opening_batch.clear()
	_sent.clear()
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_app._rule_mode = Army.EIGHT
	_app._new_table()
	_table = _app._table as Table
	_session = _app._session
	_session.changed.connect(func(_view: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.presentation_events.connect(func(batch: Array[Dictionary], _view: Dictionary) -> void:
		if batch.any(func(ev: Dictionary) -> bool: return ev.kind == "match_start"):
			_opening_batch.assign(batch))
	_table.choice_requested.connect(func(id: int, revision: int, choice: String) -> void:
		_sent.append({"request_id":id,"revision":revision,"command":choice}))
	await _paint()
	_state = _fixture()
	if _state == null:
		return false
	_session._begin_live(_state, Army.EIGHT)
	return _opening_batch.filter(func(ev: Dictionary) -> bool: return ev.kind == "match_start").size() == 1


func _drain() -> void:
	var loads := root.get_node("VisualLoads")
	var until := Time.get_ticks_msec() + 5000
	while not loads._pending.is_empty() and Time.get_ticks_msec() < until: await process_frame
	_app.queue_free()
	await _paint()


func _case_style(path: String, i: int) -> void:
	if not _check(await _open(path), "production Army8 opening", {"style":path}):
		return
	var clip: Clip = _table._opening
	if not _check(clip != null and int(clip.get_meta("opening_style",0)) == i,
			"asset matches requested style", {"style":i}):
		await _drain()
		return
	var player: AnimationPlayer = clip.player
	var ending := float(ENDS[i-1]) / 60.0
	var authored_full := player.get_animation(Clip.PLAY)
	_check(is_equal_approx(player.get_section_start_time(),0.0) and is_equal_approx(player.get_section_end_time(),ending)
		and is_equal_approx(authored_full.length,ending + 1.0/60.0) and authored_full.loop_mode == Animation.LOOP_NONE,
		"runtime section ends on authored marker without editing sampled resource", {"style":i,"seconds":ending})
	# This inspects the existing Fight route only; Dummy does not establish speaker output.
	var impact: AudioStreamPlayer = _app._battle_audio._impact_fx
	_check(impact.stream != null and impact.stream.resource_path == FIGHT, "existing Fight cue remains on the same start batch")
	var now := player.current_animation_position
	await _paint()
	_check(player.current_animation_position > now, "live draw advances actual opening frames")
	player.seek(0.50, true)
	await _capture("0%d-%s" % [i,path])
	if i == 3:
		await _during_input(clip)
		root.size = Vector2i(1024,768)
		await _paint()
		_check(_table._opening == clip and clip.position.is_equal_approx(_table.size*0.5)
			and clip.scale.is_equal_approx(Vector2.ONE * minf(_table.size.x / 1334.0,_table.size.y / 750.0)),
			"resize repositions current opening without replay")
		await _capture("04-axes-1024x768")
	if not _check(_table._opening == clip, "original opening is still alive for boundary step"):
		await _drain()
		return
	player.seek(ending - 0.5/60.0,true)
	_check(_table._opening == clip and clip.visible, "node still visible immediately before End")
	player.advance(0.75/60.0)
	_check(_table._opening == null and not clip.visible, "authored End clears before the legacy last-sample duration")
	_table.show_battle_events(_opening_batch,false)
	_check(_table._opening == null, "old start notification cannot restart that table")
	await _drain()


func _during_input(clip: Clip) -> void:
	var view := _session.current_view()
	var deadline := int(view.decision_clock.deadline_ms)
	var bar := _table._self_timebar
	var previous_fraction := bar.fraction
	var material := _table.find_child("Hand_0",true,false) as Tile
	var target: Control = _table._layout_seats[1].face_hit
	if not _check(material != null and not material.disabled and bar.visible and bar.deadline_ms == deadline,
			"first actionable hand and its real decision clock are available during the opening"):
		return
	var hand := _center(material)
	var seat := _center(target)
	_pointer(hand,0)
	_pointer(hand,2)
	_pointer(seat,1)
	await _paint()
	_check(_table._card_drag != null and _table._card_drag.visible and _table._card_drag.hovered_seat == 1
		and clip.z_index > _table._card_drag.z_index and _sent.is_empty(),
		"existing drag preview accepts legal seat beneath the top opening")
	_check(bar.deadline_ms == deadline and bar.fraction < previous_fraction,
		"opening does not restart or pause actionable countdown")
	await _capture("05-active-drag-under-opening")
	_pointer(seat,3)
	await _paint()
	var uses: Array = _session.current_view().events.filter(func(ev: Dictionary) -> bool:
		return ev.kind == "use" and ev.get("actor",-1) == 0 and ev.get("target",-1) == 1 and ev.get("card","") == "sha")
	_check(_sent.size() == 1 and uses.size() == 1 and _table._opening == clip,
		"live opening neither blocks nor defers one legal committed input")


func _case_modal() -> void:
	if not _check(await _open("standard"), "fresh table starts another opening"):
		return
	var clip: Clip = _table._opening
	_table.set_settings_open(true)
	_check(clip != null and not clip.visible and _table._opening == null, "settings cancels an in-flight opening immediately")
	_table.set_settings_open(false)
	_table.show_battle_events(_opening_batch,false)
	_check(_table._opening == null, "closing settings does not replay old opening")
	await _drain()


func _case_reduced() -> void:
	if not _check(await _open("axes","off"), "motion-off game still starts"):
		return
	var view := _session.current_view()
	_check(_table._opening == null and view.decision.kind == "play" and _table._self_timebar.visible,
		"no opening overlay in motion-off, legitimate input still available")
	await _drain()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): _out = arg.trim_prefix("--capture-dir=")
	if DisplayServer.get_name() != "Windows" or not "--isolated-prefs" in args or not _out.is_absolute_path():
		quit(2)
		return
	root.size = Vector2i(1334,750)
	Prefs.live().choose_audio_level("music",0)
	Prefs.live().choose_audio_level("voice",0)
	Prefs.live().choose_audio_level("effects",100)
	await _case_style("standard",1)
	await _case_style("blades",2)
	await _case_style("axes",3)
	await _case_modal()
	await _case_reduced()
	var file := FileAccess.open(_out.path_join("receipt.json"),FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"checks":_checks,"engine":Engine.get_version_info()},"\t"))
		file.close()
	quit(0 if _checks.all(func(t: Dictionary) -> bool: return t.ok) else 1)
