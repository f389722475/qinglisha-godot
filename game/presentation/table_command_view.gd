extends Control
## Shared published game state and commands; no legacy theme or asset provider.

signal choice_requested(request_id: int, revision: int, option_id: String)
signal leave_requested
signal sound_requested
signal speed_requested
signal settings_requested
signal shortcut_requested(action: String)
signal menu_sound_requested(key: String)
signal replay_toggle_requested
signal replay_step_requested
signal replay_open_requested
signal restart_requested(seed_value: int, hero: String)

const C := preload("res://content/identity_catalog.gd")
const NativeHeroRoster := preload("res://content/pc_hero_batch01.gd")
const NativeSkillText := preload("res://content/pc_hero_skill_text.gd")
const OWN_EQUIPMENT := ["weapon", "armor", "offensive_mount", "defensive_mount", "treasure", "combined_mount"]
const Motion := preload("res://appearance/motion_library.gd")
const U := preload("res://presentation/original_pc/layout.gd")
const WeiLabels := preload("res://presentation/original_pc/country/country_actions.gd")
const Prefs := preload("res://application/client_preferences.gd")
const Duel := preload("res://rules/dianjiang_rules.gd")
const SanJun := preload("res://content/pc_event_cards.gd")
const Supreme := preload("res://content/pc_native_1v1_table.gd")
const Country := preload("res://content/country_catalog.gd")
const Ai := preload("res://rules/identity_ai.gd")
const HulaoRoles := preload("res://presentation/original_pc/hud/hulao_roles.gd")
const GOALS := {
	"zhu": "扫清反贼与内奸\n保住主公",
	"zhong": "保护主公\n取得最后胜利",
	"fan": "找出反贼队友\n全力击败主公",
	"nei": "平衡各方势力\n成为最后的生还者",
}

@export_range(0.015, 0.07, 0.001) var edge_inset_ratio := 0.034
@export var seat_tile_size := Vector2(115, 157)
@export var hand_card_size := Vector2(102.3, 141.4)
@export var skill_rail_width := 98.0
@export_range(1.2, 1.8, 0.01) var compact_aspect := 1.47

var original_pc_menu: Control
var original_pc_result: Control
var _view: Dictionary = {}
const Military := preload("res://content/identity_military_deck.gd")
const Army := preload("res://content/pc_military_identity.gd")
var _halberd_targets: Array[int] = []
var _selected_id := -1
var _selected_effect := ""
var _selected_skill := ""
var _target := -1
var _second_target := -1
var _sequence := -1
var _sorted := false
var _started_at := 0
var _final_time := -1
var _autoplay := false
const AvatarChoicePanel := preload("res://presentation/original_pc/table/avatar_choice.gd")
var _avatar_choices: AvatarChoicePanel
const HeroFlightBoard := preload("res://presentation/original_pc/minigames/yufeng_board.gd")
const HeroSliceBoard := preload("res://presentation/original_pc/minigames/zhengjing_board.gd")
const HeroWaterBoard := preload("res://presentation/original_pc/minigames/qiaosi_board.gd")
const HeroChongBoard := preload("res://presentation/original_pc/minigames/chongxu_board.gd")
const HeroScratchBoard := preload("res://presentation/original_pc/minigames/pingcai_board.gd")
var _hero_minigame: Control
var _minigame_request := -1
var _minigame_revision := -1
var _skip_wuxie := false
var _settings_open := false
var _exit_open := false
var _pc_history_blocker: Button
var _pc_record_opener: Control
var _recent_keys: Array[StringName] = []
var _preview_role := ""
var military_preview_mode := ""
var _seat_total := 4
var _duel := false
var _country := false
var _auto_timer: Timer
var _layout_seats: Array[Control] = []

@onready var _round_clock: Label = $RoundClock
@onready var _prompt: Label = $Prompt
@onready var _detail: Label = $Detail
@onready var _response_band: TextureRect = $ResponseBand
@onready var _hand: Control = $HandStrip
@onready var _variants: VBoxContainer = $SkillArea/SkillVariants
@onready var _skill: Button = $SkillArea/SkillCaption
@onready var _buttons: Container = $MatchControls
@onready var _recent: Control = $PlayedCards
@onready var _history_panel: Panel = $HistoryPopup
@onready var _history: RichTextLabel = $HistoryPopup/History
@onready var _menu: Control = $MenuPopup
@onready var _help: Panel = $HelpPopup
@onready var _deck: Control = $DeckCounter
@onready var _result: Control = $Result


static func place_rect(control:Control, bounds:Rect2)->void:
	control.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	control.position=bounds.position
	control.size=bounds.size

func _sync_role_counts(mode: String) -> void:
	var roles := Army.roles(mode) if Army.MODES.has(mode) else C.ROLES
	var composition := PackedStringArray()
	for role in ["zhu", "zhong", "fan", "nei"]:
		composition.append("%s×%d" % [String(C.ROLE_LABEL[role]).left(1), roles.count(role)])
	$RoleCounts.text = " ".join(composition)

func _identity_goal(role: String, fallback := "") -> String:
	return GOALS.get(role, fallback)


func _seat_at_layout(order: int) -> int:
	if _view.get("mode_id") == HulaoRoles.MODE and _seat_total == HulaoRoles.DISPLAY_ORDER.size():
		return HulaoRoles.DISPLAY_ORDER[order]
	var seating: Array = _view.get("seating", [])
	if seating.size() != _seat_total:
		return order
	return int(seating[posmod(seating.find(0) + order, _seat_total)])

func _hand_height(reserve: Vector2, gap: float) -> float:
	return reserve.y + gap * 1.92

func _sync_pc_record() -> void:
	if not _history_panel.visible:
		_pc_history_blocker.hide()
		_sync_pc_menu_input()

func _open_pc_record(opener: Control) -> void:
	_pc_record_opener = opener
	_toggle_popup(_history_panel)
	if _history_panel.visible:
		_pc_history_blocker.show()
		_sync_pc_menu_input()
		_history.focus_mode = Control.FOCUS_ALL
		_history.grab_focus()

func _dismiss_pc_record() -> void:
	menu_sound_requested.emit("label")
	_history_panel.hide()
	if is_instance_valid(_pc_record_opener) and _pc_record_opener.is_visible_in_tree():
		_pc_record_opener.grab_focus()
	_pc_record_opener = null

func set_exit_dialog_open(open: bool) -> void:
	_exit_open = open
	_sync_pc_menu_input()
	if not open:
		# Window dismissal releases the embedded viewport focus later in the
		# input dispatch. Restore focus once control has returned to the board.
		_restore_pc_focus.call_deferred()

func _restore_pc_focus() -> void:
	if not is_inside_tree() or _settings_open or _exit_open:
		return
	if _pc_result_open():
		_result.focus_actions()
	elif original_pc_menu != null and not _pc_modal_open() and not _round_open():
		original_pc_menu.corner.grab_focus()

func finish_sound_path() -> String:
	return _result.finish_sound_path() if _pc_result_open() else ""

func delay_original_pc_finish_cue() -> bool:
	return _pc_result_open() and _result.result_sound_deferred()

func _on_pc_menu_action(id: StringName) -> void:
	match id:
		&"settings": settings_requested.emit()
		&"history":
			_open_pc_record(original_pc_menu.corner)
		&"leave": leave_requested.emit()
		&"auto":
			_toggle_auto()
			original_pc_menu.corner.grab_focus()

func effect_bounds(where: String, seat := -1) -> Rect2:
	var node: Control
	match where:
		"deck": node = $DeckView
		"hand": node = _hand
		"played": node = _recent
		"seat":
			if seat >= 0 and seat < _seat_total:
				node = _layout_seats[seat]
	return get_global_transform().affine_inverse() * node.get_global_rect() if node != null else Rect2()

func _sync_hero_minigame(view: Dictionary) -> void:
	var decision: Dictionary = view.get("decision", {})
	var running: bool = not _autoplay and not view.get("replay", false) and view.get("winner", "").is_empty()
	var request := int(decision.get("request_id", -1))
	var revision := int(decision.get("revision", -1))
	var game := String(decision.get("minigame", {}).get("type", ""))
	if not running:
		game = ""
	if _hero_minigame != null:
		if not game.is_empty() and request == _minigame_request and revision == _minigame_revision:
			return
		remove_child(_hero_minigame)
		_hero_minigame.queue_free()
		_hero_minigame = null
	var board: Control
	match game:
		"yufeng":
			board = HeroFlightBoard.new()
		"zhengjing":
			board = HeroSliceBoard.new()
			board.configure(decision.minigame)
		"qiaosi":
			board = HeroWaterBoard.new()
		"chongxu":
			board = HeroChongBoard.new()
			board.cue.connect(menu_sound_requested.emit)
		"pingcai":
			board = HeroScratchBoard.new()
			board.configure(decision.minigame)
		_:
			return
	_minigame_request = request
	_minigame_revision = revision
	board.name = "HeroMinigame"
	board.command_ready.connect(func(trace: String) -> void: _send(trace, request, revision))
	_hero_minigame = board
	add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func set_sound_enabled(_enabled: bool) -> void:
	# The settings page owns its own audio controls.
	pass

func show_error(message: String) -> void:
	_detail.text = message
	_detail.add_theme_color_override("font_color", U.ERROR)

func _canvas_unit() -> float:
	return maxf(0.01, get_global_transform().get_scale().x)

func _local_seat(view: Dictionary = {}) -> int:
	var projection := _view if view.is_empty() else view
	return int(projection.get("viewer", 0)) if projection.get("mode_id") == SanJun.YUANSHOU_MODE else 0


func _can_skip_wuxie() -> bool:
	return not _view.is_empty() and not _view.replay and _view.winner.is_empty() and _view.players[_local_seat()].alive

func _counter_pass_id(d: Dictionary) -> String:
	if (_autoplay or not _can_skip_wuxie() or d.get("kind") != "counter"
			or d.get("actor") != _local_seat() or d.get("revision") != _view.revision):
		return ""
	for o: Dictionary in d.options:
		if o.action == "pass" and o.card == -1:
			return o.id
	return ""

func _try_pass_wuxie() -> bool:
	if not _auto_input_clear():
		return false
	var d: Dictionary = _view.decision
	var option := _wuxie_pass_id(d)
	if option.is_empty():
		return false
	_auto_timer.stop()
	_send(option, int(d.request_id), int(d.revision))
	return true

func _schedule_auto() -> void:
	if _auto_timer == null:
		return
	_auto_timer.stop()
	if _auto_input_clear() and (_autoplay or not _wuxie_pass_id(_view.decision).is_empty()):
		_auto_timer.start()

func _auto_input_clear() -> bool:
	return (is_inside_tree() and not _view.is_empty() and not _view.replay and _view.winner.is_empty()
		and not _view.decision.is_empty() and not _round_open() and not _deck.visible and not _settings_open
		and not _menu.visible and not _help.visible and not _history_panel.visible and not _pc_modal_open())

func _auto_step() -> void:
	if not _auto_input_clear():
		return
	if _autoplay:
		var d: Dictionary = _view.decision
		var o: Dictionary = Ai.pick(_view)
		if not o.is_empty():
			_send(o.id, int(d.request_id), int(d.revision))
	else:
		_try_pass_wuxie()

