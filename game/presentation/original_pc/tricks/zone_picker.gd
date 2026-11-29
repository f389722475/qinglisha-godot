extends Control
## UISelCardDlg: three source zones, with one unambiguous click per material.
## Hand slots are rendered from a count and share one anonymous action token.
## Only the kernel can resolve that token to a physical card.

signal chosen(option: String, request: int, revision: int)

const C := preload("res://content/identity_catalog.gd")
const Country := preload("res://content/country_catalog.gd")
const CountryArt := preload("res://presentation/original_pc/country/country_art.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const DecisionButton := preload("res://presentation/original_pc/hand/decision_button.gd")
const SkillZone := preload("res://content/pc_skill_zone.gd")
const SkillAssets := preload("res://appearance/local_resources.gd")
const HandArt := preload("res://presentation/original_pc/hand/hand_art.gd")
const Art := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const TimeBar := preload("res://presentation/original_pc/hud/self_timebar.gd")
const U := preload("res://presentation/original_pc/layout.gd")
const ROOT := "res://assets/local/original_pc/snatch/"
const TITLE_BACK := preload("res://assets/local/original_pc/harvest/wugu_background.png")
const ZONE_BACK := preload("res://assets/local/original_pc/response/card-well.png")
const RAIL := preload("res://assets/local/original_pc/response/vertical-label.png")
const KEYS := ["hand", "equipment", "judgment"]
const TITLES := ["手牌", "装备牌", "延时锦囊"]
const VERTICAL := ["手\n牌", "装\n备\n牌", "延\n时\n锦\n囊"]
const MIN_HIT := 44.0
const EQUIP_ORDER := ["weapon", "armor", "defensive_mount", "offensive_mount", "treasure"]
const EQUIP_WORDS := ["武器牌", "防具牌", "+1马", "-1马", "宝物"]

var _scroll := ScrollContainer.new()
var _column := VBoxContainer.new()
var _header := Control.new()
var _banner := NinePatchRect.new()
var _title := TextureRect.new()
var _caption: Label
var _groups: Array[Dictionary] = []
var _buttons: Array[Button] = []
var _request := -1
var _revision := -1
var _font: SystemFont
var _peek_face: TextureRect
var _peek_plate: Panel
var _private_read := false
var _ordinary_choice := false
var _native_yinzhan := false
var _yin_clock: TimeBar
var _multi: Dictionary = {}
var _multi_options: Array = []
var _picks: Array[Tile] = []
var _multi_confirm: DecisionButton
var _skill_zone: Dictionary = {}
var _skill_cancel: DecisionButton
var _skill_effect := ""
var _skill_target_name := ""


func _ready() -> void:
	z_index = 3
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	focus_mode = FOCUS_NONE
	_scroll.name = "SelectionScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.mouse_force_pass_scroll_events = false
	add_child(_scroll)
	_scroll.add_child(_column)
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_header)
	_banner.texture = TITLE_BACK
	_banner.patch_margin_left = 659
	_banner.patch_margin_right = 674
	_banner.patch_margin_top = 72
	_banner.patch_margin_bottom = 52
	_banner.mouse_filter = MOUSE_FILTER_IGNORE
	_header.add_child(_banner)
	_title.texture = load(ROOT + "game_skill_tittle_4.png")
	_title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title.mouse_filter = MOUSE_FILTER_IGNORE
	U.fit(_title, _header)
	_caption = Art.overlay_caption("", 16)
	_caption.clip_text = true
	_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_caption.add_theme_color_override(&"font_outline_color", Art.OUTLINE)
	add_child(_caption)
	_peek_plate = Panel.new()
	_peek_plate.mouse_filter = MOUSE_FILTER_IGNORE
	_peek_plate.add_theme_stylebox_override(&"panel", U.box(Color("#251d16f0"), Art.GOLD, 6, 0, 1))
	add_child(_peek_plate)
	move_child(_peek_plate, 0)
	_peek_face = _image(self, null)
	_peek_face.name = "PrivatePortrait"
	_peek_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_peek_plate.hide()
	_peek_face.hide()
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "PingFang SC"])
	_font.font_weight = 600
	hide()


