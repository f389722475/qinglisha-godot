extends Control
## ZhenWei1540:519–541 configures one UIZhenFengDlg group. All picks are
## provisional until one ordered confirmation, using the existing room clock.
signal submitted(id: String, stamp: Vector2i)

const Rules := preload("res://rules/pc_native_mougong_commitment_rules.gd")
const Chrome := preload("res://presentation/original_pc/table/shi_zhenfeng_dialog.gd")
const Art := preload("res://presentation/original_pc/table/portrait_art.gd")
const Hud := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const Clock := preload("res://presentation/original_pc/hud/self_timebar.gd")
const Action := preload("res://presentation/original_pc/hand/decision_button.gd")
const Texts := preload("res://content/pc_hero_skill_text.gd")
const TITLE := "original_pc/skill_zone_titles/game_skill_tittle_1540.png"
const INVALID := Vector2i(-1, -1)

var stamp := INVALID
var _spec: Dictionary = {}
var _selected: Array[int] = []
var _buttons: Dictionary = {}
var _submitted := false
var _band: NinePatchRect
var _header: TextureRect
var _spell: TextureButton
var _confirm: Action
var _clock := Clock.new()
var _tip: Label
var _help: Chrome.PropTip


func _ready() -> void:
	name = "PCZhenWeiEffects"
	z_index = 34
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_band = Chrome._patch(self, Chrome._tex(Chrome.TAG + "game_skill_tittle_bg.png"),
			Vector2.ZERO, Vector2.ZERO, [659, 72, 674, 52])
	_header = Art.pic(_band, Chrome._tex(TITLE), Vector2.ZERO)
	_header.name = "ZhenWeiEffectsTitle"
	_spell = Art.hit(_band, "ZhenWeiSpell", "镇围", Chrome._tex(Chrome.ROOT + "brawl_btn_spell.png"),
			Vector2.ZERO, Vector2(140, 54))
	var spell_text := Chrome._tex("original_pc/hero_skill_titles/1540.png")
	if spell_text != null:
		Art.pic(_spell, spell_text, (_spell.size - spell_text.get_size()) * 0.5)
	_spell.pressed.connect(_describe)
	_confirm = Chrome.panel_action(true)
	_confirm.name = "ZhenWeiConfirm"
	Art.mount(_band, _confirm, Vector2.ZERO, _confirm.custom_minimum_size)
	_confirm.pressed.connect(_submit)
	_clock.name = "ZhenWeiEffectClock"
	_clock.scale.x = 0.8
	_band.add_child(_clock)
	_tip = Art.label(_band, "", Vector2.ZERO, Vector2.ZERO, 24, Color8(221,187,78))
	_tip.name = "ZhenWeiEffectTip"
	_tip.add_theme_font_override("font", Hud.FONT)
	_tip.add_theme_constant_override("outline_size", 0)
	resized.connect(_layout)
	hide()


func present(d: Dictionary, window: Dictionary, uncovered: bool) -> void:
	var spec: Dictionary = d.get("pc_zhenwei_effects", {})
	if spec.is_empty():
		stamp = INVALID
		_spec = {}
		_clock.bind_window({})
		if _help != null: _help.hide()
		hide()
		return
	var next_stamp := Vector2i(int(d.request_id), int(d.revision))
	if stamp != next_stamp or _spec != spec:
		stamp = next_stamp
		_spec = spec.duplicate(true)
		_selected.clear()
		_submitted = false
		if _help != null: _help.hide()
		for b: Button in _buttons.values():
			_band.remove_child(b)
			b.queue_free()
		_buttons.clear()
		for row: Dictionary in spec.get("effects", []):
			var key := int(row.key)
			var b := Chrome.effect_button(_band, "ZhenWeiEffect_%d" % key, String(row.label))
			b.pressed.connect(_toggle.bind(key))
			_buttons[key] = b
	_tip.text = String(d.get("hint", ""))
	visible = uncovered and not _submitted
	_clock.bind_window(window if visible else {})
	_layout()
	_refresh()


func _toggle(key: int) -> void:
	if not is_visible_in_tree() or _submitted:
		return
	var index := _selected.find(key)
	if index >= 0:
		_selected.remove_at(index)
	else:
		_selected.append(key)
		# UIZhenFengDlg:146–163 displaces the oldest pick at the limit.
		if _selected.size() > int(_spec.max):
			_selected.pop_front()
	_refresh()


func _refresh() -> void:
	_confirm.disabled = _submitted or _selected.size() < int(_spec.get("min", 1))
	for key: int in _buttons:
		_buttons[key].get_node(^"SelectionLight").visible = key in _selected


func _submit() -> void:
	if not is_visible_in_tree() or _confirm.disabled:
		return
	_submitted = true
	_refresh()
	hide()
	_clock.bind_window({})
	submitted.emit(Rules.zhenwei_effect_id(_selected), stamp)


func back() -> void:
	# FLAG2 requires at least one effect. Esc first closes its skill help;
	# it never creates a pass receipt that the original doesn't accept.
	if _help != null: _help.hide()


func _describe() -> void:
	if not is_visible_in_tree() or _submitted:
		return
	if _help == null:
		_help = Chrome.PropTip.new()
		_help.name = "ZhenWeiSpellTip"
		_help.z_index = 75
		add_child(_help)
	_help.open_text(Texts.DESCRIPTIONS.get(1540, ""), get_local_mouse_position(), size)


func _layout() -> void:
	if not visible: return
	var unit := minf(size.x / 1334.0, size.y / 750.0)
	if unit <= 0.0: return
	var width := size.x / unit
	var cx := width * 0.5
	var content_h := maxf(182.0, float(_buttons.size()) * 72.0 + 70.0) + 30.0
	var clock_y := 35.0 + content_h + 20.0 + 66.0
	var height := 50.0 + content_h + 66.0 + Clock.DESIGN.y + 40.0 + 40.0
	_band.scale = Vector2.ONE * unit
	_band.position = Vector2(0, (size.y - height * unit) * 0.5)
	_band.size = Vector2(width, height)
	_header.position.x = cx - _header.size.x * 0.5
	_spell.position = Vector2(cx - 70.0, 68.0)
	var index := 0
	for b: Button in _buttons.values():
		b.position = Vector2(cx - 130.0, 139.0 + index * 72.0)
		index += 1
	_confirm.position = Vector2(cx, clock_y - 33.0) - _confirm.size * 0.5
	_clock.position = Vector2(cx - Clock.DESIGN.x * 0.4, clock_y)
	_tip.position = Vector2(0, clock_y + Clock.DESIGN.y)
	_tip.size = Vector2(width, 40.0)
