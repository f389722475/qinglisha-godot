extends Node2D
## The ordinary (<= 1 star, no special equipment/skin spell) PC portrait
## announcement. Mount at the portrait centre; this branch has no face scaling.
## GameAnimEffect:373–395 injects Spell_BTN_Txt into the 'JiNeng' CSB slot.

const Assets := preload("res://appearance/local_resources.gd")
const BakedPose := preload("res://presentation/original_pc/table/baked_particle_pose.gd")
const ART := "original_pc/portrait_spell_declaration/"
const TICK_RATE := 60
const LAST_TICK := 75
const PARTICLES := 25

var spell_id := 0
var _timeline: AnimationPlayer
var _emitter: MultiMeshInstance2D
var _elapsed := 0.0
var _particle_pose := BakedPose.new()


func _ready() -> void:
	var title := Assets.get_local("original_pc/hero_skill_titles/%d.png" % spell_id) as Texture2D
	var layout := Assets.get_local(ART + "declaration.tscn") as PackedScene
	if title == null or layout == null:
		queue_free()
		return
	var art := layout.instantiate() as Node2D
	add_child(art)
	var name_sprite := art.get_node("JiNeng") as Sprite2D
	name_sprite.texture = title
	name_sprite.material = null # This shared name texture is straight alpha.
	var particle_mount := art.get_node("ParticleAnchor") as Sprite2D
	particle_mount.texture = null
	_setup_particles(particle_mount)
	_timeline = art.get_node("AnimationPlayer") as AnimationPlayer
	_timeline.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_timeline.play(&"native")
	_timeline.advance(0.0)
	_particle_pose.draw(0)


func _setup_particles(mount: Node2D) -> void:
	_emitter = _particle_pose.make_mesh(ART + "particles.json",
		Assets.get_local(ART + "cflizi.png") as Texture2D, TICK_RATE, PARTICLES, Vector2(140, 140), LAST_TICK + 1)
	if _emitter != null:
		mount.add_child(_emitter)


func _process(delta: float) -> void:
	if _timeline == null:
		return
	_elapsed += delta
	_timeline.advance(delta)
	var tick := floori(_elapsed * TICK_RATE)
	if tick >= LAST_TICK:
		queue_free()
		return
	_particle_pose.draw(tick)
