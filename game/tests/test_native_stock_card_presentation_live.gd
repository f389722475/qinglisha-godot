extends "res://tests/test_native_hand_moves_and_cast_live.gd"
## Real Army8 requests and projections; starts no live customer match.
const Stock := preload("res://content/pc_military_prints.gd")
const Calls := preload("res://appearance/pc_card_calls.gd")
const CardDB := preload("res://content/identity_catalog.gd")
const Receipt := preload("res://content/pc_material_edit.gd")
const Typeface := preload("res://assets/local/original_pc/player/wenq.ttf")
var _stock: Array[Dictionary] = []
var _hits: Array[Dictionary] = []
var _replay_source := ""
var _hit_meter := -1


func _tap_button(button: Button) -> void:
	var at := button.get_global_rect().get_center()
	for active: bool in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = at
		mouse.global_position = at
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = active
		root.push_input(mouse, true)
	await process_frame


func _seen_hits(state: Kernel, card: String) -> Array:
	return _events(state, func(e: Dictionary) -> bool:
		return e.kind == "damage" and e.get("card") == card and int(e.get("amount", 0)) > 0)


func _visible_hp(arena: Control, seat: int) -> int:
	var panel = arena._layout_seats[seat].paper
	return panel._hp_fills.filter(func(fill: Sprite2D) -> bool: return fill.visible).size()


