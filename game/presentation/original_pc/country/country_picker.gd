extends Control
## SelectChrGz's ordinary local presentation. The local rules/offer list stay
## in CountryCatalog; the original server timer and acknowledgements are not simulated.

signal chosen(ruleset: String, main: String, deputy: String)
signal replay_requested(ruleset: String)
signal back_requested

const Country := preload("res://content/country_catalog.gd")
const Art := preload("res://presentation/original_pc/country/country_art.gd")
const Offer := preload("res://presentation/original_pc/country/country_offer_card.gd")
const U := preload("res://presentation/original_pc/layout.gd")
const Loc := preload("res://appearance/local_resources.gd")
const Hud := preload("res://presentation/original_pc/hud/hud_art.gd")
const Prefs := preload("res://application/client_preferences.gd")
const ChrTip := preload("res://presentation/original_pc/hud/character_tip.gd")
const VOICE_ROOT := "original_pc/country_candidate_voice/"
const OneShot := preload("res://presentation/original_pc/sha/sha_effect.gd")
const TONE := preload("res://presentation/original_pc/corner_tone.gdshader")
const BOND_SCENE := "res://assets/local/original_pc/country_picker_fx/selection_bond.tscn"
const HALF := Vector2(69, 253) # SelectChrGz.lua:1022; source atlas crop x=34.5 on a 138 px portrait.
const HALF_ORIGINS := [Vector2(18.5, -10), Vector2(87.5, -10)]
const PAIR_BOARD_OFFSET := Vector2(-13, 17) # Cocos x-13, y-17 at 296
const PAIR_SCALE := 0.85
const PICK_MOVE_SECONDS := 0.6 # SelectChrGz.lua:16,689–690.
const TIP_INK := Color("#d9bf9c")

var initial_ruleset := Country.CLASSIC
var replay_exists: Callable
var _ruleset := ""
var _main := ""
var _vice := ""
var _rules: Button
var _rule_ids: Array
var _title: Label
var _note: Label
var _scroll: ScrollContainer
var _grid: HFlowContainer
var _scroll_bottom: ColorRect
var _status: Label
var _preview: Control
var _board_frame: TextureRect
var _separator: TextureRect
var _camp_badge: TextureRect
var _preview_slots: Array[Button] = []
var _preview_faces: Array[TextureRect] = []
var _preview_labels: Array[Label] = []
var _life: HBoxContainer
var _full_fish: Texture2D
var _half_fish: Texture2D
var _start: BaseButton
var _reverse: Button
var _clear_pair_button: Button
var _back: Button
var _candidates: Dictionary[String, Offer] = {}
var _replay: Button
var _pairs: Array[Offer] = []
var _has_partner := {}
var _bond_fx: OneShot
var _swap_motion: Tween
var _pick_motion: Tween
var _flying_card: Offer
var _pending_hero := ""
var _pick_origin := Vector2.ZERO
var _pick_progress := 0.0
var _confirm_ink: ShaderMaterial
var _candidate_tip: ChrTip
var _candidate_voice: AudioStreamPlayer
var _voice_rows: Dictionary
var _voice_rng := RandomNumberGenerator.new()


