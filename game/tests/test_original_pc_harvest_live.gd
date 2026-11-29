extends SceneTree
## Actual native Windows GUI input, visible responsive layouts and v4 save/replay.

const Scene := preload("res://presentation/original_pc/table/harvest_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const C := preload("res://content/identity_catalog.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const BASE := Vector2i(1334,750)
const NARROW := Vector2i(540,420)
const ATLAS := "res://assets/local/original_pc/harvest/harvest_atlas.gd"
var _app: App
var _session: Session
var _tray: Control
var _table: Control
var _out := ""
var _checks := 0
var _snapshots: Array[String] = []
var _layouts: Array[Dictionary] = []
var _errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _require(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and "--seed=20" in OS.get_cmdline_user_args() and _out.is_absolute_path()
			and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"real Windows renderer, deterministic seed, isolated preferences and fresh output"):
		return
	root.size = BASE
	root.unresizable = true
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.replay_path = _out.path_join("legacy-must-not-write.json")
	_session.pc_identity_replay_path = _out.path_join("v3-must-not-write.json")
	_session.harvest_replay_path = _out.path_join("identity-v4-live.json")
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(_errors.append)
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music",0)
	Prefs.live().choose_audio_level("effects",80)
	Prefs.live().choose_identity_opening_redraw("disabled")
	if not await _enter() or not await _wide_counter() or not await _narrow_picks():
		return
	var record: Dictionary = await _settle_and_replay()
	if record.is_empty() or not await _nullify_visual():
		return
	if not _require(_errors.is_empty() and not FileAccess.file_exists(_session.replay_path)
			and not FileAccess.file_exists(_session.pc_identity_replay_path), "no diagnostics or v1/v3 replay overwrite"):
		return
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	var deadline := Time.get_ticks_msec()+3000
	while Loads.live().is_processing() and Time.get_ticks_msec()<deadline:
		await process_frame
	await _settle()
	if not _require(not Loads.live().is_processing(), "drain presentation loads on exit"):
		return
	var file := FileAccess.open(_out.path_join("harvest-live.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"status":"PASS","assertions":_checks,
		"screens":_snapshots, "layouts":_layouts, "seed":20, "winner":_winner(record),
		"replay_hash":record.hash, "commands":record.commands.size(),
		"engine":Engine.get_version_info().string, "renderer":RenderingServer.get_current_rendering_method()}, "  ", true, true)+"\n")
	file.close()
	print("ORIGINAL_PC_HARVEST_LIVE PASS: ",_checks," assertions · ",_snapshots.size()," Windows frames")
	quit()


func _enter() -> bool:
	await _settle()
	if not _require(not ResourceLoader.has_cached(ATLAS), "native title does not load the separate harvest tray"):
		return false
	for name_at in ["OfflineMode","identity","ModeStart"]:
		if not await _tap(_node(name_at)):
			return false
	var deadline := Time.get_ticks_msec()+5000
	while _app._page != "picker" and Time.get_ticks_msec()<deadline:
		await process_frame
	if not _require(_app._page == "picker" and not ResourceLoader.has_cached(ATLAS), "existing picker remains independent"):
		return false
	for name_at in ["FreeChoose","Hero_zhangfei"]:
		if not await _tap(_node(name_at)):
			return false
	_table = _app._table
	var view := _view()
	return _require(view.seed == 20 and _session.pc_identity_harvest and view.players[0].role == "zhu"
		and _session._kernel.replay_record().ruleset == C.PC_HARVEST_RULESET
		and view.hand.any(func(c: Dictionary) -> bool: return c.type == "wugu")
		and view.hand.any(func(c: Dictionary) -> bool: return c.type == "wuxie"),
		"shuffled v4 deck, with Wugu and Wuxie in actual four-seat local match")


