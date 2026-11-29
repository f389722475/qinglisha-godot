extends SceneTree
## The real shell and session, the previous lab's pinned trace, no mocked choices.

const Scene := preload("res://presentation/original_pc/table/combined_candidate.tscn")
const App := preload("res://presentation/liuli/main.gd")
const Session := preload("res://application/match_session.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Replay := preload("res://rules/replay_codec.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const C := preload("res://content/identity_catalog.gd")
const BoardArt := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const Kernel := preload("res://rules/match_kernel.gd")
const BASE := Vector2i(1334, 750)
const FIXTURE_SHA := "d872e41f229b9e9887b71e5340d8af4c09a80ab2b1b572eaa4972a659030d485"
const EVENTS_SHA := "92216760596a4fa567b07668a4e8af0a84a1c399c21e2541500805b8aeb3cffe"
const RESULT_ART := "res://assets/local/original_pc/result/"

var _app: App
var _session: Session
var _out := ""
var _checks := 0
var _files := PackedStringArray()
var _errors := PackedStringArray()
var _events: Array[Dictionary] = []
var _sha: Array[Array] = []
var _shan: Array[Array] = []
var _hits: Array[Array] = []
var _live_hits: Array[Array] = []
var _expected_hits: Array[Array] = []
var _generic_damage: Array[int] = []
var _fx := {}
var _local := PackedStringArray()
var _window_checks: Array[Dictionary] = []
var _portrait_changes := 0
var _peak := 0.0
var _effect_capture := AudioEffectCapture.new()
var _card_capture := AudioEffectCapture.new()
var _bus := -1
var _card_bus := -1
var _voice: AudioStreamPlayer
var _impact: AudioStreamPlayer
var _hit: AudioStreamPlayer
var _card: AudioStreamPlayer
var _shan_peak := 0.0
var _played_layout := {}
var _local_shan_seq := -1
var _female_shan_played := false
var _skill_voice := ""
var _rescue_checks := {}
var _route_checks := {}
var _first_hand_node := 0
var _first_hand_sequence := -1
var _heals: Array[Array] = []
var _heal_pcm_peak := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var reference_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--replay-fixture="):
			reference_path = arg.trim_prefix("--replay-fixture=")
	if not _ok(DisplayServer.get_name() != "headless" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and "--seed=94" in OS.get_cmdline_user_args()
			and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_out)
			and DirAccess.get_files_at(_out).is_empty() and DirAccess.get_directories_at(_out).is_empty()
			and reference_path.is_absolute_path() and FileAccess.get_sha256(reference_path) == FIXTURE_SHA,
			"use Windows viewport, fresh outputs, isolated prefs and the immutable previous live recording"):
		return
	var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(reference_path))
	if not _ok(Replay.validate_replay(record, false).ok and record.seed == 94 and record.commands.size() == 33,
			"seed 94 reference is a complete normal recording"):
		return
	root.unresizable = true
	await process_frame
	root.size = BASE
	await _settle()
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.replay_path = _out.path_join("identity-live-replay.json")
	_session.duel_replay_path = _out.path_join("unused-duel.json")
	Prefs.live().choose_identity_opening_redraw("disabled")
	Prefs.live().choose_audio_level("music", 0)
	_voice = _app.get("_cue")
	_impact = _app.find_child("ImpactFx", true, false)
	_hit = _app.find_child("HitFx", true, false)
	_bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(_bus, &"Combined QA Impact")
	_effect_capture.buffer_length = 1.0
	AudioServer.add_bus_effect(_bus, _effect_capture)
	_impact.bus = &"Combined QA Impact"
	_hit.bus = &"Combined QA Impact"
	_card = _app.find_child("CardFx", true, false)
	_card_bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(_card_bus, &"Combined QA Card")
	_card_capture.buffer_length = 0.35
	AudioServer.add_bus_effect(_card_bus, _card_capture)
	_card.bus = &"Combined QA Card"
	_session.storage_error.connect(func(msg: String) -> void: _errors.append(msg))
	_session.presentation_events.connect(_observe_publication)

	if not await _enter_via_title():
		return
	if not await _trace(record):
		return
	var live_replay := _session.replay_path
	if not await _playback(record):
		return
	if not await _redraw_and_gear():
		return
	if not await _rescue_states():
		return
	if not await _ordinary_recovery():
		return
	if not _ok(_errors.is_empty() and FileAccess.get_sha256(live_replay) == FIXTURE_SHA
			and FileAccess.get_sha256(reference_path) == FIXTURE_SHA and not FileAccess.file_exists(_session.duel_replay_path),
			"later experiments and replay leave both recordings byte-for-byte intact"):
		return
	var file := FileAccess.open(_out.path_join("combined-test.json"), FileAccess.WRITE)
	if not _ok(file != null, "write receipt"):
		return
	file.store_string(JSON.stringify({
		"status": "PASS", "checks": _checks, "engine": Engine.get_version_info().string,
		"renderer": RenderingServer.get_current_rendering_method(), "display": DisplayServer.get_name(),
		"commands": record.commands.size(), "local_gui_commands": _local, "trace_fingerprint": record.hash,
		"public_events": 91, "public_events_sha256": EVENTS_SHA, "replay_sha256": FIXTURE_SHA,
		"rendered_portrait_delta_pixels": _portrait_changes, "skill_voice": _skill_voice,
		"impact_pcm_peak": _peak, "window_checks": _window_checks, "captures": _files,
		"shan_card_pcm_peak": _shan_peak, "shan_responses": _shan, "played_layout": _played_layout,
		"female_shan_source_cue": _female_shan_played,
		"strike_cues": _live_hits, "rescue_checks": _rescue_checks,
		"card_routes": _route_checks,
		"ordinary_heal_pcm_peak": _heal_pcm_peak,
	}, "  ", true) + "\n")
	file.close()
	print("ORIGINAL_PC_COMBINED PASS: %d assertions · 33 live/33 replay · %d real local clicks · variants, motion, dynamic portrait" %
		[_checks, _local.size()])
	await _cleanup()
	quit()


