extends "res://tests/test_original_pc_drag_play_live.gd"
## Reuse the same Windows pointer driver; fixtures submit only real options.

const Loads := preload("res://presentation/visual_loads.gd")
var _fixture_trace: Array[Dictionary] = []


func _fixture_for(printed: String) -> Session.Kernel:
	_fixture_trace.clear()
	var ids := [802, 3, 5, 10, 1, 4, 6, 12]
	var deck: Array = []
	for i in 84:
		deck.append(["heart", 2, printed] if i == 0 else
			(["spade", 7, "sha"] if i == 4 else ["club", 5, "chitu"]))
	var config := {"heroes": ids.map(func(id: int) -> String: return Heroes.key(id)),
		"roles": ["zhu", "fan", "zhong", "nei", "fan", "fan", "zhong", "fan"], "deck": deck}
	var s := Session.Kernel.new()
	if not s.start_military_hero_batch(278, Heroes.key(802), Army.EIGHT, config, Heroes.REVISION_B5_V1):
		return null
	var fired := false
	for i in 160:
		var actor := s.waiting_seat()
		if actor < 0:
			break
		var v: Dictionary = s.view_for(actor)
		var d: Dictionary = v.decision
		if _fixture_trace.size() < 32:
			_fixture_trace.append({"actor": actor, "kind": d.get("kind"), "effect": d.get("effect"),
				"hand": v.hand.map(func(card: Dictionary) -> int: return int(card.id)),
				"hp": v.players[0].hp})
		if actor == 0 and fired and (d.kind == "dodge" if printed == "shan" else d.kind == "play"):
			if d.options.any(func(o: Dictionary) -> bool: return int(o.card) == 0 and o.effective == printed):
				return s
		var choice: Dictionary = d.options[0]
		for o: Dictionary in d.options:
			if o.action in ["pass", "end"]:
				choice = o
				break
			if actor == 0 and d.kind == "discard" and o.action == "discard" and int(o.card) != 0:
				choice = o
				break
		if actor == 1 and not fired:
			for o: Dictionary in d.options:
				if o.action == "use" and o.effective == "sha" and int(o.target) == 0:
					choice = o
					fired = true
					break
		if not s.submit(actor, d.request_id, d.revision, choice.id).ok:
			break
	return null


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="):
			_capture = arg.trim_prefix("--capture-dir=")
	if not _check(DisplayServer.get_name() == "Windows" and "--isolated-prefs" in args and _capture.is_absolute_path()
		and DirAccess.dir_exists_absolute(_capture), "actual Windows pane and isolated local profile"):
		quit(2)
		return
	root.size = Vector2i(1334, 750)
	var prefs := Prefs.live()
	prefs.choose_motion("off")
	prefs.choose_audio_level("music", 0)
	prefs.choose_audio_level("voice", 0)
	prefs.choose_audio_level("effects", 0)
	prefs.choose_response_preselection(false)
	_app = Scene.instantiate() as App
	root.add_child(_app)
	_session = _app.get_node("MatchSession") as Session
	_session.military_identity_replay_root = _capture
	_session.changed.connect(func(_v: Dictionary) -> void: _session._timer.stop.call_deferred())
	await _exercise("shan", false)
	root.size = Vector2i(1680, 720)
	await _frames()
	await _exercise("tao", true)
	_session.stop()
	_app.queue_free()
	var deadline := Time.get_ticks_msec() + 3500
	while Loads.live().is_processing() and Time.get_ticks_msec() < deadline:
		await process_frame
	await _frames()
	var errors := _checks.filter(func(item: Dictionary) -> bool: return not item.ok).size()
	var file := FileAccess.open(_capture.path_join("use-zone-receipt.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"checks": _checks, "failures": errors, "commands": _sent}, "  "))
		file.close()
	else:
		errors += 1
	print("PC_USE_ZONE checks=%d failures=%d" % [_checks.size(), errors])
	quit(int(errors != 0))


func _exercise(printed: String, widened: bool) -> void:
	var s := _fixture_for(printed)
	if not _check(s != null, "legal Army8 request with physical " + printed, {"trace": [] if s != null else _fixture_trace}):
		return
	_session.stop()
	_app._rule_mode = Army.EIGHT
	_app._new_table()
	_table = _app._table as Table
	_table.choice_requested.connect(func(id: int, revision: int, option: String) -> void: _sent.append([id, revision, option]))
	_session._begin_live(s, Army.EIGHT)
	await _frames()
	var prefs := Prefs.live()
	prefs.choose_motion("full" if widened else "off")
	await _frames()
	var hand := _table.find_child("Hand_0", true, false) as Tile
	var d := _session.current_view().decision as Dictionary
	var op := _table._drag_use_choice(d, 0)
	if not _check(hand != null and not hand.disabled and not op.is_empty(), "source offered and actionable for " + printed):
		return
	var history: int = s.replay_record().commands.size()
	var n := _sent.size()
	var phase_hp: int = _session.current_view().players[0].hp
	var opened := _center(hand)
	await _tap(hand)
	var confirm := _table.find_child("ConfirmAction", true, false) as BaseButton
	_check(_sent.size() == n and _table._selected_id == 0 and not confirm.disabled,
		"normal tap selects but never submits " + printed)
	await _frames()
	opened = _center(hand)
	_move(opened)
	_button(opened, true)
	await _frames()
	var host := _table.get_global_transform_with_canvas()
	var drag = _table._card_drag
	if not _check(drag != null and drag.use_zone != null and not drag.visible, "no idle drop box: " + printed):
		_button(opened, false)
		return
	var zone = drag.use_zone
	var region: Rect2 = zone.drop_area
	var expected := Vector2(861, 245) * (_table.size / Vector2(1334, 750)).min(Vector2.ONE)
	_check(region.size.is_equal_approx(expected) and absf(region.get_center().x - _table.size.x * 0.5) < 0.01
		and absf(region.get_center().y - _table.size.y * 0.5 - 36.0 * _table._ray_scale()) < 0.01,
		"original zone dimensions and center: " + printed, {"rect": str(region), "viewport": str(root.size)})
	var miss := region.get_center()
	miss.x = region.position.x - 22.0
	var edge := Vector2(region.position.x - 4, region.get_center().y + 62)
	_move(host * miss, true)
	await _frames()
	_check(zone.visible and zone._idle.visible and not zone._hot.visible and hand._drag_detached,
		"following print is detached; unhit zone uses idle art: " + printed)
	_check(zone.painted_rect(miss).intersects(region) and not zone.accepts(miss),
		"oversize card artwork alone is not the native content collision")
	_check(not _table._row._drag_tile and _table._layout_seats.all(func(seat: Seat) -> bool: return seat._drag_target == Seat.DragTarget.NONE),
		"targetless card has no Slash arrows or seat target overlays")
	if not widened:
		await _screenshot("01-flash-outside")
	_button(host * miss, false)
	await _frames()
	_check(_sent.size() == n and s.replay_record().commands.size() == history and not hand._drag_detached
		and not zone.visible and _table._selected_id == 0, "drop outside restores selected tile and issues nothing")
	await _begin(_center(hand), host * edge)
	if widened:
		await create_timer(0.19).timeout
	_move(host * miss) # Hover-only update while this press is the owner.
	_check(zone.in_area and zone._pointer.is_equal_approx(edge),
		"hover-only motion cannot move the captured card or extinguish its drop zone", {"card": printed})
	_check(not region.has_point(edge) and zone._hot.visible and not zone._idle.visible and zone.in_area
		and zone._face != null and zone._face.get_parent() != hand.get_parent(),
		"native 10x10 card node can overlap the lit zone even when pointer is just outside")
	if zone._face != null:
		_check(absf(zone._face.scale.x - 1.2) < 0.01 and zone.painted_rect(edge).end.y == edge.y,
			"native 1.2-scale face keeps the pointer at its Cocos lower-left anchor")
	_check(s.replay_record().commands.size() == history and _sent.size() == n,
		"hovering the lit region is not a command")
	await _screenshot("03-drag-peach-wide" if widened else "02-flash-lit")
	if not widened:
		_table._help.show()
		await _frames()
		_button(host * edge, false)
		_check(_sent.size() == n and not hand._drag_detached and not zone.visible, "modal cancels an in-zone drag without consuming its release")
		_table._help.hide()
		await _frames()
		prefs.choose_card_slide(false)
		await _begin(_center(hand), host * edge)
		_button(host * edge, false)
		await _frames()
		_check(_sent.size() == n and not zone.visible, "turning card slide off forbids dropping")
		prefs.choose_card_slide(true)
		await _begin(_center(hand), host * edge)
	var drop_origin: Rect2 = zone.painted_rect(edge)
	_button(host * edge, false)
	var won: Array = _session.current_view().events.filter(func(e: Dictionary) -> bool:
		return (e.kind == ("use" if widened else "respond") and int(e.get("actor", -1)) == 0
			and e.get("card") == printed and int(e.get("shown", {}).get("id", -1)) == 0))
	_check(_sent.size() == n + 1 and _sent.back() == [d.request_id, d.revision, op.id] and won.size() == 1
		and s.replay_record().commands.size() == history + 1,
		"release submits only the exact offered choice and emits one physical event: " + printed)
	_check(_session.current_view().players[0].hp == phase_hp + int(widened) and not zone.visible
		and s.audit_zones().is_empty() and Replay.validate_replay(s.replay_record()).ok,
		"Flash avoids damage or Peach restores exactly one HP; zones and replay validate")
	if widened:
		var printed_face: Control
		for entry in _table._played._entries:
			if int(entry.id) == 0:
				printed_face = entry.tile
				break
		_check(printed_face != null and ((host.affine_inverse() * printed_face.get_global_transform_with_canvas())
			* (printed_face.size * 0.5)).distance_to(drop_origin.get_center()) < 2.0,
			"confirmed public Peach flies from the dragged face instead of the old hand slot")
	_button(host * edge, false)
	await _frames()
	_check(_sent.size() == n + 1, "a repeated release cannot submit twice")
	prefs.choose_motion("off")