func _refresh_interaction() -> void:
	var d: Dictionary = _view.get("decision", {})
	var is_avatar: bool = d.get("kind") == "pc_native_avatar_choice"
	if is_avatar and _avatar_choices == null:
		_avatar_choices = AvatarChoicePanel.new()
		add_child(_avatar_choices)
		_avatar_choices.submitted.connect(_send)
	if _avatar_choices != null:
		_avatar_choices.show_decision(d if is_avatar and not _autoplay and not _view.get("replay",false) and not _settings_open else {})
	var skipping := not _wuxie_pass_id(d).is_empty()
	# A public-pool choice goes directly through the pool's own button; it
	# is not a material selected from hand/equipment, and has no confirm.
	var opts: Array = [] if is_avatar or skipping or d.get("kind") == "harvest_pick" else d.get("options", [])
	if (d.get("kind") in ["wei_qiao_board", "wu_mouduan_board"] and not _use_inline_field_choices()) or (d.get("kind") in ["shu_lieren_take", "qun_chuli_pick", "qun_sijian_pick", "qun_jianchu_pick", "qun_kuangfu_pick"] and _uses_native_zone_choices()):
		opts = []
	var opening: bool = _view.phase == "opening_hand"
	var shown: Array[Dictionary] = []
	for item: Dictionary in _view.hand:
		shown.append(item)
	var self_player: Dictionary = _view.players[_local_seat()]
	var piles: Dictionary = self_player.get("general_piles", {})
	for key: String in ["mou_stars", "mou_hu", "star_ling"]:
		shown.append_array(piles.get(key, {}).get("faces", []))
	if d.get("stage") == "qing_assign":
		shown.append_array(piles.get("mou_qingjian", {}).get("faces", []))
	if _sorted:
		shown.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var left := C.CARDS.keys().find(a.type)
			var right := C.CARDS.keys().find(b.type)
			return left < right if left != right else int(a.id) < int(b.id))
	for item: Dictionary in _view.get("cargo", []):
		var cargo := item.duplicate()
		cargo.is_cargo = true
		shown.append(cargo)
	shown.append_array(d.get("materials", []))
	for slot in Military.SLOTS + (["combined_mount"] if _country else []):
		var gear: Dictionary = self_player.get(slot, {})
		if not gear.is_empty() and d.get("kind") not in ["wei_qiao_board", "wu_mouduan_board"] and opts.any(func(o: Dictionary) -> bool: return int(o.card) == int(gear.id)):
			shown.append(gear)

	var choices: Array[Dictionary] = []
	for o: Dictionary in opts:
		if int(o.card) >= 0 and int(o.card) == _selected_id and o.effective == _selected_effect and o.skill == _selected_skill:
			choices.append(o)

	var targeting := _is_card_targeting(d)
	var picking_pair: bool = _selected_effect == "jiedao" and targeting
	var picking_chain: bool = _uses_multi_target() and targeting
	var picking_halberd := _can_pick_halberd(choices)
	for i in range(mini(_layout_seats.size(), _view.players.size())):
		var targetable := _is_selectable_seat(i, choices, picking_pair)
		var picked := _halberd_targets.has(i) if picking_halberd else (i == _target or ((picking_pair or picking_chain) and i == _second_target))
		picked = picked or _draft_portrait_selected(i)
		if d.get("kind") in ["wei_qiao_hands", "wei_qiao_second", "wu_mouduan_second", "wu_dimeng_second", "qun_chuli_targets"]:
			picked = i in d.selected_targets
		_layout_seats[i].show_sidi_subject(int(d.get("sidi_subject",-1))==i)
		var seat_view: Dictionary = _view.players[i]
		var ruleset: String = _view.get("pc_identity_ruleset", "")
		if seat_view.hero == "huangyueying" and C.has_qicai_range(ruleset):
			seat_view = seat_view.duplicate()
			seat_view.skill_description = C.player_skill_description(seat_view, ruleset)
		var order := Duel.role_label(seat_view.role) if _duel else ""
		if _view.get("mode_id")==SanJun.YUANSHOU_MODE:
			order = SanJun.position_label(i)
		if _view.get("mode_id")==C.Midautumn.MODE:
			# This activity has no identity stamps. The local seat index stays stable
			# while the visible role can be replaced by the independently played NPC.
			order = "第%d席" % (i+1)
		_layout_seats[i].show_player(seat_view, not opening and int(_view.active) == i and _view.winner.is_empty(), targetable, picked, i == _local_seat(),
			C.phase_caption(_view.phase), order)

	_sync_skill_caption(C.player_profile(self_player), opts)
	_sync_hand(shown, opts, opening)
	_sync_opening_score(opening)

	_reset_actions({} if skipping else d)
	U.clear(_variants)
	_prompt.text = _make_prompt(d)
	var kind := String(d.get("kind", ""))
	var native_choice := _is_batch02_choice(d)
	_response_band.visible = kind in ["counter", "dodge", "duel", "aoe_sha", "collateral_sha", "rescue", "fire_show", "fire_pay"]
	_detail.add_theme_color_override("font_color", Color("#f9edce"))
	_detail.text = "请选择响应牌，或点击取消" if _response_band.visible else ""
	if native_choice and d.get("stage") == "qing_other_suit":
		_detail.text = "将指针停在花色上可查看对应手牌"
	if d.get("kind") == "collateral_sha":
		_detail.text = "不出杀则交出武器"
	elif kind == "fire_show":
		_detail.text = "只展示，牌仍留在手中"
	elif kind == "fire_pay":
		_detail.text = "只可弃同花色手牌 · 可放弃"
	if skipping:
		_detail.text = _wuxie_skip_detail()
		return
	if opening and not _view.replay and not _autoplay:
		_detail.text = "本局还可换牌 %d 次 · 取消保留当前手牌" % int(d.get("redraw_left", 0))

	if _view.replay:
		var replay_remaining := int(_view.replay_index) < int(_view.replay_size)
		if replay_remaining and not is_instance_valid(native_replay_controls):
			_control("暂停" if _view.playing else "播放", "ReplayToggle", func() -> void: replay_toggle_requested.emit(), true)
			_control("下一步", "ReplayStep", func() -> void: replay_step_requested.emit())
		return

	if not _view.winner.is_empty():
		return
	if _autoplay:
		_control("取消托管", "AutoStop", _toggle_auto, true)
		_prompt.text = "托管中…"
		return
	if d.is_empty():
		return
	if _build_native_picker(d):
		return # The active native picker owns hand, portrait and command interaction.

	if _selected_id >= 0:
		var forms := {}
		for o: Dictionary in opts:
			if int(o.card) == _selected_id:
				var key: String = o.effective if o.skill.is_empty() else "%s_%s" % [o.effective, o.skill]
				if not forms.has(key):
					forms[key] = o
		if forms.size() > 1:
			for key: String in forms:
				var form: Dictionary = forms[key]
				var label := "置为粮" if form.action == "store" else C.card_name(form.effective, form.get("nature", ""))
				if not String(form.skill).is_empty():
					label = _skill_name(form.skill) + "·" + label
					# Keep the previous As_guohe/As_sha node names for
					# conversions without a competing natural form.
					if not forms.has(form.effective):
						key = form.effective
				var b := _make_skill_variant(label, key, form.effective == _selected_effect and form.skill == _selected_skill)
				_variants.add_child(b)
				b.pressed.connect(_pick_variant.bind(String(form.effective), String(form.skill)))
		_skill.visible = _variants.get_child_count() == 0
		var nature: String = choices[0].get("nature", "") if not choices.is_empty() else ""
		var selected_name := C.card_name(_selected_effect, nature)
		if kind == "liuli":
			_prompt.text = "流离 · 选择要转给的角色" if _target < 0 else "将此杀转给%s" % _name(_target)
		elif kind == "guicai":
			_detail.text = "确定后仅替换判定牌，不使用手牌本身的效果"
		elif picking_pair:
			_prompt.text = _collateral_selection_prompt()
		elif picking_chain and not picking_halberd:
			_prompt.text = _chain_selection_prompt()
		elif picking_halberd and _selected_effect == "tiesuo":
			_prompt.text = "铁索连环 · 选择任意名角色（已选 %d）" % _halberd_targets.size()
		elif picking_halberd:
			_prompt.text = ("无谋 · 按原锦囊选目标（已选 %d）" if _selected_skill == "shen_wumou" else
				"克复中原 · 请选择目标（已选 %d）" if _selected_effect == "gz_kefuzhongyuan" else
				("天义 · 选择目标（已选 %d）" if choices.any(func(o: Dictionary) -> bool: return o.get("wu_tianyi", false)) else
				("方天画戟 · 选择目标（已选 %d）" if _country else "方天画戟 · 选择一至三名目标（已选 %d）"))) % _halberd_targets.size()
		elif (not _selected_effect.is_empty() and kind != "collateral_sha"
				and not C.definition(_selected_effect).is_empty() and _shows_inline_card_rules(d)):
			_detail.text = "自救：回复 1 点体力" if kind == "rescue" and _selected_effect == "jiu" else \
				C.card_description(_selected_effect, nature)
		if choices.any(func(o: Dictionary) -> bool: return o.get("b37_auto_aim", false)):
			_prompt.text = "无谋 · 确定后按原锦囊的全体目标结算【杀】"
		elif not picking_halberd and not picking_pair and not picking_chain and choices.any(func(o: Dictionary) -> bool: return int(o.target) > 0 and o.action == "use"):
			_prompt.text = "请选择高亮的目标" if _target < 0 else "对 %s 使用【%s】" % [_name(_target), selected_name]
		if _selected_skill == C.Yongjian.GIFT:
			_prompt.text = "赠予 · 请选择其他角色" if _target < 0 else "将【%s】赠予 %s" % [selected_name, _name(_target)]

	var confirmed: Dictionary = {}
	for o in choices:
		if o.get("b38_pair", false) or o.get("b77_pair", false):
			if o.action != "use" or o.effective != "sha" or int(o.target) == _target:
				var material := int(o.materials[1])
				var faces: Array = shown.filter(func(face: Dictionary) -> bool: return int(face.id) == material)
				var yig := bool(o.get("b77_pair", false))
				var detail := ("另一张牌" if yig else "另一张同花色牌") if faces.is_empty() else C.card_name(faces[0].type) + " " + str(faces[0].rank)
				var title := "翊赞两张 · " if yig else "龙魂两张 · "
				_control(title + detail, "ViewAsPair_%d" % o.id.hash(), _send.bind(o.id, int(d.request_id), int(d.revision)))
			continue
		if o.get("b37_auto_aim", false):
			confirmed = o
			break
		if picking_halberd:
			var targets: Array = o.get("targets", [int(o.target)])
			if targets.size() == _halberd_targets.size() and targets.all(func(seat: int) -> bool: return _halberd_targets.has(seat)):
				confirmed = o
				break
		elif picking_chain:
			if o.action == "use" and _chain_targets_match(o.targets):
				confirmed = o
				break
		elif ((o.action == "redirect" and int(o.target) == _target)
			or o.action in ["discard", "respond", "use_sha", "reveal", "store", "select", "replace"]
			or (native_choice and o.action in ["give", "zai_pay", "lock_compare", "zc_take"])
			# KuJian.lua:41,114–127,155–158. Forced response sends the
			# selected card on confirm, not on the initial hand click.
			or (kind == "pc_native_sp4_council_ask" and d.get("stage") == "ku_drop"
				and o.action == "sp4_rec_discard" and o.skill == "sp4_kujian")
			or _matches_extra_material(o)
			or (o.action == "use" and (not _country or _selected_effect != "gz_luli")
				and int(o.target) == (_target if _selected_effect == "huogong" or _target >= 0 else _local_seat())
				and (not picking_pair or int(o.collateral_victim) == _second_target))):
			confirmed = o
			break
	if d.kind in WeiLabels.QUN_MULTI:
		var commit := {}
		for op: Dictionary in opts:
			if op.action == "qun_commit":
				commit = op
				break
		var button := _confirm_button(d.kind in ["qun_limit_pay", "qun_beige_discard"])
		button.disabled = commit.is_empty()
		_buttons.add_child(button)
		if not commit.is_empty():
			button.pressed.connect(_send.bind(commit.id, int(d.request_id), int(d.revision)))
	elif d.kind in ["play", "discard", "dodge", "duel", "aoe_sha", "rescue", "counter"] or opts.any(
		func(o: Dictionary) -> bool:
			return int(o.card) >= 0 and not _direct_skill_material(d, o) and o.action not in ["remove_judgment", "wei_move_field"]
	):
		var discard := kind in ["discard", "fire_pay", "swords_choice", "axe_pay",
			"yj_cure", "yj_bloom_pay", "yj_stab_pay", "yj_sword", "sp_balance_discard", "gz_discard", "gz_sanjian",
			"sb_xie_pay", "gf_hao_pay", "wh_self_discard", "jw_zhenchao_discard", "ae_banner"]
		var b := _confirm_button(discard)
		b.disabled = confirmed.is_empty()
		_buttons.add_child(b)
		if not confirmed.is_empty():
			b.pressed.connect(_send.bind(confirmed.id, int(d.request_id), int(d.revision)))
	_selection_controls(d)
	if d.has("minigame"):
		return # the live surface, not a pretend offered button, emits a trace
	if picking_chain or (_country and _selected_effect in ["gz_zhibi", "gz_luli"]):
		# This is deliberately not the confirm button. The original
		# Recast button sends a zero-target request even with a ready use.
		for o in choices:
			if o.action == "recast":
				_control("重铸", "RecastAction", _send.bind(o.id, int(d.request_id), int(d.revision)))
				break
	for o: Dictionary in opts:
		if d.kind in WeiLabels.QUN_MULTI and o.action == "qun_commit":
			continue
		if _option_has_native_input(d, o):
			continue
		# A public judgment material is not a selectable hand card.
		var held_slot: Dictionary = _phase_equipment(o, self_player) if native_choice else {}
		var public_equipment: bool = native_choice and d.get("stage") == "mou_qi_equip" and o.get("public_zone") == "discard"
		var direct_material: bool = native_choice and _direct_skill_material(d, o)
		if int(o.card) >= 0 and o.action not in ["remove_judgment", "wei_move_field"] and held_slot.is_empty() and not public_equipment and not direct_material:
			continue
		if o.action == "wei_move_field" and not _use_inline_field_choices():
			continue
		var text := _action_name(String(o.action), d, o)
		if not held_slot.is_empty() and not direct_material:
			var prefix := "弃置" if o.action == "discard" or d.get("stage") in ["fen_pay", "ju_cards", "zhi_cards", "zhen_pay", "lj_material", "zai_answer", "qb_cost", "zw_seal", "hy_pay"] else "交出"
			text = "%s【%s】" % [prefix, C.card_name(held_slot.type)]
		var key := "Action_" + String(o.action)
		# Native PC keeps buttons by node name within a request. Use the
		# option identity for repeated plans, peers and covered card slots.
		if (native_choice and o.action != "pass") or (kind == "play" and String(o.action).begins_with("pc_native_")):
			key += "_%d" % o.id.hash()
		elif (kind=="pc_rende" and o.action in ["give","pc_rende_basic"]) or o.action in ["pc_lord_request","pc_rende_gift"]:
			# Distinct legal recipients/forms must not reuse the first callback.
			key += "_%d" % o.id.hash()
		elif o.action == "sp_grant_read":
			key += "_" + String(o.effective)
		elif o.action in ["remove_judgment", "wei_move_field"]:
			key += "_%d" % int(o.card)
		elif o.action in ["wu_public", "wu_basic"] or (o.action == "aim" and o.has("targets")):
			key += "_%d" % o.id.hash()
		elif o.action in ["aim", "give_to", "sb_look", "sb_lianheng_begin", "gf_ke_sha", "pcgz_mark_target", "pcgz_lijian_target", "wei_target", "shu_target", "wu_target", "qun_target"]:
			key += "_%d" % int(o.target)
		elif o.action in ["shu_star_top", "shu_star_bottom", "shu_basic", "shu_seal_slot"] or d.kind == "shu_strike":
			key += "_%d" % o.id.hash()
		var button := _control(text, key, _send.bind(o.id, int(d.request_id), int(d.revision)), o.action == "invoke")
		if kind == "play" and o.action == "pc_native_attendant_play" and o.has("label"):
			button.tooltip_text = String(o.label)
		if native_choice and o.has("private_preview"):
			button.tooltip_text = String(o.private_preview)