func _enter_via_title() -> bool:
	if not _ok(not ResourceLoader.has_cached(App.ORIGINAL_PC_TABLE)
			and not ResourceLoader.has_cached(RESULT_ART + "victory.tscn"), "title does not eagerly load table or result"):
		return false
	if not await _click("OfflineMode") or not await _click("identity"):
		return false
	# Start then back out before the next preparation frame. Exercise the
	# real selected button, not a separate loading implementation.
	var start := _node("ModeStart") as BaseButton
	if not _ok(start != null and not start.disabled and start.is_visible_in_tree(), "mode start is reachable before cancellation"):
		return false
	var cancel_at: Vector2 = _node("CloseSettings").get_global_rect().get_center()
	var begin_at := start.get_global_rect().get_center()
	_mouse(begin_at, true)
	_mouse(begin_at, false)
	if not _ok(start.disabled and _app._settings_page.preparing, "start gives immediate cancellable loading feedback"):
		return false
	await _pointer(cancel_at)
	if not await _until(func() -> bool: return not Loads.live().is_processing(), "discard the cancelled preparation ticket"):
		return false
	if not _ok(_app._page == "title" and _app._settings_page == null and _node("PickerBackdrop") == null
			and not ResourceLoader.has_cached(App.ORIGINAL_PC_TABLE), "cancelled picker neither instantiates nor compiles the candidate"):
		return false
	for key in ["OfflineMode", "identity"]:
		if not await _click(key):
			return false
	# Click, then observe the hidden staging frame after drawing, before the
	# following process-frame callback can publish and rename its container.
	await _settle()
	var begin: Vector2 = _node("ModeStart").get_global_rect().get_center()
	_mouse(begin, true)
	_mouse(begin, false)
	var staged: Control
	for i in range(120):
		await RenderingServer.frame_post_draw
		staged = _node("PreparingPicker") as Control
		if staged != null or _app._page == "picker":
			break
	if not _ok(staged != null and _app._page == "title" and not staged.is_visible_in_tree(),
			"source table assembles behind the menu before the picker is published"):
		return false
	var where: Vector2 = _node("CloseSettings").get_global_rect().get_center()
	await _pointer(where)
	await _settle()
	if not _ok(_app._page == "title" and not is_instance_valid(staged) and _node("PickerBackdrop") == null
			and _app._settings_page == null, "late cancellation frees the assembled table (page=%s, still alive=%s)" % [
				_app._page, is_instance_valid(staged)]):
		return false
	for key in ["OfflineMode", "identity", "ModeStart"]:
		if not await _click(key):
			return false
	if not await _until(func() -> bool: return _app._page == "picker", "first normal picker appears"):
		return false
	var preview := _node("PickerBackdrop") as Control
	if not _ok(preview != null and preview.get_script().resource_path == App.ORIGINAL_PC_TABLE
			and _session.current_view().is_empty() and preview.original_pc_menu.corner.disabled
			and not ResourceLoader.has_cached(RESULT_ART + "victory.tscn"), "picker has shared empty table and no settlement"):
		return false
	if not _ok(not preview.get_node("SourceHandCount").visible and not preview.get_node("SourcePhase").visible,
			"empty preview does not show live self stats or a phase"):
		return false
	if not await _click("FreeChoose") or not await _click("Hero_guanyu"):
		return false
	if not _ok(_app._table == preview and _app.get_node("MatchSession") == _session and _view().seed == 94
			and _view().players.size() == 4 and not preview.original_pc_menu.corner.disabled,
			"hero confirmation promotes the same source table into the same session"):
		return false
	_bind_fx(preview)
	return _private_badges(preview)


func _private_badges(board: Control) -> bool:
	for p: Dictionary in _view().players:
		var seat := board.get_node("Seat_%d" % int(p.id)) as Control
		var texture: Texture2D = seat.get_node("PanelArt/FrameOrigin/Role").texture
		var role: String = p.role
		if not _ok(not p.has("hand") and (p.id == 0 or role.is_empty() or role == "zhu")
				and texture.resource_path.ends_with("game_figure_%s.png" % ("unknow" if role.is_empty() else role)),
				"seat %d uses only visible hand count and role" % p.id):
			return false
	return true


func _trace(record: Dictionary) -> bool:
	var board := _board()
	var initial := _view().duplicate(true)
	var end_id := _node("Action_end").get_instance_id()
	var phase := _node("SourcePhase") as Control
	var count := _node("SourceHandCount") as Control
	if not _ok(phase.stage == "play" and phase.visible and phase.accessibility_name == "出牌阶段"
			and count.visible and count.held == initial.players[0].hand_count and count.limit == initial.players[0].hp,
			"source PC phase and bitmap counter use the actual visible local turn"):
		return false
	if not _ok(_node("Seat_0").get_node("PanelArt/FrameOrigin/Health").position == Vector2(7, 213)
			and _node("Seat_1").get_node("PanelArt/FrameOrigin/Health").position == Vector2(7, 197),
			"only the local seat has the SelfPlayView lower HP rail"):
		return false
	if not _ok(_node("SkillCaption").plate == &"skill_2" and not _node("HandCounterPlate").visible
			and not _node("OwnCardCount").visible and _node("Seat_0").equipment.local,
			"original skill palette and single authoritative self count replace the previous skin-driven labels"):
		return false
	if not await _click("SkillCaption") or not _ok(_view() == initial and board._detail.text == C.HEROES.guanyu.desc,
			"skill caption explains without sending a rules command"):
		return false
	if not await _click("Hand_29"):
		return false
	if not _ok(not _node("Seat_1").disabled and _node("Seat_2").disabled and not _node("Seat_3").disabled
			and _node("ConfirmAction").disabled, "source targets follow the legal options"):
		return false
	if not _ok(board._played.get_child_count() == 0 and initial.public_ordering_ids.is_empty(),
			"draws and local selection never expose a pile face"):
		return false
	await _pointer(_node("Seat_2").get_global_rect().get_center())
	if not _ok(board._target == -1 and _view() == initial, "ineligible portrait cannot select a target"):
		return false
	if not await _click("Seat_1") or not await _click("ClearSelection"):
		return false
	if not _ok(board._selected_id == -1 and root.gui_get_focus_owner() == _node("Hand_29") and _view() == initial,
			"source cancel selection neither passes nor changes its request"):
		return false
	if not _ok(_node("Action_end").get_instance_id() == end_id and _node("ClearSelection") == null,
			"fixed action stays bound across card, target and cancel; the selection-only button is gone"):
		return false
	_key(KEY_ENTER)
	await _settle()
	if not await _click("Seat_1") or not await _exercise_shell(board, initial):
		return false
	if not await _capture("01-selected-source-table.png"):
		return false
	if not await _exercise_board_hud(board, initial):
		return false

	for cmd: Dictionary in record.commands:
		if int(cmd.actor) != 0:
			continue
		if not await _until(func() -> bool: return int(_view().revision) >= int(cmd.revision), "normal opponent timers reach next local request"):
			return false
		var before := _view()
		var d: Dictionary = before.decision
		var offered: Dictionary = {}
		for option: Dictionary in d.get("options", []):
			if option.id == cmd.option:
				offered = option
				break
		if not _ok(not offered.is_empty() and d.request_id == cmd.request_id and d.revision == cmd.revision,
				"current request actually contains " + String(cmd.option)):
			return false
		if int(cmd.revision) == 0:
			_effect_capture.clear_buffer()
			var hand: Control = _node("Hand_29")
			var face_center: Vector2 = hand.get_global_transform_with_canvas() * (Vector2(136, 182) * float(hand._unit) * 0.5)
			var at: Vector2 = _node("ConfirmAction").get_global_rect().get_center()
			_mouse(at, true)
			if not _ok(_view() == before and _sha.is_empty() and _hits.is_empty(), "mouse-down alone does not send a command"):
				return false
			_mouse(at, false)
			if not _ok(_view().players[1].hp == before.players[1].hp - 1
					and not is_instance_valid(_node("Hand_29")) and _sha.size() == 1
					and _fx.get("use", 0) > 0 and _hits.size() == 1 and _generic_damage.is_empty(),
					"real Sha consumes the card and loses HP once, no duplicate generic red pulse"):
				return false
			var sha: Node2D = board._sha_nodes[0]
			var player := board.get_node("Seat_0") as Control
			var expected := player.position + Vector2(96.5, 141.5) * player.scale
			if not _ok(sha.visible and sha.position.is_equal_approx(expected), "native Sha is anchored to the actual source seat"):
				return false
			var played := _node("Played_%d" % _sha[0][0]) as Button
			if not _ok(played != null and played.disabled and played.focus_mode == Control.FOCUS_NONE
					and played.get_mouse_filter_with_override() == Control.MOUSE_FILTER_IGNORE
					and played.accessibility_name == "♦K 杀",
					"first public entry renders the real card and cannot be selected or take focus"):
				return false
			if not _ok((played.get_global_transform_with_canvas() * (played.size * 0.5)).is_equal_approx(face_center)
					and played.scale.x > 1.0, "played face launches from the real scrolled and lifted hand position"):
				return false
			_route_checks.hand_origin = [face_center.x, face_center.y]
			_first_hand_node = played.get_instance_id()
			_first_hand_sequence = int(_sha[0][0])
			if not await _capture("20-accepted-hand-flight.png"):
				return false
			var victim: Control = _node("Seat_1")
			var strike: Node2D = board._hit_nodes[1]
			var pip: int = int(_view().players[1].hp)
			var loss: Node2D = victim._loss[pip]
			if not _ok(strike.visible and not board._hit_nodes.has(0)
					and strike.position.is_equal_approx(victim.position + victim.PC_PIVOT * victim.scale)
					and _hits[0][2] == pip and loss.visible and loss.position.is_equal_approx(victim.paper.health_pip_center(pip))
					and not victim.paper._hp_fills[pip].visible, "native knife targets the victim and DiaoXue01 the exact spent pip"):
				return false
			await create_timer(0.085).timeout
			if not await _capture("02-sha-hit.png"):
				return false
			for sample: Vector2 in _effect_capture.get_buffer(_effect_capture.get_frames_available()):
				_peak = maxf(_peak, maxf(absf(sample.x), absf(sample.y)))
			if not _ok(_peak > 0.0005 and _hit.stream.resource_path.ends_with("/hit/raw_hit_new.mp3"),
					"the effect bus decodes actual PCM from the pinned original ordinary impact"):
				return false
		elif d.kind == "dodge":
			if not await _respond_under_resize(offered, before):
				return false
		elif d.kind == "play" and offered.effective == "bagua":
			if not await _choose(offered):
				return false
			var flight_list: Array = board._played._flights
			var armor_id := int(_view().players[0].armor.get("id", -1))
			var equips := flight_list.filter(func(e) -> bool: return e.id == armor_id)
			if not _ok(armor_id >= 0 and equips.size() == 1
					and board._played._entries.all(func(e) -> bool: return e.id != armor_id),
					"committed Bagua equips immediately and has one flight, never a parked discard"):
				return false
			_route_checks.equip_seq = equips[0].seq
			if not await _capture("21-equip-flight.png"):
				return false
		elif not await _choose(offered):
			return false
		if not _ok(int(_view().revision) > int(cmd.revision), "GUI sent exactly the offered choice"):
			return false
		_local.append(cmd.option)
	if not await _until(func() -> bool: return not _view().winner.is_empty(), "live match reaches settlement"):
		return false
	if not _ok(not is_instance_id_valid(end_id),
			"first request's fixed button is discarded on request change, not rebound after the fact"):
		return false
	if not _ok(_view().winner == "lord" and _view().revision == 33 and _local.size() == 9
			and FileAccess.get_sha256(_session.replay_path) == FIXTURE_SHA
			and _events.size() == 91 and JSON.stringify(_events, "", true, true).sha256_text() == EVENTS_SHA,
			"full event stream, rules and live replay are identical to the accepted laboratory trace"):
		return false
	if not _ok(_route_checks.get("jianxiong_same_face", false) and _route_checks.jianxiong_recipient == 1,
			"live Jianxiong moves the same previously visible Sha to Cao Cao, never a hidden draw"):
		return false
	if not _check_fx(board):
		return false
	if not await _until(func() -> bool: return board.original_pc_result._animation != null, "real result clip installed"):
		return false
	if not _ok(board.original_pc_result._outcome == "victory" and _impact.stream.resource_path == RESULT_ART + "Win.mp3"
			and not board.get_node("Seat_0/PanelArt/FrameOrigin/Portrait/Portrait").has_node("DynamicPortrait"),
			"original result and sound use the same terminal event; motion thumbnail stops"):
		return false
	await create_timer(1.55).timeout
	return await _capture("05-victory-same-host.png")