func _ready() -> void:
	# ResourceManager:509–528 uses the current game surface when the retail
	# server didn't assign a time/section-specific waiting-room picture.
	var background := Offer.image(self, "CountryGameSurface", Loc.get_local("original_pc/board_surface/table_19_1.jpg") as Texture2D,
		Rect2(), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.name = "CountryLocalContrast"
	veil.color = Color("#120d0bb5")
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	U.fit(veil, self)
	_title = _label("请选择武将", 24, TIP_INK)
	_title.name = "CountrySelectionPrompt"
	add_child(_title)
	_rule_ids = Country.OPTIONS.keys()
	_rules = _button(Country.OPTIONS[initial_ruleset], "CountryRules")
	_rules.accessibility_name = "切换本地国战规则"
	_rules.pressed.connect(func() -> void: _choose_rules((_rule_ids.find(_ruleset) + 1) % _rule_ids.size()))
	_note = _label("", 17, TIP_INK)
	_note.name = "CountryLocalNote"
	add_child(_note)
	_back = _button("返回", "CountryBack")
	_back.pressed.connect(func() -> void: _clear_candidate_feedback(); back_requested.emit())
	_replay = _button("查看录像", "CountryReplay")
	_replay.pressed.connect(func() -> void: replay_requested.emit(_ruleset))
	_scroll = ScrollContainer.new()
	_scroll.name = "CountryPairScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	add_child(_scroll)
	var bar := _scroll.get_v_scroll_bar()
	bar.value_changed.connect(func(_position: float) -> void: _dismiss_candidate_tip())
	bar.custom_minimum_size.x = 9
	bar.add_theme_stylebox_override("scroll", U.box(Color("#1a100c66"), Color("#7f624845"), 4))
	bar.add_theme_stylebox_override("grabber", U.box(Color("#9f7759"), Color("#bc9d77"), 4))
	bar.add_theme_stylebox_override("grabber_highlight", U.box(Color("#bc9d77"), Color("#e6cda7"), 4))
	bar.add_theme_stylebox_override("grabber_pressed", U.box(Color("#6d4c38"), Color("#c7a787"), 4))
	_scroll_bottom = ColorRect.new()
	_scroll_bottom.color = Color("#ba9b7040")
	_scroll_bottom.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_scroll_bottom)
	_grid = HFlowContainer.new()
	_grid.name = "CountryPairs"
	_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	_grid.alignment = FlowContainer.ALIGNMENT_CENTER
	_grid.add_theme_constant_override("h_separation", 22)
	_grid.add_theme_constant_override("v_separation", 15)
	_scroll.add_child(_grid)
	_mount_pair()
	_status = _label("", 21, TIP_INK)
	_status.name = "SelectedPair"
	add_child(_status)
	_mount_confirm()
	_reverse = _button("交换主副", "CountryReverse")
	_reverse.pressed.connect(_swap_pair)
	_clear_pair_button = _button("清空所选", "CountryClearPair")
	_clear_pair_button.pressed.connect(_clear_pair)
	resized.connect(_arrange)
	visibility_changed.connect(_sync_motion)
	Prefs.live().motion_changed.connect(_sync_motion)
	_candidate_voice = AudioStreamPlayer.new()
	_candidate_voice.name = "CountryCandidateVoice"
	add_child(_candidate_voice)
	_voice_rng.randomize()
	var voice_path := Loc.path_for(VOICE_ROOT+"voice-index.json")
	if FileAccess.file_exists(voice_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(voice_path))
		if parsed is Dictionary: _voice_rows = parsed
	Prefs.live().audio_changed.connect(_sync_candidate_audio)
	_sync_candidate_audio()
	_choose_rules(maxi(0, _rule_ids.find(initial_ruleset)))


func _label(words: String, points: int, ink: Color) -> Label:
	var label := U.label(words, points, ink)
	label.add_theme_font_override("font", Hud.FONT)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 2)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _button(words: String, id: String) -> Button:
	var button := Button.new()
	button.name = id
	button.text = words
	button.accessibility_name = words
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_theme_font_override("font", Hud.FONT)
	button.add_theme_font_size_override("font_size", 18)
	var plate := _button_plate()
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		button.add_theme_stylebox_override(state, plate)
	button.add_theme_color_override("font_color", Color("#eddbb9"))
	button.add_theme_color_override("font_hover_color", Color("#fff1ca"))
	button.add_theme_color_override("font_disabled_color", Color("#c5b9aa90"))
	add_child(button)
	return button


func _button_plate() -> StyleBox:
	var texture := Loc.get_local(Offer.UI + "pub_btn_b_001.png") as Texture2D
	if texture == null:
		return U.box(Color("#682f1b"), Color("#9e7450"), 8, 9)
	var result := StyleBoxTexture.new()
	result.texture = texture
	result.modulate_color = Color("#8a735e")
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		result.set_texture_margin(side, 22)
		result.set_content_margin(side, 8)
	return result


