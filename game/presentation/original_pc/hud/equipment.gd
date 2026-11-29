extends Control
## Public equipment plate. Original EquipArea positions are in the
## upright face's coordinate space. Only the local slots accept materials.

signal material_picked(id: int)

const M := preload("res://content/identity_military_deck.gd")
const Art := preload("res://presentation/original_pc/hud/hud_art.gd")
const Paint := preload("res://presentation/original_pc/hand/hand_art.gd")
const Y := preload("res://content/pc_yongjian.gd")
const C := preload("res://content/identity_catalog.gd")
const CountryArt := preload("res://presentation/original_pc/country/country_art.gd")
const TYPES := {"zhuge": 23, "qinggang": 25, "bagua": 16}
const SUITS := {"heart": "hongxin", "diamond": "fangpian", "spade": "heitao", "club": "caohua"}
const DESIGN := Vector2(138, 106)
const SLOTS := M.SLOTS + ["combined_mount"]
# EquipArea.lua:13–17, ordinary equipment row positions. Both mounts share one row.
const POSITIONS := [Vector2(3, 37), Vector2(3, 59), Vector2(72, 81), Vector2(3, 81), Vector2(3, 103), Vector2(3, 81)]
const HORSE_COLORS := {"heart": 0, "diamond": 1, "spade": 2, "club": 3}
const HORSE_RANKS := {"heart": [5, 13], "diamond": [13], "spade": [5, 13], "club": [5, 13]}
const LANDING_ROOT := "res://assets/local/original_pc/equip_landing/"
const LANDING_DELAY := 0.333
const LANDING_FADE := 0.2

var local := false
var _buttons: Array[Button] = []
var _cards: Array[Dictionary] = [{}, {}, {}, {}, {}, {}]
var _chosen: Array[int] = []
var _fresh_slots: Dictionary[int, int] = {}
var _landing_fades: Dictionary[int, Tween] = {}
var _landing_lights: Dictionary[int, Node2D] = {}


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = DESIGN
	hide()
	for i in range(SLOTS.size()):
		var button := Button.new()
		button.name = SLOTS[i].capitalize()
		button.position = POSITIONS[i]
		button.size = Vector2(66.0 if i in [2, 3] else 132.0, 22)
		Paint.replace_native_paint(button)
		button.mouse_filter = MOUSE_FILTER_STOP if local else MOUSE_FILTER_IGNORE
		button.focus_mode = FOCUS_NONE
		button.disabled = true
		button.focus_entered.connect(button.queue_redraw)
		button.focus_exited.connect(button.queue_redraw)
		button.hide()
		button.draw.connect(_paint_slot.bind(button, i))
		button.pressed.connect(_pick.bind(i))
		add_child(button)
		_buttons.append(button)


func set_brand_visible(presented: bool) -> void:
	# EquipArea L20–25: use the brand layout for the two mount labels.
	_buttons[2].position.x = 58.0 if presented else POSITIONS[2].x
	_buttons[3].position.x = 0.0 if presented else POSITIONS[3].x


func present(weapon: Dictionary, armor: Dictionary, alive: bool, state: Dictionary = {}) -> void:
	_fresh_slots.clear()
	var slots: Array = [weapon, armor]
	for slot in SLOTS.slice(2):
		slots.append(state.get(slot, {}))
	var used := 0
	for i in slots.size():
		_update_slot(i, slots[i] if alive else {})
		used += int(not _cards[i].is_empty())
	visible = used > 0
	if not _cards[4].is_empty() and _cards[4].type in ["muniu", "gz_muniu"]:
		_buttons[4].tooltip_text = C.card_description(_cards[4].type) + "\n粮：%d 张" % int(state.get("cargo_count", 0))


