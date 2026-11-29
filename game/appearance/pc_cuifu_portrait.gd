extends TextureRect
## DynamicSkinView(aniType=2/3), 86001_1. The clipping node is centred but has a zero anchor.
## Its children use local centre-relative coordinates; there are two offsets, not one.
const Rig := preload("res://appearance/pc_spine36.gd")
const Pref := preload("res://application/client_preferences.gd")
const ROOT := "res://assets/local/original_pc/spine36/cuifu/"
const STATIC_FACE := "original_pc/qingli/skin/86001.png"
const MASK := preload("res://appearance/pc_cuifu_stencil.gdshader")
const PACKED_SPRITE := preload("res://appearance/pc_packed_sprite.gdshader")
const EXTENT := Vector2i(139,240)
const FRAME_ROOT := "res://assets/local/original_pc/spine36/headframes/skin_dynamic_tittle"
const FRAME_INDEX := {"魏":"1","蜀":"2","吴":"3","群":"4","神":"5","野":"_ye","":"0"}
const PART_COUNTS := [[5,1,9,2],[4,4,21,9],[3,2,24,16]] # Huan_Zhuang defaults; all named attachments are C.
var rig: Rig
var surface: SubViewport
var head_frame: Sprite2D
var _frame_index := "unset"
var _slot := 0
var _active := true
var _manual := false
var _broken := false
var elapsed := 0.0

func configure(slot: int, manual:=false)->bool:
	if slot<1 or slot>3 or surface!=null:return false
	_slot=slot;_manual=manual
	name="PCSpineOutfit%d"%slot
	size=Vector2(EXTENT);expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode=TextureRect.STRETCH_SCALE;mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var bg_path:=ROOT+"bg%d.jpg"%slot
	if not ResourceLoader.exists(ROOT+"mask.png") or not ResourceLoader.exists(bg_path):return false
	var shader:=ShaderMaterial.new();shader.shader=MASK;shader.set_shader_parameter("stencil",load(ROOT+"mask.png"))
	material=shader
	surface=SubViewport.new();surface.transparent_bg=true;surface.disable_3d=true
	surface.size=EXTENT*2;surface.size_2d_override=EXTENT;surface.size_2d_override_stretch=true
	surface.render_target_update_mode=SubViewport.UPDATE_DISABLED;add_child(surface)
	var bg:=Sprite2D.new();bg.texture=load(bg_path);bg.position=Vector2(139,0);bg.scale=Vector2.ONE*0.8
	bg.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR;surface.add_child(bg)
	rig=Rig.new();surface.add_child(rig);rig.position=Vector2(59,550);rig.scale=Vector2.ONE*0.8
	var parts:={}
	for i in range(4):
		for j in range(1,int(PART_COUNTS[slot-1][i])+1):parts["%03d_%d"%[i+1,j]]="C"
	if not rig.open(ROOT+"860_%03d"%slot,"play",parts):return false
	texture=surface.get_texture()
	# A sibling of the clipped surface, not part of its stencil (DynamicSkinView L386–402).
	# CENTER_TOP(w/2-12, h+5), Y up. Keep normal subtree order so identity/name UI stays above.
	head_frame=Sprite2D.new();head_frame.name="PCDynamicHeadFrame"
	head_frame.centered=false;head_frame.position=Vector2(EXTENT.x*0.5-12-86,-5)
	var packed:=ShaderMaterial.new();packed.shader=PACKED_SPRITE;head_frame.material=packed
	head_frame.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR;add_child(head_frame)
	set_frame_faction("魏") # CharacterData[860].Country; a seat may override it.
	visibility_changed.connect(_activity)
	Pref.live().motion_changed.connect(_activity)
	_activity()
	return true

func set_frame_faction(faction:String)->void:
	if not head_frame:return
	var index:=String(FRAME_INDEX.get(faction,""))
	if index==_frame_index:return
	_frame_index=index
	var path:=FRAME_ROOT+index+".png"
	head_frame.texture=(load(path) as Texture2D) if not index.is_empty() and ResourceLoader.exists(path) else null
	head_frame.visible=head_frame.texture!=null
	if not index.is_empty() and not head_frame.visible:push_warning("Missing PC dynamic head frame: "+path)

func _activity()->void:
	var present:=is_visible_in_tree() and not _broken
	var moving:bool=present and _active and not _manual and Pref.live().motion=="full"
	set_process(moving)
	if surface:
		surface.render_target_update_mode=SubViewport.UPDATE_ALWAYS if moving else (SubViewport.UPDATE_ONCE if present else SubViewport.UPDATE_DISABLED)

func set_playback_enabled(value: bool)->void:
	_active=value;_activity()

func tick(delta:float)->bool:
	if not rig or not rig.advance(delta):return false
	elapsed+=delta
	if _manual:surface.render_target_update_mode=SubViewport.UPDATE_ONCE
	return true

func _process(delta:float)->void:
	if not tick(delta):
		_broken=true;_activity();push_error("PC outfit pose failed: %d"%_slot)
