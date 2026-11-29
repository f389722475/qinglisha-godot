extends Node2D
## PickSkinDlg: single static skin branch only. Use the installed ActionTimeline's
## eight flash frames, or the festival particle plist (not a generic shimmer).
const A:=preload("res://presentation/original_pc/table/portrait_art.gd")
static var _plist:Dictionary
var _sprite:Sprite2D
var _flash:Sprite2D
var _frames:Array[Texture2D]=[]
var _spark:Texture2D
var _center:=Vector2.ZERO
var _age:=0.0
var _emitted:=0.0
var _rng:=RandomNumberGenerator.new()
var _particles:Array[Dictionary]=[]
var _emitter:Node2D

func show_badge(grade:int,festival:int)->void:
	set_process(false)
	scale=Vector2(0.65,0.65)
	if festival>0:
		var tex:=A.texture("badges/skinFestivalIcon%d"%festival)
		if tex==null:return # Native branch does not fall through on absent optional art.
		position=Vector2(174,-15)
		_sprite=_layer(tex,Vector2(-tex.get_width()*0.5,tex.get_height()*0.5))
		_center=_sprite.position
		if _plist.is_empty():_plist=JSON.parse_string(FileAccess.get_file_as_string(A.Res.path_for(A.KIT+"badges/particles.json")))
		_spark=A.texture("badges/spark")
		_emitter=Node2D.new();_emitter.position=_center
		var mat:=CanvasItemMaterial.new();mat.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
		_emitter.material=mat;add_child(_emitter);_emitter.draw.connect(_draw_sparks)
		_rng.randomize();set_process(true)
	elif grade==4:
		position=Vector2(134,35);_sprite=_layer(A.texture("badges/shishi"),Vector2.ZERO)
		for i in 8:_frames.append(A.texture("badges/shishibiaoqian_%05d"%i))
		_flash=_layer(_frames[0],Vector2(0,-10));set_process(true)
	elif grade in [2,3]:
		var tag:=A.texture("skinGrade%d"%grade)
		position=Vector2(174,0);_sprite=_layer(tag,Vector2(-tag.get_width()*0.5,tag.get_height()*0.5))

func _layer(tex:Texture2D,at:Vector2)->Sprite2D:
	var s:=Sprite2D.new();s.position=at;s.texture=tex;add_child(s);return s

func _sample(key:String,variance:String)->float:
	return float(_plist[key])+_rng.randf_range(-1.0,1.0)*float(_plist[variance])

func _process(dt:float)->void:
	if not is_visible_in_tree():return
	if _flash!=null:
		_age=fmod(_age+dt,3.0)
		var tick:=_age*60
		_flash.texture=_frames[mini(7,floori(tick/7))]
		_flash.modulate.a=clampf((56-tick)/7,0,1)
	elif _emitter!=null:
		dt=minf(dt,0.15)
		var capacity:=int(_plist.maxParticles)
		_emitted+=dt*capacity/float(_plist.particleLifespan)
		while _emitted>=1:
			_emitted-=1
			if _particles.size()>=capacity:continue
			var angle:=-deg_to_rad(_sample("angle","angleVariance"))
			_particles.append({"xy":Vector2(_rng.randf_range(-1,1)*float(_plist.sourcePositionVariancex),_rng.randf_range(-1,1)*float(_plist.sourcePositionVariancey)),
				"v":Vector2.from_angle(angle)*_sample("speed","speedVariance"),"life":_sample("particleLifespan","particleLifespanVariance"),"age":0.0,
				"a":clampf(_sample("startColorAlpha","startColorVarianceAlpha"),0,1),"size":_sample("startParticleSize","startParticleSizeVariance"),"end":_sample("finishParticleSize","finishParticleSizeVariance")})
		var gravity:=Vector2(_plist.gravityx,-_plist.gravityy)
		for i in range(_particles.size()-1,-1,-1):
			var p:=_particles[i];p.age+=dt
			if p.age>=p.life:_particles.remove_at(i);continue
			p.v+=gravity*dt;p.xy+=p.v*dt
		_emitter.queue_redraw()

func _draw_sparks()->void:
	for p:Dictionary in _particles:
		var t:=float(p.age)/float(p.life)
		var span:=Vector2.ONE*lerpf(p.size,p.end,t)
		var rgb:=1.0-t
		_emitter.draw_texture_rect(_spark,Rect2(Vector2(p.xy)-span/2,span),false,Color(rgb,rgb,rgb,(1-t)*p.a))
