extends SceneTree
## Real host, rules, option IDs and Windows viewport. Fixed cards are injected
## only at the same MatchSession boundary as ordinary boot/replay.

const LIULI := preload("res://presentation/liuli/main.tscn")
const Arena := preload("res://presentation/liuli/arena.gd")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const Rules := preload("res://rules/match_kernel.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Ai := preload("res://rules/identity_ai.gd")
const Prefs := preload("res://application/client_preferences.gd")
const VisualLoads := preload("res://presentation/visual_loads.gd")
const BASE := Vector2i(1334,750)
const NARROW := Vector2i(540,420)
const PASS := "pass:-1:-1::"
var _out := ""
var _checks := 0
var _app: App
var _session: Session
var _board: Arena
var _rules: Rules
var _geometry: Array[Dictionary] = []
var _captures: Array[String] = []
var _branches: Array[Dictionary] = []
var _live: Array[Array] = []
var _errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):
			_out = a.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out)
			and DirAccess.get_files_at(_out).is_empty() and DirAccess.get_directories_at(_out).is_empty(),
			"Windows, fresh evidence directory and isolated preferences"):
		return
	root.unresizable = true
	root.size = BASE
	_app = LIULI.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.replay_path = _out.path_join("no-production-write.json")
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.storage_error.connect(func(msg: String) -> void: _errors.append(msg))
	Prefs.live().choose_identity_opening_redraw("disabled")
	Prefs.live().choose_round_clock_position(Prefs.DEFAULT_CLOCK_POSITION)
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_audio_level("music",0)
	await _settle()
	if not await _identity_chain() or not await _negative_and_restart() or not await _duel_autoplay():
		return
	var f := FileAccess.open(_out.path_join("wuxie-shortcut.json"), FileAccess.WRITE)
	if not _ok(f != null and _errors.is_empty() and not FileAccess.file_exists(_session.replay_path),
			"no storage errors or production replay written"):
		return
	f.store_string(JSON.stringify({
		"status":"PASS","engine":Engine.get_version_info().string,"display":DisplayServer.get_name(),
		"board":"liuli","checks":_checks,"branches":_branches,
		"geometry":_geometry,"captures":_captures
	}, "  ", true, true) + "\n")
	f.close()
	print("WUXIE_SHORTCUT PASS: liuli · %d assertions · %d captures" % [_checks,_captures.size()])
	_session.stop()
	root.remove_child(_app)
	_app.queue_free()
	# Requests issued by the real app still own loader tokens after its
	# screen is detached. Let the existing autoload collect them on shutdown.
	var loads := VisualLoads.live()
	var until := Time.get_ticks_msec() + 1800
	while loads.is_processing() and Time.get_ticks_msec() < until:
		await process_frame
	await _settle()
	if loads.is_processing():
		push_error("WUXIE_SHORTCUT FAIL: outstanding asset loads on exit")
		quit(1)
		return
	quit()


