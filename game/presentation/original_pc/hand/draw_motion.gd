extends Node2D
## MoveCardLogic:619–655,784–794,2689–2764,2867–2943.
## Hidden moves never pass a remote hand face. Public moves may paint only
## the face supplied by the public event (for example, Borrowed Sword).

const Art := preload("res://presentation/original_pc/hand/hand_art.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const CARD_SCALE := 0.85
const REMOTE_OFFSET := 50.0
const REMOTE_PITCH := 20.0
const REMOTE_NOMINAL_WIDTH := 100.0
const REMOTE_SPEED := 1000.0
const REMOTE_HOLD := 0.4
const REMOTE_FADE := 0.5
const LOCAL_TIME := 0.15 # SelfCardsArea:21, 870–874.

var _runs: Dictionary[Node2D, Tween] = {}
var _local: Node2D
var _muted_faces: Dictionary[Tile, float] = {}
var _local_routes: Dictionary[Node2D, Array] = {}
var _arrivals: Dictionary[Node2D, float] = {}


static func ordinary_draws(events: Array[Dictionary]) -> Array[Dictionary]:
	# Nothing in a bare "draw" event distinguishes initial deal, a skill gain
	# or an ordinary draw phase. Only accept the contiguous plain phase route;
	# interrupted/special draw phases may deliberately remain unanimated.
	var result: Array[Dictionary] = []
	if events.any(func(e: Dictionary) -> bool: return e.get("kind") == "match_start"):
		return result
	for i in range(events.size() - 2):
		var start := events[i]
		if start.get("kind") != "phase" or start.get("phase") != "draw" or start.has("frame"):
			continue
		var actor := int(start.get("actor", -1))
		var at := i + 1
		while at < events.size() and events[at].get("kind") == "shuffle":
			at += 1
		if at + 1 >= events.size():
			continue
		var draw := events[at]
		var end := events[at + 1]
		if (actor < 0 or draw.get("kind") != "draw" or int(draw.get("actor", -1)) != actor
				or int(draw.get("amount", 0)) <= 0 or draw.has("frame")
				or end.get("kind") != "phase" or String(end.get("phase", "")) not in ["play", "discard"]
				or int(end.get("actor", -1)) != actor or end.has("frame")):
			continue
		var seq := int(draw.get("seq", -1))
		if seq <= 0 or seq != int(start.get("seq", -1)) + (at - i) or int(end.get("seq", -1)) != seq + 1:
			continue
		# Hands available before/after a publication cannot isolate individual
		# events in a mixed batch. Faces need completely structural neighbors.
		var clean := true
		for j in range(events.size()):
			if j < i or j > at + 1:
				var neighbor := events[j]
				if neighbor.has("frame") or neighbor.get("kind") not in ["phase", "shuffle"]:
					clean = false
					break
		result.append({"actor": actor, "amount": int(draw.amount), "seq": seq, "clean": clean})
	return result


static func hand_additions(before: Array, after: Array, amount: int) -> Array[Dictionary]:
	# Both arrays must be the same viewer's authorized physical hand. A move
	# out, replacement, virtual face, or off-count addition is not provenance.
	var known := {}
	for card: Dictionary in before:
		known[int(card.id)] = true
	var added: Array[Dictionary] = []
	for card: Dictionary in after:
		var id := int(card.id)
		if known.erase(id):
			continue
		if id < 0 or int(card.get("rank", 0)) < 1 or card.get("local_virtual_face", false):
			return []
		added.append(card)
	return added if known.is_empty() and added.size() == amount else []


func fly_backs(origin: Vector2, portrait: Vector2, count: int, unit: float, seq: int,
		transfer := false, leg := -1) -> void:
	var texture := Art.frame_texture(&"card0")
	if texture == null or count < 1 or unit <= 0.0:
		return
	var stage_name := ("HandTransferBack_%d" if transfer else "RemoteDraw_%d") % seq
	if leg >= 0:
		stage_name += "_%d" % leg
	var stage := _stage(stage_name)
	var offset := Vector2.ZERO if transfer else Vector2(REMOTE_OFFSET * unit, 0)
	stage.position = origin + offset
	var extent := (REMOTE_NOMINAL_WIDTH + (count - 1) * REMOTE_PITCH) * unit
	for i in range(count):
		var back := Sprite2D.new()
		back.texture = texture
		back.scale = Vector2.ONE * (CARD_SCALE * unit)
		back.position.x = i * REMOTE_PITCH * unit - extent * 0.5
		stage.add_child(back)
	var tween := _track(stage)
	# The PC duration is proportional to distance in 1334x750 layout units.
	var seconds := clampf(origin.distance_to(portrait) / (REMOTE_SPEED * unit), 0.001, 0.85)
	_arrivals[stage] = seconds
	tween.tween_property(stage, ^"position", portrait + offset, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_interval(REMOTE_HOLD)
	tween.tween_property(stage, ^"modulate:a", 0.0, REMOTE_FADE)
	tween.tween_callback(_finish.bind(stage))


func fly_faces(origin: Vector2, destinations: Array[Dictionary], unit: float, seq: int,
		transfer := false) -> void:
	if destinations.is_empty() or unit <= 0.0:
		return
	var stage := _stage(("OwnHandTransfer_%d" if transfer else "OwnDraw_%d") % seq)
	_local = stage
	_local_routes[stage] = []
	_arrivals[stage] = LOCAL_TIME
	var tween := _track(stage)
	tween.set_parallel(true)
	for entry: Dictionary in destinations:
		var goal: Rect2 = entry.rect
		var live: Tile = entry.tile
		var card: Dictionary = entry.card
		var extent := Tile.FACE * (CARD_SCALE * unit)
		var start: Rect2 = entry.get("start", Rect2(origin - extent * 0.5, extent))
		var actor := Node2D.new()
		actor.position = start.position
		actor.scale = start.size / Tile.FACE
		stage.add_child(actor)
		_mount_face(actor, card)
		# Apply opacity to the entire tile subtree (the styled base and
		# Spine are children). A self_modulate-only mask leaked a duplicate.
		if not _muted_faces.has(live):
			_muted_faces[live] = live.modulate.a
			_local_routes[stage].append(live)
			live.modulate.a = 0.0
		tween.tween_property(actor, ^"position", goal.position, LOCAL_TIME)
		tween.tween_property(actor, ^"scale", goal.size / Tile.FACE, LOCAL_TIME)
	tween.chain().tween_callback(_finish.bind(stage))


func fly_public_transfer(origin: Vector2, goal: Vector2, face: Dictionary, unit: float, seq: int) -> void:
	# MoveCardLogic:992–999, 2903–2939 shows the move packet's card data,
	# not the recipient's hand, then holds and fades at the receiving seat.
	var stage := _stage("PublicHandTransfer_%d" % seq)
	var extent := Tile.FACE * CARD_SCALE * unit
	stage.scale = Vector2.ONE * CARD_SCALE * unit
	stage.position = origin - extent * 0.5
	_mount_face(stage, face)
	var seconds := clampf(origin.distance_to(goal) / (REMOTE_SPEED * unit), 0.001, 0.85)
	_arrivals[stage] = seconds
	var tween := _track(stage)
	tween.tween_property(stage, ^"position", goal - extent * 0.5, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_interval(REMOTE_HOLD)
	tween.tween_property(stage, ^"modulate:a", 0.0, REMOTE_FADE)
	tween.tween_callback(_finish.bind(stage))


func fly_outgoing(cards: Array[Dictionary], goal: Vector2, unit: float, seq: int) -> void:
	if cards.is_empty() or unit <= 0.0:
		return
	var stage := _stage("OwnGive_%d" % seq)
	_local_routes[stage] = []
	var tween := _track(stage)
	tween.set_parallel(true)
	var duration := 0.0
	for i in cards.size():
		var old: Rect2 = cards[i].rect
		var sprite := Node2D.new()
		sprite.position = old.position
		sprite.scale = old.size / Tile.FACE
		stage.add_child(sprite)
		_mount_face(sprite, cards[i].card)
		var end := goal + Vector2((i - (cards.size() - 1) * 0.5) * REMOTE_PITCH * unit, 0)
		var seconds := clampf(old.get_center().distance_to(end) / (REMOTE_SPEED * unit), 0.15, 0.85)
		duration = maxf(seconds, duration)
		var span := Tile.FACE * CARD_SCALE * unit
		tween.tween_property(sprite, ^"position", end - span * 0.5, seconds)
		tween.tween_property(sprite, ^"scale", span / Tile.FACE, seconds)
	_arrivals[stage] = duration
	tween.chain().tween_property(stage, ^"modulate:a", 0.0, 0.18)
	tween.tween_callback(_finish.bind(stage))


func arrival_pending() -> bool:
	for stage: Node2D in _arrivals:
		var tween: Tween = _runs.get(stage)
		if tween != null and tween.is_running() and tween.get_total_elapsed_time() < _arrivals[stage]:
			return true
	return false


func _mount_face(parent: Node2D, card: Dictionary) -> void:
	var face := Tile.new()
	face.setup({"id": int(card.id), "type": String(card.type), "suit": String(card.suit),
		"rank": int(card.rank), "nature": String(card.get("nature", ""))}, false, false, false, true)
	face.focus_mode = Control.FOCUS_NONE
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(face)
	face.set_slot(Vector2.ZERO, Tile.FACE.x, 1.0)


func stop_local() -> void:
	for stage: Node2D in _local_routes.keys():
		_finish(stage)


func stop() -> void:
	for stage: Node2D in _runs.keys():
		_finish(stage)


func _stage(label: String) -> Node2D:
	var stage := Node2D.new()
	stage.name = label
	add_child(stage)
	return stage


func _track(stage: Node2D) -> Tween:
	var tween := create_tween()
	_runs[stage] = tween
	return tween


func _finish(stage: Node2D) -> void:
	for live: Tile in _local_routes.get(stage, []):
		if is_instance_valid(live) and is_zero_approx(live.modulate.a):
			live.modulate.a = _muted_faces.get(live, 1.0)
		_muted_faces.erase(live)
	_local_routes.erase(stage)
	_arrivals.erase(stage)
	if stage == _local:
		_local = null
	var tween: Tween = _runs.get(stage)
	if tween != null:
		_runs.erase(stage)
		tween.kill()
	stage.hide()
	stage.queue_free()