func present(decision: Dictionary, target: Dictionary, who: String, enabled: bool) -> void:
	var request := int(decision.request_id)
	var revision := int(decision.revision)
	if request != _request or revision != _revision:
		clear()
		_request = request
		_revision = revision
		_scroll.scroll_vertical = 0
		_ordinary_choice = decision.effect in ["guohe", "shunshou"] and decision.kind == "dismantle"
		var take: bool = decision.effect in ["shunshou", "fankui", "lieren"]
		_title.texture = load(ROOT + ("game_skill_tittle_4.png" if take else "game_skill_tittle_5.png"))
		_caption.text = "选择%s的一张牌%s" % [who, "获得" if take else "弃置"]
		accessibility_name = String({"fankui": "反馈", "lieren": "烈刃"}.get(decision.effect, C.card_name(decision.effect))) + " · " + _caption.text
		_native_yinzhan = decision.effect == "shi_yinzhan" and decision.has("weiyan_form")
		if _native_yinzhan:
			var title_path := "res://assets/local/original_pc/shi_weiyan/game_skill_tittle_1397.png"
			_title.texture = load(title_path) if ResourceLoader.exists(title_path, "Texture2D") else null
			_caption.text = "请选择弃置的牌"
			accessibility_name = "饮战 · " + _caption.text
		_multi = decision.get("pc_zone_multi", {})
		if not _multi.is_empty():
			_present_multi(decision, target)
			_enable_input(enabled)
			return
		var zones := [[], [], []]
		var equip: Dictionary = {}
		for op: Dictionary in decision.options:
			if decision.kind == "wh_source_discard" and op.has("shown"):
				zones[0].append({"id": op.id, "face": op.shown})
				continue
			match op.action:
				"hidden":
					# Same command for every back; the public ordinal never
					# names a physical card or implies its order in hand.
					for index in int(target.hand_count):
						zones[0].append({"id": op.id, "back": index})
				"remove_weapon", "remove_armor", "remove_offensive_mount", "remove_defensive_mount", "remove_treasure", "remove_combined_mount":
					var slot := String(op.action).trim_prefix("remove_")
					var entry := {"id": op.id, "face": target[slot]}
					zones[1].append(entry)
					equip[slot] = entry
				"remove_judgment":
					for entry: Dictionary in target.judgment:
						if int(entry.card.id) == int(op.card):
							zones[2].append({"id": op.id, "face": entry.card})
							break
		if _native_yinzhan:
			_add_source_rows(zones[0], equip, target, decision.weiyan_form.get("treasure", false))
		else:
			for i in zones.size():
				if not zones[i].is_empty():
					_add_zone(i, zones[i])
	_enable_input(enabled)


func _enable_input(enabled: bool) -> void:
	mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED if enabled else MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED if enabled else FOCUS_BEHAVIOR_DISABLED
	visible = enabled


func present_skill(d: Dictionary, target: Dictionary, who: String, enabled: bool) -> void:
	var request := int(d.request_id)
	var revision := int(d.revision)
	if request != _request or revision != _revision or d.pc_skill_zone != _skill_zone:
		clear()
		_request = request
		_revision = revision
		_skill_zone = d.pc_skill_zone
		_skill_effect = d.effect
		_skill_target_name = who
		var asset := String(_skill_zone.get("title_asset",
			"original_pc/skill_zone_titles/game_skill_tittle_%d.png" % int(_skill_zone.spell)))
		_title.texture = SkillAssets.get_local(asset) as Texture2D
		_sync_skill_caption()
		var flags := int(_skill_zone.flags)
		if _skill_zone.has("single_row"):
			# GuXuan:205–220: the single selected source area always uses
			# the hand rail and exactly the offered cards (never empty wells).
			_add_zone(0, _single_skill_items(flags))
			flags = 0
		if (flags & SkillZone.HAND) != 0:
			_add_zone(0, _skill_zone.hand)
		if (flags & SkillZone.EQUIP) != 0:
			var equip := []
			for i: int in _skill_zone.get("equip_order", range(SkillZone.SLOTS.size())):
				var slot: String = SkillZone.SLOTS[i]
				if _skill_zone.equip.has(slot):
					equip.append(_skill_zone.equip[slot])
				elif not target.get(slot, {}).is_empty():
					equip.append({"face": target[slot], "id": "", "read_only": true})
				else:
					equip.append({"well": slot, "label": SkillZone.SLOT_LABELS[i]})
			_add_zone(1, equip)
		if (flags & SkillZone.JUDGE) != 0:
			var judge: Array = _skill_zone.judge.duplicate()
			for i in range(judge.size(), 3):
				judge.append({"well": "judge%d" % i, "label": ""})
			_add_zone(2, judge)
		if not String(_skill_zone.pass).is_empty():
			_skill_cancel = DecisionButton.new()
			_skill_cancel.name = "SourceZoneCancel"
			_skill_cancel.background_texture = preload("res://assets/local/original_pc/avatar_cards/game_skill_btn_cancel.png")
			_skill_cancel.word_texture = preload("res://assets/local/original_pc/avatar_cards/game_skill_label_cancel.png")
			_skill_cancel.word_centered = true
			_skill_cancel.accessibility_name = "取消"
			_skill_cancel.pressed.connect(cancel_skill)
			add_child(_skill_cancel)
		if _skill_zone.has("group"):
			_multi_confirm = DecisionButton.make_dialog_confirm("SourceZoneConfirm")
			_multi_confirm.disabled = true
			_multi_confirm.pressed.connect(_confirm_multi)
			add_child(_multi_confirm)
		if _skill_zone.get("clock", false) and _yin_clock == null:
			_yin_clock = TimeBar.new()
			_yin_clock.name = "SourceSkillZoneClock"
			add_child(_yin_clock)
	_enable_input(enabled)


func _single_skill_items(flags: int) -> Array:
	match flags:
		SkillZone.HAND: return _skill_zone.hand
		SkillZone.EQUIP: return _skill_zone.equip.values()
		SkillZone.JUDGE: return _skill_zone.judge
	return []


func cancel_skill() -> bool:
	if not visible or _skill_zone.is_empty() or String(_skill_zone.pass).is_empty():
		return false
	_submit(String(_skill_zone.pass))
	return true


