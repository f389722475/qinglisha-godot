extends Control
## Local military draft. CharaFace art and the existing native roster browser, not the legacy identity picker.
signal chosen(hero: String)
signal replay_requested
signal back_requested
const Ui := preload("res://presentation/original_pc/front/army_opening_ui.gd")
const Header := preload("res://presentation/original_pc/front/army_opening_header.gd")
const Roster := preload("res://presentation/original_pc/table/military_roster_bar.gd")
const Plate := preload("res://presentation/original_pc/hand/decision_button.gd")
const Hud := preload("res://presentation/original_pc/hud/hud_art.gd")
const Generals := preload("res://content/pc_hero_batch01.gd")
const Local := preload("res://appearance/local_resources.gd")
const Prefs := preload("res://application/client_preferences.gd")
const ChrTip := preload("res://presentation/original_pc/hud/character_tip.gd")
const VOICE_INDEX := "original_pc/army_draft/voice-index.json"
const LOCAL_REPLACEMENTS := 1 # Offline entitlement, not an inventory item or server count.
const SELECT_ART := "original_pc/cuifu_dialog/"
const CARD_SIZE := Vector2(175, 233)
# SelectCharacter clips the horizontal strip. 群英杀 BuildOfficialCandidateRow
# confirms the 250-wide pitch and the left origin.
const CANDIDATE_PITCH := 250
const CANDIDATE_INSET := 47.5
const CANDIDATE_TOP := 38.5
const CANDIDATE_HEIGHT := 310.0
const SURE_OFFSET := Vector2(0, 60) # UICharacterSelCard:348; Cocos Y-up.
const PRESS_FADE := 0.4 # SelectCharacter:2347,3445.

# Keep the selection treatment local to the draft. AvatarCard is also used
# by rule-driven in-match choices which have different confirmation semantics.
class DraftCard extends "res://presentation/original_pc/table/avatar_card.gd":
	signal zoom_changed
	var card_hp := 0
	var fixed_size := false

	func select_face(on: bool, animate := true) -> void:
		if fixed_size:
			_apply_zoom(1.0)
		else:
			super.select_face(on, animate)

	var surround: Texture2D
	var pip: Texture2D

	func _draw() -> void:
		var fit := paint_scale()
		var center := size/2
		if surround:
			var ext := surround.get_size()*fit
			draw_texture_rect(surround,Rect2(center-ext/2-Vector2(0,8*fit),ext),false)
		super._draw()
		if pip:
			var edge := center-CARD_SIZE*fit/2
			for i in mini(card_hp,5):
				draw_texture_rect(pip,Rect2(edge+Vector2(9,209-19*i)*fit,Vector2(18,17)*fit),false)


	func _apply_zoom(value: float) -> void:
		super._apply_zoom(value)
		zoom_changed.emit()

	func paint_scale() -> float:
		return minf(size.x / CARD_SIZE.x, size.y / CARD_SIZE.y) * _zoom
var replay_available := false
var seed_value := 1
var reserved_lord := ""
var self_role := ""
var _offers: Array[String] = []
var _reserve: Array = []
var _draft_rng := RandomNumberGenerator.new()
var _voice_rng := RandomNumberGenerator.new()
var _voice_index: Dictionary = {}
var _candidate_voice := AudioStreamPlayer.new()
var _candidate_tip: ChrTip
var _reroll_left := LOCAL_REPLACEMENTS
var _reroll_caption: Label
var _selected := ""
var _free := false
var _bar := Roster.new()
var _band := ColorRect.new()
var _clock := Ui.TimeBar.new()
var _prompt: RichTextLabel
var _lane := Ui.OpeningLane.new()
var _card_content := Control.new()
var _row := HBoxContainer.new()
var _toolbar := HBoxContainer.new()
var _ok: Button
var _free_button: TextureButton
var _heading := TextureRect.new()
var _selected_card: DraftCard
var _committing := false
var _selection_art: Node2D
var _art_players: Array[AnimationPlayer] = []
var _flash: ColorRect
var _flash_tween: Tween

