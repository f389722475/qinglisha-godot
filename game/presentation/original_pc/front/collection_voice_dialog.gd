extends Control
## Native CharacterSoundDlg: current mode/skin, individually playable local takes.
const ART := "lobby/collection_voice/"
const STOCK := "res://assets/local/original_pc/hero_voices/"
const CLIPS := "voice-local-extra.zip"
const AUDIO_KEY := "voice-list.json"
const BTN := Vector2(50,49)
static var _config: Dictionary

var _app: Control
var _audio: AudioStreamPlayer
var _shade: ColorRect
var _panel: NinePatchRect
var _heading: Label
var _scroll: ScrollContainer
var _list: VBoxContainer
var _dismiss: Callable
var _inside_press := false
var _active: Button
var _bundle: ZIPReader
var _poster: Dictionary = {}


static func available(base: String) -> bool:
	return FileAccess.file_exists(base+ART+AUDIO_KEY) and ResourceLoader.exists(base+ART+"chr_spell_list_btn.png","Texture2D")


static func _source(base: String) -> Dictionary:
	if _config.is_empty() and available(base):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(base+ART+AUDIO_KEY))
		if parsed is Dictionary and parsed.get("skills") is Dictionary and parsed.get("characters") is Dictionary:
			_config = parsed
	return _config


static func groups(base: String, cid: int, skin: String) -> Array[Dictionary]:
	var data := _source(base)
	var group_rows: Array[Dictionary] = []
	if data.is_empty(): return group_rows
	var owner := str(cid)
	var selected := "0" if skin.is_empty() else skin
	var ids: Array = data.characters.get(owner,[])
	for token in ids:
		var spell := str(int(token))
		var routes: Dictionary = data.skills.get(spell,{})
		var candidate: Dictionary = routes.get(selected,{})
		var rows: Array = candidate.get(owner,candidate.get("0",[]) if selected!="0" else [])
		var from_skin := selected!="0" and not rows.is_empty()
		if not routes.has(selected):
			rows = routes.get("0",{}).get(owner,[])
		if not rows.is_empty():
			var group := {"kind":"skill","spell":spell,"title":data.names.get(spell,"技能 #"+spell),"rows":[]}
			for row: Array in rows: group.rows.append(_sample("skill",row,from_skin))
			group_rows.append(group)
	for kind: String in ["dead","victory"]:
		var routes: Dictionary = data.get(kind,{})
		var takes: Dictionary = routes.get(selected,{})
		var row: Array = takes.get(owner,takes.get("0",[]) if selected!="0" else [])
		var from_skin := selected!="0" and not row.is_empty()
		if not routes.has(selected):
			row = routes.get("0",{}).get(owner,[])
		if not row.is_empty():
			group_rows.append({"kind":kind,"spell":kind,"title":"阵亡台词" if kind=="dead" else "胜利台词",
				"rows":[_sample(kind,row,from_skin)]})
	return group_rows


static func _sample(kind: String, row: Array, from_skin: bool) -> Dictionary:
	return {"kind":kind,"file":str(row[0]),"text":str(row[1]),"store":int(row[2]),"skin":from_skin}


func setup(app: Control, bus: AudioStreamPlayer, cid: int, skin: String, caption: String, dismiss: Callable) -> void:
	_app = app
	_audio = bus
	_dismiss = dismiss
	mouse_filter = MOUSE_FILTER_IGNORE
	_audio.finished.connect(_sync_playback)
	_shade = ColorRect.new()
	_shade.color = Color(0,0,0,200.0/255.0) # CharacterSoundDlg:97
	_shade.mouse_filter = MOUSE_FILTER_STOP
	_shade.gui_input.connect(_on_shade)
	add_child(_shade)
	_panel = NinePatchRect.new()
	_panel.name = "CollectionVoicePanel"
	_panel.texture = load(app.BASE+ART+"public-dialog-bg.png")
	_panel.patch_margin_left = 85
	_panel.patch_margin_right = 85
	_panel.patch_margin_top = 85
	_panel.patch_margin_bottom = 85
	_panel.mouse_filter = MOUSE_FILTER_STOP
	add_child(_panel)
	_heading = _app._label(_panel,"武将台词 · "+caption,29,Vector2.ZERO,Vector2(480,50))
	_heading.name = "CollectionVoiceHeading"
	_heading.add_theme_color_override("font_color",Color("#49351f"))
	_heading.add_theme_constant_override("outline_size",0)
	_scroll = ScrollContainer.new()
	_scroll.name = "CollectionVoiceScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_panel.add_child(_scroll)
	var padding := MarginContainer.new()
	padding.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	padding.add_theme_constant_override("margin_left",12)
	padding.add_theme_constant_override("margin_right",12)
	_scroll.add_child(padding)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation",7)
	padding.add_child(_list)
	var rows := groups(_app.BASE,cid,skin)
	if rows.is_empty():
		var missing: Label = _app._label(_list,"原包没有此版本的台词条目。",22,Vector2.ZERO,Vector2(340,58))
		missing.custom_minimum_size.y = 58
	for group: Dictionary in rows: _group(group)


