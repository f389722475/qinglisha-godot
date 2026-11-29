extends Control
## PlayerInfo's isSingleModeRun() layout: no online profile, rank or fabricated player stats.
const A:=preload("res://presentation/original_pc/table/portrait_art.gd")
const C:=preload("res://content/identity_catalog.gd")
const Text:=preload("res://content/pc_hero_skill_text.gd")
const GZ:=preload("res://content/country_catalog.gd")
const GZArt:=preload("res://presentation/original_pc/country/country_art.gd")
const PC:=preload("res://appearance/pc_skin_catalog.gd")
const Faces:=preload("res://appearance/skin_library.gd")
const Form:=preload("res://content/pc_hero_batch01.gd")
const P:=preload("res://application/client_preferences.gd")
const Outfit:=preload("res://appearance/pc_cuifu_portrait.gd")
const CAMPS:={"魏":"wei","蜀":"shu","吴":"wu","群":"qun","神":"shen","野":"ye","魔":"mo"}
signal skin_requested
var panel:=Control.new()
var spell_text:=RichTextLabel.new()

func present(player:Dictionary,own:bool,mode:String)->void:
	name="PCPlayerInfo";mouse_filter=MOUSE_FILTER_IGNORE
	var paper:=Vector2(906,450)
	panel.mouse_filter=MOUSE_FILTER_STOP;panel.name="Dialog"
	A.mount(self,panel,Vector2.ZERO,paper)
	resized.connect(func()->void:panel.position=(size-paper)*0.5)
	A.nine(panel,"public-dialog-bg",Vector2.ZERO,paper)
	A.nine(panel,"pub_dlg_content_bg",Vector2(42,45),Vector2(822,360))
	var pair:=player.has("gz_revealed")
	var profile:=C.player_profile(player)
	var hero:=str(player.get("hero",""))
	var rows:Array=[]
	var label_key:="pinfo_sp_gz" if pair else ("pinfo_sp_happy1v2" if "landlord" in mode or "doudizhu" in mode else "pinfo_sp_shenfen")
	if pair:
		for i in 2:
			var key:=str(player.get(["gz_main","gz_vice"][i],""))
			var cp:=Form.profile(Form.key(PC.native_id(key))) if not key.is_empty() else {}
			var img:=GZArt.face(key) if not key.is_empty() else null
			_card(Vector2(84+i*143,126),0.85,cp.get("faction",""),GZ.name_for(key),img,0,false,key)
			if not key.is_empty():rows.append_array(_spells(cp))
	else:
		var chosen:String=P.live().skin_for(hero)
		var slot:=int(player.get("xishang_scene",0)) if PC.native_id(hero)==860 and chosen.is_empty() else 0
		var can_change:bool=own and not PC.variants(hero).is_empty() and not A.is_dressing(PC.native_id(hero))
		_card(Vector2(84,108.5),1.0,profile.get("faction",""),profile.get("name","未知"),Faces.portrait(hero,chosen),slot,can_change,hero)
		rows=_spells(profile)
		if rows.is_empty() and not str(player.get("skill_description","")).is_empty():rows.append(["",player.skill_description])
	var at:=Vector2(42+36+20+(298 if pair else 175),60)
	A.mount(panel,spell_text,at,Vector2(906-at.x-78,310))
	spell_text.name="PublicSkills";spell_text.mouse_filter=MOUSE_FILTER_STOP
	spell_text.context_menu_enabled=false
	var font:=FontVariation.new();font.base_font=A.HUD.FONT;font.spacing_glyph=-2
	spell_text.add_theme_font_override("normal_font",font)
	spell_text.add_theme_font_size_override("normal_font_size",24)
	spell_text.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	spell_text.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	spell_text.add_theme_constant_override("line_separation",1)
	spell_text.get_v_scroll_bar().self_modulate.a=0 # No Godot chrome; wheel/touch scrolling remains active.
	_group(label_key,rows)
	var gear:Array=[]
	for key:String in ["weapon","armor","offensive_mount","defensive_mount","treasure"]:
		var eq:Variant=player.get(key)
		if eq is Dictionary and not eq.is_empty():
			var typ:=str(eq.get("type",""));if not typ.is_empty():gear.append([C.card_name(typ),C.card_description(typ)])
	_group("pinfo_equip",gear)
	var judges:Array=[]
	for marker:Dictionary in player.get("judgment",[]):
		var card:Dictionary=marker.get("card",{})
		var typ:=str(card.get("type",""))
		if not typ.is_empty():judges.append([C.card_name(typ),C.card_description(typ)])
	_group("pinfo_judge",judges)

func _spells(profile:Dictionary)->Array:
	var rows:Array=[];var ids:Array=profile.get("spell_ids",[]);var names:Array=profile.get("skill_names",[])
	for i in mini(ids.size(),names.size()):
		rows.append([names[i],Text.DESCRIPTIONS.get(int(ids[i]),"")])
	if rows.is_empty() and not str(profile.get("skill_name","")).is_empty():rows.append([profile.skill_name,profile.get("desc","")])
	return rows

func _group(key:String,rows:Array)->void:
	if rows.is_empty():return
	if spell_text.get_total_character_count()>0:spell_text.newline()
	var tex:=A.texture(key)
	if tex!=null:spell_text.add_image(tex);spell_text.newline()
	for row:Array in rows:
		if not str(row[0]).is_empty():
			spell_text.push_color(Color("f9d547"));spell_text.add_text("【%s】 "%row[0]);spell_text.pop()
		spell_text.push_color(Color("fff1d3"));spell_text.add_text(str(row[1]));spell_text.pop();spell_text.newline()

func _card(at:Vector2,zoom:float,faction:String,who:String,face:Texture2D,outfit:int,can_change:bool,hero:String)->void:
	var plate:=Control.new();plate.mouse_filter=MOUSE_FILTER_IGNORE
	A.mount(panel,plate,at,Vector2(175,233));plate.scale=Vector2.ONE*zoom
	var frm:="original_pc/avatar_cards/chara_face_frame_"+str(CAMPS.get(faction,"unknow"))+".png"
	A.pic(plate,A.Res.get_local(frm) as Texture2D,Vector2.ZERO)
	if face!=null:A.pic(plate,face,plate.size-Vector2(5,5)-face.get_size())
	if outfit in [1,2,3]:
		var rig:=Outfit.new();plate.add_child(rig)
		if rig.configure(outfit):
			rig.position=plate.size-Vector2(5,5)-rig.size;rig.set_frame_faction(faction)
			rig.set_playback_enabled(P.live().motion=="full")
		else:rig.queue_free()
	for i in who.length():A.label(plate,who[i],Vector2(2,30+i*21),Vector2(28,29),23)
	if can_change:
		var icon:=A.texture("clk_change_skin")
		var b:=A.hit(plate,"ChangeSkin","换肤",icon,(plate.size-icon.get_size())*0.5,icon.get_size())
		b.pressed.connect(skin_requested.emit)
		var cnt:=Faces.variants(hero).size()
		var bg:=A.texture("warr_skin_cnt_bg")
		var foot:=A.pic(plate,bg,Vector2(56,201));foot.flip_h=true
		A.pic(plate,A.texture("warr_skin_ic1"),Vector2(64,200))
		A.label(plate,"%d/%d"%[cnt,cnt],Vector2(98,198),Vector2(67,31),20,Color("fff35d"))
