extends Button
## Native input, source plates and native PC font. These controls present
## existing legal options; lighting a skill never submits a command.

const Paint := preload("res://presentation/original_pc/hand/hand_art.gd")
const Art := preload("res://presentation/original_pc/hud/hud_art.gd")
const WeiYanHud := preload("res://presentation/original_pc/table/shi_weiyan_hud.gd")
const CAPTION_COLOR := Color("#ffd200")
const PC_TONE := preload("res://presentation/original_pc/corner_tone.gdshader")
const BITMAPS := {"wusheng":33, "paoxiao":34, "longdan":37, "jizhi":39, "qicai":40,
	"jianxiong":42, "fankui":47, "guicai":48, "qixi":57, "guose":60, "liuli":61}
const CAPTIONS := "res://assets/local/original_pc/interaction/"
const NATIVE_TITLES := "res://assets/local/original_pc/hero_skill_titles/"
static var _native_catalog: Dictionary = {}
static var _read_titles := false
var caption_texture: Texture2D
var _art_key := ""
var plate := &"skill_1"
const HUD_PATH := "res://assets/local/original_pc/qingli/hud/"
const PASSIVE_USE_BADGE := HUD_PATH + "skill_numbg1.png"
const PASSIVE_USE_COLOR := Color8(242, 217, 129)
# In readyDrawSkillButtons these go to positiveSpellList even without positive=1.
# SpellId.JINFAN_TYPE_SPELL_MAP (3068–3077); the two 化身 IDs are separate cases (962–963).
const EXTRA_ACTION_LANE := [135, 11117, 11196, 1203, 1258, 20346, 1447, 1481, 1552, 10050]
static var _styles: Dictionary
static var _loaded_styles := false
static var _textures: Dictionary
var overlay := &""
var restricted := false
var active_style := true
var action_lane := true
var chosen := false
var _qianlong_title := false
var xiongzi_level := -1
var _kuanggu_level := 0
var _kuanggu_title: Texture2D
var _kuanggu_title_fx: WeiYanHud.Motion
var _passive_uses := 0
static var _passive_use_badge: Texture2D
static var _gray_ink: ShaderMaterial
var _title_ink: Node2D
var _spell_lock: Sprite2D

# PlayerViewDataExtend.createSpellData reads Attribute separately from positive.
# Locked/limited/awakened describes the skill, not the button's availability.
static func style_flags(spell:int)->Array:
	if not _loaded_styles:
		_loaded_styles=true
		var data:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/local/original_pc/qingli/skill_styles.json"))
		if data is Dictionary:_styles=data
	return _styles.get(str(spell),[])

func set_model(spell:int, lit:bool, sealed:bool, dark:bool=false, selected_now:bool=false, variant:String="default")->void:
	var flags:=style_flags(spell)
	active_style=(not flags.is_empty() and int(flags[0])==1) or spell in EXTRA_ACTION_LANE
	action_lane=active_style
	var exchange:=not flags.is_empty() and bool(int(flags[1])&4096)
	restricted=sealed
	chosen=selected_now and lit and not sealed
	_qianlong_title = variant == "qianlong"
	plate=&""
	overlay=&""
	if active_style:
		plate=(&"skill_3" if chosen else &"skill_2") if lit and not sealed else &"skill_1"
		if spell in [135,11117]:plate=&"skill_2" # HuaShenSkillButton.initUI; this is a viewer button, not a cast.
		if variant=="qianlong":plate=(&"qianlong_btn_select" if chosen else &"qianlong_btn_normal") if lit and not sealed else &"qianlong_btn_gray"
		if exchange:overlay=&"skill_12" if dark else &"skill_11"
	elif variant=="qianlong":plate=&"qianlong_btn_unget"
	elif exchange:plate=&"skill_10" if dark else &"skill_9"
	queue_redraw()


func _init() -> void:
	Paint.replace_native_paint(self)
	clip_text = true # The custom-painted source title, not Godot's hidden label, defines the slot.
	add_theme_font_size_override(&"font_size", 1)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND



func _ready() -> void:
	# ActiveSkillButton:setState L402–412 and PassiveSkillButton L221–227
	# tint only sprintFont with GrayFilter; the plate and z=10 lock keep their own art.
	if _gray_ink == null:
		_gray_ink = ShaderMaterial.new()
		_gray_ink.shader = PC_TONE
		_gray_ink.set_shader_parameter(&"disabled_tone", true)
	_title_ink = Node2D.new()
	_title_ink.name = "NativeSkillTitleInk"
	add_child(_title_ink)
	_title_ink.draw.connect(_paint_title_ink)
	_spell_lock = Sprite2D.new()
	_spell_lock.name = "NativeSkillLock"
	_spell_lock.texture = _plate_texture(&"game_spellbtn_lock")
	_spell_lock.hide()
	add_child(_spell_lock)


func set_caption_art(key: String) -> void:
	if _art_key == key:
		queue_redraw()
		return
	_art_key = key
	caption_texture = null
	if BITMAPS.has(key):
		var path := CAPTIONS + "skill-%d.png" % int(BITMAPS[key])
		if ResourceLoader.exists(path, "Texture2D"):
			caption_texture = load(path) as Texture2D
	queue_redraw()


static func native_title(spell: int) -> Dictionary:
	if not _read_titles:
		_read_titles = true
		var path := NATIVE_TITLES + "catalog.json"
		if FileAccess.file_exists(path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary and parsed.get("buttons") is Dictionary:
				_native_catalog = parsed.buttons
	return _native_catalog.get(str(spell), {})


func set_native_caption_art(spell: int, variant: String, info: Dictionary) -> void:
	# Never substitute a different title/level or let an old pooled button keep its art.
	var key := "native:%d:%s" % [spell, variant]
	if _art_key != key:
		_art_key = key
		caption_texture = null
		var filename: String = info.get(variant, "")
		if not filename.is_empty() and filename == filename.get_file() and filename.ends_with(".png"):
			var path := NATIVE_TITLES + filename
			if ResourceLoader.exists(path, "Texture2D"):
				caption_texture = load(path) as Texture2D
	queue_redraw()


func set_state(lit: bool, passive: bool, picked := false) -> void:
	active_style=not passive
	action_lane=active_style
	plate=&"" if passive else (&"skill_3" if picked else (&"skill_2" if lit else &"skill_1"))
	overlay=&""
	restricted=false
	chosen=picked
	_qianlong_title=false
	queue_redraw()

static func _plate_texture(key:StringName)->Texture2D:
	if key==&"":return null
	if not _textures.has(key):
		var stem:=String(key).replace("skill_","game_spellbtn_bg") if String(key).begins_with("skill_") else String(key)
		var path:=HUD_PATH+stem+".png"
		_textures[key]=load(path) if ResourceLoader.exists(path) else null
	return _textures[key] as Texture2D

func source_size()->Vector2:
	if active_style or action_lane:return Vector2(150,80)
	var substrate:=_plate_texture(plate)
	if substrate!=null:return substrate.get_size()
	if _kuanggu_level == 2 and _kuanggu_title != null:
		return Vector2(_kuanggu_title.get_width(), 45)
	if caption_texture!=null:return caption_texture.get_size()
	return Vector2(maxf(1.0,Art.FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,30).x),Art.FONT.get_height(30))


func present_kuanggu(level: int, animate: bool) -> void:
	_kuanggu_level = level
	if level == 2 and _kuanggu_title == null:
		_kuanggu_title = WeiYanHud.Form.art("1399_3")
	if level == 2 and animate:
		if not is_instance_valid(_kuanggu_title_fx):
			var node := WeiYanHud.Motion.new()
			node.name = "SourceKuangGuTitle"
			node.z_index = 3
			add_child(node)
			if node.start(WeiYanHud.SKILL_LOOP, "play2", true): _kuanggu_title_fx = node
	elif is_instance_valid(_kuanggu_title_fx):
		_kuanggu_title_fx.hide()
		_kuanggu_title_fx.queue_free()
		_kuanggu_title_fx = null
	queue_redraw()

