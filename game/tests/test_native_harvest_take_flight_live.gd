extends "res://tests/test_native_collateral_weapon_move_live.gd"
## Real modern Army8 tray and public gains, with a separate PCM bus for calls.

var _started: Dictionary = {}


func _observe_harvest(events: Array[Dictionary], _view: Dictionary) -> void:
	var table = _app._table
	for event: Dictionary in events:
		if event.kind != "harvest_take":
			continue
		var seat := int(event.actor)
		var stage := _stage("OwnHandTransfer" if seat == 0 else "PublicHandTransfer", int(event.seq))
		var face := ""
		var center := Vector2.INF
		if stage != null:
			var carrier: Node2D = stage.get_child(0) if seat == 0 else stage
			var tile: Tile = carrier.get_child(0)
			face = tile._type
			center = carrier.position + Tile.FACE * carrier.scale * 0.5
		var hand: Tile = table._row.get_node_or_null("Hand_%d" % int(event.shown.id))
		_started[int(event.seq)] = {"actor": seat, "id": int(event.shown.id), "type": event.shown.type,
			"automatic": event.automatic, "route": stage != null, "actual_face": face,
			"starts_center": center.distance_to(table.size * 0.5) < 2.0,
			"local_tile_muted": hand != null and is_zero_approx(hand.modulate.a),
			"local_tile": hand != null, "tray_open": table._harvest_panel != null and table._harvest_panel.visible}


func _slot(id: int) -> Tile:
	var panel = _app._table._harvest_panel
	if panel != null:
		for s: Dictionary in panel._slots:
			if String(s.mount.name) == "Slot_%d" % id:
				return s.tile
	return null