func _ready()->void:
	Ui.background(self)
	_draft_rng.seed=seed_value
	_reserve=Generals.roster(Generals.REVISION_B5_V1).duplicate()
	_reserve.erase(reserved_lord)
	for i in mini(5,_reserve.size()):_offers.append(_reserve.pop_at(_draft_rng.randi_range(0,_reserve.size()-1)))
	_candidate_voice.name="ArmyCandidateVoice"
	add_child(_candidate_voice)
	Prefs.live().audio_changed.connect(_sync_candidate_audio)
	_sync_candidate_audio()
	var path := Local.path_for(VOICE_INDEX)
	if FileAccess.file_exists(path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary: _voice_index=data
	_band.name = "NativeGeneralBand"
	_band.color = Color8(0,0,0,90)
	_band.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_band)
	_heading.texture=Local.get_local("original_pc/army_draft/game_sel_chr_list_header.png")
	_heading.mouse_filter=MOUSE_FILTER_IGNORE;_heading.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_heading.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;add_child(_heading)
	Ui.label(_heading,"CandidateSection","可选武将",24,Rect2(3,0,200,30),Ui.INK,HORIZONTAL_ALIGNMENT_LEFT)
	_prompt = RichTextLabel.new()
	_prompt.name = "DraftIdentityPrompt"
	_prompt.mouse_filter = MOUSE_FILTER_IGNORE
	_prompt.add_theme_font_override("normal_font",Hud.FONT)
	_prompt.add_theme_font_size_override("normal_font_size",24)
	_prompt.add_theme_color_override("default_color",Ui.PAPER)
	_prompt.add_theme_color_override("font_outline_color",Color("#302925"))
	_prompt.add_theme_constant_override("outline_size",3)
	_prompt.push_paragraph(HORIZONTAL_ALIGNMENT_CENTER)
	if Header.ROLE_NAMES.has(self_role):
		_prompt.add_text("你的身份是 ")
		_prompt.push_color(Header.ROLE_COLORS[self_role])
		_prompt.add_text(Header.ROLE_NAMES[self_role])
		_prompt.pop()
		_prompt.add_text("，")
	_prompt.add_text("请选择你的武将")
	_prompt.pop()
	add_child(_prompt)
	add_child(_clock)
	_reroll_caption=Ui.label(self,"ArmyRerollCount","",22,Rect2(0,0,158,34),Ui.INK)
	_clock.name = "NativeDraftTimeBar"
	_clock.begin(30000)
	add_child(_bar);_bar.hide();_bar.configure([],{},reserved_lord);_bar.page_changed.connect(_refresh)
	_lane.name = "ArmyCandidateLane"
	add_child(_lane)
	_card_content.mouse_filter = MOUSE_FILTER_IGNORE
	_lane.add_child(_card_content)
	_card_content.add_child(_row)
	_lane.pan_started.connect(_on_pan_started)
	_row.item_rect_changed.connect(_place_selection)
	add_child(_toolbar);_toolbar.alignment=BoxContainer.ALIGNMENT_CENTER
	_toolbar.add_theme_constant_override("separation",20)
	_button("返回","PickerBack",back_requested.emit)
	_free_button=TextureButton.new();_free_button.name="FreeChoose";_free_button.accessibility_name="自由选将"
	_free_button.texture_normal=Local.get_local("original_pc/army_draft/change_chr_free.png")
	_free_button.ignore_texture_size=true;_free_button.stretch_mode=TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_free_button.custom_minimum_size=Vector2(62,58);_toolbar.add_child(_free_button);_free_button.pressed.connect(_switch_pool)
	_ok=_button("确定","ConfirmGeneral",_confirm)
	_button("录像","LastReplay",replay_requested.emit).disabled=not replay_available
	resized.connect(_arrange)
	visibility_changed.connect(_sync_selection_motion)
	Prefs.live().motion_changed.connect(_sync_selection_motion)
	_arrange();_refresh()