func _mount_pair() -> void:
	_preview = Control.new()
	_preview.name = "CountrySelection"
	_preview.mouse_filter = MOUSE_FILTER_IGNORE
	_preview.size = Offer.FRAME
	_preview.scale = Vector2.ONE * PAIR_SCALE
	add_child(_preview)
	_board_frame = Offer.image(_preview, "PairCampFrame", Offer.table_frame("unknow"), Rect2(PAIR_BOARD_OFFSET, Offer.FRAME))
	for i in 2:
		var tag := "主将" if i == 0 else "副将"
		var slot := Button.new()
		slot.name = "CountryMainSlot" if i == 0 else "CountryDeputySlot"
		slot.accessibility_name = tag + "未选择"
		slot.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
			slot.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		slot.add_theme_stylebox_override("focus", U.box(Color.TRANSPARENT, Color("#ebc47e"), 5, 0, 2))
		slot.z_index = 3
		_preview.add_child(slot)
		slot.position = HALF_ORIGINS[i]
		slot.size = HALF
		slot.pressed.connect(_remove_slot.bind(i))
		_preview_slots.append(slot)
		_preview_faces.append(Offer.image(_preview, "MainHalf" if i == 0 else "DeputyHalf", null,
			Rect2(HALF_ORIGINS[i], HALF), TextureRect.STRETCH_KEEP_ASPECT_COVERED))
		var name_label := _label("", 22, Color("#fff1d8"))
		name_label.add_theme_constant_override("line_spacing", -7)
		_preview.add_child(name_label)
		name_label.position = Vector2(-19.0 if i == 0 else 74.0, PAIR_BOARD_OFFSET.y + 34.0)
		name_label.size = Vector2(29, 153)
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		name_label.z_index = 4 # SelectChrGz.lua:516–526; over the separator (z=3).
		_preview_labels.append(name_label)
		var caption := _label(tag, 20, TIP_INK)
		_preview.add_child(caption)
		caption.position = Vector2(HALF_ORIGINS[i].x - 2.5, -48)
		caption.size = Vector2(74, 32)
	_camp_badge = Offer.image(_preview, "PairCampBadge", null, Rect2(-10, 22, 30, 30))
	_separator = Offer.image(_preview, "PairCampSeparator", Art.texture("game_gz_sep_unknow"), Rect2(75, 22, 27, 221))
	_separator.z_index = 3
	_full_fish = Loc.get_local(Offer.UI + "game_gz_blood_green.png") as Texture2D
	_half_fish = Loc.get_local(Offer.UI + "game_gz_blood_green_half.png") as Texture2D
	_life = HBoxContainer.new()
	_life.name = "PairHealth"
	_life.position = Vector2(-8, 216)
	_life.size = Vector2(165, 24)
	_life.alignment = BoxContainer.ALIGNMENT_CENTER
	_life.mouse_filter = MOUSE_FILTER_IGNORE
	_preview.add_child(_life)


func _mount_confirm() -> void:
	# SelectChrGz.lua:325–338 uses this actual art and gates it on the ordered pair.
	var art := Loc.get_local(Offer.UI + "game_btn_ok.png") as Texture2D
	if art != null:
		var button := TextureButton.new()
		button.name = "CountryStart"
		button.accessibility_name = "确认出阵"
		button.tooltip_text = "确认出阵"
		button.texture_normal = art
		button.ignore_texture_size = true
		button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		add_child(button)
		_start = button
		_confirm_ink = ShaderMaterial.new()
		_confirm_ink.shader = TONE
		_confirm_ink.set_shader_parameter("disabled_tone", true)
	else:
		_start = _button("确认出阵", "CountryStart")
	_start.pressed.connect(_confirm_pair)