func _wide_counter() -> bool:
	var wugu := _type_in_hand("wugu")
	if not await _tap(_node("Hand_%d" % wugu)) or not await _tap(_node("ConfirmAction")):
		return false
	_tray = _table.get_node_or_null("Harvest")
	var audio := _app.find_child("CardFx",true,false) as AudioStreamPlayer
	if not _require(_view().decision.kind == "counter" and _view().decision.target == 0
			and _tray != null and _tray.is_visible_in_tree() and _view().harvest.slots.size() == 4
			and audio.stream != null and audio.stream.resource_path.ends_with("harvest/card_6_1.mp3"),
			"real use reveals four cards, keeps local Wuxie controls and selects retail spoken cue"):
		return false
	if not _geometry("wide_wuxie",false) or not await _capture("01-wide-wuxie.png"):
		return false
	if not await _tap(_node("SkipCurrentWuxie")):
		return false
	var view := _view()
	if not _require(view.decision.kind == "harvest_pick" and view.harvest.target == 0
			and _table._ignored_card_use == view.harvest.card_use and _table._flow.get_child_count() == 0,
			"current ignore passes counter, opens your pool without a second confirmation"):
		return false
	if not _geometry("wide_pick",true) or not await _capture("02-wide-pick.png"):
		return false
	var still: int = view.revision
	var card := _slot_tile(view.harvest.slots[0].card.id)
	var at := card.get_global_rect().get_center()
	_table._open_deck(_table._deck_entry)
	await _settle()
	if not _require(not _tray.visible and card.disabled, "deck overlay removes pool input"):
		return false
	await _pointer(at,false,false)
	_table._dismiss_deck()
	await _settle()
	if not _require(_view().revision == still and _tray.visible and not card.disabled, "closing deck restores the same pick without sending it"):
		return false
	_app._show_settings()
	await _settle()
	if not _require(not _tray.visible and card.disabled, "settings blocks and hides in-progress pool"):
		return false
	_app._close_settings()
	await _settle()
	return _require(_view().revision == still and _tray.visible and not card.disabled, "pool survives reopening table")


func _narrow_picks() -> bool:
	Prefs.live().choose_aspect("9:20")
	root.size = NARROW
	await _settle()
	if not await _capture("03-portrait-pick.png") or not _geometry("9x20_pick",true):
		return false
	var view := _view()
	var root_id: int = view.harvest.card_use
	var pick_id: int = view.harvest.slots[0].card.id
	var face := _slot_tile(pick_id)
	if not await _tap(face,true,true):
		return false
	if not _require(_view().revision == view.revision and not face.disabled, "cancelled touch does not submit"):
		return false
	if not await _tap(face,true):
		return false
	var next := _view()
	if not _require(next.revision == view.revision+1 and next.harvest.target == 1
			and _table._ignored_card_use == root_id and next.decision.kind == "counter"
			and face.disabled and _tray.get_node("Slot_%d/OwnerPortrait" % pick_id).visible,
			"native touch submits one pick; it becomes read-only with owner's face"):
		return false
	if not _geometry("9x20_wuxie",false) or not await _capture("04-portrait-wuxie.png"):
		return false
	if not _require(_table._try_pass_wuxie(), "scoped ignore automatically passes only the next remote Wuxie"):
		return false
	await _settle()
	next = _view()
	if not _require(next.decision.is_empty() and next.harvest.stage == "harvest_pick" and next.harvest.target == 1,
			"remote seat's options stay private and pool is spectator-only"):
		return false
	var still: int = next.revision
	await _pointer(face.get_global_rect().get_center(),true,false)
	if not _require(_view().revision == still and _tray._picks.is_empty(), "touch on claimed slot cannot submit"):
		return false
	_session._tick()
	await _settle()
	if not _require(_view().harvest.target == 2 and _table._try_pass_wuxie(), "second remote target follows the same scoped rule"):
		return false
	await _settle()
	_session._tick()
	await _settle()
	if not _require(_view().harvest.target == 3 and _table._try_pass_wuxie(), "last target may still be countered before auto-pick"):
		return false
	await _settle()
	var done := _view()
	return _require(not done.has("harvest") and done.decision.kind == "play" and not _tray.visible
		and _table._ignored_card_use == -1 and done.events.any(func(e: Dictionary) -> bool:
			return e.kind == "harvest_take" and e.actor == 3 and e.automatic),
		"last card auto-taken, one use closes, the prior ignore and panel clear")


