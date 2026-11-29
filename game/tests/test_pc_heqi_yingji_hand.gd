extends "res://tests/test_native_jixi_zone.gd"
## A normal draw and a legal equipment play both trigger the real 绮胄 rules.

const HeQi := preload("res://rules/pc_native_shi_heqi_rules.gd")
const HandTile := preload("res://presentation/original_pc/hand/card_tile.gd")
const WH := 916
const EQUIP := 0
const OLD := 1


func _fixture() -> K:
	var lineup := [WH, 9, 11, 10, 14, 19, 25, 26].map(func(id: int) -> String: return R.key(id))
	var deck: Array = []
	for i in 120:
		deck.append(["heart", i % 13 + 1, "qinggang" if i == EQUIP else "shan"])
	var k := K.new()
	var ok := k.start_military_hero_batch(81, lineup[0], A.EIGHT,
		{"roles": A.roles(A.EIGHT), "heroes": lineup, "deck": deck}, R.REVISION_B5_V1)
	ok = ok and _advance_to(k, 0, "play")
	return k if _check(ok, "regular seat-zero play in military-8") else null


func _marks(k: K, seat: int) -> Array:
	return k.view_for(seat).hand.filter(func(c: Dictionary) -> bool: return c.get("yingji", false)).map(
		func(c: Dictionary) -> int: return int(c.id))


func _option(k: K, action: String, card: int, target: int) -> String:
	for op: Dictionary in k.view_for(0).decision.get("options", []):
		if op.action == action and int(op.card) == card and int(op.target) == target:
			return op.id
	return ""


func _choose(host: Session, k: K, action: String, card: int, target: int) -> bool:
	var d: Dictionary = k.view_for(0).decision
	var wire := _option(k, action, card, target)
	return _check(not wire.is_empty() and host.local_choice(d.request_id, d.revision, wire),
		"session accepted %s (%d,%d)" % [action, card, target])


func _rule_check() -> void:
	var k := _fixture()
	if k == null: return
	var drawn := _marks(k, 0)
	if not _check(drawn.size() == 2 and OLD not in drawn and _marks(k, 1).is_empty(),
			"two real draw marks, ordinary neighboring hand card unchanged, observer no private flags"):
		return
	if not (_engine_pick(k, "use", EQUIP, 0) and _engine_pick(k, "choose_peer", -1, 1, HeQi.QI)):
		return
	var peer: Dictionary = k.view_for(0).decision
	var anonymous: Array = peer.options.filter(func(o: Dictionary) -> bool: return o.action == "mark_back")
	if not _check(not anonymous.is_empty() and anonymous.all(func(o: Dictionary) -> bool: return int(o.card) == -1)
			and k.view_for(1).decision.is_empty(), "choosing another hand reveals anonymous slots, not physical IDs"):
		return
	var hand_before: Array = k._players[1].hand.duplicate()
	if not _check(k.submit(0, peer.request_id, peer.revision, anonymous[0].id).ok, "legal anonymous mark"):
		return
	var marks := _marks(k, 1)
	if not _check(marks.size() == 1 and int(marks[0]) in hand_before
			and _marks(k, 0) == drawn and _marks(k, 2).is_empty() and k._players[1].hand == hand_before,
			"the chosen card remains with its holder; neither caster nor a third party receives its flag"):
		return
	if not (_engine_pick(k, "end") and _advance_to(k, 1, "play")):
		return
	_check(_marks(k, 0).is_empty() and _marks(k, 1).is_empty()
		and drawn.all(func(id: int) -> bool: return id in k._discard) and int(marks[0]) in k._discard
		and k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(), true).ok,
		"end-of-turn clears both holders' marked cards and preserves deterministic replay")


func _capture(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image != null and image.save_png(_out.path_join(name + ".png")) == OK, "window capture " + name)
	return image


func _live_check() -> void:
	var k := _fixture()
	if k == null: return
	var table = Board.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host := Session.new()
	root.add_child(host)
	host.local_pc_play_seconds = 60
	host.changed.connect(table.apply_view)
	host._begin_live(k, A.EIGHT)
	await create_timer(0.6).timeout
	var marked := _marks(k, 0)
	var old_tile := table._row.get_node_or_null("Hand_%d" % OLD) as HandTile
	var first := table._row.get_node_or_null("Hand_%d" % int(marked[0])) as HandTile if not marked.is_empty() else null
	if _check(old_tile != null and not old_tile._yingji and first != null and first._yingji
			and HandTile._yingji_badge != null and HandTile._yingji_badge.get_size() == Vector2(44, 44),
			"natural draw renders resource on just the marked hand tiles"):
		await _capture("01-natural-draw")
		if _choose(host, k, "use", EQUIP, 0) and _choose(host, k, "choose_peer", -1, 0):
			await create_timer(0.45).timeout
			var before := await _capture("02-before-marking-existing-tile")
			if _choose(host, k, "select", OLD, 0):
				await create_timer(0.4).timeout
				var after := await _capture("03-mark-on-reused-tile")
				_check(old_tile == table._row.get_node_or_null("Hand_%d" % OLD) and old_tile._yingji,
					"mark an existing hand card without replacing its tile")
				# Compare a crop to the same stable board with only this flag omitted
				# in its view; the authoritative game state is never altered by the probe.
				var unmarked_view := host.current_view().duplicate(true)
				for c: Dictionary in unmarked_view.hand:
					if int(c.id) == OLD: c.erase("yingji")
				table.apply_view(unmarked_view)
				var without := await _capture("04-render-control-no-status")
				var origin := old_tile.get_global_transform_with_canvas() * (Vector2(4, HandTile.FACE.y - 53.0) * old_tile._unit)
				var extent := int(44.0 * old_tile._unit)
				var diff := 0
				for y in extent:
					for x in extent:
						var at := Vector2i(origin) + Vector2i(x, y)
						if at.x >= 0 and at.y >= 0 and at.x < after.get_width() and at.y < after.get_height():
							diff += int(after.get_pixelv(at) != without.get_pixelv(at))
				_check(before != null and diff > 50 and not old_tile._yingji,
					"source anchor has visible changed pixels; persistent tile clears on unmarked view")
				print("PC_HEQI_YINGJI_PIXELS ", diff, " at=", origin, " span=", extent)
				table.apply_view(host.current_view())
				await process_frame
				_check(old_tile._yingji and table._row.get_node_or_null("Hand_%d" % OLD) == old_tile,
					"same tile reaccepts current mark")
				var back := HandTile.new()
				back.set_yingji(true)
				back.setup_back("对手暗手")
				back.set_yingji(true)
				_check(not back._yingji, "concealed backs reject even a stale mark")
				back.free()
	host.stop()
	host.queue_free()
	table.queue_free()
	await process_frame


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): _out = arg.trim_prefix("--capture-dir=")
	if not _check("--isolated-prefs" in args and (_out.is_empty()
			or (_out.is_absolute_path() and DisplayServer.get_name() == "Windows")), "isolated prefs and Windows capture"):
		quit(2)
		return
	if _out.is_empty():
		_rule_check()
	else:
		await _live_check()
	print("PC_HEQI_YINGJI_HAND_PASS" if _errors.is_empty() else "PC_HEQI_YINGJI_HAND_FAIL")
	quit(int(not _errors.is_empty()))
