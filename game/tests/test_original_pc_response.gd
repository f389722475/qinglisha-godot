extends SceneTree
## Real Windows surface, real accepted requests and unchanged deterministic rules.
## Manual remote driver only chooses an offered legal move for each fixture.

const Scene := preload("res://presentation/original_pc/table/combined_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Arena := preload("res://presentation/original_pc/table/table.gd")
const Rules := preload("res://rules/match_kernel.gd")
const Session := preload("res://application/match_session.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Prefs := preload("res://application/client_preferences.gd")
const BASE := Vector2i(1334, 750)
var _app: App
var _session: Session
var _rules: Rules
var _board: Arena
var _captures: Array[String] = []
var _branches: Array[Dictionary] = []
var _fixtures := {}
var _out := ""
var _checks := 0
var _judgments: Array[Array] = []
var _virtual_shan: Array[Array] = []
var _counter_fx: Array[Array] = []
var _generic: Array[Array] = []
var _audio: AudioStreamPlayer
var _capture_audio := AudioEffectCapture.new()
var _bus := -1
var _peak := 0.0


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty(),
			"use an empty receipt directory, real Windows viewport and isolated prefs"):
		return
	root.unresizable = true
	root.size = BASE
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.replay_path = _out.path_join("unused-identity-result.json")
	Prefs.live().choose_identity_opening_redraw("disabled")
	Prefs.live().choose_audio_level("music", 0)
	_audio = _app.find_child("CardFx", true, false)
	_bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(_bus, &"QA Response Card")
	_capture_audio.buffer_length = 0.45
	AudioServer.add_bus_effect(_bus, _capture_audio)
	_audio.bus = &"QA Response Card"
	# Keep the session's normal changed/cue/sound handlers. Cancel only the
	# autonomous turn timer after publication, so the known inputs are deterministic.
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	await _frame()
	if not await _bagua(true, "full", false) or not await _bagua(false, "full", false):
		return
	if not await _bagua(false, "reduced", true) or not await _bagua(true, "off", true):
		return
	if not await _wuxie(false) or not await _wuxie(true):
		return
	if not await _playback(_fixtures["red-full"], true) or not await _playback(_fixtures["wuxie-pair"], false):
		return
	var file := FileAccess.open(_out.path_join("response-test.json"), FileAccess.WRITE)
	if not _ok(file != null and _peak > 0.0005 and not FileAccess.file_exists(_session.replay_path),
			"decoded original card audio and no overwrite of any original or active save"):
		return
	file.store_string(JSON.stringify({"status":"PASS","checks":_checks,"display":DisplayServer.get_name(),
		"engine":Engine.get_version_info().string,"branches":_branches, "captures":_captures, "paused_replay_cases":2,
		"original_card_pcm_peak":_peak}, "  ",true)+"\n")
	file.close()
	print("ORIGINAL_PC_RESPONSE PASS: %d assertions, %d snapshots, 6 deterministic branches" % [_checks,_captures.size()])
	_session.stop()
	_audio.stop()
	_audio.bus = &"Master"
	AudioServer.remove_bus(_bus)
	root.remove_child(_app)
	_app.queue_free()
	await process_frame
	quit()


func _deck(local: Array, rival: Array, tail: Array) -> Array:
	var deck: Array = []
	for hand: Array in [local, rival, [], []]:
		deck.append_array(hand)
		for i in range(hand.size(), 4):
			deck.append(["club", i+1, "sha"])
	deck.append_array(tail)
	for i in 44:
		deck.append(["spade", i % 13 + 1, "sha"])
	return deck


func _spec(key: String, suit := "spade", value := 2) -> Array:
	return [suit,value,key]


func _start(hero: String, setup: Dictionary, seed: int) -> bool:
	_app._new_table()
	_rules = Rules.new()
	if not _ok(_rules.start_match(seed, hero, setup), "real fixture uses ordinary match bootstrap"):
		return false
	_session._begin_live(_rules, "identity")
	_session._timer.stop()
	_board = _app._table as Arena
	_judgments.clear()
	_virtual_shan.clear()
	_counter_fx.clear()
	_generic.clear()
	_board.source_judge_presented.connect(func(seq: int, seat: int, red: bool) -> void:
		_judgments.append([seq,seat,red]))
	_board.source_shan_played.connect(func(seq: int, seat: int) -> void:
		_virtual_shan.append([seq,seat]))
	_board.source_counter_played.connect(func(seq: int, seat: int, ordinal: int, clip: StringName) -> void:
		_counter_fx.append([seq,seat,ordinal,String(clip)]))
	_board._battle_fx.effect_spawned.connect(func(kind: String, seq: int) -> void:
		_generic.append([kind,seq]))
	return true


func _bagua(red: bool, quality: String, narrow: bool) -> bool:
	Prefs.live().choose_motion(quality)
	Prefs.live().choose_aspect("9:20" if narrow else "auto")
	root.size = Vector2i(540,420) if narrow else BASE
	await _frame()
	var deck := _deck([_spec("bagua"), _spec("shan"), _spec("shan")], [_spec("sha")],
		[_spec("sha"),_spec("sha"),_spec("sha"),_spec("sha"),_spec("tao","heart" if red else "club",9)])
	var data := {"roles":["zhu","fan","zhong","nei"],"heroes":["guanyu","zhangfei","zhaoyun","ganning"],"deck":deck}
	if not _start("guanyu", data, 211 if red else 212):
		return false
	if not await _input("use","bagua",0) or not await _input("end"):
		return false
	while _view().decision.get("kind") == "discard":
		var option := {}
		for face: Dictionary in _view().hand:
			if face.type == "sha":
				for choice: Dictionary in _view().decision.options:
					if choice.action == "discard" and choice.card == face.id:
						option = choice
						break
			if not option.is_empty():
				break
		if not _ok(not option.is_empty(), "discard leaves the real Shan in hand") or not await _local_choice(option):
			return false
	if not _drive_remote(1,"use","sha",0):
		return false
	var before := _view()
	if not _ok(before.decision.kind == "dodge" and _board._judge_panel == null
			and _board._prompt.text.contains("八卦阵") and _judgments.is_empty(), "request invites Bagua without revealing the next card"):
		return false
	if not await _input("armor"):
		return false
	var view := _view()
	var panel := _board._judge_panel
	var seq: int = _judgments[0][0] if not _judgments.is_empty() else -1
	var e := _event("judge")
	var shan := _event("respond","shan")
	var virtual: Button = _node("Played_%d" % shan.get("seq",-1)) as Button if red else null
	if not _ok(panel != null and panel.visible and _judgments == [[seq,0,red]] and int(e.shown.id) == 20
			and e.shown.suit == ("heart" if red else "club") and not _node("Played_%d" % seq)
			and panel._card.accessibility_name == ("%s9 桃" % ("♥" if red else "♣"))
			and panel._card.disabled and panel._card.get_mouse_filter_with_override() == Control.MOUSE_FILTER_IGNORE,
			"only the actual draw-20 judgment is rendered in the source panel, never an extra center face"):
		return false
	if not _ok(view.deck_count == before.deck_count - 1 and view.discard_count >= before.discard_count + 1
			and view.players[0].hp == 4 and view.hand.size() == before.hand.size() and _rules.audit_zones().is_empty(),
			"armor and animation consume exactly the one real judgment card, not a Shan from hand"):
		return false
	if red:
		var print_check := func(x: Dictionary) -> bool:
			return not String(x.frame).begins_with("num_") and not String(x.frame).begins_with("pokercolor")
		if not _ok(shan.get("virtual",false) and not shan.has("shown") and virtual != null and virtual.visible and virtual.disabled
				and virtual._layers.all(print_check)
				and virtual._virtual_mark != null and not _view().decision.has("kind")
				and _virtual_shan.size() == (1 if quality=="full" else 0), "red is a source virtual-mark face with no printed rank or physical card"):
			return false
	else:
		if not _ok(shan.is_empty() and view.decision.kind == "dodge"
				and _find(view.decision,"armor").is_empty() and not _find(view.decision,"respond","shan").is_empty()
				and _virtual_shan.is_empty(), "black lets the same target still respond with a real Shan"):
			return false
	var panel_box := panel.get_global_rect()
	if not _ok(_board.get_global_rect().encloses(panel_box)
			and not panel_box.intersects(_board._prompt.get_global_rect())
			and not panel_box.intersects(_board._played.get_global_rect())
			and _board._layout_seats.all(func(s: Control) -> bool: return not panel_box.intersects(s.get_global_rect())),
			"independent judge strip clears seats, prompt and central card row"):
		return false
	var label := "%s-%s" % ["red" if red else "black",quality]
	if quality == "full":
		var expected: Node2D = panel._check if red else panel._cross
		if not _ok(is_instance_valid(expected) and expected.visible and expected == panel._mark,
				"actual source marks installed and showing for the matching result only"):
			return false
		await create_timer(0.45).timeout
		if not await _snap("bagua-"+label+".png"):
			return false
		var revision: int = view.revision
		if red:
			_board.set_settings_open(true)
			await _frame()
			Prefs.live().choose_motion("off")
			_board.set_settings_open(false)
			await _frame()
			if not _ok(panel.visible and panel._timer.is_stopped() and not expected.visible
					and _judgments.size() == 1 and _view().revision == revision,
					"closing settings restores only the text and real face after disabling motion"):
				return false
		else:
			await create_timer(0.35).timeout
			if not _ok(expected.visible and not expected.get_node("AnimationPlayer").is_playing(),
					"cross holds the final source mark without an active animation clock"):
				return false
			await create_timer(1.5).timeout
			if not _ok(not panel.visible and _view().revision == revision and _view().decision == view.decision,
					"offline judge timeout leaves the failed-dodge decision untouched"):
				return false
	else:
		if not _ok(panel._mark == null and panel._timer.is_stopped() and _board._played.has_readable_lane()
				and panel._summary.text.contains("♥9" if red else "♣9")
				and panel._summary.get_theme_font_size("font_size") * _board._screen_unit() >= 10.0,
				"static result has no effect clock and remains on narrow canvas"):
			return false
		if not await _snap("bagua-"+label+"-9x20.png"):
			return false
	if not red:
		if not await _input("respond","shan"):
			return false
		var response := _event("respond","shan")
		if not _ok(_view().players[0].hp == 4 and _view().hand.size() == before.hand.size()-1
				and response.has("shown") and not response.get("virtual",false)
				and _rules.audit_zones().is_empty(), "the next real hand response can still cancel that attack"):
			return false
	var result := _fixture_receipt(label)
	if not _ok(not result.is_empty(), "rule state and public event stream replay byte-for-byte"):
		return false
	_branches.append(result)
	return true


func _wuxie(twice: bool) -> bool:
	Prefs.live().choose_motion("full")
	Prefs.live().choose_aspect("auto")
	root.size = BASE
	await _frame()
	var rival: Array = [_spec("wuxie","club",12)]
	var hand: Array = [_spec("juedou","diamond",1)]
	if twice:
		hand.append(_spec("wuxie","heart",8))
	var data := {"roles":["zhu","fan","zhong","nei"],"heroes":["guanyu","huangyueying","zhaoyun","ganning"],
		"deck":_deck(hand,rival,[])}
	if not _start("guanyu",data,215 if twice else 214):
		return false
	if not await _input("use","juedou",1):
		return false
	if twice:
		if not _ok(_board._prompt.text.contains("即将生效") and _board._prompt.text.contains("♦A"),"first live prompt shows the public material, source and target"):
			return false
		if not await _input("pass"):
			return false
	_capture_audio.clear_buffer()
	if not _drive_remote(1,"respond","wuxie"):
		return false
	var e := _event("respond","wuxie")
	var played := _node("Played_%d" % e.seq) as Button
	if not _ok(e.shown.id == 4 and played != null and played.accessibility_name == "♣Q 无懈可击"
			and _counter_fx == [[e.seq,1,1,"play"]] and _audio.stream.resource_path.ends_with("/response/card_13_2.mp3"),
			"first counter owns physical material and the source female voice; play aligns to affected target"):
		return false
	if not _ok(_board._counter_nodes[1].position.is_equal_approx(_board._layout_seats[1].position
			+ _board._layout_seats[1].PC_PIVOT * _board._layout_seats[1].scale), "counter is on the affected seat"):
		return false
	await create_timer(0.47).timeout
	if not await _snap("wuxie-first-%s.png" % ("pair" if twice else "single")):
		return false
	for sample: Vector2 in _capture_audio.get_buffer(_capture_audio.get_frames_available()):
		_peak = maxf(_peak,maxf(absf(sample.x),absf(sample.y)))
	# A real counter by Huang Yueying opens 集智 before the counter round resumes.
	if not _ok(_rules.view_for(1).decision.get("kind") == "jizhi", "the heroine's ordinary optional skill precedes the next counter"):
		return false
	if not _drive_remote(1,"pass"):
		return false
	var a := _view()
	if twice:
		if not _ok(a.decision.kind == "counter" and a.decision.negated and _board._prompt.text.contains("即将失效")
				and a.public_ordering_ids == [0,4] and _event("nullified").is_empty(),
				"only the accepted live response flips the prompt; original trick and first counter are both retained"):
			return false
		if not await _input("respond","wuxie"):
			return false
		var next := _event("respond","wuxie")
		var b := _view()
		if not _ok(next.shown.id == 1 and _counter_fx == [[e.seq,1,1,"play"],[next.seq,1,2,"play2"]]
				and _audio.stream.resource_path.ends_with("/response/card_13_1.mp3") and b.public_ordering_ids == [0,4,1]
				and _event("nullified").is_empty(), "second physical counter restores the trick and plays the other authored clip"):
			return false
		await create_timer(0.44).timeout
		if not await _snap("wuxie-second.png"):
			return false
		if not _drive_remote(1,"pass"):
			return false
		if not _ok(_view().players[1].hp == 2 and _event("damage","juedou").get("target",-1) == 1,
				"restored duel actually resolves after the second counter"):
			return false
	else:
		if not _ok(_view().players[1].hp == 3 and _event("nullified","juedou").has("seq")
				and _event("damage","juedou").is_empty(), "a single counter really cancels the duel"):
			return false
	var not_duplicate := func(x: Array) -> bool:
		return x[0] != "nullified" and _counter_fx.all(func(y: Array) -> bool: return x[1] != y[0])
	if not _ok(_view().public_ordering_ids.is_empty() and _rules.audit_zones().is_empty() and _generic.all(not_duplicate),
			"normal retirements use real zone projections; no generic duplicate counter pulse"):
		return false
	# Normal effect clock finishes on its own; not a second command.
	var revision: int = _view().revision
	await create_timer(1.02).timeout
	if not _ok(not _board._counter_nodes[1].visible and _view().revision == revision, "counter end never submits a command"):
		return false
	var result := _fixture_receipt("wuxie-pair" if twice else "wuxie-single")
	if not _ok(not result.is_empty(), "counter fixture reloads and reproduces exact public events"):
		return false
	_branches.append(result)
	return true


func _fixture_receipt(label: String) -> Dictionary:
	var record := _rules.replay_record()
	var rebuilt := Replay.start_record(record,true) as Rules
	if rebuilt == null:
		return {}
	for command: Dictionary in record.commands:
		if not rebuilt.submit(command.actor,command.request_id,command.revision,command.option).ok:
			return {}
	var ref := rebuilt.view_for(0)
	var original := _rules.view_for(0)
	if rebuilt.fingerprint() != _rules.fingerprint() or ref != original:
		return {}
	var event_text := JSON.stringify(ref.events,"",true,true)
	for seat in range(1,4):
		if JSON.stringify(rebuilt.view_for(seat).events,"",true,true) != event_text:
			return {}
	_fixtures[label] = record
	return {"label":label,"commands":record.commands.size(),"hash":record.hash,"events_sha256":event_text.sha256_text(),
		"judgments":_judgments.duplicate(true),"counters":_counter_fx.duplicate(true),"hp":[ref.players[0].hp,ref.players[1].hp]}


func _playback(record: Dictionary, bagua: bool) -> bool:
	_app._new_table()
	_session.stop()
	# Fixture decks are deliberately ineligible for production saves. Inject
	# the verified fixture at the same boundary as start_last_replay, then use
	# the real Session command stepping and the usual UI/audio recipients.
	_session._kernel = Replay.start_record(record, true)
	_session._record = record
	_session._mode = "replay"
	_board = _app._table as Arena
	Prefs.live().choose_motion("full")
	_session._publish()
	for i in record.commands.size():
		_session.step_playback()
	await _frame()
	if not _ok(_view().replay and not _view().playing and _view().decision.is_empty()
			and int(_view().replay_index) == record.commands.size() and _session._kernel.fingerprint() == record.hash,
			"a real paused MatchSession replay does not offer live choices or change the rule result"):
		return false
	if bagua:
		var panel := _board._judge_panel
		return _ok(panel != null and panel.visible and panel._check == null and panel._timer.is_stopped()
			and _board._shan_nodes.is_empty() and (_node("Played_%d" % _event("respond","shan").seq) as Control).visible,
			"paused red judgment retains the result and virtual face only")
	return _ok(_board._counter_nodes.is_empty() and _node("Played_%d" % _event("respond","wuxie").seq) != null,
		"paused counter chain retains the real latest face but starts neither Spine clip")


func _view() -> Dictionary:
	return _session.current_view()


func _find(d: Dictionary, action: String, card := "", target := -1) -> Dictionary:
	for op: Dictionary in d.get("options",[]):
		if op.action == action and (card.is_empty() or op.effective == card) and (target < 0 or op.target == target):
			return op
	return {}


func _event(kind: String, card := "") -> Dictionary:
	var items: Array = _view().events
	for i in range(items.size()-1,-1,-1):
		var e: Dictionary = items[i]
		if e.kind == kind and (card.is_empty() or e.get("card") == card):
			return e
	return {}


func _drive_remote(seat: int, action: String, card := "", target := -1) -> bool:
	var d: Dictionary = _rules.view_for(seat).decision
	var op := _find(d, action, card, target)
	if not _ok(not op.is_empty(), "remote fixture requests legal action %s at %d" % [action,seat]):
		return false
	var ok: bool = _rules.submit(seat,d.request_id,d.revision,op.id).ok
	if ok:
		_session._publish()
		_session._timer.stop()
	return _ok(ok, "remote publishes one real decision")


func _input(action: String, card := "", target := -1) -> bool:
	var choice := _find(_view().decision,action,card,target)
	if not _ok(not choice.is_empty(), "local GUI request has " + action + ":" + card):
		return false
	return await _local_choice(choice)


func _local_choice(choice: Dictionary) -> bool:
	var prior: int = _view().revision
	var id: int = choice.card
	if id >= 0:
		if not await _click("Hand_%d" % id):
			return false
		if choice.action == "use" and choice.target > 0:
			if not await _click("Seat_%d" % int(choice.target)):
				return false
		if not await _click("ConfirmAction"):
			return false
	else:
		if not await _click("Action_" + String(choice.action)):
			return false
	return _ok(_view().revision == prior+1, "one GUI click chain commits one command")


func _node(key: String) -> Node:
	return _board.find_child(key,true,false)


func _click(key: String) -> bool:
	await _frame()
	var b := _node(key) as BaseButton
	if not _ok(b != null and b.visible and not b.disabled, "usable control: " + key):
		return false
	var scroll := b.get_parent()
	while scroll != null and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	if scroll != null:
		scroll.ensure_control_visible(b)
		await _frame()
	var at := b.get_global_rect().get_center()
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e.position = at
		e.global_position = at
		root.push_input(e,true)
	await _frame()
	return true


func _frame() -> void:
	await process_frame
	await process_frame


func _snap(name: String) -> bool:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if not _ok(img.get_size() == root.size and img.save_png(_out.path_join(name))==OK, "real framebuffer " + name):
		return false
	_captures.append(name)
	return true


func _ok(ok: bool, note: String) -> bool:
	_checks += 1
	if not ok:
		push_error("ORIGINAL_PC_RESPONSE FAIL [%d]: %s" % [_checks,note])
		quit(1)
	return ok