func _confirm_pair() -> void:
	if _pick_motion != null or _start.disabled or _main.is_empty() or _vice.is_empty():
		return
	_clear_candidate_feedback()
	chosen.emit(_ruleset, _main, _vice if Country.is_standard(_ruleset) else "")


func _choose_rules(index: int) -> void:
	_clear_candidate_feedback()
	_drop_pick_flight()
	_stop_bond()
	_stop_swap()
	_ruleset = String(_rule_ids[index])
	_rules.text = str(Country.OPTIONS[_ruleset])
	_main = ""
	_vice = ""
	_pairs.clear()
	_candidates.clear()
	U.clear(_grid)
	_scroll.set_deferred("scroll_vertical", 0)
	var pick_standard := Country.is_standard(_ruleset)
	_clear_pair_button.visible = pick_standard
	var rows := Country.pairs(_ruleset)
	if pick_standard:
		rows = Country.Practice.available(_ruleset).map(func(id: String) -> Array: return [id])
	_note.text = "本地 %d 席 · %d %s可选 · 其他席位由本机 AI 接手" % [
		Country.seat_count(_ruleset), rows.size(), "名武将" if pick_standard else "组主副将"]
	for pair: Array in rows:
		var button := Offer.new()
		button.name = ("CountryGeneral_" if pick_standard else "CountryPair_") + String(pair[0])
		if pick_standard:
			var hero := Country.Practice.hero_for(pair[0])
			button.accessibility_name = Country.camp_label(hero.camp) + " · " + hero.name
			button.pressed.connect(_pick_general.bind(String(pair[0])))
			button.gui_input.connect(_offer_input.bind(String(pair[0]), button))
			_candidates[pair[0]] = button
		else:
			button.accessibility_name = "主将 %s、副将 %s" % [Country.name_for(pair[0]), Country.name_for(pair[1])]
			button.pressed.connect(_pick.bind(String(pair[0]), String(pair[1]), button))
		button.setup(pair, _full_fish, _half_fish)
		_grid.add_child(button)
		_pairs.append(button)
	_has_partner.clear()
	var ids := _candidates.keys()
	for id: String in ids:
		_has_partner[id] = ids.any(func(other: String) -> bool: return Country.Practice.valid_pair(id, other, _ruleset))
	_replay.disabled = not replay_exists.is_valid() or not replay_exists.call(_ruleset)
	_arrange()
	_refresh_actions()


func _offer_input(event: InputEvent, id: String, button: Offer) -> void:
	if _pick_motion != null or _swap_motion != null or button.reason.is_empty(): return
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or event.pressed or event.canceled:
		return
	if not Rect2(Vector2.ZERO,button.size).has_point(event.position): return
	_status.text = button.reason
	# SelectChrGz:L618–620's initial no-partner case has only the error notice.
	if not _main.is_empty() or not _vice.is_empty():
		_inspect_rejected_offer(id)


func _inspect_rejected_offer(id: String) -> void:
	# SelectChrGz:L642–649,809–815 uses the visible candidate's own
	# CharacterData.sv and its card position, not the pointer position.
	var card: Offer = _candidates.get(id)
	if not is_instance_valid(card): return
	var native_key := id.trim_prefix("gz_")
	var brief: String = ChrTip.source_data(native_key).get("brief","")
	if brief.is_empty(): return
	_clear_candidate_feedback()
	var anchor := get_global_transform_with_canvas().affine_inverse() * (
		card.get_global_transform_with_canvas() * (card.size * 0.5))
	_candidate_tip = ChrTip.new()
	_candidate_tip.name = "CountryCandidateTip"
	_candidate_tip.z_index = 12
	add_child(_candidate_tip)
	_candidate_tip.configure(brief,anchor,Rect2(Vector2.ZERO,size))
	var clips: Array = _voice_rows.get(native_key,[])
	if clips.is_empty() or _candidate_voice.volume_linear <= 0.0: return
	var stream := Loc.get_local(VOICE_ROOT+str(clips[_voice_rng.randi_range(0,clips.size()-1)])) as AudioStream
	if stream != null:
		_candidate_voice.stream = stream
		_candidate_voice.play()