func _tap_slot(tile: Tile) -> void:
	var at := tile.get_global_transform_with_canvas() * (tile.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	root.push_input(motion, true)
	for pressed in [true,false]:
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.pressed = pressed
		tap.position = at
		root.push_input(tap, true)


func _harvest(meter: int, counter: bool, animated: bool) -> void:
	var deck := {0:["heart",3,"wugu"], 34:["heart",9,"tao"], 35:["spade",7,"sha"],
		36:["club",2,"bagua"], 37:["spade",6,"qinggang"]}
	if counter:
		deck[4] = ["spade",11,"wuxie"]
	var state := await _fixture(15,deck)
	_started.clear()
	Prefs.live().choose_motion("full" if animated else "off")
	if state == null or not _to_play(state,0) or not _submit(state,0,"use",0):
		return
	var peak := await _pcm_for(meter,"/card_6_") if animated else -200.0
	if animated:
		_require(peak > -68.0,"actual source Harvest cast audible through WASAPI")
	var panel = _app._table._harvest_panel
	var metrics := {}
	if not _require(is_instance_valid(panel) and panel.visible and panel._slots.size() == 8
		and _started.is_empty(), "eight public slots, no gains fabricated at reveal"):
		return
	if counter:
		if not _require(state.view_for(1).decision.get("kind","") == "counter" and _slot(34).disabled,
			"the public tray cannot grant a card during a counter request"):
			return
		if not _submit(state,1,"respond",4):
			return
		_require(_started.is_empty() and state.view_for(0).harvest.blocked == [0] and _slot(34).disabled,
			"odd Wuxie skips the first receiver and launches no award")
	else:
		await process_frame
		var first := _slot(34)
		if not _require(first != null and not first.disabled and panel._caption_text == "你正在选牌"
			and first.size.x * _app._table._screen_unit() > 45.0, "first real button is readable and enabled"):
			return
		if animated:
			var u: float = _app._table._screen_unit()
			var caption: Label = panel._caption
			var glyph_size := caption.get_theme_font_size(&"font_size")
			var font := caption.get_theme_font(&"font")
			metrics = {"caption_px":glyph_size * u, "caption_box_px":caption.size.y * u,
				"title_px":panel._title.size.y * u, "card_px":first.size.x * u}
			var zoom := minf(root.size.x / 1334.0, root.size.y / 750.0)
			_require(metrics.caption_box_px >= font.get_height(glyph_size) * u,
				"caption box contains rendered Chinese text at " + str(root.size))
			if root.size.x >= 1600:
				_require(metrics.caption_px >= 23.0 * zoom and metrics.title_px >= 44.0 * zoom
					and metrics.card_px >= 91.0 * zoom,
					"authored design sizes survive desktop DPI instead of a fixed pixel cap; " + str(metrics))
			await _shot("eight-player-tray")
		_tap_slot(first)
		if not _require(state.waiting_seat() == 1 and _started.size() == 1 and first.disabled
			and panel._slots[0].taken and first.accessibility_name.contains("已获得"),
			"click grants once, public slot stays with owner and becomes read-only"):
			return
		if animated and _started.values()[0].route:
			await _shot("harvest-to-own-hand")
		for i in 15:
			await process_frame
		var own: Tile = _app._table._row.get_node_or_null("Hand_34")
		_require(own != null and own.modulate.a > 0.98, "real hand tile becomes visible at arrival or with motion off")
	var replies := 0
	while state.view_for(0).has("harvest") and replies < 9:
		var seat := state.waiting_seat()
		var ask: Dictionary = state.view_for(seat).decision
		if ask.get("kind") != "harvest_pick":
			_require(false, "unexpected request in fixture: " + str(ask.get("kind")))
			return
		var choice: Dictionary = ask.options.back() if counter else ask.options[0]
		if not _choose(state,seat,choice,"take offered Harvest card"):
			return
		replies += 1
		if replies == 1 and animated and not _started.is_empty() and _started.values().back().route:
			await process_frame
			await _shot("harvest-to-other-seat" if not counter else "wuxie-skips-only-one-seat")
	var all := _started.values()
	var done := _events(state,func(e: Dictionary) -> bool: return e.kind == "harvest_end")
	_require(done.size() == 1 and not _app._table._harvest_panel.visible
		and all.size() == (7 if counter else 8), "last gain and tray close exactly once")
	_require(all.all(func(m: Dictionary) -> bool:
		return m.route == animated and (not animated or (m.starts_center and m.actual_face == m.type)) \
			and (m.actor == 0 or not m.local_tile)),
		"each accepted public award, and only it, produces a real pictured flight when enabled")
	if not all.is_empty():
		var final: Dictionary = all.back()
		_require(final.automatic != counter and not final.tray_open, "award from closing publication is not lost")
		if not counter:
			_require(all[0].local_tile_muted == animated, "no duplicate face in the local hand during animation")
	if not done.is_empty():
		_require(done[0].leftovers == ([34] if counter else [])
			and all.all(func(m: Dictionary) -> bool: return not (counter and m.id == 34)),
			"leftover goes to discard, never flies to a skipped player")
	_require(state.audit_zones().is_empty() and Replay.validate_replay(state.replay_record(), true).ok,
		"unchanged rule ownership and deterministic replay")
	_proof.append({"case":"wuxie-leftover" if counter else ("eight-normal" if animated else "motion-off"),
		"voice_pcm":peak,"awards":all,"round_end":done,"ui":metrics})


func _run() -> void:
	var target := Vector2i(1600, 900)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
		elif arg == "--4k":
			target = Vector2i(3840, 2160)
		elif arg == "--small-desktop":
			target = Vector2i(960, 540)
	if not _require(DisplayServer.get_name() == "Windows" and AudioServer.get_driver_name() == "WASAPI"
			and DirAccess.dir_exists_absolute(_out) and "--isolated-prefs" in OS.get_cmdline_user_args(), "real isolated Windows"):
		quit(2)
		return
	create_timer(46).timeout.connect(func() -> void: printerr("HARVEST TIMEOUT"); quit(2))
	root.size = target
	await process_frame
	_require(root.size == target, "actual requested framebuffer " + str(target))
	Prefs.live().choose_aspect("auto")
	Prefs.live().choose_audio_level("music",0)
	Prefs.live().choose_audio_level("voice",100)
	AudioServer.set_bus_mute(0,true)
	AudioServer.add_bus()
	var meter := AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(meter,"HarvestCardCalls")
	_app = Demo.instantiate() as App
	root.add_child(_app)
	for player: AudioStreamPlayer in _app._battle_audio._card_call_players:
		player.bus = "HarvestCardCalls"
	_session = _app._session
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	_session.presentation_events.connect(_observe_harvest)
	_app._rule_mode = Army.EIGHT
	await _harvest(meter,false,true)
	await _harvest(meter,true,true)
	await _harvest(meter,false,false)
	_require(_proof.size() == 3,"all three production runs examined")
	var out := FileAccess.open(_out.path_join("receipt.json"), FileAccess.WRITE)
	if out == null:
		quit(2)
		return
	out.store_string(JSON.stringify({"pass":not failed,"driver":AudioServer.get_driver_name(),"resolution":[root.size.x, root.size.y],"cases":_proof}, "  "))
	out.close()
	print("NATIVE_HARVEST_TAKE_FLIGHT cases=%d failed=%s" % [_proof.size(),failed])
	_session.stop()
	quit(int(failed))