func _settle_and_replay() -> Dictionary:
	# Terminal run skips presentation churn only for the remainder; its
	# actual starting deck, prior UI choices and normal save path are kept.
	var sim: RefCounted = _session._kernel
	for i in 1600:
		if sim.finished():
			break
		var seat: int = sim.waiting_seat()
		var v: Dictionary = sim.view_for(seat)
		var opt := Ai.pick(v)
		if opt.is_empty() or not sim.submit(seat,v.decision.request_id,v.revision,opt.id).ok:
			_require(false, "AI could not finish ordinary match at step %d" % i)
			return {}
	if not _require(sim.finished() and sim.audit_zones().is_empty(), "real deck reached terminal state"):
		return {}
	_session._publish()
	if not _require(FileAccess.file_exists(_session.harvest_replay_path), "actual session saved v4 separately"):
		return {}
	var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_session.harvest_replay_path))
	var result := Replay.validate_replay(record,false)
	if not _require(result.ok and not result.winner.is_empty(), "on-disk v4 reconstructs the live game"):
		return {}
	Prefs.live().choose_aspect("auto")
	root.size = BASE
	_app._open_replay()
	_table = _app._table
	await _settle()
	if not _require(_view().replay and _view().replay_index == 0, "actual replay entry starts from the original deal"):
		return {}
	if not await _tap(_node("ReplayStep")) or not await _tap(_node("ReplayStep")):
		return {}
	_tray = _table.get_node_or_null("Harvest")
	if not _require(_tray != null and _tray.visible and _tray._picks.is_empty() and _view().harvest.target == 0
		and _view().decision.is_empty(), "pause and step show the same pool read-only"):
		return {}
	if not await _capture("05-replay-readonly.png"):
		return {}
	return record


func _nullify_visual() -> bool:
	# A second real-deck run selects Wuxie rather than "本轮忽略", so
	# the actual blocked portrait and the surviving remote choices render.
	_session.stop()
	Prefs.live().choose_aspect("9:20")
	Prefs.live().choose_motion("off")
	root.size = NARROW
	_app._start_match(20,"zhangfei")
	_table = _app._table
	if not await _tap(_node("Hand_%d" % _type_in_hand("wugu"))) or not await _tap(_node("ConfirmAction")):
		return false
	_tray = _table.get_node_or_null("Harvest")
	if not _require(_view().decision.kind == "counter" and _view().decision.target == 0,
			"narrow board has the actual Wuxie decision, not an automatic pass"):
		return false
	if not await _capture("06-portrait-responsive.png") or not _geometry("9x20_actual_wuxie",false):
		return false
	if not _require(_layouts.back().hit_px[1] >= 43.5, "the read-only pool stays readable during the portrait Wuxie prompt"):
		return false
	for button: Control in _table._flow.get_children():
		var hit := _global_px(button)
		if not _require(hit.size.x >= 43.5 and hit.size.y >= 43.5
				and not hit.intersects(_global_px(_table._scroll)) and not _table.get_node("SkillArea").visible,
				"size and non-overlap of active 9:20 response target "+String(button.name)):
			return false
	if not await _tap(_node("Hand_%d" % _type_in_hand("wuxie")),true) or not await _tap(_node("ConfirmAction"),true):
		return false
	if not _require(_view().decision.is_empty() and _view().harvest.target == 1
			and _view().harvest.blocked == [0] and _tray._picks.is_empty(),
			"Wuxie blocks only local target; the entire pool is still available to the next seat"):
		return false
	Prefs.live().choose_aspect("auto")
	root.size = BASE
	await _settle()
	var stamp := _tray.get_node_or_null("Nullified_0") as TextureRect
	var head := stamp.get_node_or_null("Portrait") as TextureRect if stamp != null else null
	if not _require(stamp != null and stamp.is_visible_in_tree() and stamp.get_node("Cross").visible
			and head != null and head.texture != null and _global_px(stamp).encloses(_global_px(head)),
			"original blocked-seat cross and its portrait stay inside the stamp after resize"):
		return false
	if not await _capture("07-nullified-seat.png"):
		return false
	_session._tick()
	_session._tick()
	_session._tick()
	var done := _view()
	return _require(not done.has("harvest") and done.events.any(func(e: Dictionary) -> bool:
		return e.kind == "harvest_end" and e.leftovers.size() == 1),
		"true nullification leaves exactly one unchosen physical card")


