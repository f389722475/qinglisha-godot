extends Node2D
## GameAnimEffect:4831–4851. Plays only the confirmed 1673 card cue supplied by Table.
## It has no match/rules input and never plays card or skill audio.

signal effect_started(effect: String, nature: String)

const Spine := preload("res://appearance/pc_spine36.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const DESIGN := Vector2(1334, 750)
const CARD_FX := {
	"sha": "sha/SS_szy_sha",
	"fire": "sha/SS_szy_huosha",
	"thunder": "sha/SS_szy_leisha",
	"shan": "shan/SS_szy_shan",
}

var _running: Array[Spine] = []
var _generation := 0
var _sequence := 0


func _ready() -> void:
	set_process(false)


func layout(board: Vector2) -> void:
	position = board * 0.5
	scale = Vector2.ONE * minf(board.x / DESIGN.x, board.y / DESIGN.y)


func play(effect: String, nature := "") -> bool:
	if not is_inside_tree() or effect not in ["sha", "shan"]:
		return false
	# As in 4835–4844: other Sha subtypes use the ordinary track; Shan has its own clip.
	var variant: String = nature if effect == "sha" and nature in ["fire", "thunder"] else effect
	var stem: String = Spine.WUYI_CARD_FX_ROOT + CARD_FX[variant]
	var paths := Spine.effect_paths(stem)
	if paths.is_empty():
		return false
	_sequence += 1
	Loads.live().prepare(paths, _mount.bind(_generation, _sequence, stem, paths.size(), effect, nature))
	return true


func _mount(resources: Dictionary, generation: int, sequence: int, stem: String, pages: int, effect: String, nature: String) -> void:
	if not is_inside_tree() or generation != _generation or resources.size() != pages:
		return
	var rig := Spine.new()
	rig.name = stem.get_file()
	rig.z_index = 10
	if not rig.open_effect(stem, "play") or not rig.supports_track_events():
		rig.free()
		return
	rig.set_meta(&"wuyi_dispatch_sequence", sequence)
	add_child(rig, true)
	# Same-z clips keep original notification order even when a later texture set loads first.
	var at := _running.size()
	while at > 0 and int(_running[at - 1].get_meta(&"wuyi_dispatch_sequence")) > sequence:
		at -= 1
	_running.insert(at, rig)
	move_child(rig, at)
	set_process(true)
	effect_started.emit(effect, nature)


func _process(delta: float) -> void:
	advance(delta)


func advance(seconds: float) -> void:
	if not is_finite(seconds) or seconds < 0.0:
		return
	for index in range(_running.size() - 1, -1, -1):
		var rig := _running[index]
		if not rig.advance(seconds) or rig.take_track_events().any(_completed):
			_remove_rig(rig)
			_running.remove_at(index)
	if _running.is_empty():
		set_process(false)


static func _completed(event: Array) -> bool:
	return event[0] == "complete"


func _remove_rig(rig: Spine) -> void:
	remove_child(rig)
	rig.queue_free()


func stop() -> void:
	_generation += 1
	for rig in _running:
		_remove_rig(rig)
	_running.clear()
	set_process(false)


func _exit_tree() -> void:
	# A late batch from this lifetime must not mount on a reattached instance.
	_generation += 1
	# Do not manually detach children while Godot is traversing the tree exit.
	for rig in _running:
		rig.hide()
		rig.queue_free()
	_running.clear()
	set_process(false)