func _exercise_shell(board: Control, initial: Dictionary) -> bool:
	var original_frame: Texture2D = board.get_node("Seat_0/PanelArt/FrameOrigin/FactionFrame").texture
	var portrait: TextureRect = board.get_node("Seat_0/PanelArt/FrameOrigin/Portrait/Portrait")
	var original_portrait := portrait.texture
	if not await _click("OriginalPCPlus"):
		return false
	if not _ok(board.original_pc_menu.covers_table, "already accepted plus controls coexist with source cards"):
		return false
	await _pointer(_node("ConfirmAction").get_global_rect().get_center())
	if not _ok(board._selected_id == 29 and board._target == 1 and _view() == initial,
			"modal cannot send old selection"):
		return false
	if not await _until(func() -> bool: return not board.original_pc_menu.covers_table, "outside dismiss completes without submitting"):
		return false
	if not await _click("OriginalPCPlus"):
		return false
	if not await _until(func() -> bool: return is_equal_approx(board.original_pc_menu._slide, 1.0),
			"tray finished sliding to its visible click positions") or not await _click("PC_settings"):
		return false
	if not await _click("Page_extension") or not await _click("Ext_dynamic") or not await _choose_dropdown("DynamicVariant", "武动乾坤"):
		return false
	if not await _until(func() -> bool: return _node("DynamicLivePreview").is_processing(), "modern dynamic preview plays"):
		return false
	if (not await _click("SaveDynamicSkin") or not await _click("Ext_static")
			or not await _choose_dropdown("CharacterSkin", "义薄云天")):
		return false
	if not _ok(Prefs.live().dynamic_skin_for("guanyu") == "武动乾坤" and Prefs.live().skin_for("guanyu") == "义薄云天"
			and portrait.texture != original_portrait and not portrait.has_node("DynamicPortrait"),
			"independent preferences with no running board portrait underneath the settings"):
		return false
	if not await _click("PreviewSkinVoice") or not _ok(_voice.stream.resource_path.contains("/modern/voice/guanyu/"),
			"skin preview still selects modern voice"):
		return false
	if (not await _click("Page_options") or not await _click("Tab_appearance")
			or not await _choose_dropdown("UiTheme", "decade")):
		return false
	if not await _click("CloseSettings") or not await _until(func() -> bool: return _app._settings_page == null, "settings close"):
		return false
	var faction: Sprite2D = board.get_node("Seat_0/PanelArt/FrameOrigin/FactionFrame")
	if not _ok(faction.texture == original_frame and board._target == 1 and board._selected_id == 29
			and _view() == initial and not _node("ConfirmAction").disabled,
			"frame unchanged=%s, selected=%d, target=%d, revision=%s, confirm disabled=%s" % [
				faction.texture == original_frame, board._selected_id, board._target, _view().revision,
				_node("ConfirmAction").disabled]):
		return false
	if not await _until(func() -> bool: return portrait.has_node("DynamicPortrait") and portrait.get_node("DynamicPortrait").is_processing(),
			"existing modern player is alive inside the source portrait crop"):
		return false
	var live := portrait.get_node("DynamicPortrait") as Control
	if not _ok(live.clip_contents and live.get_global_rect().is_equal_approx(portrait.get_global_rect())
			and portrait.self_modulate.a == 0.0, "live and static appearance occupy exactly the same slot"):
		return false
	_portrait_changes = await _motion_pixels(live)
	if not _ok(_portrait_changes >= 100 and _view() == initial, "viewport gets actual animated pixels without a rule update"):
		return false
	if not await _capture("00-dynamic-in-source-frame.png"):
		return false
	Prefs.live().choose_motion("reduced")
	if not _ok(not portrait.has_node("DynamicPortrait") and portrait.self_modulate.a == 1.0
			and portrait.texture.resource_path.ends_with("modern/hero/guanyu/skin2.jpg"),
			"reduced motion restores the separately chosen still image"):
		return false
	Prefs.live().choose_skin("guanyu", "")
	Prefs.live().choose_dynamic_skin("guanyu", "")
	Prefs.live().choose_motion("full")
	Prefs.live().choose_theme("liuli")
	return true


