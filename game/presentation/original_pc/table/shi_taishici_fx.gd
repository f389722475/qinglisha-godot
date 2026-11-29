extends Node2D
## GameAnimEffect:2904–2932, 4815–4822 and Special_Animation[81702][33].
signal skin_cue_started(action_id: int)
const Spine := preload("res://appearance/pc_spine36.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const STOCK := Spine.TAISHICI_ROOT + "cutin/SS_taishici_jineng"
const SKIN := Spine.TAISHICI_ROOT + "cutin/SS_staishici_jineng"
const STOCK_TRACKS := ["play2", "play4", "play3", "play5"]
const SKIN_TRACKS := ["play", "play3", "play2", "play4"]

var _rig: Spine
var elapsed := 0.0
var track := ""
var _size := Vector2(1334,750)
var _generation := 0


func _ready() -> void:
	set_process(false)


func layout(board: Vector2) -> void:
	_size = board
	position = _size * 0.5
	scale = Vector2.ONE * (_size.x / 1334.0)


func play(action_id: int, skin: String) -> void:
	if not action_id in range(STOCK_TRACKS.size()): return
	stop()
	var themed := skin == "81702" and not Spine.effect_paths(SKIN).is_empty()
	var stem := SKIN if themed else STOCK
	var paths := Spine.effect_paths(stem)
	if paths.is_empty(): return
	var take: String = (SKIN_TRACKS if themed else STOCK_TRACKS)[action_id]
	Loads.live().prepare(paths, _mount.bind(_generation, stem, take, action_id, paths.size()))


func _mount(resources: Dictionary, generation: int, stem: String, take: String, action_id: int, pages: int) -> void:
	if generation != _generation or not is_inside_tree() or resources.size() != pages: return
	var rig := Spine.new()
	rig.name = "SourceZhenFengWorld"
	rig.z_index = 10
	add_child(rig, true)
	if not rig.open_effect(stem, take):
		rig.queue_free()
		return
	_rig = rig
	track = take
	set_process(true)
	# The original skin-specific dispatcher asks for _0 when actionId is
	# zero. No corresponding audio is in the shipped cloud catalog.
	if stem == SKIN and action_id != 0: skin_cue_started.emit(action_id)


func _process(seconds: float) -> void:
	elapsed += seconds
	if not is_instance_valid(_rig) or elapsed >= _rig.duration or not _rig.advance(seconds):
		stop()


func stop() -> void:
	_generation += 1
	set_process(false)
	if is_instance_valid(_rig):
		_rig.hide()
		_rig.queue_free()
	_rig = null
	elapsed = 0.0
	track = ""