func _group(card: String, response: String) -> void:
	var state := await _fixture(15, {0: ["club", 7, card], 4: ["heart", 2, response]})
	if state == null or not _to_play(state, 0): return
	await _settle_moves()
	var arena := _app._table
	_hits.clear()
	var starts := {}
	var audio := {}
	var board_casts: Array[Dictionary] = []
	arena.source_group_trick_played.connect(func(seq: int, name: StringName, duration: float) -> void:
		board_casts.append({"seq": seq, "card": String(name), "duration": duration, "at": Time.get_ticks_msec()}))
	var last_presented := [0]
	var pre: Array = state.view_for(0).players.map(func(p: Dictionary) -> int: return int(p.hp))
	arena._sha_layer.child_entered_tree.connect(func(node: Node) -> void:
		var pieces := String(node.name).split("_")
		if pieces.size() == 3 and pieces[0] == "SourceGroupHit":
			starts[int(pieces[2])] = {"at": Time.get_ticks_msec(), "seat": int(pieces[1]),
				"hp": _visible_hp(arena, int(pieces[1])), "prior_presented_at": last_presented[0]})
	arena.source_hit_played.connect(func(seq: int, target: int, pip: int) -> void:
		last_presented[0] = Time.get_ticks_msec()
		_hits.append({"seq": seq, "target": target, "pip": pip, "at": last_presented[0],
			"hp": _visible_hp(arena, target)}))
	arena.ordered_card_damage.connect(func(event: Dictionary) -> void:
		var routes: Array = [_app._battle_audio._hit_fx]
		routes.append_array(_app._battle_audio._hit_overflow)
		if event.get("card") == card:
			audio[int(event.seq)] = {"at": Time.get_ticks_msec(), "playing": routes.any(func(player: AudioStreamPlayer) -> bool:
				return (player.playing and player.stream != null and player.get_playback_position() < 0.08
					and player.stream.resource_path.contains("raw_hit")))})
	var use := _find(state, 0, "use", card, 0, 0)
	if not _choose(state, 0, use, "use real " + card): return
	var sound := _app._battle_audio._card_fx
	_require(sound.playing and sound.stream != null, card + " starts accepted use voice")
	var successful := _find(state, 1, "respond", response, 4)
	if not _choose(state, 1, successful, "real response blocks first target"): return
	_require(not _seen_hits(state, card).any(func(e: Dictionary) -> bool: return e.target == 1),
		"successful response does not lose HP or start hit")
	var expected := _seen_hits(state, card)
	# The later AOE windows may resolve together because there is no legal
	# response in the known deck. Either way, all real victims must be staged.
	for n in 15:
		if state.waiting_seat() < 0: break
		var actor := state.waiting_seat()
		var d: Dictionary = state.view_for(actor).decision
		if d.kind in ["play", "discard"]: break
		var pass_at := _find(state, actor, "pass")
		if pass_at.is_empty() or not _commit(state, actor, d, pass_at.id): break
	expected = _seen_hits(state, card)
	if not _require(expected.size() >= 4, "several real victims of " + card): return
	var final: Array = state.view_for(0).players.map(func(p: Dictionary) -> int: return int(p.hp))
	var until := Time.get_ticks_msec() + 3600
	var peak := -200.0
	while _hits.size() < expected.size() and Time.get_ticks_msec() < until:
		await process_frame
		peak = maxf(peak, AudioServer.get_bus_peak_volume_left_db(_hit_meter, 0))
	_require(peak > -70.0, card + " non-silent mixed PCM on the hit-only bus")
	var chronology: Array[Dictionary] = []
	for row: Dictionary in _hits:
		var s: Dictionary = starts.get(int(row.seq), {})
		var cue: Dictionary = audio.get(int(row.seq), {})
		var delay_ms := int(row.at) - int(s.get("at", row.at))
		_require(not s.is_empty() and delay_ms >= 148 and delay_ms <= 420
			and s.get("hp") == pre[int(row.target)] and row.hp == final[int(row.target)]
			and int(s.get("at", -1)) >= int(s.get("prior_presented_at", 0)),
			card + " recipient begins before its HP cue and after the previous recipient's HP cue")
		_require(cue.get("playing", false) and absi(int(cue.get("at", -1000)) - int(row.at)) <= 30,
			card + " hurt plays with the pip, not with the cast or the start of the recipient clip")
		chronology.append({"seq": row.seq, "recipient": row.target, "delay_ms": delay_ms,
			"pre_hp": s.get("hp"), "post_hp": row.hp, "sound": cue})
	_require(board_casts.size() == 1 and board_casts[0].card == card and not starts.is_empty()
		and int(board_casts[0].at) < int(starts.values()[0].at), card + " real board-wide cast precedes the recipient effects")
	_require(starts.size() == expected.size() and not starts.values().any(func(row: Dictionary) -> bool: return row.seat == 1),
		card + " no recipient spine on successful reply")
	_require(not _hits.is_empty() and _hits.map(func(row: Dictionary) -> int: return int(row.seq)) ==
		expected.map(func(row: Dictionary) -> int: return int(row.seq)), card + " presentation follows accepted recipient sequence")
	var hit_shot := ""
	var counters := []
	for damage: Dictionary in expected:
		var frame := "SourceGroupHit_%d_%d" % [int(damage.target), int(damage.seq)]
		var rig: Node2D = arena.find_child(frame, true, false)
		counters.append(_hits.filter(func(p: Dictionary) -> bool: return p.seq == damage.seq and p.target == damage.target).size())
		if rig != null and rig.get("_rig") != null and hit_shot.is_empty():
			hit_shot = frame
	var audio_trace: AudioStreamPlayer = _app._battle_audio._hit_fx
	_require(counters.all(func(n: int) -> bool: return n == 1) and _hits.size() == expected.size(),
		card + " exactly one hit/pip route per real victim")
	_require(not hit_shot.is_empty() and arena._layout_seats[int(expected[0].target)]._loss.size() > 0,
		card + " loads real per-seat Spine and the HP-pip timeline")
	_require(audio_trace.stream != null and audio_trace.stream.resource_path.contains("raw_hit"),
		card + " actual independent hit audio")
	if not hit_shot.is_empty():
		# The authored clip may begin on an empty pose. Wait enough to
		# show an actual impacted frame rather than the newly mounted node.
		await create_timer(0.26).timeout
		await _shot(card + "-victim")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok,
		card + " keeps rules and replay unchanged")
	_moves.append({"case": card, "damage": expected, "hits": _hits.duplicate(),
		"spine": hit_shot, "chronology": chronology, "hit_peak_db": peak, "board_casts": board_casts, "hit_audio": audio_trace.stream.resource_path if audio_trace.stream != null else ""})