func _exercise_board_hud(board: Control, initial: Dictionary) -> bool:
	var history := _node("HistoryPopup") as Panel
	var log := history.get_node("History") as RichTextLabel
	var counter := _node("DeckCounter") as Control
	var deck_button := _node("DeckView") as Button
	var confirm := _node("ConfirmAction") as Button
	var expected := "牌堆 %d  ·  弃牌 %d" % [initial.deck_count, initial.discard_count]
	if not _ok(counter.get_node_or_null("Sheet") == null
			and deck_button.get_node("Remaining").text == str(initial.deck_count)
			and deck_button.get_node("Remaining").get_theme_font("font").base_font.resource_path.ends_with("cardstack.fnt")
			and board._prompt.get_theme_font("font").base_font.resource_path.ends_with("wenq.ttf"),
			"deck pane lazy at entry; actual normalized BMFont and source Wenq in use"):
		return false
	if not await _click("DeckView") or not _ok(counter.visible and not history.visible
			and counter.get_node("Sheet/PublicCounts").text == expected and board._pc_modal_open()
			and root.gui_get_focus_owner() == _node("ClosePCDeck"), "top corner deck opens explicit public counts"):
		return false
	var counts := {}
	for spec: Array in C.DECK.SPECS:
		for key: String in [spec[0], spec[2]]:
			counts[key] = int(counts.get(key, 0)) + 1
	for key: String in counts:
		var row := _node("Catalog_" + key) as Label
		if not _ok(row != null and row.text.ends_with("×%d" % counts[key]),
				"fixed catalog matches the source preset for " + key):
			return false
	_key(KEY_TAB)
	await _settle()
	if not _ok(root.gui_get_focus_owner() == counter.get_node("Sheet/Scroll")
			and confirm.get_focus_mode_with_override() == Control.FOCUS_NONE
			and confirm.get_mouse_filter_with_override() == Control.MOUSE_FILTER_IGNORE,
			"deck keyboard focus stays above the selected response"):
		return false
	var option := ""
	for o: Dictionary in initial.decision.options:
		if int(o.card) == board._selected_id and int(o.target) == board._target:
			option = o.id
			break
	if not _ok(not option.is_empty(), "a real legal selected command is available to test the modal guard"):
		return false
	board._send(option, int(initial.decision.request_id), int(initial.decision.revision))
	if not _ok(_view() == initial, "even the bound send path rejects a valid command behind deck"):
		return false
	if not await _capture("09-public-deck.png"):
		return false
	_key(KEY_ESCAPE)
	await _settle()
	if not _ok(not counter.visible and root.gui_get_focus_owner() == deck_button and _view() == initial,
			"Escape from deck restores its opener, not the selected action"):
		return false

	if not await _click("MatchHistory") or not _ok(history.visible and not counter.visible
			and root.gui_get_focus_owner() == log and _node("RecordSeat_3") != null
			and _node("RecordSeat_4") == null, "left record and portrait tabs consume the already visible roster"):
		return false
	var portrait: AtlasTexture = _node("RecordSeat_1").get_node("VisibleHero").texture
	if not _ok(portrait == BoardArt.texture(StringName("hero_" + initial.players[1].hero)) and portrait.get_size() == Vector2(88, 88),
			"stock seats use the true 88×88 character icon"):
		return false
	var original := log.get_parsed_text()
	if not _ok(original.contains("身份局开始") and original.contains("摸了") and not original.contains("阵亡")
			and not original.contains("反贼") and not original.contains("内奸") and board._board_history.seat == -1,
			"untouched opening log contains public messages but no concealed roles"):
		return false
	if not await _click("RecordSeat_1"):
		return false
	var selected := log.get_parsed_text()
	var want := ""
	for event: Dictionary in initial.events:
		var line: String = board._event_text(event)
		if not line.is_empty() and 1 in [event.get("actor", -1), event.get("target", -1), event.get("source", -1)]:
			want += line + "\n"
	if not _ok(board._board_history.seat == 1 and selected == want and selected != original,
			"seat filter follows numeric public event participants; no hidden roles or substring matches"):
		return false
	if not await _click("RecordAll") or not _ok(log.get_parsed_text() == original, "全部 restores the same public log"):
		return false
	if not await _capture("10-public-record.png"):
		return false
	var hit := confirm.get_global_rect()
	await _pointer(hit.get_center())
	if not _ok(history.visible and _view() == initial and board._selected_id == 29,
			"history covers the real confirm button; a click cannot submit a choice"):
		return false
	if not await _click("ClosePCRecord") or not _ok(not history.visible
			and root.gui_get_focus_owner() == _node("MatchHistory"), "record closes to the left entry"):
		return false

	if not await _click("OriginalPCPlus"):
		return false
	if not await _until(func() -> bool: return is_equal_approx(board.original_pc_menu._slide, 1.0),
			"source plus tray ready for shared record") or not await _click("PC_history"):
		return false
	if not _ok(history.visible and log.get_parsed_text() == original and not board.original_pc_menu.covers_table,
			"plus icon opens the same record instead of a second popup"):
		return false
	_key(KEY_ESCAPE)
	await _settle()
	if not _ok(root.gui_get_focus_owner() == board.original_pc_menu.corner, "plus history returns to plus"):
		return false
	if not await _click("RoundMenuButton") or not await _click("Round_history"):
		return false
	if not _ok(history.visible and not board._round_open() and log.get_parsed_text() == original,
			"developer clock reaches the same public log"):
		return false
	_key(KEY_ESCAPE)
	await _settle()
	var clock := _node("RoundMenuButton") as Button
	if not _ok(root.gui_get_focus_owner() == clock, "clock history restores the same draggable clock"):
		return false
	if not await _click("RoundMenuButton") or not await _click("Round_deck"):
		return false
	if not _ok(counter.visible and not board._round_open() and not history.visible,
			"clock uses the same deck sheet"):
		return false
	var bound := board.get_global_rect()
	await _pointer(bound.position + Vector2(18, 18))
	var focus := root.gui_get_focus_owner()
	if not _ok(not counter.visible and root.gui_get_focus_owner() == clock and _view() == initial
			and board._selected_id == 29 and board._target == 1 and not confirm.disabled,
			"outside deck click retains selection; deck=%s focus=%s revision=%d card=%d target=%d disabled=%s" % [
				counter.visible, focus.name if focus != null else "<none>", _view().revision,
				board._selected_id, board._target, confirm.disabled]):
		return false
	return true