func _present_multi(decision: Dictionary, target: Dictionary) -> void:
	_title.texture = SkillAssets.get_local("original_pc/hero_skill_titles/%d.png" % int(_multi.spell)) as Texture2D
	_caption.text = decision.hint
	accessibility_name = String(_multi.title) + " · " + _caption.text
	var slots := {}
	var has_hidden := false
	_multi_options = decision.options
	for op: Dictionary in _multi_options:
		var selection: Dictionary = op.zone_selection
		has_hidden = has_hidden or int(selection.hand) > 0
		for slot: String in selection.slots:
			if target.has(slot) and not target[slot].is_empty():
				var well: String = "defensive_mount" if slot == "combined_mount" else slot
				slots[well] = {"slot": slot, "face": target[slot], "id": ""}
	var backs: Array = []
	if has_hidden:
		for i in int(target.hand_count):
			backs.append({"back": i, "id": "", "slot": ""})
	_add_source_rows(backs, slots, target, _multi.treasure)
	_multi_confirm = DecisionButton.make_dialog_confirm("ZoneSelectionConfirm")
	_multi_confirm.pressed.connect(_confirm_multi)
	add_child(_multi_confirm)


func _pick_multi(tile: Tile) -> void:
	var group: Dictionary = _skill_zone.get("group", _multi)
	if not visible or group.is_empty() or tile.disabled: return
	if tile in _picks:
		_picks.erase(tile)
	else:
		_picks.append(tile)
		# UISelCardDlg:setMaxSelCard drops the oldest choice on overflow.
		if _picks.size() > int(group.max): _picks.pop_front()
	for b: Button in _buttons:
		if b is Tile and not b.disabled:
			b.set_interaction(true, b in _picks, false, true)
	_multi_confirm.disabled = _multi_option().is_empty()
	if _skill_zone.has("group"):
		_sync_skill_caption()


func _multi_option() -> String:
	if _skill_zone.has("group"):
		if _picks.size() < int(_skill_zone.group.min):
			return ""
		if _skill_zone.has("receipts_by_count"):
			# An opaque hand sends only the selected count (KaiGong:266–297).
			# No local back position can name the corresponding physical card.
			return String(_skill_zone.receipts_by_count.get(_picks.size(), ""))
		if _skill_zone.get("single_receipt", false):
			return String(_picks[0].get_meta("zone_token")) if _picks.size() == 1 else ""
		# The native confirm handler submits in visual row order,
		# independent of the order in which the user clicked.
		var tokens := PackedStringArray()
		for button: Button in _buttons:
			if button in _picks:
				tokens.append(String(button.get_meta("zone_token")))
		return SkillZone.group_id(tokens)
	var slots: Array[String] = []
	var hand_count := 0
	for tile: Tile in _picks:
		var slot: String = tile.get_meta("zone_slot")
		if slot.is_empty(): hand_count += 1
		else: slots.append(slot)
	slots.sort()
	for op: Dictionary in _multi_options:
		if int(op.zone_selection.hand) == hand_count and op.zone_selection.slots == slots: return op.id
	return ""


func _confirm_multi() -> void:
	var offered := _multi_option()
	if not offered.is_empty(): _submit(offered)


func _sync_skill_caption() -> void:
	_caption.text = _skill_zone.get("tip",
		SkillZone.caption(_skill_effect, _skill_target_name, int(_skill_zone.get("group", {}).get("max", 0)), _picks.size()))
	accessibility_name = _caption.text


func _source_rows() -> bool:
	return _native_yinzhan or not _multi.is_empty()


func _add_source_rows(hand: Array, equip: Dictionary, target: Dictionary, treasure: bool) -> void:
	# UISelCardDlg mode 2 keeps the empty cells rather than centering only
	# the equipped cards. They have no command or mouse/keyboard target.
	var slots: Array = []
	for i in (5 if treasure else 4):
		# UISelCardDlg walks CARD_TYPE_ATT_HORSE before CARD_TYPE_DEF_HORSE.
		var column := (5 - i) if not _multi.is_empty() and i in [2, 3] else i
		var key: String = EQUIP_ORDER[column]
		if equip.has(key):
			slots.append(equip[key])
		elif target.get(key) is Dictionary and not target[key].is_empty():
			slots.append({"id": "", "face": target[key], "read_only": true})
		else:
			slots.append({"well": key, "label": EQUIP_WORDS[column]})
	_add_zone(0, hand)
	_add_zone(1, slots)
	if _yin_clock == null:
		_yin_clock = TimeBar.new()
		_yin_clock.name = "SourceYinZhanClock"
		add_child(_yin_clock)


func bind_source_clock(window: Dictionary) -> void:
	if _yin_clock != null:
		_yin_clock.bind_window(window if (_source_rows() or _skill_zone.get("clock", false)) and visible else {})


