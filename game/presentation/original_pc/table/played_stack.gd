extends Control
## Render only already-public physical cards. Neither tween completion nor the
## arrival/presentation ledger participates in a ChoiceRequest or replay state.

const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const BattleCues := preload("res://presentation/public_battle_cues.gd")
const C := preload("res://content/identity_catalog.gd")
const Country := preload("res://content/country_catalog.gd")
const MarkArt := preload("res://presentation/original_pc/country/country_mark_art.gd")
const FONT := preload("res://assets/local/original_pc/player/wenq.ttf")
const CAPTION := preload("res://assets/local/original_pc/played/caption.png")
const VIRTUAL_PATH := "res://assets/local/original_pc/response/virtual-mark.png"
const KEEP := 2.0
const DIM_TIME := 0.01
const DIM_LEVEL := 170.0 / 255.0
const DIM_HOLD := 1.0
const LEAVE := 0.2
# UIStackCardTable:17–19: reflow, enter stack, equip flight.
const REFLOW := 0.2
const ARRIVE := 0.4
const EQUIP_MOVE := 0.4
# UIStackCardTable:24–27,173–193: two full faces trail the main face.
const TRAIL_GAP := 20.0
const TRAIL_STEP := 30.0
const TRAIL_TICK := 0.03
const TRAIL_MAX_BATCH := 4
const TRAIL_LAYER_COUNT := 2
const LOCAL_STAR_LEVEL := 5 # Offline roster is fully unlocked.
const TRAIL_MIN_STAR := 3
const TAKE_STEP := 30.0
const TAKE_TICK := 0.03
const TAKE_HOLD := 0.4
const TAKE_FADE := 0.5
const SIZE_SCALE := 0.85
const GAP := -5.0
const MIN_FACE_PX := 21.0
const REVEAL_FACE_PX := 49.0
const COMPACT_LIMIT := 4
const MAX_CARDS := 12
const TRAVEL_Z := 2 # Above hand/seat art, below the original-PC overlays.
const VISIBLE_EVENTS := [&"use", &"respond", &"judge", &"discard", &"fire_show"]
const VERBS := {&"use": "使用", &"respond": "打出", &"judge": "判定", &"discard": "弃置", &"fire_show": "展示",
	&"fanjian_show": "反间展示"}