func _button(words:String,id:String,callback:Callable)->Button:
	var b:=Plate.new();b.name=id;b.text=words;b.set_art(id=="ConfirmGeneral",&"");b.tooltip_text=""
	_toolbar.add_child(b);b.pressed.connect(callback);return b

func _switch_pool()->void:
	_free=not _free;_selected="";_bar.visible=_free
	_lane.scroll_horizontal = 0
	_arrange();_refresh()

func _refresh()->void:
	if _ok==null:return
	_clear_feedback()
	_selected_card=null
	for c in _row.get_children():_row.remove_child(c);c.queue_free()
	_selected="";_ok.disabled=true
	for k:String in (_bar.displayed() if _free else _offers):
		_mount_card(k)
	_size_cards()
	_sync_reroll_caption()


func _mount_card(hero: String) -> DraftCard:
	var card := DraftCard.new()
	card.name = "Hero_" + hero
	card.fixed_size = not _free
	if card.fixed_size: card._zoom = 1.0
	card.configure(int(hero.trim_prefix("pc_hero_")), hero)
	card.surround = Local.get_local(Ui.DRAFT + "game_chr_bg_selectable.png") as Texture2D
	card.pip = Local.get_local("original_pc/player/game_blood_green.png") as Texture2D
	card.card_hp = int(Generals.profile(hero).get("hp", 0))
	card.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	_row.add_child(card)
	card.button_down.connect(_card_down.bind(card))
	card.pressed.connect(_pick.bind(card))
	card.item_rect_changed.connect(_place_selection)
	card.zoom_changed.connect(_place_selection)
	if not _free and _reroll_left > 0 and not _reserve.is_empty():
		_add_reroll(card)
	return card


func _add_reroll(card: DraftCard) -> void:
	var button := TextureButton.new()
	button.name="Reroll_"+card.option_id
	button.accessibility_name="换将"
	button.ignore_texture_size=true
	button.stretch_mode=TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.texture_normal=Local.get_local(Ui.DRAFT+"change_chr.png") as Texture2D
	if button.texture_normal==null:
		button.free()
		return
	card.add_child(button)
	var anchor:=func()->void:
		var fit:float=card.paint_scale()
		button.size=button.texture_normal.get_size()*fit
		button.position=card.size*0.5+Vector2(89,-116)*fit-button.size*0.5
	card.resized.connect(anchor)
	card.zoom_changed.connect(anchor)
	anchor.call()
	button.pressed.connect(_reroll.bind(card.option_id))


func _reroll(hero: String) -> void:
	if _lane.blocks_card() or _free or _committing or _reroll_left<=0 or _reserve.is_empty() or Time.get_ticks_msec()>=_clock.deadline_ms:return
	var slot := _offers.find(hero)
	if slot<0:return
	_offers[slot]=_reserve.pop_at(_draft_rng.randi_range(0,_reserve.size()-1))
	_reroll_left -= 1
	if _selected == hero:
		_clear_feedback()
		_selected = ""
		_selected_card = null
		_ok.disabled = true
	var old := _row.get_child(slot) as DraftCard
	_row.remove_child(old)
	old.queue_free()
	var replacement := _mount_card(_offers[slot])
	_row.move_child(replacement, slot)
	if _reroll_left == 0 or _reserve.is_empty():
		for card: DraftCard in _row.get_children():
			var reroll := card.get_node_or_null("Reroll_" + card.option_id) as TextureButton
			if reroll != null:
				reroll.hide()
				reroll.disabled = true
	_size_cards()
	_sync_reroll_caption()


func _sync_reroll_caption() -> void:
	_reroll_caption.visible=not _free
	_reroll_caption.text="可换将次数 %d" % _reroll_left


func _sync_candidate_audio() -> void:
	_candidate_voice.volume_linear=Prefs.live().audio_level("voice")/100.0
	if _candidate_voice.volume_linear<=0.0: _candidate_voice.stop()


func _tip_anchor() -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * (
		_selected_card.get_global_transform_with_canvas() * (_selected_card.size * 0.5))