func present_intel(decision: Dictionary, who: String, enabled: bool, skill_title: String = "") -> void:
	var request := int(decision.request_id)
	var revision := int(decision.revision)
	if request != _request or revision != _revision:
		clear()
		_request = request
		_revision = revision
		_scroll.scroll_vertical = 0
		_private_read = true
		var word := &"card_name_2022"
		var from_mark: bool = decision.kind == "pcgz_read"
		_title.texture = CountryArt.mark("gz_vanguard") if from_mark else (
			HandArt.frame_texture(word) if HandArt.has_frame(word) else null)
		var intel: Dictionary = decision.get("intel", {})
		var picks:Dictionary={}
		_caption.text = "%s · 手牌 · 仅你可见" % who
		if not skill_title.is_empty():
			_title.texture=null # Do not borrow the printed 知己知彼 title for a character skill.
			intel={"cards":decision.get("private_read",[])}
			_caption.text=skill_title+" · "+_caption.text
			if decision.has("private_card_action"):
				for op:Dictionary in decision.options:
					if op.action==decision.private_card_action and int(op.card)>=0:picks[int(op.card)]=String(op.id)
		if decision.get("pc_bique_view", false):
			# MouBiQue L48–79 / UISelCardDlg L422–425, 983, 1556: no
			# options, controls or countdown drawn over the readonly hand row.
			_skill_zone = {"flags": SkillZone.HAND, "bique_read": true}
			_title.texture = SkillAssets.get_local("original_pc/hero_skill_titles/1633.png") as Texture2D
			_caption.text = ""
		if intel.has("hero"):
			var slot := "暗置副将" if intel.action == "gz_look_vice" else "暗置主将"
			_caption.text = "仅你可见 · %s的%s：%s" % [who, slot, Country.name_for(intel.hero)]
			_peek_face.texture = CountryArt.face(String(intel.hero))
			_peek_face.show()
			_peek_plate.show()
		else:
			var tiles: Array = []
			for card: Dictionary in intel.get("cards", []):
				tiles.append({"face":card,"read_only":not picks.has(int(card.id)),"id":picks.get(int(card.id),"")})
			if not tiles.is_empty():
				_add_zone(0, tiles)
		accessibility_name = ("裨阙 · %s的手牌 · 仅你可见" % who) if decision.get("pc_bique_view", false) else (
			_caption.text if not skill_title.is_empty() else (("先驱 · " if from_mark else "知己知彼 · ") + _caption.text))
	mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED if enabled else MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED if enabled and decision.has("private_card_action") else FOCUS_BEHAVIOR_DISABLED
	visible = enabled


func _add_zone(index: int, items: Array) -> void:
	var row := Control.new()
	row.name = KEYS[index].capitalize() + "Zone"
	_column.add_child(row)
	var bg := _image(row, ZONE_BACK)
	var rail := _image(row, RAIL)
	var label := Art.overlay_caption("", 15)
	label.clip_text = true
	row.add_child(label)
	var tiles: Array[Control] = []
	for item: Dictionary in items:
		if item.has("well"):
			var slot := _image(row, ZONE_BACK)
			slot.name = "EquipWell_" + String(item.well)
			var text_at := Art.overlay_caption(item.label, 28, Color8(104, 94, 84))
			text_at.add_theme_color_override(&"font_outline_color", Color.TRANSPARENT)
			text_at.mouse_filter = MOUSE_FILTER_IGNORE
			U.fit(text_at, slot)
			tiles.append(slot)
			continue
		var b: Button
		if item.has("back") and (not _multi.is_empty() or not _skill_zone.is_empty()):
			var back := Tile.new()
			back.setup_back("暗手牌 %d" % (int(item.back) + 1))
			back.name = "ZoneBack_%d" % int(item.back)
			b = back
		elif item.has("back"):
			b = Button.new()
			HandArt.replace_native_paint(b)
			b.name = "ZoneBack_%d" % int(item.back)
			b.add_theme_stylebox_override(&"focus", Art.focus_style())
			b.accessibility_name = "暗手牌 %d · 随机选择" % (int(item.back) + 1)
			b.tooltip_text = "随机选择一张暗手牌"
			b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			var back := _image(b, HandArt.frame_texture(&"card0"))
			back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		else:
			var tile := Tile.new()
			tile.setup(item.face, true, false, false, item.get("read_only", false), true)
			tile.name = "ZoneFace_%d" % int(item.face.id)
			if _skill_zone.get("sifeng_recover", false) and item.has("card_tip"):
				# UISelCardDlg L1030–1035 supplies y=40. PlayCardUI L979,
				# L1229,1242–1245: root at +30 and the plain text label
				# at offset + FONT_SIZE(28)/2 + FONT_SIZE + 2.
				tile.set_card_tip(String(item.card_tip), Tile.FACE.y - 114.0)
			b = tile
		# Scroll touch motion can cancel a press before the release.
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		if not item.get("read_only", false):
			if _skill_zone.has("group"):
				b.set_meta("zone_token", String(item.id))
				b.pressed.connect(_pick_multi.bind(b))
			elif _multi.is_empty():
				b.pressed.connect(_submit.bind(String(item.id)))
			else:
				b.set_meta("zone_slot", String(item.slot))
				b.pressed.connect(_pick_multi.bind(b))
		row.add_child(b)
		tiles.append(b)
		_buttons.append(b)
	_groups.append({"index": index, "root": row, "bg": bg, "rail": rail, "label": label, "tiles": tiles})