func _identity_chain() -> bool:
	var opening := [
		[_spec("wuxie","heart",8), _spec("shan"), _spec("sha"), _spec("guohe","diamond",7)],
		[_spec("wuxie","club",12), _spec("sha"), _spec("bagua"), _spec("sha")],
		[_spec("wuxie","spade",10), _spec("sha"), _spec("sha"), _spec("sha")],
		[_spec("sha"), _spec("sha"), _spec("sha"), _spec("sha")],
	]
	var setup := {"roles":["zhu","fan","zhong","nei"],"heroes":["zhangfei","guanyu","zhaoyun","ganning"],
		"deck":_deck(opening,[_spec("juedou","diamond",1),_spec("juedou","club",2)])}
	if not _start_identity(228, "zhangfei", setup):
		return false
	if not await _choose("use","juedou",1,16):
		return false
	var first := _view()
	if not _ok(first.decision.get("kind") == "counter" and not _board._skip_wuxie and not _board._clock_handle._skip_wuxie,
			"new game starts off, with an ordinary local counter prompt"):
		return false
	if not await _click("Hand_0"):
		return false
	if not _ok(not _button("ConfirmAction").disabled, "select real Wuxie before opening the menu"):
		return false
	if not await _click("RoundMenuButton") or not _check_toggle(false, false):
		return false
	if not await _capture("01-offer-and-clock.png"):
		return false
	if not await _click("Round_wuxie"):
		return false
	if not _ok(_board._skip_wuxie and _board._clock_handle._skip_wuxie and not _board._round_open()
			and _view().revision == first.revision + 1 and _rules.waiting_seat() == 1
			and _live.back() == [first.decision.request_id,first.revision,PASS] and _live.size() == 2
			and _view().hand == first.hand, "turning on uses the current legal pass, not the selected card"):
		return false
	if not _ok(not _session.local_choice(first.decision.request_id,first.revision,PASS)
			and _view().revision == first.revision + 1, "a stale duplicate still cannot bypass the host validation"):
		return false
	if not _remote(1,"respond","wuxie",4):
		return false
	var again := _view()
	if not _ok(again.decision.kind == "counter" and again.decision.negated and not _board._auto_timer.is_stopped()
			and _button("Action_pass") == null and _button("Hand_0").disabled
			and _board._prompt.text.contains("不出无懈") and _live.size() == 2,
			"same-chain inquiry is represented as skipped; no competing confirm/pass buttons"):
		return false
	Prefs.live().choose_aspect("9:20")
	root.size = NARROW
	await _settle()
	if not await _touch("RoundMenuButton",false) or not _check_toggle(false, true):
		return false
	if not _inspect_geometry("9:20", true):
		return false
	if not await _capture("02-active-9x20.png"):
		return false
	await create_timer(0.79).timeout
	if not _ok(_view().revision == again.revision and _board._auto_timer.is_stopped(),
			"open clock prevents the pending pass even after its normal delay"):
		return false
	if not await _touch("Round_wuxie",true) or not _ok(_view().revision == again.revision and _board._skip_wuxie
			and _board._round_open(), "a cancelled tap is inert"):
		return false
	# Close the clock into the real settings page, not a synthetic pause flag.
	if not await _click("Round_options") or not _ok(_app._settings_page != null and _board._settings_open,
			"the same shortcut menu still opens Settings"):
		return false
	await create_timer(0.79).timeout
	if not _ok(_view().revision == again.revision and _board._auto_timer.is_stopped(),
			"Settings blocks the pending request without clearing the mode"):
		return false
	_app._close_settings()
	await _settle()
	_app._confirm_leave()
	if not _ok(_app._exit_dialog.visible and _board._auto_timer.is_stopped(), "real exit confirmation also suspends the queued pass"):
		return false
	await create_timer(0.79).timeout
	if not _ok(_view().revision == again.revision and _board._skip_wuxie,
			"no accepted choice while exit confirmation is up"):
		return false
	_key(KEY_ESCAPE)
	await _settle()
	if not _ok(await _await_revision(again.revision + 1) and _rules.waiting_seat() == 2
			and _live.back() == [again.decision.request_id,again.revision,PASS],
			"cancelling exit submits exactly the resumed current pass"):
		return false
	if not _remote(2,"respond","wuxie",8):
		return false
	var fresh := _view()
	if not await _touch("RoundMenuButton",false) or not _check_toggle(false,true) or not await _touch("Round_wuxie",false):
		return false
	if not _ok(not _board._skip_wuxie and not _board._clock_handle._skip_wuxie and _board._auto_timer.is_stopped()
			and _view().revision == fresh.revision and _button("Action_pass") != null
			and not _button("Hand_0").disabled and _board._prompt.text.contains("无懈"),
			"turning off before a new acceptance gives that exact request back to the player"):
		return false
	if not await _capture("03-restored-offer-9x20.png") or not await _choose("respond","wuxie",-1,0):
		return false
	if not _ok(_view().players[1].hp == 4 and _event("nullified","juedou").has("seq")
			and _event("respond","wuxie").shown.id == 0 and _rules.audit_zones().is_empty(),
			"the retained card can be played to negate the actual duel"):
		return false

	Prefs.live().choose_aspect("auto")
	root.size = BASE
	await _settle()
	var play := _view()
	if not await _click("RoundMenuButton") or not _check_toggle(false, false) or not await _click("Round_wuxie"):
		return false
	if not _ok(_view().revision == play.revision and _board._skip_wuxie and _board._auto_timer.is_stopped()
			and _button("Action_end") != null, "enabling during play does not end that turn"):
		return false
	if not await _click("RoundMenuButton") or not _check_toggle(false,true) or not _inspect_geometry("auto",false):
		return false
	if not await _capture("04-active-landscape.png"):
		return false
	Prefs.live().choose_aspect("9:16")
	root.size = Vector2i(540,760)
	await _settle()
	if not _check_toggle(false,true) or not _inspect_geometry("9:16",true):
		return false
	Prefs.live().choose_aspect("21:9")
	root.size = Vector2i(1680,720)
	await _settle()
	if not _check_toggle(false,true) or not _inspect_geometry("21:9",false):
		return false
	_key(KEY_ESCAPE)
	Prefs.live().choose_aspect("auto")
	root.size = BASE
	await _settle()
	var record := _verify_replay("same-chain-skip-and-manual-cancel")
	if record.is_empty():
		return false
	return await _paused_replay(record)