func _sync_candidate_audio() -> void:
	_candidate_voice.volume_linear = Prefs.live().audio_level("voice")/100.0
	if _candidate_voice.volume_linear <= 0.0:
		_candidate_voice.stop()


func _dismiss_candidate_tip() -> void:
	if not is_instance_valid(_candidate_tip): return
	remove_child(_candidate_tip)
	_candidate_tip.queue_free()
	_candidate_tip = null


func _clear_candidate_feedback() -> void:
	_dismiss_candidate_tip()
	if _candidate_voice != null:
		_candidate_voice.stop()
		_candidate_voice.stream = null


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not is_instance_valid(_candidate_tip): return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		_clear_candidate_feedback()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		# Dismissing the old brief never swallows an actual offer or departure click.
		_dismiss_candidate_tip()


func _pick(main: String, vice: String, button: Offer) -> void:
	_stop_swap()
	_main = main
	_vice = vice
	for card: Offer in _pairs:
		card.set_offer_state(card == button, "")
	_refresh_actions()


func _pick_general(id: String) -> void:
	if _pick_motion != null or _swap_motion != null:
		return
	if id == _main or id == _vice:
		_remove_slot(0 if id == _main else 1)
		return
	# Two occupied positions require returning one before replacing it.
	if not _main.is_empty() and not _vice.is_empty():
		_refresh_actions()
		_status.text = "请先点主将或副将，退回一名已选武将"
		_inspect_rejected_offer(id)
		return
	var other := _vice if _main.is_empty() else _main
	if not other.is_empty() and not Country.Practice.valid_pair(other, id, _ruleset):
		return
	_clear_candidate_feedback()
	if Prefs.live().motion == "full" and is_visible_in_tree():
		_fly_pick(id)
	else:
		_land_pick(id)


func _fly_pick(id: String) -> void:
	# SelectChrGz:132–133,661–690: one opaque foreground moves above a
	# stationary, marked duplicate. Reuse the actual offered card's plate.
	var source := _candidates[id]
	var from_canvas := get_global_transform_with_canvas().affine_inverse()
	_pick_origin = from_canvas * (source.get_global_transform_with_canvas() * (source.size * 0.5))
	_pending_hero = id
	_flying_card = Offer.new()
	_flying_card.name = "CountryPickFlight"
	_flying_card.setup([id], _full_fish, _half_fish)
	_flying_card.mouse_filter = MOUSE_FILTER_IGNORE
	_flying_card.focus_mode = FOCUS_NONE
	_flying_card.z_index = 3
	add_child(_flying_card)
	_flying_card.size = source.size
	_place_pick_flight(0.0)
	_pick_motion = create_tween()
	_pick_motion.tween_method(_place_pick_flight, 0.0, 1.0, PICK_MOVE_SECONDS).set_trans(Tween.TRANS_LINEAR)
	_pick_motion.finished.connect(_finish_pick_flight)
	_refresh_actions()


func _place_pick_flight(progress: float) -> void:
	_pick_progress = progress
	if _flying_card == null: return
	var face := _preview_faces[0 if _main.is_empty() else 1]
	var from_canvas := get_global_transform_with_canvas().affine_inverse()
	var landing := from_canvas * (face.get_global_transform_with_canvas() * (face.size * 0.5))
	_flying_card.position = _pick_origin.lerp(landing, progress) - _flying_card.size * 0.5


func _drop_pick_flight() -> void:
	if _pick_motion != null:
		_pick_motion.kill()
		_pick_motion = null
	if _flying_card != null:
		_flying_card.hide()
		_flying_card.queue_free()
		_flying_card = null
	_pending_hero = ""


func _finish_pick_flight() -> void:
	if _pending_hero.is_empty(): return
	var id := _pending_hero
	_drop_pick_flight()
	_land_pick(id)