func arrange(usable: Rect2, pixels: float, board := Vector2.ZERO) -> void:
	if not visible or usable.size.x <= 1.0 or usable.size.y <= 1.0:
		return
	if _source_rows():
		_arrange_source_rows(board if board != Vector2.ZERO else usable.size)
		return
	if not _skill_zone.is_empty():
		_arrange_skill_rows(board if board != Vector2.ZERO else usable.size)
		return
	if _private_read and _peek_face.texture != null:
		_arrange_private_portrait(usable, pixels)
		return
	_scroll.show()
	# Original UISelCardDlg uses physical card dimensions and wenq labels.
	# Keep those proportions as the table grows instead of drawing a tiny
	# fixed-pixel row across the whole screen. Narrow screens still scroll.
	var zoom := maxf(1.0, minf(board.x / 1334.0, board.y / 750.0) * pixels) if _ordinary_choice else 1.0
	if _ordinary_choice:
		var biggest := 1
		for group in _groups:
			biggest = maxi(biggest, int(group.tiles.size()))
		var desired_w := clampf(116.0 * float(mini(biggest, 7)) + 100.0, 405.0, 910.0) * zoom / pixels
		var bounded := minf(usable.size.x, desired_w)
		usable.position.x += (usable.size.x - bounded) * 0.5
		usable.size.x = bounded
	var compact := usable.size.x * pixels < (355.0 if _ordinary_choice else 310.0)
	var gap_px := (8.0 if _ordinary_choice else 4.0) * zoom
	var header_px := (30.0 if compact else (54.0 if _ordinary_choice else 40.0)) * zoom
	var caption_px := (26.0 if compact else (38.0 if _ordinary_choice else 26.0)) * zoom
	var sb := _scroll.get_v_scroll_bar()
	var bar := maxf(12.0 / pixels, sb.get_combined_minimum_size().x)
	# Reserve scrollbar space even when not needed so reflow cannot clip a
	# card when the viewport just crosses the vertical scroll threshold.
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	var width := maxf(1.0, usable.size.x - bar)
	# Keep the card name and action fixed when a narrow screen has to
	# scroll through the source zones.
	var masthead_px := header_px + caption_px + gap_px
	var stack_px := masthead_px + gap_px * maxi(0, _groups.size() - 1)
	var label_px := 22.0 if compact else 0.0
	var row_pad_px := 4.0
	var rails_px := (45.0 if _ordinary_choice else 32.0) * zoom if not compact else 0.0
	var strip_px := maxf(MIN_HIT, width * pixels - rails_px - 2.0 * row_pad_px)
	var desired := (82.0 if compact else 116.0) * zoom if _ordinary_choice else (74.0 if compact else 104.0)
	var height_fit := (usable.size.y * pixels - stack_px) / maxf(1.0, float(_groups.size())) - label_px - 2.0 * row_pad_px
	var minimum := (0.82 * desired if _ordinary_choice and not compact else MIN_HIT)
	if _ordinary_choice:
		var one_full_row := (usable.size.y * pixels - masthead_px - label_px - 2.0 * row_pad_px) * Tile.FACE.x / Tile.FACE.y
		minimum = minf(minimum, maxf(MIN_HIT, one_full_row))
	var face_w_px := minf(strip_px, clampf(height_fit * Tile.FACE.x / Tile.FACE.y, minimum, desired))
	var cell := Vector2(face_w_px, face_w_px * Tile.FACE.y / Tile.FACE.x) / pixels
	var unit := cell.x / Tile.FACE.x
	var font: Font = _font if compact else Art.overlay_font()
	_caption.add_theme_font_override(&"font", font)
	_caption.add_theme_font_size_override(&"font_size", roundi(((16.0 if compact else 23.0) * zoom if _ordinary_choice else (12.0 if compact else 16.0)) / pixels))
	_caption.add_theme_constant_override(&"outline_size", maxi(2, roundi(3.0 * zoom / pixels)) if _ordinary_choice else roundi(2.0 / pixels))
	_column.add_theme_constant_override(&"separation", roundi(gap_px / pixels))
	var header := Vector2(usable.size.x, header_px / pixels)
	_rect(_header, Rect2(Vector2.ZERO, header))
	_rect(_caption, Rect2(0, header.y, usable.size.x, caption_px / pixels))
	var bg_scale := minf(header.x / TITLE_BACK.get_width(), header.y / TITLE_BACK.get_height())
	_banner.scale = Vector2.ONE * bg_scale
	_banner.size = header / bg_scale
	if _ordinary_choice:
		_caption.add_theme_color_override(&"font_color", Art.INK)
		# Draw the native backing behind the scroll and caption, rather
		# than a compressed decorative strip underneath the title.
		move_child(_header, 0)
		_title.position = Vector2.ZERO
	for group in _groups:
		var count: int = group.tiles.size()
		var capacity := maxi(1, floori((strip_px + gap_px) / (face_w_px + gap_px)))
		var columns := mini(count, capacity)
		var lines := ceili(float(count) / columns)
		var extent := lines * cell.y + ((lines - 1) * gap_px + label_px + 2.0 * row_pad_px) / pixels
		group.root.custom_minimum_size.y = extent
		var row_base := (row_pad_px + label_px) / pixels
		var left := (row_pad_px + rails_px) / pixels
		var strip := strip_px / pixels
		_rect(group.bg, Rect2(left, 0, maxf(1.0, width - left), extent))
		group.rail.visible = not compact
		group.label.text = TITLES[group.index] if compact else VERTICAL[group.index]
		group.label.add_theme_font_override(&"font", font)
		group.label.add_theme_font_size_override(&"font_size", roundi(((15.0 if compact else 19.0) * zoom if _ordinary_choice else (11.0 if compact else 12.0)) / pixels))
		if compact:
			_rect(group.label, Rect2(0, 0, width, label_px / pixels))
		else:
			var rail_height := minf(extent, 111.0 * zoom / pixels)
			var box := Rect2(0, (extent - rail_height) * 0.5, (rails_px - 3.0) / pixels, rail_height)
			_rect(group.rail, box)
			_rect(group.label, box)
		for i in count:
			var line := floori(float(i) / columns)
			var at := i % columns
			var cells := mini(columns, count - line * columns)
			var span := cells * cell.x + (cells - 1) * gap_px / pixels
			var x := left + (strip - span) * 0.5 + at * (cell.x + gap_px / pixels)
			var origin := Vector2(x, row_base + line * (cell.y + gap_px / pixels))
			var b: Button = group.tiles[i]
			if b is Tile:
				b.set_slot(origin, cell.x, unit)
			else:
				_rect(b, Rect2(origin, cell))
		stack_px += extent * pixels
	var height := minf(usable.size.y, (stack_px + 1.0) / pixels)
	size = Vector2(usable.size.x, height)
	if _ordinary_choice:
		_banner.size = size / bg_scale
	position = Vector2(usable.position.x, clampf(usable.get_center().y - height * 0.5, usable.position.y, usable.end.y - height))
	_rect(_scroll, Rect2(0, masthead_px / pixels, size.x, maxf(1.0, height - masthead_px / pixels)))