class PlayedCard extends Tile:
	var _head := ""
	var _tail := ""
	var _virtual_mark: Texture2D
	var _special_mark: Texture2D

	func setup_mark(face: Texture2D, label: String) -> void:
		_special_mark = face
		_caption = label
		mouse_filter = MOUSE_FILTER_IGNORE
		set_interaction(false, false, false, true)

	func setup_virtual(kind: String, label: String, nature := "", illustration: Texture2D = null) -> void:
		# A presentation-only face: no fabricated suit or rank.
		_type = kind
		mouse_filter = MOUSE_FILTER_IGNORE
		_layers.clear()
		_build_face(int(SPELLS[kind]), C.definition(kind).get("kind", "basic"), "", 0, nature, illustration)
		_virtual_mark = load(VIRTUAL_PATH)
		_caption = label
		set_interaction(false, false, false, true)

	func _draw() -> void:
		if _special_mark != null:
			var extent := _special_mark.get_size()
			draw_texture_rect(_special_mark, Rect2((FACE - extent) * 0.5 * _unit, extent * _unit), false)
			return
		super._draw()
		if _virtual_mark != null:
			draw_texture_rect(_virtual_mark, Rect2(Vector2(7, 7) * _unit,
				_virtual_mark.get_size() * _unit), false)
		if _head.is_empty() or _unit * (get_viewport().get_stretch_transform()
				* get_global_transform()).get_scale().abs().y < 0.43:
			return
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _unit)
		var width := FACE.x - 12.0
		var lines := [_head] if _tail.is_empty() else [_head, _tail]
		var plate_h := 20.0 * lines.size()
		var y := FACE.y - plate_h - 6.0
		draw_texture_rect(CAPTION, Rect2(6, y, width, plate_h), false)
		for line: String in lines:
			var points := 20
			var ink := Color("#f5ffdf")
			var text_width := FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points).x
			while text_width > width - 5.0 and points > 14:
				points -= 1
				text_width = FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points).x
			if text_width > width - 5.0:
				var clipped := line
				while not clipped.is_empty() and FONT.get_string_size(
						clipped + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > width - 5.0:
					clipped = clipped.left(clipped.length() - 1)
				line = clipped + "…"
				text_width = FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
			var at := Vector2((FACE.x - text_width) * 0.5, y + FONT.get_ascent(points) + 1)
			draw_string_outline(FONT, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 3, Color("#432f1b"))
			draw_string(FONT, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, points, ink)
			y += 20.0
		draw_set_transform(Vector2.ZERO)


class Afterimage extends Tile:
	var travel: Tween

	# Static copy of the public paint layers; do not subscribe to input or
	# start a second card-style rig/skill effect on a disposable sprite.
	func _ready() -> void:
		pass


class Entry:
	var seq: int
	var id: int
	var turn: int
	var actor: int
	var frame_id := -1
	var sha_targets: Array = []
	var kind: StringName
	var tile: PlayedCard
	var start := Vector2.INF
	var start_size := Vector2.ZERO
	var at := Vector2.INF
	var move: Tween
	var exit: Tween
	var retiring := false
	var arrival := 0.0
	var recipient := -1
	var phantom := false
	var trails: Array[Afterimage] = []


var _entries: Array[Entry] = []
var _active_ids := {}
var _held_reveal := -1
var _tail := -1
var _turn := -1
var _viewer := 0
var _pixels := 1.0
var _fit_unit := 0.0
var _motion := "full"
var _static_view := false
var _allow_motion := false
var _seat_origins := {}
var _flights: Array[Entry] = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	# The lane bounds constrain resting cards, not the real path from a
	# hand/seat to the lane or the onward flight to a receiving seat.
	clip_contents = false


func settlement_motion_pending() -> bool:
	return public_arrival_pending() or (_allow_motion and not _static_view and not _flights.is_empty())


func public_arrival_pending(through_seq := -1) -> bool:
	if not _allow_motion or _static_view:
		return false
	for rows in [_entries, _flights]:
		for row: Entry in rows:
			if through_seq >= 0 and row.seq > through_seq:
				continue
			if row.arrival > 0.0 and row.move != null and row.move.is_running() \
					and row.move.get_total_elapsed_time() < row.arrival:
				return true
	return false


func clear_display() -> void:
	for row in _entries:
		_detach(row)
	_entries.clear()
	_end_flights()
	_active_ids.clear()
	_held_reveal = -1
	_seat_origins = {}
	_tail = -1
	_turn = -1
	_allow_motion = false


# A public *face* can be a virtual Kill/Slash with no physical hand tile.
# Only use the already-revealed material; never consult the actor's hidden hand.
static func shown_material_id(event:Dictionary)->int:
	var pair:Array=event.get("materials",[])
	if pair.size()==2 and pair[0] is Dictionary:return int(pair[0].get("id",-1))
	var single=event.get("shown")
	return int(single.get("id",-1)) if single is Dictionary else -1

static func public_face(event: Dictionary, seats: int) -> bool:
	if BattleCues.is_wuyi_virtual(event, seats):
		return true
	var shown = event.get("shown")
	if event.get("kind") == "use" and (event.get("skill_form") == "rende" and event.get("card") in ["sha", "jiu", "tao"]
			or event.get("skill_form") == "dushi" and event.get("card") in ["sha", "huogong"]):
		return int(event.actor) in range(seats)
	if event.get("kind") in ["use", "respond"] and event.get("virtual", false) and int(event.actor) in range(seats):
		var mats: Array = event.get("materials", [])
		if mats.size() == 2 and Tile.SPELLS.has(event.get("card")) and mats.all(_is_public_material):
			return true
		if event.get("card") == "sha" and event.get("skill_form") == "shensu":
			return true
	var native_fanjian: bool = event.get("skill") in ["jie_fanjian", "mou_fanjian"] and event.get("kind") in ["skill_given", "fanjian_show"]
	return (StringName(event.get("kind", "")) in VISIBLE_EVENTS or native_fanjian) and shown is Dictionary and not shown.is_empty() \
		and int(event.get("actor", -1)) >= 0 and int(event.get("actor", -1)) < seats \
		and int(shown.get("id", -1)) >= 0 and int(shown.get("rank", 0)) in range(1, 14) \
		and C.SUITS.has(shown.get("suit")) and not C.definition(shown.get("type", "")).is_empty()


static func _is_public_material(value: Variant) -> bool:
	return value is Dictionary and int(value.get("id", -1)) >= 0 \
		and int(value.get("rank", 0)) in range(1, 14) and C.SUITS.has(value.get("suit")) \
		and not C.definition(value.get("type", "")).is_empty()


func set_seat_origins(origins: Dictionary) -> void:
	if origins == _seat_origins:
		return
	for i in range(_flights.size() - 1, -1, -1):
		var recipient := _flights[i].recipient
		var at: Vector2 = origins.get(recipient, Vector2.INF)
		if not at.is_equal_approx(_seat_origins[recipient]):
			_detach(_flights.pop_at(i))
	for row in _entries:
		var at: Vector2 = origins.get(row.actor, Vector2.INF)
		if not at.is_equal_approx(_seat_origins.get(row.actor, Vector2.INF)):
			_clear_trails(row)
	_seat_origins = origins.duplicate()


func sync_view(view: Dictionary, motion: String, obscured: bool, local_cards := {},
		local_receiver := Callable(), bagua_faces := {}, separate_judgments := {}, zone_receiver := Callable()) -> void:
	var turn := int(view.turn)
	var viewer := int(view.get("viewer", 0))
	if viewer != _viewer:
		_end_flights()
		for row in _entries:
			_clear_trails(row)
		_viewer = viewer
	_allow_motion = not bool(view.fast) and (not bool(view.replay) or bool(view.playing)) and not obscured
	_static_view = not _allow_motion or motion != "full"
	_turn = turn
	if _static_view:
		_end_flights()
		for row in _entries:
			_clear_trails(row)
	var keep_ids := {}
	for id: int in view.get("public_ordering_ids", []):
		keep_ids[id] = true
	if keep_ids != _active_ids:
		_active_ids = keep_ids
	# Pin the **public view**, not the card material's physical location.
	_held_reveal = int(view.get("fire_reveal", {}).get("seq", -1))

	var incoming: Array[Entry] = []
	var changed := false
	var events: Array = view.events
	for index in events.size():
		var event: Dictionary = events[index]
		var seq := int(event.seq)
		if seq <= _tail:
			continue
		_tail = seq
		if event.kind == "target_redirect":
			_retarget(event, view.players)
			continue
		if (event.get("skill") == "jie_fanjian" and event.kind in ["skill_given", "hand_reveal"]) \
				or (event.get("skill") == "mou_fanjian" and event.kind == "skill_given"):
			if not _static_view or int(event.turn) == turn:
				# onShowCard uses the original public stack, never another player's hidden hand.
				var faces: Array = event.faces if event.kind == "hand_reveal" else [event.shown]
				for face: Dictionary in faces:
					var show := {"seq": seq, "turn": event.turn, "actor": event.actor,
						"kind": "fanjian_show", "skill": event.skill, "shown": face}
					if public_face(show, view.players.size()):
						var entry := _create_entry(show, view.players, local_cards, false)
						_entries.append(entry)
						incoming.append(entry)
						changed = true
			continue
		# During paused/fast/suppressed playback show a deterministic row
		# for the current turn, not a timer left over from the preceding step.
		var bagua_shan: bool = bagua_faces.has(seq)
		# Bagua uses the separate judge dialog, never a second central copy
		# of the revealed physical judgment card.
		var special_mark: bool = (Country.is_standard(view.get("country_ruleset", ""))
			and MarkArt.event_matches(event, view.players.size(), -1))
		if separate_judgments.has(seq) or not (special_mark or public_face(event, view.players.size()) or bagua_shan):
			continue
		if _static_view and int(event.turn) != turn:
			continue
		var next := _create_mark_entry(event) if special_mark else _create_entry(event, view.players, local_cards, bagua_shan,
			String(view.get("card_cast_faces", {}).get(seq, event.get("skill_form", ""))))
		if next == null:
			continue
		var shown: Dictionary = event.get("shown", {})
		next.phantom = (LOCAL_STAR_LEVEL >= TRAIL_MIN_STAR
			and next.id >= 0 and not bagua_shan and not event.get("virtual", false)
			and not shown.is_empty() and shown.get("type") == event.get("card", shown.get("type"))
			and (next.kind in [&"use", &"respond"] or (next.kind == &"discard"
				and _small_discard_run(events, index))))
		changed = true
		_entries.append(next)
		incoming.append(next)
	_motion = motion
	var removed := _sync_lifetimes(view.get("public_card_routes", {}), local_receiver, zone_receiver)
	var trimmed := _trim()
	if removed or trimmed or changed:
		_arrange(incoming, false)


static func _small_discard_run(events: Array, index: int) -> bool:
	# The local feed publishes per-card discards, not the PC's cardCnt
	# move packet. Only merge the contiguous public moves of that action.
	var event: Dictionary = events[index]
	var count := 1
	for step: int in [-1, 1]:
		var i := index + step
		while i >= 0 and i < events.size():
			var other: Dictionary = events[i]
			if other.kind != "discard" or other.actor != event.actor or other.turn != event.turn \
					or other.get("reason") != event.get("reason") or other.get("frame") != event.get("frame"):
				break
			count += 1
			if count > TRAIL_MAX_BATCH:
				return false
			i += step
	return true


func resume_view(view: Dictionary, motion: String) -> void:
	# Re-evaluate timing when leaving settings without publishing another
	# rule step. The sequence watermark makes this a layout-only refresh.
	sync_view(view, motion, false)


func _retarget(event: Dictionary, roster: Array) -> void:
	for row in _entries:
		if row.frame_id != int(event.frame) or row.sha_targets.is_empty():
			continue
		var i := row.sha_targets.find(int(event.actor))
		if i < 0:
			return
		row.sha_targets[i] = int(event.target)
		var name_at := C.player_name(roster[int(event.target)])
		row.tile._tail = "转向 " + name_at if row.sha_targets.size() == 1 else "流离 · 目标已转移"
		row.tile.accessibility_description = row.tile._head + " · " + row.tile._tail
		row.tile.queue_redraw()
		return


func _create_mark_entry(event: Dictionary) -> Entry:
	# PlayerView:910–911 enters the *discard* stack; no fake physical
	# material ID, suit/rank, actor-name overlay or second central card.
	var key := StringName(event.mark)
	var art := MarkArt.card(key)
	if art == null:
		return null
	var row := Entry.new()
	row.seq = int(event.seq)
	row.id = -row.seq
	row.turn = int(event.turn)
	row.actor = int(event.actor)
	row.kind = &"gz_mark"
	row.start = _seat_origins.get(row.actor, Vector2.INF)
	var tile := PlayedCard.new()
	tile.name = ("Revealed_%d_%d" % [row.seq, row.id]) if row.kind == &"fanjian_show" else "Played_%d" % row.seq
	tile.setup_mark(art, String(MarkArt.INFO[key][1]))
	tile.hide()
	add_child(tile)
	row.tile = tile
	return row


func _create_entry(event: Dictionary, roster: Array, local_cards: Dictionary, bagua_shan: bool, appearance_form := "") -> Entry:
	var shown: Dictionary = event.get("shown", {})
	var type := String(event.get("card", shown.get("type", "")))
	if C.definition(type).is_empty():
		return null
	var row := Entry.new()
	row.seq = int(event.seq)
	var pair: Array = event.get("materials", [])
	var material_id:=shown_material_id(event)
	row.id=material_id if material_id>=0 else -row.seq
	row.turn = int(event.turn)
	row.actor = int(event.actor)
	row.kind = StringName(event.kind)
	if row.kind == &"use" and type == "sha":
		row.frame_id = int(event.get("frame", -1))
		row.sha_targets = event.get("targets", [int(event.target)]).duplicate()
	# One presentation per currently shown material. Sequence identity avoids
	# reusing a stale phase or selection if the same physical card returns later.
	for i in range(_entries.size() - 1, -1, -1):
		if _entries[i].id == row.id:
			_detach(_entries.pop_at(i))
	for i in range(_flights.size() - 1, -1, -1):
		if _flights[i].id == row.id:
			_detach(_flights.pop_at(i))
	var tile := PlayedCard.new()
	if bagua_shan:
		tile.setup_virtual("shan", "闪（八卦阵视为打出）")
	elif pair.size() == 2:
		var nature := String(event.get("nature", ""))
		var label := C.card_name(type, nature)
		# The two physical materials are public after commitment, but are
		# neither the printed face nor a synthesized suit/rank for the cast.
		if appearance_form == "zhangba":
			label += "（丈八蛇矛）"
		elif appearance_form in ["shen_longhun", "shen_longhun_fire"]:
			label += "（龙魂）"
		tile.setup_virtual(type, label, nature)
	elif event.get("skill_form") == "shensu":
		tile.setup_virtual("sha", "杀（神速）")
	elif BattleCues.is_wuyi_virtual(event, roster.size()):
		var nature := String(event.get("nature", ""))
		# PlayerView:913–922 constructs a public VirtualType_Skill face.
		# A copied skill can display that face, but only native 925 has the alternate art.
		var art := Tile.wuyi_illustration(int(Tile.SPELLS[type]), nature) if BattleCues.is_wuyi_cast(event, roster) else null
		tile.setup_virtual(type, "%s（武翊）" % C.card_name(type, nature), nature, art)
	elif event.get("skill_form") in ["rende", "dushi"]:
		var flavor := String(event.get("nature", ""))
		var key := "度势" if event.skill_form == "dushi" else "仁德"
		tile.setup_virtual(type, "%s（%s）" % [C.card_name(type, flavor), key], flavor)
	else:
		var material: Dictionary = shown.duplicate()
		material.type = type
		var is_transform := bool(event.get("virtual", false))
		var actual_nature: String = event.get("nature", "") if event.kind in [&"use", &"respond"] else shown.get("nature", "")
		material.erase("nature")
		if not actual_nature.is_empty():
			material.nature = actual_nature
		tile.setup(material, false, false, false, true)
		if is_transform and shown.has("nature"):
			tile._virtual_mark = load(VIRTUAL_PATH)
	tile.name = "Played_%d" % row.seq
	var verb: String = "重铸" if event.get("reason") == "recast" else VERBS[StringName(event.kind)]
	tile._head = C.player_name(roster[row.actor]) + " " + verb
	var target := int(event.get("target", -1))
	if event.kind == &"use" and type == "sha" and event.get("targets", []).size() > 1:
		tile._tail = "对 %d 名角色" % event.targets.size()
	elif event.kind in [&"use", &"respond"] and target >= 0 and target < roster.size() and target != row.actor:
		var label := C.player_name(roster[target])
		if label.is_empty() and event.get("skill_form") == "shensu":
			label = "%d号位" % (target + 1)
		tile._tail = "对 " + label
	elif event.kind == &"use" and type == "tiesuo" and event.targets.size() == 1:
		tile._tail = "对 " + C.player_name(roster[int(event.targets[0])])
	if not bagua_shan and not shown.is_empty() and pair.is_empty() and event.get("virtual", false) and (shown.type != type or tile._virtual_mark != null):
		tile.accessibility_name += "（转化牌）"
	tile.visible = false
	add_child(tile)
	row.tile = tile
	row.start = _seat_origins.get(row.actor, Vector2.INF)
	var viewer_card: Rect2 = local_cards.get(row.id, Rect2()) if row.actor == _viewer and row.kind != &"judge" else Rect2()
	if viewer_card.has_area():
		# Only the public physical face traced from this player's own
		# actual hand inherits the selected local style.
		tile.match_hand_style = material_id >= 0 and not event.get("virtual",false) and not bagua_shan
		row.start = viewer_card.get_center()
		row.start_size = viewer_card.size
	return row


func set_motion(value: String) -> void:
	if _motion == value:
		return
	_motion = value
	_static_view = value != "full" or not _allow_motion
	if _static_view:
		_end_flights()
	_sync_lifetimes()
	_arrange([], true)


func suspend_motion() -> void:
	_allow_motion = false
	_static_view = true
	_end_flights()
	_sync_lifetimes()
	_arrange([], true)


func has_readable_lane() -> bool:
	return _lane_unit() * _pixels * Tile.FACE.y >= MIN_FACE_PX


func _sync_lifetimes(routes: Dictionary = {}, local_receiver := Callable(), zone_receiver := Callable()) -> bool:
	var removed := false
	for i in range(_entries.size() - 1, -1, -1):
		var row := _entries[i]
		var route: Dictionary = routes.get(row.seq, {})
		var destination := StringName(route.get("to", &""))
		if _pinned(row):
			_cancel_exit(row)
		elif destination in [&"equip", &"take", &"judge"]:
			_entries.remove_at(i)
			# Keep the same already revealed tile. A retained entry leaves
			# the row immediately; a same-publication equip starts directly
			# from the hand instead of detouring through the center.
			var seat := int(route.seat)
			if _static_view or not _seat_origins.has(seat) or not has_readable_lane():
				_detach(row)
			else:
				var hand := Rect2()
				if seat == _viewer and destination == &"take" and local_receiver.is_valid():
					hand = local_receiver.call(row.id)
				elif destination != &"take" and zone_receiver.is_valid():
					hand = zone_receiver.call(destination, seat, row.id)
				_begin_flight(row, destination, seat, hand)
			removed = true
		elif _static_view:
			if row.turn != _turn:
				_detach(_entries.pop_at(i))
				removed = true
			else:
				_cancel_exit(row)
		elif not row.retiring:
			_begin_leave(row, row.kind == &"discard" or row.id < 0)
	return removed


func _pinned(row: Entry) -> bool:
	return _active_ids.has(row.id) or row.seq == _held_reveal


func _cancel_exit(row: Entry) -> void:
	if row.exit != null:
		row.exit.kill()
		row.exit = null
	row.retiring = false
	row.tile.modulate.a = 1.0


func _begin_leave(row: Entry, fresh_discard: bool) -> void:
	row.retiring = true
	_schedule_leave(row, KEEP if fresh_discard else (ARRIVE if row.at == Vector2.INF else 0.0))


func _schedule_leave(row: Entry, delay: float) -> void:
	if row.exit != null:
		row.exit.kill()
	var t := row.tile.create_tween()
	row.exit = t
	if delay > 0.0:
		t.tween_interval(delay)
	t.tween_property(row.tile, ^"modulate:a", DIM_LEVEL, DIM_TIME)
	t.tween_interval(DIM_HOLD)
	t.tween_property(row.tile, ^"modulate:a", 0.0, LEAVE)
	t.tween_callback(_finish_leave.bind(row))


func _finish_leave(row: Entry) -> void:
	if not _entries.has(row) or not row.retiring:
		return
	row.exit = null
	_entries.erase(row)
	_detach(row)
	_arrange([], false)


func _begin_flight(row: Entry, destination: StringName, seat: int, hand: Rect2) -> void:
	_cancel_exit(row)
	_clear_trails(row)
	if row.move != null:
		row.move.kill()
		row.move = null
	var tile := row.tile
	var start := tile.position + tile.size * 0.5 if tile.visible else row.start - position
	var unit := tile._unit if tile.visible else _lane_unit()
	var initial_scale := tile.scale if tile.visible else (
		Vector2.ONE * (row.start_size.x / (Tile.FACE.x * unit)) if row.start_size.x > 0.0 else Vector2.ONE)
	var valid_origin := start.is_finite()
	if not valid_origin:
		start = size * 0.5
	tile.set_slot(start - Tile.FACE * unit * 0.5, Tile.FACE.x * unit, unit)
	tile.pivot_offset = tile.size * 0.5
	tile.scale = initial_scale
	tile.show()
	tile.z_index = TRAVEL_Z
	var parent_transform := get_global_transform()
	var goal: Vector2 = hand.get_center() if hand.has_area() else _seat_origins[seat]
	var final_scale := Vector2.ONE * (hand.size.x / tile.size.x) if hand.has_area() else Vector2.ONE
	var target := goal - position
	row.recipient = seat
	_flights.append(row)
	# Keep a flight in board coordinates. Later in the same view the new
	# prompt may move the lane; that must not cancel or redirect it.
	var global_goal := parent_transform * (target - tile.size * 0.5)
	var global_start := parent_transform * (start - tile.size * 0.5)
	var move_time := EQUIP_MOVE if destination != &"take" else clampf(
		start.distance_to(target) / (maxf(0.01, _fit_unit) * TAKE_STEP) * TAKE_TICK, 0.001, 0.85)
	row.arrival = move_time
	if destination == &"equip" and row.phantom and valid_origin and not start.is_equal_approx(target):
		# UIStackCardTable:1241–1297. Equip copies follow the same sine
		# travel and fade; taking a public card back into hand is separate.
		_start_trails(row, start, target, initial_scale, final_scale, true)
	var t := tile.create_tween()
	row.move = t
	t.tween_method(func(p: Vector2) -> void:
		tile.position = get_global_transform().affine_inverse() * p,
		global_start, global_goal, move_time).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_IN_OUT if destination == &"equip" else Tween.EASE_OUT)
	if initial_scale != final_scale:
		t.parallel().tween_property(tile, ^"scale", final_scale, move_time)
	# The real local hand already contains the acquired material, so an
	# inert copy ends at arrival rather than covering it during a hold.
	if destination == &"take" and seat != _viewer:
		t.tween_interval(TAKE_HOLD)
	if destination != &"take" or seat != _viewer:
		t.tween_property(tile, ^"modulate:a", 0.0, TAKE_FADE if destination == &"take" else LEAVE)
	t.tween_callback(_finish_flight.bind(row))