func _land_pick(id: String) -> void:
	# SelectChrGz:692–780: make the half portrait, recalculate the
	# color/health and show any bond only after the card stops moving.
	var had_bond := _has_bond()
	if _main.is_empty():
		_main = id
	else:
		_vice = id
	_refresh_actions()
	if not _has_bond():
		_stop_bond()
	elif not had_bond:
		_play_bond()


func _remove_slot(i: int) -> void:
	if not Country.is_standard(_ruleset) or _pick_motion != null or _swap_motion != null:
		return
	_clear_candidate_feedback()
	_stop_bond()
	if i == 0:
		_main = ""
	else:
		_vice = ""
	_refresh_actions()


func _clear_pair() -> void:
	if _pick_motion != null: return
	_clear_candidate_feedback()
	_stop_bond()
	_stop_swap()
	_main = ""
	_vice = ""
	_refresh_actions()


func _swap_pair() -> void:
	if _reverse.disabled or _main.is_empty() or _vice.is_empty():
		return
	_clear_candidate_feedback()
	var was := _main
	_main = _vice
	_vice = was
	if Prefs.live().motion == "full" and is_visible_in_tree():
		# Native selected half sprites move together for 0.3s (1146–1155).
		_swap_motion = create_tween().set_parallel()
		for i in 2:
			_preview_faces[i].position = HALF_ORIGINS[1 - i]
			_swap_motion.tween_property(_preview_faces[i], "position", HALF_ORIGINS[i], 0.30)
		_swap_motion.finished.connect(func() -> void:
			_stop_swap()
			_refresh_actions())
	_refresh_actions()


func _stop_swap() -> void:
	if _swap_motion != null:
		_swap_motion.kill()
		_swap_motion = null
	for i in _preview_faces.size():
		_preview_faces[i].position = HALF_ORIGINS[i]


func _has_bond() -> bool:
	return (not _main.is_empty() and not _vice.is_empty() and Country.is_standard(_ruleset)
		and Country.Practice.bond(_main, _vice, _ruleset))


func _play_bond() -> void:
	if Prefs.live().motion != "full" or not is_visible_in_tree():
		return
	if _bond_fx == null:
		if not ResourceLoader.exists(BOND_SCENE, "PackedScene"):
			return
		var scene := load(BOND_SCENE) as PackedScene
		if scene == null:
			return
		_bond_fx = scene.instantiate() as OneShot
		_bond_fx.z_index = 10
		add_child(_bond_fx)
	if _bond_fx.place_at(size * 0.5, size):
		_bond_fx.play_once()


func _stop_bond() -> void:
	if _bond_fx != null:
		_bond_fx.stop_and_hide()


func _sync_motion() -> void:
	if not is_visible_in_tree(): _clear_candidate_feedback()
	if not is_visible_in_tree() and _pick_motion != null:
		_drop_pick_flight()
		_refresh_actions()
	elif Prefs.live().motion != "full" and _pick_motion != null:
		_finish_pick_flight()
	if Prefs.live().motion != "full" or not is_visible_in_tree():
		_stop_bond()
		if _swap_motion != null:
			_stop_swap()
			_refresh_actions()