func _exercise_narrow_board_hud(board: Control, before: Dictionary) -> bool:
	if not await _click("DeckView"):
		return false
	var panel: Panel = board._board_deck.get_node("Sheet")
	var columns := panel.get_node("Scroll/Columns") as GridContainer
	var scroll := panel.get_node("Scroll") as ScrollContainer
	var bounds := board.get_global_rect().grow(0.5)
	var unit := root.get_stretch_transform().get_scale().y
	var close_deck := _node("ClosePCDeck") as Button
	var title := panel.get_node("Title") as Label
	if not await _capture("11-deck-9x20.png"):
		return false
	if not _ok(bounds.encloses(panel.get_global_rect()) and columns.columns == 1
			and close_deck.get_global_rect().size.y * unit >= 43.95
			and not title.get_global_rect().intersects(close_deck.get_global_rect())
			and scroll.get_v_scroll_bar().visible and scroll.get_global_rect().size.y * unit > 140.0,
			"9:20 deck: bounds=%s sheet=%s cols=%d hit=%s title=%s scroll=%s visible=%s unit=%s" % [
				bounds, panel.get_global_rect(), columns.columns, close_deck.get_global_rect(),
				title.get_global_rect(), scroll.get_global_rect(), scroll.get_v_scroll_bar().visible, unit]):
		return false
	var bar := scroll.get_v_scroll_bar()
	var at := scroll.get_global_rect().get_center()
	var wheel := InputEventMouseButton.new()
	wheel.position = at
	wheel.global_position = at
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	root.push_input(wheel, true)
	await _settle()
	if not _ok(bar.value > 0.0, "real wheel scroll reaches the lower fixed-catalog columns"):
		return false
	_key(KEY_ESCAPE)
	await _settle()
	if not await _click("MatchHistory"):
		return false
	var log: RichTextLabel = board._history
	var narrow_tabs := _node("RecordSeatTabs") as GridContainer
	if not _ok(bounds.encloses((_node("HistoryPopup") as Control).get_global_rect())
			and narrow_tabs.columns in [2, 3] and not narrow_tabs.get_global_rect().intersects(log.get_global_rect())
			and (_node("ClosePCRecord") as Control).get_global_rect().size.y * unit >= 43.95,
			"9:20 history moves the same seat tabs above a distinct scroll area"):
		return false
	if not await _click("RecordSeat_1") or not await _capture("12-record-9x20.png"):
		return false
	if not _ok(log.get_parsed_text().contains("阵亡，身份为内奸") and log.get_v_scroll_bar().visible,
			"previously concealed role appears only after the real public death event"):
		return false
	_key(KEY_ESCAPE)
	await _settle()
	return _ok(_view() == before and board._selected_id >= 0 and not _node("ConfirmAction").disabled,
			"both narrow overlays preserve the selected dodge and the same request")


func _respond_under_resize(op: Dictionary, before: Dictionary) -> bool:
	if not _ok(op.action == "respond" and op.effective == "shan" and not _node("SourcePhase").visible,
			"local dodge during an opponent turn does not masquerade as our play phase"):
		return false
	for sample in [["4:3", Vector2i(1024, 768)], ["21:9", Vector2i(1680, 720)],
			["32:9", Vector2i(1920, 540)], ["9:16", Vector2i(540, 760)], ["9:20", Vector2i(540, 420)]]:
		Prefs.live().choose_aspect(sample[0])
		root.size = sample[1]
		await _settle()
		if not _check_geometry(sample[0], sample[1]):
			return false
		if sample[0] == "4:3" or sample[0] == "9:20":
			var file := "03-response-4x3.png" if sample[0] == "4:3" else "04-response-9x20.png"
			if not await _capture(file):
				return false
	if not await _click("Hand_%d" % int(op.card)):
		return false
	if not _ok(_board()._selected_id == int(op.card) and _board()._flow.get_line_count() == 2
			and not _node("ConfirmAction").disabled, "selected narrow response keeps the two short secondary actions on one clear row"):
		return false
	var narrow_prompt: Rect2 = _board()._prompt.get_global_rect()
	var narrow_detail: Rect2 = _board()._detail.get_global_rect()
	if not _ok(not narrow_prompt.intersects((_node("Seat_1") as Control).get_global_rect())
			and not narrow_prompt.intersects((_node("Seat_2") as Control).get_global_rect())
			and not narrow_prompt.intersects((_node("Seat_3") as Control).get_global_rect())
			and narrow_detail.size.x > _board().get_global_rect().size.x * 0.85,
			"9:20 response keeps the remote seats and full detail readable"):
		return false
	if not await _capture("07-selected-response-9x20.png"):
		return false
	if not await _exercise_narrow_board_hud(_board(), before):
		return false
	_key(KEY_ESCAPE)
	await _settle()
	if not _ok(_view() == before and _node("ConfirmAction").disabled, "narrow Escape cancels selection, not the offered response"):
		return false
	var board := _board()
	var active: Array = before.public_ordering_ids
	var original_attack := -1
	for event: Dictionary in before.events:
		if event.kind == "use" and event.card == "sha" and int(event.target) == 0 and event.shown.id in active:
			original_attack = int(event.seq)
	var attack_tile := _node("Played_%d" % original_attack) as Control
	if not _ok(active.size() == 1 and attack_tile != null and attack_tile.visible
			and board._played.get_global_rect().grow(0.5).encloses(attack_tile.get_global_rect())
			and not board._played.get_global_rect().intersects(narrow_prompt),
			"pending attack at 9:20: ids=%s seq=%d tile=%s vis=%s lane=%s prompt=%s" % [
				active, original_attack, attack_tile.get_global_rect() if attack_tile != null else Rect2(),
				attack_tile.visible if attack_tile != null else false, board._played.get_global_rect(), narrow_prompt]):
		return false
	await _pointer(attack_tile.get_global_rect().get_center())
	if not _ok(_view() == before and board._selected_id == -1, "the public face cannot submit a pending response"):
		return false
	_played_layout.narrow_pending_pixels = board._played.get_global_rect().size.y * root.get_stretch_transform().get_scale().y
	if not await _capture("13-live-stack-9x20.png"):
		return false
	if not await _click("Hand_%d" % int(op.card)):
		return false
	var count := _shan.size()
	var hits_before := _hits.size()
	_card_capture.clear_buffer()
	if not await _click("ConfirmAction"):
		return false
	if not _ok(_view().players[0].hp == before.players[0].hp and _hits.size() == hits_before and _shan.size() == count + 1
			and _shan.back()[1] == 0, "the accepted local Dodge prevents damage and fires exactly one source cue"):
		return false
	_local_shan_seq = int(_shan.back()[0])
	var effect: Node2D = board._shan_nodes[0]
	var player: Control = _node("Seat_0")
	if not _ok(effect.visible and effect.position.is_equal_approx(player.position + Vector2(96.5, 141.5) * player.scale)
			and _card.stream.resource_path.ends_with("/played/card_2_1.mp3"),
			"original animation lands on the responder and exactly the retail male audio enters the card bus"):
		return false
	var dodge_tile := _node("Played_%d" % _local_shan_seq) as Button
	if not _ok(dodge_tile != null and dodge_tile.visible and dodge_tile.disabled
			and dodge_tile.accessibility_name.contains("闪"), "the committed Dodge becomes its own public face"):
		return false
	if not await _capture("14-live-shan-9x20.png"):
		return false
	await create_timer(0.14).timeout
	for sample: Vector2 in _card_capture.get_buffer(_card_capture.get_frames_available()):
		_shan_peak = maxf(_shan_peak, maxf(absf(sample.x), absf(sample.y)))
	if not _ok(_shan_peak > 0.0005, "the actual original Dodge audio decodes to nonzero PCM"):
		return false
	Prefs.live().choose_aspect("auto")
	root.size = BASE
	await _settle()
	return true


