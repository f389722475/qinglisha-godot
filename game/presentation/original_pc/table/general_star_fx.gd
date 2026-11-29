extends RefCounted
## GameAnimEffect:1646–1715,1764–1847 and PlayerView:1259–1265.
const Assets := preload("res://appearance/local_resources.gd")
const FrameParticles := preload("res://presentation/original_pc/table/dragon_frame_particles.gd")
const ART := "original_pc/five_star/"
const FLASH_TIME := 0.3
const WHITE_TIME := 0.3
const STAR_TIME := 0.4
const STAR_SPREAD := 2.0


static func sweep(parent: Node, bounds: Rect2) -> Control:
	var glint := Assets.get_local(ART+"lightFlash.png") as Texture2D
	var star := Assets.get_local(ART+"pubui_star.png") as Texture2D
	if glint == null: return null
	var layer := Control.new()
	layer.name = "SourceGeneralSweep"
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.position = bounds.position
	layer.size = bounds.size
	parent.add_child(layer)
	var clip := Control.new()
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.clip_contents = true
	clip.size = bounds.size
	layer.add_child(clip)
	var flash := _sprite(clip,"StarSweep",glint)
	flash.size = glint.get_size()*(bounds.size.x/glint.get_width())
	flash.position.y = -flash.size.y
	var mask := ColorRect.new()
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.size = bounds.size
	mask.modulate.a = 0.0
	layer.add_child(mask)
	var tween := layer.create_tween()
	tween.tween_property(flash,"position:y",bounds.size.y,FLASH_TIME)
	tween.tween_callback(flash.hide)
	tween.tween_property(mask,"modulate:a",1.0,WHITE_TIME/3.0)
	tween.tween_interval(WHITE_TIME/3.0)
	tween.tween_property(mask,"modulate:a",0.0,WHITE_TIME/3.0)
	if star != null:
		var spread := layer.create_tween().set_parallel(true)
		for i in 5:
			var mark := _sprite(layer,"SweepStar%d" % i,star)
			mark.size = star.get_size()
			var base := (bounds.size-mark.size)*0.5
			var gap := float(i-2)*mark.size.y
			mark.position = base + Vector2(0,gap*STAR_SPREAD)
			mark.modulate.a = 0.0
			spread.tween_property(mark,"position",base+Vector2(0,gap),STAR_TIME/2.0).set_delay(FLASH_TIME+WHITE_TIME)
			spread.tween_property(mark,"modulate:a",1.0,STAR_TIME/2.0).set_delay(FLASH_TIME+WHITE_TIME)
			spread.tween_property(mark,"modulate:a",0.0,STAR_TIME/2.0).set_delay(FLASH_TIME+WHITE_TIME+STAR_TIME/2.0)
		tween.tween_interval(STAR_TIME)
	tween.tween_callback(layer.queue_free)
	return layer


static func skill_title(id: int) -> Texture2D:
	if id <= 0: return null
	return Assets.get_local("original_pc/hero_skill_titles/%d.png" % id) as Texture2D


static func skill(parent: Node, center: Vector2, title: Texture2D) -> void:
	# PlaySpellAnim L689–717: ordinary high-star branch, not custom skins or Legend.
	var flare := Assets.get_local(ART+"skill_anim_light.png") as Texture2D
	if title == null or flare == null: return
	var stroke := Sprite2D.new()
	stroke.name = "NativeStarSkillTitle"
	stroke.texture = title
	stroke.position = center
	stroke.modulate.a = 0.0
	parent.add_child(stroke)
	var shine := Sprite2D.new()
	shine.name = "NativeStarSkillLight"
	shine.texture = flare
	shine.position = center
	shine.modulate.a = 0.0
	parent.add_child(shine)
	var callout := stroke.create_tween()
	callout.tween_interval(0.167)
	callout.tween_property(stroke,"modulate:a",1.0,0.233)
	callout.tween_interval(0.733)
	callout.tween_property(stroke,"modulate:a",0.0,0.2)
	callout.tween_callback(stroke.queue_free)
	var ray := shine.create_tween().set_parallel(true)
	ray.tween_property(shine,"rotation_degrees",30.0,1.333)
	ray.tween_property(shine,"modulate:a",1.0,0.667)
	ray.tween_property(shine,"modulate:a",0.0,0.666).set_delay(0.667)
	ray.chain().tween_callback(shine.queue_free)


static func dragon_particles(parent: Node, center: Vector2, unit: Vector2, variant: String) -> Node2D:
	var emitter := FrameParticles.new()
	if not emitter.configure(variant):
		emitter.free()
		return null
	var host := Node2D.new()
	host.name = "NativeDragonParticles"
	host.position = center
	host.scale = unit
	if variant == "jade":
		var jade := Sprite2D.new()
		jade.name = "NativeJadeBase"
		jade.texture = Assets.get_local(ART+"dragon_emitters/yulong.png") as Texture2D
		host.add_child(jade)
	host.add_child(emitter)
	parent.add_child(host)
	return host


static func lava(parent: Node, center: Vector2, unit := Vector2.ONE) -> Node2D:
	# Source texture/color tracks. Cocos ParticleSystemQuad children are separate.
	var packed := Assets.get_local(ART+"yanlong.tscn") as PackedScene
	if packed == null: return null
	var fx := packed.instantiate() as Node2D
	fx.name = "SourceLavaRoar"
	fx.position = center
	fx.scale = unit
	parent.add_child(fx)
	var animation := fx.get_node("AnimationPlayer") as AnimationPlayer
	animation.animation_finished.connect(func(_id: StringName) -> void: fx.queue_free(),CONNECT_ONE_SHOT)
	animation.play(&"native")
	return fx


static func _sprite(parent: Node,name_here: String,texture: Texture2D) -> TextureRect:
	var n := TextureRect.new()
	n.name = name_here
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	n.texture = texture
	parent.add_child(n)
	return n