func present_passive_uses(count: int) -> void:
	var next := maxi(0, count)
	if next == _passive_uses:
		return
	_passive_uses = next
	if next > 0 and _passive_use_badge == null and ResourceLoader.exists(PASSIVE_USE_BADGE):
		_passive_use_badge = load(PASSIVE_USE_BADGE) as Texture2D
	queue_redraw()


func _paint_passive_uses(center: Vector2, source: Vector2, factor: float) -> void:
	# PassiveSkillButton:setCanUseCnt (L40-60). This is a separate child at z=11,
	# not part of the skill title; Cocos y=height-6 becomes screen y=6.
	if active_style or _passive_uses <= 0 or _passive_use_badge == null:
		return
	var anchor := center + Vector2(source.x * 0.5 - 6, 6 - source.y * 0.5) * factor
	draw_set_transform(anchor, 0, Vector2.ONE * factor)
	draw_texture(_passive_use_badge, -_passive_use_badge.get_size() * 0.5)
	var number := str(_passive_uses)
	var width := Art.FONT.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var baseline := (Art.FONT.get_ascent(16) - Art.FONT.get_descent(16)) * 0.5
	draw_string(Art.FONT, Vector2(-width * 0.5, baseline), number,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PASSIVE_USE_COLOR)
	draw_set_transform(Vector2.ZERO)


func _paint_plate(key:StringName, center:Vector2, factor:float, tint:Color)->void:
	var tex:=_plate_texture(key)
	if tex!=null:
		var span:=tex.get_size()*factor
		draw_texture_rect(tex,Rect2(center-span*0.5,span),false,tint)


func _draw() -> void:
	# One source-space scale for both classes; a smaller passive plate must NOT enlarge its lettering.
	var source := source_size()
	var factor := minf(size.x / source.x, size.y / source.y)
	var center := size * 0.5
	var tint := Color.WHITE
	_paint_plate(plate,center,factor,tint)
	var badge:=_plate_texture(overlay)
	if badge!=null:
		# Source aligns to the badge's OWN half-size from the button bottom-left.
		var offset:Vector2=(badge.get_size()-source)*0.5+Vector2(10,20)
		_paint_plate(overlay,center+Vector2(offset.x,-offset.y)*factor,factor,tint)
	# ActiveSkillButton.lua 59/77,345/360/376. Paint the label at 30 native units
	# or the bitmap at its original dimensions; scale the node, never fit the word.
	var dy := 7.0 if active_style else 0.0
	if active_style and _qianlong_title and caption_texture != null: dy -= 6.0
	var caption_center := center - Vector2(0, dy * factor)
	var label_scale := factor * (1.2 if chosen and active_style and not restricted else 1.0)
	_title_ink.position = caption_center
	_title_ink.scale = Vector2.ONE * label_scale
	_title_ink.material = _gray_ink if restricted else null
	_title_ink.visible = not is_instance_valid(_kuanggu_title_fx)
	if _title_ink.visible:
		_title_ink.queue_redraw()
	# The lock anchors to the native button, not a variant title offset.
	_spell_lock.position = center - Vector2(0, (7.0 if active_style else 0.0) * factor)
	_spell_lock.scale = Vector2.ONE * factor
	_spell_lock.visible = restricted
	if is_instance_valid(_kuanggu_title_fx):
		# PassiveSkillButton:148–153. The 45-high button anchors the 74-high
		# authored title at its exact centre instead of enlarging the rail.
		_kuanggu_title_fx.position = caption_center
		_kuanggu_title_fx.scale = Vector2.ONE * factor
	_paint_passive_uses(center, source, factor)
	if has_focus(true):
		draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), Color("#fff2bc"), false, 2.0)


func _paint_title_ink() -> void:
	var title := _kuanggu_title if _kuanggu_level == 2 and _kuanggu_title != null else caption_texture
	if title != null:
		_title_ink.draw_texture(title, -title.get_size() * 0.5)
	else:
		var span := Art.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var baseline := (Art.FONT.get_ascent(30) - Art.FONT.get_descent(30)) * 0.5
		_title_ink.draw_string(Art.FONT, Vector2(-span * 0.5, baseline), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 30, CAPTION_COLOR)