func _matches_extra_material(option: Dictionary) -> bool:
	return option.action == "wei_pindian_lock"

func _build_native_picker(_decision: Dictionary) -> bool:
	return false

func _option_has_native_input(_decision: Dictionary, _option: Dictionary) -> bool:
	return false

func _uses_native_zone_choices() -> bool:
	return false

func _use_inline_field_choices() -> bool:
	return true

func _can_pick_halberd(choices: Array) -> bool:
	if _selected_effect == "tiesuo":
		return choices.any(func(o: Dictionary) -> bool: return o.get("b11_wide_chain", false))
	return (_selected_effect == "sha" or (_country and _selected_effect == "gz_kefuzhongyuan")) \
		and choices.any(func(o: Dictionary) -> bool: return o.has("targets") and not o.get("b37_auto_aim", false))

func _uses_multi_target() -> bool:
	return _selected_effect == "tiesuo" or _selected_effect in C.Special.MULTI_PICK or (_country and _selected_effect == "gz_diaohu")

func _is_selectable_seat(seat: int, choices: Array, picking_pair: bool) -> bool:
	if _view.decision.get("kind") == "liuli":
		return choices.any(func(o: Dictionary) -> bool: return o.action == "redirect" and int(o.target) == seat)
	if _can_pick_halberd(choices):
		return choices.any(func(o: Dictionary) -> bool: return o.action == "use" and o.get("targets", [int(o.target)]).has(seat))
	if _uses_multi_target():
		if _second_target >= 0:
			return seat == _target or seat == _second_target
		return choices.any(func(o: Dictionary) -> bool:
			return o.action == "use" and o.targets.has(seat))
	if not picking_pair or _target < 0:
		return (seat != _local_seat() or _selected_effect == "huogong") and choices.any(func(o: Dictionary) -> bool:
			return o.action == "use" and int(o.target) == seat)
	# Once the holder is chosen, they can only be unselected; other clicks
	# now address the victim, including our own seat when it is legal.
	return seat == _target or choices.any(func(o: Dictionary) -> bool:
		return int(o.target) == _target and int(o.collateral_victim) == seat)

func _draft_portrait_selected(_seat: int) -> bool:
	return false

func _collateral_selection_prompt() -> String:
	if _target < 0:
		return "借刀杀人 · 选择持武器的角色"
	if _second_target < 0:
		return "选择 %s 出杀的目标" % _name(_target)
	return "令 %s 向 %s 出杀" % [_name(_target), _name(_second_target)]

func _chain_targets_match(targets: Array) -> bool:
	return _target >= 0 and targets.has(_target) and (
		targets.size() == 1 if _second_target < 0 else targets.size() == 2 and targets.has(_second_target))

func _chain_selection_prompt() -> String:
	if _country and _selected_effect == "gz_diaohu":
		return "调虎离山 · 选择1至2名其他角色"
	if _selected_effect in C.Special.MULTI_PICK:
		var need := "两名手牌数不同的角色，或重铸" if _selected_effect == "tiaojiyanmei" else "一至两名有区域牌的其他角色"
		return "%s · 选%s" % [C.card_name(_selected_effect), need]
	if _target < 0:
		return "铁索连环 · 选择1至2名角色，或重铸"
	var names := _name(_target)
	if _second_target >= 0:
		names += "、" + _name(_second_target)
	return "铁索连环 · " + names

func _sync_hand(shown: Array[Dictionary], options: Array, bright_preview: bool) -> void:
	var keys: Array[StringName] = []
	for card in shown:
		keys.append(StringName("Hand_%s" % card.id))
	var row := _hand_tiles()
	_prune_card_strip(row, keys)
	var allowed := {}
	var held := {}
	for option: Dictionary in options:
		if int(option.card) >= 0:
			allowed[int(option.card)] = true
	for card: Dictionary in _view.hand:
		held[int(card.id)] = true
	for i in range(shown.size()):
		var card: Dictionary = shown[i]
		var id := int(card.id)
		var can_pick := allowed.has(id)
		var is_cargo: bool = card.get("is_cargo", false)
		var reserve: bool = _view.decision.get("kind") == "wei_yiji_give" or (
			_view.decision.get("kind") == "pc_hero_skill" and _view.decision.get("effect") == "yiji")
		var is_gear: bool = not held.has(id) and not is_cargo and not reserve
		var tile := row.get_node_or_null(NodePath(keys[i])) as Button
		if tile == null:
			tile = _make_hand_tile(card)
			row.add_child(tile)
			# The same physical card can move from hand to grain without losing its node.
			tile.pressed.connect(_pick_card.bind(id))
		var corner: Dictionary = card.get("pc_corner", {})
		# A hand action can change only the painted corner, without replacing
		# the physical tile or moving it out of its current hand zone.
		if not tile.has_meta(&"grain") or tile.get_meta(&"grain") != is_cargo \
				or tile.get_meta(&"pc_hand_corner", {}) != corner:
			tile.set_meta(&"grain", is_cargo)
			tile.set_meta(&"pc_hand_corner", corner)
			tile.setup(card, can_pick, _selected_id == id, is_gear, false, bright_preview)
		else:
			tile.set_interaction(can_pick, _selected_id == id, is_gear, bright_preview)
		if tile.get_index() != i:
			row.move_child(tile, i)
	_arrange_hand_tiles()

func _prune_card_strip(strip: Control, wanted: Array[StringName]) -> void:
	for tile in strip.get_children():
		if tile.name not in wanted:
			strip.remove_child(tile)
			tile.queue_free()

func _reset_actions(_decision: Dictionary) -> void:
	U.clear(_buttons)

func _selection_controls(_decision: Dictionary) -> void:
	pass

func _cancel_selection() -> bool:
	return false

func _pick_card(id: int) -> void:
	var decision: Dictionary = _view.get("decision", {})
	if decision.get("kind") in WeiLabels.QUN_MULTI:
		if _auto_input_clear() and not _autoplay and not _view.replay:
			for option: Dictionary in decision.options:
				if option.action == "select" and int(option.card) == id:
					_send(option.id, int(decision.request_id), int(decision.revision))
					return
		return
	if _selected_id == id:
		_clear_card_selection()
	else:
		_clear_card_selection()
		_selected_id = id
		var first := true
		for o: Dictionary in _view.decision.options:
			if int(o.card) != id:
				continue
			if first or o.skill.is_empty():
				_selected_effect = o.effective
				_selected_skill = o.skill
				first = false
			if o.skill.is_empty():
				break
	_refresh_interaction()

func _pick_variant(effect: String, skill: String) -> void:
	_selected_effect = effect
	_selected_skill = skill
	_clear_targets()
	_refresh_interaction()

func _clear_card_selection() -> void:
	_selected_id = -1
	_selected_effect = ""
	_selected_skill = ""
	_clear_targets()

func _pick_target(seat: int) -> void:
	if _view.is_empty():
		return
	if (_selected_effect in ["sha", "tiesuo"] or (_country and _selected_effect == "gz_kefuzhongyuan")) and _is_card_targeting(_view.decision):
		var choices: Array = _view.decision.options.filter(func(o: Dictionary) -> bool:
			return o.card == _selected_id and o.effective == _selected_effect and o.skill == _selected_skill)
		if _can_pick_halberd(choices):
			if not _auto_input_clear() or _layout_seats[seat].disabled:
				return
			if _halberd_targets.has(seat):
				_halberd_targets.erase(seat)
			else:
				_halberd_targets.append(seat)
			_refresh_interaction()
			return
	if _selected_effect == "jiedao":
		if not _auto_input_clear() or _layout_seats[seat].disabled:
			return
		if _target < 0:
			_target = seat
			# GameTableController.lua:3412–3418 selects the player as
			# second target with two living seats, if still eligible.
			if _view.players.filter(func(p: Dictionary) -> bool: return p.alive).size() == 2:
				for op: Dictionary in _view.decision.options:
					if (int(op.card) == _selected_id and op.effective == "jiedao"
							and int(op.target) == seat and int(op.collateral_victim) == _local_seat()):
						_second_target = _local_seat()
						break
		elif seat == _target:
			_clear_targets()
		else:
			_second_target = -1 if _second_target == seat else seat
	elif _uses_multi_target():
		if not _auto_input_clear() or _layout_seats[seat].disabled:
			return
		if seat == _target:
			_target = _second_target
			_second_target = -1
		elif seat == _second_target:
			_second_target = -1
		elif _target < 0:
			_target = seat
		elif _second_target < 0:
			_second_target = seat
	else:
		if _selected_effect == "huogong" and (_layout_seats[seat].disabled or not _auto_input_clear()):
			return
		_target = -1 if _target == seat else seat
	_refresh_interaction()

func _clear_targets() -> void:
	_target = -1
	_second_target = -1
	_halberd_targets.clear()

func _send(id: String, request_id: int, revision: int) -> void:
	if not is_inside_tree() or _settings_open or _round_open() or _pc_modal_open():
		return
	choice_requested.emit(request_id, revision, id)

func _is_card_targeting(d: Dictionary) -> bool:
	return d.get("kind") == "play" or d.get("stage") == "zc_use"

func _is_b4_skill_window(d: Dictionary) -> bool:
	if _view.get("mode_id")==Supreme.ID and d.get("kind") in ["pc_duel30_skill_choice","pc_duel30_flood"]:return true
	var kind := String(d.get("kind", ""))
	if _view.get("native_hero_batch") == NativeHeroRoster.REVISION_B5_V1 and (kind.begins_with("pc_native_jie5_") or kind.begins_with("pc_native_zhi5_") or kind.begins_with("pc_native_yj5_") or kind.begins_with("pc_native_star5_") or kind.begins_with("pc_native_xinghe5_") or kind.begins_with("pc_native_jsrg_")) and (kind.ends_with("_choice") or kind.ends_with("_ask")):
		return true
	return (_view.get("native_hero_batch") in [NativeHeroRoster.REVISION_B4_V1, NativeHeroRoster.REVISION_B5_V1]
		and (kind.begins_with("pc_native_sp4_") or kind.begins_with("pc_native_jsrg_") or kind.begins_with("pc_native_yj4_"))
		and (kind.ends_with("_ask") or kind.ends_with("_choice")))

func _direct_skill_material(d: Dictionary, option: Dictionary) -> bool:
	if option.get("direct_material", false):
		return true
	# A viewed card in someone else's hand, on the deck or in a public zone is not a local hand tile.
	# Use only the actionable option already projected for this viewer, never the kernel's hidden card table.
	var id := int(option.get("card", -1))
	return (id >= 0 and _is_b4_skill_window(d) and not String(option.get("label", "")).is_empty()
		and not _view.get("hand", []).any(func(card: Dictionary) -> bool: return int(card.id) == id))

func _is_batch02_choice(d: Dictionary) -> bool:
	if _is_b4_skill_window(d):
		return true
	var kind := String(d.get("kind", ""))
	return (_view.get("native_hero_batch") in [NativeHeroRoster.REVISION_B2_V8, NativeHeroRoster.REVISION_B3_V1, NativeHeroRoster.REVISION_B4_V1, NativeHeroRoster.REVISION_B5_V1]
		and kind.begins_with("pc_native_") and kind.ends_with("_choice"))

func _phase_equipment(option: Dictionary, owner: Dictionary) -> Dictionary:
	var id := int(option.card)
	if id < 0:
		return {}
	for slot: String in OWN_EQUIPMENT:
		var face: Dictionary = owner.get(slot, {})
		if not face.is_empty() and int(face.id) == id:
			return face
	return {}

