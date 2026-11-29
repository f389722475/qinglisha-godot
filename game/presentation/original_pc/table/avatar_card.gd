extends TextureButton
## UIHuaShenDlg creates CharaFace(isHuaShen=true): a faction frame, a face aligned
## five units from the right/bottom, and a vertical name. No rank stars or HP bar.
const Forms := preload("res://content/pc_hero_batch01.gd")
const Faces := preload("res://content/pc_avatar_card_faces.gd")
const Portrait := preload("res://appearance/pc_general_faces.gd")
const HUD := preload("res://presentation/original_pc/hud/hud_art.gd")
const Assets := preload("res://appearance/local_resources.gd")
const KIT := "original_pc/avatar_cards/"
const CAMPS := {"魏":"wei","蜀":"shu","吴":"wu","群":"qun","神":"shen","野":"ye","魔":"mo"}
var hero_id := 0
var face_id := 0
var option_id := ""
var _shown_name := ""
var _frame: Texture2D
var _face: Texture2D
var _brand: Texture2D
var _sp: Texture2D
var _zoom := 0.8
var _spring: Tween

func configure(id:int, option:String)->void:
	hero_id=id; option_id=option
	face_id=Portrait.art_id(id)
	var profile:=Forms.profile(Forms.key(id))
	_shown_name=String(profile.name)
	if Faces.BRAND.has(id):_brand=Assets.get_local(KIT+"brand_"+String(Faces.BRAND[id])+".png") as Texture2D
	_shown_name=_shown_name.replace("SP",";").replace("sp",";")
	if ";" in _shown_name:_sp=Assets.get_local(KIT+"game_sp.png") as Texture2D
	_frame=Assets.get_local(KIT+"chara_face_frame_"+String(CAMPS.get(profile.faction,"unknow"))+".png") as Texture2D
	_face=Assets.get_local(Portrait.relative(id)) as Texture2D
	ignore_texture_size=true
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	accessibility_name="%s，%s，编号 %d"%[profile.name,profile.faction,id]
	resized.connect(queue_redraw)
	queue_redraw()

func select_face(on:bool, animate:=true)->void:
	var target:=1.0 if on else 0.8
	if _spring!=null:_spring.kill()
	if animate and is_inside_tree() and not is_equal_approx(_zoom,target):
		_spring=create_tween()
		_spring.tween_method(_apply_zoom,_zoom,target,0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:_apply_zoom(target)

func _apply_zoom(value:float)->void:
	_zoom=value;queue_redraw()

func _draw()->void:
	if _frame==null or size.x<1:return
	var span:=Vector2(175,233);var fit:=minf(size.x/span.x,size.y/span.y)*_zoom
	draw_set_transform((size-span*fit)*0.5,0,Vector2.ONE*fit)
	draw_texture_rect(_frame,Rect2(Vector2.ZERO,span),false)
	if _face!=null:
		var fs:=_face.get_size()
		draw_texture_rect(_face,Rect2(span-Vector2(5,5)-fs,fs),false)
	var posy:=34.0+HUD.FONT.get_ascent(23)
	for glyph:String in _shown_name:
		if glyph==";" and _sp!=null:
			draw_texture_rect(_sp,Rect2(3,posy-18,27,21),false)
		else:
			var xy:=Vector2(4,posy)
			draw_string_outline(HUD.FONT,xy,glyph,HORIZONTAL_ALIGNMENT_CENTER,26,24,2,Color("#574d49"))
			draw_string(HUD.FONT,xy,glyph,HORIZONTAL_ALIGNMENT_CENTER,26,24,Color.WHITE)
		posy+=21.0
	if _brand!=null:
		# Utils.getBrandSprite(brand,1) fits the small badge to width 28; CharaFace anchors it at (w-6,18).
		draw_texture_rect(_brand,Rect2(span.x-34,span.y-32,28,28),false)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