func relayout(area: Rect2) -> void:
	_shade.position = area.position
	_shade.size = area.size
	_panel.size = (area.size*0.70).floor() # CharacterSoundDlg:17–23
	_panel.position = area.get_center()-_panel.size/2
	_heading.size.x = _panel.size.x-70
	_heading.position = Vector2(35,18)
	_scroll.position = Vector2(20,63)
	_scroll.size = _panel.size-Vector2(40,100) # CharacterSoundDlg:22–23


func _group(group: Dictionary) -> void:
	var heading := Control.new()
	heading.custom_minimum_size.y = 30
	heading.mouse_filter = MOUSE_FILTER_IGNORE
	_list.add_child(heading)
	var ornament := _app._tex(heading,ART+"game_hist_fengexian.png",Vector2(232,15),Vector2(464,32)) as TextureRect
	ornament.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var label: Label = _app._label(heading,group.title,23,Vector2(232,15),Vector2(355,36))
	label.name = "CollectionVoiceTitle_"+group.spell
	label.add_theme_color_override("font_color",Color("#49351f"))
	label.add_theme_color_override("font_outline_color",Color("#b9a887"))
	var align := func()->void:
		ornament.position.x = (heading.size.x-ornament.size.x)/2
		label.position.x = (heading.size.x-label.size.x)/2
	heading.resized.connect(align)
	align.call()
	var samples: Array = group.rows
	for i in range(0,samples.size(),2):
		var band := HBoxContainer.new()
		band.add_theme_constant_override("separation",12)
		band.custom_minimum_size.y = 79
		_list.add_child(band)
		_tile(band,samples[i],group.spell,i+1)
		if i+1<samples.size():
			_tile(band,samples[i+1],group.spell,i+2)
		else:
			var gap := Control.new()
			gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gap.mouse_filter = MOUSE_FILTER_IGNORE
			band.add_child(gap)


func _tile(parent: Control, row: Dictionary, group: String, index: int) -> void:
	var tile := Control.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(tile)
	var tray := NinePatchRect.new()
	tray.texture = load(_app.BASE+ART+"chr_spell_text_bg_1.png")
	tray.patch_margin_left = 23
	tray.patch_margin_right = 23
	tray.mouse_filter = MOUSE_FILTER_IGNORE
	tile.add_child(tray)
	var available_clip := _audio_available(row)
	var play := _app._image_button(tile,"CollectionTake_%s_%d"%[group,index],
		"播放第 %d 条台词"% index,ART+("chr_spell_voice_2.png" if row.skin else "chr_spell_voice.png"),
		Vector2(34,39),BTN,_play.bind(row,"%s_%d"%[group,index])) as Button
	play.set_meta("native_clip",row.duplicate())
	play.disabled = not available_clip
	play.tooltip_text = "播放本机录音" if available_clip else "本机未安装这条录音"
	if not available_clip: play.modulate = Color(0.58,0.55,0.53,0.85)
	var line := RichTextLabel.new()
	line.name = "CollectionLine_%s_%d"%[group,index]
	line.text = str(row.text) if not str(row.text).is_empty() else "未获取到台词"
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.scroll_active = false
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_theme_font_override("normal_font", load(_app.FONT))
	line.add_theme_font_size_override("normal_font_size",22)
	line.add_theme_color_override("default_color",Color("#eee3c6"))
	line.position = Vector2(71,1)
	tile.add_child(line)
	if not available_clip:
		var small: Label = _app._label(tile,"无录音",13,Vector2(34,68),Vector2(60,17))
		small.add_theme_color_override("font_color",Color("#d0baa0"))
	var fit := func()->void:
		tray.size = Vector2(tile.size.x,77)
		line.size = Vector2(maxf(0,tile.size.x-82),77)
	tile.resized.connect(fit)
	fit.call()


func _audio_available(row: Dictionary) -> bool:
	match int(row.store):
		1: return ResourceLoader.exists(STOCK+row.file+".mp3","AudioStreamMP3")
		2: return FileAccess.file_exists(_app.BASE+ART+CLIPS)
	return false


func _play(row: Dictionary, key: String) -> void:
	if _audio.volume_linear<=0.0 or not _audio_available(row): return
	var audio: AudioStream
	if int(row.store)==1:
		audio = load(STOCK+row.file+".mp3")
	elif int(row.store)==2:
		if _bundle==null:
			_bundle = ZIPReader.new()
			if _bundle.open(_app.BASE+ART+CLIPS)!=OK:
				_bundle = null
				return
		var member := "%s/%s.mp3"%[row.kind,row.file]
		if _bundle.file_exists(member):
			audio = AudioStreamMP3.load_from_buffer(_bundle.read_file(member))
	if audio==null: return
	_audio.stop()
	_sync_playback()
	_active = find_child("CollectionTake_"+key,true,false) as Button
	_poster = row.duplicate()
	_audio.stream = audio
	_audio.play()
	if is_instance_valid(_active): _active.modulate = Color("#fff6a7")


func _sync_playback() -> void:
	if is_instance_valid(_active): _active.modulate = Color.WHITE
	_active = null


func _on_shade(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			_inside_press = true
		else:
			var dismiss: bool = _inside_press and not event.canceled and not _panel.get_rect().has_point(_shade.position+event.position)
			_inside_press = false
			if dismiss:
				_shade.accept_event()
				_dismiss.call()


func _exit_tree() -> void:
	if is_instance_valid(_audio): _audio.stop()
	if _bundle!=null: _bundle.close()