func _finish_flight(row: Entry) -> void:
	if _flights.has(row):
		_flights.erase(row)
		row.move = null
		_detach(row)


func _end_flights() -> void:
	for row in _flights:
		_detach(row)
	_flights.clear()


func _trim() -> bool:
	var trimmed := false
	while _entries.size() + _flights.size() > MAX_CARDS:
		trimmed = true
		var index := _entries.find_custom(func(e: Entry) -> bool: return not _pinned(e))
		if index >= 0:
			_detach(_entries.pop_at(index))
		elif not _flights.is_empty():
			_detach(_flights.pop_front())
		else:
			# Only the current rules' bounded card catalogue can reach this
			# cap; for pathological packs favor the most recent materials.
			_detach(_entries.pop_front())
	return trimmed


func _detach(row: Entry) -> void:
	_cancel_exit(row)
	_clear_trails(row)
	if row.move != null:
		row.move.kill()
		row.move = null
	remove_child(row.tile)
	row.tile.queue_free()
	row.tile = null


func _trail_time(distance: float) -> float:
	return maxf(0.001, distance / (_fit_unit * TRAIL_STEP) * TRAIL_TICK)


func _start_trails(row: Entry, from: Vector2, to: Vector2, begin_scale: Vector2,
		final_scale: Vector2, equip: bool) -> void:
	var source := row.tile
	var offset := (from - to).normalized() * (TRAIL_GAP * _fit_unit)
	var distance := from.distance_to(to)
	var half := source.size * 0.5
	var lane_transform := get_global_transform()
	var goal := lane_transform * (to - half)
	for i in range(TRAIL_LAYER_COUNT, 0, -1):
		var ghost := Afterimage.new()
		ghost.name = "CardAfterimage_%d_%d" % [row.seq, i]
		ghost._layers.assign(source._layers)
		ghost._type = source._type
		ghost._printed_label = source._printed_label
		ghost.match_hand_style = source.match_hand_style
		ghost.set_interaction(false, false, false, true)
		ghost.mouse_filter = MOUSE_FILTER_IGNORE
		ghost.focus_mode = FOCUS_NONE
		var start := from + offset * i - half
		ghost.set_slot(start, source.size.x, source._unit)
		ghost.scale = begin_scale
		ghost.pivot_offset = half
		ghost.modulate.a = 1.0 if equip else float(i) / (TRAIL_LAYER_COUNT + 1)
		ghost.z_index = TRAVEL_Z
		add_child(ghost)
		move_child(ghost, source.get_index())
		row.trails.append(ghost)
		var tween := ghost.create_tween()
		ghost.travel = tween
		var seconds := EQUIP_MOVE if equip else _trail_time(distance + offset.length() * i)
		var direction := Tween.TRANS_SINE if equip else Tween.TRANS_LINEAR
		tween.tween_method(func(p: Vector2) -> void:
			ghost.position = get_global_transform().affine_inverse() * p,
			lane_transform * start, goal, seconds).set_trans(direction).set_ease(Tween.EASE_IN_OUT)
		if begin_scale != final_scale:
			tween.parallel().tween_property(ghost, ^"scale", final_scale, seconds)
		if equip:
			tween.tween_property(ghost, ^"modulate:a", 0.0, LEAVE)
		tween.tween_callback(_finish_trail.bind(row, ghost))


