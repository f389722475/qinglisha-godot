extends Node2D
## Installed PC 914 presentation, driven by public match events only.
## BGM and skill voice have different channels; neither delays rules or input.

signal entry_started

const Spine := preload("res://appearance/pc_spine36.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const Roster := preload("res://content/pc_hero_batch01.gd")
const AUDIO := "original_pc/shi_zhouyu_fx/audio/"
const CLIPS := {
	&"entry": "entry/Ss_zy_ruchangzhanshi",
	&"water": "water/SS_szy_jn_shui",
	&"fire": "fire/SS_szy_jn_huo",
	&"blue": "blue/SS_jn_szyskillblue",
	&"red": "red/SS_jn_szyskillred",
}
const TRACKS := {1643: "play1", 1644: "play3", 1645: "play2"}

var _running: Array[Dictionary] = []
var _generation := 0
var _center := Vector2.ZERO
var _centers := {}
var _scale := 1.0


static func player_is_zhou(p: Dictionary) -> bool:
	return int(p.get("profile", {}).get("native_id", -1)) == 914


static func bgm_index(view: Dictionary) -> int:
	if view.get("native_hero_batch") != Roster.REVISION_B5_V1:
		return -1
	for p: Dictionary in view.get("players", []):
		if player_is_zhou(p):
			# Notifications 4/5/6 use the 0/1/2 recordings respectively.
			# Retain the chosen score after death until the match is left.
			return clampi(int(p.get("xiongzi_branch", 0)), 0, 2)
	return -1


func _ready() -> void:
	set_process(false)


func relayout(canvas_size: Vector2, centers: Dictionary) -> void:
	_center = canvas_size * 0.5
	_centers = centers
	_scale = minf(canvas_size.x / 1334.0, canvas_size.y / 750.0)
	for cue in _running:
		_place(cue.rig, int(cue.seat))


func offer(events: Array[Dictionary], view: Dictionary) -> void:
	if view.get("native_hero_batch") != Roster.REVISION_B5_V1:
		return
	var players: Array = view.players
	for e: Dictionary in events:
		if e.kind == "match_start" and not view.replay:
			if players.any(player_is_zhou):
				_request(&"entry", "play", -1)
			continue
		if e.kind != "skill":
			continue
		var actor := int(e.get("actor", -1))
		var spell := int(e.get("native_spell_id", -1))
		if actor < 0 or actor >= players.size() or not player_is_zhou(players[actor]):
			continue
		var branch := int(players[actor].get("xiongzi_branch", 0))
		if branch not in [1, 2]:
			continue
		if spell == 1646: # GameTableController animation id 53, param[2]
			_request(&"water" if branch == 1 else &"fire", "play", -1)
		elif TRACKS.has(spell): # GameAnimLogic:1727–1738: caster's face center.
			_request(&"blue" if branch == 1 else &"red", TRACKS[spell], actor)


func _request(clip: StringName, track: String, seat: int) -> void:
	var stem := Spine.EFFECT_ROOT + String(CLIPS[clip])
	var paths := Spine.effect_paths(stem)
	if paths.is_empty():
		return
	# Reuse the table's scoped asynchronous loader. It releases discarded
	# batches after the window closes; no load waits inside the skill input.
	Loads.live().prepare(paths, _mount.bind(_generation, clip, stem, track, seat, paths.size()))


func _mount(resources: Dictionary, generation: int, clip: StringName, stem: String,
		track: String, seat: int, pages: int) -> void:
	if not is_inside_tree() or generation != _generation or resources.size() != pages:
		return
	var rig := Spine.new()
	rig.name = "Source914_" + String(clip)
	rig.z_index = 10 if seat < 0 else 1
	add_child(rig, true)
	_place(rig, seat)
	if not rig.open_effect(stem, track):
		rig.queue_free()
		return
	_running.append({"rig": rig, "clip": clip, "track": track, "seat": seat, "elapsed": 0.0})
	set_process(true)
	if clip == &"entry":
		entry_started.emit()


func _place(rig: Node2D, seat: int) -> void:
	rig.position = _centers.get(seat, _center)
	rig.scale = Vector2.ONE * _scale


func _process(seconds: float) -> void:
	for i in range(_running.size() - 1, -1, -1):
		var cue := _running[i]
		if float(cue.elapsed) + seconds >= cue.rig.duration or not cue.rig.advance(seconds):
			cue.rig.hide()
			cue.rig.queue_free()
			_running.remove_at(i)
		else:
			cue.elapsed += seconds
	if _running.is_empty():
		set_process(false)


func stop() -> void:
	_generation += 1 # Discard an in-flight texture load, too.
	for cue in _running:
		cue.rig.hide()
		cue.rig.queue_free()
	_running.clear()
	set_process(false)