func _refresh_actions() -> void:
	var standard := Country.is_standard(_ruleset)
	var ready := not _main.is_empty() and not _vice.is_empty()
	var anchor := _main if not _main.is_empty() else _vice
	var moving := _pick_motion != null or _swap_motion != null
	_start.disabled = not ready or moving
	_start.material = _confirm_ink if _start.disabled else null
	_reverse.disabled = _start.disabled or not Country.can_reverse(_ruleset)
	_clear_pair_button.disabled = moving or anchor.is_empty()
	var points := 0
	if standard:
		for id: String in _candidates:
			var selected := id == _main or id == _vice or id == _pending_hero
			var blocked := ""
			if not selected:
				if not anchor.is_empty() and not Country.Practice.valid_pair(anchor, id, _ruleset):
					blocked = "不可选择：需与已选武将同势力"
				elif anchor.is_empty() and not _has_partner[id]:
					blocked = "不能选择该武将，没有其他同国籍武将可选择"
			_candidates[id].set_offer_state(selected, blocked, moving)
		if ready:
			points = Country.Practice.half_points([_main, _vice])
			_status.text = "体力上限 %d%s%s · 点已选武将可退回" % [points >> 1,
				" · 半鱼" if points % 2 != 0 else "", " · 珠联璧合" if _has_bond() else ""]
		elif _main.is_empty() and _vice.is_empty():
			_status.text = "请先选择主将"
		elif _main.is_empty():
			_status.text = "请选择同势力的主将"
		else:
			_status.text = "请选择同势力的副将"
	else:
		_status.text = "请选择一组主副将" if not ready else "请确认选中的组合"
	var camp := Offer.camp_for(anchor) if not anchor.is_empty() else "unknow"
	_board_frame.texture = Offer.table_frame(camp)
	_camp_badge.texture = Art.texture("cntryGz_" + camp) if not anchor.is_empty() else null
	_separator.texture = Art.texture("game_gz_sep_" + camp)
	for i in 2:
		var id := _main if i == 0 else _vice
		var filled := not id.is_empty()
		var title := "主将" if i == 0 else "副将"
		_preview_slots[i].disabled = not standard or not filled or moving
		_preview_slots[i].accessibility_name = title + ("：" + Country.name_for(id) if filled else "未选择")
		_preview_slots[i].tooltip_text = "点击退回" + title if standard and filled else ""
		_preview_faces[i].texture = Art.face(id) if filled else null
		_preview_faces[i].visible = filled
		_preview_labels[i].text = "\n".join(Country.name_for(id).split("", false)) if filled else ""
	Offer.show_health(_life, points, _full_fish, _half_fish, 24)


func _at(control: Control, center: Vector2, span: Vector2) -> void:
	control.position = center - span * 0.5
	control.size = span


func _arrange() -> void:
	if _scroll == null or size.y < 1.0:
		return
	_dismiss_candidate_tip()
	if _bond_fx != null:
		_bond_fx.place_at(size * 0.5, size)
	var cx := size.x * 0.5
	var offer_width := minf(size.x - 96, 1410)
	var left := cx - offer_width * 0.5
	var right := cx + offer_width * 0.5
	_at(_title, Vector2(cx, 37), Vector2(450, 38))
	_at(_note, Vector2(cx, 70), Vector2(580, 28))
	_at(_back, Vector2(left + 53, 38), Vector2(106, 42))
	_at(_rules, Vector2(right - 156, 38), Vector2(312, 42))
	_at(_replay, Vector2(left + 181, 38), Vector2(122, 42))
	# Source relative order: centered candidate row above the ordered pair,
	# with native 50/20 gaps on the small offer. Local 60/14 uses a clipped,
	# centered flow and narrower gaps so the pair remains pinned during scroll.
	var pair_y := size.y * 0.75
	_preview.position = Vector2(cx, pair_y) - Offer.FRAME * (PAIR_SCALE * 0.5)
	_place_pick_flight(_pick_progress)
	_scroll.position = Vector2(left, 106)
	_scroll.size = Vector2(offer_width, maxf(220, _preview.position.y - 162))
	_scroll_bottom.position = Vector2(left, _scroll.position.y + _scroll.size.y)
	_scroll_bottom.size = Vector2(offer_width, 1)
	_at(_start, Vector2(size.x * 0.7, pair_y), Vector2(122, 116))
	_at(_reverse, Vector2(size.x * 0.3, pair_y - 30), Vector2(154, 44))
	_at(_clear_pair_button, Vector2(size.x * 0.3, pair_y + 30), Vector2(154, 44))
	_at(_status, Vector2(cx, pair_y + 137), Vector2(620, 35))
	var offer_extent := Offer.FRAME * 0.87 if Country.is_standard(_ruleset) else Vector2(246, 164)
	for button: Offer in _pairs:
		button.custom_minimum_size = offer_extent