func _negative_and_restart() -> bool:
	var cards := [
		[_spec("wuxie","heart",8), _spec("tao","heart",5), _spec("shan"), _spec("sha")],
		[_spec("wuxie","club",12), _spec("sha"), _spec("juedou"), _spec("sha")],
		[_spec("sha"), _spec("sha"), _spec("sha"), _spec("sha")],
		[_spec("sha"), _spec("sha"), _spec("sha"), _spec("sha")],
	]
	var setup := {"roles":["zhu","fan","zhong","nei"],"heroes":["zhangfei","guanyu","zhaoyun","ganning"],
		"deck":_deck(cards,[_spec("wuzhong","heart",1),_spec("juedou","club",2),_spec("sha"),_spec("sha"),
			_spec("sha"),_spec("sha")])}
	if not _start_identity(231,"zhangfei",setup):
		return false
	if not await _click("RoundMenuButton") or not _check_toggle(false,false) or not await _click("Round_wuxie"):
		return false
	if not await _choose("use","wuzhong",0,16):
		return false
	var one := _view()
	if not _ok(await _await_revision(one.revision + 1) and _rules.waiting_seat() == 1,
			"first separate trick skips only the local request"):
		return false
	if not _remote(1,"respond","wuxie",4):
		return false
	var same := _view()
	if not _ok(same.decision.negated and await _await_revision(same.revision + 1)
			and _event("nullified","wuzhong").has("seq"), "the ordinary negative result still resolves"):
		return false
	if not await _choose("use","juedou",1,17):
		return false
	var two := _view()
	if not _ok(two.decision.kind == "counter" and not two.decision.negated and _board._skip_wuxie
			and await _await_revision(two.revision + 1) and _rules.waiting_seat() == 1,
			"the next distinct trick is also skipped with the switch still on"):
		return false
	if not _remote(1,"pass") or not await _end_turn():
		return false
	if not _remote(1,"use","sha",5):
		return false
	var dodge := _view()
	if not _ok(dodge.decision.kind == "dodge" and _board._skip_wuxie and _board._auto_timer.is_stopped()
			and _button("Action_pass") != null and not _button("Hand_2").disabled,
			"ordinary Dodge stays manual, even though the gate is enabled"):
		return false
	await create_timer(0.77).timeout
	if not _ok(_view().revision == dodge.revision, "does not pass a Dodge after the auto delay"):
		return false
	if not await _choose("respond","shan",-1,2):
		return false
	if not _ok(_view().players[0].hp == 4 and _view().hand.any(func(c: Dictionary) -> bool: return c.id == 0)
			and _rules.audit_zones().is_empty(), "true Shan used; local Wuxie never consumed"):
		return false
	if _verify_replay("separate-tricks-and-dodge").is_empty():
		return false
	if not await _click("RoundMenuButton") or not await _click("Round_restart"):
		return false
	var prompt := _app.get_node_or_null("ConfirmRoundRestart") as ConfirmationDialog
	var displaced := _board
	if not _ok(prompt != null and prompt.visible and _board._skip_wuxie, "restart opens real confirm before mutating match"):
		return false
	prompt.get_ok_button().grab_focus()
	_key(KEY_ENTER)
	await _settle()
	_board = _app._table as Arena
	if not _ok(_board != displaced and _view().seed == 231 and _view().revision == 0
			and not _board._skip_wuxie and not _board._clock_handle._skip_wuxie,
			"confirmed restart remounts, idle default even at same seed, no stale command"):
		return false
	if not await _click("RoundMenuButton") or not _check_toggle(false,false):
		return false
	_key(KEY_ESCAPE)
	return _ok(not _board._round_open() and _view().revision == 0, "escape closes the original modal without a rule action")