func _on_pan_started() -> void:
	_clear_flash()
	_clear_candidate_feedback()


func _show_candidate_tip(card: DraftCard) -> void:
	var key:=str(card.hero_id)
	var brief:String=ChrTip.source_data(key).get("brief","")
	if brief.is_empty():return
	_candidate_tip=ChrTip.new()
	_candidate_tip.name="ArmyChrTip"
	_candidate_tip.z_index=10
	add_child(_candidate_tip)
	_candidate_tip.configure(brief,_tip_anchor(),Rect2(Vector2.ZERO,size))
	var takes:Array=_voice_index.get(key,[])
	if not takes.is_empty() and _candidate_voice.volume_linear>0.0:
		var stream:=Local.get_local(str(takes[_voice_rng.randi_range(0,takes.size()-1)])) as AudioStream
		if stream!=null:
			_candidate_voice.stream=stream
			_candidate_voice.play()


func _clear_candidate_feedback() -> void:
	if _candidate_tip!=null:
		remove_child(_candidate_tip)
		_candidate_tip.queue_free()
		_candidate_tip=null
	_candidate_voice.stop()
	_candidate_voice.stream=null


func _input(event: InputEvent) -> void:
	if _candidate_tip==null or not is_visible_in_tree():return
	if (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed
			or event.is_action_pressed("ui_cancel") and not event.is_echo()):
		_clear_candidate_feedback()


func _pick(card: DraftCard) -> void:
	if _committing or _lane.blocks_card():
		return
	if card == _selected_card:
		_confirm()
		return
	_clear_flash()
	_clear_candidate_feedback()
	_selected_card=card
	_selected=card.option_id
	_ok.disabled=false
	var animate: bool = Prefs.live().motion == "full"
	for c: DraftCard in _row.get_children():
		c.select_face(c == card, animate)
	_prepare_selection_art()
	_place_selection()
	_sync_selection_motion()
	_show_candidate_tip(card)

func _confirm() -> void:
	if _selected.is_empty() or _committing:
		return
	_committing = true
	_ok.disabled = true
	_clear_feedback()
	chosen.emit(_selected)

func _prepare_selection_art() -> void:
	if _selection_art != null:
		return
	_selection_art = Node2D.new()
	_selection_art.name = "OriginalPCDraftSelection"
	_selection_art.z_index = 1
	_card_content.add_child(_selection_art)
	var rim := _mount_clip("XuanZeWuJiang1", "SelectedRim", _selection_art)
	# The native confirmation animation is a child of the rim, not a second button.
	var sure := _mount_clip("QueRenAnNiu1", "SelectedSure", rim if rim != null else _selection_art)
	if sure != null:
		sure.position = SURE_OFFSET
	_flash = ColorRect.new()
	_flash.name = "SelectedPressFlash"
	_flash.position = -CARD_SIZE * 0.5
	_flash.size = CARD_SIZE
	_flash.color = Color.WHITE
	_flash.z_index = 1
	_flash.mouse_filter = MOUSE_FILTER_IGNORE
	_flash.hide()
	_selection_art.add_child(_flash)

func _mount_clip(key: String, label: String, parent: Node2D) -> Node2D:
	var scene := Local.get_local(SELECT_ART + key + ".tscn") as PackedScene
	if scene == null:
		return null # The normal picker and both confirmation routes still work.
	var clip := scene.instantiate() as Node2D
	clip.name = label
	parent.add_child(clip)
	_art_players.append(clip.get_node("AnimationPlayer") as AnimationPlayer)
	return clip

func _place_selection() -> void:
	if _selection_art == null or _selected_card == null:
		return
	_selection_art.position = _row.position + _selected_card.position + _selected_card.size * 0.5
	_selection_art.scale = Vector2.ONE * _selected_card.paint_scale()

func _card_down(card: DraftCard) -> void:
	_clear_flash()
	if _committing or _lane.blocks_card() or card != _selected_card or _flash == null or Prefs.live().motion != "full":
		return
	_flash.modulate.a = 1.0
	_flash.show()
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, ^"modulate:a", 0.0, PRESS_FADE)
	_flash_tween.tween_callback(_flash.hide)