func _action_name(action: String, d: Dictionary, op: Dictionary) -> String:
	if action == "sp_grant_read":
		return "傲才 · 看牌堆顶应对【%s】" % C.card_name(op.effective)
	if action in ["respond", "use_sha"] and int(op.card) < 0 and op.get("skill") == "mou_rende":
		return "仁德 ·【%s】" % C.card_name(op.effective, op.get("nature", ""))
	if _is_batch02_choice(d):
		if not String(op.get("label", "")).is_empty():
			var label := String(op.label)
			var face: Dictionary = op.get("shown", {})
			if _is_b4_skill_window(d) and C.SUITS.has(face.get("suit", "")):
				var rank := int(face.get("rank", 0))
				if rank >= 1 and rank <= 13:
					label = label.replace("%s %d" % [face.suit, rank], "%s%s" % [C.SUITS[face.suit], C.RANKS[rank]])
			return label
		match action:
			"pass": return "取消"
			"choose_peer", "mark_peer", "select_target", "star_target", "wave_target", "rain_target", "thunder_choose", "silence_target":
				var marker := String(op.get("marker", ""))
				return "选择 " + _name(int(op.target)) + (" · ♥" if marker == "heart" else (" · ♦" if marker == "diamond" else ""))
			"hidden": return "弃置一张暗手牌" if d.get("stage") in ["qixi_strip", "qiao_pick"] else "获得一张暗手牌"
			"reveal_back", "mark_back": return "暗手牌 %d" % (int(op.slot) + 1)
			"commit": return "选牌完毕"
			"use_sha": return "对%s使用【杀】" % _name(int(op.target))
			"invoke": return "发动" + _skill_name(String(d.effect))
			"lose_hp": return "流失1点体力"
			"take_hit": return "受到1点伤害"
			"draw": return "摸%d张牌" % int(op.get("amount", 1))
			"compare_begin": return "拼点"
			"burn_peer": return "对%s造成火焰伤害" % _name(int(op.target))
			"pick_branch": return "固定选项%d" % int(op.branch)
			"show_and_burn": return "展示牌并结算火焰伤害"
			"draw_and_chain": return "摸牌并连环"
			"more_fire": return "伤害+1"
			"retain_chain": return "弃牌并维持连环"
		if d.get("stage") == "gui_cards" and action.begins_with("remove_"):
			return "获得【%s】" % C.card_name(op.effective)
		if d.get("stage") == "strategy_take" and action.begins_with("remove_"):
			return "获得【%s】" % C.card_name(op.effective)
	if d.get("kind") == "play" and action in ["pc_native_divine_diplomacy_play", "pc_native_divine_raiders_play"] and int(op.target) >= 0:
		return "%s · %s" % [_skill_name(String(op.skill)), _name(int(op.target))]
	if d.get("kind") == "play" and action == "pc_native_divine_court_play":
		return "英霸 · " + _name(int(op.target))
	if d.get("kind") == "play" and action == "pc_native_divine_awakening_play" and int(op.target) >= 0:
		return "%s · %s" % [_skill_name(String(op.skill)), _name(int(op.target))]
	if d.get("kind") == "play" and action == "pc_native_divine_rage_play" and op.skill == "shen_wuqian":
		return "无前 · " + _name(int(op.target))
	if d.get("kind") == "play" and action == "pc_native_mougong_commitment_play":
		return "%s · %s" % [_skill_name(String(op.skill)), _name(int(op.target))]
	if d.get("kind") == "play" and action == "pc_native_mougong_jiang":
		return "激昂 · 对%s使用决斗" % _name(int(op.target))
	if d.get("kind") == "play" and action == "pc_native_mougong_martial_play":
		return "陷阵 · 指定" + _name(int(op.target))
	if d.get("kind") == "play" and action.begins_with("pc_native_") and not String(op.get("skill", "")).is_empty():
		if _view.get("native_hero_batch") in [NativeHeroRoster.REVISION_B3_V1, NativeHeroRoster.REVISION_B4_V1, NativeHeroRoster.REVISION_B5_V1] and not String(op.get("label", "")).is_empty():
			if action == "pc_native_attendant_play" and int(op.get("target", -1)) >= 0:
				return "%s·%s" % [_skill_name(String(op.skill)), _name(int(op.target))]
			return String(op.label)
		return "发动" + _skill_name(String(op.skill))
	if Country.Practice.has_wei_completion(_view.get("country_ruleset", "")):
		var label := WeiLabels.for_action(action, d, op, _name)
		if not label.is_empty():
			return label
	var kind: String = d.get("kind", "")
	if action == "pass":
		if kind in ["fan_change", "swords_offer", "axe_pay", "blade_retry", "ice_offer", "bow_mount"]:
			return "不发动"
		if kind in ["guicai", "liuli", "fankui_offer"]:
			return "不发动"
		if kind == "ox_transfer":
			return "保留木牛流马"
	if kind == "pack_end":
		return "发动" + _skill_name(d.effect) if action == "invoke" else "不发动"
	if action == "invoke" and kind == "fankui_offer":
		return "发动反馈"
	if action == "invoke" and C.CARDS.has(op.effective):
		return "发动" + C.card_name(op.effective)
	if action.begins_with("remove_"):
		return ("获得 " if d.get("effect") in ["shunshou", "tuixinzhifu", "mantianguohai", "qizhengxiangsheng"] else "弃置 ") + C.card_name(op.effective)
	if d.get("kind") == "collateral_sha" and action == "pass":
		return "交出武器"
	if d.get("effect") == "shunshou":
		match action:
			"hidden": return "获得一张暗手牌"
			"remove_weapon", "remove_armor", "remove_judgment": return "获得 " + C.card_name(op.effective)
	match action:
		"pc_native_mougong_guose_remove": return "弃置%s的【乐不思蜀】" % _name(int(op.target))
		"pc_native_mougong_yangwei": return "扬威"
		"pc_native_mougong_quhu": return "驱虎"
		"pc_native_mougong_tiaoxin": return "挑衅"
		"pc_native_mougong_huoji": return "火计 · 对%s和同势力角色造成火焰伤害" % _name(int(op.target))
		"pc_native_mougong_rende_gift": return "仁德 · 交给他人牌"
		"pc_native_mougong_rende_form":
			var label := C.card_name(op.effective, op.get("nature", ""))
			return "仁德 · 对%s用【%s】" % [_name(int(op.target)), label] if op.effective == "sha" else "仁德 ·【%s】" % label
		"sp_unexpected": return "暗选奇兵"
		"sp_orthodox": return "暗选正兵"
		"sp_heal": return "回复体力"
		"sp_draw": return "摸一张牌"
		"yj_done": return "选择完毕"
		"yj_give": return "交出亮出的牌"
		"yj_take_damage": return "承受伤害"
		"spear": return "发动丈八蛇矛"
		"aim": return "向%s出杀" % ("、".join(op.targets.map(func(seat: int) -> String: return _name(seat))) if op.has("targets") else _name(int(op.target)))
		"give_to": return "移给%s" % _name(int(op.target))
		"let_draw": return "令%s摸一张牌" % _name(int(d.source))
		"end": return "结束出牌"
		"redraw": return "换牌"
		"pass": return "取消"
		"invoke": return "发动" + _skill_name(d.kind)
		"armor": return "发动八卦阵"
		"hidden": return "暗手牌"
		"remove_weapon", "remove_armor", "remove_judgment": return "弃置 " + C.card_name(op.effective)
	return action

func _shows_inline_card_rules(_decision: Dictionary) -> bool:
	return true