func _arrange_source_rows(board: Vector2) -> void:
	# UISelCardDlg:857–951,1081–1181 and SgsConfig:67–76.
	# The scrollable replay/small-lane picker above is not this retail window.
	var fit := minf(board.x / 1334.0, board.y / 750.0)
	var lane := board.x / fit
	var content_h := 2 * Tile.FACE.y + 10 + 30
	var clock_h := TimeBar.DESIGN.y if _yin_clock.visible else 0.0
	var button_h := 66 if _multi_confirm != null else 0
	var h := 50 + content_h + clock_h + 40 + 40 + button_h
	scale = Vector2.ONE * fit
	size = Vector2(lane, h)
	position = Vector2(0, (board.y - h * fit) * 0.5)
	move_child(_header, _scroll.get_index())
	_rect(_header, Rect2(0, 0, lane, 47))
	_banner.scale = Vector2.ONE
	_banner.size = size
	_scroll.show()
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_column.add_theme_constant_override(&"separation", 7) # 3 of the 10px gap is the face offset.
	var row_top := 70 if not _multi.is_empty() else 50 # 35 + (404 - 278 - 91)
	_rect(_scroll, Rect2(0, row_top, lane, 2 * Tile.FACE.y + 16))
	var cols: int = _groups[1].tiles.size()
	var content_w := lane - 334.0 + (cols - 4) * Tile.FACE.x
	var calc_width := (cols + 3) * Tile.FACE.x + 2 * 25 + 20
	var left := (lane - content_w) * 0.5 + maxf(0.0, (content_w - calc_width) * 0.5)
	# Absolute left coordinate is the start of the scale9 hand strip;
	# actual cards sit 3 pixels lower than the backing sprite.
	var strip_w := (cols + 3) * Tile.FACE.x + 25 + 60
	for group in _groups:
		group.root.custom_minimum_size.y = Tile.FACE.y + 3
		var equipment_row: bool = group.index == 1
		var tiles: Array[Control] = group.tiles
		var step := (Tile.FACE.x + (2.0 if not _multi.is_empty() else 0.0)) if equipment_row else minf(Tile.FACE.x, (strip_w - Tile.FACE.x) / maxi(1, tiles.size() - 1))
		var rail := RAIL.get_size()
		var rail_at := Vector2(left - rail.x - (2.0 if equipment_row else 4.0), (Tile.FACE.y - rail.y) * 0.5)
		group.rail.show()
		group.bg.visible = not equipment_row
		_rect(group.bg, Rect2(left, 0, strip_w, Tile.FACE.y))
		_rect(group.rail, Rect2(rail_at, rail))
		group.label.text = VERTICAL[group.index]
		group.label.add_theme_font_override(&"font", Art.FONT)
		group.label.add_theme_font_size_override(&"font_size", 28)
		group.label.add_theme_color_override(&"font_color", Color8(226, 225, 217))
		group.label.add_theme_constant_override(&"outline_size", 0)
		_rect(group.label, Rect2(rail_at, rail))
		for i in tiles.size():
			var at := Vector2(left + i * step + (2.0 if equipment_row else 0.0), 3)
			var tile := tiles[i]
			var exposed := step if not equipment_row and not _multi.is_empty() and i < tiles.size() - 1 else Tile.FACE.x
			if tile is Tile:
				tile.set_slot(at, exposed, 1.0, 0.0, _multi.is_empty())
			else:
				_rect(tile, Rect2(at, Tile.FACE))
	# UIGameBaseDlg:580,588,605 and 716: button layer, then
	# horizontally 0.8× clock, then the separate gold caption.
	var button_top := 35 + content_h + 20
	_yin_clock.scale.x = 0.8 if not _multi.is_empty() else 1.0
	_yin_clock.position = Vector2((lane - TimeBar.DESIGN.x * _yin_clock.scale.x) * 0.5, button_top + button_h)
	_caption.add_theme_font_override(&"font", Art.overlay_font())
	_caption.add_theme_font_size_override(&"font_size", 24)
	_caption.add_theme_color_override(&"font_color", Color8(221, 187, 78))
	_caption.add_theme_constant_override(&"outline_size", 0)
	_rect(_caption, Rect2(0, button_top + button_h + clock_h, lane, 40))
	if _multi_confirm != null:
		var button_size := _multi_confirm.custom_minimum_size
		_rect(_multi_confirm, Rect2(Vector2((lane - button_size.x) * 0.5,
			button_top + (button_h - button_size.y) * 0.5), button_size))