func _finish_trail(row: Entry, ghost: Afterimage) -> void:
	row.trails.erase(ghost)
	remove_child(ghost)
	ghost.queue_free()


func _clear_trails(row: Entry) -> void:
	for ghost in row.trails:
		ghost.travel.kill()
		remove_child(ghost)
		ghost.queue_free()
	row.trails.clear()


func _exit_tree() -> void:
	clear_display()


## Bounds are parent-local and computed from the real seats, buttons and text.
func set_lane(bounds: Rect2, pixels_per_unit: float, art_unit: float) -> void:
	if get_rect().is_equal_approx(bounds) and is_equal_approx(_pixels, pixels_per_unit) \
			and is_equal_approx(_fit_unit, art_unit):
		return
	var geometry_changed := not is_equal_approx(_pixels, pixels_per_unit) or not is_equal_approx(_fit_unit, art_unit)
	var offset := position - bounds.position
	position = bounds.position
	size = bounds.size
	_pixels = pixels_per_unit
	_fit_unit = art_unit
	if geometry_changed or not has_readable_lane():
		for row in _entries:
			_clear_trails(row)
		_end_flights()
	else:
		# During the hold and fade there is no position tweener to do this.
		if offset != Vector2.ZERO:
			for row in _flights:
				row.tile.position += offset
			for row in _entries:
				if row.tile.visible:
					row.tile.position += offset
					row.at += offset
	_arrange([], geometry_changed or _static_view, offset != Vector2.ZERO)


