extends RefCounted
## ItemWarrNew — general book cards only. Skin index cards have a different source widget.
const Assets := preload("res://appearance/local_resources.gd")
const Faces := preload("res://content/pc_avatar_card_faces.gd")
const ART := "lobby/collection_warr_cards/"
# Cocos logical sprite sizes; keep the separate 32-point head breakout.
const BOOK := "lobby/collection_book/"
const HEAD := 32.0
const SINGLE := Vector2(175,233)
const CELL := Vector2(176,234+HEAD)
const COUNTRIES := ["unknow","wei","shu","wu","qun","shen","ye","mo"]
const LOCAL_FACTIONS := ["","魏","蜀","吴","群","神","野","魔"]


static func read_source(base: String) -> Dictionary:
	var path := base+ART+"warr-cards.json"
	if not FileAccess.file_exists(path): return {}
	var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return decoded.get("heroes",{}) if decoded is Dictionary and int(decoded.get("schema",0))==1 else {}


static func mount(host: Control, button: Button, texture: Texture2D, title: String, meta: Dictionary,
		faction: String, hero_id: int, installed: int, total: int) -> void:
	var primary := clampi(int(meta.get("country",LOCAL_FACTIONS.find(faction))),0,7)
	var second := int(meta.get("country2",0))
	var dual := primary in [1,2,3,4] and second in [1,2,3,4] and primary!=second
	var frame := "chara_face_frame_gz_%s.png"%COUNTRIES[primary]
	if dual: frame = "chara_face_frame_%d_%d.png"%[primary,second]
	elif primary==0: frame = "chara_face_frame_unknow.png"
	var purple := bool(meta.get("purple",false)) and 4 in [primary,second]
	if purple:
		frame = "chara_face_frame_%d_%d_2.png"%[primary,second] if dual else "chara_face_frame_qun2.png"
	var extent := Vector2(176,234) if dual or purple else SINGLE
	# L415, L417: both the shadow and the frame align against the local bottom.
	var center := Vector2(extent.x/2,CELL.y-extent.y/2)
	_t(host,button,"WarrShadow","game_player_frm_bg.png",center,Vector2(193,251))
	var chrome := _t(host,button,"WarrFrame","" if purple else frame,center,extent)
	if purple: chrome.texture = load(host.BASE+BOOK+frame) as Texture2D
	# L768–776, L825: raw ui/face artwork at 1x (not cover-scaled to the frame).
	if texture != null:
		var face_size := texture.get_size()
		var point := extent-Vector2(6,5)-face_size/2
		_t(host,chrome,"WarrPortrait","",point,face_size).texture = texture
	if not dual:
		var mark := "ye" if primary in [5,6,7] else String(COUNTRIES[primary])
		_t(host,chrome,"WarrCountry","country_%s.png"%mark,Vector2(17,extent.y-215))
	_name(host,chrome,title,67.0 if dual else 34.0)
	# L1321/L1358–1376: 28-point original stars, 8-point overlap, CENTER_TOP.
	# No online getGeneralPathInfo here: draw the verified maximum, never an earned star.
	for i in int(meta.get("star_slots",0)):
		_t(host,button,"WarrStar_%d"%i,"pub_star01.png",Vector2(17,CELL.y-40+14-i*20),Vector2(28,28))
	if total>0:
		_count(host,button,extent.x,installed,total)
	# L1253–1256: reuse the existing native collection of small 28-point brand icons.
	var brand: String = Faces.BRAND.get(hero_id,"")
	if not brand.is_empty():
		var badge := Assets.get_local("original_pc/avatar_cards/brand_%s.png"%brand) as Texture2D
		if badge != null:
			var badge_size := badge.get_size()*(28.0/badge.get_width())
			_t(host,button,"WarrBrand","",Vector2(168-badge_size.x/2,CELL.y-18),badge_size).texture = badge


static func _name(host: Control, frame: Control, title: String, top: float) -> void:
	var strip := Control.new()
	strip.name = "WarrNameStrip"
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(strip)
	strip.position = Vector2(0,top)
	# Utils.createVertNameNode NORMAL: 24-point white glyphs, -4 leading; SP is its own mark.
	var chars := title.to_upper().replace("SP",";").split("",false)
	for i in chars.size():
		var line := Vector2(17,i*20+12)
		if chars[i]==";":
			_t(host,strip,"WarrSP","game_sp.png",line,Vector2(27,16))
		else:
			var c: Label = host._label(strip,chars[i],24,line,Vector2(34,26))
			c.name = "WarrGlyph_%d"%i
			c.add_theme_color_override("font_color",Color.WHITE)
			c.add_theme_constant_override("outline_size",0)


static func _count(host: Control, button: Button, width: float, installed: int, total: int) -> void:
	var origin := Vector2(width-5-129,CELL.y-5-27)
	var bg := _t(host,button,"WarrSkinCountBG","warr_skin_cnt_bg.png",origin+Vector2(54.5,13.5),Vector2(129,27))
	bg.flip_h = true
	_t(host,button,"WarrSkinCountIcon","warr_skin_ic0.png",origin+Vector2(8.5,13.5),Vector2(37,28))
	var label: Label = host._label(button,"%d/%d"%[installed,total],27,origin+Vector2(71,13.5),Vector2(84,29))
	label.name = "WarrSkinCount"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_color_override("font_color",Color.WHITE)
	button.tooltip_text += "\n可预览皮肤 %d / 本版配置 %d（非账号持有）"%[installed,total]


static func _t(host: Control, parent: Control, key: String, file: String, center: Vector2, extent := Vector2.ZERO) -> TextureRect:
	var node: TextureRect = host._tex(parent,"" if file.is_empty() else ART+file,center,extent)
	if extent==Vector2.ZERO and node.texture!=null:
		node.size = node.texture.get_size()
		node.position = center-node.size/2
	node.name = key
	return node