func _arrange_skill_rows(board: Vector2) -> void:
	# UISelCardDlg:857–905 uses a hand strip plus a common lower row;
	# equipment and judgment sit next to each other, never on three rows.
	var fit := minf(board.x / 1334.0, board.y / 750.0)
	var lane := board.x / fit
	var flags := int(_skill_zone.flags)
	if _skill_zone.has("single_row"):
		flags = SkillZone.HAND
	var hand_row := (flags & SkillZone.HAND) != 0
	var lower_row := (flags & (SkillZone.EQUIP | SkillZone.JUDGE)) != 0
	var rows := int(hand_row) + int(lower_row)
	var content_h := rows * Tile.FACE.y + (rows - 1) * 10.0 + 30.0
	var button_h := 66.0 if _skill_cancel != null or _multi_confirm != null else 0.0
	var clock_height := TimeBar.DESIGN.y if _yin_clock != null and _yin_clock.visible else 0.0
	# UIGameBaseDlg:531–535 adds bottom padding beneath the timer and tip.
	var tail := 40.0 if _skill_zone.get("clock", false) else 0.0
	var bique_read: bool = _skill_zone.get("bique_read", false)
	var height := 50.0 + content_h + 40.0 + button_h + clock_height + tail
	scale = Vector2.ONE * fit
	size = Vector2(lane, height)
	position = Vector2(0, (board.y - height * fit) * 0.5)
	move_child(_header, _scroll.get_index())
	_rect(_header, Rect2(0, 0, lane, 47))
	_banner.scale = Vector2.ONE
	_banner.size = size
	if bique_read and _title.texture != null:
		var extent := _title.texture.get_size()
		_title.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
		_rect(_title, Rect2(Vector2((lane - extent.x) * 0.5, 0), extent))
	else:
		_title.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# Position individual rows ourselves so the two lower regions share Y.
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rect(_scroll, Rect2(0, 50, lane, rows * Tile.FACE.y + 16))
	var equipment_width := 5.0 * Tile.FACE.x + 8.0
	var judgment_width := 3.0 * Tile.FACE.x + 4.0
	# UISelCardDlg:1106,1266,1309: equipment span + label width
	# (SgsConfig:76 = 25) + gap 20 + judgment inset 40 - equip inset 2.
	var judgment_delta := 5.0 * Tile.FACE.x + 25.0 + 20.0 + 40.0 - 2.0
	var pair := (flags & (SkillZone.EQUIP | SkillZone.JUDGE)) == (SkillZone.EQUIP | SkillZone.JUDGE)
	var left := (lane - (judgment_delta + judgment_width if pair else equipment_width)) * 0.5
	var lower_y := Tile.FACE.y + 10.0 if hand_row else 0.0
	for group in _groups:
		group.root.custom_minimum_size = Vector2.ZERO
		# Move rows out of VBox (needed only by old scrollable dialogs).
		if group.root.get_parent() == _column:
			group.root.reparent(self, false)
		var x := left
		var y := 50.0 + (lower_y if group.index != 0 else 0.0)
		var width := equipment_width
		if group.index == 1 and _skill_zone.get("equip_center", false):
			# UISelCardDlg:1163–1169 positions the first well at
			# cx minus (equipment slots - 1) column strides, plus 2.
			x = lane * 0.5 - (group.tiles.size() - 1) * (Tile.FACE.x + 2.0) + 2.0
		if group.index == 0:
			# UIGameBaseDlg:16 and UISelCardDlg:903–905 reserve 1000
			# plus one card column when the treasure slot is present.
			width = minf(lane - 100.0, 1000.0 + Tile.FACE.x + 2.0)
			x = (lane - width) * 0.5
		elif group.index == 2:
			width = judgment_width
			x = left + judgment_delta if pair else (lane - width) * 0.5
		_rect(group.root, Rect2(x, y, width, Tile.FACE.y))
		group.bg.visible = group.index == 0
		_rect(group.bg, Rect2(0, 0, width, Tile.FACE.y))
		var rail := Rect2(-RAIL.get_width() - 3.0, (Tile.FACE.y - RAIL.get_height()) * 0.5, RAIL.get_width(), RAIL.get_height())
		_rect(group.rail, rail)
		# UISelCardDlg:1043–1050 inserts newline between the supplied characters.
		group.label.text = "\n".join(String(_skill_zone.single_row).split("")) if _skill_zone.has("single_row") else VERTICAL[group.index]
		group.label.add_theme_font_override(&"font", Art.FONT)
		group.label.add_theme_font_size_override(&"font_size", 28)
		group.label.add_theme_color_override(&"font_color", Color8(226, 225, 217))
		group.label.add_theme_constant_override(&"outline_size", 0)
		_rect(group.label, rail)
		var count: int = group.tiles.size()
		var step := Tile.FACE.x + 2.0
		if group.index == 0:
			step = minf(Tile.FACE.x, (width - Tile.FACE.x) / maxi(1, count - 1))
		for i in count:
			var tile: Control = group.tiles[i]
			var at := Vector2(i * step, 3)
			if tile is Tile:
				tile.set_slot(at, step if group.index == 0 and i < count - 1 else Tile.FACE.x, 1.0)
			else:
				_rect(tile, Rect2(at, Tile.FACE))
	var caption_top := 50.0 + content_h + button_h
	if clock_height > 0:
		_yin_clock.scale.x = 0.8 # UIGameBaseDlg:716
		_yin_clock.position = Vector2((lane - TimeBar.DESIGN.x * 0.8) * 0.5, caption_top)
	if _skill_cancel != null:
		var extent := _skill_cancel.background_texture.get_size()
		var anchor_x := 200.0 if _multi_confirm != null else 0.0 # UISelCardDlg:1376–1417
		var anchor_y := (button_h - extent.y) * 0.5 if _multi_confirm != null else 0.0
		_rect(_skill_cancel, Rect2(Vector2((lane - extent.x) * 0.5 + anchor_x, 50.0 + content_h + anchor_y), extent))
	if _multi_confirm != null:
		var extent := _multi_confirm.background_texture.get_size()
		_rect(_multi_confirm, Rect2(Vector2((lane - extent.x) * 0.5, 50.0 + content_h + (button_h - extent.y) * 0.5), extent))
	_caption.add_theme_font_override(&"font", Art.overlay_font())
	_caption.add_theme_font_size_override(&"font_size", 24)
	_caption.add_theme_color_override(&"font_color", Color8(221, 187, 78))
	_caption.add_theme_constant_override(&"outline_size", 0)
	_rect(_caption, Rect2(0, caption_top + clock_height, lane, 40))