func _make_prompt(d: Dictionary) -> String:
	if Country.Practice.has_wei_completion(_view.get("country_ruleset", "")) and not _view.replay and not d.is_empty():
		var label := WeiLabels.prompt(d, _name)
		if not label.is_empty():
			return label
	if not _view.winner.is_empty():
		return _result_text()
	if _view.replay:
		return "%s  %d / %d" % ["开局换牌 · 录像" if _view.phase == "opening_hand" else "录像回放", _view.replay_index, _view.replay_size]
	if d.is_empty():
		var loan: Dictionary = _view.get("collateral", {})
		if loan.get("stage") == "resolve":
			return "%s正在决定是否向%s出杀" % [_name(int(loan.holder)), _name(int(loan.victim))]
		return "%s 思考中…" % _name(int(_view.waiting_for))
	if _is_batch02_choice(d):
		if d.has("hint"):
			return String(d.hint)
		var prompt: String = {
			"xuan_gift": "选择要赠送的一张手牌或装备",
			"xuan_peer": "选择未被标记的其他角色",
			"en_return": "请选择要归还的牌",
			"lian_offer": "可失去1点体力，弃置各未连环目标的一张随机手牌",
			"nie_offer": "是否涅槃：弃置区域牌，复原并将体力回复至2点",
			"song_peer": "请选择承受技能效果的角色",
			"song_power": "请选择要消耗颂标记的效果",
			"song_dead": "请选择未被追思的已阵亡角色",
			"gong_pay": "可弃一张牌，限制本出牌阶段的响应颜色",
			"jie_peer": "请选择一名角色",
			"jie_choice": "请选择弃牌、摸牌或背水",
			"jie_pay": "请选择弃置一张牌",
			"lie_offer": "可展示牌堆顶的牌增伤，并限制对应花色的响应",
			"ke_pay": "选择弃一张手牌获得护甲，或流失体力获得2点护甲",
			"xia_pay": "选择两张手牌，为受伤角色恢复失去的护甲",
			"yue_peer": "可令一名其他角色获得1点护甲",
			"yue_gift": "可交给发动者一张牌",
			"ku_gift": "可交给其他角色一张牌，然后流失体力",
			"ku_peer": "请选择要给牌的其他角色",
			"duo_offer": "可消耗1点护甲，令此【杀】对该目标无视防具",
			"ju_cards": "选择至多两张牌弃置，再确认翻面并获得护甲",
			"ju_hurt": "可翻回正面或获得1点护甲",
			"wei_peer": "可消耗1点护甲，查看并获得一名角色的一张手牌",
			"wei_pick": "请选择要获得的手牌",
			"fan_peer": "选择一名其他角色发动反间",
			"fan_commit": "扣置一张本回合未扣置过的花色手牌",
			"fan_claim": "向目标声明一个花色",
			"fan_guess": "对方声明 %s：请选择猜测结果，或翻面" % C.SUITS.get(d.get("declared_suit", ""), ""),
			"luo_anchor": "选择依次展示手牌的起始座次",
			"luo_reveal": "请选择一张手牌展示",
			"jian_initial": "请选择开局获得的治世标记数量",
			"jian_after": "受到伤害后，可获得伤害牌并依治世标记摸牌",
			"jian_remove": "是否弃置一个治世标记？",
			"qing_suit": "选择要弃置的手牌花色（已选%d种）" % int(d.get("selected_count", 0)),
			"qing_peer": "请选择要查看手牌的其他角色",
			"qing_other_suit": "请选择弃置目标手牌的一种花色（你弃置了%d张）" % int(d.get("limit", 0)),
			"qing_mark": "是否获得一个治世标记？",
			"hu_redirect": "可将这次伤害转移给另一名魏势力角色",
			"zhi_cards": "选择要弃置的手牌或装备（已选%d张）" % int(d.get("selected_count", 0)),
			"ren_start": "选择一张手牌扣置为任",
			"ren_swap": "可选择一张手牌替换任",
			"zhen_peer": "请选择攻击范围内的其他角色",
			"zhen_pay": "选择与任颜色相同的牌（还需%d张）" % int(d.get("cost_left", 0)),
			"zhen_draw": "可令一名角色摸两张牌",
			"mou_qi_equip": "从手牌或弃牌堆选择一张装备牌",
			"mou_qi_target": "请选择要置入装备并获得奇标记的角色",
			"lei_peer": "弃置四个道兵，对一名其他角色造成1点雷电伤害",
			"gui_guard": "即将受到%d点伤害，可弃置两个道兵防止" % int(d.get("damage_amount", 1)),
			"liuli_mark_peer": "可令一名其他角色获得流离，下个回合开始时额外出牌",
			"rd_cards": "选择要交出的手牌或装备（已选%d张）" % int(d.get("selected_count", 0)),
			"rd_peer": "选择本出牌阶段尚未获得仁德牌的角色",
			"jg_helper": "可选择体力不低于你的其他蜀势力角色",
			"jg_victim": "从其攻击范围内指定【杀】的目标",
			"jg_answer": "对指定角色视为使用【杀】，或跳过下一个出牌阶段",
			"zw_color": "请选择章武将长期转换为属性杀的手牌颜色",
			"quhu_first": "驱虎：选择第一名有牌的其他角色",
			"quhu_second": "驱虎：选择第二名有牌的其他角色",
			"quhu_seal": "驱虎：至少扣置一张手牌或装备（已选%d张）" % int(d.get("selected_count", 0)),
			"jm_peer": "节命：可令一名角色摸四张牌",
			"jm_pay": "节命：少于%d张会令发动者流失1点体力（已选%d张）" % [int(d.get("required", 1)), int(d.get("selected_count", 0))],
			"kan_record": "看破：私下记录牌名（还能记录%d个）" % int(d.get("record_left", 0)),
			"kan_veto": "看破：可移除记录，令【%s】无效并摸一张牌" % C.card_name(d.get("played_card", "")),
			"star_top": "观星：依牌堆顶至下的顺序选牌（已选%d张）" % int(d.get("selected_count", 0)),
			"shen_pairs": "神速：选择要跳过的阶段组合",
			"shen_strikes": "神速：使用一张无距离限制的杀，不能连续指定同一角色",
			"zi_offer": "整辎：可回复1点体力并复原武将牌",
			"qb_cost": "巧变：可从手牌、装备、判定各弃一张",
			"qb_phases": "巧变：按弃牌数选择要跳过的阶段",
			"qb_steal": "巧变：可获得至多两名其他角色各一张手牌",
			"qb_move": "巧变：可移动场上一张牌",
			"qb_benefit": "巧变：可令场上牌增加的角色摸两张",
			"tamo_choose": "榻谟：依次选择两名非主公交换座次，完成后应用",
			"wuling_order": "五灵：依次选择五禽戏（%s）" % " → ".join(d.get("training", [])),
			"wuling_monkey": "猿灵：选择其他角色的一件装备获得",
			"youyi_park": "游医：可将此阶段仍在弃牌堆的%d张牌置入仁区" % int(d.get("amount", 0)),
			"dingzhou_pay": "定州：交出%d张牌换取目标场上所有牌（已选%d）" % [int(d.get("amount", 0)), int(d.get("selected_count", 0))],
			"zhimeng_peer": "智盟：选择一名角色，随机平分两人的手牌",
			"liu_camp_peer": "结营：选择一名其他角色进入连环状态",
			"cuike_peer": "摧克：可对一名角色造成1点伤害" if d.get("odd", false) else "摧克：可令一名角色进入连环并弃置其区域的一张牌",
			"cuike_strip": "摧克：选择要弃置的一张牌",
			"cuike_big": "摧克：可移去全部军略，对所有其他角色各造成1点伤害",
			"zhanhuo_peers": "绽火：选择至多%d名连环角色（已选%d）" % [int(d.get("amount", 0)), int(d.get("selected_count", 0))],
			"zhanhuo_fire": "绽火：选择其中一名角色受到1点火焰伤害",
			"duorui_slot": "夺锐：可废除一个装备栏",
			"duorui_skill": "夺锐：选择目标武将牌上的一个可选择技能",
			"zhiti_restore": "止啼：恢复一个已废除的装备栏",
			"poxi_pick": "魄袭：从双方手牌中选四种花色（已选%d张）" % int(d.get("selected_count", 0)),
			"gan_camp_peer": "劫营：可将营标记交给一名其他角色",
			"powei_branches": "破围：选择弃牌造成伤害，或在满足体力条件时获得其手牌",
			"powei_card": "破围：请选择一张要弃置的手牌",
			"pinghe_card": "冯河：选择要交给其他角色的手牌",
			"pinghe_peer": "冯河：请选择收牌角色",
			"dinghan_edit": "定汉：可以增加或移除一种锦囊牌名",
			"shenzhu_branch": "神著：请选择摸一张并增加杀次数，或摸三张且本回合不再使用杀",
			"jilve_choose": "极略：可消耗忍标记摸牌或获得技能",
			"lianpo_choose": "连破：可获得额外回合或一项未习得的极略技能",
			"huishi_again": "慧识：花色尚未重复，可以继续判定",
			"huishi_gift": "慧识：可将判定牌一并交给一名角色",
			"tianyi_peer": "天翊：选择一名角色获得佐幸",
			"endow_awake": "辉逝：可令一个未发动的觉醒技视为满足条件",
			"zuoxing_name": "佐幸：选择要视为使用的普通锦囊",
			"zuoxing_target": "佐幸：选择目标，扣除授予者1点体力上限",
			"dragon_strip": "龙魂：请选择当前回合角色的一张牌弃置",
			"fen_hands": "神愤：请弃置四张手牌（已选%d张）" % int(d.get("selected_count", 0)),
			"hun_peer": "武魂：选择梦魇标记最多的一名其他角色判定",
			"gui_offer": "归心：可从每名其他角色的区域各获得一张牌，然后翻面",
			"gui_cards": "归心：从该角色区域获得一张牌",
			"shelie_offer": "涉猎：可改为亮出牌堆顶五张，从每种花色各取一张",
			"shelie_pick": "涉猎：请选择尚未选取过的花色",
			"qin_offer": "琴音：可令所有存活角色各回复或失去1点体力",
			"yeyan_peer": "业炎：选择角色分配火焰伤害（还可分配%d点）" % int(d.get("amount", 0)),
			"yeyan_amount": "业炎：请选择分配给此角色的伤害值",
			"yeyan_cost": "业炎：须弃置四种花色各一张手牌并失去3点体力（已选%d张）" % int(d.get("selected_count", 0)),
			"stars_hand": "七星：可选择任意张手牌换为等量星（已选%d张）" % int(d.get("selected_count", 0)),
			"stars_pile": "七星：请从星中选择%d张（已选%d张）" % [int(d.get("amount", 0)), int(d.get("selected_count", 0))],
			"weather_peer": "狂风：选择一名角色" if d.effect == "shen_kuangfeng" else "大雾：可选择任意名角色（已选%d名）" % int(d.get("selected_count", 0)),
			"weather_star": "选择为此角色移去的一张星",
			"zw_seal": "镇围：秘密选择要弃置的手牌或装备（已选%d张）" % int(d.get("selected_count", 0)),
			"zw_effects": "镇围：按结算顺序选择至多%d项（已选%d项）" % [int(d.get("amount", 0)), int(d.get("selected_count", 0))],
			"hy_peer": "合援：选择一名已受伤且未被你选过的角色",
			"hy_pay": "合援：需弃置%d张牌（已选%d张）" % [int(d.get("amount", 0)), int(d.get("selected_count", 0))],
			"bq_give": "裨阙：仅你可见目标手牌，可交给其任意张其未拥有牌名的手牌",
			"bq_adjust": "裨阙：可将手牌数调整至此次交出的牌名数",
			"bq_trim": "裨阙：请选择%d张手牌弃置（已选%d张）" % [int(d.get("amount", 0)), int(d.get("selected_count", 0))],
			"zc_give": "忠纯：可令其获得并使用一张本回合实际弃置的牌",
			"zc_use": "忠纯：可立即使用刚获得的牌",
			"li_pick": "利驭：可获得至多%d张牌（已选%d张）" % [int(d.get("amount", 1)), int(d.get("selected_count", 0))],
			"li_choice": "利驭：请选择决斗或临时获得无双",
			"li_peer": "利驭：为吕布使用的决斗指定目标",
			"zhen_mode": "震袭：请选择弃置手牌、移动场上牌或背水",
			"zhen_drop": "震袭：请选择要弃置的暗手牌数量",
			"zhen_move": "震袭：移动该角色场上的一张牌",
			"huan_offer": "缓释：是否观看牌堆顶的一张牌？",
			"huan_replace": "缓释：可用这张牌堆顶或一张手牌改判",
			"hong_gain": "弘援：可消耗1点蓄力令至多两名角色各摸一张",
			"hong_loss": "弘援：可消耗1点蓄力令失牌者摸一张",
			"ming_peer": "明哲：请选择一名角色结算蓄力和摸牌",
			"tu_pay": "突袭：选择本次获得并要置入弃牌堆的牌",
			"tu_peer": "突袭：选择要各取一张手牌的角色",
			"deng_peer": "登锋：请选择一名其他角色",
			"deng_mode": "登锋：选择收回装备、获得杀或背水",
			"deng_equip": "登锋：选择令其收回手牌的至多两件装备",
			"wan_offer": "完杀：可以查看并影响濒死角色的牌",
			"wan_pick": "完杀：从其区域中秘密选择零至两张牌",
			"wan_branch": "完杀：选择让发动者分牌，或弃掉未选牌",
			"wan_gift_card": "完杀：选择一张待分配的牌",
			"wan_gift_peer": "完杀：为这张牌指定另一名接收者",
			"jia_upgrade": "乱武：选择将完杀或帷幕提升一级",
			"qian_store": "谦逊：可以暂存至多%d张手牌或装备" % int(d.get("amount", 0)),
			"qian_remove": "谦逊：可移除一个已记录的锦囊名",
			"tian_cost": "天妒（阳）：可弃两张手牌后使用普通锦囊",
			"tian_trick": "天妒：选择一种可用的普通锦囊",
			"deck_cast": "请选择这张锦囊的合法目标",
			"mou_ly_offer": "连营：可观看并分配牌堆顶%d张牌" % int(d.get("amount", 0)),
			"yiji_offer": "遗计：可摸%d张牌，再分配本次摸到的牌" % int(d.get("amount", 0)),
			"deck_assign": "选择要分配的一张牌",
			"deck_receiver": "选择这张牌的接收者",
			"jing_card": "精策：选择要放入牌堆第%d张的牌" % int(d.get("position", 0)),
			"jing_receiver": "精策：预测牌堆第%d张牌的去向" % int(d.get("position", 0)),
			"tian_peer": "天香：选择一名尚无标记的其他角色",
			"tian_pay": "天香：交给其一张红色手牌",
			"tian_mark": "天香：移除一名角色的标记，红桃防伤并令其受伤，方块令其交牌",
			"tian_repay": "天香：选择要交给发动者的牌",
			"gang_peer": "刚烈：选择本局曾伤害你的角色（已选%d名）" % int(d.get("selected_count", 0)),
			"qing_assign": "清俭：选择要分配的一张牌",
			"qing_receiver": "清俭：指定这张牌的接收者",
			"jiang_extra": "激昂：可增加一名决斗目标，若增加则流失1点体力",
			"zhiba_offer": "濒死：是否发动限定技制霸？",
			"lieren_compare_offer": "烈刃：可与这张杀的唯一目标拼点",
			"lieren_victim": "烈刃：可对另一名角色造成1点伤害",
			"juxiang_peer": "巨象：指定游戏外南蛮的获得者（剩%d张）" % int(d.get("amount", 0)),
			"coop_peer": "协力：选择一名其他角色",
			"coop_mode": "协力：选择与该角色共同完成的条件",
			"xie_targets": "协击：选择至多3名角色（已选%d名）" % int(d.get("selected_count", 0)),
			"yanyu_pay": "燕语：弃置一张杀并摸一张牌",
			"yanyu_gift": "燕语：可令一名其他角色摸%d张牌" % int(d.get("amount", 0)),
			"qiao_help": "樵拾：可令伤者回复%d点体力，然后自己摸两张" % int(d.get("amount", 0)),
			"xian_compare_offer": "陷阵：是否与被指定角色拼点？",
			"xian_compare_card": "拼点：秘密选定一张手牌",
			"ws_target": "武圣：指定一名其他非主公角色",
			"yi_charge": "义从：选择本轮消耗多少蓄力",
			"yi_direction": "义从：选择本轮进攻或防守",
			"qiao_mode": "趫猛：弃牌后摸一张，或获得蓄力",
			"qiao_pick": "趫猛：选择对方区域内一张牌",
			"lj_peer": "离间：选择至少两名其他角色（已选%d名，至多%d名）" % [int(d.get("selected_count", 0)), int(d.get("pick_limit", 0))],
			"lj_material": "选择%d张牌（已选%d张）" % [int(d.get("required", 2)), int(d.get("selected_count", 0))],
			"zai_peer": "再起：选择至多%d名角色（已选%d名）" % [int(d.get("pick_limit", 0)), int(d.get("selected_count", 0))],
			"zai_answer": "弃一张手牌或装备令其回复1点体力，或令其摸一张牌",
			"tx_pick": "挑衅：选至多%d名其他角色（已选%d名）" % [int(d.get("pick_limit", 0)), int(d.get("selected_count", 0))],
			"tx_reply": "挑衅：对发动者使用无距离限制的杀，或交给其一张牌",
			"tx_material": "挑衅：选择交给发动者的一张手牌或装备",
			"tx_spear_cards": "挑衅：依次选两张手牌，以丈八蛇矛使用杀",
			"beifa_pick": "志继：选择获得北伐标记的角色（已选%d名）" % int(d.get("selected_count", 0)),
			"jieyin_bind": "结姻：请选择一名其他角色",
			"jieyin_branch": "结姻：为结姻角色补护甲，或选取其牌后变更为吴",
			"jieyin_loot": "结姻：至多选择%d张牌（已选%d张）" % [int(d.get("pick_limit", 0)), int(d.get("selected_count", 0))],
			"liangzhu_equip": "良助：选择一张装备交给结姻角色，空栏时使用之",
			"xiaoji_peer": "枭姬：可选择一名场上有牌的角色",
			"xiaoji_field": "枭姬：选择弃置其装备区或判定区的一张牌",
			"qixi_peer": "选择一名其他角色猜你的手牌花色",
			"qixi_guess": "请选择对方手牌中最多的一种花色",
			"qixi_retry": "对方猜错，可令其再猜一次",
			"qixi_strip": "按猜错次数选择要弃置的区域牌",
			"fen_cards": "选一张牌，再指定一名角色，至多选三张",
			"fen_peer": "为这张威牌选择一名角色",
			"fen_defend": "令目标获得威牌，或弃威牌取消该目标",
			"strategy_attack": "请选择攻策。对方锁定后才公开选择",
			"strategy_defend": "请选择守策。选择与攻方对应的守策可阻止其效果",
			"strategy_take": "请选择要获得的手牌或装备",
			"mx_choose": "选择至少一张不同花色的手牌，然后确认交给随机角色",
			"mx_reply": "对技能发动者使用【杀】，或交给其一张牌",
			"mx_spear": "请选择两张手牌当【杀】使用",
			"xian_pay": "可弃一张牌，对伤害来源使用【杀】",
			"ming_gift": "选择一张牌交给其他角色",
			"ming_reply": "选择流失体力令其摸牌，或自己摸牌",
			"po_group": "选择一名体力较低的角色，或所有有【兵粮寸断】的其他角色",
			"po_reply": "交出一张手牌，或受到1点伤害",
			"po_give_cards": "选择以此法获得的牌，然后交给目标",
			"wu_fix": "手牌须调整至4张，请弃牌",
			"qi_card": "选择一张手牌标记为应机牌",
			"yin_spell": "请选择要获得的技能",
			"he_spell": "请选择要失去的技能",
		}.get(String(d.get("stage", "")), "请选择")
		return "%s · %s" % [_skill_name(String(d.effect)), prompt]
	match d.kind:
		"opening_hand": return "开局换牌"
		"play": return "请出牌"
		"discard": return "请选择要弃置的手牌（手牌上限 %d）" % maxi(0, int(_view.players[_local_seat()].hp))
		"dodge": return "%s 的【%s】对你生效，请出闪" % [_name(int(d.source)), C.card_name(d.effect)] \
			if d.effect == "wanjian" else "%s 对你使用%s，请出闪" % [_name(int(d.source)), C.card_name("sha", d.get("nature", ""))]
		"duel": return "决斗：请打出一张杀"
		"aoe_sha": return "%s 的【南蛮入侵】对你生效，请出杀" % _name(int(d.source))
		"collateral_sha": return "%s借刀：请对%s使用【杀】" % [_name(int(d.source)), _name(int(d.collateral_victim))]
		"guicai": return "鬼才：是否用一张手牌替换%s的判定牌？" % _name(int(d.target))
		"liuli": return "%s对你出杀，可弃一张牌将此杀转移" % _name(int(d.source))
		"fankui_offer": return "反馈：可获得%s的一张牌" % _name(int(d.target))
		"fankui_pick": return "反馈：选择%s的一张手牌或装备" % _name(int(d.target))
		"fan_change": return "朱雀羽扇：将这张杀改为火杀？"
		"swords_offer": return "雌雄双股剑：是否对%s发动？" % _name(int(d.target))
		"swords_choice": return "雌雄双股剑：弃一张手牌，或令%s摸一张" % _name(int(d.source))
		"axe_pay": return "贯石斧：依次选择两张牌（已选 %d/2）" % int(d.material_count)
		"blade_retry": return "青龙偃月刀：可继续对%s出杀" % _name(int(d.target))
		"ice_offer": return "寒冰剑：是否防止伤害，改为弃置%s的牌？" % _name(int(d.target))
		"ice_pick": return "寒冰剑：选择%s的一张牌弃置" % _name(int(d.target))
		"bow_mount": return "麒麟弓：可弃置%s的一匹坐骑" % _name(int(d.target))
		"spear_pay": return "丈八蛇矛：依次选择两张牌（已选 %d/2）" % int(d.material_count)
		"spear_target": return "丈八蛇矛：请选择杀的目标"
		"ox_transfer": return "木牛流马：可连同其中的粮移给另一名角色"
		"fire_show": return "%s对你使用【火攻】；请选择一张手牌展示" % _name(int(d.source))
		"fire_pay":
			var face: Dictionary = _view.fire_reveal.shown
			return "%s展示了%s%s【%s】；请选择同花色手牌" % [
				_name(int(d.target)), C.SUITS[face.suit], C.RANKS[int(face.rank)], C.card_name(face.type, face.get("nature", ""))]
		"harvest_pick": return "你正在选牌"
		"rescue":
			if d.options.any(func(o: Dictionary) -> bool: return o.effective == "jiu"):
				var can_peach: bool = d.options.any(func(o: Dictionary) -> bool: return o.effective == "tao")
				return "你已濒死，请用【%s】自救" % ("桃或酒" if can_peach else "酒")
			return "%s 濒死，是否使用桃救援？" % _name(int(d.target))
		"counter":
			if not _wuxie_pass_id(d).is_empty():
				return "%s · 跳过【%s】询问" % [_wuxie_skip_caption(), C.card_name(d.effect)]
			return "是否使用无懈可击，使【%s】%s？" % [C.card_name(d.effect), "重新生效" if d.negated else "失效"]
		"dismantle":
			var verb := "获得" if d.effect == "shunshou" else "弃置"
			return "请选择 %s 的一张牌%s" % [_name(int(d.target)), verb]
		"jianxiong": return "是否发动奸雄，获得伤害牌？"
		"jizhi": return "是否发动集智，摸一张牌？"
		"sp_beauty_give": return "美人计 · 交给 %s 一张手牌" % _name(int(d.source))
		"sp_choose_mark": return "奇正相生 · 暗选奇兵或正兵"
		"sp_respond": return "奇正相生 · 打出一张杀或闪，或放弃"
		"sp_take": return "%s · 从 %s 获得一张牌" % [C.card_name(d.effect), _name(int(d.target))]
		"sp_give_back": return "瞒天过海 · 还给 %s 一张手牌或装备" % _name(int(d.target))
		"sp_balance_discard": return "调剂盐梅 · 弃一张手牌或装备"
		"sp_balance_give": return "调剂盐梅 · 可令一名角色获得刚弃置的牌"
		"sp_blessing": return "普天同庆 · 回复体力或摸一张牌"
		"yj_draw_poison": return "摸到【毒】 · 可展示并交给其他角色"
		"yj_bloom_pay": return "树上开花 · %s" % ("选择一至两张牌" if d.picked.is_empty() else "再选一张或完成选择")
		"yj_cure": return "刮骨疗毒 · 可弃置一张毒，不失去体力"
		"yj_take": return "推心置腹 · 获得对方一至两张区域牌"
		"yj_return": return "推心置腹 · 还需交给对方 %d 张手牌" % int(d.remaining)
		"yj_extort": return "趁火打劫 · 交出【%s】或承受伤害" % C.card_name(d.shown.type, d.shown.get("nature", ""))
		"yj_stab_pay": return "刺杀 · 弃一张手牌，否则仍受到伤害"
		"yj_sword": return "倚天剑 · 可弃一张手牌回复 1 点体力"
		"pack_end": return "结束阶段 · 是否发动%s，摸 %d 张牌？" % [_skill_name(d.effect), d.count]
	return "请选择"