func _check_geometry(aspect: String, target: Vector2i) -> bool:
	var board := _board()
	var bounds := board.get_global_rect().grow(0.5)
	var pixels := root.get_stretch_transform().get_scale()
	var smallest := INF
	for child: Button in board._flow.get_children():
		var hit := child.get_global_rect()
		smallest = minf(smallest, hit.size.y * pixels.y)
		if not _ok(bounds.encloses(hit) and not hit.intersects(board._scroll.get_global_rect()),
				"response button and scroller separate and inside canvas: " + aspect):
			return false
	var right := _node("Seat_1") as Control
	var top := _node("Seat_2") as Control
	var left := _node("Seat_3") as Control
	var plus: Rect2 = board.get_global_transform() * board.original_pc_menu.corner_hit_bounds()
	var deck := _node("DeckView") as Control
	if not _ok(bounds.encloses(deck.get_global_rect()) and not deck.get_global_rect().intersects(plus)
			and deck.get_global_rect().size.y * pixels.y >= 43.95
			and deck.get_global_rect().size.x * pixels.x >= 43.95,
			"deck remains individually operable beside plus at " + aspect):
		return false
	var skill := _node("SkillCaption") as Button
	var hud := _node("SourceHandCount") as Control
	var own := _node("Seat_0") as Control
	var hand: Rect2 = board._scroll.get_global_rect()
	if not _ok(bounds.encloses(hud.get_global_rect()) and bounds.encloses(own.get_global_rect())
			and not own.get_global_rect().intersects(hand) and not hud.get_global_rect().intersects(hand)
			and not skill.get_global_rect().intersects(hand) and skill.get_global_rect().size.y * pixels.y >= 41.95,
			"actual self count, HP and skill are clear of hand scroll at " + aspect):
		return false
	if not _ok(not board._prompt.get_global_rect().intersects(board._recent.get_global_rect()),
			"played cards leave the response prompt clear: " + aspect):
		return false
	if not _ok(root.size == target and smallest >= 43.95 and right.get_global_rect().position.x > top.get_global_rect().position.x
			and left.get_global_rect().position.x < top.get_global_rect().position.x
			and not right.get_global_rect().intersects(plus) and bounds.encloses(right.get_global_rect()),
			"topology, real window and >=44px response: " + aspect):
		return false
	_window_checks.append({"aspect": aspect, "size": [target.x, target.y], "min_button_px": smallest,
		"action_rows": board._flow.get_line_count(), "hand_scroll_visible": board._scroll.get_h_scroll_bar().visible})
	return true


func _choose(op: Dictionary) -> bool:
	if int(op.card) >= 0:
		var key := "Hand_%d" % int(op.card)
		if not await _click(key):
			return false
		if _board()._selected_effect != op.effective:
			if not await _click("As_" + String(op.effective)):
				return false
		if int(op.target) > 0 and not await _click("Seat_%d" % int(op.target)):
			return false
		return await _click("ConfirmAction")
	return await _click("Action_" + String(op.action))


func _playback(record: Dictionary) -> bool:
	var observed := _events.duplicate(true)
	var triggers := _sha.duplicate(true)
	var dodges := _shan.duplicate(true)
	var heals := _heals.duplicate(true)
	_live_hits = _hits.duplicate(true)
	_events.clear()
	_sha.clear()
	_shan.clear()
	_hits.clear()
	_heals.clear()
	_expected_hits.clear()
	_generic_damage.clear()
	_fx.clear()
	if not await _click("LastReplayResult"):
		return false
	var board := _board()
	_bind_fx(board)
	if not _ok(_view().replay and _view().replay_index == 0 and _view().decision.is_empty()
			and board._row.get_child(0).disabled and not board.original_pc_result.visible
			and _hits.is_empty() and board._hit_nodes.is_empty(), "replay starts paused without an old strike"):
		return false
	if not await _click("DeckView") or not _ok(board._board_deck.visible and _view().replay_index == 0,
			"real replay uses the same public deck at its current frame"):
		return false
	_key(KEY_ESCAPE)
	await _settle()
	var checked_replay_gear := false
	for _n in range(record.commands.size()):
		if not await _click("ReplayStep"):
			return false
		if not checked_replay_gear and not _view().players[0].armor.is_empty():
			var replay_armor: Button = _node("Seat_0").equipment.get_node("Armor")
			if not _ok(replay_armor.visible and replay_armor.disabled and replay_armor.focus_mode == Control.FOCUS_NONE,
					"replay displays public gear without making it a legal material"):
				return false
			checked_replay_gear = true
	if not _ok(checked_replay_gear and _view().replay_index == 33 and _view().winner == "lord" and not _node("LastReplayResult").visible
			and _events == observed and _sha == triggers and _shan == dodges and _hits == _live_hits and _heals == heals
			and board._played._flights.is_empty() and _check_fx(board),
			"33 real replay GUI steps preserve events, source effects, and result"):
		return false
	if not await _click("FinishedLeave"):
		return false
	return _ok(_app._page == "picker" and _view().is_empty(), "exit uses the inherited picker and stops the only match")


func _redraw_and_gear() -> bool:
	_app._start_match(17, "guanyu", "once")
	if not _ok(_view().phase == "opening_hand" and _node("OpeningHandScore") != null
			and not _node("SourcePhase").visible and _node("SourceHandCount").visible
			and _node("Action_redraw").has_method("set_art") and _node("Action_pass").has_method("set_art"),
			"opening swap, score and cancel are retained in the merged table"):
		return false
	var before := _view()
	if not await _click("Action_redraw"):
		return false
	if not _ok(_view().revision > before.revision and _view().hand != before.hand,
			"redraw action actually changes the opening hand"):
		return false
	_app._start_match(17, "guanyu")
	var held: int = _view().hand.size()
	var card := _node("Hand_56") as Button
	if not _ok(card != null and not card._equipment and card.accessibility_name.begins_with("♦A"),
			"ordinary seed 17 starts with a real crossbow"):
		return false
	Prefs.live().choose_skin("guanyu", "义薄云天")
	if not await _click("Hand_56") or not await _click("As_sha") or not await _click("Seat_1"):
		return false
	_key(KEY_ESCAPE)
	await _settle()
	_key(KEY_ENTER)
	await _settle()
	if not await _click("ConfirmAction"):
		return false
	if not _ok(_view().players[0].weapon.id == 56 and _view().hand.size() == held - 1 and _node("Hand_56") == card
			and card._equipment and card.accessibility_name.begins_with("已装备"),
			"held becomes equipped using the same tile, not an extra hand card"):
		return false
	var rack: Control = _node("Seat_0").equipment
	var weapon := rack.get_node("Weapon") as Button
	if not _ok(weapon.visible and not weapon.disabled and weapon.accessibility_name.contains("诸葛连弩")
			and _node("SourceHandCount").held == held - 1, "equipment rack sees the card without inflating the hand count"):
		return false
	await create_timer(0.32).timeout
	if not await _capture("06-equipped-material.png"):
		return false
	var equipped := _view()
	await _pointer(weapon.get_global_rect().get_center())
	if not _ok(_board()._selected_id == 56 and _node("Hand_56").selected and _view() == equipped and weapon.has_focus(),
			"clicking the source weapon selects the existing material without submitting"):
		return false
	if not await _capture("08-selected-equipment.png"):
		return false
	if not await _click("Seat_1") or not await _click("ConfirmAction"):
		return false
	_skill_voice = _voice.stream.resource_path
	return _ok(_view().players[0].weapon.is_empty() and _node("Hand_56") == null
		and not rack.visible and not weapon.visible
		and _session.cue_context().get("hero") == "guanyu" and _skill_voice.contains("/modern/voice/guanyu/skin2/"),
		"the real Wusheng consumes equipped material and follows the selected static skin's voice")