func _interrupt_group() -> void:
	var state := await _fixture(15, {0: ["club", 7, "nanman"]})
	if state == null or not _to_play(state, 0): return
	await _settle_moves()
	var arena := _app._table
	var started := [0]
	var cues := [0]
	arena._sha_layer.child_entered_tree.connect(func(node: Node) -> void:
		if String(node.name).begins_with("SourceGroupHit_"):
			started[0] += 1)
	arena.source_hit_played.connect(func(_seq: int, _seat: int, _pip: int) -> void: cues[0] += 1)
	if not _choose(state, 0, _find(state, 0, "use", "nanman", 0, 0), "interrupt real accepted group"): return
	var expected := _seen_hits(state, "nanman")
	if not _require(expected.size() >= 4, "interruption has a real queue"): return
	var until := Time.get_ticks_msec() + 2100
	while started[0] < 1 and Time.get_ticks_msec() < until:
		await process_frame
	_require(started[0] == 1 and cues[0] == 0, "open settings between first Spine and its HP cue")
	arena.set_settings_open(true)
	_require(expected.all(func(e: Dictionary) -> bool: return _visible_hp(arena, int(e.target)) == int(state.view_for(0).players[int(e.target)].hp)), "cancel snaps every health strip to authoritative HP")
	await create_timer(0.45).timeout
	_require(cues[0] == 0 and started[0] == 1, "opening settings suppresses all stale queued cues")
	arena.set_settings_open(false)
	_moves.append({"case":"interrupted_group", "portrait_started":started[0], "cues_after_cancel":cues[0],
		"damage_events":expected.size()})


func _zone(card: String, resolution: Vector2i) -> void:
	root.size = resolution
	var state := await _fixture(15, {0: ["club", 11, card]})
	if state == null or not _to_play(state, 0): return
	await _settle_moves()
	if not _choose(state, 0, _find(state, 0, "use", card, 0, 1), "accepted zone trick " + card): return
	for i in 5: await process_frame
	var arena := _app._table
	var picker: Control = arena._zone_picker
	if not _require(picker != null and picker.is_visible_in_tree() and state.view_for(0).decision.kind == "dismantle",
		"visible native one-card zone prompt"):
		return
	var back := picker.find_child("ZoneBack_0", true, false) as Button
	var physical := back.get_global_rect().size if back != null else Vector2.ZERO
	var caption: Label = picker._caption
	var points := caption.get_theme_font_size(&"font_size")
	var visible_points := roundi(points * caption.get_global_transform_with_canvas().get_scale().y)
	var complete: bool = back != null and picker._scroll.get_global_rect().encloses(back.get_global_rect().grow(-0.5))
	var rectangle := picker.get_global_rect()
	var inner := caption.get_theme_font(&"font").get_string_size(caption.text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, points)
	var wide := root.size.x >= 2200
	_require(physical.x >= (175.0 if wide else 44.0) and visible_points >= (30 if wide else 16) and complete
		and inner.x <= caption.size.x + 0.5 and inner.y <= caption.size.y + 1.0,
		"zone readability: real cards and unclipped label at %s, card=%s, font=%d" % [str(root.size), physical, visible_points])
	var original: Dictionary = state.view_for(0).decision
	_require(original.options.filter(func(o: Dictionary) -> bool: return o.action == "hidden").size() == 1
		and picker.find_children("ZoneBack_*", "Button", true, false).size() == state.view_for(0).players[1].hand_count
		and picker.find_children("ZoneFace_*", "Button", true, false).is_empty(),
		"all dark options stay anonymous and no hidden face mounts")
	await _shot("%s-%d" % [card, root.size.x])
	if back != null:
		var checked := int(state.view_for(0).players[1].hand_count)
		await _tap_button(back)
		_require(int(state.view_for(0).players[1].hand_count) == checked - 1
			and not state.submit(0, original.request_id, original.revision, original.options[0].id).ok,
			"click pays exactly one card; old UI request cannot send again")
	_require(state.audit_zones().is_empty(), "zone invariants")
	_moves.append({"case":card, "resolution":str(root.size), "choice_rect":str(rectangle),
		"face_px":str(physical), "font_px":visible_points, "caption":caption.text})


