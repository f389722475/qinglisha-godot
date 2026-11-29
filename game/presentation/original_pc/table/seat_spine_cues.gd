extends Node2D
## Native GameAnimLogic:1727–1738, one-shot FX at the actor's image origin.
## Skill declarations only provide authored paths and accepted announcement
## indices. Animation playback, asset loads and cancellation share this service.
const Spine := preload("res://appearance/pc_spine36.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const SPELLS := {
	1440: [Spine.ZERONG_ROOT + "futu/SS_pjn_skill_zr", {1: "play1", 2: "play2", 3: "play3"}],
}

class Shot extends RefCounted:
	var rig: Spine
	var elapsed := 0.0
	var track := ""

var _origins: Dictionary = {}
var _shots: Dictionary[int, Shot] = {}


func _ready() -> void:
	set_process(false)


func layout(origins: Dictionary) -> void:
	_origins = origins
	for actor: int in _shots.keys():
		if not origins.has(actor):
			_stop_seat(actor)
		elif is_instance_valid(_shots[actor].rig):
			_shots[actor].rig.position = origins[actor]


func offer(events: Array[Dictionary]) -> void:
	for event: Dictionary in events:
		if event.kind != "skill" and not event.get("native_skill_cue", false): continue
		var spell: Array = SPELLS.get(int(event.get("native_spell_id", -1)), [])
		if spell.is_empty(): continue
		var take := String(spell[1].get(int(event.get("native_spell_index", 0)), ""))
		var actor := int(event.get("actor", -1))
		if not take.is_empty() and _origins.has(actor): _play(actor, String(spell[0]), take)


func _play(actor: int, stem: String, take: String) -> void:
	var paths := Spine.effect_paths(stem)
	if paths.is_empty(): return
	_stop_seat(actor)
	var shot := Shot.new()
	shot.track = take
	_shots[actor] = shot
	Loads.live().prepare(paths, _mount.bind(actor, shot, stem, paths.size()))


func _mount(resources: Dictionary, actor: int, shot: Shot, stem: String, pages: int) -> void:
	if _shots.get(actor) != shot or not is_inside_tree(): return
	if resources.size() != pages or not _origins.has(actor):
		_stop_seat(actor)
		return
	var live := Spine.new()
	live.name = "NativeSeatSpine_%d" % actor
	live.z_index = 1
	live.position = _origins[actor]
	add_child(live, true)
	if not live.open_effect(stem, shot.track):
		live.queue_free()
		_stop_seat(actor)
		return
	shot.rig = live
	set_process(true)


func _process(dt: float) -> void:
	var running := false
	for actor: int in _shots.keys():
		var shot := _shots[actor]
		if not is_instance_valid(shot.rig): continue
		shot.elapsed += dt
		if shot.elapsed >= shot.rig.duration or not shot.rig.advance(dt):
			_stop_seat(actor)
		else:
			running = true
	if not running: set_process(false)


func _stop_seat(actor: int) -> void:
	var shot: Shot = _shots.get(actor)
	if shot != null and is_instance_valid(shot.rig):
		shot.rig.hide()
		shot.rig.queue_free()
	_shots.erase(actor)


func stop() -> void:
	for actor: int in _shots.keys(): _stop_seat(actor)
	set_process(false)