func _clear_flash() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = null
	if _flash != null:
		_flash.hide()

func _clear_feedback() -> void:
	_clear_candidate_feedback()
	_clear_flash()
	if _selection_art == null:
		return
	_selection_art.hide()
	for player: AnimationPlayer in _art_players:
		player.pause()

func _sync_selection_motion() -> void:
	if _selection_art == null:
		return
	if _selected_card == null or not is_visible_in_tree() or _committing:
		_clear_feedback()
		return
	_selection_art.show()
	if Prefs.live().motion == "full":
		for player: AnimationPlayer in _art_players:
			if not player.is_playing():
				player.play(&"native")
				player.advance(0.0)
	else:
		_clear_flash()
		for c: DraftCard in _row.get_children():
			c.select_face(c == _selected_card, false)
		for player: AnimationPlayer in _art_players:
			player.play(&"native")
			player.seek(0.23, true) # Keep a readable original still; no looping motion.
			player.pause()

func _exit_tree() -> void:
	_clear_feedback()


func _process(_dt: float) -> void:
	if _committing or _clock.deadline_ms<0 or Time.get_ticks_msec()<_clock.deadline_ms: return
	if _selected.is_empty() and not _offers.is_empty(): _selected = _offers[0]
	_confirm()


func _size_cards()->void:
	var n := maxi(1, _row.get_child_count())
	if _free:
		var width := maxf(1.0, _lane.size.x)
		_card_content.custom_minimum_size = Vector2(width, _lane.size.y)
		_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_row.add_theme_constant_override("separation", 28)
		_row.position = Vector2.ZERO
		var w := clampf((width - 28.0 * (n - 1)) / n, 1.0, 215.0)
		for card: Control in _row.get_children():
			card.custom_minimum_size = Vector2(w, minf(244.0, w * CARD_SIZE.y / CARD_SIZE.x))
		_row.size = Vector2(width, _lane.size.y)
	else:
		_card_content.custom_minimum_size = Vector2(CANDIDATE_PITCH * n + 20, CANDIDATE_HEIGHT)
		_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		_row.add_theme_constant_override("separation", CANDIDATE_PITCH - int(CARD_SIZE.x))
		_row.position = Vector2(CANDIDATE_INSET, CANDIDATE_TOP)
		for card: Control in _row.get_children(): card.custom_minimum_size = CARD_SIZE
		_row.size = Vector2(CANDIDATE_PITCH * (n - 1) + CARD_SIZE.x, CARD_SIZE.y)


func _arrange()->void:
	if size.x<1.0 or size.y<1.0: return
	var bottom := size.y-120
	var top := bottom-310
	_heading.position = Vector2(25,top-30)
	_heading.size = Vector2(206,30)
	_band.position = Vector2(25,top)
	_band.size = Vector2(size.x-25,310)
	_bar.position = Vector2(25,top+5)
	_bar.size = Vector2(size.x-50,47)
	_lane.position = Vector2(25, top + (64 if _free else 0))
	_lane.size = Vector2(maxf(1.0, size.x - (50 if _free else 25)), 244 if _free else CANDIDATE_HEIGHT)
	_clock.position = Vector2((size.x-Ui.BAR_SIZE.x)/2,size.y-85)
	_prompt.position = Vector2(0,_clock.position.y-39)
	_prompt.size = Vector2(size.x,34)
	_toolbar.position = Vector2(0,size.y-58)
	_toolbar.size = Vector2(size.x,58)
	_reroll_caption.position=Vector2(size.x-166,size.y-52)
	_reroll_caption.size=Vector2(158,34)
	_size_cards()
	_place_selection()
	_reanchor_tip.call_deferred()


func _reanchor_tip() -> void:
	if _candidate_tip != null and is_instance_valid(_selected_card):
		_candidate_tip.reanchor(_tip_anchor(), Rect2(Vector2.ZERO, size))