func _lane_unit() -> float:
	if _compact_reveal():
		return minf(size.y / Tile.FACE.y, minf(REVEAL_FACE_PX / (Tile.FACE.y * _pixels),
			size.x / (2.0 * Tile.FACE.x)))
	return minf(_fit_unit * SIZE_SCALE, minf(size.x / Tile.FACE.x, size.y / Tile.FACE.y))


func _compact_reveal() -> bool:
	return _held_reveal >= 0 and size.x * _pixels < 320.0


func _arrange(new_rows: Array[Entry], snap: bool, shifted := false) -> void:
	var n := _entries.size()
	if n == 0:
		return
	var unit := _lane_unit()
	if not has_readable_lane():
		for row in _entries:
			_clear_trails(row)
			if row.move != null:
				row.move.kill()
				row.move = null
			row.tile.scale = Vector2.ONE
			row.at = Vector2.INF
			row.arrival = 0.0
			row.tile.hide()
		return
	# In the compact Fire Attack payment window keep the use and the
	# exposed hand card legible. Retiring history remains in the log and
	# does not compete with the two cards needed for the current decision.
	var faceoff := _compact_reveal()
	var cell := Tile.FACE * unit
	var shown := _entries
	if faceoff or (size.x * _pixels < 160.0 and n > COMPACT_LIMIT):
		# Keep unresolved cards and the latest events legible in the central
		# lane. Earlier public cards are still in the existing record.
		shown = []
		for row in _entries:
			if _pinned(row):
				shown.append(row)
		if not faceoff:
			for i in range(n - 1, -1, -1):
				if shown.size() >= COMPACT_LIMIT:
					break
				if not shown.has(_entries[i]):
					shown.append(_entries[i])
		shown.sort_custom(func(a: Entry, b: Entry) -> bool: return a.seq < b.seq)
		for row in _entries:
			if not shown.has(row):
				_clear_trails(row)
				if row.move != null:
					row.move.kill()
					row.move = null
				row.tile.scale = Vector2.ONE
				row.tile.hide()
		n = shown.size()
		if n == 0:
			return
	var step := minf((Tile.FACE.x + GAP) * unit, (size.x - cell.x) / maxf(1, n - 1))
	var first := (size - Vector2(cell.x + (n - 1) * step, cell.y)) * 0.5
	for i in n:
		var row := shown[i]
		var at := first + Vector2(i * step, 0)
		# Re-publishing the same view or toggling focus must not restart movement.
		var moving := row.move != null and row.move.is_valid()
		if (row.tile.visible and not snap and (not shifted or not moving)
				and row.at.is_equal_approx(at) and is_equal_approx(unit, row.tile._unit)):
			continue
		_clear_trails(row)
		var remaining := 0.0
		var old_scale := row.tile.scale
		if row.move != null:
			if moving:
				remaining = maxf(0.0, row.arrival - row.move.get_total_elapsed_time())
			row.move.kill()
			row.move = null
		row.arrival = 0.0
		row.tile.scale = Vector2.ONE
		row.tile.z_index = 0
		var old_at := row.tile.position
		if not row.tile.visible or row.at == Vector2.INF:
			if new_rows.has(row) and row.start.is_finite():
				old_at = row.start - position - cell * 0.5
			else:
				old_at = at
		row.at = at
		row.tile.set_slot(at, cell.x, unit)
		row.tile.position = at
		row.tile.show()
		if not (snap or _static_view) and (remaining > 0.0 or not old_at.is_equal_approx(at)):
			row.tile.position = old_at
			row.move = row.tile.create_tween()
			var first_arrival := new_rows.has(row)
			var distance := old_at.distance_to(at)
			var trails := first_arrival and row.phantom and row.start.is_finite() and not is_zero_approx(distance)
			row.arrival = (_trail_time(distance) if trails else ARRIVE) if first_arrival else remaining
			var seconds := row.arrival if row.arrival > 0.0 else REFLOW
			if trails and row.retiring and row.kind != &"discard":
				# A single publication can include both use and discard.
				_schedule_leave(row, seconds)
			row.move.tween_property(row.tile, ^"position", at, seconds)
			if first_arrival and row.start_size.is_finite() and row.start_size.x > 0.0:
				old_scale = Vector2.ONE * (row.start_size.x / cell.x)
			row.tile.pivot_offset = cell * 0.5
			if row.arrival > 0.0 and old_scale != Vector2.ONE:
				row.tile.scale = old_scale
				row.move.parallel().tween_property(row.tile, ^"scale", Vector2.ONE, seconds)
			if row.arrival > 0.0:
				row.tile.z_index = TRAVEL_Z
				row.move.tween_callback(row.tile.set.bind(&"z_index", 0))
			if trails:
				_start_trails(row, old_at + cell * 0.5, at + cell * 0.5, old_scale, Vector2.ONE, false)