func _geometry(tag: String, actionable: bool) -> bool:
	var h: Dictionary = _view().harvest
	var region := _global_px(_tray)
	var hand := _global_px(_table._scroll)
	var min_hit := Vector2(INF,INF)
	var first_y := -1.0
	var columns := 0
	var seen: Array[Rect2] = []
	for slot: Dictionary in h.slots:
		var face := _slot_tile(slot.card.id)
		var hit := _global_px(face)
		if not _require(region.encloses(hit) and not hand.intersects(hit)
				and not seen.any(func(a: Rect2) -> bool: return a.intersects(hit)), "each visible tile fits without overlap "+tag):
			return false
		if seen.is_empty():
			first_y = hit.position.y
		if is_equal_approx(first_y,hit.position.y):
			columns += 1
		seen.append(hit)
		if slot.taken_by < 0:
			min_hit = Vector2(minf(min_hit.x,hit.size.x),minf(min_hit.y,hit.size.y))
		if not _require(face.disabled == (not actionable or slot.taken_by >= 0), "slot owns input only while offered "+tag):
			return false
	var controls: Array = _table._flow.get_children()
	for button: Control in controls:
		if not _require(not _global_px(button).intersects(region), "tray does not cover "+String(button.name)):
			return false
	var prompt := _table.get_node("Prompt") as Control
	if prompt.visible and not _require(not region.intersects(_global_px(prompt)), "tray does not cover the Wuxie prompt "+tag):
		return false
	_layouts.append({"tag":tag, "outside_hand":true, "columns":columns,
		"hit_px":[min_hit.x,min_hit.y], "tray_px":[region.size.x,region.size.y], "window":[root.size.x,root.size.y]})
	print("HARVEST_GEOMETRY ", JSON.stringify(_layouts.back()))
	return _require(not actionable or (min_hit.x >= 43.5 and min_hit.y >= 43.5), "actual pixel target at least 44px "+tag)


func _global_px(control: Control) -> Rect2:
	return root.get_stretch_transform() * (control.get_global_transform() * Rect2(Vector2.ZERO,control.size))


func _slot_tile(id: int) -> BaseButton:
	return _tray.get_node("Slot_%d/Hand_%d" % [id,id]) as BaseButton


func _type_in_hand(kind: String) -> int:
	for card: Dictionary in _view().hand:
		if card.type == kind:
			return int(card.id)
	return -1


func _tap(button: BaseButton, touch := false, cancel := false) -> bool:
	await _settle()
	if not _require(button != null and not button.disabled and button.is_visible_in_tree(), "eligible live widget"):
		return false
	var hit := button.get_global_rect()
	var parent: Node = button.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			parent.ensure_control_visible(button)
			await _settle()
			hit = button.get_global_rect().intersection(parent.get_global_rect())
			break
		parent = parent.get_parent()
	if not _require(hit.size.x > 3.0 and hit.size.y > 3.0, "visible widget "+String(button.name)):
		return false
	await _pointer(hit.get_center(),touch,cancel)
	await _settle()
	return true


func _pointer(at: Vector2, touch: bool, cancel: bool) -> void:
	for pressed in [true,false]:
		if touch:
			var e := InputEventScreenTouch.new()
			e.window_id = root.get_window_id()
			e.index = 0
			e.position = root.get_stretch_transform() * at
			e.pressed = pressed
			e.canceled = not pressed and cancel
			Input.parse_input_event(e)
			Input.flush_buffered_events()
			await process_frame
		else:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
			e.pressed = pressed
			e.position = at
			e.global_position = at
			root.push_input(e,true)


func _settle() -> void:
	for _i in 5:
		await process_frame


func _capture(file: String) -> bool:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if not _require(frame.get_size() == root.size and frame.save_png(_out.path_join(file)) == OK, "real frame "+file):
		return false
	_snapshots.append(file)
	return true


func _node(key: String) -> BaseButton:
	return _app.find_child(key,true,false) as BaseButton


func _view() -> Dictionary:
	return _session.current_view()


func _winner(record: Dictionary) -> String:
	return Replay.validate_replay(record,false).winner


func _require(ok: bool, message: String) -> bool:
	_checks += 1
	if not ok:
		push_error("ORIGINAL_PC_HARVEST_LIVE FAIL [%d] %s" % [_checks,message])
		quit(1)
	return ok