func _phase_discard() -> void:
	root.size = Vector2i(1600, 900)
	var state := await _fixture(15, {0: ["heart", 7, "wuzhong"]})
	if state == null or not _to_play(state, 0): return
	if not _choose(state, 0, _find(state, 0, "use", "wuzhong", 0, 0), "draw real excess cards"): return
	await _settle_moves()
	if not _submit(state, 0, "end"): return
	var ask: Dictionary = state.view_for(0).decision
	var spec: Dictionary = ask.get("pc_material_edit", {})
	if not _require(ask.kind == "discard" and int(spec.get("max", 0)) >= 2,
		"ordinary phase offers multi-card draft (not one confirmation per card)"):
		return
	_require(not state.view_for(1).decision.has("pc_material_edit"), "only the active player receives IDs")
	var picks: Array[int] = []
	picks.assign(spec.cards.slice(0, int(spec.max)))
	var arena := _app._table
	var before := state.fingerprint()
	var confirm := arena.find_child("ConfirmAction", true, false) as Button
	if not _require(confirm != null and confirm.disabled, "empty selection cannot discard"): return
	_require(not state.submit(0, ask.request_id, ask.revision, Receipt.option_id([picks[0], picks[0]], -1)).ok
		and not state.submit(0, ask.request_id, ask.revision, Receipt.option_id([1001, 1002], -1)).ok,
		"illegal and duplicate materials cannot be submitted")
	for id in picks:
		var tile := arena.find_child("Hand_%d" % id, true, false) as Button
		if tile == null: return
		await _tap_button(tile)
	var removed := arena.find_child("Hand_%d" % picks[0], true, false) as Tile
	await _tap_button(removed)
	_require(not removed.visually_selected() and state.fingerprint() == before,
		"click again deselects only; no public mutation")
	await _tap_button(removed)
	confirm = arena.find_child("ConfirmAction", true, false) as Button
	if not _require(confirm != null and not confirm.disabled and arena._skill_input.picked.size() == picks.size(),
		"one enabled discard control after selecting all"):
		return
	await _shot("phase-discard-multi")
	var before_commands: int = state.replay_record().commands.size()
	await _tap_button(confirm)
	var discards := _events(state, func(e: Dictionary) -> bool: return e.kind == "discard" and e.actor == 0 and e.get("reason") == "limit")
	_require(state.replay_record().commands.size() == before_commands + 1
		and discards.size() == picks.size() and discards.all(func(e: Dictionary) -> bool: return e.shown.id in picks),
		"one command publishes only these physical discards")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record()).ok,
		"batch state and deterministic replay pass")
	_moves.append({"case":"discard", "count":picks.size(), "discards":discards})


func _stock_audit() -> void:
	for i in Stock.ROWS.size():
		var row: Array = Stock.ROWS[i]
		var kind := String(row[2])
		var nature := String(row[3]) if row.size() > 3 else ""
		var face := {"id":i, "suit":row[0], "rank":row[1], "type":kind, "nature":nature}
		var tile := Tile.new()
		tile.setup(face, true, false)
		var data := CardDB.definition(kind)
		var kind_group := String(data.get("kind", ""))
		# Peach has a recovery sound; equipment uses its public landing/trigger cues.
		var voice := ""
		if kind_group in ["basic", "trick", "delayed"] and kind != "tao":
			voice = Calls.path(kind, nature, {"avatar":{"female":false}})
			for speaker: bool in [false, true]:
				var path := Calls.path(kind, nature, {"avatar":{"female":speaker}})
				_require(not path.is_empty() and ResourceLoader.exists("res://assets/local/" + path, "AudioStream"),
					"asset for " + kind + ":" + nature)
		var art := tile._layers.size()
		_require(not data.is_empty() and art >= 3 and tile._printed_label.is_empty() and not tile._description.is_empty() and CardDB.card_name(kind, nature).unicode_at(0) > 0
			and Typeface.has_char(CardDB.card_name(kind, nature).unicode_at(0)),
			"stock print has populated face and help: %d/%s" % [i, kind])
		_stock.append({"print":i+1,"type":kind,"kind":kind_group,"nature":nature,"layers":art,"audio":voice})
		tile.free()


