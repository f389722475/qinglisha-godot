extends SceneTree
## Layout/timer edge cases. Real rule publication, audio and screenshots are
## exercised by the separate combined Windows match; this is not a playtest.

const Stack := preload("res://presentation/original_pc/table/played_stack.gd")
const ROSTER := [{"hero": "guanyu"}, {"hero": "huangyueying"}]
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var row := Stack.new()
	root.add_child(row)
	row.set_lane(Rect2(40, 60, 270, 148), 1.0, 0.85)
	var origins := {0: Vector2(430, 280), 1: Vector2(370, 30)}
	row.set_seat_origins(origins)
	var draw := {"seq": 1, "turn": 1, "actor": 1, "kind": "draw", "amount": 2}
	var fake := {"seq": 2, "turn": 1, "actor": 1, "kind": "respond", "card": "shan", "virtual": true}
	var attack := _event(3, 22, "sha")
	row.sync_view(_view(1, [draw, fake, attack], [22]), "full", false,
		{22: Rect2(30, 260, 102, 136.5)})
	var pending := row.get_node_or_null("Played_3") as Button
	if not _check(pending != null and row._entries.size() == 1, "only public physical material generates a face"):
		return
	if not _check(pending.disabled and pending.focus_mode == Control.FOCUS_NONE
			and pending.get_mouse_filter_with_override() == Control.MOUSE_FILTER_IGNORE
			and row._entries[0].exit == null, "pending face is inert and has no exit timer"):
		return
	var arrival: Tween = row._entries[0].move
	if not _check(arrival != null and (pending.position + row.position + pending.size * 0.5).is_equal_approx(
			Vector2(81.0, 328.25)) and pending.scale.x > 1.0 and not row.clip_contents,
			"the one public face starts with the visible hand's center and size, outside the lane"):
		return
	arrival.pause()
	arrival.custom_step(row._entries[0].arrival * 0.5)
	if not _check(pending.position.y > row._entries[0].at.y and pending.scale.x > 1.0,
			"entrance still has distance and scale to settle halfway"):
		return
	var from := pending.position + row.position
	row.set_lane(Rect2(43, 65, 270, 148), 1.0, 0.85)
	var redirected: Tween = row._entries[0].move
	if not _check(redirected != arrival and (pending.position + row.position).is_equal_approx(from)
			and pending.scale.x > 1.0, "a new prompt lane neither snaps nor restarts a moving face from its hand"):
		return
	redirected.pause()
	redirected.custom_step(row._entries[0].arrival + 0.01)
	if not _check(pending.position.is_equal_approx(row._entries[0].at) and pending.scale == Vector2.ONE,
			"center lane receives the full-opacity face exactly once"):
		return
	var next := _event(4, 23, "shan")
	next.shown.type = "sha" # Real redirection uses the public material suit/rank.
	next.virtual = true
	next.kind = "respond"
	var discard := _event(5, 24, "tao")
	discard.kind = "discard"
	var fourth := _event(6, 25, "sha")
	var other_at := pending.position
	row.sync_view(_view(1, [draw, fake, attack, next, discard, fourth], [22]), "full", false)
	var reflow: Tween = row._entries[0].move
	if not _check(reflow != null and pending.position.is_equal_approx(other_at)
			and not other_at.is_equal_approx(row._entries[0].at), "entering faces reflow existing cards in place"):
		return
	reflow.pause()
	reflow.custom_step(0.205)
	if not _check(pending.position.is_equal_approx(row._entries[0].at), "the native 0.2 s row reflow is complete"):
		return
	for i in range(1, row._entries.size()):
		var slide: Tween = row._entries[i].move
		slide.pause()
		slide.custom_step(maxf(Stack.ARRIVE, row._entries[i].arrival) + 0.01)
	var gap := row._entries[1].tile.position.x - pending.position.x
	if not _check(row._entries.size() == 4 and gap > 0 and gap < pending.size.x
			and row.get_node("Played_4").accessibility_name.begins_with("♦7 闪"),
			"compressed center row overlaps with signed clearance and renders the effective face"):
		return
	var instance := pending.get_instance_id()
	row.sync_view(_view(1, [draw, fake, attack, next, discard, fourth], [22]), "full", false)
	if not _check(row.get_node("Played_3").get_instance_id() == instance and row._entries.size() == 4,
			"same public revision does not add cards or renew their lifetime"):
		return
	var settled := _view(1, [draw, fake, attack, next, discard, fourth], [])
	# Seek the actual registered retirement tween rather than waiting on wall time.
	row.sync_view(settled, "full", false)
	var life: Tween = row._entries[0].exit
	if not _check(life != null, "loss of public ordering starts retirement"):
		return
	life.pause()
	var fresh: Button = row.get_node("Played_5")
	var fresh_life: Tween = row._entries[2].exit
	fresh_life.pause()
	life.custom_step(0.02)
	fresh_life.custom_step(0.02)
	if not _check(is_equal_approx(pending.modulate.a, Stack.DIM_LEVEL) and fresh.modulate.a == 1.0,
			"existing central card dims immediately; a fresh discard waits two seconds"):
		return
	life.custom_step(0.93)
	if not _check(is_instance_valid(pending) and pending.is_inside_tree(), "one-second dim hold"):
		return
	life.custom_step(0.32)
	if not _check(row.get_node_or_null("Played_3") == null and row._entries.size() == 3, "final fade detaches once"):
		return
	fresh_life.custom_step(2.0)
	if not _check(is_equal_approx(fresh.modulate.a, Stack.DIM_LEVEL), "fresh discard's distinct hold"):
		return
	row.clear_display()
	row.set_seat_origins(origins)
	var equip := _event(1, 22, "zhuge")
	var ready := _view(1, [equip], [])
	ready.public_card_routes = {1: {"to": &"equip", "seat": 0}}
	row.sync_view(ready, "full", false, {22: Rect2(48, 280, 102, 136.5)})
	var flying := row.get_node_or_null("Played_1") as Button
	if not _check(row._entries.is_empty() and row._flights.size() == 1 and flying != null and flying.z_index == Stack.TRAVEL_Z
			and (row.position + flying.position + flying.size * 0.5).is_equal_approx(Vector2(99, 348.25)),
			"same-publication equip departs from the old hand, never a parked discard"):
		return
	var flight: Tween = row._flights[0].move
	var handle := flying.get_instance_id()
	row.sync_view(ready, "full", false)
	if not _check(row._flights[0].move == flight and flying.get_instance_id() == handle,
			"a duplicate view cannot restart an equipment flight"):
		return
	flight.pause()
	flight.custom_step(0.405)
	if not _check((row.position + flying.position + flying.size * 0.5).is_equal_approx(origins[0]),
			"equipment arrives at the recipient before its fade"):
		return
	flight.custom_step(0.25)
	if not _check(row.get_child_count() == 0, "equipment has no lingering central copy"):
		return
	row.clear_display()
	row.set_seat_origins(origins)
	row.sync_view(_view(1, [attack], [22]), "full", false)
	var travel: Tween = row._entries[0].move
	travel.pause()
	travel.custom_step(row._entries[0].arrival + 0.01)
	var reclaimed := row.get_node("Played_3") as Button
	var at := reclaimed.position
	var take := _view(1, [attack], [])
	take.public_card_routes = {3: {"to": &"take", "seat": 1}}
	row.sync_view(take, "full", false)
	if not _check(row._entries.is_empty() and row._flights.size() == 1
			and reclaimed.position.is_equal_approx(at) and row.get_node("Played_3") == reclaimed,
			"public retrieval reuses the actual center face from its live position"):
		return
	var midpoint := row.position + reclaimed.position
	row.set_lane(Rect2(35, 53, 266, 148), 1.0, 0.85)
	if not _check(row._flights.size() == 1 and midpoint.is_equal_approx(row.position + reclaimed.position),
			"opening a different prompt does not move or cancel the flight"):
		return
	var different_seats := origins.duplicate()
	different_seats[1] += Vector2(20, 0)
	row.set_seat_origins(different_seats)
	if not _check(row.get_child_count() == 0, "resize that moves a destination discards the obsolete path"):
		return
	row.clear_display()
	row.set_seat_origins(origins)
	row.sync_view(_view(1, [attack], [22]), "full", false)
	var local_take := _view(1, [attack], [])
	local_take.public_card_routes = {3: {"to": &"take", "seat": 0}}
	var slot := Rect2(60, 280, 102, 136.5)
	row.sync_view(local_take, "full", false, {}, func(id: int) -> Rect2: return slot if id == 22 else Rect2())
	if not _check(row._flights.size() == 1 and row._flights[0].recipient == 0, "local gain receives only the known card ID"):
		return
	var hand_flight: Tween = row._flights[0].move
	var local_tile: Button = row.get_node("Played_3")
	var delta := (local_tile.position + row.position + local_tile.size * 0.5).distance_to(slot.get_center())
	hand_flight.pause()
	hand_flight.custom_step(delta / (0.85 * Stack.TAKE_STEP) * Stack.TAKE_TICK + 0.001)
	if not _check(row.get_node_or_null("Played_3") == null, "local hand takes over immediately at the end of its flight"):
		return
	row.clear_display()
	row.set_seat_origins(origins)
	row.sync_view(ready, "full", false, {22: Rect2(48, 280, 102, 136.5)})
	row.suspend_motion()
	if not _check(row.get_child_count() == 0, "a modal purges a travel-only face"):
		return
	var reappeared := _event(7, 22, "sha")
	reappeared.turn = 2
	var reveal := _view(2, [reappeared], [22])
	reveal.fast = true
	row.sync_view(reveal, "full", false)
	if not _check(row.get_child_count() == 1 and row.get_node_or_null("Played_7") != null
			and row._entries[0].move == null and row._entries[0].exit == null,
			"reused physical ID enters once at its new public sequence; fast path snaps"):
		return
	var long: Array[Dictionary] = []
	for i in range(8, 28):
		var ev := _event(i, i + 30, "sha")
		ev.turn = 2
		long.append(ev)
	row.sync_view(_view(2, long, []), "off", false)
	if not _check(row.get_child_count() == Stack.MAX_CARDS, "table has a bound on presentation-only nodes"):
		return
	row.set_lane(Rect2(42, 70, 103, 39), 1.0, 0.85)
	if not _check(row.get_children().filter(func(n: Control) -> bool: return n.visible).size() == 4,
			"narrow area retains four most recent public faces without blocking prompts"):
		return
	row.clear_display()
	if not _check(row.get_child_count() == 0, "new match can discard the previous display and watermark"):
		return
	row.queue_free()
	await process_frame
	print("ORIGINAL_PC_STACK PASS %d assertions" % _checks)
	quit()


func _view(turn: int, events: Array, shown: Array) -> Dictionary:
	return {"turn": turn, "events": events, "public_ordering_ids": shown, "players": ROSTER,
		"fast": false, "replay": false}


func _event(seq: int, id: int, key: String) -> Dictionary:
	return {"seq": seq, "turn": 1, "actor": 0, "target": 1, "kind": "use", "card": key,
		"shown": {"id": id, "type": key, "suit": "diamond", "rank": 7}}


func _check(condition: bool, note: String) -> bool:
	_checks += 1
	if not condition:
		push_error("ORIGINAL_PC_STACK FAIL: " + note)
		quit(1)
	return condition