func _duel_autoplay() -> bool:
	_app._new_table()
	# The fixed native seed gives the remote seat a real Duel and both
	# seats a Wuxie. On an unnegated Duel against itself, the AI responds.
	_rules = Rules.new()
	if not _ok(_rules.start_dianjiang(79,"guanyu","zhangfei",false), "fixed native duel seed, not an injected deck"):
		return false
	_session._begin_live(_rules,"single.dianjiang")
	_session._timer.stop()
	_mount()
	if not await _click("RoundMenuButton") or not await _click("Round_wuxie"):
		return false
	if not _remote(1,"use","juedou") or not _remote(1,"pass"):
		return false
	var v := _view()
	if not _ok(v.mode_id == "single.dianjiang" and v.decision.kind == "counter" and not v.decision.negated
			and Ai.pick(v).get("effective") == "wuxie" and v.players.size() == 2,
			"normal duel snapshot where the AI independently chooses the real Wuxie"):
		return false
	if not await _click("RoundMenuButton") or not await _click("Round_auto"):
		return false
	# Do not race a second auto action. We want the first accepted revision only.
	if not _ok(await _await_revision(v.revision + 1) and _board._autoplay
			and _event("respond","wuxie").get("actor") == 0 and _live[0][2] == Ai.pick(v).id,
			"full autoplay retains its own legal policy; skip mode does not override it"):
		return false
	if not await _click("RoundMenuButton") or not await _click("Round_auto"):
		return false
	if not _ok(not _board._autoplay and _board._skip_wuxie and _view().revision == v.revision + 1,
			"leaving autoplay restores the unchanged manual shortcut"):
		return false
	return not _verify_replay("single-dianjiang-autoplay-precedence").is_empty()


func _paused_replay(record: Dictionary) -> bool:
	_app._new_table()
	_session.stop()
	_session._kernel = Replay.start_record(record,true)
	_session._record = record
	_session._mode = "replay"
	_mount()
	_session._publish()
	for i in record.commands.size()-1:
		_session.step_playback()
	if not await _click("RoundMenuButton") or not _check_toggle(true,false):
		return false
	var cursor: int = _view().replay_index
	await _pointer_click(_button("Round_wuxie").get_global_rect().get_center())
	if not _ok(_board._round_open() and not _board._skip_wuxie and _view().replay_index == cursor
			and _session._kernel.replay_record().commands.size() == cursor,
			"disabled replay control cannot activate or advance a paused replay"):
		return false
	_key(KEY_ESCAPE)
	if not await _click("ReplayStep"):
		return false
	return _ok(_view().replay_index == record.commands.size() and _session._kernel.fingerprint() == record.hash,
		"the actual ReplayStep replays only its stored pass/respond commands")