func _terminal_voice() -> void:
	var input := FileAccess.open(_replay_source, FileAccess.READ)
	if not _require(input != null, "real feedback replay for terminal voice"):
		return
	input.get_line()
	var record: Dictionary = JSON.parse_string(input.get_line())
	input.close()
	var state := Replay.start_record(record, false)
	if not _require(state != null and record.commands.size() >= 3, "real replay start"):
		return
	var commands: Array = record.commands
	for command: Dictionary in commands.slice(0, commands.size() - 2):
		if not _require(state.submit(command.actor, command.request_id, command.revision, command.option).ok,
				"historical replay checkpoint"):
			return
	_session.stop()
	_app._new_table()
	_session._begin_live(state, Army.EIGHT)
	_session._timer.stop()
	await _settle_moves()
	var audio := _app._battle_audio
	audio._stop_card_calls()
	AudioServer.add_bus()
	var meter := AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(meter, "TerminalCastProbe")
	for player: AudioStreamPlayer in audio._card_call_players: player.bus = "TerminalCastProbe"
	var seq := int(state.view_for(0).events.back().seq)
	for command: Dictionary in commands.slice(commands.size() - 2):
		if not _require(state.submit(command.actor, command.request_id, command.revision, command.option).ok,
				"actual final two commands"):
			return
	var tail := _events(state, func(e: Dictionary) -> bool: return int(e.seq) > seq)
	var is_terminal := tail.any(func(e: Dictionary) -> bool: return e.kind == "match_end")
	var has_cast := tail.any(func(e: Dictionary) -> bool: return e.kind == "use" and e.get("card") == "sha")
	# Feed the genuine events into the explicit deferred-fanfare path.
	# This branch otherwise only runs if the result prelude is visible now.
	_require(has_cast and is_terminal and state.fingerprint() == record.hash, "real terminal events and strict replay hash")
	var typed: Array[Dictionary] = []
	typed.assign(tail)
	var live_view := state.view_for(0)
	live_view.replay = false
	live_view.playing = false
	audio.present(typed, live_view, "", true, true)
	_require(audio._card_call_players.any(func(p: AudioStreamPlayer) -> bool:
		return p.playing and p.stream != null and (p.stream.resource_path.contains("/card_1_"))),
		"terminal packet starts the real Sha cast voice without the result fanfare")
	var peak := -200.0
	var until := Time.get_ticks_msec() + 900
	while peak <= -70.0 and Time.get_ticks_msec() < until:
		await process_frame
		peak = maxf(peak, AudioServer.get_bus_peak_volume_left_db(meter, 0))
	_require(peak > -70.0, "terminal Sha has non-silent PCM on its own audio bus")
	_moves.append({"case":"terminal_audio", "peak":peak, "winner":state.view_for(0).winner, "events":tail})


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _out = arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--evidence-replay="): _replay_source = arg.trim_prefix("--evidence-replay=")
	if not _require(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() == "WASAPI"
			and DirAccess.dir_exists_absolute(_out) and "--isolated-prefs" in OS.get_cmdline_user_args(),
			"real Windows renderer, WASAPI and isolated appdata"):
		quit(2)
		return
	root.size = Vector2i(1600, 900)
	Prefs.live().choose_motion("full")
	Prefs.live().choose_audio_level("music", 0)
	Prefs.live().choose_audio_level("voice", 100)
	Prefs.live().choose_audio_level("effects", 100)
	AudioServer.set_bus_mute(0, true)
	_app = Demo.instantiate() as App
	root.add_child(_app)
	AudioServer.add_bus()
	_hit_meter = AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(_hit_meter, "StockGroupHitMeter")
	_app._battle_audio._hit_fx.bus = "StockGroupHitMeter"
	_app._battle_audio.child_entered_tree.connect(func(node: Node) -> void:
		if node is AudioStreamPlayer and String(node.name).begins_with("HitFxOverlap"):
			node.bus = "StockGroupHitMeter")
	_session = _app._session
	_session.changed.connect(func(_view: Dictionary) -> void: _session._timer.stop.call_deferred())
	_app._rule_mode = Army.EIGHT
	_stock_audit()
	await _group("nanman","sha")
	await _group("wanjian","shan")
	await _interrupt_group()
	await _zone("guohe", Vector2i(3840, 2016))
	await _zone("shunshou", Vector2i(1334, 750))
	await _zone("shunshou", Vector2i(480, 860))
	await _phase_discard()
	if not _replay_source.is_empty(): await _terminal_voice()
	var file := FileAccess.open(_out.path_join("card-presentation-audit.json"), FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_string(JSON.stringify({"passed":not failed,"fixtures":_moves,"stock":_stock,"driver":AudioServer.get_driver_name()}, "  "))
	file.close()
	print("STOCK_CARD_PRESENTATION cards=%d cases=%d failed=%s" % [_stock.size(), _moves.size(), failed])
	_session.stop()
	quit(int(failed))