func _wuxie_skip_caption() -> String:
	return "不出无懈"

func _wuxie_skip_detail() -> String:
	return "可在小钟菜单关闭「不出无懈」"

func _result_text() -> String:
	var winner: String = _view.winner
	var role: String = _view.players[_local_seat()].role
	if winner == "draw":
		return "平局"
	if _view.get("mode_id")==HulaoRoles.MODE:
		return "%s胜利 · 你%s" % [HulaoRoles.winner_label(winner), "获胜" if HulaoRoles.outcome(role,winner)=="victory" else "落败"]
	if _view.get("mode_id")==C.Midautumn.MODE:
		for player: Dictionary in _view.players:
			if player.role==winner:
				return "%s胜利 · 你%s" % [C.player_name(player), "获胜" if winner==role else "落败"]
	var side: String = ("先手" if winner == "lord" else "后手") if _duel else {"lord": "主忠方", "fan": "反贼", "nei": "内奸"}.get(winner, winner)
	var won := (winner == "lord" and role in ["zhu", "zhong"]) or winner == role
	return "%s胜利 · 你%s" % [side, "获胜" if won else "落败"]

func _name(seat: int) -> String:
	if seat < 0 or seat >= _view.players.size():
		return "系统"
	var subject := C.player_name(_view.players[seat])
	return "%d号位" % (seat + 1) if _country and subject.is_empty() else subject

func _skill_name(skill: String) -> String:
	if skill in ["jie5_jianying_fire","jie5_jianying_thunder"]:return "渐营"
	if skill in ["shen_longnu_fire", "shen_longnu_thunder"]:
		return "龙怒"
	if skill == "shen_longhun_fire":
		return "龙魂"
	if skill in ["mou_liaoshi_fire", "mou_liaoshi_thunder"]:
		return "料势"
	if skill in ["mou_longdan_fire", "mou_longdan_thunder"]:
		return "龙胆"
	if skill == C.Yongjian.GIFT:
		return "赠予"
	if not C.definition(skill).is_empty():
		return C.card_name(skill)
	if _view.has("native_hero_batch"):
		var sheets: Array[Dictionary] = [NativeHeroRoster.Batch02.SPELLS, NativeHeroRoster.SPELLS]
		if _view.native_hero_batch in [NativeHeroRoster.REVISION_B3_V1, NativeHeroRoster.REVISION_B4_V1, NativeHeroRoster.REVISION_B5_V1]:
			sheets.append(NativeHeroRoster.Batch03.SPELLS)
		if _view.native_hero_batch in [NativeHeroRoster.REVISION_B4_V1, NativeHeroRoster.REVISION_B5_V1]:
			sheets.append(NativeHeroRoster.Batch04.SPELLS)
			sheets.append(NativeHeroRoster.Batch04.AUX_SPELLS)
		if _view.native_hero_batch == NativeHeroRoster.REVISION_B5_V1:
			sheets.append(NativeHeroRoster.Batch05.SPELLS)
		for sheet: Dictionary in sheets:
			for id: int in sheet:
				if sheet[id][0] == skill:
					return String(sheet[id][1])
	if _view.has("packs"):
		for p: Dictionary in _view.players:
			var profile: Dictionary = p.get("profile", {})
			if profile.get("skill") == skill:
				return profile.skill_name
			if profile.get("secondary") == skill:
				return profile.secondary_name
	return C.hero_skill_name(skill)

func _append_public_history(seat := -1, neutral := U.SUB) -> void:
	for event: Dictionary in _view.events:
		if seat >= 0 and not seat in [event.get("actor", -1), event.get("target", -1), event.get("source", -1),
				event.get("collateral_victim", -1)]:
			continue
		var text := _event_text(event)
		if text.is_empty():
			continue
		var color := neutral
		if event.kind in ["damage", "death"]:
			color = U.ERROR
		elif event.kind in ["use", "respond", "skill", "match_end"]:
			color = U.GOLD
		_history.push_color(color)
		_history.add_text(text + "\n")
		_history.pop()