func _arrange_private_portrait(usable: Rect2, pixels: float) -> void:
	var width := minf(usable.size.x, 440.0 / pixels)
	var height := minf(usable.size.y, 240.0 / pixels)
	size = Vector2(width, height)
	position = usable.get_center() - size * 0.5
	var title_h := minf(42.0 / pixels, height * 0.20)
	var caption_h := minf(34.0 / pixels, height * 0.28)
	_rect(_peek_plate, Rect2(Vector2.ZERO, size))
	_rect(_header, Rect2(0, 0, width, title_h))
	_banner.scale = Vector2.ONE * minf(width / TITLE_BACK.get_width(), title_h / TITLE_BACK.get_height())
	_banner.size = _header.size / _banner.scale
	_caption.add_theme_font_override(&"font", Art.overlay_font())
	_caption.add_theme_font_size_override(&"font_size", roundi(clampf(width * pixels / 24.0, 13.0, 19.0) / pixels))
	_caption.add_theme_constant_override(&"outline_size", roundi(2.0 / pixels))
	_rect(_caption, Rect2(5, height - caption_h, width - 10, caption_h))
	_rect(_peek_face, Rect2(0, title_h + 4, width, maxf(1.0, height - title_h - caption_h - 8)))
	_scroll.hide()


func clear() -> void:
	hide()
	_title.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_private_read = false
	_ordinary_choice = false
	_native_yinzhan = false
	_multi = {}
	_multi_options = []
	_picks.clear()
	_skill_zone = {}
	if _skill_cancel != null:
		remove_child(_skill_cancel)
		_skill_cancel.queue_free()
		_skill_cancel = null
	if _multi_confirm != null:
		remove_child(_multi_confirm)
		_multi_confirm.queue_free()
		_multi_confirm = null
	bind_source_clock({})
	if _header.get_index() < _scroll.get_index(): move_child(_header, _scroll.get_index())
	scale = Vector2.ONE
	accessibility_name = ""
	_caption.text = ""
	_caption.add_theme_color_override(&"font_color", Art.INK)
	_peek_face.texture = null
	_peek_face.hide()
	_peek_plate.hide()
	_request = -1
	_revision = -1
	_buttons.clear()
	for group in _groups:
		group.root.get_parent().remove_child(group.root)
		group.root.queue_free()
	_groups.clear()


func _submit(option: String) -> void:
	if visible and _request >= 0:
		chosen.emit(option, _request, _revision)


static func _image(parent: Control, art: Texture2D) -> TextureRect:
	var image := TextureRect.new()
	image.texture = art
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_SCALE
	image.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image


static func _rect(node: Control, bounds: Rect2) -> void:
	node.position = bounds.position
	node.size = bounds.size