func _rescue_states() -> bool:
	# Defined deal, actual rules and real UI commands: two samples begin at
	# one victim HP with a legal Tao, then diverge at the rescue window.
	_session.replay_path = _out.path_join("unused-rescue-result.json")
	var outcomes: Array = []
	for save in [true, false]:
		var rules := Kernel.new()
		var deck: Array = [["spade", 7, "sha"], ["heart", 2, "tao"]]
		for i in range(40):
			deck.append(["spade", i % 13 + 1, "sha"])
		var setup := {"roles": ["zhu", "fan", "zhong", "nei"],
			"heroes": ["guanyu", "zhangfei", "zhaoyun", "ganning"], "hp": [4, 1, 4, 4], "deck": deck}
		if not _ok(rules.start_match(99, "guanyu", setup), "start real one-HP rescue fixture"):
			return false
		_app._new_table()
		_session._begin_live(rules, "identity")
		var board := _board()
		var seat: Control = _node("Seat_1")
		var rescue: Node2D = seat.rescue_mark
		var portrait_id: int = seat._portrait.get_instance_id()
		_bind_fx(board)
		_hits.clear()
		Prefs.live().choose_motion("full" if save else "reduced")
		if not _ok(not rescue.visible and not seat.paper._stamp.visible and seat.paper._hp_fills[0].visible,
				"one HP alone is not dying or dead"):
			return false
		if not await _choose(_offered("use", "sha", 1)):
			return false
		var state := _view()
		if not _ok(state.decision.kind == "rescue" and state.players[1].alive
				and state.players[1].hp == 0 and state.players[1].role.is_empty()
				and rescue.visible and not seat.paper._stamp.visible and not seat.paper._hp_fills[0].visible
				and rescue.get_node("Aura").visible == save and _hits.size() == (1 if save else 0)
				and seat._loss.has(0) == save, "live rescue owns its state; reduced skips blade, shake, and pip burst"):
			return false
		if save:
			if not await _capture("15-live-rescue.png"):
				return false
			Prefs.live().choose_motion("off")
			if not _ok(rescue.visible and not rescue.get_node("Aura").visible
					and not board._hit_nodes[1].visible and not seat._loss[0].visible
					and seat._origin.position.is_equal_approx(seat._rest_position) and _view() == state,
					"turning off motion stops in-flight strike and shake but preserves rescue and request"):
				return false
			if not await _capture("16-live-rescue-static.png"):
				return false
			if not await _choose(_offered("respond", "tao")):
				return false
		else:
			Prefs.live().choose_aspect("9:20")
			root.size = Vector2i(540, 420)
			await _settle()
			var mark: Sprite2D = rescue.get_node("AskTao")
			var rect: Rect2 = mark.get_global_transform() * mark.get_rect()
			var button: Button = _node("Action_pass")
			if not _ok(not rect.intersects(button.get_global_rect())
					and seat.get_global_rect().encloses(rect) and _view() == state,
					"narrow rescue mark stays on the seat and does not occlude the pending pass"):
				return false
			if not await _capture("17-live-rescue-reduced-9x20.png") or not await _choose(_offered("pass")):
				return false
			Prefs.live().choose_aspect("auto")
			root.size = BASE
			await _settle()
		var next := _view()
		if not _ok(not rescue.visible and seat._portrait.get_instance_id() == portrait_id
				and next.players[1].alive == save and next.players[1].hp == (1 if save else 0)
				and seat.paper._stamp.visible != save and seat.paper._hp_bar.visible == save
				and next.players[1].role == ("" if save else "fan")
				and rules.audit_zones().is_empty(), "Tao clears rescue without revealing the role; failed rescue uses only the death state"):
			return false
		outcomes.append({"saved": save, "hp": next.players[1].hp, "alive": next.players[1].alive,
			"public_role": next.players[1].role, "strike_cues": _hits.duplicate(true)})
		if not await _capture("18-rescued.png" if save else "19-death-after-rescue.png"):
			return false
	_rescue_checks = {"branches": outcomes, "motion_off_keeps_text": true}
	Prefs.live().choose_motion("full")
	return true


func _offered(action: String, effective := "", seat := -1) -> Dictionary:
	for o: Dictionary in _view().decision.options:
		if o.action == action and (effective.is_empty() or o.effective == effective) and (seat < 0 or o.target == seat):
			return o
	_ok(false, "fixture missing choice %s %s %d · %s" % [action, effective, seat, _view().decision])
	return {"card": -1, "action": "invalid"}


func _ordinary_recovery() -> bool:
	# Real normal-play Tao, not a scripted heal event or a debug HP write.
	var rules := Kernel.new()
	var deck: Array = [["heart", 2, "tao"]]
	for i in range(48):
		deck.append(["spade", i % 13 + 1, "sha"])
	var setup := {"roles": ["zhu", "fan", "zhong", "nei"],
		"heroes": ["guanyu", "zhangfei", "zhaoyun", "ganning"], "hp": [3, 4, 4, 4], "deck": deck}
	if not _ok(rules.start_match(103, "guanyu", setup), "start standard wounded-hand fixture"):
		return false
	_app._new_table()
	_session._begin_live(rules, "identity")
	var board := _board()
	var seat: Control = _node("Seat_0")
	_bind_fx(board)
	_heals.clear()
	if not _ok(not seat.paper._hp_fills[3].visible and not seat.rescue_mark.visible,
			"normal Tao starts with one missing pip, no rescue"):
		return false
	if not await _click("Hand_0"):
		return false
	await _settle()
	_effect_capture.clear_buffer()
	_card_capture.clear_buffer()
	var at: Vector2 = _node("ConfirmAction").get_global_rect().get_center()
	_mouse(at, true)
	_mouse(at, false)
	if not _ok(_view().players[0].hp == 4 and _heals.size() == 1 and _heals[0].slice(1) == [0, 3]
			and seat.paper._hp_fills[3].visible and seat._gain[3].visible
			and seat._gain[3].position.is_equal_approx(seat.paper.health_pip_center(3))
			and board._heal_nodes[0].visible and board._heal_nodes[0].position.is_equal_approx(seat.position + seat.PC_PIVOT * seat.scale)
			and _impact.stream.resource_path.ends_with("/recover/raw_addhp.mp3"),
			"real Tao adds one HP, plays JiaXue on the restored pip and original glow at the recipient"):
		return false
	await create_timer(0.14).timeout
	if not await _capture("22-ordinary-tao.png"):
		return false
	for sample: Vector2 in _effect_capture.get_buffer(_effect_capture.get_frames_available()):
		_heal_pcm_peak = maxf(_heal_pcm_peak, maxf(absf(sample.x), absf(sample.y)))
	var doubled := 0.0
	for sample: Vector2 in _card_capture.get_buffer(_card_capture.get_frames_available()):
		doubled = maxf(doubled, maxf(absf(sample.x), absf(sample.y)))
	if not _ok(_heal_pcm_peak > 0.0005 and doubled < 0.00001 and rules.audit_zones().is_empty(),
			"original PCM is audible on ImpactFx and not played a second time on CardFx"):
		return false
	if not await _until(func() -> bool: return not seat._gain[3].visible and not board._heal_nodes[0].visible,
			"center glow and restored-pip animation finish independently of input"):
		return false
	return true


