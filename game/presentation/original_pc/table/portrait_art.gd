extends RefCounted
## Shared coordinate / atlas helpers for the three *retail* portrait views.
const Res:=preload("res://appearance/local_resources.gd")
const Motion := preload("res://appearance/motion_library.gd")
const HUD:=preload("res://presentation/original_pc/hud/hud_art.gd")
const KIT:="original_pc/portrait_actions/"
static var _catalog:Dictionary
static var _dynamic_frames: Dictionary[int, Texture2D] = {}

static func catalog()->Dictionary:
	if _catalog.is_empty():
		var f:=Res.path_for(KIT+"catalog.json")
		if FileAccess.file_exists(f):_catalog=JSON.parse_string(FileAccess.get_file_as_string(f))
	return _catalog

static func dynamic_skin_frame(hero: String, skin: String) -> Texture2D:
	if not Motion.can_present(hero, skin):
		return null
	var grades: Array = catalog().get("skins", {}).get(skin, [1, 0, 0])
	var grade := int(grades[1])
	if grade not in [4, 5, 6]:
		grade = 4 # PickSkinDlg:1574–1578 handles a missing motion grade.
	if not _dynamic_frames.has(grade):
		var path := Res.path_for("original_pc/demo_integration/skin_dynamic_frame%d.png" % grade)
		var img := Image.load_from_file(path) if FileAccess.file_exists(path) else null
		_dynamic_frames[grade] = ImageTexture.create_from_image(img) if img != null and not img.is_empty() else null
	return _dynamic_frames[grade]


static func is_dressing(hero_id:int)->bool:
	# Godot JSON decodes numeric catalogue values as floats.
	for item:Variant in catalog().get("dressing",[]):
		if int(item)==hero_id:return true
	return false

static func texture(key:String)->Texture2D:
	return Res.get_local(KIT+key+".png") as Texture2D

static func mount(parent:Control,n:Control,at:Vector2,span:Vector2)->void:
	parent.add_child(n)
	n.position=at;n.size=span

static func pic(parent:Control,tex:Texture2D,at:Vector2,span:=Vector2.ZERO)->TextureRect:
	var n:=TextureRect.new()
	n.texture=tex;n.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	mount(parent,n,at,tex.get_size() if span==Vector2.ZERO and tex!=null else span)
	return n

static func nine(parent:Control,key:String,at:Vector2,span:Vector2)->NinePatchRect:
	var n:=NinePatchRect.new()
	n.texture=texture(key);n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if n.texture!=null:
		var third:=n.texture.get_size()/3.0 # Cocos public display.newScale9Sprite: default capInsets.
		n.patch_margin_left=roundi(third.x);n.patch_margin_right=roundi(third.x)
		n.patch_margin_top=roundi(third.y);n.patch_margin_bottom=roundi(third.y)
	mount(parent,n,at,span)
	return n

static func hit(parent:Control,key:String,label:String,tex:Texture2D,at:Vector2,span:Vector2)->TextureButton:
	var b:=TextureButton.new()
	b.name=key;b.accessibility_name=label;b.texture_normal=tex;b.ignore_texture_size=true
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	mount(parent,b,at,span)
	return b

static func label(parent:Control,value:String,at:Vector2,span:Vector2,pt:int,ink:=Color.WHITE)->Label:
	var n:=Label.new();n.text=value
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	n.add_theme_font_override("font",HUD.FONT);n.add_theme_font_size_override("font_size",pt)
	n.add_theme_color_override("font_color",ink)
	n.add_theme_color_override("font_outline_color",Color("3b2008"))
	n.add_theme_constant_override("outline_size",2)
	n.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	mount(parent,n,at,span)
	return n