func _update_slot(i: int, card: Dictionary) -> void:
	# Only the fields painted, not a rule state or a reference to the view.
	var snapshot: Dictionary = {} if card.is_empty() else {
		"id": card.id, "type": card.type, "rank": card.rank, "suit": card.suit,
	}
	if _cards[i] == snapshot:
		return
	var piece := _buttons[i]
	_stop_landing(i)
	_cards[i] = snapshot
	if not card.is_empty():
		_fresh_slots[i] = int(card.id)
	piece.visible = not card.is_empty()
	piece.disabled = true
	piece.focus_mode = FOCUS_NONE
	piece.tooltip_text = C.card_description(card.get("type", ""))
	piece.accessibility_name = "" if card.is_empty() else "%s%s · 已装备 · %s" % [
		C.SUITS.get(card.suit, ""), C.RANKS[int(card.rank)], C.card_name(card.type)]
	piece.queue_redraw()


## The board calls this only for a newly published equip event. A restored
## snapshot, selected hand card or later equipment skill leaves the slots static.
func slot_for_card(card: int) -> Control:
	for i in _cards.size():
		if int(_cards[i].get("id", -1)) == card:
			return _buttons[i]
	return null


func play_landing(card: String) -> void:
	for i in _fresh_slots.keys():
		if _cards[i].get("type") != card:
			continue
		_fresh_slots.erase(i)
		var file := "slot_mount.tscn" if SLOTS[i] in ["offensive_mount", "defensive_mount"] else "slot_item.tscn"
		var path := LANDING_ROOT + file
		var scene := load(path) as PackedScene if ResourceLoader.exists(path, "PackedScene") else null
		if scene == null:
			return # A source-only checkout must not hide otherwise readable equipment.
		var piece := _buttons[i]
		piece.self_modulate.a = 0.0
		var tween := create_tween()
		_landing_fades[i] = tween
		# EquipCard:264–280: the slot image and its delayed CSB are independent
		# from EquipArea:130–134, which starts the board sound immediately.
		tween.tween_interval(LANDING_DELAY)
		tween.tween_property(piece, ^"self_modulate:a", 1.0, LANDING_FADE)
		tween.tween_interval(LANDING_DELAY)
		tween.tween_callback(_play_landing_light.bind(i, scene))
		return


func _play_landing_light(index: int, scene: PackedScene) -> void:
	_landing_fades.erase(index)
	var piece := _buttons[index]
	var light := scene.instantiate() as Node2D
	light.name = "EquipSlotLandingLight"
	light.position = piece.size * 0.5
	piece.add_child(light)
	_landing_lights[index] = light
	light.playback_finished.connect(_landing_finished.bind(index, light), CONNECT_ONE_SHOT)
	light.play_once()


func _landing_finished(index: int, light: Node2D) -> void:
	if _landing_lights.get(index) == light:
		_landing_lights.erase(index)
	light.queue_free()


func _stop_landing(i: int) -> void:
	if _landing_fades.has(i):
		_landing_fades[i].kill()
		_landing_fades.erase(i)
		_buttons[i].self_modulate.a = 1.0
	if _landing_lights.has(i):
		var light := _landing_lights[i]
		_landing_lights.erase(i)
		light.stop_and_hide()
		light.queue_free()


func stop_landings() -> void:
	for i in _buttons.size():
		_stop_landing(i)
	_fresh_slots.clear()


func allow_material(options: Array, selected: int) -> void:
	var chosen: Array[int] = []
	if selected >= 0: chosen.append(selected)
	allow_material_group(options, chosen)


func allow_material_group(options: Array, selected: Array[int]) -> void:
	# The array is empty for waiting, replay, auto or other read-only states.
	var before := _chosen
	_chosen = selected.duplicate()
	for i in range(SLOTS.size()):
		var card := _cards[i]
		if card.is_empty():
			continue
		var id: int = card.id
		var enabled := local and options.any(func(option: Dictionary) -> bool: return int(option.card) == id)
		var piece := _buttons[i]
		if piece.disabled == enabled:
			piece.disabled = not enabled
			piece.focus_mode = FOCUS_ALL if enabled else FOCUS_NONE
			piece.mouse_default_cursor_shape = CURSOR_POINTING_HAND if enabled else CURSOR_ARROW
			piece.queue_redraw()
		elif (id in before) != (id in selected):
			piece.queue_redraw()