func _end_turn() -> bool:
	if not await _choose("end"):
		return false
	while _view().decision.get("kind") == "discard":
		var candidates: Array = _view().decision.options.filter(func(o: Dictionary) -> bool: return o.card > 3)
		if not _ok(not candidates.is_empty(), "discard drawn filler, not protected fixture cards"):
			return false
		if not await _choose("discard","",-1,int(candidates[0].card)):
			return false
	return _ok(_rules.waiting_seat() == 1, "end turn goes to the real next seat")


func _start_identity(seed: int, hero: String, setup: Dictionary) -> bool:
	_app._new_table()
	_rules = Rules.new()
	if not _ok(_rules.start_match(seed,hero,setup), "valid deterministic Identity fixture"):
		return false
	_session._begin_live(_rules,"identity")
	_session._timer.stop()
	_mount()
	return true


func _mount() -> void:
	_board = _app._table as Arena
	_live.clear()
	_board.choice_requested.connect(func(req: int, rev: int, id: String) -> void:
		_live.append([req,rev,id]))


func _spec(key: String, suit := "spade", rank := 3) -> Array:
	return [suit,rank,key]


func _deck(hands: Array, next: Array) -> Array:
	var result: Array = []
	for hand: Array in hands:
		result.append_array(hand)
	result.append_array(next)
	for i in 38:
		result.append(_spec("sha","club",i%13+1))
	return result


func _view() -> Dictionary:
	return _session.current_view()


func _event(kind: String, card: String) -> Dictionary:
	var entries: Array = _view().events
	for i in range(entries.size()-1,-1,-1):
		var e: Dictionary = entries[i]
		if e.kind == kind and e.get("card") == card:
			return e
	return {}


func _find(decision: Dictionary, action: String, key: String, target: int, card: int) -> Dictionary:
	for o: Dictionary in decision.get("options",[]):
		if o.action == action and (key.is_empty() or key == o.effective) and (target < 0 or target == o.target) \
				and (card < 0 or card == o.card):
			return o
	return {}


func _choose(action: String, key := "", target := -1, card := -1) -> bool:
	var prior := _view()
	var option := _find(prior.decision,action,key,target,card)
	if not _ok(not option.is_empty(), "local legal option %s %s:%d (kind=%s)" % [action,key,card,prior.decision.get("kind")]):
		return false
	if option.card >= 0:
		if not await _click("Hand_%d" % option.card):
			return false
		if action == "use" and target > 0 and not await _click("Seat_%d" % target):
			return false
		if not await _click("ConfirmAction"):
			return false
	elif not await _click("Action_"+action):
		return false
	return _ok(_view().revision == prior.revision + 1, "one click sequence, one accepted local command")


func _remote(seat: int, action: String, key := "", card := -1) -> bool:
	var d: Dictionary = _rules.view_for(seat).decision
	var option := _find(d,action,key,0 if key == "sha" and action == "use" else -1,card)
	if not _ok(not option.is_empty() and _rules.submit(seat,d.request_id,d.revision,option.id).ok,
			"fixture chooses only a legal remote %s:%s at %d" % [action,key,seat]):
		return false
	_session._publish()
	_session._timer.stop()
	return true


func _verify_replay(name_at: String) -> Dictionary:
	var record := _rules.replay_record()
	var rebuilt := Replay.start_record(record,true)
	for command: Dictionary in record.commands:
		if not _ok(rebuilt.submit(command.actor,command.request_id,command.revision,command.option).ok,
			"standard replay accepts the same option"):
			return {}
	var view := _rules.view_for(0)
	var copy := rebuilt.view_for(0)
	var bytes := JSON.stringify(copy.events,"",true,true)
	if not _ok(view == copy and rebuilt.fingerprint() == record.hash and _rules.audit_zones().is_empty()
			and not JSON.stringify(record).contains("_skip_wuxie"), "same fingerprint, public facts and zones; no setting in recording"):
		return {}
	_branches.append({"label":name_at,"commands":record.commands,"fingerprint":record.hash,
		"public_events_sha256":bytes.sha256_text(),"local_signals":_live.duplicate(true),
		"hand":view.hand.map(func(c:Dictionary) -> String: return c.type)})
	return record