func _event_text(e: Dictionary) -> String:
	var actor := _name(int(e.get("actor", -1)))
	var target := _name(int(e.get("target", -1)))
	var card := C.card_name(e.get("card", ""),
		e.get("nature", "") if e.kind in ["use", "respond"] else e.get("shown", {}).get("nature", ""))
	match e.kind:
		"match_start":
			if _country:
				return "%s先手，国战开始" % actor
			return "%s先手，点将单挑开始" % actor if _duel else "%s为主公，身份局开始" % actor
		"gz_reveal":
			var part := String({1: "主将", 2: "副将", 3: "主副将"}.get(int(e.mask), "武将"))
			return "%s已明置%s · %s" % [actor, part, Country.camp_label(e.role)]
		"phase":
			return "%s的回合开始" % actor if e.phase == "prepare" else ""
		"draw": return "%s摸了 %d 张牌" % [actor, e.amount]
		"opening_redraw": return "%s更换了 %d 张起始手牌" % [actor, e.amount]
		"shuffle": return "弃牌堆洗切后成为牌堆"
		"use":
			if e.card == "jiedao":
				return "%s对%s使用【借刀杀人】，令其向%s出杀" % [actor, target, _name(int(e.collateral_victim))]
			if e.card == "tiesuo":
				var names := PackedStringArray()
				for seat: int in e.targets:
					names.append(_name(seat))
				return "%s对%s使用【铁索连环】" % [actor, "、".join(names)]
			if actor == target or (C.has_group_targets(e.card) and int(e.target) < 0):
				return "%s使用【%s】" % [actor, card]
			return "%s对%s使用【%s】" % [actor, target, card]
		"respond": return "%s打出【%s】" % [actor, card]
		"snatch_taken", "skill_taken":
			return "%s获得了%s的一张手牌" % [actor, target] if not e.has("shown") else (
				"%s获得了%s的【%s】" % [actor, target, C.card_name(e.shown.type, e.shown.get("nature", ""))])
		"collateral_given": return "%s将【%s】交给了%s" % [actor, C.card_name(e.shown.type), target]
		"fire_show":
			return "%s展示了手牌 %s%s【%s】" % [
				actor, C.SUITS[e.shown.suit], C.RANKS[int(e.shown.rank)], C.card_name(e.shown.type, e.shown.get("nature", ""))]
		"fire_no_hit": return "【火攻】没有造成伤害"
		"link_changed": return "%s%s" % [target, "进入连环状态" if e.linked else "解除连环状态"]
		"judgment_attach": return "【%s】置于%s的判定区" % [card, target]
		"judgment_transfer":
			return "【闪电】留在%s的判定区，下回合再判" % actor if actor == target else "【闪电】从%s移至%s的判定区" % [actor, target]
		"target_redirect": return "%s将%s的【%s】转给%s" % [actor, _name(int(e.source)), card, target]
		"judge_replaced": return "%s将%s的判定牌由 %s%s 改为 %s%s" % [actor, target,
			C.SUITS[e.previous.suit], C.RANKS[e.previous.rank], C.SUITS[e.shown.suit], C.RANKS[e.shown.rank]]
		"judge_begin": return "%s进入【%s】的判定" % [actor, card]
		"judge":
			var rank := "%s%s" % [C.SUITS[e.shown.suit], C.RANKS[e.shown.rank]]
			if C.DELAYED.has(e.get("effect")):
				return "%s的【%s】判定：%s，%s" % [actor, C.card_name(e.effect), rank, "生效" if e.effective else "失效"]
			if e.get("effect") == "tieqi":
				return "%s的铁骑判定：%s" % [actor, rank]
			return "%s的八卦阵判定：%s" % [actor, rank]
		"judge_empty": return "无可翻开的判定牌，%s的【%s】不生效" % [actor, card]
		"phase_skipped": return "%s跳过%s阶段" % [actor, C.phase_caption(e.phase)]
		"turn_over": return "%s翻面（%s）" % [actor, "背面" if e.face_down else "正面"]
		"turn_skipped": return "%s因翻面跳过回合" % actor
		"wei_field_moved": return "%s发动巧变，将%s的【%s】移给%s" % [actor, _name(int(e.source)), C.card_name(e.shown.type), target]
		"wu_field_moved": return "%s通过谋断，将%s的【%s】移给%s" % [actor, _name(int(e.source)), C.card_name(e.shown.type), target]
		"wu_hand_swap": return "%s通过缔盟，交换%s与%s的手牌" % [actor, target, _name(int(e.second))]
		"wu_public_show": return "%s展示：%s" % [actor, "、".join(e.cards.map(func(c: Dictionary) -> String:
			return "%s%s%s" % [C.SUITS[c.suit], C.RANKS[int(c.rank)], C.card_name(c.type)]))]
		"wu_pile_add": return "%s将【%s】置为节（共%d张）" % [actor, C.card_name(e.shown.type), int(e.amount)]
		"wu_buqu_check": return "%s的不屈亮出%s，%s" % [actor, C.RANKS[int(e.shown.rank)], "留作创" if e.unique else "点数重复"]
		"qun_hide": return "%s通过倾城暗置了%s的一张武将牌" % [actor, target]
		"qun_sever": return "%s发动断肠，%s的%s技能失效" % [actor, target, "主将" if int(e.slot) == 1 else "副将"]
		"qun_luanji_bonus": return "%s响应乱击后摸一张牌" % actor
		"wu_sha_extra": return "%s通过短兵，将%s加入杀的目标" % [actor, target]
		"wei_estate_taken": return "%s通过行殇获得%s的 %d 张牌" % [actor, target, int(e.amount)]
		"wei_pindian", "shu_pindian", "wu_pindian", "qun_pindian":
			return "%s与%s拼点（%s : %s）· %s" % [actor, target, C.RANKS[int(e.cards[0].rank)],
				C.RANKS[int(e.cards[1].rank)], "同点数，发起方没赢" if int(e.winner) < 0 else _name(int(e.winner)) + "赢"]
		"skill_given": return "%s通过%s交付给%s %d 张牌" % [actor, _skill_name(e.get("skill", "yiji")), target, int(e.amount)]
		"skill_seal": return "%s的铁骑令%s的%s非锁定技失效" % [actor, target, {1: "主将", 2: "副将", 3: "两名武将"}.get(int(e.mask), "武将")]
		"shu_stargazed": return "%s调整了牌堆（顶 %d／底 %d）" % [actor, int(e.top), int(e.bottom)]
		"shu_stashed": return "%s在空城中暂存 %d 张牌" % [actor, int(e.amount)]
		"shu_extra_turn": return "%s令%s获得一个额外回合" % [actor, target]
		"shu_regrow": return "%s亮出 %d 张牌，其中 %d 张红桃" % [actor, e.cards.size(), int(e.hearts)]
		"nullified":
			if C.DELAYED.has(e.card):
				return "%s的判定区【%s】被无懈可击抵消" % [target, card]
			if e.card == "wugu":
				return "%s的【五谷丰登】对%s被无懈可击抵消" % [actor, target]
			if e.card == "taoyuan":
				return "【桃园结义】对%s的效果被无懈可击抵消" % target
			if e.card == "tiesuo":
				return "【铁索连环】对%s的效果被无懈可击抵消" % target
			return "【%s】被无懈可击抵消" % card
		"harvest_reveal": return "【五谷丰登】亮出 %d 张牌" % e.cards.size()
		"harvest_take":
			return "%s%s获得【%s%s %s】" % [actor, "自动" if e.automatic else "",
				C.SUITS[e.shown.suit], C.RANKS[int(e.shown.rank)], C.card_name(e.shown.type)]
		"harvest_end": return "【五谷丰登】结束，%d 张剩牌置入弃牌堆" % e.leftovers.size()
		"equip": return "%s装备【%s】" % [actor, card]
		"discard":
			if e.reason == "recast":
				return "%s重铸了【%s】" % [actor, card]
			return "%s的判定区弃置【%s】" % [actor, card] if e.reason in ["guohe_judge", "death_judge"] else "%s失去【%s】" % [actor, card]
		"skill": return "%s发动【%s】" % [actor, e.get("skill_label", _skill_name(e.skill))]
		"damage":
			var transfer := "（连环传导）" if e.has("chain_from") else ""
			if e.get("nature") == "thunder" and int(e.get("actor", -1)) == -1:
				return "%s受到 %d 点无来源的雷电伤害%s" % [target, e.amount, transfer]
			if e.get("nature") == "thunder":
				return "%s受到%s造成的 %d 点雷电伤害%s" % [target, actor, e.amount, transfer]
			if e.get("nature") == "fire":
				return "%s受到%s造成的 %d 点火焰伤害%s" % [target, actor, e.amount, transfer]
			return "%s受到%s造成的 %d 点伤害" % [target, actor, e.amount]
		"card_ineffective":
			var label := Country.Practice.spell_name(e.skill) if Country.Practice.has_shu(_view.get("country_ruleset", "")) else ""
			return "%s的【%s】令此【%s】无效" % [target, C.card_name(e.skill) if label.is_empty() else label, card]
		"damage_prevented":
			if e.has("preventer"):
				return "%s发动【%s】，防止此伤害" % [_name(int(e.preventer)), e.get("skill_label", _skill_name(e.get("skill", "")))]
			return "%s发动【寒冰剑】，防止此伤害" % actor
		"harvest_short": return "牌堆与弃牌堆不足 %d 张，【五谷丰登】未分牌" % e.amount
		"ox_stored": return "%s向【木牛流马】扣置了一张牌（共 %d 张）" % [actor, e.amount]
		"ox_moved": return "%s将【木牛流马】连同其中的牌移给%s" % [actor, target]
		"heal":
			if e.get("card") == "baiyin":
				return "%s因失去【白银狮子】回复 %d 点体力" % [target, e.amount]
			if e.get("card") == "taoyuan":
				return "%s因【桃园结义】回复 %d 点体力" % [target, e.amount]
			if e.get("card") == "jiu":
				return "%s用【酒】自救，回复 %d 点体力" % [target, e.amount]
			return "%s回复 %d 点体力" % [target, e.amount]
		"dying": return "%s进入濒死状态" % actor
		"death":
			if _country:
				return "%s阵亡 · %s" % [actor, Country.camp_label(e.role)]
			return "%s阵亡" % actor if _duel else "%s阵亡，身份为%s" % [actor, HulaoRoles.role_label(e.role, C.ROLE_LABEL.get(e.role, "暗置"))]
		"reward": return "%s获得击杀奖励" % actor if _country else "%s击杀反贼，获得摸牌奖励" % actor
		"penalty": return "%s击杀同势力，弃置手牌和装备" % actor if _country else "主公误杀忠臣，弃置手牌和装备"
		"match_end": return "对局结束"
	return ""

func _place_seats(own: Rect2, pad: float, gap: float, top: float, side_top: float, scale_hint: float, compact: bool) -> float:
	return own.end.y

func _arrange_hand(bounds: Rect2, reserve: Vector2, gap: float) -> void:
	pass

func _arrange_recent(bounds: Rect2, card_size: Vector2, gap: float) -> void:
	pass

func _arrange_actions(bounds: Rect2) -> float:
	return bounds.position.y

func _refresh_recent() -> void:
	pass

func _refresh_history() -> void:
	pass

func _sync_skill_caption(profile: Dictionary, options: Array) -> void:
	pass

func _make_skill_variant(label: String, key: String, selected: bool) -> Button:
	return null

func _set_hand_count(held: int, limit: int) -> void:
	pass

func _hand_tiles() -> Control:
	return _hand

func _make_hand_tile(card: Dictionary) -> Button:
	return null

func _arrange_hand_tiles() -> void:
	pass

func _sync_opening_score(opening: bool) -> void:
	pass

var native_replay_controls: Control


func _control(label: String, key: String, callback: Callable, primary: bool = false) -> Button:
	return null

func _confirm_button(discard: bool) -> Button:
	return null

func _round_open() -> bool:
	return false

func _wuxie_pass_id(d: Dictionary) -> String:
	return ""

func _open_deck(_opener: Control) -> void:
	pass

func _dismiss_deck() -> void:
	pass

func _toggle_sort() -> void:
	pass

func _open_history(_opener: Control) -> void:
	pass

func _place_pc_deck_button() -> void:
	pass

func _apply_pc_menu_motion() -> void:
	original_pc_menu.set_motion(Prefs.live().motion)

func _pc_result_open() -> bool:
	return original_pc_result != null and original_pc_result.visible

func _pc_modal_open() -> bool:
	return _pc_result_open() or _exit_open or (_pc_history_blocker != null and _pc_history_blocker.visible) or (original_pc_menu != null and original_pc_menu.covers_table)

func _refresh_dynamic() -> void:
	if _view.is_empty():
		return
	var prefs := Prefs.live()
	var allowed: bool = not _country and prefs.motion == "full" and not _view.fast 			and not _view.replay and _view.winner.is_empty()
	var sampled_available := true
	var players: Array = _view.players
	for i in range(_seat_total):
		var variant := ""
		if allowed and i < players.size() and players[i].alive:
			var player: Dictionary = players[i]
			variant = _seat_motion_id(player)
			# Native evaluators are seat-owned. Retain the old slot budget for sampled clips.
			if not variant.is_empty() and not _independent_dynamic_slot(player, variant):
				if sampled_available:
					sampled_available = false
				else:
					variant = ""
		_layout_seats[i].display_dynamic(variant, not variant.is_empty() and not _settings_open)


func _independent_dynamic_slot(_player: Dictionary, _skin: String) -> bool:
	return false

func _seat_motion_id(player: Dictionary) -> String:
	var selected: String = Prefs.live().dynamic_skin_for(player.hero)
	return selected if Motion.available(player.hero, selected) else ""


func _on_dynamic_selection(_hero: String) -> void:
	_refresh_dynamic()

func refresh_theme() -> void:
	if not _view.is_empty(): _refresh_interaction()

func _hand_right_edge() -> float:
	return _hand.get_rect().end.x

func _hand_card_height() -> float:
	return _hand.size.y

func _sync_pc_menu_input() -> void:
	var blocking := _pc_modal_open()
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if blocking else Control.MOUSE_BEHAVIOR_INHERITED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if blocking or _round_open() else Control.FOCUS_BEHAVIOR_INHERITED
	if original_pc_menu != null:
		var tray_open: bool = original_pc_menu.covers_table and not _pc_result_open()
		original_pc_menu.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED if tray_open else Control.MOUSE_BEHAVIOR_INHERITED
		original_pc_menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED if tray_open else Control.FOCUS_BEHAVIOR_INHERITED
	if original_pc_result != null:
		var result_active := _pc_result_open() and not _exit_open and not _settings_open
		_result.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED if result_active else Control.MOUSE_BEHAVIOR_INHERITED
		_result.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED if result_active else Control.FOCUS_BEHAVIOR_INHERITED
	_schedule_auto()

func _pc_menu_opened() -> void:
	_sync_pc_menu_input()
	_deck.hide()
	_help.hide()
	_history_panel.hide()

func _mount_original_pc_menu() -> void:
	_mount_pc_history()
	U.fit(original_pc_menu, self)
	original_pc_menu.opened.connect(_pc_menu_opened)
	original_pc_menu.closed.connect(_sync_pc_menu_input)
	original_pc_menu.geometry_changed.connect(_place_pc_deck_button)
	original_pc_menu.picked.connect(_on_pc_menu_action)
	original_pc_menu.sound_requested.connect(func(key: String) -> void: menu_sound_requested.emit(key))
	# Root tree order, not a large Z, also keeps the tray behind the
	# higher-level settings page in the same canvas.
	original_pc_menu.z_index = 0
	if original_pc_result != null:
		move_child(_result, get_child_count() - 1)
	Prefs.live().motion_changed.connect(_apply_pc_menu_motion)
	_apply_pc_menu_motion()

func _mount_pc_history() -> void:
	_pc_history_blocker = Button.new()
	_pc_history_blocker.name = "DismissPCRecord"
	_pc_history_blocker.flat = true
	_pc_history_blocker.focus_mode = Control.FOCUS_NONE
	_pc_history_blocker.mouse_force_pass_scroll_events = false
	_pc_history_blocker.theme_type_variation = &"Flat"
	_pc_history_blocker.hide()
	U.fit(_pc_history_blocker, self)
	move_child(_pc_history_blocker, _history_panel.get_index())
	_pc_history_blocker.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED
	_pc_history_blocker.pressed.connect(_dismiss_pc_record)
	_history_panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED
	_history_panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	var close_record := Button.new()
	close_record.name = "ClosePCRecord"
	_history_panel.add_child(close_record)
	close_record.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	close_record.offset_left = -80
	close_record.offset_right = -12
	close_record.offset_top = 10
	close_record.offset_bottom = 41
	close_record.pressed.connect(_dismiss_pc_record)
	_history.focus_next = _history.get_path_to(close_record)
	_history.focus_previous = _history.focus_next
	close_record.focus_next = close_record.get_path_to(_history)
	close_record.focus_previous = close_record.focus_next
	_history_panel.visibility_changed.connect(_sync_pc_record)

func _toggle_popup(panel: Control) -> void:
	var open := not panel.visible
	_close_popups()
	panel.visible = open
	if _history_panel.visible and not _view.is_empty():
		_refresh_history()
	_schedule_auto()

func _close_popups() -> void:
	if original_pc_menu != null:
		original_pc_menu.close(false, false)
	for popup in [_help, _menu, _history_panel]:
		popup.hide()

func _toggle_auto() -> void:
	if (_view.is_empty() or _view.replay or not _view.winner.is_empty()
			or (original_pc_menu != null and not _view.players[_local_seat()].alive)):
		return
	_autoplay = not _autoplay
	if original_pc_menu != null:
		_clear_card_selection()
		original_pc_menu.bind_capabilities(true, true, _autoplay)
	_menu.hide()
	_refresh_interaction()
	_schedule_auto()

