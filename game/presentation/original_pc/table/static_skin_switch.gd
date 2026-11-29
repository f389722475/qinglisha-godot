extends Node2D
## Retail PlayerView:7285–7300,7313–7358. Ordinary static ChangeSkin only.
## The parent owns the old/new portrait clips; both those clips and this
## effect use the same sweep clock. Set position to the face-frame bottom.

signal sweep_changed(progress: float)
signal finished

const Assets := preload("res://appearance/local_resources.gd")
const BakedPose := preload("res://presentation/original_pc/table/baked_particle_pose.gd")
const ART := "original_pc/static_skin_switch/"
const RATE := 60.0
const RISE_PER_SECOND := 4.0 / 0.03

var sweep_height := 253.0
# ClipCard uses this same ChangeSkin scene on a card with a fixed 0.5s wipe.
# Leave the portrait-specific travel speed unchanged when duration is unset.
var sweep_duration := 0.0
var _elapsed := 0.0
var _ended := false
var _fire: Node2D
var _player: AnimationPlayer
var _particles: MultiMeshInstance2D
var _particle_pose := BakedPose.new()


func _ready() -> void:
	var clip := Assets.get_local(ART + "fire.tscn") as PackedScene
	if clip == null or sweep_height <= 0.0:
		_finish()
		return
	_fire = clip.instantiate() as Node2D
	add_child(_fire)
	_player = _fire.get_node("AnimationPlayer") as AnimationPlayer
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_player.play(&"native")
	_player.advance(0.0)
	_setup_particles()
	sweep_changed.emit(0.0)


func _setup_particles() -> void:
	_particles = _particle_pose.make_mesh(ART + "poses.json",
		Assets.get_local(ART + "ParticleEditor.png") as Texture2D, int(RATE), 70, Vector2(140, 60), -1, true)
	if _particles != null:
		_fire.add_child(_particles)


func _process(delta: float) -> void:
	if _ended:
		return
	_elapsed += delta
	var speed := sweep_height / sweep_duration if sweep_duration > 0.0 else RISE_PER_SECOND
	var distance := minf(_elapsed * speed, sweep_height)
	_fire.position.y = -distance
	_player.advance(delta)
	_particle_pose.draw(floori(_elapsed * RATE))
	if distance >= sweep_height:
		_finish()
	else:
		sweep_changed.emit(distance / sweep_height)


func _finish() -> void:
	if _ended:
		return
	_ended = true
	set_process(false)
	sweep_changed.emit(1.0)
	finished.emit()
	hide()
	queue_free()