func _await_revision(rev: int) -> bool:
	var deadline := Time.get_ticks_msec() + 1800
	while _view().revision < rev and Time.get_ticks_msec() < deadline:
		await process_frame
	return _view().revision == rev


func _button(label: String) -> BaseButton:
	return _board.find_child(label, true, false) as BaseButton


func _check_toggle(disabled: bool, active: bool) -> bool:
	var b := _button("Round_wuxie")
	return _ok(_board._round_open() and b != null and b.is_visible_in_tree() and b.disabled == disabled
		and b.button_pressed == active and b.accessibility_name.contains("已开启" if active else "未开启"),
		"visible accessible switch has disabled=%s/on=%s" % [disabled,active])


func _inspect_geometry(ratio: String, narrow: bool) -> bool:
	var layer := _board._round_shortcuts
	var toggle := _button("Round_wuxie")
	var tr := root.get_stretch_transform()
	var target := tr * toggle.get_global_rect()
	var canvas := tr * _board.get_global_rect()
	var other := layer._top.get_children().filter(func(n: Control) -> bool: return n != toggle)
	if not _ok(canvas.grow(0.25).encloses(target) and target.size.x >= 43.95 and target.size.y >= 43.95
			and (layer._top.get_line_count() > 1 if narrow else true)
			and other.all(func(n: Control) -> bool: return not n.get_global_rect().intersects(toggle.get_global_rect())),
			"physical hit size and sibling clearance at %s: canvas=%s target=%s" % [ratio,canvas,target]):
		return false
	_geometry.append({"aspect":ratio,"window":[root.size.x,root.size.y],"hit_px":[target.size.x,target.size.y],
		"rows":layer._top.get_line_count(),"scroll_visible":layer._scroll.get_v_scroll_bar().visible})
	return true


func _click(label: String) -> bool:
	await _settle()
	var b := _button(label)
	if not _ok(b != null and b.is_visible_in_tree() and not b.disabled, "enabled control: " + label):
		return false
	var p := b.get_parent()
	while p != null and not p is ScrollContainer:
		p = p.get_parent()
	if p is ScrollContainer:
		p.ensure_control_visible(b)
		await _settle()
	await _pointer_click(b.get_global_rect().get_center())
	return true


func _pointer_click(at: Vector2) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e,true)
	await _settle()


func _touch(label: String, cancelled: bool) -> bool:
	await _settle()
	var b := _button(label)
	if not _ok(b != null and b.is_visible_in_tree() and not b.disabled, "touch target: "+label):
		return false
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.window_id = root.get_window_id()
		e.index = 0
		e.pressed = down
		e.canceled = not down and cancelled
		e.position = root.get_stretch_transform() * b.get_global_rect().get_center()
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame
	await _settle()
	return true


func _key(key: Key) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = key
		e.pressed = down
		root.push_input(e,true)


func _settle() -> void:
	for i in 4:
		await process_frame


func _capture(name_at: String) -> bool:
	await RenderingServer.frame_post_draw
	var pic := root.get_texture().get_image()
	if not _ok(pic.get_size() == root.size and pic.save_png(_out.path_join(name_at)) == OK, "real framebuffer: "+name_at):
		return false
	_captures.append(name_at)
	return true


func _ok(condition: bool, what: String) -> bool:
	_checks += 1
	if not condition:
		push_error("WUXIE_SHORTCUT FAIL [%d]: %s" % [_checks,what])
		quit(1)
	return condition