func set_settings_open(open: bool) -> void:
	_settings_open = open
	if open:
		if original_pc_menu != null:
			original_pc_menu.close(false, false)
	_refresh_dynamic()
	_schedule_auto()
	if original_pc_result != null:
		_sync_pc_menu_input()
	if not open:
		_restore_pc_focus()

func _update_clock() -> void:
	if _view.is_empty():
		return
	var t := maxi(0, (_final_time if _final_time >= 0 else Time.get_ticks_msec() - _started_at)) / 1000.0
	var clock := "%02d:%02d" % [floori(t / 60.0), int(t) % 60]
	# The native Army8 batch projects its real round as soon as the initial hand is dealt.
	var preview: bool = _view.phase == "opening_hand" and _view.get("mode_id") != Army.EIGHT
	_round_clock.text = "%s  第%d轮" % ["录像" if _view.replay else clock, 0 if preview else _view.round]

func _unhandled_key_input(event: InputEvent) -> void:
	if not _settings_open and event.is_action_pressed("ui_cancel"):
		if _pc_result_open() and _result.dismiss_showcase():
			get_viewport().set_input_as_handled()
			return
		if original_pc_menu != null and original_pc_menu.covers_table:
			original_pc_menu.dismiss()
		elif _pc_history_blocker != null and _pc_history_blocker.visible:
			_dismiss_pc_record()
		elif _deck.visible:
			_dismiss_deck()
		elif _menu.visible or _help.visible or _history_panel.visible:
			_close_popups()
		elif not _cancel_selection():
			return
		get_viewport().set_input_as_handled()

func prepare_picker(role: String) -> void:
	var army := Army.MODES.has(military_preview_mode)
	if army:
		_seat_total = mini(Army.seat_count(military_preview_mode), _layout_seats.size())
		for i in _seat_total:
			_layout_seats[i].show()
		_sync_role_counts(military_preview_mode)
	_second_target = -1
	_skip_wuxie = false
	_preview_role = role
	for i in range(_layout_seats.size()):
		_layout_seats[i].show_empty(role if i == 0 else "", i == 0)
	$Goal.text = _identity_goal(role, "请选择角色")
	$HelpPopup/Text.text = _identity_goal(role, "进入对局后会显示身份目标。")
	_set_hand_count(0, 0)
	$DeckView/Remaining.text = str(Army.Prints.ROWS.size() if army else C.DECK.SPECS.size())
	$RoundClock.text = "00:00  第0轮"
	$SkillArea.hide()
	$SortHand.disabled = true
	$MatchHistory.disabled = true
	$DeckView.disabled = true
	U.clear(_hand_tiles())
	U.clear(_recent)
	_recent_keys.clear()
	_sequence = -1
	_reflow()

func apply_view(view: Dictionary) -> void:
	var prev: Dictionary = _view.get("decision", {})
	var next: Dictionary = view.get("decision", {})
	var first := _view.is_empty()
	var opening: bool = view.phase == "opening_hand"
	var opening_changed: bool = (_view.get("phase") == "opening_hand") != opening
	var focus_changed := _local_seat(_view) != _local_seat(view)
	if focus_changed:
		_skip_wuxie = false
		_autoplay = false
	if focus_changed or prev.get("request_id", -1) != next.get("request_id", -1):
		_clear_card_selection()
	if first:
		_started_at = Time.get_ticks_msec()
		_duel = view.get("mode_id") in [Duel.ID,Supreme.ID]
		_country = view.get("mode_id") == Country.ID
		_seat_total = mini(view.players.size(), _layout_seats.size())
		for i in range(_layout_seats.size()):
			_layout_seats[i].visible = i < _seat_total
		if _duel:
			$RoleCounts.text = "至尊 1V1 · 三将轮替" if view.mode_id==Supreme.ID else "点将单挑 · 单将"
		elif Army.MODES.has(view.mode_id):
			_sync_role_counts(view.mode_id)
	var seating_changed: bool = _view.get("seating", []) != view.get("seating", [])
	_view = view
	if _skip_wuxie and not _can_skip_wuxie():
		_skip_wuxie = false
	if opening_changed:
		if opening:
			_detail.add_theme_constant_override("outline_size", 5)
		else:
			_detail.remove_theme_constant_override("outline_size")
	if first or opening_changed or seating_changed:
		_reflow()
	var own: Dictionary = view.players[_local_seat(view)]
	if _country:
		$RoleCounts.text = String(Country.OPTIONS.get(view.get("country_ruleset", Country.CLASSIC), "国战"))
		$Goal.text = "暗置" if String(own.role).is_empty() else "势力：" + Country.camp_label(own.role)
		$HelpPopup/Text.text = "主、副将可以分别明置。\n同势力协力，击败其他势力。"
	elif view.get("mode_id")==SanJun.YUANSHOU_MODE:
		$RoleCounts.text = "统率三军·元狩"
		$Goal.text = "击败敌方主帅"
		$HelpPopup/Text.text = $Goal.text
	elif view.get("mode_id") == C.Midautumn.MODE:
		$RoleCounts.text = "幻化中秋 · 本地演练"
		var resources: Dictionary = own.get("event_resources",{})
		$Goal.text = "月饼：%d" % int(resources.get("mooncake",0))
		$HelpPopup/Text.text = "本地卡牌演练：最后存活的玩家获胜。\n吴刚是独立 NPC，不算玩家。"
	elif view.get("mode_id") == HulaoRoles.MODE:
		$RoleCounts.text = HulaoRoles.counts(view.players)
		$Goal.text = HulaoRoles.goal(own.role)
		$HelpPopup/Text.text = "%s\n%s" % [HulaoRoles.role_label(own.role),$Goal.text]
	else:
		$Goal.text = "击败对手三名登场武将" if view.get("mode_id")==Supreme.ID else "击败对手" if _duel else _identity_goal(own.role)
		$HelpPopup/Text.text = "%s\n%s" % [Duel.role_label(own.role) if _duel else C.ROLE_LABEL[own.role], $Goal.text]
	_set_hand_count(int(own.hand_count), maxi(0, int(own.get("hand_limit", own.hp))))
	$DeckView/Remaining.text = str(view.deck_count)
	$SortHand.disabled = false
	$MatchHistory.disabled = false
	$DeckView.disabled = false
	$SkillArea.show()
	if original_pc_menu != null:
		var can_auto: bool = own.alive and not view.replay and view.winner.is_empty()
		_autoplay = _autoplay and can_auto
		original_pc_menu.bind_capabilities(true, can_auto, _autoplay)
	if not view.winner.is_empty() and _final_time < 0:
		_final_time = Time.get_ticks_msec() - _started_at
	_update_clock()
	_refresh_recent()
	if _history_panel.visible:
		_refresh_history()
	_refresh_interaction()
	_refresh_dynamic()
	_offer_result(view)
	_sync_hero_minigame(view)
	_schedule_auto()

func _offer_result(view: Dictionary) -> void:
	if not view.winner.is_empty() and not _result.visible:
		_close_popups()
		_deck.hide()
		if original_pc_result != null:
			var art := {}
			for i in mini(_seat_total, view.players.size()):
				art[int(view.players[i].id)] = _layout_seats[i].settlement_art()
			_result.supply_settlement_art(art)
		_result.present(view)
		if _pc_result_open():
			_restore_pc_focus()


func _ready() -> void:
	for child in get_children():
		if child.name.begins_with("Seat_"): _layout_seats.append(child)
	_sync_role_counts("identity")
	for i in _layout_seats.size(): _layout_seats[i].pressed.connect(_pick_target.bind(i))
	$MatchHistory.pressed.connect(_open_history.bind($MatchHistory))
	$MatchHelp.pressed.connect(_toggle_popup.bind(_help))
	$DeckView.pressed.connect(_open_deck.bind($DeckView))
	$SortHand.pressed.connect(_toggle_sort)
	if original_pc_result != null:
		_result.visibility_changed.connect(_sync_pc_menu_input)
		_result.showcase_sound_requested.connect(menu_sound_requested.emit)
		_result.single_leave_requested.connect(leave_requested.emit)
		_result.get_node("Actions/RestartMatch").pressed.connect(func()->void:restart_requested.emit(int(_view.seed), _view.players[_local_seat()].hero))
		_result.get_node("Actions/FinishedLeave").pressed.connect(func()->void:leave_requested.emit())
		_result.get_node("Actions/LastReplayResult").pressed.connect(func()->void:replay_open_requested.emit())
	var clock := Timer.new()
	add_child(clock);clock.timeout.connect(_update_clock);clock.start(1.0)
	_auto_timer=Timer.new(); _auto_timer.one_shot=true; _auto_timer.wait_time=0.72
	add_child(_auto_timer); _auto_timer.timeout.connect(_auto_step)
	for popup in [_help,_history_panel,_deck]: popup.visibility_changed.connect(_schedule_auto)
	if original_pc_menu != null: _mount_original_pc_menu()
	Prefs.live().motion_changed.connect(_refresh_dynamic)
	Prefs.live().dynamic_skin_changed.connect(_on_dynamic_selection)
	resized.connect(_reflow)
	prepare_picker("")

func _reflow() -> void:
	if size.x < 1.0 or size.y < 1.0:
		return
	var pad := minf(size.x * edge_inset_ratio, size.y * 0.075)
	var gap := maxf(7.0, minf(size.x, size.y) * 0.014)
	var aspect := size.x / size.y
	if original_pc_menu != null: original_pc_menu.arrange()
	var compact := aspect < compact_aspect
	var opening: bool = _view.get("phase") == "opening_hand"
	var type_scale := clampf(1.0 + maxf(0.0, compact_aspect - aspect) * 0.78, 1.0, 1.52)
	if $RoleCounts is Label:
		$RoleCounts.add_theme_font_size_override("font_size", roundi(15.0 * type_scale))
	for pair in [[$Goal, 16], [_round_clock, 18], [_prompt, 21], [_detail, 18 if opening else 16]]:
		pair[0].add_theme_font_size_override("font_size", roundi(pair[1] * type_scale))
	var scale_hint := clampf(minf(size.y * 0.218 / seat_tile_size.y, size.x / (seat_tile_size.x * 7.0)), 0.69, 1.27)
	var seat := seat_tile_size * scale_hint
	var footer := size.y - maxf(5.0, pad * 0.31)
	var own := Vector2(size.x - pad - gap * 0.7 - seat.x, footer - seat.y)
	var top := gap + pad * 0.28
	var side_top := top + seat.y * 0.79
	var remote_floor := _place_seats(Rect2(own, seat), pad, gap, top, side_top, scale_hint, compact)
	var skill_width := skill_rail_width * scale_hint
	var strip_left := pad + gap * 6.25 if not compact else pad
	var strip_end := own.x - skill_width - gap * 2.0
	var reserve := hand_card_size * scale_hint
	var hand_top := size.y - _hand_height(reserve, gap)
	var skill_top := footer - maxf(64.0, seat.y * 0.58)
	place_rect($SkillArea, Rect2(own.x - skill_width - gap, skill_top, skill_width, seat.y * 0.46))
	$SkillArea/SkillCaption.size.x = skill_width
	var count_left := own.x - skill_width - gap
	_arrange_hand(Rect2(strip_left, hand_top, maxf(reserve.x, strip_end - strip_left), size.y - hand_top - 2.0), reserve, gap)
	var action_h := maxf(56.0 if opening else 43.0, gap * 4.4)
	var action_bottom := hand_top - gap * 3.95
	var text_w := size.x - pad * 4.0
	var action_y := _arrange_actions(Rect2((size.x - text_w) * 0.5, action_bottom - action_h, text_w, action_h))
	place_rect(_prompt, Rect2(pad, action_y - gap * 3.1, size.x - 2.0 * pad, gap * 2.8))
	var played_h := reserve.y * 0.87
	var played_y := maxf(top + seat.y + gap * 2.0, (remote_floor + action_y - played_h) * 0.5)
	var played_x := size.x * (0.5 if compact else 0.54)
	_arrange_recent(Rect2(played_x - text_w * 0.27, played_y, text_w * 0.54, played_h), reserve * 0.87, gap * 0.28)
	var utility_left := pad - gap * 0.35
	var utility_w := gap * 6.25
	var utility_h := utility_w * 0.84
	var utility_y := hand_top - utility_h * 1.21
	if compact:
		utility_left = pad
		utility_y = hand_top - utility_h - gap
	var history_x := utility_left + (utility_w + gap if compact else 0.0)
	var history_y := utility_y + (0.0 if compact else utility_h + gap * 2.2)
	place_rect($SortHand, Rect2(utility_left, utility_y, utility_w, utility_h))
	place_rect($MatchHistory, Rect2(history_x, history_y, utility_w, utility_h))
	var detail_margin := maxf(pad * 2.0, history_x + utility_w + gap) if compact else pad * 2.0
	place_rect(_detail, Rect2(detail_margin, action_bottom + gap * 0.75, size.x - detail_margin * 2.0, gap * 2.3))
	place_rect(_response_band, _detail.get_rect())

func install_original_pc_result(panel: Control) -> void:
	# Swap the result slot before either scene enters the tree, so the
	# inactive result slot never binds its own textures and controls.
	assert(not is_inside_tree())
	var preview := get_node("Result")
	var index := preview.get_index()
	remove_child(preview)
	preview.free()
	panel.name = "Result"
	U.fit(panel, self)
	move_child(panel, index)
	original_pc_result = panel
