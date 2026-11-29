extends Control
## One playback per visible screen, independent of mouse input. Preserve source framing and aspect.
const Catalog:=preload("res://application/lobby_catalog.gd")
var still:=TextureRect.new()
var film:=VideoStreamPlayer.new()
var key:=""
var scene_kind:=""
var motion_allowed:=true
var source_size:=Vector2.ONE
func _ready()->void:
	mouse_filter=MOUSE_FILTER_IGNORE;clip_contents=true
	still.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;still.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	still.mouse_filter=MOUSE_FILTER_IGNORE;add_child(still);still.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# Native factories pass no playAudio. The independent front BGM remains active.
	film.expand=true;film.loop=true;film.volume_db=-80.0;film.mouse_filter=MOUSE_FILTER_IGNORE;add_child(film)
	resized.connect(_fit);visibility_changed.connect(_sync)
func configure(id:String,kind:String,on:bool)->bool:
	if id not in ["185","186"] or kind not in ["hall","welcome"]:return false
	var stem:=Catalog.ART+"t"+id+"-"+kind
	if not ResourceLoader.exists(stem+".jpg") or not ResourceLoader.exists(stem+".ogv"):return false
	if id!=key or kind!=scene_kind:
		film.stop();key=id;scene_kind=kind;still.texture=load(stem+".jpg");film.stream=load(stem+".ogv")
	source_size=Vector2(1920,864) if kind=="hall" else Vector2(1536,736);motion_allowed=on
	_fit();_sync();return true
func _fit()->void:
	var k:=maxf(size.x/source_size.x,size.y/source_size.y)
	film.size=source_size*k;film.position=(size-film.size)/2
func _sync()->void:
	if film.stream==null:return
	var active:=is_visible_in_tree() and motion_allowed
	if active and not film.is_playing():film.play()
	elif not active and film.is_playing():film.stop()
	film.visible=active