func _pick(i: int) -> void:
	if local and not _buttons[i].disabled and not _cards[i].is_empty():
		material_picked.emit(int(_cards[i].id))


func _draw() -> void:
	Art.paint(self, &"equip_background", Vector2(-2, 0))


func _paint_slot(button: Button, index: int) -> void:
	var card := _cards[index]
	if card.is_empty():
		return
	var chosen := int(card.id) in _chosen and local
	if chosen or not button.disabled:
		button.draw_rect(Rect2(Vector2.ZERO, button.size),
			Color("#d9bb684a") if chosen else Color("#bdaa6a29"))
	if index in [2, 3]:
		_paint_mount(button, card, index == 3)
	else:
		_paint_item(button, card)
	if button.has_focus():
		button.draw_rect(Rect2(Vector2(1, 1), button.size - Vector2(2, 2)), Color("#ffe9af"), false, 2.0)


func _paint_item(button: Button, card: Dictionary) -> void:
	var spell: int = TYPES.get(card.type, M.RETAIL_ART.get(card.type, Y.RETAIL_ART.get(card.type, 0)))
	if TYPES.has(card.type):
		Art.paint(button, StringName("equip_ico_%d" % spell), Vector2(5, 0))
		Art.paint(button, StringName("equip_cardname_%d" % spell), Vector2(49, 0))
	elif spell > 0:
		Paint.paint(button, StringName("equip_ico_%d" % spell), Vector2(5, 0))
		Paint.paint(button, StringName("equip_cardname_%d" % spell), Vector2(49, 0))
		if M.RANGES.has(card.type) and int(M.RANGES[card.type]) > 2:
			Paint.paint(button, StringName("equip_range_%d" % int(M.RANGES[card.type])), Vector2(109, 0))
		elif Y.WEAPON_RANGES.get(card.type, -1) == 0:
			Paint.paint(button, &"equip_range_0", Vector2(109, 0))
		elif M.RANGES.has(card.type) or Y.WEAPON_RANGES.has(card.type):
			Art.paint(button, &"equip_range_2", Vector2(109, 0))
	if SUITS.has(card.suit) and int(card.rank) in range(1, 14):
		Art.paint(button, StringName("equip_%s_%d" % [SUITS[card.suit], card.rank]), Vector2(21, 0))
	if spell in [23, 25]:
		Art.paint(button, &"equip_range_1" if spell == 23 else &"equip_range_2", Vector2(109, 0))
	elif spell == 0:
		var reach := int(CountryArt.RANGE.get(card.type, 0))
		var word := C.card_name(card.type)
		var points := mini(18, floori((62.0 if reach > 0 else 80.0) / maxf(1.0, word.length())))
		button.draw_string(Art.FONT, Vector2(49, 17), word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points, Color.WHITE)
		if reach > 0:
			button.draw_string(Art.FONT, Vector2(112, 17), str(reach), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color("#eedcab"))


func _paint_mount(button: Button, card: Dictionary, defensive: bool) -> void:
	# ExtendDefHorse.lua and ExtendAttHorse.lua use the original bitmap glyphs
	# and the smaller suit/rank strip, not a second copy of the equip rank.
	Paint.paint(button, &"horse_sign_plus" if defensive else &"horse_sign_minus", Vector2(10, 2))
	if card.type == "gz_jun_liulong":
		button.draw_string(Art.FONT, Vector2(25, 18), "3", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, Color("#efe8c4"))
	else:
		Paint.paint(button, &"horse_distance_one", Vector2(26, 2))
	if card.rank in HORSE_RANKS.get(card.suit, []):
		Paint.paint(button, StringName("horse_%d_%d" % [HORSE_COLORS[card.suit], card.rank]), Vector2(36, 2.5))
	elif SUITS.has(card.suit):
		Art.paint(button, StringName("equip_%s_%d" % [SUITS[card.suit], card.rank]), Vector2(34, 0))