func _bind_fx(board: Control) -> void:
	board.source_sha_played.connect(func(seq: int, actor: int) -> void: _sha.append([seq, actor]))
	board.source_shan_played.connect(func(seq: int, actor: int) -> void: _shan.append([seq, actor]))
	board.source_hit_played.connect(func(seq: int, victim: int, pip: int) -> void: _hits.append([seq, victim, pip]))
	board.source_heal_played.connect(func(seq: int, recipient: int, pip: int) -> void: _heals.append([seq, recipient, pip]))
	board._battle_fx.effect_spawned.connect(func(kind: String, seq: int) -> void:
		_fx[kind] = int(_fx.get(kind, 0)) + 1
		if kind == "damage":
			_generic_damage.append(seq))


func _observe_publication(batch: Array[Dictionary], view: Dictionary) -> void:
	_events.append_array(batch)
	for event in batch:
		if (_first_hand_sequence >= 0 and not view.replay and view.turn == 1
				and event.kind == "skill" and event.get("skill") == "jianxiong"
				and not _route_checks.has("jianxiong_seq")):
			var board := _board()
			var route: Dictionary = view.public_card_routes.get(_first_hand_sequence, {})
			var tile: Node = board._played.get_node_or_null("Played_%d" % _first_hand_sequence)
			var aimed: Array = board._played._flights.filter(func(e) -> bool:
				return e.seq == _first_hand_sequence and e.recipient == int(event.actor))
			_route_checks.jianxiong_seq = _first_hand_sequence
			_route_checks.jianxiong_recipient = int(event.actor)
			_route_checks.jianxiong_same_face = (route == {"to": &"take", "seat": int(event.actor)}
				and tile != null and tile.get_instance_id() == _first_hand_node and aimed.size() == 1)
		if event.kind == "respond" and event.get("card") == "shan" and view.players[event.actor].hero == "huangyueying":
			_female_shan_played = _card.playing and _card.stream.resource_path.ends_with("/played/card_2_2.mp3")
		# Normal pinned trace has no same-target double damage/heal per batch.
		if event.kind == "damage" and event.get("card") == "sha" and view.winner.is_empty():
			_expected_hits.append([int(event.seq), int(event.target), int(view.players[event.target].hp)])


func _check_fx(board: Control) -> bool:
	var actual := []
	var replies := []
	for e: Dictionary in _events:
		# The terminal publication is behind the modal; don't create a
		# source-layer effect there.
		if e.kind == "use" and e.get("card") == "sha":
			actual.append([int(e.seq), int(e.actor)])
		elif e.kind == "respond" and e.get("card") == "shan":
			replies.append([int(e.seq), int(e.actor)])
	return _ok(board.original_pc_result.visible and _sha == actual and _sha.size() == 8
		and _shan == replies and _shan.size() == 2
		and _female_shan_played
		and _hits == _expected_hits and not _hits.is_empty()
		and _hits.all(func(hit: Array) -> bool: return not _generic_damage.has(hit[0]))
		and _fx.get("draw", 0) > 0 and _fx.get("use", 0) > 0
		and _fx.get("respond", 0) > 0, "Sha/Shan and committed hits match public events without duplicate pulses; hits=%s expected=%s" % [_hits, _expected_hits])


func _motion_pixels(control: Control) -> int:
	await RenderingServer.frame_post_draw
	var bounds := Rect2i(root.get_stretch_transform() * control.get_global_rect()).grow(-2)
	var a := root.get_texture().get_image().get_region(bounds)
	await create_timer(0.19).timeout
	await RenderingServer.frame_post_draw
	var b := root.get_texture().get_image().get_region(bounds)
	var n := 0
	for y in range(a.get_height()):
		for x in range(a.get_width()):
			if not a.get_pixel(x, y).is_equal_approx(b.get_pixel(x, y)):
				n += 1
	return n


func _click(key: String) -> bool:
	await _settle()
	var button := _node(key) as BaseButton
	if not _ok(button != null and button.is_visible_in_tree() and not button.disabled, "GUI control available: " + key):
		return false
	var scroll := button.get_parent()
	while scroll != null and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	if scroll != null:
		scroll.ensure_control_visible(button)
		await _settle()
	var at := button.get_global_rect().get_center()
	var board := _board()
	if board != null and button == board.original_pc_menu.corner:
		var bounds: Rect2 = board.original_pc_menu.corner_hit_bounds()
		at = board.get_global_transform() * bounds.get_center()
	await _pointer(at)
	return true


func _choose_dropdown(key: String, value: String) -> bool:
	if not await _click(key):
		return false
	var opt := _node(key) as OptionButton
	var popup := opt.get_popup()
	if not _ok(popup.visible, "native dropdown " + key):
		return false
	for i in range(opt.item_count):
		if opt.get_item_metadata(i) == value:
			popup.set_focused_item(i)
			_key(KEY_ENTER)
			await _settle()
			return _ok(opt.get_selected_metadata() == value and not popup.visible, "chosen " + value)
	return _ok(false, "missing option " + value)


func _pointer(at: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	root.push_input(m, true)
	_mouse(at, true)
	_mouse(at, false)
	await _settle()


func _mouse(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.pressed = down
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(event, true)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _capture(file: String) -> bool:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if not _ok(frame.get_size() == root.size and frame.save_png(_out.path_join(file)) == OK, "Windows screenshot " + file):
		return false
	_files.append(file)
	return true


func _until(condition: Callable, label: String) -> bool:
	var deadline := Time.get_ticks_msec() + 5500
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return _ok(condition.call(), label)


func _settle() -> void:
	await process_frame
	await process_frame


func _node(name: String) -> Node:
	return _app.find_child(name, true, false)


func _board() -> Control:
	return _app._table as Control


func _view() -> Dictionary:
	return _session.current_view()


func _cleanup() -> void:
	if is_instance_valid(_app):
		_app._toggle_audio()
		await create_timer(0.18).timeout
	if _bus >= 0:
		if _card_bus >= 0:
			AudioServer.remove_bus(_card_bus)
		AudioServer.remove_bus(_bus)
	_effect_capture = null
	_card_capture = null
	while Loads.live().is_processing():
		await process_frame
	if is_instance_valid(_app):
		_app.queue_free()
	await _settle()
	await RenderingServer.frame_post_draw
	# Let deferred Animation/AudioServer deletions finish before exit.
	await create_timer(0.10).timeout


func _ok(condition: bool, note: String) -> bool:
	_checks += 1
	if not condition:
		push_error("ORIGINAL_PC_COMBINED FAIL [%d]: %s" % [_checks, note])
		quit(1)
	return condition
