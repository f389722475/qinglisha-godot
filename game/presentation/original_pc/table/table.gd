extends "res://presentation/table_command_view.gd"
const ResponsePreselection := preload("res://presentation/original_pc/table/response_preselection.gd")
var native_response_assist := false
var _response_assist_request := Vector2i(-1, -1)
const Trusteeship := preload("res://presentation/original_pc/menu/trusteeship.gd")
var _trusteeship: Trusteeship
const FanPicker:=preload("res://presentation/original_pc/table/fanjian_picker.gd")
const ChargeAmount := preload("res://presentation/original_pc/table/charge_amount_controls.gd")
const SelectedAct := preload("res://presentation/original_pc/table/selected_act.gd")
const ShiZhouForms := preload("res://presentation/original_pc/table/shi_zhouyu_forms.gd")
const ShiZhouFx := preload("res://presentation/original_pc/table/shi_zhouyu_fx.gd")
const ShiYanPicker := preload("res://presentation/original_pc/table/shi_yanhui_picker.gd")
const WeiYanForm := preload("res://presentation/original_pc/table/shi_weiyan_form.gd")
const WeiYanHud := preload("res://presentation/original_pc/table/shi_weiyan_hud.gd")
const WeiYanFx := preload("res://presentation/original_pc/table/shi_weiyan_fx.gd")
const TaiShiCiFx := preload("res://presentation/original_pc/table/shi_taishici_fx.gd")
const SeatSpineCues := preload("res://presentation/original_pc/table/seat_spine_cues.gd")
const YinHuiDialog := preload("res://presentation/original_pc/table/xiaoqiao_skill_dialog.gd")
const WuyiCardFx := preload("res://presentation/original_pc/table/wuyi_card_fx.gd")
const TempestFx := preload("res://presentation/original_pc/table/tempest_fx.gd")
const ZhanLieCharge := preload("res://presentation/original_pc/hud/zhanlie_charge.gd")
const SkillFaces := preload("res://appearance/pc_skill_portraits.gd")
const ZhenDialog := preload("res://presentation/original_pc/table/shi_zhenfeng_dialog.gd")
const ZhanDialog := preload("res://presentation/original_pc/table/shi_zhanlie_dialog.gd")
var _zhou := ShiZhouForms.new()
var _weiyan: WeiYanForm
var _charge_amount: ChargeAmount
var _zhen: ZhenDialog
var _zhan_dialog: ZhanDialog
var _hao_tip: WeiYanHud.Tip
var _weiyan_fx: WeiYanFx
var _taishici_fx: TaiShiCiFx
var _seat_spine: SeatSpineCues
var _xiaoqiao: YinHuiDialog
var _xiaoqiao_stamp := Vector2i(-1, -1)
var _xiaoqiao_peer := -1
var _xiaoqiao_choosing_loss := false
var _wuyi_card_fx: WuyiCardFx
var _tempest_fx: TempestFx
var _zhan_charge: ZhanLieCharge
var _zhan_tip: WeiYanHud.Tip
var _yan_picker: ShiYanPicker
var _xiongzi_back: TextureRect
var _fanjian:FanPicker
var _yingzi_hint:RichTextLabel
var _selected_act_tip: RichTextLabel
const YINGZI_PROMPT:="你可发动英姿，多摸1张牌"
const JIE_FANJIAN_PROMPT := "选择1名角色和1张手牌，使目标弃置此花色的牌或失去1点体力"
const MOU_FANJIAN_PROMPT := "你可选择1名其他角色并扣置一张牌，令其猜测花色正误"
const CuifuDress := preload("res://presentation/original_pc/table/cuifu_dress.gd")
const TingWeiDialog := preload("res://presentation/original_pc/table/tingwei_dialog.gd")
const SiFengDialog := preload("res://presentation/original_pc/table/sifeng_dialog.gd")
var _cuifu_dress: CuifuDress
const MagicBasic := preload("res://presentation/original_pc/table/magic_basic_dialog.gd")
const LocalResources := preload("res://appearance/local_resources.gd")
const XIUGE_TITLE := preload("res://assets/local/original_pc/cuifu_dialog/guidian_title.png")
const DECLARATION_ART := {"shunshou": 4, "guohe": 5, "wugu": 6, "wuzhong": 7, "juedou": 8,
	"nanman": 9, "wanjian": 10, "taoyuan": 12, "wuxie": 13, "jiedao": 14, "tiesuo": 85, "huogong": 83}
const XIUGE_CARD_ID := 1073741820 # Local draft presentation only; never sent as a material.
const WUYI_CARD_ID := 1073741818
var _magic_basic: MagicBasic
const DaoDraft := preload("res://presentation/original_pc/table/daozhuan_draft.gd")
const DaoMaterial := preload("res://presentation/original_pc/table/daozhuan_material_dialog.gd")
const ZhenWeiEffects := preload("res://presentation/original_pc/table/zhenwei_effect_dialog.gd")
const ZHENWEI_REVEAL_MS := 1200 # Local presentation duration, not native rep.timeOut or a room clock.
var _dao := DaoDraft.new()
var _dao_material: DaoMaterial
var _zhenwei_reveal: DaoMaterial
var _zhenwei_effects: ZhenWeiEffects
var _zhenwei_seen := -1
var _zhenwei_reveal_serial := 0
const QingDraft := preload("res://presentation/original_pc/table/qingdao_draft.gd")
var _qingdao := QingDraft.new()
const SunDraft := preload("res://presentation/original_pc/table/sun_shao_draft.gd")
const DaoStringPicker := preload("res://presentation/original_pc/table/select_string_dialog.gd")
const TanFengDraft := preload("res://presentation/original_pc/table/tanfeng_draft.gd")
const TAN_FENG_SCROLL := preload("res://assets/local/original_pc/cuifu_dialog/game_item_txt_bg_short.png")
const TAN_FENG_SCROLL_ON := preload("res://assets/local/original_pc/shi_taishici/dialog/game_item_txt_bg_sel_light.png")
var _tanfeng := TanFengDraft.new()
var _tanfeng_branches: DaoStringPicker
const CounselPicker := preload("res://presentation/original_pc/table/zhinang_dialog.gd")
const Advisers5 := preload("res://rules/pc_native_zhi_counsel.gd")
var _sun := SunDraft.new()
var _sun_effects: DaoStringPicker
var _sun_counsel: CounselPicker
const COUNSEL_BACK := "local_counsel_back"
const COUNSEL_STYLES := {
	1359: {"node": "MiaolueCounsel", "prefix": "miaolue", "draw": "摸2张牌", "open": "获得智囊",
		"chooser_hint": "请选择获得的智囊"},
	985: {"node": "ShengxiCounsel", "prefix": "shengxi", "draw": "摸1张牌", "open": "获得1张智囊"},
}
var _counsel_picker: CounselPicker
var _counsel_key := Vector2i(-1, -1)
var _counsel_book := false
var _counsel_feedback := Vector2i(-1, -1)
var _weipo_picker: CounselPicker
var _weipo_stamp := Vector2i(-1, -1)
var _weipo_peer := -1
const PortraitDeclaration := preload("res://presentation/original_pc/table/portrait_spell_declaration.gd")
var _huanshi_declaration_seq := -1
var _dingyi_tip: WeiYanHud.Tip
var _dingyi_tip_seat := -1
var _dingyi_tip_rows: Array = []
var _kai_self_stamp := Vector2i(-1, -1)
var _kai_self_picks: Array[int] = []
const VirtualTrickDraft := preload("res://presentation/original_pc/table/virtual_trick_draft.gd")
const JICHOU_CARD_ID := 1073741821 # A UI-only virtual face; never an authority material.
var _book_trick := VirtualTrickDraft.new()
var _book_request := Vector2i(-1, -1)
const DeckOrderView := preload("res://presentation/original_pc/tricks/deck_order_view.gd")
const PortraitDraft := preload("res://content/pc_target_draft.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
var _deck_order: DeckOrderView
var _tingwei_dialog: TingWeiDialog
const PortraitActions:=preload("res://presentation/original_pc/table/portrait_actions.gd")
const CardLibrary := preload("res://presentation/original_pc/hud/card_library.gd")
const WuYiHand := preload("res://presentation/original_pc/hand/wuyi_hand_area.gd")
var _card_library: CardLibrary
var _wuyi_hand: WuYiHand
var _wuyi_hand_missing := false
var _wuyi_hand_authorized := false
var _wuyi_hand_ticking := false
var _face_actions:PortraitActions
var _portrait_room_reference:bool="--pc-room-shortcuts" in OS.get_cmdline_user_args()
var _face_tip:Label
var _face_tip_fade:Tween
## Source components on the same, existing match host. All rule requests and
## reveal decisions remain in the base table and MatchSession.

signal source_sha_played(sequence: int, actor: int)
signal source_shan_played(sequence: int, actor: int)
signal source_wine_played(sequence: int, actor: int)
signal source_hit_played(sequence: int, victim: int, first_lost_pip: int)
signal source_timed_hit_started(sequence: int, victim: int)
signal ordered_card_damage(event: Dictionary)
signal ordered_death(event: Dictionary)
signal source_hp_loss_played(seq: int, seat: int, pip: int)
signal source_shield_changed(seq: int, seat: int, next: int)
signal source_link_played(seq: int, seat: int, linked: bool)
signal ordered_defense_equip(event: Dictionary)
signal source_heal_played(sequence: int, recipient: int, first_gained_pip: int)
signal source_judge_presented(sequence: int, recipient: int, red: bool)
signal source_counter_played(sequence: int, recipient: int, ordinal: int, clip: StringName)
signal source_group_trick_played(sequence: int, card: StringName, duration: float)
signal source_shi_zhouyu_entry
signal source_zhenfeng_cue(action_id: int)
signal source_dynamic_skin_cue(cue: StringName, actor: int)
signal source_dynamic_skin_canceled(actor: int)
const SkinScreenShake := preload("res://presentation/original_pc/table/skin_screen_shake.gd")
const DYNAMIC_SPECIAL_SPELLS := [1350, 1351, 1352, 1396, 1397, 1398, 1399, 1440, 1441, 1442]
var _skin_screen_shake := SkinScreenShake.new()
# Y-down. getSeatOrders() excludes self: use the native self fallback, then GameTableLayout slots 2–8.
const DYNAMIC_ATTACK_EIGHT := [Vector2(-140, -150), Vector2(-180, 0), Vector2(0, 120),
	Vector2(0, 120), Vector2(0, 120), Vector2(0, 120), Vector2(0, 120), Vector2(150, 0)]
const DYNAMIC_ATTACK_CARDS := [&"sha", &"juedou", &"nanman", &"wanjian", &"fenbingnuozhan", &"jianruyufa"]
signal country_fierce_intro_finished
signal local_hand_pick(card:Dictionary, speaker:Dictionary)

const BattleCues := preload("res://presentation/public_battle_cues.gd")
const HongYanCorner := preload("res://presentation/original_pc/hand/hongyan_corner.gd")
const InteractionClip := preload("res://presentation/original_pc/table/interaction_clip.gd")
# kaizhan1/2/3.CSB FrameEvent("End"); the imported scenes keep the terminal sample.
const OPENING_END_TICKS := [60, 93, 110]
# Native LAYER_TOP (99) sits above LAYER_DRAG_CARD (90). Keep local modal UI above the battle.
const OPENING_BATTLE_Z := 5
const SourceSeat := preload("res://presentation/original_pc/table/seat.gd")
const CountryAction := preload("res://presentation/original_pc/country/country_actions.gd")
const CountryArt := preload("res://presentation/original_pc/country/country_art.gd")
const ActionCaption := preload("res://presentation/original_pc/table/action_caption.gd")
const GiftSelection := preload("res://presentation/original_pc/table/gift_selection.gd")
const SkillInput := preload("res://presentation/original_pc/table/native_skill_input.gd")
const DONGJIAO_BACK := "pc_dongjiao_back"
const GiftHelp := preload("res://presentation/original_pc/table/skill_help_band.gd")
const SelfTimeBar := preload("res://presentation/original_pc/hud/self_timebar.gd")
const ARMY_SEAT_DIGITS := "original_pc/army_draft/playerpos_0.png"
const YuanshouOperation := preload("res://presentation/original_pc/table/yuanshou_operation.gd")
const OpeningHandStrip := preload("res://presentation/original_pc/hud/opening_hand_strip.gd")
const CountryMarks := preload("res://presentation/original_pc/country/country_marks.gd")
const CountryPindian := preload("res://presentation/original_pc/country/country_pindian.gd")
const CountryFieldMove := preload("res://presentation/original_pc/country/country_field_move.gd")
const Fierce := preload("res://presentation/original_pc/country/country_fierce.gd")
const SeatRank := preload("res://presentation/original_pc/table/seat_rank.gd")
const DragPlay := preload("res://presentation/original_pc/hand/drag_play.gd")
# These ordinary Army8 prints inherit a zero manual-target minimum.
# UIDragCardLayer L540–545 uses the play card's spell, not its eventual recipients.
const ORDINARY_DRAG_USE_PRINTS := ["jiu", "wuzhong", "shandian", "wugu", "nanman", "wanjian", "taoyuan"]
const SEAT := preload("res://presentation/original_pc/table/seat.tscn")
const Geometry := preload("res://presentation/original_pc/live/identity_seat_layout.gd")
# TableInfo L28–34 and L575–582: colored role glyphs, neutral counts and two objective lines.
const ROLE_COLORS := {"zhu": "#ec702d", "zhong": "#ffe84d", "fan": "#9be376", "nei": "#a790f4"}
const TABLE_GOALS := {
	"zhu": "推测场上身份\n击败反贼内奸",
	"zhong": "保护主公\n找出反贼内奸",
	"fan": "找出反贼队友\n全力击败主公",
	"nei": "找出反贼忠臣\n最后击败主公",
}
const ROLE_INK := Color("#ceb58e")
const GOAL_INK := Color("#d7c09c")
const ROLE_OUTLINE := Color("#302925")
# FrameOrigin starts at +9; keep the hand-count rail clear of the frame.
const SELF_COUNT_INSET := 7.0
const Row := preload("res://presentation/original_pc/hand/hand_row.gd")
const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const DrawMotion := preload("res://presentation/original_pc/hand/draw_motion.gd")
const Action := preload("res://presentation/original_pc/hand/decision_button.gd")
const SHA := preload("res://presentation/original_pc/sha/sha_effect.tscn")
const SHAN := preload("res://presentation/original_pc/sha/shan_effect.tscn")
const WINE := "res://assets/local/original_pc/wine/wine_effect.tscn"
const WINE_HIT := "res://presentation/original_pc/hit/wine_strike.gd"
const STRIKE := preload("res://presentation/original_pc/hit/strike.tscn")
const RECOVER := preload("res://presentation/original_pc/hit/recover_center.tscn")
const SanJunSwitch := preload("res://presentation/original_pc/table/yuanshou_switch.gd")
const PlayedStack := preload("res://presentation/original_pc/table/played_stack.gd")
const ResponseEvents := preload("res://presentation/original_pc/response/response_events.gd")
const JudgePanel := preload("res://presentation/original_pc/response/judge_panel.gd")
const COUNTER_FX := "res://presentation/original_pc/response/counter.tscn"
const Count := preload("res://presentation/original_pc/hud/hand_count.gd")
const Skill := preload("res://presentation/original_pc/hud/skill_button.gd")
const SkillLanes := preload("res://presentation/original_pc/hud/skill_lanes.gd")
const Phase := preload("res://presentation/original_pc/hud/phase_badge.gd")
const BoardArt := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const DeckEntry := preload("res://presentation/original_pc/hud/deck_entry.gd")
const BoardDeck := preload("res://presentation/original_pc/hud/board_deck.gd")
const BoardHistory := preload("res://presentation/original_pc/hud/board_history.gd")
const SimaCutin := preload("res://presentation/original_pc/tricks/zhaoxiong_effect.gd")
const GroupTrick := preload("res://presentation/original_pc/tricks/group_trick_effect.gd")
const GroupTrickHit := preload("res://presentation/original_pc/tricks/group_trick_hit.gd")
const HARVEST_PANEL := "res://presentation/original_pc/tricks/harvest_panel.gd"
const ZONE_PICKER := "res://presentation/original_pc/tricks/zone_picker.gd"
const SNATCH_EFFECT := "res://presentation/original_pc/tricks/snatch_effect.gd"
const FIRE_HIT := "res://assets/local/original_pc/fire_attack/fire_hit.tscn"
const TARGET_RAYS := "res://presentation/original_pc/tricks/target_rays.gd"
const EquipTrigger := preload("res://presentation/original_pc/equipment/trigger.gd")
const COMMITTED_ATTACK_RAYS := "res://presentation/original_pc/tricks/committed_attack_rays.gd"
const DELAY_PANEL := "res://presentation/original_pc/tricks/delay_judge_panel.gd"
const JUDGE_SEAL := "res://presentation/original_pc/tricks/indulgence_seal.gd"
const WORDS := {
	"Action_end": &"game_btn_txt_over", "Action_redraw": &"game_btn_txt_change",
	"ClearSelection": &"game_btn_txt_cancel", "RecastAction": &"game_btn_txt_recast",
}
const TOOL_MIN_PX := 34.0
const DETAIL_MIN_PX := 22.0
const PROMPT_PAD_PX := 3.0
const MATCH_ACTIONS_MIN_PX := 44.0

var _scroll: ScrollContainer
var _row: Row
var _card_drag: DragPlay
var _drag_owns_left := false
var _drag_drop_card := -1
var _drag_drop_face := Rect2()
var _flow: HFlowContainer
var _gift := GiftSelection.new()
var _skill_input := SkillInput.new()
var _play_plans := {}
var _gift_help: GiftHelp
var _self_timebar: SelfTimeBar
var _opening_hand_strip: OpeningHandStrip
var _sifeng_dialog: SiFengDialog
var _desc_token := 0
var _desc_consumed := -1
var _desc_request := -1
var _sha_layer: Control
var _skin_attack_world: Control
var _last_reflow_scale := Vector2.ZERO
var _zhou_fx: ShiZhouFx
var _action_bounds := Rect2()
var _action_scale := Vector2.ONE
var _flow_queued := false
var _yuanshou_switch: SanJunSwitch
var _yuanshou_footer := Rect2()
var _yuanshou_operation: YuanshouOperation
var _army_seat_numbers: Dictionary[int, TextureRect] = {}
var _army_seat_digits: Texture2D
signal yuanshou_focus_requested(seat: int)
var _viewport_reflow_queued := false
var _sha_nodes: Dictionary[int, Node2D] = {}
var _shan_nodes: Dictionary[int, Node2D] = {}
var _wine_nodes: Dictionary[int, Node2D] = {}
var _wine_hits: Dictionary[int, Node2D] = {}
var _hit_nodes: Dictionary[int, Node2D] = {}
const LifeBreak := preload("res://presentation/original_pc/hit/life_break.gd")
var _life_break_nodes: Dictionary[int, Node2D] = {}
var _heal_nodes: Dictionary[int, Node2D] = {}
var _zone_picker: Control
var _zone_invocation := Vector2i(-1, -1)
var _snatch_animation: Node2D
var _lightning_nodes: Dictionary[int, Node2D] = {}
var _thunder_nodes: Dictionary[int, Node2D] = {}
var _fire_sha_nodes: Dictionary[int, Node2D] = {}
var _thunder_sha_nodes: Dictionary[int, Node2D] = {}
var _fire_nodes: Dictionary[int, Node2D] = {}
var _counter_nodes: Dictionary[int, Node2D] = {}
var _judge_panel: JudgePanel
var _delay_panel: Control
var _judgment_marks: Dictionary[int, Dictionary] = {}
var _draw_motion: DrawMotion
var _outgoing_hand_faces: Dictionary = {}
var _draw_after_seq := -1
var _played: PlayedStack
var _played_fit := 1.0
var _played_hand_starts := {}
var _actions_at: Array[int] = []
var _wei_compare: CountryPindian
var _wei_field: CountryFieldMove
var _wei_over_played := false
var _pc_count: Count
var _pc_phase: Phase
var _deck_entry: DeckEntry
var _board_deck: BoardDeck
var _board_history: BoardHistory
var _record_label: Label
var _sort_label: Label
var _deck_opener: Control
var _history_tail := -1
var _prompt_points := 21
var _compact_detail_gap := 0.0
var _group_trick: GroupTrick
var _sima_cutin:SimaCutin
var _wurong: GroupTrick
var _country_marks: CountryMarks
var _country_fierce: Fierce
var _fierce_arrival := false
var _harvest_panel: Control
var _target_rays: Node2D
var _attack_rays: Node2D
var _equip_trigger_fx: Node2D
var _ignored_card_use := -1
var _source_prompt_font: FontVariation
var _secondary_skill: Skill
var _standard_skills: Array[Skill] = []
var _native_skill_rail := false
var _packed_width := 0.0
var _secondary_available := false
var _opening: InteractionClip
var _opening_handled := false
var _result_waiting := false
var _result_generation := 0
var _waiting_impacts: Array[Dictionary] = []
var _death_paints: Dictionary[int, int] = {}
var _damage_hp_pending := {} # event seq -> signed HP paint; display only
var _depleted_paint_frame: Dictionary[int, int] = {}
var _shield_pending: Dictionary[int, Dictionary] = {}
var _chain_pending: Dictionary[int, Dictionary] = {}
var _chain_held_seats: Dictionary[int, bool] = {}
var _lightning_started_us := {} # already launched by its judgment, not by a card flight
var _impact_generation := 0
var _impact_drain_active := false
# Full-size star trail distance can exceed the optional AI speed limit.
const PUBLIC_EFFECT_MAX_WAIT_MS := 1250
var _seat_rank_handled := false
var _red_hold: Timer
var _red_targets: Array[int] = []
var _red_material := -1
var _red_sequence := -1
var _source_use_seat := -1
static var _tiny_response_font: SystemFont


func assemble(seat_capacity := 4) -> void:
	# Fill the native scene's unpainted slots before it enters the tree.
	# Four names are present for stable controller paths; apply_view hides unoccupied seats.
	assert(not is_inside_tree())
	for i in range(maxi(4,seat_capacity)):
		var name_at := "Seat_%d" % i
		var seat := SEAT.instantiate() as SourceSeat
		seat.dynamic_skin_cue.connect(source_dynamic_skin_cue.emit.bind(i))
		seat.dynamic_skin_shake.connect(_shake_for_dynamic_skin)
		seat.dynamic_skin_canceled.connect(source_dynamic_skin_canceled.emit.bind(i))
		seat.name = name_at
		seat.is_local_seat = i == 0
		if i < 4:
			_replace(get_node(name_at), seat)
		else:
			add_child(seat)
			move_child(seat, get_node("Seat_3").get_index() + i - 3)
			seat.hide()
	var caption := Skill.new()
	caption.name = "SkillCaption"
	_replace($SkillArea/SkillCaption, caption)
	_secondary_skill = Skill.new()
	_secondary_skill.name = "SecondarySkillCaption"
	_secondary_skill.hide()
	$SkillArea.add_child(_secondary_skill)
	_pc_count = Count.new()
	_pc_count.name = "SourceHandCount"
	add_child(_pc_count)
	move_child(_pc_count, $Prompt.get_index())
	_pc_phase = Phase.new()
	_pc_phase.name = "SourcePhase"
	add_child(_pc_phase)
	move_child(_pc_phase, $Prompt.get_index())
	_deck_entry = DeckEntry.new()
	_deck_entry.name = "DeckView"
	_replace($DeckView, _deck_entry)
	_board_deck = BoardDeck.new()
	_board_deck.name = "DeckCounter"
	_board_deck.hide()
	_replace($DeckCounter, _board_deck)
	_board_deck.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_board_history = BoardHistory.new()
	_board_history.name = "HistoryPopup"
	_board_history.hide()
	_replace($HistoryPopup, _board_history)
	$MatchHistory.texture_normal = BoardArt.texture(&"record_entry")
	$MatchHistory.tooltip_text = "对局记录"
	$MatchHistory.accessibility_name = "对局记录"
	_record_label = BoardArt.caption("记录", 24, Color("#f9d783"))
	U.fit(_record_label, $MatchHistory)
	$SortHand.texture_normal=BoardArt.texture(&"record_entry")
	_sort_label = BoardArt.caption("牌序",24,Color("#f9d783"))
	U.fit(_sort_label,$SortHand)
	for label:Label in [_sort_label,_record_label]:
		var font:=FontVariation.new()
		font.base_font=BoardArt.FONT
		label.add_theme_font_override(&"font",font)
		label.add_theme_color_override(&"font_outline_color",Color("#2d2317"))
	_source_prompt_font = FontVariation.new()
	_source_prompt_font.base_font = BoardArt.FONT
	_source_prompt_font.spacing_glyph = -3 # OperateTip RichLabel charSpace at the original reference.
	_prompt_art($Prompt, _source_prompt_font)
	_prompt_art($Detail, BoardArt.FONT)
	$Prompt.clip_text = true
	$Prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	$Prompt.add_theme_constant_override(&"line_spacing", 0)
	$Prompt.max_lines_visible = 2
	_played = PlayedStack.new()
	_played.name = "PlayedCards"
	_replace($PlayedCards, _played)
	_scroll = ScrollContainer.new()
	_scroll.name = "HandStrip"
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.mouse_force_pass_scroll_events = false
	_replace($HandStrip, _scroll)
	_row = Row.new()
	_row.name = "Cards"
	_scroll.add_child(_row)
	_flow = HFlowContainer.new()
	_flow.name = "MatchControls"
	_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	_flow.mouse_filter = MOUSE_FILTER_IGNORE
	_flow.add_theme_constant_override("h_separation", 13)
	_flow.add_theme_constant_override("v_separation", 7)
	_replace($MatchControls, _flow)


func settlement_motion_pending() -> bool:
	return is_instance_valid(_played) and not _played_obscured() and _played.settlement_motion_pending()


func _redraw_battle_style() -> void:
	for tile: Tile in _hand_tiles().get_children():
		tile.queue_redraw()


func _ready() -> void:
	Prefs.live().battle_style_changed.connect(_redraw_battle_style)
	_sorted = Prefs.live().auto_sort
	Prefs.live().battle_sort_changed.connect(_sync_sort_preference)
	_flow.minimum_size_changed.connect(_queue_actions)
	resized.connect(_place_wuyi_hand)
	Prefs.live().motion_changed.connect(_set_source_motion)
	Prefs.live().skin_attack_shake_changed.connect(_sync_dynamic_skin_shake)
	Prefs.live().skin_changed.connect(_on_dynamic_selection)
	_set_source_motion()
	super._ready()
	for i in _layout_seats.size():
		_layout_seats[i].portrait_requested.connect(_on_portrait.bind(i))
		_layout_seats[i].library_requested.connect(_on_card_library.bind(i))
	_self_timebar = SelfTimeBar.new()
	add_child(_self_timebar)
	move_child(_self_timebar, _prompt.get_index())
	_secondary_skill.pressed.connect(func() -> void: _detail.text = _secondary_skill.tooltip_text)
	_red_hold = Timer.new()
	_red_hold.name = "PublicTargetHold"
	_red_hold.one_shot = true
	_red_hold.timeout.connect(_sync_seat_status_effects)
	add_child(_red_hold)
	if _pc_history_blocker == null:
		_mount_pc_history()
	_board_deck.dismiss_requested.connect(_handle_deck_dismiss)
	_board_deck.visibility_changed.connect(_sync_pc_menu_input)
	_board_history.filter_changed.connect(_refilter_history)
	_board_history.install_close()
	var dim := U.box(BoardArt.DIM, Color.TRANSPARENT, 0, 0)
	_pc_history_blocker.flat = false
	for state in [&"normal", &"hover", &"pressed"]:
		_pc_history_blocker.add_theme_stylebox_override(state, dim)
	for i in _layout_seats.size():
		_layout_seats[i].equipment.material_picked.connect(func(id: int) -> void:
			if i == _local_seat(): _pick_card(id))
		_layout_seats[i].hao_tip_requested.connect(func(bank: Vector2i) -> void:
			if i == _local_seat(): _show_hao_tip(bank))
	_sha_layer = Control.new()
	_sha_layer.name = "SourceShaLayer"
	_sha_layer.mouse_filter = MOUSE_FILTER_IGNORE
	_sha_layer.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	U.fit(_sha_layer, self)
	move_child(_sha_layer, $Prompt.get_index())
	_zhou_fx = ShiZhouFx.new()
	_zhou_fx.name = "OriginalPCShiZhouYuFx"
	_sha_layer.add_child(_zhou_fx)
	_zhou_fx.entry_started.connect(source_shi_zhouyu_entry.emit)
	_weiyan_fx = WeiYanFx.new()
	_weiyan_fx.name = "OriginalPCShiWeiYanFx"
	_sha_layer.add_child(_weiyan_fx)
	_taishici_fx = TaiShiCiFx.new()
	_taishici_fx.name = "OriginalPCShiTaiShiCiFx"
	_sha_layer.add_child(_taishici_fx)
	_taishici_fx.skin_cue_started.connect(source_zhenfeng_cue.emit)
	_seat_spine = SeatSpineCues.new()
	_seat_spine.name = "OriginalPCSeatSpineCues"
	_sha_layer.add_child(_seat_spine)
	_wuyi_card_fx = WuyiCardFx.new()
	_wuyi_card_fx.name = "OriginalPCWuYiCardFx"
	_wuyi_card_fx.layout(size)
	_sha_layer.add_child(_wuyi_card_fx)
	_tempest_fx = TempestFx.new()
	_tempest_fx.name = "OriginalPCShenMaChaoFx"
	add_child(_tempest_fx)
	_tempest_fx.tingwei_art_changed.connect(_set_tingwei_link_art)
	_skin_attack_world = Control.new()
	_skin_attack_world.name = "NativeSkinAttackWorld"
	_skin_attack_world.mouse_filter = MOUSE_FILTER_IGNORE
	_skin_attack_world.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	# Source GameTableController: type-3 GongJi clips at z999, above
	# hand, prompt, moving/played cards and ordinary animEffect, below external dialogs.
	_skin_attack_world.z_index = 3 # z2 flying cards, z4+ table popups.
	U.fit(_skin_attack_world, self)
	for seat: SourceSeat in _layout_seats:
		seat.attack_world = _skin_attack_world
	_help.visibility_changed.connect(func() -> void:
		_check_card_drag()
		if _help.visible:
			_clear_equip_triggers()
			_zhou_fx.stop()
			_weiyan_fx.stop()
			_taishici_fx.stop()
			_seat_spine.stop()
			_wuyi_card_fx.stop()
			_tempest_fx.stop()
			_stop_opening()
			_stop_rank_entries()
		_sync_seat_status_effects()
		if _help.visible and _wurong!=null:_wurong.stop()
		if _help.visible and _sima_cutin!=null:_sima_cutin.stop()
		if _help.visible and _group_trick != null:
			_group_trick.stop()
		if _help.visible and _target_rays != null:
			_target_rays.stop()
		if _help.visible and _attack_rays != null:
			_attack_rays.stop()
		if _help.visible:
			if _snatch_animation != null:
				_snatch_animation.stop()
			for effect in _lightning_nodes.values():
				effect.stop_and_hide()
			for effect in _fire_nodes.values():
				effect.stop_and_hide()
			for effect in _thunder_nodes.values():
				effect.stop_and_hide()
			for pool in [_fire_sha_nodes, _thunder_sha_nodes]:
				for effect in pool.values():
					effect.stop_and_hide()
			for seat: SourceSeat in _layout_seats:
				seat.stop_link_feedback()
		_sync_harvest()
		_sync_zone_picker()
		_sync_collateral_tips()
		_refresh_delay_motion()
		_queue_actions())
	_menu.visibility_changed.connect(func() -> void:
		_check_card_drag()
		if _menu.visible:
			_stop_rank_entries()
		_sync_harvest()
		_sync_zone_picker()
		_sync_collateral_tips()
		_refresh_delay_motion()
		_queue_actions())
	get_window().size_changed.connect(_queue_viewport_reflow)
	set_notify_transform(true)


func _prompt_art(label: Label, face: Font) -> void:
	label.add_theme_font_override(&"font", face)
	label.add_theme_color_override(&"font_color", BoardArt.INK)
	label.add_theme_color_override(&"font_outline_color", BoardArt.OUTLINE)


func _replace(old: Node, next: Node) -> void:
	var index := old.get_index()
	var parent := old.get_parent()
	parent.remove_child(old)
	old.free()
	parent.add_child(next)
	parent.move_child(next, index)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_cancel_card_drag()
		_drag_owns_left = false
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_node_ready():
		var unit := get_global_transform().get_scale()
		# A skin shake only translates the whole scene. Reflow on resize/scale,
		# not on each shake step (reflow also clears layout-owned animations).
		if not _last_reflow_scale.is_equal_approx(unit):
			_last_reflow_scale = unit
			_queue_viewport_reflow()


func _queue_viewport_reflow() -> void:
	_cancel_card_drag()
	if not _viewport_reflow_queued:
		_viewport_reflow_queued = true
		_finish_viewport_reflow.call_deferred()


func _finish_viewport_reflow() -> void:
	_viewport_reflow_queued = false
	if is_inside_tree():
		_reflow()


func _reflow() -> void:
	super._reflow()
	if size.x < 1.0 or size.y < 1.0:
		return
	if _trusteeship != null:
		_trusteeship.arrange(size)
	_place_opening()
	_sync_army_seat_numbers(_view)
	_clear_equip_triggers()
	if _draw_motion != null:
		_draw_motion.stop()
	if _snatch_animation != null:
		_snatch_animation.stop()
	# The selected-card z offset is only for other cards in the same row.
	# Existing overlays remain above it without changing input order.
	for popup in [_help, _menu]:
		if is_instance_valid(popup):popup.z_index = 4
	for popup in [_deck, _history_panel, _pc_history_blocker]:
		if is_instance_valid(popup):popup.z_index = 9
	if original_pc_menu != null:
		original_pc_menu.z_index = 8
	if original_pc_result != null:
		_result.z_index = 12
	if _board_history.visible:
		_board_history.arrange(size, _screen_unit())
	if _board_deck.visible:
		_board_deck.arrange(size, _screen_unit())
	var unit := _screen_unit()
	_place_pc_deck_button()
	if _yuanshou_switch != null:
		_yuanshou_switch.arrange(size, _yuanshou_unit())
	if _yuanshou_operation != null:
		_yuanshou_operation.arrange(size, _yuanshou_unit())
	var compact := size.x / size.y < compact_aspect
	_prompt_points = maxi(roundi(26.0 * minf(size.y / 860.0, 1.0)), ceili(14.0 / unit))
	_detail.add_theme_font_size_override(&"font_size", maxi(18 if compact else 20, ceili(15.0 / unit)))
	if size.x / size.y >= compact_aspect:
		_compact_detail_gap = 0.0
		_place_record_caption()
		_place_self_hud()
		_position_actions()
		return
	var pad := minf(size.x * edge_inset_ratio, 12.0 / unit)
	var control_w := maxf($SortHand.size.x, TOOL_MIN_PX / unit)
	var control_h := maxf($SortHand.size.y, TOOL_MIN_PX / unit)
	var gap := 4.0 / unit
	var hand_top := _scroll.position.y
	var at := Vector2(pad, hand_top - control_h - gap)
	place_rect($SortHand, Rect2(at, Vector2(control_w, control_h)))
	place_rect($MatchHistory, Rect2(at + Vector2(control_w + gap, 0.0), Vector2(control_w, control_h)))
	_place_record_caption()
	_compact_detail_gap = gap
	var line_h := maxf(_detail.size.y, DETAIL_MIN_PX / unit)
	place_rect(_detail, Rect2(pad, at.y - line_h - gap, size.x - 2.0 * pad, line_h))
	place_rect(_response_band, _detail.get_rect())
	# Move an expanding action stack above the response text and utility row.
	_action_bounds.position.y = at.y - gap - _action_bounds.size.y
	_position_actions()
	_place_self_hud()


func _arrange_history(_bounds: Rect2) -> void:
	pass # The board record scales to real pixels, not the Liuli side popup.


func _place_record_caption() -> void:
	for entry:TextureButton in [$MatchHistory,$SortHand]:
		var label:=_record_label if entry==$MatchHistory else _sort_label
		var is_auto:=entry==$SortHand and _sorted
		var box:=BoardArt.texture(&"record_entry").get_size()
		var fit:=minf(entry.size.x/box.x,entry.size.y/box.y)
		var points:=maxi(1,roundi((22.0 if is_auto else 24.0)*fit))
		label.add_theme_font_size_override(&"font_size",points)
		(label.get_theme_font(&"font") as FontVariation).spacing_glyph=roundi(-6.0*fit)
		label.add_theme_constant_override(&"outline_size",maxi(1,roundi(3.0*fit)))
		label.add_theme_color_override(&"font_color",Color("#eaeaea") if is_auto else Color("#f9d783"))
		label.add_theme_color_override(&"font_outline_color",Color("#292929") if is_auto else Color("#2d2317"))
		if entry==$SortHand:label.text="自动排\n序中..." if is_auto else "牌序"

func _toggle_sort()->void:
	if _view.is_empty():return
	Prefs.live().choose_auto_sort(not _sorted)


func _sync_sort_preference() -> void:
	var wanted: bool = Prefs.live().auto_sort
	if _sorted == wanted: return
	_sorted = wanted
	if not is_inside_tree() or _view.is_empty():return
	$SortHand.tooltip_text="取消自动牌序" if _sorted else "按牌序排列手牌"
	_place_record_caption()
	_refresh_interaction()


func _sync_role_counts(mode: String) -> void:
	var roles := Army.roles(mode) if Army.MODES.has(mode) else C.ROLES
	var composition := PackedStringArray()
	for role: String in ROLE_COLORS:
		composition.append("[color=%s]%s[/color]×%d" % [
			ROLE_COLORS[role], String(C.ROLE_LABEL[role]).left(1), roles.count(role),
		])
	$RoleCounts.text = " ".join(composition)


func _identity_goal(role: String, fallback := "") -> String:
	return TABLE_GOALS.get(role, fallback)


func _place_pc_deck_button() -> void:
	if not is_node_ready() or size.x < 1.0:
		return
	var unit := _screen_unit()
	var hit: Rect2 = original_pc_menu.corner_hit_bounds() if original_pc_menu != null else Rect2(size.x-70,0,70,70)
	var compact := size.x * unit < 500.0
	var art := maxf(clampf(size.y / 1000.0, 0.58, 0.79), 39.0 / (DeckEntry.ART_SIZE.y * unit))
	if compact:
		art = 44.0 / (DeckEntry.ART_SIZE.y * unit)
	var width := maxf(44.0 / unit, DeckEntry.ART_SIZE.x * art)
	var top := 5.0 / unit if compact else maxf(26.0, 23.0 / unit)
	var gap := maxf(8.0, 6.0 / unit)
	var x := hit.position.x - width - gap
	_deck_entry.arrange(Rect2(x, top, width, maxf(44.0 / unit, DeckEntry.ART_SIZE.y * art)), art)
	if compact:
		var gutter := minf(43.0 / unit, size.x * 0.23)
		_round_clock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_round_clock.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_round_clock.clip_text = true
		_round_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_round_clock.add_theme_font_size_override(&"font_size", ceili(11.0 / unit))
		place_rect(_round_clock, Rect2(gutter, top, maxf(1.0, x - gutter - gap), 26.0 / unit))
		# Scale the existing ribbon and its matching help hit box as a unit.
		# The art's source dimensions preserve the original question badge.
		var ribbon_unit := maxf(0.6, 23.0 / (43.0 * unit))
		place_rect($RoleRibbon, Rect2(Vector2.ZERO, Vector2(416, 68) * ribbon_unit))
		place_rect($MatchHelp, Rect2(Vector2(3, 14) * ribbon_unit, Vector2(49, 49) * ribbon_unit))
	else:
		_round_clock.autowrap_mode = TextServer.AUTOWRAP_OFF
		_round_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var right := hit.position.x - gap
		place_rect(_round_clock, Rect2(right - 190.0, 7.0, 190.0, 24.0))
		place_rect($RoleRibbon, Rect2(0, 0, 416, 68))
		place_rect($MatchHelp, Rect2(3, 14, 49, 49))
	var roles := $RoleCounts as RichTextLabel
	var goal := $Goal as Label
	roles.add_theme_color_override(&"default_color", ROLE_INK)
	roles.add_theme_color_override(&"font_outline_color", ROLE_OUTLINE)
	goal.add_theme_color_override(&"font_color", GOAL_INK)
	goal.add_theme_color_override(&"font_outline_color", ROLE_OUTLINE)
	goal.add_theme_constant_override(&"line_spacing", -2)
	goal.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	goal.clip_text = compact
	if compact:
		var left: float = $MatchHelp.get_rect().end.x + 4.0 / unit
		var caption_width := maxf(1.0, size.x - left - 6.0 / unit)
		var points := ceili(10.0 / unit)
		roles.add_theme_font_size_override(&"normal_font_size", points)
		goal.add_theme_font_size_override(&"font_size", points)
		roles.add_theme_constant_override(&"outline_size", ceili(1.0 / unit))
		goal.add_theme_constant_override(&"outline_size", ceili(1.0 / unit))
		place_rect(roles, Rect2(left, 29.0 / unit, caption_width, 16.0 / unit))
		place_rect(goal, Rect2(left, 47.0 / unit, caption_width, 25.0 / unit))
	else:
		# UITableInfo L42–62: the two captions share the 49.1-unit left anchor.
		roles.add_theme_font_size_override(&"normal_font_size", 24)
		goal.add_theme_font_size_override(&"font_size", 24)
		roles.add_theme_constant_override(&"outline_size", 2)
		goal.add_theme_constant_override(&"outline_size", 3)
		place_rect(roles, Rect2(49.1, 8, 254, 29))
		place_rect(goal, Rect2(49.1, 53, 205, 54))
	goal.show()
	_sync_fierce_caption()


func _place_seats(own: Rect2, pad: float, gap: float, _top: float, _side_top: float,
		_scale_hint: float, compact: bool) -> float:
	var design := SourceSeat.Paper.DESIGN_SIZE
	var pivot := SourceSeat.PC_PIVOT
	var view := Rect2(Vector2.ZERO, size)
	var face_scale := minf(own.size.y / design.y, own.size.x / design.x)
	# SanJunController:694–716 lays out both parties once; the footer is
	# only a HUD anchor there, not an independently sized portrait.
	var sanjun: bool = _view.has("owned_seats") and _view.get("mode_id") == C.Events.YUANSHOU_MODE
	# Remote positions keep the source's cyclic [2,5,8] topology.
	var min_frame := 89.0 / design.x / _screen_unit()
	var remote := maxf(min_frame, face_scale if _seat_total == 2 else face_scale * 1.19)
	remote = minf(remote, minf((size.x - 2.0 * pad - gap * 2.0) / (3.0 * design.x), size.y * 0.28 / design.y))
	var side_safe := maxf($DeckView.get_rect().end.y + gap, $MatchHelp.get_rect().end.y + gap)
	if original_pc_menu != null:
		side_safe = maxf(side_safe, original_pc_menu.corner_hit_bounds().end.y + gap)
	var centers := Geometry.fit_remote(view, design, pivot, remote, maxf(8.0, gap * 0.9), side_safe)
	if _seat_total == 2:
		centers = PackedVector2Array([Vector2(size.x * 0.5, maxf(pivot.y * remote + gap, centers[1].y))])
	elif _seat_total == 6:
		var margin := maxf(8.0, gap * 0.65)
		var maximum := (size.x - 7.0 * margin) / (5.0 * design.x)
		remote = minf(remote, maximum)
		centers = Geometry.fit_six_seats(view, design, pivot, remote, margin, side_safe)
	elif _seat_total==8 or Army.MODES.has(_view.get("mode_id", military_preview_mode)):
		# The eight-portrait geometry is shared with local Brawl; mode/rules remain independent.
		var margin := maxf(8.0, gap * 0.64)
		var slots := _seat_total - 1
		var maximum := (size.x - 2.0 * margin - (slots - 1) * margin * 0.65) / (slots * design.x)
		remote = minf(remote, maximum)
		var left_hud: Rect2 = $MatchHelp.get_rect().merge($RoleCounts.get_rect()).merge($Goal.get_rect())
		var right_hud: Rect2 = (original_pc_menu.corner_hit_bounds() if original_pc_menu != null
			else Rect2(size.x-70,0,70,70)).merge($DeckView.get_rect())
		centers = Geometry.fit_military(view, design, pivot, remote, margin, side_safe, _seat_total, left_hud, right_hud)
	elif compact:
		# Keep all three targets usable and ordered right/centre/left on
		# a narrow canvas; move only enough to clear the existing HUD.
		var tight := size.x * _screen_unit() < 320.0
		if tight:
			# Three narrow targets plus a real public-card strip: reserve the
			# strip instead of clipping the flying card behind the prompt.
			remote = minf(remote, 52.0 / (_screen_unit() * design.y))
		for i in range(3):
			centers[i].x = lerpf(size.x - pad - design.x * remote * 0.5,
				pad + design.x * remote * 0.5, i * 0.5)
			if tight:
				# The left clock and goal need their previous gutter. The
				# other seats fit just below their live top HUD.
				var required := (72.0 if i == 2 else 62.0) / _screen_unit()
				centers[i].y = maxf(required, side_safe) + pivot.y * remote
			else:
				centers[i].y = maxf(centers[i].y, side_safe + pivot.y * remote)
	var foot := own.end
	var own_scale := remote
	if compact:
		if sanjun:
			own_scale = minf(maxf(face_scale, 50.0 / (_screen_unit() * design.x)), size.x * 0.31 / design.x)
		foot.y -= Count.DESIGN.y * _count_unit(own_scale)
	elif sanjun:
		own_scale = face_scale
	if sanjun:
		_yuanshou_footer = Rect2(foot - design * own_scale, design * own_scale)
	else:
		# The local frame uses the same final fit as the peers, including narrow tables.
		_yuanshou_footer = Rect2()
		_place_seat(0, foot - design * own_scale, own_scale)
	var bottom := 0.0
	if sanjun:
		# Config.SAN_JUN_THREE: two opposing triangles; keep the source
		# 220-unit spread and 115-unit commander/lower-wing offset.
		var u := _yuanshou_unit()
		var span := design * remote
		var lead := minf(220.0 * u, size.x * 0.185)
		var switch_clear := (SanJunSwitch.SIZE.x + 17.0) * u + span.x * 0.51
		var inside := maxf(switch_clear, 140.0 * u + (size.x - 1334.0 * u) * 0.25)
		var top_y := maxf(span.y * 0.5 + 6.0 * u, 104.0 * u)
		var low_y := size.y * 0.5 - 35.0 * u
		var command_y := minf(top_y + 115.0 * u, low_y + 10.0 * u)
		for seat in _seat_total:
			var wing := not C.Events.is_commander(seat)
			var x := inside + (lead if wing else 0.0)
			var y := command_y if not wing else (top_y if seat < 2 else low_y)
			var at := Vector2(x if seat % 2 == 0 else size.x - x, y) - pivot * remote
			_place_seat(seat, at, remote)
			bottom = maxf(bottom, at.y + span.y)
	else:
		for seat in range(1, _seat_total):
			var at := centers[seat - 1] - pivot * remote
			_place_seat(_seat_at_layout(seat), at, remote)
			bottom = maxf(bottom, at.y + design.y * remote)
	var origins := _seat_origins()
	if _zhou_fx != null:
		_zhou_fx.relayout(size, origins)
	if _weiyan_fx != null: _weiyan_fx.layout(size)
	if _taishici_fx != null: _taishici_fx.layout(size)
	if _seat_spine != null: _seat_spine.layout(origins)
	if _wuyi_card_fx != null: _wuyi_card_fx.layout(size)
	if _tempest_fx != null:
		_layout_tempest_fx()
	_played.set_seat_origins(origins)
	if _target_rays != null:
		_target_rays.relayout(origins, _ray_scale())
	if _attack_rays != null:
		_attack_rays.relayout(origins, _ray_scale())
	for pool in [_sha_nodes, _shan_nodes, _wine_nodes, _hit_nodes, _life_break_nodes, _heal_nodes, _counter_nodes, _lightning_nodes, _fire_nodes,
			_thunder_nodes, _fire_sha_nodes, _thunder_sha_nodes]:
		for seat: int in pool:
			_place_card_effect(pool[seat], seat)
	for target: int in _wine_hits:
		var cue: Node2D = _wine_hits[target]
		if cue.visible and origins.has(cue.source) and origins.has(target):
			cue.relayout(origins[int(cue.source)], origins[target], _ray_scale())
	return bottom


func _yuanshou_unit() -> float:
	return minf(size.x / 1334.0, size.y / 750.0)


func _seat_origins() -> Dictionary:
	var origins := {}
	for i in _seat_total:
		var seat := _layout_seats[i]
		origins[i] = seat.position + SourceSeat.PC_PIVOT * seat.scale
	return origins


func _layout_tempest_fx() -> void:
	var frames := {}
	var local_space := get_global_transform_with_canvas().affine_inverse()
	for i in _seat_total:
		var portrait_frame: Sprite2D = _layout_seats[i].paper._frame
		var transform := local_space * portrait_frame.get_global_transform_with_canvas()
		frames[i] = transform * portrait_frame.get_rect()
	_tempest_fx.layout(size, frames)


func _set_tingwei_link_art(target: int, visible_art: bool) -> void:
	if target >= 0 and target < _layout_seats.size():
		_layout_seats[target].use_tingwei_link_art(visible_art)


func _ray_scale() -> float:
	return minf(size.x / GroupTrick.DESIGN.x, size.y / GroupTrick.DESIGN.y)


func _place_seat(id: int, at: Vector2, unit: float) -> void:
	var seat := _layout_seats[id]
	place_rect(seat, Rect2(at, SourceSeat.Paper.DESIGN_SIZE))
	seat.scale = Vector2.ONE * unit


func _hand_height(reserve: Vector2, gap: float) -> float:
	var unit := _card_unit(reserve)
	return maxf(super._hand_height(reserve, gap), Row.HEIGHT * unit / Row.UNIT + 14.0)


func _arrange_hand(bounds: Rect2, reserve: Vector2, gap: float) -> void:
	_row.unit = _card_unit(reserve)
	var own := _layout_seats[_local_seat()]
	if _yuanshou_footer.has_area():
		place_rect(_scroll, YuanshouOperation.hand_rect(size, _yuanshou_unit(), bounds.size.y))
		_row.reflow()
		return
	var rail_left := own.position.x
	if size.x / size.y < compact_aspect:
		rail_left = _own_right() - maxf(_compact_rail_width(), _packed_width)
		bounds.size.x = minf(bounds.size.x, rail_left - gap - bounds.position.x)
	else:
		# The old right gutter was set by the removed Liuli skill area. Use
		# actual outer bounds of the original HUD and keep its slight inset.
		var inset := maxf(6.0, 4.0 / _screen_unit())
		var count_left := own.position.x - Count.DESIGN.x * _count_unit(own.scale.x) + SELF_COUNT_INSET * own.scale.x
		rail_left = minf(own.position.x - maxf(_skill_width(own.scale.x), _packed_width) - inset, count_left)
		bounds.size.x = rail_left - gap - bounds.position.x
	bounds.size.x = maxf(bounds.size.x, Tile.FACE.x * _row.unit + Row.PAD * 2.0)
	place_rect(_scroll, bounds)
	_row.reflow()


func _own_right() -> float:
	if _yuanshou_footer.has_area(): return _yuanshou_footer.end.x
	var own := _layout_seats[_local_seat()]
	return own.position.x + own.size.x * own.scale.x


func _compact_rail_width() -> float:
	var own := _layout_seats[_local_seat()]
	return maxf(68.0 / _screen_unit(), own.size.x * own.scale.x)


func _count_unit(face_scale: float) -> float:
	return maxf(face_scale, 0.36 / _screen_unit())


func _skill_width(face_scale: float) -> float:
	return maxf(112.0 * face_scale, 78.0 / _screen_unit())


func _layout_native_lanes(nodes: Array[Skill], right_edge: float, bottom: float, single_width: float, lie: Skill = null) -> float:
	var spans: Array[Vector2] = []
	var actions: Array[bool] = []
	for node: Skill in nodes:
		spans.append(node.source_size())
		actions.append(node.action_lane)
	var layout := SkillLanes.pack(spans, actions)
	var regular: Vector2 = layout.size
	var extent := regular
	var separate := Vector2.ZERO
	var rise := 0.0
	if lie != null:
		# SelfPlayView:902–922 removes 1351 from the passive grid. The
		# dedicated row has its own RIGHT_BOTTOM anchor at the rail foot.
		separate = lie.source_size()
		rise = maxf(separate.y - 5.0, 0.0)
		var battery := _zhan_charge.size * ZhanLieCharge.SOURCE_SCALE
		extent.x = maxf(regular.x, maxf(separate.x, ZhanLieCharge.ANCHOR_LEFT + battery.x))
		extent.y = maxf(regular.y + rise, maxf(separate.y, battery.y))
	# GamePlayerLogic:101–103,152–154 places the normal SelfPlayView at
	# scale 1. The dedicated 战烈 row and its peers share that design
	# scale, not the generic skill-rail fit (0.52 at 1334×750).
	var source_scale := 1.0 if lie != null else single_width / 150.0
	var factor := minf(source_scale, minf(size.x * 0.42 / maxf(1.0,extent.x),
			maxf(1.0,bottom - size.y * 0.12) / maxf(1.0,extent.y)))
	var scaled := extent * factor
	place_rect($SkillArea, Rect2(Vector2(right_edge, bottom) - scaled, scaled))
	for i in nodes.size():
		var box: Rect2 = layout.boxes[i]
		box.position += Vector2(extent.x - regular.x, extent.y - regular.y - rise)
		place_rect(nodes[i], Rect2(box.position * factor, box.size * factor))
	if lie != null:
		place_rect(lie, Rect2((extent - separate) * factor, separate * factor))
		_zhan_charge.scale = Vector2.ONE * factor * ZhanLieCharge.SOURCE_SCALE
		var foot: Vector2 = $SkillArea.position + Vector2(
			(extent.x - ZhanLieCharge.ANCHOR_LEFT) * factor, scaled.y)
		_zhan_charge.position = foot - _zhan_charge.size * _zhan_charge.scale
		_zhan_charge.show()
	return scaled.x


func _place_self_hud() -> void:
	if _layout_seats.is_empty() or size.y < 1.0:
		return
	var compact := size.x / size.y < compact_aspect
	var own := _layout_seats[_local_seat()]
	var unit := _screen_unit()
	var own_extent := own.size * own.scale
	var own_at := own.position
	if _yuanshou_footer.has_area():
		own_extent = _yuanshou_footer.size
		own_at = _yuanshou_footer.position
	var gap := maxf(6.0, 4.0 / unit)
	var scale_count := _count_unit(own.scale.x)
	var count_size := Count.DESIGN * scale_count
	var count_x := own_at.x - count_size.x + SELF_COUNT_INSET * own.scale.x
	if _yuanshou_footer.has_area(): count_x = _yuanshou_footer.end.x - count_size.x
	var count_y := own_at.y + own_extent.y - count_size.y - 2.0 * own.scale.y
	if compact:
		count_x = _own_right() - count_size.x
		count_y = own_at.y + own_extent.y
	place_rect(_pc_count, Rect2(roundf(count_x), roundf(count_y), Count.DESIGN.x, Count.DESIGN.y))
	_pc_count.scale = Vector2.ONE * scale_count
	var rail_width := _compact_rail_width() if compact else _skill_width(own.scale.x)
	var rail_right := _own_right() if compact else own_at.x - gap
	if _yuanshou_footer.has_area(): rail_right = _yuanshou_footer.end.x
	# The 835 gauge shares the portrait with the normal passive rail.
	# SelfPlayView:989–990 checks the character list even after 壮誓 is lost.
	var players: Array = _view.get("players", [])
	var hao_inset := 20.0 * own.scale.x if not compact and not players.is_empty() and players[_local_seat()].get("hao_rail", false) else 0.0
	rail_right -= hao_inset
	var skill_h := maxf(42.0 / unit, 55.0 * own.scale.x)
	var variant_count := _variants.get_child_count()
	if _native_skill_rail:
		_skill.hide() # Super can toggle the legacy single button when presenting card variants.
	_secondary_skill.visible = _secondary_available and variant_count == 0 and _skill.visible
	var ordinary: Array[Skill] = []
	var xiongzi: Array[Skill] = []
	var zhanlie: Skill
	var data: Dictionary = players[_local_seat()] if not players.is_empty() else {}
	var bindings: Array = data.get("native_skill_buttons", [])
	for i in _standard_skills.size():
		var button := _standard_skills[i]
		button.visible = not button.text.is_empty() and variant_count == 0
		if button.visible:
			if button.xiongzi_level >= 0: xiongzi.append(button)
			elif _native_skill_rail and data.get("alive", false) and i < bindings.size() and int(bindings[i].spell) == 1351:
				if _show_zhanlie_charge(data.get("zhanlie", {})): zhanlie = button
				else: ordinary.append(button)
			else: ordinary.append(button)
	if zhanlie == null and _zhan_charge != null:
		_zhan_charge.hide()
		if _zhan_tip != null: _zhan_tip.hide()
	if zhanlie == null and ordinary.is_empty() and xiongzi.is_empty() and variant_count == 0 and _skill.visible:
		ordinary.append(_skill as Skill)
		if _secondary_skill.visible: ordinary.append(_secondary_skill)
	var rail_bottom := own_at.y - gap * 0.5 if compact else count_y - gap
	var measured_width := 0.0
	var xiong_layout := {}
	var factor: float = own.scale.x
	var xiong_origin := Vector2.ZERO
	if not xiongzi.is_empty():
		var ids := xiongzi.map(func(btn: Skill) -> int: return int(btn.get_meta("xiongzi_spell")))
		xiong_layout = ShiZhouForms.rail(xiongzi[0].xiongzi_level, ids)
		if not xiong_layout.is_empty():
			var face: Rect2 = own.native_frame_rect()
			# SelfPlayView.lua:890–892,966 & 3090–3091: x is the plate's
			# left edge and y=35 (25 units above the plate foot). Inset the
			# whole stack only if the hand count would touch the lowest word.
			xiong_origin = own.position + Vector2(face.position.x, face.end.y - 25.0) * own.scale
			xiong_origin.y = minf(xiong_origin.y, _pc_count.position.y)
			rail_right = xiong_origin.x + float(xiong_layout.back.position.x) * factor - gap
		else:
			ordinary.append_array(xiongzi)
	if not ordinary.is_empty() or zhanlie != null:
		measured_width = _layout_native_lanes(ordinary, rail_right, rail_bottom, rail_width, zhanlie) + hao_inset
	else:
		# Material/variant choices are transient controls, not the hero's skill list.
		var rail_height := maxi(1,variant_count) * skill_h + maxi(0,variant_count-1) * gap * 0.5
		place_rect($SkillArea, Rect2(rail_right - rail_width, rail_bottom - rail_height, rail_width, rail_height))
		place_rect(_variants, Rect2(0, 0, rail_width, rail_height))
	if not xiong_layout.is_empty():
		if _xiongzi_back == null:
			_xiongzi_back = TextureRect.new()
			_xiongzi_back.name = "XiongZiBackground"
			_xiongzi_back.mouse_filter = MOUSE_FILTER_IGNORE
			_xiongzi_back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			$SkillArea.add_child(_xiongzi_back)
			$SkillArea.move_child(_xiongzi_back, 0)
		var origin: Vector2 = xiong_origin - $SkillArea.position
		var box: Rect2 = xiong_layout.back
		_xiongzi_back.texture = xiong_layout.texture
		place_rect(_xiongzi_back, Rect2(origin + box.position * factor, box.size * factor))
		_xiongzi_back.show()
		for button in xiongzi:
			box = xiong_layout.buttons[int(button.get_meta("xiongzi_spell"))]
			place_rect(button, Rect2(origin + box.position * factor, box.size * factor))
		measured_width += maxf(0.0, own_at.x - rail_right)
	elif _xiongzi_back != null:
		_xiongzi_back.hide()
	if absf(measured_width-_packed_width) > 0.25:
		_packed_width = measured_width
		_queue_viewport_reflow() # Reserve hand space on acquisition/loss, not only on window resize.
	var separation := floori(gap * 0.5)
	if _variants.get_theme_constant("separation") != separation:
		_variants.add_theme_constant_override("separation", separation)
	for button: Button in _variants.get_children():
		button.custom_minimum_size = Vector2(rail_width, skill_h)
	var sort_rect:Rect2=$SortHand.get_rect()
	var phase_size:=Phase.DESIGN*(sort_rect.size.x/BoardArt.texture(&"record_entry").get_width())
	var phase_at:=Vector2(maxf(0,sort_rect.get_center().x-phase_size.x*0.5),maxf(0,sort_rect.position.y-gap-phase_size.y))
	place_rect(_pc_phase, Rect2(phase_at, phase_size))


func _show_zhanlie_charge(data: Dictionary) -> bool:
	if _zhan_charge == null:
		_zhan_charge = ZhanLieCharge.new()
		add_child(_zhan_charge)
		_zhan_charge.tip_requested.connect(func(body: String) -> void:
			if _played_obscured() or _help.visible or _menu.visible or _deck.visible or _history_panel.visible \
					or (_zhen != null and _zhen.visible) or (_zhan_dialog != null and _zhan_dialog.visible): return
			if _zhan_tip == null:
				_zhan_tip = WeiYanHud.Tip.new()
				add_child(_zhan_tip)
				_zhan_tip.name = "SourceZhanLiePropTip"
			_zhan_tip.open_text(body, get_local_mouse_position(), size))
	return _zhan_charge.present(data)


func _card_unit(reserve: Vector2) -> float:
	return maxf(clampf(reserve.y / Tile.FACE.y, 0.63, 0.91), 56.0 / (Tile.FACE.x * _screen_unit()))


func _screen_unit() -> float:
	return maxf(0.01, (get_viewport().get_stretch_transform() * get_global_transform()).get_scale().abs().y)


func _hand_tiles() -> Control:
	return _row


func _hand_card_height() -> float:
	return Tile.FACE.y * _row.unit


func _hand_right_edge() -> float:
	return _scroll.position.x + minf(_row.get_combined_minimum_size().x, _scroll.size.x)


func _make_hand_tile(card: Dictionary) -> Button:
	return ZhanDialog.VirtualHand.new() if card.get("zhanlie_virtual", false) else Tile.new()


func _arrange_hand_tiles() -> void:
	_row.reflow()


func _yiji_reserve(decision: Dictionary) -> bool:
	return decision.get("kind") == "pc_hero_skill" and decision.get("effect") == "yiji" \
		and decision.has("pc_material_edit") and decision.has("materials")


func _sync_hand(shown: Array[Dictionary], options: Array, bright_preview: bool) -> void:
	if _draw_motion != null:
		_draw_motion.stop_local() # Sorting, selection or a new projection can move the real slots.
	var permitted: Array = [] if _autoplay or _view.replay or not _view.winner.is_empty() else options
	var page: Dictionary = {} if _view.replay or _autoplay else _view.decision.get("pc_hand_page", {})
	var page_tags := {}
	var source_tips := {}
	var playing_page := _kaigong_play_page(_view.decision) and not page.is_empty()
	if playing_page:
		shown = []
		for face: Dictionary in page.get("cards", []):
			shown.append(face)
			var source := int(face.get("page_source", -1))
			var text_at := ""
			if source == 100:
				text_at = "牌堆底"
			elif source >= 0 and source < _view.players.size():
				text_at = String(_view.players[source].get("nickname", ""))
				if text_at.is_empty(): text_at = "%d号位" % (source + 1)
			source_tips["Hand_%d" % int(face.id)] = text_at
	elif not page.is_empty():
		# A general pile can replace the row or append eligible materials.
		# Mark only the projected pile faces, not the true hand.
		if page.has("pile"):
			var page_cards: Array[Dictionary] = []
			if page.get("append", false): page_cards.append_array(shown)
			for face: Dictionary in _view.players[_local_seat()].get("general_piles", {}).get(page.pile, {}).get("faces", []):
				page_cards.append(face)
				page_tags["Hand_%d" % int(face.id)] = int(page.tag)
			shown = page_cards
		permitted = permitted.filter(func(o: Dictionary) -> bool: return o.action == page.get("action", ""))
	if _dao.active():
		var g: Array[int] = []
		for slot: String in Military.SLOTS:
			var gear: Dictionary = _view.players[_local_seat()].get(slot, {})
			if not gear.is_empty(): g.append(int(gear.id))
		shown = shown.filter(func(face: Dictionary) -> bool: return not int(face.id) in g)
		var ghost := _dao.virtual_face()
		if not ghost.is_empty():
			shown.append(ghost)
	var qing_judgment_material := {}
	if _qingdao.phase == QingDraft.Phase.OWN_CARD:
		var decision: Dictionary = _view.decision
		var player: Dictionary = _view.players[_local_seat()]
		# Controller:9319–9341 and 9484–9494 put authorized physical
		# equipment and judgment cards into the self hand presentation.
		var proxies: Array[Dictionary] = []
		for slot: String in Military.SLOTS:
			var face: Dictionary = player.get(slot, {})
			if not face.is_empty() and not _qingdao.own_card(decision, int(face.id), "equip").is_empty():
				proxies.append(face)
		for entry: Dictionary in player.get("judgment", []):
			var face: Dictionary = entry.get("card", {})
			if not face.is_empty() and not _qingdao.own_card(decision, int(face.id), "judge").is_empty():
				proxies.append(face)
				qing_judgment_material["Hand_%d" % int(face.id)] = true
		if not proxies.is_empty():
			shown = shown.duplicate()
			for face: Dictionary in proxies:
				if not shown.any(func(card: Dictionary) -> bool: return int(card.id) == int(face.id)):
					shown.append(face)
	var zhan_stage := ZhanDialog.stage(_view.decision)
	var zai_reply: bool = _view.decision.has("pc_zai_answer")
	if not _view.replay and not _autoplay and zhan_stage == "zhan_first":
		shown = shown.duplicate()
		shown.append({"id": ZhanDialog.SHA_VIRTUAL_ID, "type": "sha", "suit": "", "rank": 0, "zhanlie_virtual": true})
	elif zhan_stage == "zhan_pay" or _skill_input.mode in ["material_edit", "virtual_basic"] or _play_plans.has("sp_weizhuang_xiuge") or zai_reply:
		# The PC cost prompt lights the actual equipped zone; it doesn't
		# duplicate that card into the hand rail.
		var gear_ids: Array[int] = []
		for slot: String in Military.SLOTS:
			var gear: Dictionary = _view.players[_local_seat()].get(slot, {})
			if not gear.is_empty() and (_skill_input.mode in ["material_edit", "virtual_basic"] or zhan_stage == "zhan_pay" or zai_reply
					or not permitted.any(func(op: Dictionary) -> bool: return int(op.card) == int(gear.id) and op.skill != "sp_weizhuang_xiuge")):
				gear_ids.append(int(gear.id))
		shown = shown.filter(func(face: Dictionary) -> bool: return int(face.id) not in gear_ids)
	if _skill_input.mode == "virtual_basic" and not _skill_input.virtual_choice.is_empty():
		var form := _skill_input.virtual_choice.split(":", true, 1)
		shown = shown.duplicate()
		shown.append({"id": WUYI_CARD_ID if _skill_input.free_basic else XIUGE_CARD_ID,
			"type": form[0], "suit": "", "rank": 0, "nature": form[1] if form.size() > 1 else "",
			"local_virtual_face": true, "skill_virtual_mark": _skill_input.free_basic,
			"pc_wuyi_private_face": _skill_input.free_basic and form[0] == "shan"
				and _view.players[_local_seat()].get("profile", {}).get("native_id") == 925})
	if not _book_trick.key.is_empty() and _is_jichou(_view.decision, "jichou_magic"):
		shown = shown.duplicate()
		shown.append({"id": JICHOU_CARD_ID, "type": _book_trick.key, "suit": "", "rank": 0, "local_virtual_face": true})
	if _skill_input.mode != "virtual_basic" and _play_plans.has("sp_weizhuang_xiuge"):
		# The touched skill opens the PC conversion path. A material with
		# no other legal action does not light as an ordinary hand reply.
		permitted = permitted.filter(func(op: Dictionary) -> bool: return op.skill != "sp_weizhuang_xiuge")
	_layout_seats[_local_seat()].equipment.allow_material([] if _autoplay else permitted, _selected_id)
	if shown.any(func(face: Dictionary) -> bool: return face.get("pc_hongyan_hand", false)):
		var own_ids := {}
		for face: Dictionary in _view.hand: own_ids[int(face.id)] = true
		var red_corner: bool = not _view.replay and not _autoplay and String(_view.winner).is_empty() \
			and HongYanCorner.allow_heart(_view.decision, int(_view.viewer), own_ids)
		var painted: Array[Dictionary] = []
		for face: Dictionary in shown:
			painted.append(HongYanCorner.paint(face, red_corner) if own_ids.has(int(face.id)) else face)
		shown = painted
	# Other existing pickers keep their full-size material proxy; both
	# presentations point to the same physical card.
	super._sync_hand(shown, permitted, bright_preview or _view.replay or _view.decision.is_empty())
	# Only the actual holders' private hand faces can qualify for a hand
	# tag or clip. Reused tiles still reconcile on every snapshot; painted
	# proxies for another zone use their own, separate presentation.
	var physical_hand := {}
	for face: Dictionary in _view.hand:
		if int(face.id) >= 0: physical_hand["Hand_%d" % int(face.id)] = face
	var animate: bool = not _country and Prefs.live().motion == "full"
	var fuji_ids: Array = [] if _country else _view.players[_local_seat()].get("fuji_cards", [])
	for tile: Tile in _hand_tiles().get_children():
		var key := String(tile.name)
		var held: Dictionary = {} if playing_page or page_tags.has(key) else physical_hand.get(key, {})
		tile.match_hand_style = not held.is_empty()
		tile.queue_redraw()
		tile.set_judge_material(qing_judgment_material.has(key))
		tile.set_pile_tag(int(page_tags.get(key, 0)))
		if playing_page:
			# KaiGong:404 right after swapping: tip y=182-(40+14+28+2).
			tile.set_card_tip(String(source_tips.get(key, "")), Tile.FACE.y - 84)
		else:
			tile.set_card_tip("已褽装" if _skill_input.mode == "virtual_basic" and tile.name == StringName("Hand_%d" % _skill_input.card) else "")
		tile.set_yingji(held.get("yingji", false))
		tile.set_hand_red_tags(held.get("native_red_tags", []))
		tile.set_hand_convert_nature(held.get("native_convert_nature", ""))
		tile.set_yanhui(not _country and held.get("yanhui", false), animate)
		tile.set_fuji_water(not held.is_empty() and int(held.id) in fuji_ids, animate)
		if not page.is_empty(): tile.set_interaction(not tile.disabled, tile.selected, false, not playing_page)
	var virtual := _row.get_node_or_null("Hand_%d" % ZhanDialog.SHA_VIRTUAL_ID) as Tile
	if virtual != null:
		virtual.set_interaction(false, true, false, true)
		_row.reflow()
	# Reuse the same physical hand tile. No fake cards or cache invalidation
	# for the rest of the hand when the projected state changes.
	if _view.get("country_fierce", false) or _country_fierce != null:
		for tile: Tile in _hand_tiles().get_children():
			tile.set_fierce_face(_view.country_fierce)


func _sync_skill_caption(profile: Dictionary, options: Array) -> void:
	var own: Dictionary = _view.players[_local_seat()]
	_native_skill_rail = not _country and own.has("native_skill_buttons")
	if _native_skill_rail:
		_sync_native_skills(own.native_skill_buttons, options)
		return
	if not own.has("gz_skills"):
		for previous: Skill in _standard_skills:
			previous.text = ""
			previous.hide()
			previous.present_passive_uses(0)
	if own.has("gz_skills"):
		_sync_standard_skills(own.gz_skills, options)
		return
	if _country:
		var summon := options.any(func(op: Dictionary) -> bool: return op.action == C.Junwei.CALL)
		_secondary_available = false
		_skill.text = "召唤" if summon else ""
		_skill.tooltip_text = "选择一张手牌或装备，发动君威召唤专属装备。"
		_skill.accessibility_name = _skill.text
		_skill.caption_texture = CountryArt.texture("game_gz_zhaohuan_btn_text") if summon else null
		_skill.set_state(summon, false)
		_skill.visible = summon
		return
	var description := NativeSkillText.describe(profile) if profile.has("spell_ids") else C.player_skill_description(own, _view.get("pc_identity_ruleset", ""))
	var primary := String(profile.skill)
	var secondary := String(profile.get("secondary", ""))
	var second_name := String(profile.get("secondary_name", ""))
	if secondary.is_empty() and own.hero == "huangyueying" and C.has_qicai_range(_view.get("pc_identity_ruleset", "")):
		secondary = "qicai"
		second_name = "奇才"
	_show_skill(_skill, primary, profile.skill_name, description, options, not own.has("profile"))
	_secondary_available = not secondary.is_empty() and not second_name.is_empty()
	if _secondary_available:
		_show_skill(_secondary_skill, secondary, second_name, description, options, not own.has("profile"))
	_skill.visible = not _skill.text.is_empty()


func _prepare_skill_slots(count: int, prefix: String) -> void:
	_skill.caption_texture = null
	_skill.text = ""
	_skill.hide()
	_secondary_available = false
	while _standard_skills.size() < count:
		var button := Skill.new()
		var index := _standard_skills.size()
		button.name = prefix + str(index)
		$SkillArea.add_child(button)
		button.button_down.connect(_skill_press_start.bind(index))
		button.button_up.connect(_skill_press_end)
		button.mouse_exited.connect(_skill_press_end)
		button.pressed.connect(_slot_skill_pressed.bind(index))
		_standard_skills.append(button)
	for index in _standard_skills.size():
		var button := _standard_skills[index]
		if index >= count:
			button.text = ""
			button.hide()
			button.present_passive_uses(0)
			button.present_kuanggu(0, false)
		elif String(button.name) != prefix + str(index):
			button.name = prefix + str(index)
		button.xiongzi_level = -1


func _sync_native_skills(skills: Array, options: Array) -> void:
	_prepare_skill_slots(skills.size(), "NativeSkill")
	for index in skills.size():
		var skill: Dictionary = skills[index]
		var description: String = NativeSkillText.DESCRIPTIONS.get(int(skill.spell), "")
		var title := "%s：%s" % [skill.name, description] if not description.is_empty() else String(skill.name)
		_show_skill(_standard_skills[index], skill.key, skill.name, title, options, false, skill)
		_standard_skills[index].present_passive_uses(int(skill.get("remaining_uses", 0)))
		_standard_skills[index].present_kuanggu(int(skill.get("kuanggu_level", 0)),
			Prefs.live().motion == "full" and not _view.get("fast", false) and not _settings_open)
		if skill.has("xiongzi_level"):
			var button := _standard_skills[index]
			var art := ShiZhouForms.title(int(skill.spell), int(skill.xiongzi_level))
			if art != null:
				button.xiongzi_level = int(skill.xiongzi_level)
				button.set_meta("xiongzi_spell", int(skill.spell))
				button.set_state(false, true)
				button.restricted = not bool(skill.enabled)
				button.caption_texture = art
				button.queue_redraw()


func _sync_standard_skills(skills: Array, options: Array) -> void:
	_prepare_skill_slots(skills.size(), "CountrySkill")
	for index in skills.size():
		var button := _standard_skills[index]
		var skill: Dictionary = skills[index]
		var info: Dictionary = Country.Practice.spell(skill.key)
		button.present_passive_uses(0)
		button.present_kuanggu(0, false)
		var slot := "主将" if int(skill.slot) == 0 else "副将"
		var exposed := "断肠 · 技能失效" if skill.get("severed", false) else (
			"非锁定技失效" if skill.get("blocked", false) else ("已明置" if skill.revealed else "暗置"))
		var title := "%s · %s\n%s" % [slot, exposed, info.desc]
		_show_skill(button, skill.key, info.name, title, options, true)
		if skill.get("severed", false) or skill.get("blocked", false):
			button.set_model(info.id,false,true)
		button.accessibility_name = "%s：%s · %s" % [slot, info.name, exposed]


func _skill_press_start(index: int) -> void:
	_desc_token += 1
	_desc_consumed = -1
	if not _native_skill_rail or not _auto_input_clear() or _autoplay: return
	var token := _desc_token
	var d: Dictionary = _view.get("decision", {})
	var request := int(d.get("request_id", -1))
	var revision := int(d.get("revision", -1))
	var current: Array = _view.players[_local_seat()].get("native_skill_buttons", [])
	if index >= current.size(): return
	var button := _standard_skills[index]
	var spell := int(current[index].spell)
	var key := SkillInput.binding_key(current[index])
	# SelfPlayView.wrapSkillDescTouch (installed hotfix, lines 775–791).
	await get_tree().create_timer(0.6).timeout
	if token != _desc_token or not is_instance_valid(button) or not button.is_visible_in_tree() or not button.button_pressed: return
	d = _view.get("decision", {})
	if not _native_skill_rail or not _auto_input_clear() or _autoplay or int(d.get("request_id", -1)) != request or int(d.get("revision", -1)) != revision: return
	var bindings: Array = _view.players[_local_seat()].get("native_skill_buttons",[])
	if index >= bindings.size() or int(bindings[index].spell) != spell or SkillInput.binding_key(bindings[index]) != key: return
	if _open_skill_description(index): _desc_consumed = index


func _skill_press_end() -> void:
	_desc_token += 1


func _slot_skill_pressed(index: int) -> void:
	if _desc_consumed == index:
		_desc_consumed = -1
		return
	if _native_skill_rail:
		if index < 0 or index >= _standard_skills.size() or not _standard_skills[index].is_visible_in_tree(): return
		var d: Dictionary = _view.decision
		var bindings: Array = _view.players[_local_seat()].native_skill_buttons
		if index >= bindings.size(): return
		var binding: Dictionary = bindings[index]
		var binding_key := SkillInput.binding_key(binding)
		if binding.key == DaoDraft.SKILL and _dao.active():
			_cancel_dao()
			return
		if _auto_input_clear() and not _autoplay and binding.enabled:
			if binding.key == DaoDraft.SKILL and _dao.open(d):
				_clear_card_selection()
				_skill_input.clear()
				_refresh_interaction()
				return
			if d.has("gift_picker") and binding.key == d.effect:
				_cancel_gift()
				return
			var plan: Dictionary = _play_plans.get(binding_key, {})
			if not plan.is_empty():
				if _skill_input.key == binding_key:
					_cancel_skill_input()
				elif plan.mode in ["open","gift"]:
					_clear_card_selection()
					_skill_input.clear()
					_send(plan.ops[0].id, int(d.request_id), int(d.revision))
				else:
					_clear_card_selection()
					if plan.mode == "material_edit":
						_skill_input.arm_material_edit(binding, d, plan.edit)
					else:
						_skill_input.arm(binding, plan, d)
					_refresh_interaction()
				return
		if _auto_input_clear() and not _autoplay: _open_skill_description(index)
		return
	if _view.is_empty() or not _auto_input_clear() or _view.replay or _autoplay:
		return
	var skills: Array = _view.players[_local_seat()].get("gz_skills", [])
	if index >= skills.size():
		return
	var key: String = skills[index].key
	var decision: Dictionary = _view.decision
	for op: Dictionary in decision.get("options", []):
		if op.skill == key and (op.action in ["pcgz_prelight", "pcgz_zhiheng", "pcgz_lijian", "wei_start_qiangxi", "wei_start_quhu", "shu_rende", "shu_fangquan", "invoke"] or op.action in CountryAction.WU_PLAY or op.action in CountryAction.QUN_PLAY):
			_send(op.id, int(decision.request_id), int(decision.revision))
			return
	_detail.text = _standard_skills[index].tooltip_text


func _show_skill(button: Skill, key: String, caption: String, description: String,
		options: Array, use_source_title: bool, native: Dictionary = {}) -> void:
	button.text = caption
	# Native descriptions have their own hold/disabled touch handling; no second Godot tooltip.
	button.tooltip_text = description if native.is_empty() else ""
	button.accessibility_description = description
	button.accessibility_name = caption + "，查看技能说明"
	var art: Dictionary = {}
	if not native.is_empty():
		art = Skill.native_title(int(native.spell))
		button.set_native_caption_art(int(native.spell), native.variant, art)
	else:
		button.set_caption_art(key if use_source_title else "")
	var binding := key if native.is_empty() else SkillInput.binding_key(native)
	var lit: bool = not key.is_empty() and not _view.replay and not _autoplay and options.any(
		func(o: Dictionary) -> bool: return SkillInput.option_key(o) == binding or (binding == key and String(o.action).begins_with(key + "_")))
	if not native.is_empty():
		var gift_active := _gift.frame_id >= 0 and binding == _gift.skill
		var chosen := gift_active or _skill_input.key == binding or (binding == DaoDraft.SKILL and _dao.active())
		var available := _play_plans.has(binding)
		button.set_model(int(native.spell),(lit or chosen or (binding != key and available)) and native.enabled,not native.enabled,native.get("exchange_dark",false),chosen or (lit and _selected_skill==binding),native.variant)
		if native.enabled and (available or chosen or (binding == DaoDraft.SKILL and _view.decision.has("pc_daozhuan"))):
			button.accessibility_name = caption + ("，已选" if chosen else "，发动技能")
	else:
		var id:int=Country.Practice.spell(key).get("id",Skill.BITMAPS.get(key,0))
		if id>0:button.set_model(id,lit,false,false,lit and _selected_skill==key)
		else:button.set_state(lit,false)


func _make_skill_variant(label: String, key: String, selected: bool) -> Button:
	var button := Skill.new()
	button.name = "As_" + key
	button.text = label
	button.tooltip_text = label
	button.accessibility_name = label
	button.set_state(true, false, selected)
	return button


func _refresh_interaction() -> void:
	var d: Dictionary = _view.get("decision", {})
	_check_card_drag()
	_seed_response_selection(d)
	var manual: bool = not _autoplay and not _view.get("replay", false) and _view.get("winner", "").is_empty() and not d.is_empty()
	_sun.sync(d if manual else {})
	_sync_sun_dialogs()
	_sync_counsel(d if manual else {})
	if _weipo_peer >= 0 and (not manual or not _weipo_context_valid(d, _weipo_stamp, _weipo_peer)):
		_close_weipo_counsel()
	if not manual or not d.get("pc_skill_zone", {}).has("invoke_pass") or _zone_invocation != _zone_stamp(d):
		_zone_invocation = Vector2i(-1, -1)
	var tingwei: bool = manual and d.has("pc_tingwei_choice")
	if tingwei and _tingwei_dialog == null:
		_tingwei_dialog = TingWeiDialog.new()
		add_child(_tingwei_dialog)
		_tingwei_dialog.submitted.connect(_send)
	if _tingwei_dialog != null:
		_tingwei_dialog.present(d if tingwei else {}, _view.get("decision_clock", {}), _auto_input_clear())
	var sifeng: bool = manual and d.has("pc_sifeng_distribution")
	if sifeng and _sifeng_dialog == null:
		_sifeng_dialog = SiFengDialog.new()
		add_child(_sifeng_dialog)
		_sifeng_dialog.submitted.connect(_send)
	if _sifeng_dialog != null:
		var names := PackedStringArray()
		if sifeng:
			for seat: int in d.pc_sifeng_distribution.seats: names.append(_name(seat))
		_sifeng_dialog.present(d if sifeng else {}, names, _view.get("decision_clock", {}),
			_auto_input_clear() and not _help.visible and not _menu.visible)
	var arranging: bool = manual and _auto_input_clear() and d.has("pc_deck_order")
	if arranging and _deck_order == null:
		_deck_order = DeckOrderView.new()
		add_child(_deck_order)
		_deck_order.submitted.connect(_send)
	if _deck_order != null:
		_deck_order.present(d if arranging else {}, _view.get("decision_clock", {}))
	var choosing_dress := manual and not _settings_open and CuifuDress.matches(d)
	if choosing_dress and _cuifu_dress == null:
		_cuifu_dress = CuifuDress.new()
		add_child(_cuifu_dress)
		_cuifu_dress.submitted.connect(_send)
	if _cuifu_dress != null:
		_cuifu_dress.show_decision(d if choosing_dress else {}, _view.get("decision_clock", {}))
	var rail: Array = _view.players[_local_seat()].get("native_skill_buttons", [])
	_play_plans.clear()
	if manual:
		for b: Dictionary in rail:
			var plan := SkillInput.classify(b, d, _view.hand)
			if not plan.is_empty(): _play_plans[SkillInput.binding_key(b)] = plan
	if not manual or d.get("request_id",-1)!=_skill_input.request or d.get("revision",-1)!=_skill_input.revision or (_skill_input.mode!="" and _skill_input.mode not in ["forced_portrait", "material_edit", "target_draft"] and not _play_plans.has(_skill_input.key)):
		if not _skill_input.mode.is_empty(): _clear_targets()
		_skill_input.clear()
	elif _skill_input.local_target_draft() and not _play_plans.has(_skill_input.key):
		_clear_targets()
		_skill_input.clear()
	elif _skill_input.mode == "material_edit" and _skill_input.edit.get("weipo", false) and _play_plans.get(_skill_input.key, {}).get("edit", {}) != _skill_input.edit:
		_clear_card_selection()
		_skill_input.clear()
	if manual and _skill_input.mode.is_empty() and d.has("pc_target_draft"):
		_skill_input.arm_target_draft(d)
	if manual and _skill_input.mode.is_empty() and d.get("kind") == "discard" and d.has("pc_material_edit"):
		_skill_input.arm_material_edit({"key": "discard", "spell": 0, "name": "弃牌"}, d)
	if manual and _skill_input.mode.is_empty() and d.get("kind") in ["axe_pay", "spear_pay"] and d.has("pc_material_edit"):
		var key := "guanshi" if d.kind == "axe_pay" else "zhangba"
		_skill_input.arm_material_edit({"key": key, "spell": 0, "name": C.card_name(key)}, d)
	if manual and _skill_input.mode.is_empty() and _yiji_reserve(d):
		_skill_input.arm_material_edit({"key": "yiji", "spell": 52, "name": "遗计"}, d)
	if manual and _skill_input.mode.is_empty() and d.get("pc_heyuan_edit", false) and d.has("pc_material_edit"):
		# HeYuan 109–163: select one portrait and the exact cost in the same
		# ordinary spell draft, including the target-only zero-cost form.
		_skill_input.arm_material_edit({"key": "mou_heyuan", "spell": 1541, "name": "合援"}, d)
	if manual and _skill_input.mode.is_empty():
		_arm_explicit_peer_choice(d)
	var next_kai_stamp := QingDraft.stamp_for(d) if manual and d.get("pc_kaigong", {}).get("stage") == "self" else Vector2i(-1, -1)
	if _kai_self_stamp != next_kai_stamp:
		_kai_self_stamp = next_kai_stamp
		_kai_self_picks.clear()
	if manual and _skill_input.mode.is_empty() and d.get("pc_tingwei_gift", false) and d.has("pc_material_edit"):
		# The selected target is responding to someone else's skill.
		_skill_input.arm_material_edit({"key": "shen_tingwei", "spell": 1599, "name": "霆威"}, d)
	if manual and _skill_input.mode.is_empty() and d.get("pc_chenshi_gift", false) and d.has("pc_material_edit"):
		_skill_input.arm_material_edit({"key": "zhi_chenshi", "spell": 846, "name": "陈势"}, d)
	if manual and _skill_input.mode.is_empty() and d.get("pc_zhenwei_seal", false) and d.has("pc_material_edit"):
		var edit: Dictionary = d.pc_material_edit.duplicate()
		# ZhenWei1540:379–386 only adds 不弃牌 when the room allows a pass.
		edit.can_cancel = d.options.any(func(op: Dictionary) -> bool: return op.action == "pass")
		_skill_input.arm_material_edit({"key": "mou_zhenwei", "spell": 1540, "name": "镇围"}, d, edit)
	if manual and _skill_input.mode.is_empty() and d.has("pc_bique_material") and d.has("pc_material_edit"):
		_skill_input.arm_material_edit({"key": d.effect, "spell": 1633, "name": "裨阙"}, d)
	if manual and _skill_input.mode.is_empty() and d.get("pc_sifeng_discard", false) and d.has("pc_material_edit"):
		_skill_input.arm_material_edit({"key": d.effect, "spell": 1642, "name": "伺锋"}, d)
	if manual and _skill_input.mode.is_empty() and d.get("pc_fa_discard", false) and d.has("pc_material_edit"):
		_skill_input.arm_material_edit({"key": d.effect, "spell": 1658, "name": "法恩"}, d)
	if manual and _skill_input.mode.is_empty() and FanPicker.is_bing_de(d, "bing_cost"):
		var cost := MaterialEdit.make(MaterialEdit.cards(d, "sp4_bing_cost"), 1, 1)
		if not cost.is_empty():
			cost.hint = "你可以发动【秉德】，弃置1张牌，并执行后续摸牌效果"
			_skill_input.arm_material_edit({"key": d.effect, "spell": 1631, "name": "秉德"}, d, cost)
	if manual and _skill_input.mode.is_empty() and not rail.is_empty():
		if d.has("pc_material_edit"):
			for b: Dictionary in rail:
				if b.key == d.effect:
					_skill_input.arm_material_edit(b, d)
					break
		if _skill_input.mode.is_empty():
			var stage := SkillInput.forced_portraits(d, rail)
			if not stage.is_empty(): _skill_input.arm(stage.binding, stage, d)
	var dao_was_active := _dao.active()
	_dao.sync(d, manual and not _settings_open and not _round_open())
	if dao_was_active and not _dao.active(): _clear_card_selection()
	_qingdao.sync(d, manual and not _settings_open and not _round_open())
	_tanfeng.sync(d, manual and not _settings_open and not _round_open())
	_sync_dao_material(d)
	_sync_fanjian_dialog(d, manual and not _settings_open)
	_sync_magic_basic(manual and not _settings_open)
	_gift.sync(d if manual else {})
	if manual and ZhenDialog.matches(d) and _zhen == null:
		_zhen = ZhenDialog.new()
		add_child(_zhen)
		_zhen.edited.connect(_refresh_interaction)
		_zhen.submitted.connect(_send)
	if _zhen != null:
		_zhen.bind(d if manual else {}, _view.get("decision_clock", {}), _auto_input_clear())
	var zhan_stage := ZhanDialog.stage(d) if manual else ""
	if zhan_stage == "zhan_enhance" and _zhan_dialog == null:
		_zhan_dialog = ZhanDialog.new()
		add_child(_zhan_dialog)
		_zhan_dialog.submitted.connect(_send)
	if _zhan_dialog != null:
		_zhan_dialog.present(d if manual else {}, _view.get("decision_clock", {}), _auto_input_clear())
		if _zhan_dialog.visible and _zhan_tip != null: _zhan_tip.hide()
	if manual and WeiYanForm.matches(d) and _weiyan == null:
		_weiyan = WeiYanForm.new()
		add_child(_weiyan)
		_weiyan.edited.connect(_refresh_interaction)
		_weiyan.submitted.connect(_send)
	if _weiyan != null:
		_weiyan.bind(d if manual else {})
	if manual and d.has("pc_charge_amount") and _charge_amount == null:
		_charge_amount = ChargeAmount.new()
		add_child(_charge_amount)
		_charge_amount.submitted.connect(_send)
	if _charge_amount != null:
		_charge_amount.bind(d if manual else {})
	var was_zhou := _zhou.frame >= 0
	_zhou.sync(d if manual else {})
	if was_zhou and _zhou.frame < 0: _clear_targets()
	_sync_yanhui_picker(d, manual and not _settings_open)
	_sync_xiaoqiao(d, manual and not _settings_open)
	_sync_zhenwei(d, manual)
	_sync_tanfeng_branches(d if manual else {})
	if _dao.active(): _target = _dao.target
	elif d.has("pc_qingdao"): _target = _qingdao.peer if _qingdao.phase == QingDraft.Phase.PORTRAIT else -1
	elif _tanfeng.active(): _target = _tanfeng.peer if not _tanfeng.in_zone else -1
	elif _gift.frame_id >= 0: _target = _gift.target
	elif not _skill_input.mode.is_empty(): _target = _skill_input.seat
	elif not _zhou.aim.is_empty(): _target = _zhou.peer
	super._refresh_interaction()
	if d.is_empty() and _view.get("pc_zhenwei_wait", false) and not _autoplay and not _view.get("replay", false):
		_prompt.text = "请等待其他玩家选择弃置的牌"
		_detail.text = ""
	if _autoplay and _trusteeship != null and _trusteeship.available:
		_prompt.text = ""
		_detail.text = ""
		_response_band.hide()
	for i in _seat_total:
		var gift_open := _gift.frame_id >= 0
		var zhan_target := zhan_stage in ["zhan_first", "zhan_second"]
		var material_targets: bool = _skill_input.mode == "material_edit" and not _skill_input.edit.targets.is_empty()
		var magic_aim := _skill_input.mode == "virtual_basic" and _skill_input.virtual_choice.get_slice(":", 0) == "sha"
		var draft_aim := _skill_input.mode == "target_draft"
		var trick_aim := _book_trick.mode in ["ordered", "set"]
		var dao_aim := _dao.active() and _dao.needs_portrait(d)
		var qing_aim := _qingdao.phase == QingDraft.Phase.PORTRAIT
		var tanfeng_aim := _tanfeng.active() and not _tanfeng.in_zone
		var aim := tanfeng_aim or qing_aim or dao_aim or gift_open or zhan_target or material_targets or magic_aim or draft_aim or trick_aim or _skill_input.mode in ["portrait", "forced_portrait", "card_target"] or (_skill_input.mode=="material" and _skill_input.card>=0) or not _zhou.aim.is_empty()
		_layout_seats[i].set_skill_aim(aim, (gift_open and i in d.gift_picker.targets) or _skill_input.can_target(i)
			or (trick_aim and _book_trick.can_pick(i)) or _zhou_legal_peer(d, i)
			or (zhan_target and _zhanlie_peer(d, i)) or (dao_aim and i in _dao.targets(d)) or _qingdao.targetable(d, i) or _tanfeng.targetable(d, i), aim and (_target>=0 or not _book_trick.picked.is_empty()))
		if manual and _xiaoqiao_is_peer_stage(d):
			_layout_seats[i].set_skill_aim(true, _xiaoqiao_is_peer(d, i), _xiaoqiao_peer >= 0)
		if _sun.aiming():
			_layout_seats[i].set_skill_aim(true, _sun.targetable(i), not _sun.picked.is_empty())
	_sync_physical_sha_distance_preview()
	if _gift_help != null and _gift_help.visible and int(d.get("request_id",-1)) != _desc_request: _gift_help.hide()
	var decision: Dictionary = _view.decision
	if manual and _is_source_yingzi(decision):
		# YingZi:getOptTips is a voluntary draw prompt; not the locked
		# Jie YingZi, nor an instruction to choose a hand card.
		_prompt.text=YINGZI_PROMPT
	if decision.get("kind") in ["pcgz_zhiheng_cards", "shu_rende_gift", "shu_limit"] or decision.get("kind") in CountryAction.WU_MULTI or decision.get("kind") in CountryAction.QUN_MULTI:
		for id: int in decision.selected_ids:
			var tile := _row.get_node_or_null("Hand_%d" % id)
			if tile != null:
				tile.set_pressed_no_signal(true)
	if _selected_skill == "kurou" and Country.is_standard(_view.get("country_ruleset", "")):
		_prompt.text = "苦肉 · 弃置此牌，失去一点体力并摸三张"
		_detail.text = "本回合可额外使用一张【杀】"
	if decision.get("kind") == "play" and _selected_effect == "huogong" and _target < 0:
		_prompt.text = "选择1名有手牌的目标火攻，他给你看1张牌，你弃掉同花色则他掉1血"
		_detail.text = ""
	var card_use := int(decision.get("card_use", -1))
	if (card_use >= 0 and card_use != _ignored_card_use and C.has_group_targets(decision.get("effect", ""))
			and not _counter_pass_id(decision).is_empty()):
		var skip := _source_button("本轮忽略", "SkipCurrentWuxie", false, &"game_btn_txt_ignore")
		skip.tooltip_text = "取消当前无懈询问；此牌之后结算到其他座位时，自动跳过本席无懈"
		skip.accessibility_description = skip.tooltip_text
		_flow.add_child(skip)
		_flow.move_child(skip, 0)
		skip.pressed.connect(_ignore_current_card.bind(card_use, int(decision.request_id), int(decision.revision)))
	_detail.add_theme_color_override(&"font_color", BoardArt.INK)
	_detail.add_theme_constant_override(&"outline_size", 2)
	if _country and _selected_skill == C.Junwei.CALL:
		_prompt.text = "君威 · 召唤【%s】？" % C.card_name(_selected_effect)
		_detail.text = "确定后弃置所选牌，再从场外装备。"
	if not _view.players[_local_seat()].alive or not _view.winner.is_empty():
		$SkillArea.hide()
	_place_self_hud()
	_sync_harvest()
	_sync_zone_picker()
	_sync_collateral_tips()
	_queue_actions()


func _update_clock() -> void:
	super._update_clock()
	if _weipo_peer >= 0 and not _weipo_context_valid(_view.get("decision", {}), _weipo_stamp, _weipo_peer):
		_close_weipo_counsel()
		_refresh_interaction()
	if not _view.is_empty() and size.x * _screen_unit() < 320.0:
		_round_clock.text = _round_clock.text.replace("  ", "\n")


func _seed_response_selection(decision: Dictionary) -> void:
	var request := Vector2i(int(decision.get("request_id", -1)), int(decision.get("revision", -1)))
	if request.x < 0 or request.y < 0 or request == _response_assist_request:
		return
	# Consume this opportunity exactly once. A manual deselect, toggle
	# change, resize or re-publication must not select this card again.
	_response_assist_request = request
	if not native_response_assist or not Prefs.live().response_preselection or _autoplay or _selected_id >= 0:
		return
	var choice := ResponsePreselection.pick(_view)
	if not choice.is_empty():
		_selected_id = int(choice.card)
		_selected_effect = String(choice.effective)
		_selected_skill = ""


func prepare_picker(role: String) -> void:
	_cancel_card_drag()
	_close_weipo_counsel()
	_response_assist_request = Vector2i(-1, -1)
	_autoplay = false
	_sync_trusteeship()
	_kai_self_stamp = Vector2i(-1, -1)
	_kai_self_picks.clear()
	_qingdao.clear()
	_tanfeng.clear()
	if _tanfeng_branches != null: _tanfeng_branches.dismiss()
	_dao.clear()
	if _dao_material != null: _dao_material.dismiss()
	_sync_wuyi_hand({})
	if _sifeng_dialog != null:
		_sifeng_dialog.present({}, PackedStringArray(), {}, false)
	_book_trick.clear()
	_book_request = Vector2i(-1, -1)
	if _fanjian!=null:_fanjian.present({},{})
	if _magic_basic != null: _magic_basic.dismiss()
	if _weiyan != null: _weiyan.bind({})
	if _charge_amount != null: _charge_amount.bind({})
	if _zhan_dialog != null: _zhan_dialog.present({}, {}, false)
	_gift.clear()
	_skill_input.clear()
	_play_plans.clear()
	if _gift_help != null: _gift_help.hide()
	_opening_handled = false
	_seat_rank_handled = false
	_stop_opening()
	_clear_public_targets()
	if _wurong!=null:_wurong.reset()
	if _sima_cutin!=null:_sima_cutin.reset()
	if _group_trick != null:
		_group_trick.reset()
	if _target_rays != null:
		_target_rays.reset()
	if _attack_rays != null:
		_attack_rays.reset()
	if _snatch_animation != null:
		_snatch_animation.reset()
	if _zone_picker != null:
		_zone_picker.clear()
	_ignored_card_use = -1
	if _country_marks != null:
		_country_marks.reset()
		_country_marks.hide()
	if _harvest_panel != null:
		_harvest_panel.clear()
		_played.show()
		_prompt.show()
	if _wei_field != null:
		_wei_field.clear()
	if _wei_compare != null:
		_wei_compare.reset()
	_cover_played_with_wei(false)
	_played.clear_display()
	if _judge_panel != null:
		_judge_panel.clear()
	if _delay_panel != null:
		_delay_panel.reset()
	for marks: Dictionary in _judgment_marks.values():
		for mark: BaseButton in marks.values():
			mark.present({}, false)
	_stop_source_card_effects()
	super.prepare_picker(role)
	_pc_phase.present("", false)
	_pc_count.hide()
	if _yuanshou_operation != null:
		_yuanshou_operation.hide()


func _skill_private_hand(d:Dictionary)->bool:
	# Decisions are already seat-scoped by the kernel. Never recover missing faces from the players or public events.
	return (_view.get("native_hero_batch")==NativeHeroRoster.REVISION_B5_V1 and not _view.get("replay",false) and not _autoplay
		and (d.get("pc_bique_view", false) or d.get("kind","") in ["pc_native_zhi5_conduct_choice","pc_native_zhi5_command_choice","pc_native_zhi5_hunt_choice","pc_native_caomao_choice","pc_native_jie5_exchange_choice"])
		and d.has("private_read_owner") and d.get("private_read") is Array)

func _uses_zone_picker() -> bool:
	if _view.get("replay", false) or _autoplay:
		return false
	var d: Dictionary = _view.get("decision", {})
	if (d.has("pc_skill_zone") and _zone_ready(d)) or _skill_input.zone_peer >= 0 or _qingdao.phase == QingDraft.Phase.ZONE or _tanfeng.in_zone:
		return true
	var kind := String(_view.get("decision", {}).get("kind", ""))
	if _weiyan_zone(_view.get("decision", {})) or _view.get("decision", {}).has("pc_zone_multi"): return true
	if _skill_private_hand(_view.get("decision",{})):return true
	if _country:
		return kind in CountryAction.ZONES or kind in CountryAction.PRIVATE_READS
	return C.has_zone_picker(_view.get("pc_identity_ruleset", "")) and kind in ["dismantle", "ice_pick", "fankui_pick"]


static func _zone_stamp(d: Dictionary) -> Vector2i:
	return Vector2i(int(d.get("request_id", -1)), int(d.get("revision", -1)))


func _zone_ready(d: Dictionary) -> bool:
	return not d.get("pc_skill_zone", {}).has("invoke_pass") or _zone_invocation == _zone_stamp(d)


func _invoke_zone(stamp: Vector2i) -> void:
	var d: Dictionary = _view.get("decision", {})
	if not _auto_input_clear() or _autoplay or _zone_stamp(d) != stamp or not d.get("pc_skill_zone", {}).has("invoke_pass"):
		return
	_zone_invocation = stamp
	_refresh_interaction()


static func _weiyan_zone(d: Dictionary) -> bool:
	return d.get("kind") == WeiYanForm.Rules.ASK and d.get("stage") == "yin_pick" and d.has("weiyan_form")


func _sync_zone_picker() -> void:
	if not _uses_zone_picker():
		if _zone_picker != null and _zone_picker._request >= 0:
			_zone_picker.clear()
			_played.show()
		return
	if _zone_picker == null:
		_zone_picker = load(ZONE_PICKER).new()
		_zone_picker.name = "SourceZonePicker"
		add_child(_zone_picker)
		_zone_picker.chosen.connect(_take_zone_option)
		_zone_picker.visibility_changed.connect(_sync_judgment_mark_input)
	var d: Dictionary = _view.decision
	var tan := _tanfeng.zone_decision(d)
	if not tan.is_empty():
		var peer := int(tan.pc_skill_zone.target)
		_zone_picker.present_skill(tan, _view.players[peer], _name(peer), not _zone_picker_suppressed())
		_zone_picker.bind_source_clock(_view.get("decision_clock", {}))
		return
	var qing := _qingdao.zone_decision(d)
	if not qing.is_empty():
		var peer := int(qing.pc_skill_zone.target)
		_zone_picker.present_skill(qing, _view.players[peer], _name(peer), not _zone_picker_suppressed())
		_zone_picker.bind_source_clock(_view.get("decision_clock", {}))
		return
	var target := int(d.target)
	var local_zone: Dictionary = d.get("pc_dongjiao_zones", {}).get(_skill_input.zone_peer, {})
	if not local_zone.is_empty():
		target = _skill_input.zone_peer
		d = d.duplicate()
		d.pc_skill_zone = local_zone.duplicate()
		d.pc_skill_zone.pass = DONGJIAO_BACK
		d.pc_skill_zone.tip = "获得其中1张牌"
		# The installed 1477 and 1478 skill-dialog titles have identical bytes.
		d.pc_skill_zone.title_asset = "original_pc/cuifu_dialog/guidian_title.png"
		_zone_picker.present_skill(d, _view.players[target], _name(target), not _zone_picker_suppressed())
	elif d.has("pc_skill_zone"):
		target = int(d.pc_skill_zone.target)
		_zone_picker.present_skill(d, _view.players[target], _name(target), not _zone_picker_suppressed())
	elif _skill_private_hand(d):
		_zone_picker.present_intel(d,_name(int(d.private_read_owner)),not _zone_picker_suppressed(),_skill_name(String(d.effect)))
	elif d.kind in CountryAction.PRIVATE_READS:
		var intel: Dictionary = d.get("intel", {})
		_zone_picker.present_intel(d, _name(int(intel.get("target", -1))), not _zone_picker_suppressed())
	else:
		_zone_picker.present(d, _view.players[target], _name(target), not _zone_picker_suppressed())
	_zone_picker.bind_source_clock(_view.get("decision_clock", {}))


func _take_zone_option(option: String, request: int, revision: int) -> void:
	if _uses_zone_picker() and _auto_input_clear():
		if _tanfeng.in_zone:
			if _tanfeng.stamp != Vector2i(request, revision): return
			if option == TanFengDraft.BACK:
				_tanfeng.back_to_portraits()
				_refresh_interaction()
			else:
				var receipt := _tanfeng.receipt(_view.decision, option)
				if not receipt.is_empty(): _send(receipt, request, revision)
			return
		if option == QingDraft.BACK:
			if _qingdao.phase == QingDraft.Phase.ZONE and _qingdao.stamp == Vector2i(request, revision):
				_back_qingdao()
			return
		if option == DONGJIAO_BACK:
			if _skill_input.zone_peer >= 0 and _skill_input.request == request and _skill_input.revision == revision:
				_skill_input.zone_peer = -1
				_skill_input.seat = -1
				_clear_targets()
				_refresh_interaction()
			return
		_send(option, request, revision)


func _zone_picker_suppressed() -> bool:
	return _played_obscured() or _help.visible or _menu.visible


func _zone_picker_visible() -> bool:
	return _zone_picker != null and _zone_picker.visible


func _sync_collateral_tips() -> void:
	var holder := -1
	var victim := -1
	var picking := false
	if not _view.is_empty() and not _zone_picker_suppressed() and not _autoplay and _view.winner.is_empty():
		if _selected_effect == "jiedao" and _view.decision.get("kind") == "play":
			picking = true
			holder = _target
			victim = _second_target
		else:
			var loan: Dictionary = _view.get("collateral", {})
			if not loan.is_empty() and (not _view.replay or _view.playing):
				holder = int(loan.holder)
				victim = int(loan.victim)
	for i in _layout_seats.size():
		var seat: SourceSeat = _layout_seats[i]
		var offered := picking and not seat.disabled
		if not _autoplay and not _view.is_empty() and int(_view.get("decision",{}).get("sidi_subject",-1))==i:
			seat.show_collateral_tip("paiju_txt_957")
		elif i == holder or (holder < 0 and offered):
			seat.show_collateral_tip("paiju_txt_useSha")
		elif i == victim or (victim < 0 and offered):
			seat.show_collateral_tip("paiju_txt_beiSha")
		else:
			seat.show_collateral_tip("")


func _set_hand_count(held: int, limit: int) -> void:
	if _yuanshou_operation != null and _yuanshou_operation.visible:
		_yuanshou_operation.present(held, limit)
	else:
		_pc_count.present(held, limit)


var _supreme_draft:Control
func _present_supreme_choices(view:Dictionary)->void:
	if _supreme_draft==null:
		_supreme_draft=preload("res://presentation/original_pc/table/supreme_draft.gd").new()
		_supreme_draft.name="SupremeDraft"
		add_child(_supreme_draft);_supreme_draft.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_supreme_draft.choose.connect(choice_requested.emit);_supreme_draft.leave.connect(leave_requested.emit)
		_supreme_draft.replay_advance.connect(replay_step_requested.emit);_supreme_draft.replay_play.connect(replay_toggle_requested.emit)
	move_child(_supreme_draft,-1);_supreme_draft.present(view)

func apply_view(view: Dictionary) -> void:
	if _local_seat() != _local_seat(view):
		_scroll.scroll_horizontal = 0
	if int(view.get("revision", -1)) < int(_view.get("revision", -1)):
		_zhenwei_seen = -1
	_note_draw_view(view)
	view = _adapt_kaigong_card_view(view)
	if _dingyi_tip != null and _dingyi_tip.visible:
		var seats: Array = view.get("players", [])
		if _dingyi_tip_seat >= seats.size() or _dingyi_tip_seat < 0 or not String(view.get("winner", "")).is_empty() \
				or seats[_dingyi_tip_seat].get("dingyi_sources", []) != _dingyi_tip_rows:
			_dingyi_tip.hide()
	if _card_library != null and _card_library.visible:
		var viewed := _card_library.seat
		if viewed < 0 or viewed >= view.players.size() or not String(view.winner).is_empty() or view.fast:
			_card_library.dismiss()
		else:
			_card_library.sync_player(view.players[viewed])
	if _face_actions!=null and _face_actions.visible:
		var at:=_face_actions.seat_index
		# Cosmetic overlays do not own a rules request. AI turns and new ordinary
		# requests cannot discard the selected scroll position or reload the cards.
		if at < 0 or at >= view.players.size() or not str(view.get("winner", "")).is_empty() \
				or view.get("replay", false) or not view.players[at].get("alive", false) \
				or view.players[at].get("hero") != _face_actions._p.get("hero") \
				or view.players[at].get("gz_revealed") != _face_actions._p.get("gz_revealed") \
				or CuifuDress.matches(view.get("decision", {})):
			_face_actions.dismiss()
	var sup:bool=view.get("mode_id")==Supreme.ID
	if sup and view.get("phase")=="duel30_draft":
		_sync_wuyi_hand({})
		_present_supreme_choices(view)
		return # no active portrait or fictitious battle request before the second deployment
	if sup and view.get("decision",{}).get("kind")==Supreme.SELECT:
		_present_supreme_choices(view)
	elif is_instance_valid(_supreme_draft):_supreme_draft.hide()
	if (view.replay or not view.winner.is_empty() or not view.players[_local_seat(view)].alive
			or int(view.get("card_use", -1)) != _ignored_card_use):
		_ignored_card_use = -1
	var previous_tail: int = _played._tail
	var had_view := not _view.is_empty()
	_fierce_arrival = (view.get("country_fierce", false) and view.winner.is_empty()
		and not _view.is_empty() and not _view.get("country_fierce", false)
		and not view.fast and (not view.replay or view.playing)
		and view.events.any(func(e: Dictionary) -> bool: return e.kind == "gz_fierce" and int(e.seq) > previous_tail))
	if view.get("mode_id") == C.Events.YUANSHOU_MODE:
		for seat in _layout_seats.size():
			_layout_seats[seat].is_local_seat = seat == _local_seat(view)
	var sanjun: bool = view.has("owned_seats") and view.get("mode_id") == C.Events.YUANSHOU_MODE
	if sanjun and _yuanshou_operation == null:
		_yuanshou_operation = YuanshouOperation.new()
		add_child(_yuanshou_operation)
		move_child(_yuanshou_operation, $Backdrop.get_index() + 1)
		_yuanshou_operation.arrange(size, _yuanshou_unit())
	if _yuanshou_operation != null:
		_yuanshou_operation.visible = sanjun
	var older_players: Array = _view.get("players", [])
	var viewer_changed := had_view and int(view.get("viewer", 0)) != int(_view.get("viewer", 0))
	var rewind: bool = viewer_changed or (view.replay and (not view.playing or int(view.revision) < int(_view.get("revision", -1))))
	if rewind:
		_cancel_public_impacts()
	else:
		_stage_death_paints(view, older_players, previous_tail)
	_stage_chain_ink(view, older_players, previous_tail if not rewind else -1)
	super.apply_view(view)
	_stage_damage_health(view, older_players, previous_tail if not rewind else -1)
	_stage_shields(view, older_players, previous_tail if not rewind else -1)
	_sync_army_seat_numbers(view)
	_sync_yuanshou_switch()
	_sync_wuyi_hand(view)
	_sync_wuyi_progress(view, previous_tail, had_view)
	_sync_fierce_caption()
	# Only the expanded deck can use these resources. Do not decode them
	# on the title/chooser or touch the legacy project's loading path.
	if (view.get("pc_group_tricks", false) and (not view.replay or view.playing)
			and not view.fast and Prefs.live().motion == "full"):
		_group_motion().prepare()
	if _wurong!=null:_wurong.observe(int(view.revision))
	if _sima_cutin!=null:_sima_cutin.observe(int(view.revision))
	if _group_trick != null:
		_group_trick.observe(int(view.revision))
	var bagua := {}
	var delayed := {}
	# No cost on order/selection refreshes that don't contain new events.
	if not view.events.is_empty() and int(view.events.back().seq) > previous_tail:
		bagua = ResponseEvents.bagua(view.events, previous_tail)
		if _country or C.has_delayed_zone(view.get("pc_identity_ruleset", "")):
			delayed = ResponseEvents.delayed_results(view.events, previous_tail)
	var judges: Dictionary = bagua.get("judges", {})
	var excluded := judges.duplicate()
	excluded.merge(delayed)
	# ZONE_JUDGE inserts its signal at the receiving seat. Mount the public
	# seal before resolving a landing rect for the same-packet card move.
	_sync_judgment_marks()
	# Layout of the prior response can be too short or still be a special
	# picker. Determine the new public lane before allocating any flight.
	_position_actions()
	_played.sync_view(view, Prefs.live().motion, _played_obscured(), _played_hand_starts,
		_local_receiving_slot, bagua.get("virtuals", {}), excluded, _public_receiving_slot)
	if _result_waiting:
		_finish_after_public_arrival.call_deferred(_result_generation)
	_played_hand_starts.clear()
	_sync_country_marks(view)
	if not judges.is_empty() and _delay_panel != null:
		_delay_panel.clear_display()
	if not delayed.is_empty() and _judge_panel != null:
		_judge_panel.clear()
	_sync_judgment(view, judges)
	_sync_delayed_view(view, delayed)
	if Country.Practice.has_wei_completion(view.get("country_ruleset", "")) or _wei_compare != null \
			or view.has("pc_compare") or view.events.any(func(e: Dictionary) -> bool:
				return int(e.seq) > previous_tail and e.kind == "pindian" and e.has("native_compare_spell")):
		_sync_pindian(previous_tail)
	_board_deck.update_counts(int(view.deck_count), int(view.discard_count))
	var own: Dictionary = view.players[_local_seat(view)]
	_pc_count.visible = own.alive and not sanjun
	if sanjun:
		_yuanshou_operation.counter.visible = own.alive
	var phase := String(view.phase) if view.winner.is_empty() and own.alive and int(view.active) == _local_seat(view) else ""
	_pc_phase.present(phase, not (view.fast or view.replay) and Prefs.live().motion == "full" and not _settings_open)
	if _opening != null and (view.replay or not view.winner.is_empty()):
		_stop_opening()
	if view.fast:
		_pc_phase.reset_motion()
		# Settings and delay changes are never allowed to leave old effects playing.
		_stop_source_card_effects()
	elif view.replay and not view.playing:
		_clear_equip_triggers()
		_clear_equip_landings()
		if _attack_rays != null:
			_attack_rays.stop()
		_zhou_fx.stop()
		_weiyan_fx.stop()
		_taishici_fx.stop()
		_seat_spine.stop()
		_wuyi_card_fx.stop()
		_tempest_fx.stop()
		for effect: Node2D in _wine_nodes.values():
			effect.stop_and_hide()
		for effect: Node2D in _wine_hits.values():
			effect.stop()
		if _snatch_animation != null:
			_snatch_animation.stop()
		if _wurong!=null:_wurong.stop()
		if _sima_cutin!=null:_sima_cutin.stop()
		if _group_trick != null:
			_group_trick.stop()
		var ruleset: String = view.get("pc_identity_ruleset", "")
		if ruleset == C.PC_TAOYUAN_RULESET or C.has_delayed_zone(ruleset):
			if _target_rays != null:
				_target_rays.stop()
			for heal in _heal_nodes.values():
				heal.stop_and_hide()
			for seat: SourceSeat in _layout_seats:
				seat.stop_heal_feedback()
		for pool in [_counter_nodes, _lightning_nodes, _fire_nodes, _thunder_nodes, _fire_sha_nodes, _thunder_sha_nodes]:
			for effect in pool.values():
				effect.stop_and_hide()
		for seat: SourceSeat in _layout_seats:
			seat.stop_link_feedback()
	_sync_seat_status_effects()
	_sync_rank_notice(view)
	_sync_country_fierce(_fierce_arrival)


func _uses_native_zone_choices() -> bool:
	return true


func _use_inline_field_choices() -> bool:
	return false


func _sync_wei_dialogs() -> void:
	if not Country.Practice.has_wei_completion(_view.get("country_ruleset", "")):
		return
	var d: Dictionary = _view.decision
	var suppressed := _zone_picker_suppressed()
	if d.get("kind") in ["wei_qiao_board", "wu_mouduan_board"] and not _autoplay and not _view.replay:
		if _wei_field == null:
			_wei_field = CountryFieldMove.new()
			_wei_field.name = "CountryFieldMove"
			add_child(_wei_field)
			_wei_field.chosen.connect(_take_harvest_option)
		_wei_field.present(d, _view.players, _name, not suppressed)
	elif _wei_field != null and _wei_field._request >= 0:
		_wei_field.clear()
	if _wei_compare != null:
		_wei_compare.suppress(suppressed or _wei_board_open())


func _wei_board_open() -> bool:
	return _wei_field != null and _wei_field.visible


func _cover_played_with_wei(on: bool) -> void:
	if on:
		_played.hide()
	elif _wei_over_played and not _zone_picker_visible() and not (_harvest_panel != null and _harvest_panel.visible):
		_played.show()
	_wei_over_played = on


func _sync_pindian(last: int) -> void:
	if _view.replay and int(_view.replay_index) == 0:
		if _wei_compare != null:
			_wei_compare.reset()
		return
	var pending: Dictionary = _view.get("pindian", _view.get("pc_compare", {}))
	var outcome: Dictionary = {}
	for event: Dictionary in _view.events:
		if int(event.seq) > last and (event.kind in ["wei_pindian", "shu_pindian", "wu_pindian", "qun_pindian"]
				or (event.kind == "pindian" and event.has("native_compare_spell"))):
			outcome = event
	if not pending.is_empty() or not outcome.is_empty():
		if _wei_compare == null:
			_wei_compare = CountryPindian.new()
			_wei_compare.name = "CountryPindian"
			add_child(_wei_compare)
			_wei_compare.cleared.connect(_queue_actions)
			_wei_compare.chosen.connect(_send)
		if not pending.is_empty():
			_wei_compare.pending(pending, _name, _skill_name(String(pending.get("skill", ""))))
		else:
			var motion: bool = not _view.fast and (not _view.replay or _view.playing) and Prefs.live().motion == "full"
			_wei_compare.result(outcome, _name, motion, int(_view.revision), _skill_name(String(outcome.get("skill", ""))))
	elif _wei_compare != null:
		_wei_compare.observe_revision(int(_view.revision))
	if _wei_compare != null:
		_sync_compare_input()
	_queue_actions()


func _sync_compare_input() -> void:
	if _wei_compare == null: return
	var covered := _zone_picker_suppressed() or _wei_board_open() or _zone_picker_visible()
	_wei_compare.suppress(covered)
	_wei_compare.bind_input(_view.decision, _selected_id, _view.get("decision_clock", {}), not covered and not _autoplay and not _view.replay)


func _sync_fierce_caption() -> void:
	if _view.get("country_fierce", false):
		$Goal.text = Fierce.HINT
		$Goal.add_theme_color_override(&"font_color", Color("#d7c09c"))
		$Goal.add_theme_color_override(&"font_outline_color", Color("#302925"))
		$Goal.add_theme_constant_override(&"outline_size", 3)
		$HelpPopup/Text.text = Fierce.HINT


func _sync_country_fierce(entry := false) -> void:
	var active: bool = _view.get("country_fierce", false)
	if _country_fierce == null and active:
		_country_fierce = Fierce.new()
		_country_fierce.name = "CountryFierce"
		_country_fierce.intro_finished.connect(func() -> void: country_fierce_intro_finished.emit())
		U.fit(_country_fierce, self)
	if _country_fierce != null:
		_country_fierce.reconcile(active, active and _view.winner.is_empty()
			and not _settings_open and not _view.fast and (not _view.replay or _view.playing)
			and Prefs.live().motion == "full", entry)


func country_fierce_arrived() -> bool:
	return _fierce_arrival


func country_fierce_intro_running() -> bool:
	return _country_fierce != null and _country_fierce.intro_running()


func _sync_country_marks(view: Dictionary) -> void:
	if not Country.is_standard(view.get("country_ruleset", "")):
		if _country_marks != null:
			_country_marks.reset()
			_country_marks.hide()
		return
	if _country_marks == null:
		_country_marks = CountryMarks.new()
		_country_marks.name = "SourceCountryMarks"
		add_child(_country_marks)
		_country_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_country_marks.show()
	_country_marks.reconcile(view.players, -1 if view.events.is_empty() else int(view.events.back().seq))
	_position_country_marks()
	if not _mark_motion_allowed():
		_country_marks.stop()


func _position_country_marks() -> void:
	if _country_marks == null or not _country_marks.visible or _layout_seats.is_empty():
		return
	var origins := {}
	var units := {}
	for i in _seat_total:
		var panel := _layout_seats[i]
		var unit := panel.scale.x * (1.0 if i == 0 else 0.75)
		units[i] = unit
		if i == 0:
			# SelfPlayView:1637, above the hand at the left, not in the skill rail.
			var edge := _scroll.position
			# In 4:3 the sort/history move side by side above the hand.
			# Reserve that strip instead of painting counters on their buttons.
			for tool: Control in [$SortHand, $MatchHistory, _pc_phase]:
				var bounds := Rect2(tool.position, tool.size * tool.scale)
				if tool.visible and bounds.position.y < edge.y and bounds.end.y >= edge.y - 38.0 * unit:
					edge.x = maxf(edge.x, bounds.end.x)
			origins[i] = edge + Vector2(6.0, -37.0) * unit
		else:
			# OtherPlayerView:520–528, small row at the portrait's lower-left.
			var bottom := panel.position + Vector2(0.0, panel.size.y * panel.scale.y)
			var badge: Sprite2D = panel.paper._hand_badge
			var badge_at := get_global_transform().affine_inverse() * badge.get_global_transform()
			var badge_right := (badge_at * Vector2(badge.get_rect().end.x, 0)).x
			origins[i] = Vector2(maxf(bottom.x + 27.0 * unit, badge_right + 5.0 * unit), bottom.y - 38.0 * unit)
	_country_marks.position_rails(origins, units)


func _mark_motion_allowed() -> bool:
	return (not _view.is_empty() and not _view.fast and (not _view.replay or _view.playing)
		and Prefs.live().motion == "full" and not _played_obscured() and not _help.visible
		and not _zone_picker_visible() and not (_harvest_panel != null and _harvest_panel.visible))


func _set_source_motion() -> void:
	# A replaced table can still be queued for deletion while a preference
	# signal is dispatched. It no longer has a viewport to reflow against.
	if not is_inside_tree():
		return
	var motion: String = Prefs.live().motion
	_sync_trusteeship()
	_sync_yuanshou_switch()
	_row.lift_seconds = {"full": 0.15, "reduced": 0.08, "off": 0.0}[motion]
	for tile: Tile in _hand_tiles().get_children():
		tile.set_fuji_water_motion(not _country and motion == "full")
	_row.reflow()
	_played.set_motion(motion)
	if motion != "full":
		_pc_phase.reset_motion()
		_stop_source_card_effects()
		if _judge_panel != null:
			_judge_panel.suppress(_played_obscured(), true)
	_refresh_delay_motion()
	_sync_shield_paint(_can_show_public_impacts())
	_sync_seat_status_effects()
	_sync_country_fierce()
	_refresh_wuyi_hand()
	if motion != "full":
		for panel in _layout_seats:
			panel.present_wuyi_progress(panel._wuyi_progress_count, 0, true)


func _sync_wuyi_progress(view: Dictionary, previous_tail: int, had_view: bool) -> void:
	var animate: bool = (had_view and not view.fast and (not view.replay or view.playing)
		and Prefs.live().motion == "full" and view.winner.is_empty())
	var fresh := {}
	if animate:
		for event: Dictionary in view.events:
			if int(event.seq) > previous_tail and event.kind == "skill_progress" and event.get("skill") == "shi_wuyi":
				fresh[int(event.actor)] = int(event.amount)
	for i in _seat_total:
		var count: int = view.players[i].get("pc_wuyi_library", []).size()
		# Two types unlock quota index 3; three types unlock range index 2.
		# Only a new real use/response can animate; restoring a snapshot leaves a static marker.
		var play_index := BattleCues.wuyi_progress_index(count) if fresh.get(i, 0) == count else 0
		_layout_seats[i].present_wuyi_progress(count, play_index, not animate)


func _sync_wuyi_hand(view: Dictionary) -> void:
	var players: Array = view.get("players", [])
	_wuyi_hand_authorized = (not players.is_empty() and players[_local_seat(view)].get("pc_wuyi_hand_longlin", false)
		and String(view.get("winner", "")).is_empty() and not view.get("fast", false))
	_wuyi_hand_ticking = not view.get("replay", false) or view.get("playing", false)
	_refresh_wuyi_hand()


func _refresh_wuyi_hand() -> void:
	if not _wuyi_hand_authorized or Prefs.live().motion != "full":
		if _wuyi_hand != null:
			_wuyi_hand.hide()
			_wuyi_hand.queue_free()
			_wuyi_hand = null
		return
	if _wuyi_hand == null and not _wuyi_hand_missing:
		var effect := WuYiHand.new()
		if not effect.begin(size):
			effect.free()
			_wuyi_hand_missing = true
			return
		_wuyi_hand = effect
		add_child(effect)
		move_child(effect, _scroll.get_index()) # same canvas, immediately below the interactive cards.
	if _wuyi_hand != null:
		_place_wuyi_hand()
		_wuyi_hand.set_process(_wuyi_hand_ticking)


func _place_wuyi_hand() -> void:
	if _wuyi_hand != null:
		_wuyi_hand.place(size)


func _seat_motion_id(player: Dictionary) -> String:
	var skin: String = Prefs.live().skin_for(player.hero)
	# Native PickSkinDlg selects one skin ID. Its installed idle belongs to
	# the same image, not to a second, independently saved Liuli selection.
	return skin if Motion.can_present(player.hero, skin) else ""


func _independent_dynamic_slot(_player: Dictionary, _skin: String) -> bool:
	return true


func _sync_physical_sha_distance_preview() -> void:
	var rejected: Array = []
	var d: Dictionary = _view.get("decision", {})
	if (_selected_id >= 0 and _selected_effect == "sha" and _selected_skill.is_empty()
			and not _autoplay and _auto_input_clear() and d.get("kind") == "play"
			and _skill_input.mode.is_empty() and not _dao.active()):
		for op: Dictionary in d.options:
			if (op.action == "use" and int(op.card) == _selected_id and op.effective == "sha"
					and op.skill.is_empty() and op.has("pc_sha_distance_rejections")):
				rejected = op.pc_sha_distance_rejections
				break
	for i in range(1, mini(_seat_total, _view.get("players", []).size())):
		_layout_seats[i].present_sha_distance(_view.players[i].id in rejected)


func _sync_seat_status_effects() -> void:
	if _view.is_empty():
		return
	var allowed: bool = not _settings_open and not _pc_modal_open() and not _round_open() \
		and not _help.visible and _view.winner.is_empty()
	_sync_physical_sha_distance_preview()
	var animate: bool = Prefs.live().motion == "full" and allowed and not _view.fast
	var show_public: bool = allowed and not _view.fast and (not _view.replay or _view.playing) and (
		not _red_hold.is_stopped() or (_red_material >= 0 and _view.public_ordering_ids.has(_red_material)))
	var flame_motion: bool = animate and (not _view.replay or _view.playing)
	var military_signs: bool = _view.get("mode_id") == Army.EIGHT and not _country and not _round_open()
	var marks_live: bool = _country and not _view.replay and _view.winner.is_empty()
	var marks_usable: bool = (marks_live and allowed and not _autoplay and not _menu.visible
		and not _deck.visible and not _history_panel.visible)
	for i in _seat_total:
		var seat: Dictionary = _view.players[i]
		if _layout_seats[i].country_faces != null:
			_layout_seats[i].country_faces.set_marking_context(marks_live, marks_usable)
		_present_rescue_paint(i, _painted_hp(i), animate)
		_layout_seats[i].show_public_rongbei(seat.get("rongbei_spent") if military_signs and seat.alive else null)
		_layout_seats[i].set_flame_motion(flame_motion)
		_layout_seats[i].set_wuyi_portrait_motion(animate, flame_motion)
		var fuji_next: Array = seat.get("fuji_next", [])
		_layout_seats[i].set_fuji_portrait_motion(allowed and seat.alive and
			(fuji_next.has("sha") or fuji_next.has("shan")), flame_motion)
		# Restore only real linked seats from a published replay/room snapshot.
		# The live receipt, not the snapshot, requests the entrance track.
		_tempest_fx.sync_tingwei_chain(i, allowed and seat.alive and seat.get("linked", false),
			int(seat.get("pc_tingwei_link_source", -1)))
		_set_tingwei_link_art(i, _tempest_fx.is_tingwei_visible(i))
		var targeted: bool = show_public and seat.alive and _red_targets.has(i)
		var source_use: bool = show_public and seat.alive and i == _source_use_seat and not targeted
		_layout_seats[i].set_target_cues(allowed, targeted, _red_sequence if targeted else -1,
			_red_sequence if source_use else -1)


func _arrange_actions(bounds: Rect2) -> float:
	_action_bounds = bounds
	# Measure the real canvas. In ultranarrow ratios, wrap instead of letting
	# the desktop scale shrink controls to non-operable sizes.
	_action_scale = Vector2.ONE * maxf(1.0, MATCH_ACTIONS_MIN_PX / (Action.HEIGHT * _screen_unit()))
	_position_actions()
	return _flow.position.y


func _queue_actions() -> void:
	if not _flow_queued:
		_flow_queued = true
		_position_actions.call_deferred()


func _position_actions() -> void:
	_flow_queued = false
	if not is_inside_tree() or _action_bounds.size.x < 1.0:
		return
	# The opening strip owns this lane. Before any flow layout, leave
	# the inherited lane hidden so minimum_size_changed cannot loop.
	if _position_opening_hand():
		_flow.hide()
		_prompt.hide()
		_detail.hide()
		_response_band.hide()
		_self_timebar.bind_window({})
		_position_recent_lane()
		return
	# These replies sit above ordinary moving public cards, like SelectedAct.
	var d: Dictionary = _view.get("decision", {})
	_flow.z_index = PlayedStack.TRAVEL_Z + 1 if d.has("pc_powei_branches") or _counsel_spell(d) >= 0 else 0
	_sync_wei_dialogs()
	if _xiaoqiao_open() or _dao_modal_open() or _counsel_open() or _zhenwei_open() or _tanfeng_branches_open():
		_flow.hide()
		_detail.hide()
		_response_band.hide()
		_prompt.hide()
		_self_timebar.bind_window({})
		_sync_selected_act_hint({})
		return
	if (_zhen != null and _zhen.visible) or (_zhan_dialog != null and _zhan_dialog.visible):
		_flow.hide()
		_detail.hide()
		_response_band.hide()
		_prompt.hide()
		_self_timebar.bind_window({})
		_sync_selected_act_hint({})
		return
	if _weiyan != null and _weiyan.request >= 0:
		_flow.position.y = _weiyan.arrange(size, _auto_input_clear())
		_flow.hide()
		_detail.hide()
		_response_band.hide()
		_position_number_prompt(_weiyan.visible, _weiyan.scale.x)
		_position_recent_lane()
		return
	if _charge_amount != null and _charge_amount.request >= 0:
		_flow.position.y = _charge_amount.arrange(size, _auto_input_clear())
		_flow.hide()
		_detail.hide()
		_response_band.hide()
		_position_number_prompt(_charge_amount.visible, _charge_amount.scale.x)
		_position_recent_lane()
		return
	var limited := _flow.get_node_or_null("XiongZi_1") != null
	if limited or _selected_act_row():
		# SelectedAct is a full-canvas node; its row is not laid out with the normal action bar.
		var span := float(SelectedAct.GAP * (_flow.get_child_count() - 1))
		for button: Button in _flow.get_children():
			span += button.custom_minimum_size.x
		var scale_at := minf(size.x / 1334.0, size.y / 750.0)
		_flow.add_theme_constant_override("h_separation", SelectedAct.GAP)
		_flow.scale = Vector2.ONE * scale_at
		var height := 86.0 if limited else float(SelectedAct.HEIGHT)
		_flow.size = Vector2(span, height)
		var shift := 275.0 if limited else 0.0 # SelectedAct.lua:598–599, 1646 only.
		_flow.position = Vector2(maxf(0.0, (size.x - span * scale_at) * 0.5 - shift * scale_at),
			size.y - (SelectedAct.CENTER_FROM_BOTTOM + height * 0.5) * scale_at)
		_flow.show()
		_detail.hide()
		_response_band.hide()
		_position_prompt()
		_position_recent_lane()
		return
	var widest := 0.0
	for button: Button in _flow.get_children():
		widest = maxf(widest, button.get_combined_minimum_size().x)
	var at := _action_bounds
	var tight_harvest := _tight_harvest_response()
	if _compact_detail_gap > 0.0 and not _detail.text.is_empty() and not tight_harvest:
		# Keep action inputs clear of a complete-width, readable text line.
		if _view.get("decision", {}).has("card_use"):
			# The source group-trick prompt already says which response is
			# wanted. Reserve the released detail row for its public card.
			var skipped := not _wuxie_pass_id(_view.decision).is_empty()
			if not skipped:
				at.position.y = _detail.get_rect().end.y - at.size.y
			else:
				at.position.y -= _detail.size.y + _compact_detail_gap
		else:
			at.position.y -= _detail.size.y + _compact_detail_gap
	if tight_harvest:
		# In a portrait Wugu counter, use the redundant prompt lane and the
		# interior above the hand. Utility shortcuts resume on the next step.
		at.position.y = _scroll.position.y - 14.0 / _screen_unit() - at.size.y
	if _view.has("harvest") or _harvest_panel != null:
		$SortHand.visible = not tight_harvest
		$MatchHistory.visible = not tight_harvest
		if not _view.is_empty():
			$SkillArea.visible = not tight_harvest and _view.players[_local_seat()].alive and _view.winner.is_empty()
	var narrow := size.x * _screen_unit() < 320.0
	var borrow_response: bool = _view.get("decision", {}).get("kind") == "collateral_sha"
	var row_gap := 3.0 / _screen_unit() / _action_scale.y if narrow else 7.0
	_flow.add_theme_constant_override(&"v_separation", ceili(row_gap))
	if widest * _action_scale.x > at.size.x:
		# On the 9:20 preset a 3:1 confirm plate sits within a single
		# full-height column. Spend gutter width, never clip the button.
		at.position.x = minf(at.position.x, 6.0 / _screen_unit())
		at.size.x = size.x - 2.0 * at.position.x
	var width := floorf(at.size.x / _action_scale.x)
	var normal_gap := 13
	var cancel := _flow.get_node_or_null("ClearSelection") as Button
	var pass_button := _flow.get_node_or_null("Action_pass") as Button
	var skip := _flow.get_node_or_null("SkipCurrentWuxie") as Button
	if skip != null and pass_button != null:
		var confirm := _flow.get_node_or_null("ConfirmAction") as Button
		var side: float = Action.HEIGHT * 160.0 / 76.0
		var one_row := ceili(side) * 2.0 + confirm.get_combined_minimum_size().x + normal_gap * 2.0
		if cancel == null and width < one_row:
			# Fit the two secondary plates side by side under Confirm while
			# keeping their full hit height, even in the 9:20 game rectangle.
			normal_gap = 6
			var half := floorf((width - normal_gap) * 0.5)
			var button_width := clampf(half, Action.HEIGHT, ceili(side))
			skip.custom_minimum_size.x = button_width
			pass_button.custom_minimum_size.x = button_width
			_flow.move_child(skip, pass_button.get_index() - 1 if skip.get_index() < pass_button.get_index() else pass_button.get_index())
		else:
			skip.custom_minimum_size.x = ceili(side)
			pass_button.custom_minimum_size.x = ceili(side)
			_flow.move_child(skip, 0)
	if cancel != null and pass_button != null:
		# Two short secondary actions can share the next line. Tighten only
		# those plates; keep the physical 44px height and readable text.
		var secondary_gap := 6
		var half := floorf((width - secondary_gap) * 0.5)
		var side := ceili(Action.HEIGHT * 160.0 / 76.0)
		var short_width := float(side) if width >= 2 * side + normal_gap else maxf(half, 74.0)
		cancel.custom_minimum_size.x = short_width
		pass_button.custom_minimum_size.x = short_width
		if short_width < side:
			normal_gap = secondary_gap
	if _flow.get_node_or_null("CountryCounterSingle") != null:
		var scope_width := 38.0 * maxi(0, _flow.get_child_count() - 1)
		for button: Button in _flow.get_children():
			scope_width += button.get_combined_minimum_size().x
		if scope_width <= width:
			normal_gap = 38 # UIGameBaseDlg:957/980/996, 200px centers and 162px plates.
	if _flow.get_theme_constant("h_separation") != normal_gap:
		_flow.add_theme_constant_override("h_separation", normal_gap)
	var tallest := 0.0
	var filled := 0.0
	var height := 0.0
	for button: Button in _flow.get_children():
		var metrics := button.get_combined_minimum_size()
		var sep := float(normal_gap) if filled > 0.0 else 0.0
		if filled > 0.0 and filled + sep + metrics.x > width:
			height += tallest + ceili(row_gap)
			tallest = 0.0
			filled = 0.0
			sep = 0.0
		filled += metrics.x + sep
		tallest = maxf(tallest, metrics.y)
	height = maxf(_action_bounds.size.y / _action_scale.y, height + tallest)
	_flow.scale = _action_scale
	_flow.position = Vector2(at.position.x, at.end.y - height * _action_scale.y)
	_flow.size = Vector2(width, height)
	if _gift_help != null and _gift_help.visible:
		_gift_help.reanchor()
	var fire_response: bool = _view.get("decision", {}).get("kind") in ["fire_show", "fire_pay"]
	var hide_redundant_detail: bool = (tight_harvest or (narrow and (borrow_response or fire_response)) or (_compact_detail_gap > 0.0
		and _view.get("decision", {}).has("card_use") and _wuxie_pass_id(_view.decision).is_empty()))
	var decision:Dictionary=_view.get("decision",{})
	_flow.visible = not _weipo_open() and not _sun_modal_open() and not _fanjian_open() and not _yanhui_open() and not _wei_board_open() and (not _zone_picker_visible() or decision.get("kind") in CountryAction.PRIVATE_READS or (_skill_private_hand(decision) and not decision.has("private_card_action")))
	_detail.visible = not _weipo_open() and not _skill_input.choosing_basic() and not _fanjian_open() and not _yanhui_open() and not hide_redundant_detail and not _zone_picker_visible() and not _wei_board_open()
	if hide_redundant_detail or _skill_input.choosing_basic():
		_response_band.hide()
	elif _view.get("decision", {}).get("kind") == "counter":
		_response_band.show()
	# Resize the action area upwards only. The response band and hand don't
	# need to move when the container adds a row.
	_position_prompt()
	_position_recent_lane()


func _position_opening_hand() -> bool:
	var d: Dictionary = _view.get("decision", {})
	var live: bool = _view.get("mode_id") == Army.EIGHT and d.get("kind") == "opening_hand" \
		and int(d.get("actor", -1)) == 0 and not _view.get("replay", false) and not _autoplay
	if not live:
		if _opening_hand_strip != null:
			_opening_hand_strip.bind_request({}, {})
		return false
	if _opening_hand_strip == null:
		_opening_hand_strip = OpeningHandStrip.new()
		_opening_hand_strip.submitted.connect(_submit_opening_hand)
		add_child(_opening_hand_strip)
		move_child(_opening_hand_strip, _prompt.get_index())
	_opening_hand_strip.bind_request(d, _view.get("decision_clock", {}))
	var hand: Array = _view.get("hand", [])
	var clip := _hand_viewport()
	var hand_right := clip.position.x
	for shown: Dictionary in hand:
		var face := _visible_hand_face(int(shown.id), clip)
		if face.has_area():
			hand_right = maxf(hand_right, minf(face.end.x, clip.end.x))
	var profile := C.player_profile(_view.players[_local_seat()])
	_opening_hand_strip.bind_score(hand, int(profile.get("native_id", -1)))
	_opening_hand_strip.arrange(size, _scroll.position.y, hand_right, _screen_unit())
	return true


func _submit_opening_hand(option: String, request: int, revision: int) -> void:
	if not _auto_input_clear() or _autoplay:
		return
	var d: Dictionary = _view.get("decision", {})
	if d.get("kind") == "opening_hand" and int(d.get("request_id", -1)) == request and int(d.get("revision", -1)) == revision:
		_send(option, request, revision)


func _position_prompt() -> void:
	if _weipo_open():
		# GameDialogLogic L232–243 moves OperateTip into the open dialog.
		# SelfPlayView keeps its original turn clock behind the dialog.
		_prompt.hide()
		_place_native_timebar(true)
		_sync_selected_act_hint({})
		return
	_prompt.visible = not _sun_modal_open() and not _skill_input.choosing_basic() and not _fanjian_open() and not _yanhui_open() and not _harvest_owns_prompt() and not _zone_picker_visible() and not _wei_board_open() and not _view.get("decision", {}).has("pc_compare") and not _view.get("decision", {}).has("pc_tingwei_choice") and not _view.get("decision", {}).has("pc_sifeng_distribution")
	var unit := _screen_unit()
	var gap := maxf(4.0, 2.0 / unit)
	var pad := minf(size.x * edge_inset_ratio, 21.0 / unit)
	var width := maxf(1.0, size.x - pad * 2.0)
	var local_floor := 0.0
	for i in range(1, _seat_total):
		var panel := _layout_seats[i]
		local_floor = maxf(local_floor, panel.position.y + panel.size.y * panel.scale.y)
	var line_bottom := _flow.position.y - gap
	var room := maxf(1.0, line_bottom - local_floor - 0.5 / unit)
	var decision: Dictionary = _view.get("decision", {})
	# Source OperateTip sits in the hand lane. Use the free strip below
	# buttons when it fits; the response/detail line keeps its own row.
	var picker: bool = decision.has("gift_picker") or decision.has("pc_hand_page") or decision.has("zhouyu_form") or ZhenDialog.matches(decision) or not ZhanDialog.stage(decision).is_empty() or not _skill_input.mode.is_empty() or SelectedAct.matches(decision) or decision.has("pc_zhongyong_choice") or _counsel_spell(decision) >= 0 or decision.get("pc_labeled_options", false) or decision.has("pc_powei_branches")
	var optional_draw := _is_source_yingzi(decision)
	if (decision.get("kind") == "play" or picker or optional_draw) and _detail.text.is_empty() and (size.x / size.y >= compact_aspect or picker):
		var under_buttons := _flow.position.y + _flow.size.y * _action_scale.y + gap
		var above_hand := _scroll.position.y - gap
		if picker or above_hand - under_buttons >= _source_prompt_font.get_height(_prompt_points) + PROMPT_PAD_PX / unit:
			line_bottom = above_hand
			room = maxf(1.0, above_hand - under_buttons)
	var fire_response: bool = decision.get("kind") in ["fire_show", "fire_pay"]
	var wine_rescue: bool = decision.get("kind") == "rescue" and decision.options.any(
		func(o: Dictionary) -> bool: return o.effective == "jiu")
	if _skill_input.mode != "virtual_basic" and (decision.get("kind") in ["counter", "dodge", "collateral_sha"] or fire_response or wine_rescue):
		_prompt.text = _make_prompt(decision)
	var sha_prompt: bool = decision.has("nature") or (_selected_effect == "sha"
		and _view.get("pc_identity_ruleset") in [C.PC_ELEMENTAL_SHA_RULESET, C.PC_WINE_RULESET, C.PC_MILITARY_RULESET])
	var tiny: bool = (wine_rescue or decision.has("card_use") or decision.get("kind") == "collateral_sha" or fire_response
		or _selected_effect in ["jiedao", "huogong", "tiesuo"] or sha_prompt) and size.x * unit < 260.0
	# The retail font has already-thin calligraphy. Use a native CJK sans
	# for this one tiny functional prompt, not for cards, buttons or the HUD.
	var face: Font = _source_prompt_font
	if tiny:
		if _tiny_response_font == null:
			_init_tiny_response_font()
		face = _tiny_response_font
	if _prompt.get_theme_font(&"font") != face:
		_prompt.add_theme_font_override(&"font", face)
	var ink := Color.WHITE if tiny else BoardArt.INK
	if _prompt.get_theme_color(&"font_color") != ink:
		_prompt.add_theme_color_override(&"font_color", ink)
	var outline_size := maxi(2, roundi(3.0 * minf(size.y / 860.0, 1.0)))
	if _prompt.get_theme_constant(&"outline_size") != outline_size:
		_prompt.add_theme_constant_override(&"outline_size", outline_size)
	var points := _prompt_points
	var line_h := face.get_height(points)
	var lines := 2 if room >= line_h * 2.0 + 2.0 else 1
	if lines == 1 and face.get_string_size(_prompt.text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > width - 6.0:
		var min_points := ceili(12.5 / unit)
		while points > min_points and face.get_string_size(_prompt.text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > width - 6.0:
			points -= 1
	_prompt.add_theme_font_size_override(&"font_size", points)
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if lines == 2 else TextServer.AUTOWRAP_OFF
	_prompt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_prompt.max_lines_visible = lines
	var text_h := face.get_height(points)
	if lines == 2 and face.get_string_size(_prompt.text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > width - 6.0:
		text_h *= 2
	var h := minf(room, text_h + (1.0 if size.x * unit < 320.0 else PROMPT_PAD_PX) / unit)
	place_rect(_prompt, Rect2(pad, line_bottom - h, width, h))
	_place_native_timebar()
	_sync_yingzi_hint()
	_sync_selected_act_hint(decision)


func _position_number_prompt(showing: bool, fit: float) -> void:
	# OperateTip:135–136, PlayCardUI timebar: native y=185 and y=187,
	# independent of both the localized text width and the staged costs.
	_prompt.visible = showing
	_self_timebar.bind_window(_view.get("decision_clock", {}) if showing else {})
	if not showing: return
	var bar := SelfTimeBar.DESIGN * fit
	_self_timebar.scale = Vector2.ONE * fit
	_self_timebar.position = Vector2((size.x - bar.x) * 0.5, size.y - (187.0 * fit + bar.y))
	var points := maxi(1, roundi(26 * fit))
	var height_at := maxf(bar.y, _source_prompt_font.get_height(points))
	_prompt.add_theme_font_override("font", _source_prompt_font)
	_prompt.add_theme_font_size_override("font_size", points)
	_prompt.add_theme_color_override("font_color", Color("#fff0da"))
	_prompt.add_theme_constant_override("outline_size", maxi(1, roundi(3 * fit)))
	_prompt.autowrap_mode = TextServer.AUTOWRAP_OFF
	_prompt.max_lines_visible = 1
	place_rect(_prompt, Rect2(0, _self_timebar.position.y + bar.y * 0.5 - height_at * 0.5 + 2 * fit, size.x, height_at))
	_sync_yingzi_hint()
	_sync_selected_act_hint(_view.decision)


func _sync_yingzi_hint() -> void:
	var showing := _prompt.visible and _prompt.text == YINGZI_PROMPT
	if not showing:
		if _yingzi_hint != null:
			_yingzi_hint.hide()
			_prompt.self_modulate.a=1
		return
	if _yingzi_hint == null:
		_yingzi_hint = RichTextLabel.new()
		_yingzi_hint.name = "NativeYingZiHint"
		_yingzi_hint.mouse_filter = MOUSE_FILTER_IGNORE
		_yingzi_hint.scroll_active = false
		_yingzi_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_yingzi_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_yingzi_hint.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		_yingzi_hint.bbcode_enabled = true
		# TxtManager.getTipSpellName colors the bare skill name; no brackets.
		_yingzi_hint.text = "你可发动[color=#8ffff6]英姿[/color]，多摸1张牌"
		_prompt.add_child(_yingzi_hint)
		_yingzi_hint.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_yingzi_hint.add_theme_font_override("normal_font",_prompt.get_theme_font("font"))
	_yingzi_hint.add_theme_font_size_override("normal_font_size",_prompt.get_theme_font_size("font_size"))
	_yingzi_hint.add_theme_color_override("default_color",_prompt.get_theme_color("font_color"))
	_yingzi_hint.add_theme_color_override("font_outline_color",Color("382e25"))
	_yingzi_hint.add_theme_constant_override("outline_size",3)
	_prompt.self_modulate.a=0
	_yingzi_hint.show()


func _selected_act_row() -> bool:
	return _flow.get_node_or_null("JieFanJian_reveal") != null or _flow.get_node_or_null("MouFanJian_guess_same") != null or (
		_flow.get_child_count() > 0 and (String(_flow.get_child(0).name).begins_with("ShiZhouAct_") or
				String(_flow.get_child(0).name).begins_with("ZhenFengStart_") or
				String(_flow.get_child(0).name).begins_with("NativeOption_") or
				_flow.get_child(0).name == &"PoweiDamageChoice" or
				_flow.get_child(0).name == &"ZaiQiAnswerDraw" or
				_flow.get_child(0).name == &"JingTu_stupa_black"))


static func _is_cuifeng_offer(d: Dictionary) -> bool:
	return d.get("kind") == "pc_native_shi_zhaoyun_choice" and d.get("stage") == "cui_offer" and d.get("effect") == "shi_cuifeng"


func _sync_selected_act_hint(d: Dictionary) -> void:
	var named_skill: bool = _is_jichou(d, "jichou_menu") or d.has("pc_zhongyong_choice") or d.has("pc_zai_answer") or d.has("zhouyu_form") or ZhenDialog.matches(d) or (d.has("weiyan_form") and d.stage == WeiYanForm.OPTIONS) or d.has("pc_hand_page") or d.has("pc_portrait_action") or _counsel_spell(d) >= 0 or d.get("pc_labeled_options", false) or d.has("pc_powei_branches")
	var zhan_tip := not ZhanDialog.stage(d).is_empty()
	var cuifeng_tip := _is_cuifeng_offer(d)
	var chenshi_tip: bool = d.get("pc_chenshi_gift", false)
	if not _prompt.visible or (not named_skill and not zhan_tip and not cuifeng_tip and not chenshi_tip and not _selected_act_row()):
		if _selected_act_tip != null and _selected_act_tip.visible:
			_selected_act_tip.hide()
			if _yingzi_hint == null or not _yingzi_hint.visible: _prompt.self_modulate.a = 1
		return
	if _selected_act_tip == null:
		_selected_act_tip = RichTextLabel.new()
		_selected_act_tip.name = "NativeJieFanjianHint"
		_selected_act_tip.mouse_filter = MOUSE_FILTER_IGNORE
		_selected_act_tip.scroll_active = false
		_selected_act_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_selected_act_tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_selected_act_tip.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		_prompt.add_child(_selected_act_tip)
		_selected_act_tip.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_selected_act_tip.clear()
	if zhan_tip or cuifeng_tip:
		var left := _prompt.text
		for word: String in ["摧锋", "决斗"] if cuifeng_tip else ["战烈", "杀"]:
			var at := left.find(word)
			if at < 0: continue
			_selected_act_tip.add_text(left.left(at))
			_selected_act_tip.push_color(Color("#8ffff6"))
			_selected_act_tip.add_text(word)
			_selected_act_tip.pop()
			left = left.substr(at + word.length())
		_selected_act_tip.add_text(left)
	elif chenshi_tip:
		# ChenShi L61–72 uses TxtManager:getTipCharacterName for the
		# receiver name, not the skill title or a second confirmation row.
		var owner := String(d.get("pc_chenshi_owner", ""))
		var at := _prompt.text.find(owner) if not owner.is_empty() else -1
		if at >= 0:
			_selected_act_tip.add_text(_prompt.text.left(at))
			_selected_act_tip.push_color(Color("#b5ff90"))
			_selected_act_tip.add_text(owner)
			_selected_act_tip.pop()
			_selected_act_tip.add_text(_prompt.text.substr(at + owner.length()))
		else:
			_selected_act_tip.add_text(_prompt.text)
	elif named_skill:
		var skill := _skill_name(String(d.effect))
		var at := _prompt.text.find(skill) if not skill.is_empty() else -1
		if at < 0:
			_selected_act_tip.add_text(_prompt.text)
		else:
			_selected_act_tip.add_text(_prompt.text.left(at))
			_selected_act_tip.push_color(Color("#8ffff6"))
			_selected_act_tip.add_text(skill)
			_selected_act_tip.pop()
			_selected_act_tip.add_text(_prompt.text.substr(at + skill.length()))
	else:
		_selected_act_tip.push_color(Color("#b5ff90"))
		_selected_act_tip.add_text(_name(int(d.source)))
		_selected_act_tip.pop()
		var mou := SelectedAct.mou_fanjian(d)
		_selected_act_tip.add_text("发动了" if mou else "发动")
		_selected_act_tip.push_color(Color("#8ffff6"))
		_selected_act_tip.add_text("反间")
		_selected_act_tip.pop()
		_selected_act_tip.add_text("且扣置了一张牌，你须选择一项，然后获得此牌" if mou else "，请选择1项")
	_selected_act_tip.add_theme_font_override("normal_font", _prompt.get_theme_font("font"))
	_selected_act_tip.add_theme_font_size_override("normal_font_size", _prompt.get_theme_font_size("font_size"))
	_selected_act_tip.add_theme_color_override("default_color", _prompt.get_theme_color("font_color"))
	_selected_act_tip.add_theme_color_override("font_outline_color", Color("#382e25"))
	_selected_act_tip.add_theme_constant_override("outline_size", 3)
	_prompt.self_modulate.a = 0
	_selected_act_tip.show()


static func _is_source_yingzi(d: Dictionary) -> bool:
	return d.get("kind")=="pc_hero_skill" and d.get("effect")=="yingzi"


func _place_native_timebar(tip_in_dialog := false) -> void:
	if _self_timebar == null: return
	var w: Dictionary = _view.get("decision_clock",{})
	if (not _prompt.visible and not tip_in_dialog) or _xiaoqiao_open() or _autoplay or _view.get("replay",false) or _round_open() or _settings_open \
			or _skill_input.zone_peer >= 0 or _skill_input.choosing_basic() or CuifuDress.owns_reply_clock(_view.get("decision", {})) \
			or _view.get("decision", {}).has("pc_tingwei_choice") or _view.get("decision", {}).has("pc_sifeng_distribution") \
		or _view.get("decision", {}).has("pc_deck_order") or _view.get("decision", {}).has("pc_magic_declare") or _jichou_palette_visible() \
			or (_view.get("decision", {}).get("pc_skill_zone", {}).get("clock", false) and _zone_ready(_view.decision)):
		w={}
	_self_timebar.bind_window(w)
	if not _self_timebar.visible: return
	var factor := minf(size.x/1334.0,size.y/750.0)
	var bar := SelfTimeBar.DESIGN*factor
	var points := maxi(1,roundi(26.0*factor))
	_prompt.add_theme_font_size_override(&"font_size",points)
	_prompt.add_theme_constant_override(&"outline_size",maxi(1,roundi(3*factor)))
	var label_h := maxf(bar.y,_source_prompt_font.get_height(points))
	var half := label_h*0.5
	var min_center := _flow.position.y+_flow.size.y*_action_scale.y+2*factor+half
	var max_center := _scroll.position.y-12*factor-half
	var midpoint := clampf(size.y-(187.0+13.5)*factor,min_center,maxf(min_center,max_center))
	_self_timebar.scale=Vector2.ONE*factor
	_self_timebar.position=Vector2((size.x-bar.x)/2,midpoint-bar.y/2)
	# OperateTip CENTER_BOTTOM y=185, bar CENTER_BOTTOM y=187 in source coordinates.
	place_rect(_prompt,Rect2(4.0*factor,midpoint-half+2*factor,size.x-8.0*factor,label_h))


static func _init_tiny_response_font() -> void:
	_tiny_response_font = SystemFont.new()
	_tiny_response_font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "PingFang SC"])
	_tiny_response_font.font_weight = 600


func _arrange_recent(_bounds: Rect2, face: Vector2, _gap: float) -> void:
	# Reflow once after the source buttons and prompt settle.
	_played_fit = clampf(face.y / hand_card_size.y, 0.64, 0.97)


func _position_recent_lane() -> void:
	if _layout_seats.is_empty() or size.y < 1.0:
		return
	var u := _screen_unit()
	var gap := maxf(7.0, 4.0 / u)
	var vertical_gap := maxf(2.0, 1.5 / u) if size.x * u < 320.0 else gap
	var inset := maxf(gap, size.x * 0.027)
	var left := inset
	var right := size.x - inset
	var top := gap
	var seat_floor := top
	var compact := size.x / size.y < compact_aspect
	var narrow := size.x * u < 320.0
	var tight := compact and narrow and _seat_total == 4
	var army := Army.MODES.has(_view.get("mode_id", military_preview_mode))
	# UIDelayJudgeSkillDlg is anchored at display.cx, display.cy + 80
	# (Cocos y-up). Only portraits crossing that center can push it down.
	var delayed_width := minf(size.x * 0.48, 655.0 * _played_fit)
	var delayed_left := (size.x - delayed_width) * 0.5
	var delayed_right := delayed_left + delayed_width
	var delayed_top := gap
	_place_judgment_marks()
	_position_country_marks()
	for i in range(1, _seat_total):
		var seat: SourceSeat = _layout_seats[_seat_at_layout(i)] if army else _layout_seats[i]
		var bounds := Rect2(seat.position, seat.size * seat.scale)
		if army:
			# The seat control extends past the portrait for badges and
			# pointer hitboxes. It is not the physical boundary of the table.
			var frame := seat.native_frame_rect()
			bounds = Rect2(seat.position + frame.position * seat.scale, frame.size * seat.scale)
		if bounds.end.x > delayed_left and bounds.position.x < delayed_right:
			delayed_top = maxf(delayed_top, bounds.end.y + vertical_gap)
		seat_floor = maxf(seat_floor, bounds.end.y + vertical_gap)
		if (army and i > 1 and i < _seat_total - 1) or (not army and (
				(compact and not tight) or _seat_total == 2 or i == 2 or (_seat_total == 6 and i in [3, 4]))):
			top = maxf(top, bounds.end.y + vertical_gap)
		elif army:
			if bounds.get_center().x < size.x * 0.5:
				left = maxf(left, bounds.end.x + gap)
			else:
				right = minf(right, bounds.position.x - gap)
		elif i == 1:
			right = minf(right, bounds.position.x - gap)
		else:
			left = maxf(left, bounds.end.x + gap)
	var limit := minf(_prompt.position.y, _flow.position.y) - vertical_gap
	if army and not narrow:
		# Empty prompt/flow controls keep a previous request's geometry.
		# Only visible content can claim room above the hand.
		limit = _scroll.position.y - vertical_gap
		if _prompt.visible and not _prompt.text.is_empty():
			limit = minf(limit, _prompt.position.y - vertical_gap)
		if _flow.visible and _flow.get_child_count() > 0:
			limit = minf(limit, _flow.position.y - vertical_gap)
		# Keep an actual card face in the central slot on wide screens.
		# Favor exposing the lower, non-interactive edge of a side seat
		# over making every moving face each turn effectively invisible.
		var min_lane := minf(Tile.FACE.y * _played_fit * PlayedStack.SIZE_SCALE, 87.0 / u)
		top = minf(top, maxf(gap, limit - min_lane))
	if _wei_board_open():
		if compact:
			left = inset
			right = size.x - inset
			top = seat_floor
		var bottom := _scroll.position.y - vertical_gap
		_wei_field.arrange(Rect2(left, top, maxf(1.0, right - left), maxf(1.0, bottom - top)))
		_cover_played_with_wei(true)
		return
	_sync_compare_input()
	if _wei_compare != null and not _wei_compare._entry.is_empty() and not _zone_picker_visible() \
			and not (_harvest_panel != null and _harvest_panel.visible):
		_wei_compare.arrange(Rect2(left, top, maxf(1.0, right - left), maxf(1.0, limit - top)), u, size)
		if _wei_compare.visible:
			_cover_played_with_wei(true)
			return
	_cover_played_with_wei(false)
	if _zone_picker_visible():
		if compact:
			left = inset
			right = size.x - inset
			top = seat_floor
		limit = minf(_flow.position.y if _view.decision.kind in CountryAction.PRIVATE_READS else _action_bounds.end.y, _scroll.position.y) - vertical_gap
		if _zone_picker._ordinary_choice:
			limit = _scroll.position.y - vertical_gap # hidden action buttons reserve no space
		_zone_picker.arrange(Rect2(left, top, maxf(1.0, right - left), maxf(1.0, limit - top)), u, size)
		_played.hide()
		return
	if _harvest_panel != null and _harvest_panel.visible:
		if compact:
			top = seat_floor
			left = 3.0 / u
			right = size.x - left
		# On the desktop the harvest tray owns the prompt; invisible
		# action rows must not take almost a card's height from the tray.
		if _harvest_owns_prompt() and (not army or narrow):
			limit = (_action_bounds.end.y if _flow.get_child_count() == 0 else _flow.position.y) - vertical_gap
		_harvest_panel.arrange(size, Rect2(left, top, maxf(1.0, right - left), maxf(1.0, limit - top)), u)
		return
	if narrow and _view.get("decision", {}).has("card_use"):
		# Fit from an integer pixel boundary above the text. Do not let a
		# public card that just moved from a seat paint across the prompt.
		limit -= 5.0 / u
	if tight and _view.has("fire_reveal"):
		left = inset
		right = size.x - inset
		top = seat_floor
	var available := maxf(1.0, limit - top)
	var extent := minf(available, Tile.FACE.y * _played_fit * PlayedStack.SIZE_SCALE)
	if tight and _view.has("fire_reveal"):
		extent = minf(available, maxf(extent, PlayedStack.REVEAL_FACE_PX / u))
	if _delay_panel != null and _delay_panel.has_display():
		if army and delayed_width * u >= 380.0 and (limit - delayed_top) * u >= 105.0:
			var room := Rect2(delayed_left, delayed_top, delayed_width, limit - delayed_top)
			_delay_panel.arrange(room, u, _played_fit, size.y * 0.5 - 80.0 * _played_fit)
			var panel: Rect2 = _delay_panel.get_rect()
			var below := panel.end.y + vertical_gap
			if limit - below >= PlayedStack.MIN_FACE_PX / u:
				_played.set_lane(Rect2(left, below, right - left, minf(extent, limit - below)), u, _played_fit)
				return
			var side := panel.end.x + vertical_gap
			if right - side >= 140.0 / u:
				_played.set_lane(Rect2(side, top, right - side, extent), u, _played_fit)
				return
		var band_top := seat_floor if tight and limit - seat_floor >= 47.0 / u else top
		var band_left := inset if tight else left
		var band_right := size.x - inset if tight else right
		var reserve := minf(maxf(1.0, limit - band_top), (46.0 / u if narrow else maxf(223.0 * _played_fit, 148.0 / u)))
		if army and not narrow and band_right - band_left >= 360.0 / u \
				and limit - band_top < reserve + vertical_gap + minf(extent, 105.0 / u):
			# A judgment can persist while new cards are played. Share the
			# width instead of creating a 19px stack under its result rail.
			var judge_width := minf((band_right - band_left) * 0.34, 218.0 / u)
			var stack_left := band_left + judge_width + vertical_gap
			_delay_panel.arrange(Rect2(band_left, band_top, judge_width, available), u, _played_fit)
			_played.set_lane(Rect2(stack_left, band_top, band_right - stack_left, extent), u, _played_fit)
			return
		if not narrow:
			reserve = minf(reserve, maxf(1.0, available - vertical_gap - (PlayedStack.MIN_FACE_PX + 8.0) / u))
		_delay_panel.arrange(Rect2(band_left, band_top, maxf(1.0, band_right - band_left), reserve), u, _played_fit)
		top = minf(limit - 1.0, band_top + reserve + vertical_gap)
		extent = minf(extent, maxf(1.0, limit - top))
		var y := clampf(size.y * 0.5 - extent * 0.5, top, maxf(top, limit - extent))
		_played.set_lane(Rect2(left, y, maxf(1.0, right - left), extent), u, _played_fit)
		return
	if _judge_panel != null and _judge_panel.result_active():
		var band_left := left
		var band_right := right
		var band_room := available
		if tight and (limit - seat_floor) * u >= PlayedStack.MIN_FACE_PX:
			# Below the last portrait all the screen width is usable.
			band_left = inset
			band_right = size.x - inset
			band_room = limit - seat_floor
		if narrow and band_room * u >= 65.0 and (band_right - band_left) * u >= 151.0:
			# On this canvas even a large empty center is too narrow for the
			# wide artwork + title rail; prefer the full-width readable band.
			var h := 34.0 / u
			var row_y := maxf(limit - band_room + h + vertical_gap, limit - extent)
			_judge_panel.arrange(Rect2(band_left, row_y - vertical_gap - h, band_right - band_left, h), u, _played_fit)
			_played.set_lane(Rect2(left, row_y, right - left, minf(extent, limit - row_y)), u, _played_fit)
			return
		if (narrow or available * u < 110.0) and (band_right - band_left) * u >= 151.0:
			# Phones have more room side-by-side here than in two tiny rows.
			# Keep the usual full face height in the public-card lane.
			var width := minf(180.0 / u, (band_right - band_left) * 0.57)
			var split := band_left + width + vertical_gap
			var band := minf(band_room, 39.0 / u)
			var card_h := minf(extent, band_room)
			_judge_panel.arrange(Rect2(band_left, limit - band, width, band), u, _played_fit)
			_played.set_lane(Rect2(split, limit - card_h, band_right - split, card_h), u, _played_fit)
			return
		var reserve := available * (0.53 if compact else 0.62)
		var row_gap := minf(vertical_gap, available * 0.03)
		reserve = minf(reserve, maxf(1.0, available - row_gap - PlayedStack.MIN_FACE_PX / u))
		var center_space := maxf(1.0, available - reserve - row_gap)
		var row_h := minf(extent, center_space)
		var mid := size.x * 0.5
		# Preserve source centering when the window has side seats.
		var half := minf(mid - left, right - mid)
		_judge_panel.arrange(Rect2(mid - half, top, maxf(1.0, half * 2.0), reserve), u, _played_fit)
		_played.set_lane(Rect2(left, limit - row_h, maxf(1.0, right - left), row_h), u, _played_fit)
		return
	var at := clampf(size.y * 0.5 - extent * 0.5, top, maxf(top, limit - extent))
	_played.set_lane(Rect2(left, at, maxf(1.0, right - left), extent), u, _played_fit)


func _refresh_recent() -> void:
	_played_hand_starts.clear()
	var motion: String = Prefs.live().motion
	if motion == "full" and not _played_obscured() and not _view.fast and (not _view.replay or _view.playing):
		# In Arena.apply_view this runs before the local hand reconciles the
		# new state. Read just the shown ID's former visible tile, not the
		# layout of an opponent's hand or any hidden cards.
		var clip := _hand_viewport()
		for e: Dictionary in _view.events:
			if int(e.seq) <= _played._tail or int(e.get("actor", -1)) != _local_seat() or not PlayedStack.public_face(e, _seat_total):
				continue
			var id:=PlayedStack.shown_material_id(e)
			if id<0:continue # 仁德／神速等纯虚拟牌有公开牌面，却没有手牌起点。
			var face := _drag_drop_face if id == _drag_drop_card else _visible_hand_face(id, clip)
			if face.has_area():
				_played_hand_starts[id] = face


func _played_obscured() -> bool:
	return _settings_open or _pc_modal_open() or _round_open()


func public_arrival_pending() -> bool:
	return not _played_obscured() and ((is_instance_valid(_played) and _played.public_arrival_pending())
		or (is_instance_valid(_draw_motion) and _draw_motion.arrival_pending()))


func _offer_result(view: Dictionary) -> void:
	if view.winner.is_empty():
		if _result_waiting:
			_result_waiting = false
			_result_generation += 1
		return
	if (_result.visible or view.fast or (view.replay and not view.playing)
			or Prefs.live().motion != "full" or _played_obscured()):
		_result_waiting = false
		super._offer_result(view)
		return
	if not _result_waiting:
		_result_generation += 1
		_result_waiting = true


func _finish_after_public_arrival(generation: int) -> void:
	if generation != _result_generation or not _result_waiting or not is_inside_tree():
		return
	# Only the public visual is delayed; the terminal snapshot and action
	# lock already took effect synchronously inside apply_view.
	var started := Time.get_ticks_msec()
	var have_impact: bool = _view.events.any(func(event: Dictionary) -> bool:
		return event.kind == "death" and int(event.seq) >= _played._tail - 4)
	while is_inside_tree() and _result_waiting and generation == _result_generation \
			and (public_arrival_pending() or _impact_drain_active) \
			and Time.get_ticks_msec() - started < PUBLIC_EFFECT_MAX_WAIT_MS + 250 * _seat_total:
		await get_tree().process_frame
	if have_impact and is_inside_tree() and Prefs.live().motion == "full":
		await get_tree().create_timer(0.18).timeout
	if generation != _result_generation or not _result_waiting or not is_inside_tree():
		return
	_result_waiting = false
	super._offer_result(_view)
	if not delay_original_pc_finish_cue():
		var sound := finish_sound_path()
		if not sound.is_empty():
			menu_sound_requested.emit("pc_finish_fail" if sound.ends_with("Fail.mp3") else "pc_finish_win")


func _harvest_owns_prompt() -> bool:
	return (_harvest_panel != null and _harvest_panel.visible and not _view.replay and not _autoplay
		and (_view.decision.get("kind", "") in ["", "harvest_pick"] or _tight_harvest_response()))


func _tight_harvest_response() -> bool:
	if _harvest_panel == null or not _harvest_panel.visible or size.x * _screen_unit() >= 260.0:
		return false
	return _view.get("decision", {}).get("kind") == "counter"


func _sync_harvest() -> void:
	var state: Dictionary = _view.get("harvest", {})
	if state.is_empty():
		if _harvest_panel != null:
			_harvest_panel.clear()
			_played.show()
			_prompt.show()
		return
	if _harvest_panel == null:
		_harvest_panel = load(HARVEST_PANEL).new()
		_harvest_panel.name = "Harvest"
		_harvest_panel.hide()
		add_child(_harvest_panel)
		move_child(_harvest_panel, _played.get_index() + 1)
		_harvest_panel.card_chosen.connect(_take_harvest_option)
	var heads := {}
	for seat in _view.players.size():
		var id: String = _view.players[seat].hero
		var node: SourceSeat = _layout_seats[seat]
		heads[seat] = BoardArt.seat_portrait(id, node._portrait.texture, SourceSeat.PC_PORTRAITS.get(id))
	var suppressed := _played_obscured() or _help.visible or _menu.visible
	var animate: bool = not _view.fast and (not _view.replay or _view.playing) and Prefs.live().motion == "full"
	var decision: Dictionary = {} if _autoplay or _view.replay else _view.decision
	var skip := not _wuxie_pass_id(decision).is_empty()
	_harvest_panel.present(state, decision, heads, _view.players, _local_seat(), suppressed, animate, skip)
	_played.visible = not _harvest_panel.visible
	_queue_actions()


func _take_harvest_option(option: String, request: int, revision: int) -> void:
	if not _autoplay and _auto_input_clear():
		_send(option, request, revision)


func _yuanshou_switch_allowed() -> bool:
	return (not _view.is_empty() and not _view.replay and _view.winner.is_empty()
		and not _round_open() and not _deck.visible and not _settings_open
		and not _menu.visible and not _help.visible and not _history_panel.visible and not _pc_modal_open())


func _sync_yuanshou_switch() -> void:
	if not _view.has("owned_seats") or _view.get("mode_id") != C.Events.YUANSHOU_MODE:
		return
	if _yuanshou_switch == null:
		_yuanshou_switch = SanJunSwitch.new()
		_yuanshou_switch.name = "YuanshouSwitch"
		_yuanshou_switch.z_index = 3
		_yuanshou_switch.focus_requested.connect(func(seat: int) -> void:
			if _yuanshou_switch_allowed(): yuanshou_focus_requested.emit(seat))
		add_child(_yuanshou_switch)
		# The extended native touch strip can overlap the existing corner help hit.
		# Keep that button and its popup in front for pointer dispatch.
		move_child(_yuanshou_switch, $MatchHelp.get_index())
		_yuanshou_switch.arrange(size, _yuanshou_unit())
	_yuanshou_switch.present(_view, not _view.replay and _view.winner.is_empty(),
		Prefs.live().motion == "full" and not _view.fast)


func _sync_army_seat_numbers(view: Dictionary) -> void:
	var cohort: Array = view.get("players", [])
	if view.get("mode_id") != Army.EIGHT or cohort.size() != 8 or _layout_seats.size() != 8:
		for mark: TextureRect in _army_seat_numbers.values(): mark.hide()
		return
	# Public starting seat, not viewer-relative position or hidden identities.
	var lord := cohort.find_custom(func(seat: Dictionary) -> bool: return seat.get("role") == "zhu")
	var order: Array = view.get("seating", range(cohort.size()))
	var start := order.find(lord)
	if start < 0 or order.size() != cohort.size():
		for mark: TextureRect in _army_seat_numbers.values(): mark.hide()
		return
	if _army_seat_digits == null:
		_army_seat_digits = LocalResources.get_local(ARMY_SEAT_DIGITS) as Texture2D
		if _army_seat_digits == null: return
	for step in order.size():
		var id := int(order[(start+step)%order.size()])
		if id < 0 or id >= _layout_seats.size(): continue
		var panel: Control = _layout_seats[id]
		var mark: TextureRect = _army_seat_numbers.get(id)
		if mark==null:
			mark=TextureRect.new()
			mark.name="ArmySeatNumber"
			mark.mouse_filter=MOUSE_FILTER_IGNORE
			panel.add_child(mark)
			_army_seat_numbers[id]=mark
		if mark.get_meta("seat_number", -1)!=step+1:
			var glyph := AtlasTexture.new()
			glyph.atlas = _army_seat_digits
			glyph.region=Rect2((step%4)*36,floori(step/4.0)*28,36,28)
			mark.texture=glyph
			mark.set_meta("seat_number",step+1)
			mark.accessibility_name="%d 号位" % (step+1)
		var frame:Rect2=panel.native_frame_rect()
		mark.position=Vector2(frame.get_center().x-18,frame.end.y+(-13 if id==_local_seat() else 3))
		mark.show()


func _offer_initial_deal(events: Array[Dictionary], fast: bool) -> void:
	var sanjun: bool = _view.has("owned_seats") and _view.get("mode_id")==C.Events.YUANSHOU_MODE
	var army: bool = _view.get("mode_id")==Army.EIGHT and _view.get("phase")=="opening_hand"
	if (_opening_handled or (not sanjun and not army) or fast or _view.replay or Prefs.live().motion != "full"
		or DisplayServer.get_name() == "headless" or events.is_empty() or events[0].kind != "match_start"):
		return
	# First painted frame guarantees the real seat homes and hand tiles exist.
	_run_initial_deal(events, int(_view.viewer), int(_view.revision), sanjun)


func _run_initial_deal(events: Array[Dictionary], seat: int, revision: int, sanjun: bool) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if (not is_inside_tree() or _local_seat() != seat or int(_view.revision) != revision
		or Prefs.live().motion != "full" or _played_obscured() or _help.visible or _autoplay
		or (not _yuanshou_switch_allowed() if sanjun else _view.get("phase")!="opening_hand")):
		return
	var origins := _seat_origins()
	var seen := {}
	var origin := size * 0.5
	var viewer := _local_seat()
	for e in events:
		if e.kind == "phase":
			break
		var actor := int(e.get("actor", -1))
		if e.kind != "draw" or seen.has(actor) or not origins.has(actor):
			continue
		seen[actor] = true
		var count := int(e.amount)
		if actor != viewer:
			_draw_animator().fly_backs(origin, origins[actor], count, _ray_scale(), int(e.seq))
		elif count == _view.hand.size():
			var destinations: Array[Dictionary] = []
			for card: Dictionary in _view.hand:
				var goal := _visible_hand_face(int(card.id), _hand_viewport())
				if not goal.has_area():
					destinations.clear()
					break
				destinations.append({"rect": goal, "card": card, "tile": _row.get_node("Hand_%d" % int(card.id))})
			if not destinations.is_empty():
				_draw_animator().fly_faces(origin, destinations, _ray_scale(), int(e.seq))


func _note_draw_view(view: Dictionary) -> void:
	var before: Array = _view.get("events", [])
	var after: Array = view.get("events", [])
	var mode_id := String(view.get("mode_id", ""))
	var source_mode: bool = Army.MODES.has(mode_id) or mode_id in [Supreme.ID, C.Events.YUANSHOU_MODE] \
		or (mode_id == Country.ID and Country.is_standard(view.get("country_ruleset", "")))
	var continuing: bool = (source_mode and _view.get("mode_id") == mode_id
		and view.get("country_ruleset", "") == _view.get("country_ruleset", "")
		and view.get("viewer", -1) == _view.get("viewer", -2)
		and view.get("seed") == _view.get("seed") and not view.get("replay", false)
		and not _view.get("replay", false) and view.get("winner", "").is_empty())
	_outgoing_hand_faces = {}
	_draw_after_seq = -1
	if _draw_motion != null and (not continuing or view.get("fast", false)):
		_draw_motion.stop()
	if not continuing or before.is_empty() or after.is_empty() or int(after.back().seq) <= int(before.back().seq):
		return
	_draw_after_seq = int(after.back().seq)
	if Prefs.live().motion != "full":
		return
	var former := {}
	var reserved := {}
	var viewer := int(view.viewer)
	for card: Dictionary in _view.hand:
		former[int(card.id)] = card
	for card: Dictionary in _view.decision.get("materials", []) if _yiji_reserve(_view.decision) else []:
		reserved[int(card.id)] = card
	var moves: Dictionary = view.get("hand_moves", {})
	var clip := _hand_viewport()
	for seq: int in moves:
		if seq <= int(before.back().seq):
			continue
		for route: Dictionary in _hand_routes(moves[seq]):
			if route.from != viewer:
				continue
			var old_faces := reserved if route.get("reserve", false) else former
			for id: int in route.get("own_ids", []):
				if not old_faces.has(id):
					continue
				var area := _visible_hand_face(id, clip)
				if area.has_area():
					_outgoing_hand_faces[id] = {"rect": area, "card": old_faces[id]}


func _hand_routes(move: Dictionary) -> Array:
	return move.get("legs", [move])


func present_hand_moves(events: Array[Dictionary], fast: bool) -> void:
	var tail := _draw_after_seq
	var outgoing := _outgoing_hand_faces
	_draw_after_seq = -1
	_outgoing_hand_faces = {}
	if (events.is_empty() or fast or (_view.replay and not _view.playing)
			or Prefs.live().motion != "full" or _played_obscured() or _help.visible
			or _menu.visible or _deck.visible or _history_panel.visible):
		return
	var has_private := tail >= 0 and int(events.back().seq) == tail
	if not has_private and not events.any(func(e: Dictionary) -> bool: return e.kind in ["collateral_given", "harvest_take"]):
		return
	var unit := _ray_scale()
	if unit <= 0.0:
		return
	var viewer := _local_seat()
	var origins := _seat_origins()
	var moves: Dictionary = _view.get("hand_moves", {}) if has_private else {}
	# Guozhan can also publish an internal skill_given receipt for the same
	# move. The visible weapon transfer below owns the only flight.
	var public_weapon := events.any(func(e: Dictionary) -> bool: return e.kind == "collateral_given")
	var held := {}
	for card: Dictionary in _view.hand:
		held[int(card.id)] = card
	for event: Dictionary in events:
		var seq := int(event.seq)
		if event.kind == "collateral_given":
			_present_collateral_weapon(event, viewer, origins, held, unit)
			continue
		if event.kind == "harvest_take":
			# MoveCardLogic:807, 838–843. A spell-zone award starts at
			# display.cx/cy even if its last choice already hid the tray.
			_fly_public_gain(event.get("shown", {}), int(event.actor), size * 0.5, viewer, origins, held, unit, seq)
			continue
		if public_weapon and event.kind == "skill_given" and event.get("skill") == "jiedao":
			continue
		if not moves.has(seq):
			continue
		var move: Dictionary = moves[seq]
		var legs := _hand_routes(move)
		for i in legs.size():
			_present_hand_route(legs[i], seq, i if move.has("legs") else -1, viewer, origins, held, outgoing, unit)


func _present_collateral_weapon(event: Dictionary, viewer: int, origins: Dictionary, held: Dictionary, unit: float) -> void:
	var face: Dictionary = event.get("shown", {})
	var holder := int(event.get("actor", -1))
	var recipient := int(event.get("target", -1))
	if holder == recipient or not origins.has(holder) or C.definition(String(face.get("type", ""))).get("kind") != "weapon":
		return
	_fly_public_gain(face, recipient, origins[holder], viewer, origins, held, unit, int(event.seq))


func _fly_public_gain(face: Dictionary, recipient: int, origin: Vector2, viewer: int, origins: Dictionary,
		held: Dictionary, unit: float, seq: int) -> void:
	var id := int(face.get("id", -1))
	if id < 0 or not origins.has(recipient):
		return
	if recipient == viewer and held.has(id):
		var goal := _visible_hand_face(id, _hand_viewport(), true)
		if goal.has_area():
			# The actual local tile is hidden only for the duration of its
			# flight; it is restored on arrival, transport reset or scrolling.
			var destination := {"rect": goal, "card": face, "tile": _row.get_node("Hand_%d" % id)}
			_draw_animator().fly_faces(origin, [destination], unit, seq, true)
			return
	# A remote recipient (or a local card already gone/offscreen) is
	# reached at its public portrait, without inspecting the recipient's hand.
	_draw_animator().fly_public_transfer(origin, origins[recipient], face, unit, seq)


func _present_hand_route(route: Dictionary, seq: int, leg: int, viewer: int, origins: Dictionary,
		held: Dictionary, outgoing: Dictionary, unit: float) -> void:
	var source := int(route.from)
	var target := int(route.to)
	if not origins.has(target) or (source >= 0 and not origins.has(source)):
		return
	var transfer := source >= 0
	var origin: Vector2 = origins[source] if transfer else size * 0.5
	if target == viewer:
		var destinations: Array[Dictionary] = []
		var clip := _hand_viewport()
		for id: int in route.get("own_ids", []):
			if not held.has(id):
				continue
			var goal := _visible_hand_face(id, clip, true)
			if goal.has_area():
				var item := {"rect": goal, "card": held[id], "tile": _row.get_node("Hand_%d" % id)}
				if source == viewer and route.get("reserve", false) and outgoing.has(id):
					item.start = outgoing[id].rect
				destinations.append(item)
		if not destinations.is_empty():
			_draw_animator().fly_faces(origin, destinations, unit, seq, transfer)
	elif source == viewer:
		var faces: Array[Dictionary] = []
		for id: int in route.get("own_ids", []):
			if outgoing.has(id):
				faces.append(outgoing[id])
		if not faces.is_empty():
			_draw_animator().fly_outgoing(faces, origins[target], unit, seq)
		if faces.size() < int(route.amount):
			_draw_animator().fly_backs(origin, origins[target], int(route.amount) - faces.size(), unit, seq, true, leg)
	elif source != target:
		_draw_animator().fly_backs(origin, origins[target], int(route.amount), unit, seq, transfer, leg)


func _draw_animator() -> DrawMotion:
	if _draw_motion == null:
		_draw_motion = DrawMotion.new()
		_draw_motion.name = "OriginalPCDrawMotion"
		_draw_motion.z_index = 2
		add_child(_draw_motion)
		_scroll.get_h_scroll_bar().value_changed.connect(func(_value: float) -> void: _draw_motion.stop_local())
		for popup: Control in [_help, _menu, _deck, _history_panel]:
			popup.visibility_changed.connect(func() -> void:
				if popup.visible: _draw_motion.stop())
	return _draw_motion


func _hand_viewport() -> Rect2:
	return (get_global_transform_with_canvas().affine_inverse() * _scroll.get_global_transform_with_canvas()
		* Rect2(Vector2.ZERO, _scroll.size))


func _visible_hand_face(id: int, clip: Rect2, destination := false) -> Rect2:
	var tile := _row.get_node_or_null("Hand_%d" % id) as Tile
	if tile == null or not tile.is_visible_in_tree():
		return Rect2()
	var to_board := get_global_transform_with_canvas().affine_inverse()
	var face := (to_board * tile.get_global_transform_with_canvas()) * Rect2(Vector2.ZERO, Tile.FACE * tile._unit)
	if destination and tile._slot_at.is_finite():
		# A reserve card may reuse the selected tile. The slot tween has just
		# started; land at its assigned slot, not its still-lifted transform.
		var strip := tile.get_parent() as Control
		var drift := strip.get_global_transform_with_canvas().basis_xform(tile._slot_at - tile.position)
		face.position += to_board.basis_xform(drift)
	return face if clip.has_point(face.get_center()) else Rect2()


func _local_receiving_slot(id: int) -> Rect2:
	# The hand has reconciled by now. If its new card is off-screen,
	# direct the known face to the visible scroll edge, never outside it.
	var clip := _hand_viewport()
	var face := _visible_hand_face(id, clip)
	if face.has_area():
		return face
	var extent := Tile.FACE * _row.unit
	var at := Vector2(clip.end.x - extent.x, clip.position.y + Row.REST_Y * _row.unit / Row.UNIT)
	return Rect2(at, extent)


func _public_receiving_slot(destination: StringName, seat: int, id: int) -> Rect2:
	var slot: Control
	if destination == &"equip":
		slot = _layout_seats[seat].equipment.slot_for_card(id)
	elif destination == &"judge":
		for item: Dictionary in _view.players[seat].get("judgment", []):
			if int(item.card.id) != id:
				continue
			var marks: Dictionary = _judgment_marks.get(seat, {})
			slot = marks.get(item.card.type)
			break
	if slot == null or not slot.is_visible_in_tree() or not slot.get_rect().has_area():
		return Rect2()
	var to_board := get_global_transform_with_canvas().affine_inverse() * slot.get_global_transform_with_canvas()
	return to_board * Rect2(Vector2.ZERO, slot.size)


func _mount_judge_panel() -> void:
	if _judge_panel == null:
		_judge_panel = JudgePanel.new()
		_judge_panel.name = "BaguaJudgment"
		add_child(_judge_panel)
		_judge_panel.result_cleared.connect(_queue_actions)


func _sync_judgment(view: Dictionary, judgments: Dictionary) -> void:
	var pending: Dictionary = view.get("judge_check", {})
	var delayed: Dictionary = view.get("delayed_judgment", {})
	var on_delayed: bool = not delayed.is_empty() and delayed.has("revealed") and not pending.is_empty() \
		and pending.effect == delayed.card.type and int(pending.actor) == int(delayed.target)
	if not pending.is_empty() and not on_delayed:
		if _delay_panel != null:
			_delay_panel.clear_display()
		if _target_rays != null and C.DELAYED.has(_target_rays._card):
			_target_rays.stop()
		_mount_judge_panel()
		_judge_panel.suppress(_played_obscured(), true)
		_judge_panel.show_pending(pending, _visible_head(int(pending.actor)))
		_position_recent_lane()
		return
	if _judge_panel != null and _judge_panel._result.get("pending", false):
		_judge_panel.clear()
	if on_delayed:
		return
	var static_result: bool = view.fast or (view.replay and not view.playing) or Prefs.live().motion != "full"
	if _judge_panel != null:
		_judge_panel.suppress(_played_obscured(), static_result)
		_judge_panel.on_revision(int(view.revision))
	if judgments.is_empty() or _played_obscured() or (view.replay and view.replay_index == 0):
		return
	var event: Dictionary = judgments[judgments.keys().back()]
	if not PlayedStack.public_face(event, _seat_total):
		return
	_mount_judge_panel()
	var seat := int(event.actor)
	var hero: SourceSeat = _layout_seats[seat]
	var portrait := BoardArt.seat_portrait(view.players[seat].hero, hero._portrait.texture,
		SourceSeat.PC_PORTRAITS.get(view.players[seat].hero))
	# Scrubbing/fast/reduced show a readable result at the committed step,
	# rather than leaving an animation timeline or reading the next card.
	_judge_panel.show_result(event, portrait, not static_result, int(view.revision))
	_position_recent_lane()
	source_judge_presented.emit(int(event.seq), seat, bool(event.red))


func _sync_delayed_view(view: Dictionary, results: Dictionary) -> void:
	if not _country and not C.has_delayed_zone(view.get("pc_identity_ruleset", "")):
		return
	var pending: Dictionary = view.get("delayed_judgment", {})
	if not pending.is_empty() and _judge_panel != null:
		_judge_panel.clear()
	if not pending.is_empty() and _target_rays != null and C.DELAYED.has(_target_rays._card):
		_target_rays.stop()
	if _delay_panel == null and (not pending.is_empty() or not results.is_empty()):
		_delay_panel = load(DELAY_PANEL).new()
		_delay_panel.name = "DelayedJudgment"
		add_child(_delay_panel)
		_delay_panel.arrangement_changed.connect(_queue_actions)
	_suppress_delay_panel()
	if _delay_panel != null:
		_delay_panel.on_revision(int(view.revision))
		if not pending.is_empty():
			var seat := int(pending.target)
			var prior := ResponseEvents.previous_delayed_result(view.events, seat, int(pending.frame), int(view.turn))
			_delay_panel.pending(pending, _name(seat), _visible_head(seat), prior, _delay_motion())
		elif not results.is_empty():
			var animate := _delay_motion()
			var entries: Array[Dictionary] = []
			for seq in results.keys() if animate else [results.keys().back()]:
				var e: Dictionary = results[seq]
				var seat := int(e.target) if e.kind == "nullified" else int(e.actor)
				var prior := ResponseEvents.previous_delayed_result(view.events, seat, int(e.frame), int(e.turn))
				var next := _name(int(e.next_seat)) if e.has("next_seat") else ""
				entries.append({"event": e, "name": _name(seat), "portrait": _visible_head(seat), "prior": prior, "next": next})
			_delay_panel.show_results(entries, animate, int(view.revision))
		else:
			_delay_panel.pending_ended()
	_position_recent_lane()


func _visible_head(seat: int) -> Texture2D:
	var hero: String = _view.players[seat].hero
	if _country:
		return BoardArt.seat_portrait(hero, CountryArt.face(hero), null)
	return BoardArt.seat_portrait(hero, _layout_seats[seat]._portrait.texture, SourceSeat.PC_PORTRAITS.get(hero))


func _delay_motion() -> bool:
	return (not _view.is_empty() and Prefs.live().motion == "full" and not _view.fast
		and (not _view.replay or _view.playing) and not _played_obscured() and not _help.visible and not _menu.visible)


func _refresh_delay_motion() -> void:
	_suppress_delay_panel()
	_sync_judgment_marks()


func _suppress_delay_panel() -> void:
	if _delay_panel != null:
		_delay_panel.suppress(_played_obscured() or _help.visible or _menu.visible, not _delay_motion())


func _sync_judgment_marks() -> void:
	if not _country and not C.has_delayed_zone(_view.get("pc_identity_ruleset", "")):
		return
	var animate := _delay_motion()
	var layout_changed := false
	for seat in _seat_total:
		var pending: Array = _view.players[seat].get("judgment", [])
		if pending.is_empty() and not _judgment_marks.has(seat):
			continue
		var marks: Dictionary = _judgment_marks.get_or_add(seat, {})
		var shown := {}
		for entry: Dictionary in pending:
			var face: Dictionary = entry.card
			var type: String = face.type
			var mark: BaseButton = marks.get(type)
			if mark == null:
				mark = load(JUDGE_SEAL).new()
				mark.name = "JudgmentSeal_%d_%s" % [seat, type]
				mark.z_index = 1 # native JudgeArea above the portrait, below flights and modal dialogs
				add_child(mark)
				mark.pressed.connect(_on_judgment_mark.bind(seat, type))
				marks[type] = mark
			layout_changed = layout_changed or not mark.visible
			mark.present(face, animate)
			mark.disabled = _judgment_removal(seat, type).is_empty()
			_set_judgment_mark_input(seat, mark)
			shown[type] = true
		for type: String in marks:
			if not shown.has(type) and marks[type].visible:
				marks[type].present({}, false)
				layout_changed = true
	if layout_changed:
		_place_judgment_marks()


func _set_judgment_mark_input(seat: int, mark: BaseButton) -> void:
	# Draw Z is not GUI picking order: a seal added after the picker can
	# swallow clicks on a visible hand/equipment slot underneath its rect.
	mark.mouse_filter = MOUSE_FILTER_IGNORE if (_zone_picker_visible() or _played_obscured() \
		or not _layout_seats[seat].disabled) else MOUSE_FILTER_PASS


func _sync_judgment_mark_input() -> void:
	for seat: int in _judgment_marks:
		for mark: BaseButton in _judgment_marks[seat].values():
			_set_judgment_mark_input(seat, mark)


func _judgment_removal(seat: int, type: String) -> Dictionary:
	var d: Dictionary = _view.get("decision", {})
	if _view.get("replay", false) or _autoplay or _played_obscured() or _uses_zone_picker() or d.get("kind") != "dismantle":
		return {}
	for option: Dictionary in d.options:
		if option.action == "remove_judgment" and int(option.target) == seat and option.effective == type:
			return option
	return {}


func _on_judgment_mark(seat: int, type: String) -> void:
	var choice := _judgment_removal(seat, type)
	if not choice.is_empty():
		_send(choice.id, int(_view.decision.request_id), int(_view.decision.revision))


func _ordinary_self_judgment_lift() -> float:
	if not _native_skill_rail or _view.get("mode_id") != Army.EIGHT:
		return -1.0
	var own: Dictionary = _view.players[_local_seat()]
	var bindings: Array = own.get("native_skill_buttons", [])
	if not own.get("alive", false) or own.get("hao_rail", false) or bindings.size() > _standard_skills.size():
		return -1.0
	var passive := 0
	var active := 0
	var passive_height := 0.0
	var active_height := 0.0
	for index in bindings.size():
		var binding: Dictionary = bindings[index]
		# Qianlong, Xiongzi, Zhanlie and Kuanggu have their own source layout.
		if (binding.variant == "qianlong" or int(binding.spell) in [1250, 1351]
				or binding.has("xiongzi_level") or binding.has("kuanggu_level")):
			return -1.0
		var button := _standard_skills[index]
		if button.action_lane:
			active += 1
			active_height = button.source_size().y
		else:
			passive += 1
			passive_height = button.source_size().y
	return SkillLanes.judgment_lift(passive, active, passive_height, active_height)


func _place_judgment_marks() -> void:
	if _view.is_empty() or _judgment_marks.is_empty() or size.y <= 0.0:
		return
	var local := _local_seat()
	var pixels := _screen_unit()
	var tight := size.x / size.y < compact_aspect and size.x * pixels < 320.0 and _seat_total == 4
	for seat: int in _judgment_marks:
		var pending: Array = _view.players[seat].get("judgment", [])
		if pending.is_empty():
			continue
		var marks := _judgment_marks[seat]
		var panel: SourceSeat = _layout_seats[seat]
		var bounds := Rect2(panel.position, panel.size * panel.scale)
		var unit := float(panel.scale.x) * (1.0 if seat == local else 0.75)
		var frame := panel.paper._frame
		var retail_remote := seat != local and not _country and frame.texture != null
		var self_lift := _ordinary_self_judgment_lift() if seat == local else -1.0
		var retail_self := self_lift >= 0.0 and not _country and frame.texture != null
		if retail_remote:
			var face := panel.native_frame_rect()
			bounds = Rect2(panel.position + face.position * panel.scale, face.size * panel.scale)
		var span := Vector2(47, 55) * unit
		var step := (40.0 if retail_remote or retail_self else 50.0) * unit
		var width := span.x + step * (pending.size() - 1)
		var at: Vector2
		if retail_remote:
			# PlayerView:1309–1317, SgsConfig:1010: RIGHT_TOP at the face
			# right +30, bottom -5 (Cocos +5). JudgeArea:105–116 uses a
			# 55px-high row; the .75-scale cards share its bottom edge.
			var face_scale := unit / 0.75
			at = bounds.end + Vector2(30, 50) * face_scale - Vector2(width, span.y)
		elif retail_self:
			# SelfPlayView:147–153,1574 constructs JudgeArea (not JudgeAreaSelf)
			# at the ordinary portrait's left edge and raises it with the skill stack.
			# Use the rest pose so damage shake doesn't pull a persistent control along.
			var face := panel.native_frame_rect()
			var anchor := panel.position + Vector2(face.position.x, face.end.y - self_lift) * panel.scale
			at = anchor - Vector2(width, span.y)
		else:
			# Specialty rails / Guozhan require their own source anchors.
			at = Vector2(bounds.position.x - width, bounds.position.y - span.y * 0.60) if seat == local else (
				Vector2(bounds.end.x - width, bounds.end.y - span.y * 0.65))
			if tight:
				at.x = bounds.position.x if seat == local else bounds.end.x - width
				at.y = bounds.position.y if seat == local else bounds.end.y - span.y
		# At a window edge shift the whole row rather than compressing its
		# original overlap. Keep the animated edge inside the safe area as well.
		var side_margin := minf(8.0 / pixels, maxf(0.0, (size.x - width) * 0.5))
		at.x = clampf(at.x, side_margin, maxf(side_margin, size.x - width - side_margin))
		at.y = clampf(at.y, 0.0, maxf(0.0, size.y - span.y))
		for i in range(pending.size() - 1, -1, -1):
			var kind: String = pending[i].card.type
			var mark: BaseButton = marks.get(kind)
			if mark == null:
				continue
			# Newest is rightmost; clicking a mark and the full-size
			# action-rail button select the same public material ID.
			mark.mouse_default_cursor_shape = CURSOR_ARROW if mark.disabled else CURSOR_POINTING_HAND
			place_rect(mark, Rect2(at + Vector2(i * step, 0), span))


func _shows_inline_card_rules(decision: Dictionary) -> bool:
	# GameTableController:L4245–4250,5216–5220 updates a single OperateTip.
	# Stock physical plays keep the hand tile's rules tooltip, not a second
	# card description over the timed operation lane. Do not affect replies,
	# conversions or skill-specific prompts.
	if (decision.get("kind") == "counter" and _selected_effect == "wuxie" and _selected_skill.is_empty()
			and _skill_input.mode.is_empty()):
		return _drag_own_card(_selected_id).get("type") != "wuxie"
	if (decision.get("kind") != "play" or int(decision.get("actor", -1)) != _local_seat()
			or decision.has("stage") or not _selected_skill.is_empty() or not _skill_input.mode.is_empty()):
		return true
	var mode: String = _view.get("mode_id", "")
	if not Army.MODES.has(mode) and not (mode == Country.ID and Country.is_standard(_view.get("country_ruleset", ""))):
		return true
	var face := _drag_own_card(_selected_id)
	return (face.get("type") != _selected_effect or face.get("local_virtual_face", false)
		or face.has("native_convert_nature"))


func _make_prompt(decision: Dictionary) -> String:
	if _kaigong_play_page(decision):
		return String(decision.pc_hand_page.get("hint", decision.hint))
	if not _view.replay and _view.winner.is_empty() and decision.get("kind")=="pc_rende":
		if decision.has("gift_picker"): return _gift.prompt(decision)
		if decision.options.any(func(op:Dictionary)->bool:return op.action=="pc_rende_basic"):
			return "仁德：可以视为使用一张基本牌，也可以取消。"
		var count:=int(decision.get("material_count",0))
		return "仁德：请选择要交给其他角色的手牌。" if count==0 else "仁德：已选 %d 张手牌，请选择接收角色，或继续选牌。"%count
	if decision.has("remaining"):
		var face := "闪" if decision.kind == "dodge" else "杀"
		return "无双 · 还须打出 %d 张【%s】" % [int(decision.remaining), face]
	if _country:
		var caption := CountryAction.prompt(decision, _name)
		if not caption.is_empty():
			return caption
	if not _view.replay and _view.winner.is_empty() and decision.get("kind") == "play":
		return "出牌阶段，请选择1张卡牌"
	if size.x * _screen_unit() < 320.0:
		if decision.get("kind") == "rescue" and decision.options.any(func(o: Dictionary) -> bool: return o.effective == "jiu"):
			return "濒死 · 桃／酒自救" if decision.options.any(func(o: Dictionary) -> bool: return o.effective == "tao") else "濒死 · 酒自救"
		if decision.get("kind") == "fire_show":
			return "火攻 · 展示一张手牌"
		if decision.get("kind") == "fire_pay":
			var shown: Dictionary = _view.fire_reveal.shown
			var suit: String = {"club": "梅花", "spade": "黑桃", "heart": "红桃", "diamond": "方块"}[shown.suit]
			return "火攻 · 弃一张%s手牌" % suit
	if decision.get("kind") == "collateral_sha" and size.x * _screen_unit() < 320.0:
		return "借刀：请向%s出杀" % _name(int(decision.collateral_victim))
	if decision.get("kind") == "counter":
		if not _wuxie_pass_id(decision).is_empty():
			return super._make_prompt(decision)
		var trick := ResponseEvents.latest_trick(_view.events, _view.public_ordering_ids, decision)
		if not trick.is_empty():
			var name_at := C.card_name(decision.effect)
			if decision.has("judgment_frame"):
				var text := "%s将%s · 出无懈？" % [name_at, "失效" if decision.negated else "判定"]
				return text if size.x * _screen_unit() < 320.0 else "%s的判定区 · %s" % [_name(int(decision.target)), text]
			var at := "%s对%s" % [_name(int(decision.source)), _name(int(decision.target))]
			var word := "失效" if decision.negated else "生效"
			var shown: Dictionary = trick.shown
			# The real cards/seat highlights carry context in tall presets.
			# Keep the trick and outcome readable rather than truncating both.
			if decision.has("card_use") and size.x * _screen_unit() < 260.0:
				return "%s%s · 出无懈？" % [name_at, word]
			if size.x * _screen_unit() < 370.0:
				return "【%s】将%s，是否出【无懈可击】？" % [name_at, word]
			return "%s的【%s】（%s%s）即将%s，是否出【无懈可击】？" % [
				at, name_at, C.SUITS[shown.suit], C.RANKS[shown.rank], word]
	if decision.get("kind") == "dodge" and decision.options.any(func(o: Dictionary) -> bool: return o.action == "armor"):
		if decision.effect == "sha":
			return "%s对你使用【%s】；可发动八卦阵，红色判定视为打出【闪】。" % [
				_name(int(decision.source)), C.card_name("sha", decision.get("nature", ""))]
		return "%s的【%s】对你生效；可发动八卦阵，红色判定视为打出【闪】。" % [
			_name(int(decision.source)), C.card_name(decision.effect)]
	return super._make_prompt(decision)


func _ignore_current_card(card_use: int, request_id: int, revision: int) -> void:
	if not _auto_input_clear() or _autoplay:
		return
	var decision: Dictionary = _view.decision
	var option := _counter_pass_id(decision)
	if (card_use < 0 or int(decision.get("card_use", -1)) != card_use or card_use == _ignored_card_use
			or not C.has_group_targets(decision.get("effect", ""))
			or int(decision.get("request_id", -1)) != request_id or int(decision.revision) != revision or option.is_empty()):
		return
	_ignored_card_use = card_use
	menu_sound_requested.emit("xuanzhe")
	_send(option, request_id, revision)


func _wuxie_pass_id(d: Dictionary) -> String:
	if (int(d.get("card_use", -1)) != _ignored_card_use or _ignored_card_use < 0
			or int(d.get("target", -1)) < 0 or int(d.get("target", -1)) == _local_seat() or not C.has_group_targets(d.get("effect", ""))):
		return ""
	return _counter_pass_id(d)


func _action_name(action: String, d: Dictionary, op: Dictionary) -> String:
	if _country:
		var caption := CountryAction.for_action(action, d, op, _name)
		if not caption.is_empty():
			return ActionCaption.render(caption,action,d,op,_skill_name,_name)
	return ActionCaption.render(super._action_name(action, d, op),action,d,op,_skill_name,_name)


func _skill_name(skill: String) -> String:
	if _country and skill == C.Junwei.CALL:
		return "君威"
	if _country and Country.is_standard(_view.get("country_ruleset", "")):
		var caption := Country.Practice.spell_name(skill)
		if not caption.is_empty():
			return caption
	return super._skill_name(skill)


func _is_selectable_seat(seat: int, choices: Array, picking_pair: bool) -> bool:
	if _sun.active():
		return _sun.targetable(seat) and _auto_input_clear()
	if _tanfeng.active():
		return _auto_input_clear() and not _autoplay and _tanfeng.targetable(_view.decision, seat)
	if _view.decision.has("pc_qingdao"):
		return _auto_input_clear() and not _autoplay and _qingdao.targetable(_view.decision, seat)
	if _dao.active():
		return _auto_input_clear() and not _autoplay and _dao.needs_portrait(_view.decision) and seat in _dao.targets(_view.decision)
	if _view.decision.has("pc_xiaoqiao_stage"):
		return not _autoplay and not _view.replay and not _xiaoqiao_open() and _xiaoqiao_is_peer(_view.decision, seat)
	if not _book_trick.key.is_empty(): return _book_trick.can_pick(seat)
	if ZhanDialog.stage(_view.decision) in ["zhan_first", "zhan_second"]:
		return not _autoplay and not _view.replay and _zhanlie_peer(_view.decision, seat)
	if _gift.frame_id >= 0: return not _gift.sending and seat in _view.decision.gift_picker.targets
	if not _zhou.aim.is_empty(): return _zhou_legal_peer(_view.decision, seat)
	if not _skill_input.mode.is_empty(): return _skill_input.can_target(seat)
	if _view.decision.has("pc_zhongyong_choice"): return false
	if _country and _view.decision.get("kind") in CountryAction.PRACTICE_TARGET_KINDS:
		return not _view.replay and not _autoplay and _view.decision.options.any(func(op: Dictionary) -> bool:
			return op.action in CountryAction.PRACTICE_TARGET_ACTIONS and int(op.target) == seat)
	if _country and _view.decision.get("kind") in ["gz_sanjian", "gf_gu_assign", "wei_yiji_give"]:
		return choices.any(func(op: Dictionary) -> bool: return op.action in CountryAction.TARGETED and int(op.target) == seat)
	return super._is_selectable_seat(seat, choices, picking_pair)


func _draft_portrait_selected(seat: int) -> bool:
	return (seat in _sun.picked) or (_skill_input.mode == "target_draft" and seat in _skill_input.picked_seats) or seat in _book_trick.picked \
		or (_xiaoqiao_is_peer_stage(_view.decision) and seat == _xiaoqiao_peer)


func _matches_extra_material(option: Dictionary) -> bool:
	return _country and CountryAction.matches_material(option, _target)


func _wuxie_skip_caption() -> String:
	return "本轮忽略"


func _wuxie_skip_detail() -> String:
	return "仅跳过当前这张锦囊对其他座位的无懈询问"


func _confirm_button(discard: bool) -> Button:
	if _view.decision.get("kind") == "fire_show":
		return _source_button("展示", "ConfirmAction", true, &"")
	var caption := "弃牌" if discard else "确定"
	return _source_button(caption, "ConfirmAction", true,
		&"game_btn_txt_discard" if discard else &"game_btn_txt_confirm")


func _reset_actions(decision: Dictionary) -> void:
	var next: Array[int] = []
	if not decision.is_empty() and not _view.replay and not _autoplay and _view.winner.is_empty():
		next = [int(decision.request_id), int(decision.revision)]
	if next.is_empty() or _actions_at != next:
		super._reset_actions(decision)
	else:
		# Only the fixed options of the same request keep their nodes and bound
		# request/revision. Confirm and Cancel depend on current selection.
		for button in _flow.get_children():
			# GameButtonLogic TYPE_SPELL_TOUCH replaces the idle end-play plate.
			var hide_end: bool = _skill_input.mode in ["card_target", "virtual_basic"] or (
				_skill_input.mode == "material_edit" and decision.get("pc_material_play", {}).has(_skill_input.key)) or (
				_skill_input.local_target_draft() and _skill_input.key in ["zhi_jianyu", "zhi_weipo"])
			if _dao.active() or not String(button.name).begins_with("Action_") or (hide_end and button.name == &"Action_end") \
					or (_skill_input.mode == "virtual_basic" and button.name == &"Action_pass"):
				_flow.remove_child(button)
				button.queue_free()
	_actions_at = next


func _option_has_native_input(d: Dictionary, op: Dictionary) -> bool:
	if _native_skill_rail and d.has("pc_daozhuan") and op.action == DaoDraft.ACTION:
		return true
	return _native_skill_rail and _play_plans.has(SkillInput.option_key(op)) and (
		d.get("kind") == "play" or op.skill == "sp_weizhuang_xiuge" or op.get("pc_wuyi", false))


func _xiaoqiao_open() -> bool:
	return _xiaoqiao != null and _xiaoqiao.visible


func _xiaoqiao_is_peer_stage(d: Dictionary) -> bool:
	return d.get("pc_xiaoqiao_stage") in ["peer", "lose"]


func _xiaoqiao_is_peer(d: Dictionary, seat: int) -> bool:
	return seat > 0 and _xiaoqiao_is_peer_stage(d) and d.options.any(func(row: Dictionary) -> bool:
		return int(row.target) == seat and row.action in ["choose_peer", "drop_spell"])


func _sync_xiaoqiao(d: Dictionary, manual: bool) -> void:
	var stamp := Vector2i(int(d.get("request_id", -1)), int(d.get("revision", -1))) \
		if manual and d.has("pc_xiaoqiao_stage") else Vector2i(-1, -1)
	if stamp != _xiaoqiao_stamp:
		_xiaoqiao_stamp = stamp
		_xiaoqiao_peer = -1
		_xiaoqiao_choosing_loss = false
		if _xiaoqiao_open(): _xiaoqiao.reset()
	var stage := String(d.get("pc_xiaoqiao_stage", "")) if manual else ""
	if stage != "gain" and not (stage == "lose" and _xiaoqiao_choosing_loss):
		if _xiaoqiao_open(): _xiaoqiao.reset()
		return
	var target := int(d.target) if stage == "gain" else _xiaoqiao_peer
	var action := "learn_spell" if stage == "gain" else "drop_spell"
	var rows: Array[Dictionary] = []
	for op: Dictionary in d.options:
		if op.action == action and int(op.target) == target and int(op.get("spell_id", 0)) > 0:
			rows.append(op)
	if rows.is_empty():
		if _xiaoqiao_open(): _xiaoqiao.reset()
		return
	if _xiaoqiao == null:
		_xiaoqiao = YinHuiDialog.new()
		add_child(_xiaoqiao)
		_xiaoqiao.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_xiaoqiao.submitted.connect(_xiaoqiao_submit)
		_xiaoqiao.cancelled.connect(_xiaoqiao_back)
	var text := "请获得1个%s的武将技能" % _name(target) if stage == "gain" else "请选择你要失去的一个技能"
	_xiaoqiao.show_choice(d, target, rows, text, _view.get("decision_clock", {}))


func _build_xiaoqiao(d: Dictionary) -> bool:
	_prompt.text = "" if _xiaoqiao_open() else String(d.get("hint", ""))
	_detail.text = ""
	if not _xiaoqiao_is_peer_stage(d) or _xiaoqiao_open(): return true
	var btn := _confirm_button(false)
	btn.disabled = not _xiaoqiao_is_peer(d, _xiaoqiao_peer)
	_flow.add_child(btn)
	btn.pressed.connect(_xiaoqiao_confirm_peer.bind(int(d.request_id), int(d.revision)))
	for op: Dictionary in d.options:
		if op.action == "pass":
			var cancel := _source_button("取消", "XiaoQiaoDecline", false, &"game_btn_txt_cancel")
			_flow.add_child(cancel)
			cancel.pressed.connect(_send.bind(op.id, int(d.request_id), int(d.revision)))
			break
	return true


func _xiaoqiao_confirm_peer(request: int, revision: int) -> void:
	var d: Dictionary = _view.decision
	if not _auto_input_clear() or not _xiaoqiao_is_peer(d, _xiaoqiao_peer) \
			or request != int(d.request_id) or revision != int(d.revision):
		return
	if d.pc_xiaoqiao_stage == "lose":
		_xiaoqiao_choosing_loss = true
		_refresh_interaction()
	else:
		for op: Dictionary in d.options:
			if op.action == "choose_peer" and int(op.target) == _xiaoqiao_peer:
				_send(op.id, request, revision)
				return


func _xiaoqiao_submit(option: String, request: int, revision: int) -> void:
	var d: Dictionary = _view.decision
	if not _xiaoqiao_open() or _autoplay or request != int(d.get("request_id", -1)) \
			or revision != int(d.get("revision", -1)):
		return
	_xiaoqiao.reset()
	_xiaoqiao_choosing_loss = false
	_send(option, request, revision)


func _xiaoqiao_back() -> void:
	if _xiaoqiao_open() and _view.decision.get("pc_xiaoqiao_stage") == "lose":
		_xiaoqiao.reset()
		_xiaoqiao_choosing_loss = false
		_refresh_interaction()


func _begin_qingdao(stamp: Vector2i) -> void:
	var d: Dictionary = _view.decision
	if _auto_input_clear() and not _autoplay and QingDraft.stamp_for(d) == stamp and _qingdao.select_strip(d):
		_clear_card_selection()
		_refresh_interaction()


func _choose_qingdao_peer(stamp: Vector2i) -> void:
	if _auto_input_clear() and not _autoplay and _qingdao.stamp == stamp and _qingdao.enter_zone(_view.decision):
		_refresh_interaction()


func _back_qingdao() -> void:
	_qingdao.clear()
	_clear_card_selection()
	_refresh_interaction()


func _build_qingdao(d: Dictionary) -> bool:
	var stamp := QingDraft.stamp_for(d)
	_detail.text = ""
	_response_band.hide()
	match _qingdao.phase:
		QingDraft.Phase.BRANCH:
			_prompt.text = "你是否发动清蹈，选择一项执行"
			for op: Dictionary in d.options:
				match String(op.action):
					"strip":
						var strip := SelectedAct.make_button("弃置角色牌")
						strip.name = "NativeOption_QingDaoStrip"
						_flow.add_child(strip)
						strip.pressed.connect(_begin_qingdao.bind(stamp))
					"obtain":
						var obtain := SelectedAct.make_button("获得1张【闪】")
						obtain.name = "NativeOption_QingDaoObtain"
						_flow.add_child(obtain)
						obtain.pressed.connect(_send.bind(op.id, stamp.x, stamp.y))
					"pass":
						var cancel := _source_button("取消", "QingDaoDecline", false, &"game_btn_txt_cancel")
						_flow.add_child(cancel)
						cancel.pressed.connect(_send.bind(op.id, stamp.x, stamp.y))
		QingDraft.Phase.PORTRAIT:
			_prompt.text = String(d.pc_qingdao.get("target_hint", "请选择一名角色"))
			var accept := _confirm_button(false)
			accept.name = "QingDaoConfirmPortrait"
			accept.disabled = _qingdao.peer < 0
			_flow.add_child(accept)
			accept.pressed.connect(_choose_qingdao_peer.bind(stamp))
			var cancel := _source_button("取消", "QingDaoBackToBranch", false, &"game_btn_txt_cancel")
			_flow.add_child(cancel)
			cancel.pressed.connect(_back_qingdao)
		QingDraft.Phase.ZONE:
			_prompt.text = ""
		QingDraft.Phase.OWN_CARD:
			_prompt.text = "请弃置一张牌"
			_layout_seats[_local_seat()].equipment.allow_material([], -1)
			for tile: Tile in _row.get_children():
				var id := int(String(tile.name).trim_prefix("Hand_"))
				var choice := _qingdao.own_card(d, id)
				var allowed: bool = not choice.is_empty()
				tile.set_interaction(allowed, allowed and _qingdao.card == id, choice.get("zone") == "equip", false)
			_row.reflow()
			var picked := _qingdao.own_card(d, _qingdao.card)
			var accept := _confirm_button(false)
			accept.name = "QingDaoConfirmOwn"
			accept.disabled = picked.is_empty()
			_flow.add_child(accept)
			if not picked.is_empty():
				accept.pressed.connect(_send.bind(picked.id, stamp.x, stamp.y))
			var cancel := _source_button("取消", "QingDaoBackFromOwn", false, &"game_btn_txt_cancel")
			_flow.add_child(cancel)
			cancel.pressed.connect(_back_qingdao)
	return true


static func _kaigong_play_page(d: Dictionary) -> bool:
	var page: Dictionary = d.get("pc_hand_page", {})
	return d.get("kind") == "pc_native_ji_trio_choice" and d.get("stage") == "kai_use" \
		and int(page.get("spell", 0)) == 1522 and page.get("action") == "sp_ji_kai_use" and page.get("cards") is Array


static func _adapt_kaigong_card_view(view: Dictionary) -> Dictionary:
	var d: Dictionary = view.get("decision", {})
	if view.get("replay", false) or not _kaigong_play_page(d):
		return view
	# Reuse the original regular-use UI for exactly the kernel-projected
	# legal actions, without changing their request/revision or command IDs.
	var projected: Array[Dictionary] = []
	for entry: Dictionary in d.get("options", []):
		if entry.action == "pass":
			projected.append(entry)
		elif entry.action == "sp_ji_kai_use" and entry.get("pc_source_card_use", false):
			var visible_option := entry.duplicate()
			visible_option.action = "use"
			visible_option.direct_material = false
			projected.append(visible_option)
	var visible_decision := d.duplicate()
	visible_decision.options = projected
	var visible_view := view.duplicate()
	visible_view.decision = visible_decision
	return visible_view


func _is_card_targeting(d: Dictionary) -> bool:
	return _kaigong_play_page(d) or super._is_card_targeting(d)


func _direct_skill_material(d: Dictionary, option: Dictionary) -> bool:
	if _kaigong_play_page(d):
		return false
	return super._direct_skill_material(d, option)


func _arm_explicit_peer_choice(d: Dictionary) -> void:
	for field: String in ["pc_qingshi", "pc_kaigong"]:
		var spec: Dictionary = d.get(field, {})
		if spec.get("stage") != "target":
			continue
		var receipts: Array[Dictionary] = []
		for row: Dictionary in spec.targets:
			for option: Dictionary in d.options:
				if option.id == row.id and int(option.target) == int(row.seat):
					receipts.append(option)
					break
		if not receipts.is_empty():
			var qing := field == "pc_qingshi"
			var binding := {"key": String(d.effect), "name": "清识" if qing else "慨公", "spell": 1455 if qing else 1522}
			_skill_input.arm(binding, {"mode": "forced_portrait", "ops": receipts}, d)
		return


func _build_qingshi_self(d: Dictionary) -> bool:
	var spec: Dictionary = d.pc_qingshi
	_prompt.text = String(spec.get("hint", d.hint))
	_detail.text = ""
	var picked := ""
	for card: Dictionary in spec.get("cards", []):
		if int(card.card) == _selected_id:
			picked = String(card.id)
			break
	var confirm := _confirm_button(false)
	confirm.name = "QingShiConfirmOwn"
	_flow.add_child(confirm)
	confirm.disabled = picked.is_empty()
	if not picked.is_empty():
		confirm.pressed.connect(_send.bind(picked, int(d.request_id), int(d.revision)))
	return true


func _toggle_kaigong_self(id: int, spec: Dictionary) -> void:
	if not _auto_input_clear() or _autoplay or _kai_self_stamp != QingDraft.stamp_for(_view.decision):
		return
	if not spec.get("cards", []).any(func(c: Dictionary) -> bool: return int(c.card) == id):
		return
	if id in _kai_self_picks:
		_kai_self_picks.erase(id)
	else:
		if _kai_self_picks.size() >= int(spec.max):
			_kai_self_picks.pop_front()
		_kai_self_picks.append(id)
	_refresh_interaction()


func _build_kaigong_self(d: Dictionary) -> bool:
	var spec: Dictionary = d.pc_kaigong
	_prompt.text = String(spec.get("hint", d.hint))
	_detail.text = ""
	var eligible: Array = spec.get("cards", [])
	for tile: Tile in _row.get_children():
		var id := int(String(tile.name).trim_prefix("Hand_"))
		var ok := eligible.any(func(c: Dictionary) -> bool: return int(c.card) == id)
		tile.set_interaction(ok, ok and id in _kai_self_picks, false, false)
	_row.reflow()
	var confirm := _confirm_button(false)
	confirm.name = "KaiGongConfirmOwn"
	_flow.add_child(confirm)
	confirm.disabled = _kai_self_picks.size() < int(spec.min) or _kai_self_picks.size() > int(spec.max)
	if not confirm.disabled:
		confirm.pressed.connect(_send.bind("pc_kaigong_self:" + ",".join(_kai_self_picks), int(d.request_id), int(d.revision)))
	if not String(spec.get("pass", "")).is_empty():
		var cancel := _source_button("取消", "KaiGongCancelOwn", false, &"game_btn_txt_cancel")
		_flow.add_child(cancel)
		cancel.pressed.connect(_send.bind(spec.pass, int(d.request_id), int(d.revision)))
	return true


func _sun_modal_open() -> bool:
	return (_sun_effects != null and _sun_effects.visible) or (_sun_counsel != null and _sun_counsel.visible)


func _sync_sun_dialogs() -> void:
	var overlaid := _settings_open or _round_open() or _deck.visible or _menu.visible or _help.visible or _history_panel.visible
	if _sun.choosing_effect() and not overlaid:
		if _sun_effects == null:
			_sun_effects = DaoStringPicker.new()
			_sun_effects.z_index = 32
			add_child(_sun_effects)
			_sun_effects.submitted.connect(_on_sun_effect)
		var spell := 1675 if _sun.stage == "dingyi" else 1677
		var title := LocalResources.get_local("original_pc/skill_zone_titles/game_skill_tittle_%d.png" % spell) as Texture2D
		var plate := LocalResources.get_local("original_pc/cuifu_dialog/game_item_txt_bg_short.png") as Texture2D
		if title != null and plate != null:
			var rows: Array[Dictionary] = []
			rows.assign(_sun.spec.rows)
			_sun_effects.present(title, plate, rows, _sun.hint(), "", _sun.stamp, _view.get("decision_clock", {}))
	elif _sun_effects != null and _sun_effects.visible:
		_sun_effects.dismiss()
	if _sun.counsel and not overlaid:
		if _sun_counsel == null:
			_sun_counsel = CounselPicker.new()
			_sun_counsel.z_index = 32
			add_child(_sun_counsel)
			_sun_counsel.submitted.connect(_on_sun_counsel)
		var title := LocalResources.get_local("original_pc/skill_zone_titles/game_skill_tittle_1676.png") as Texture2D
		if title != null:
			_sun_counsel.present(title, _sun.counsel_rows(), SunDraft.COUNSEL_BACK, _sun.stamp)
	elif _sun_counsel != null and (_sun_counsel.visible or not _sun.active()):
		_sun_counsel.dismiss()


func _on_sun_effect(id: String, request: int, revision: int) -> void:
	if _sun.stamp != Vector2i(request, revision) or not _sun.choosing_effect(): return
	if _sun.choose_effect(id):
		_sun_effects.dismiss()
		_refresh_interaction()
	elif _sun.stage == "fubi_grant" and _sun.spec.rows.any(func(row: Dictionary) -> bool:
			return not row.disabled and row.id == id):
		_sun_effects.dismiss()
		_send(id, request, revision)


func _on_sun_counsel(id: String, request: int, revision: int) -> void:
	if _sun.stamp != Vector2i(request, revision) or not _sun.counsel: return
	_sun_counsel.dismiss()
	if id == SunDraft.COUNSEL_BACK:
		if _sun.back(): _refresh_interaction()
	elif _sun.counsel_rows().any(func(row: Dictionary) -> bool: return row.id == id):
		_send(id, request, revision)


func _open_sun_counsel() -> void:
	if not _auto_input_clear() or _sun.stage != "zuici" or _sun.peer() < 0 or _sun.spec.names.is_empty(): return
	_sun.counsel = true
	_refresh_interaction()


static func _counsel_spell(d: Dictionary) -> int:
	if d.has("pc_miaolue"): return 1359
	var spell := int(d.get("pc_counsel_offer", {}).get("spell", -1))
	return spell if COUNSEL_STYLES.has(spell) else -1


static func _counsel_spec(d: Dictionary) -> Dictionary:
	return d.get("pc_miaolue", d.get("pc_counsel_offer", {}))


func _counsel_open() -> bool:
	return _counsel_picker != null and _counsel_picker.visible


func _sync_counsel(d: Dictionary) -> void:
	var spell := _counsel_spell(d)
	var spec := _counsel_spec(d)
	var key := Vector2i(spell, int(spec.get("frame", -1)))
	if key != _counsel_key:
		_counsel_key = key
		_counsel_book = false
		_counsel_feedback = Vector2i(-1, -1)
		if _counsel_picker != null: _counsel_picker.dismiss()
	if spell < 0 or spec.get("stage") == "prepare": return
	var style: Dictionary = COUNSEL_STYLES[spell]
	if _counsel_picker == null:
		_counsel_picker = CounselPicker.new()
		_counsel_picker.z_index = 32
		add_child(_counsel_picker)
		_counsel_picker.submitted.connect(_on_counsel_pick)
	_counsel_picker.name = style.node
	if _settings_open or _round_open() or super._pc_modal_open() or _deck.visible or _menu.visible or _help.visible or _history_panel.visible:
		_counsel_picker.dismiss()
		return
	var stamp := Vector2i(d.request_id, d.revision)
	var feedback := String(spec.get("feedback", ""))
	if not feedback.is_empty() and _counsel_feedback != stamp:
		_counsel_feedback = stamp
		_counsel_book = true
		_portrait_tip(feedback)
	if _counsel_book:
		var title := LocalResources.get_local("original_pc/skill_zone_titles/game_skill_tittle_%d.png" % spell) as Texture2D
		if title != null:
			var rows: Array[Dictionary] = []
			rows.assign(spec.names)
			_counsel_picker.present(title, rows, COUNSEL_BACK, stamp,
				String(spec.get("chooser_hint", style.get("chooser_hint", ""))), _view.get("decision_clock", {}))


func _open_counsel() -> void:
	var d: Dictionary = _view.get("decision", {})
	if not _auto_input_clear() or _autoplay or _counsel_spell(d) < 0 or _counsel_spec(d).get("names", []).is_empty():
		return
	_counsel_book = true
	_refresh_interaction()


func _on_counsel_pick(id: String, request: int, revision: int) -> void:
	var d: Dictionary = _view.decision
	var spec := _counsel_spec(d)
	if _counsel_spell(d) < 0 or not _counsel_book or d.request_id != request or d.revision != revision: return
	_counsel_picker.dismiss()
	_counsel_book = false
	if id == COUNSEL_BACK:
		_refresh_interaction()
	elif spec.get("names", []).any(func(row: Dictionary) -> bool: return row.id == id):
		_send(id, request, revision)


static func _weipo_spec(d: Dictionary) -> Dictionary:
	return d.get("pc_target_play", {}).get(Advisers5.WEI, {})


func _weipo_open() -> bool:
	return _weipo_picker != null and _weipo_picker.visible


func _weipo_context_valid(d: Dictionary, stamp: Vector2i, peer: int) -> bool:
	if d.get("kind") != "play" or int(d.get("actor", -1)) != _local_seat() or not _view.get("winner", "").is_empty() or _view.get("replay", false) or _autoplay:
		return false
	if _settings_open or _round_open() or super._pc_modal_open() or _deck.visible or _menu.visible or _help.visible or _history_panel.visible:
		return false
	if stamp != Vector2i(int(d.get("request_id", -1)), int(d.get("revision", -1))):
		return false
	var spec := _weipo_spec(d)
	if not spec.get("weipo", false) or peer not in spec.get("seats", []):
		return false
	var clock: Dictionary = _view.get("decision_clock", {})
	var deadline := int(clock.get("deadline_ms", -1))
	return deadline < 0 or int(clock.get("duration_ms", 0)) <= 0 or Time.get_ticks_msec() < deadline


func _weipo_rows(spec: Dictionary, peer: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for entry: Dictionary in spec.get("names", []):
		var spell := int(entry.spell)
		var subtype := int(entry.sub_type)
		rows.append({"spell": spell, "sub_type": subtype, "id": Advisers5.weipo_declare_id(peer, spell, subtype)})
	return rows


func _open_weipo_counsel(request: int, revision: int) -> void:
	if not _auto_input_clear() or _skill_input.mode != "target_draft" or not _skill_input.edit.get("weipo", false):
		return
	var d: Dictionary = _view.decision
	var spec := _weipo_spec(d)
	if not PortraitDraft.valid(spec, _skill_input.picked_seats): return
	var peer := _skill_input.picked_seats[0]
	var stamp := Vector2i(request, revision)
	if not _weipo_context_valid(d, stamp, peer): return
	var title := LocalResources.get_local("original_pc/skill_zone_titles/game_skill_tittle_845.png") as Texture2D
	var rows := _weipo_rows(spec, peer)
	if title == null or rows.is_empty(): return
	if _weipo_picker == null:
		_weipo_picker = CounselPicker.new()
		_weipo_picker.z_index = 32
		add_child(_weipo_picker)
		_weipo_picker.name = "WeipoCounsel"
		_weipo_picker.submitted.connect(_on_weipo_pick)
		_weipo_picker.visibility_changed.connect(func() -> void: _sync_pc_menu_input.call_deferred())
	_weipo_peer = peer
	_weipo_stamp = stamp
	# WeiPo L206–225 / GameTableController L2312–2316: step two stores the
	# target locally, clears board selection, and sends nothing until a name is pressed.
	_skill_input.clear()
	_clear_card_selection()
	_weipo_picker.present(title, rows, COUNSEL_BACK, stamp, String(spec.get("chooser_hint", "")))
	_refresh_interaction()


func _close_weipo_counsel() -> void:
	_weipo_peer = -1
	_weipo_stamp = Vector2i(-1, -1)
	if _weipo_picker != null: _weipo_picker.dismiss()


func _on_weipo_pick(id: String, request: int, revision: int) -> void:
	var stamp := Vector2i(request, revision)
	if _weipo_peer < 0 or stamp != _weipo_stamp: return
	var d: Dictionary = _view.get("decision", {})
	var send := id != COUNSEL_BACK and _weipo_context_valid(d, stamp, _weipo_peer) and _weipo_rows(_weipo_spec(d), _weipo_peer).any(func(row: Dictionary) -> bool: return row.id == id)
	_close_weipo_counsel()
	_refresh_interaction()
	if send and _auto_input_clear():
		_send(id, request, revision)


func _build_counsel(d: Dictionary) -> bool:
	var spec := _counsel_spec(d)
	_prompt.text = "" if _counsel_open() else spec.hint
	_detail.text = ""
	if _counsel_open(): return true
	if spec.get("stage") == "prepare":
		# ShengXiZhiNew L55/L112: a plain confirmation, with no name window.
		for action: String in ["invoke", "pass"]:
			var control := _confirm_button(false) if action == "invoke" \
				else _source_button("取消", "ShengxiPrepareCancel", false, &"game_btn_txt_cancel")
			var id := String(spec.get(action, ""))
			control.disabled = id.is_empty()
			_flow.add_child(control)
			if not control.disabled: control.pressed.connect(_send.bind(id, int(d.request_id), int(d.revision)))
		return true
	var style: Dictionary = COUNSEL_STYLES[_counsel_spell(d)]
	for action: String in ["draw", "open", "pass"]:
		var label := String(style.get(action, "取消"))
		var button := SelectedAct.make_button(label)
		button.name = "NativeOption_%s_%s" % [style.prefix, action]
		_flow.add_child(button)
		if action == "open":
			button.disabled = spec.names.is_empty()
			button.pressed.connect(_open_counsel)
		else:
			var id: String = spec[action]
			button.disabled = id.is_empty()
			if not button.disabled: button.pressed.connect(_send.bind(id, int(d.request_id), int(d.revision)))
	return true


func _cancel_sun_draft() -> void:
	if not _auto_input_clear() or _autoplay: return
	if _sun.back():
		_refresh_interaction()
		return
	var d: Dictionary = _view.decision
	for op: Dictionary in d.options:
		if op.action == "pass":
			_send(op.id, _sun.stamp.x, _sun.stamp.y)
			return


func _build_sun_picker(d: Dictionary) -> bool:
	_prompt.text = _sun.hint()
	_detail.text = ""
	if not _sun.aiming(): return true
	if _sun.stage == "fubi":
		var actions := _sun.branches()
		for key: String in ["grant", "double", "pass"]:
			var text := {"grant": "获得定仪效果", "double": "翻倍定仪效果", "pass": "取消"}[key] as String
			var button := SelectedAct.make_button(text)
			button.name = "NativeOption_SunFubi_" + key
			var receipt: String = actions.get(key, "")
			button.disabled = key != "pass" and receipt.is_empty()
			if key == "pass": button.pressed.connect(_cancel_sun_draft)
			elif not button.disabled: button.pressed.connect(_send.bind(receipt, int(d.request_id), int(d.revision)))
			_flow.add_child(button)
		_queue_actions()
		return true
	var confirm := _confirm_button(false)
	_flow.add_child(confirm)
	confirm.disabled = _sun.picked.is_empty()
	if not confirm.disabled:
		if _sun.stage == "zuici": confirm.pressed.connect(_open_sun_counsel)
		else: confirm.pressed.connect(_send.bind(_sun.dingyi_wire(), _sun.stamp.x, _sun.stamp.y))
	var cancel := _source_button("取消", "SunTargetCancel", false, &"game_btn_txt_cancel")
	cancel.pressed.connect(_cancel_sun_draft)
	_flow.add_child(cancel)
	return true


func _build_powei_picker(d: Dictionary) -> bool:
	if _skill_input.mode == "material_edit" and _skill_input.key == "shen_powei":
		return _build_material_edit(d)
	_prompt.text = d.hint
	_detail.text = ""
	for tile: Tile in _row.get_children():
		tile.set_interaction(false, false, tile._equipment)
	_row.reflow()
	var damage := SelectedAct.make_button("弃1张手牌对其造成1点伤害")
	damage.name = "PoweiDamageChoice"
	damage.disabled = d.pc_powei_branches.damage_cards.is_empty()
	damage.pressed.connect(_open_powei_damage.bind(_zone_stamp(d)))
	_flow.add_child(damage)
	var receipts := {}
	for op: Dictionary in d.options:
		receipts[op.action] = op.id
	for row: Array in [["powei_take", "PoweiTakeChoice", "获得其1张手牌"], ["pass", "PoweiDeclineChoice", "取消"]]:
		var button := SelectedAct.make_button(row[2])
		button.name = row[1]
		button.disabled = not receipts.has(row[0])
		if not button.disabled:
			button.pressed.connect(_send.bind(String(receipts[row[0]]), int(d.request_id), int(d.revision)))
		_flow.add_child(button)
	_queue_actions()
	return true


func _open_powei_damage(stamp: Vector2i) -> void:
	var d: Dictionary = _view.decision
	if not _auto_input_clear() or _autoplay or _zone_stamp(d) != stamp or not d.has("pc_powei_branches") or not _skill_input.mode.is_empty():
		return
	var legal: Array[int] = []
	legal.assign(d.pc_powei_branches.damage_cards)
	var spec := MaterialEdit.make(legal, 1, 1)
	if spec.is_empty(): return
	# PoWeiNew:183–186 only changes the client's step. There is no request
	# or countdown transition until one physical hand card is confirmed.
	spec.hint = d.pc_powei_branches.damage_hint
	_skill_input.arm_material_edit({"key": "shen_powei", "spell": 1009, "name": "破围"}, d, spec)
	_refresh_interaction()


func _build_native_picker(d: Dictionary) -> bool:
	if d.has("pc_powei_branches"):
		return _build_powei_picker(d)
	if d.has("pc_tanfeng_branches") or _tanfeng.active():
		_prompt.text = "" if not _tanfeng.active() or _tanfeng.in_zone else String(d.pc_tanfeng_strip.hint)
		_detail.text = ""
		_response_band.hide()
		for tile: Tile in _row.get_children():
			tile.set_interaction(false, false, tile._equipment)
		_row.reflow()
		if _tanfeng.active() and not _tanfeng.in_zone:
			var accept := _confirm_button(false)
			accept.name = "TanFengStripTargetConfirm"
			accept.disabled = _tanfeng.peer < 0
			accept.pressed.connect(_open_tanfeng_zone.bind(_tanfeng.stamp))
			_flow.add_child(accept)
		return true
	if d.has("pc_zhenwei_effects"):
		_prompt.text = ""
		_detail.text = ""
		for tile: Tile in _row.get_children():
			tile.set_interaction(false, false, tile._equipment)
		_row.reflow()
		return true
	if _weipo_open():
		# UIZhiNangDlg has no independent clock; the tips refresh instead
		# places WeiPo:getOptTips on the chooser's own bg.
		_prompt.text = ""
		_detail.text = ""
		for tile: Tile in _row.get_children():
			tile.set_interaction(false, false, tile._equipment)
		_row.reflow()
		return true
	if _sun.active(): return _build_sun_picker(d)
	if _counsel_spell(d) >= 0: return _build_counsel(d)
	if d.get("pc_qingshi", {}).get("stage") == "self":
		return _build_qingshi_self(d)
	if d.get("pc_kaigong", {}).get("stage") == "self":
		return _build_kaigong_self(d)
	if d.has("pc_qingdao"):
		return _build_qingdao(d)
	if _dao.active():
		return _build_dao(d)
	if d.has("pc_xiaoqiao_stage"):
		return _build_xiaoqiao(d)
	if d.has("pc_tingwei_choice") or d.has("pc_sifeng_distribution"):
		_prompt.text = ""
		_detail.text = ""
		return true
	if d.get("pc_bique_view", false):
		_prompt.text = ""
		_detail.text = ""
		return true # Viewing physical cards does not expose their hidden internal continuation.
	if d.get("pc_bique_adjust", false):
		_prompt.text = d.hint
		_detail.text = ""
		for op: Dictionary in d.options:
			var button := _source_button("取消", "BiQueAdjustCancel", false, &"game_btn_txt_cancel") if op.action == "pass" else _confirm_button(false)
			_flow.add_child(button)
			button.pressed.connect(_send.bind(op.id, int(d.request_id), int(d.revision)))
		return true
	if d.get("pc_sifeng_finish", false):
		_prompt.text = d.hint
		_detail.text = ""
		for op: Dictionary in d.options:
			var recover: bool = op.action == "take_pile"
			var label := "获得伺锋牌" if recover else ("对%s造成伤害" % _name(int(d.target)))
			var button := SelectedAct.make_button(label)
			button.name = "SiFengTake" if recover else "SiFengBurn"
			button.accessibility_name = label
			_flow.add_child(button)
			button.pressed.connect(_send.bind(op.id, int(d.request_id), int(d.revision)))
		return true
	if _is_jichou(d, "jichou_menu") or _is_jichou(d, "jichou_magic"):
		return _build_jichou(d)
	if _is_cuifeng_offer(d):
		# ShiCuiFeng:getOptTips / castSpell (L63-109): already fixed to the current
		# turn role; TxtManager:L1450-1468 colors the bare skill and card names.
		_prompt.text = "你可发动摧锋，视为对%s使用增加伤害的决斗" % _name(int(d.target))
		_detail.text = ""
		for op: Dictionary in d.options:
			var b := _confirm_button(false) if op.action == "invoke" else _source_button("取消", "CuiFengDecline", false, &"game_btn_txt_cancel")
			_flow.add_child(b)
			b.pressed.connect(_send.bind(op.id, int(d.request_id), int(d.revision)))
		return true
	if d.has("pc_magic_declare"):
		_prompt.text = ""
		_detail.text = ""
		return true
	if d.has("pc_zai_answer"): return _build_zai_answer(d)
	if d.has("pc_charge_amount"):
		_prompt.text = d.hint
		_detail.text = ""
		return true
	if _jingtu_options(d): return _build_jingtu_options(d)
	if d.get("pc_beizhu_award", false) or d.get("pc_funan_collect", false):
		_prompt.text = d.hint
		_detail.text = ""
		var accept_action := "b5_fun_take" if d.get("pc_funan_collect", false) else "sp_raid_beiaward"
		var cancel_name := "FunanCancel" if accept_action == "b5_fun_take" else "BeizhuNoReward"
		for op: Dictionary in d.options:
			var accept: bool = op.action == accept_action
			var b := _confirm_button(false) if accept else _source_button("取消", cancel_name, false, &"game_btn_txt_cancel")
			_flow.add_child(b)
			b.pressed.connect(_send.bind(op.id, int(d.request_id), int(d.revision)))
		return true
	if d.get("pc_duojing_offer", false):
		_prompt.text = d.hint
		_detail.text = ""
		for op: Dictionary in d.options:
			var b := _confirm_button(false) if op.action == "invoke" else _source_button("取消", "DuoJingDecline", false, &"game_btn_txt_cancel")
			_flow.add_child(b)
			b.pressed.connect(_send.bind(op.id, int(d.request_id), int(d.revision)))
		return true
	if d.get("pc_shenshi_phase") == "review":
		_prompt.text = d.hint
		_detail.text = ""
		for op: Dictionary in d.options:
			var control := _confirm_button(false) if op.action == "invoke" else _source_button("取消", "ShenShiDecline", false, &"game_btn_txt_cancel")
			_flow.add_child(control)
			control.pressed.connect(_send.bind(op.id, int(d.request_id), int(d.revision)))
		return true
	if d.get("pc_shenshi_phase") == "inspect":
		_prompt.text = ""
		_detail.text = ""
		return true
	if d.has("pc_compare"):
		# In a native comparison the chooser is still the hand row, but the
		# confirm and response clock belong to UIPinDianDlg.
		_detail.text = ""
		return true
	var page_action := String(d.get("pc_hand_page", {}).get("action", ""))
	if not page_action.is_empty() and not _kaigong_play_page(d):
		return _build_pile_card_controls(d, page_action)
	if not ZhanDialog.stage(d).is_empty():
		return _build_zhanlie_controls(d)
	if _zhen != null and ZhenDialog.matches(d):
		_prompt.text = ZhenDialog.ROW_TIP
		_detail.text = ""
		if _zhen.editing:
			_queue_actions()
			return true
		var heal := SelectedAct.make_button("回复2点体力")
		heal.name = "ZhenFengStart_Recover"
		heal.disabled = true
		_flow.add_child(heal)
		if ZhenDialog.can_edit(d):
			var edit := SelectedAct.make_button("修改技能")
			edit.name = "ZhenFengStart_Modify"
			_flow.add_child(edit)
			edit.pressed.connect(_zhen.open_editor)
		for op: Dictionary in d.options:
			if op.action == "recover":
				heal.disabled = false
				heal.pressed.connect(_send.bind(op.id, int(d.request_id), int(d.revision)))
			elif op.action == "pass":
				var cancel := SelectedAct.make_button("取消")
				cancel.name = "ZhenFengStart_Cancel"
				_flow.add_child(cancel)
				cancel.pressed.connect(_send.bind(op.id, int(d.request_id), int(d.revision)))
		_queue_actions()
		return true
	if _weiyan != null and WeiYanForm.matches(d):
		_prompt.text = WeiYanForm.TEXT[_weiyan.stage]
		_detail.text = ""
		for tile: Tile in _row.get_children():
			var id := int(String(tile.name).trim_prefix("Hand_"))
			tile.set_interaction(_weiyan.can_pick(id), _weiyan.is_picked(id), tile._equipment, false)
		var gear: Array = [] if _weiyan.stage != WeiYanForm.PAY else _weiyan.legal.map(func(id: int) -> Dictionary: return {"card": id})
		_layout_seats[_local_seat()].equipment.allow_material_group(gear, _weiyan.picked)
		_row.reflow()
		return true
	if _weiyan_zone(d) or d.has("pc_zone_multi") or d.has("pc_skill_zone"):
		if not _zone_ready(d):
			var who := _name(int(d.pc_skill_zone.target))
			_prompt.text = String(d.pc_skill_zone.invoke_caption) % who
			_detail.text = ""
			_flow.add_child(_confirm_button(false))
			_flow.get_node("ConfirmAction").pressed.connect(_invoke_zone.bind(_zone_stamp(d)))
			var cancel := _source_button("取消", "ZoneInvokeDecline", false, &"game_btn_txt_cancel")
			_flow.add_child(cancel)
			cancel.pressed.connect(_send.bind(d.pc_skill_zone.invoke_pass, int(d.request_id), int(d.revision)))
			_queue_actions()
			return true
		_prompt.text = ""
		_detail.text = ""
		return true
	if d.has("pc_deck_order"):
		_prompt.text = ""
		_detail.text = ""
		return true
	if CuifuDress.matches(d) or FanPicker.matches(d):
		_prompt.text="";_detail.text=""
		return true
	if d.has("pc_zhongyong_choice") and _skill_input.mode.is_empty():
		return _build_zhongyong_choice(d)
	if d.get("pc_labeled_options", false):
		_prompt.text = d.hint
		_detail.text = ""
		for op: Dictionary in d.get("pc_labeled_rows", d.options):
			var button := SelectedAct.make_button(op.label)
			if d.has("pc_labeled_width"):
				button.custom_minimum_size.x = float(d.pc_labeled_width)
			button.name = "NativeOption_" + String(op.action)
			button.disabled = String(op.id).is_empty()
			if not button.disabled: button.pressed.connect(_send.bind(op.id, int(d.request_id), int(d.revision)))
			_flow.add_child(button)
		_queue_actions()
		return true
	if SelectedAct.matches(d):
		var mou := SelectedAct.mou_fanjian(d)
		var template := "%s发动了反间且扣置了一张牌，你须选择一项，然后获得此牌" if mou else "%s发动反间，请选择1项"
		_prompt.text = template % _name(int(d.source))
		_detail.text = ""
		for op: Dictionary in d.options:
			var button := SelectedAct.make_button(SelectedAct.caption(d, String(op.action)))
			button.name = ("MouFanJian_" if mou else "JieFanJian_") + String(op.action)
			_flow.add_child(button)
			button.pressed.connect(_send.bind(op.id, int(d.request_id), int(d.revision)))
		_queue_actions()
		return true
	if _zhou.frame >= 0 and _build_zhouyu_controls(d): return true
	if not _skill_input.mode.is_empty(): return _build_play_skill(d)
	if _build_country_counter(d): return true
	if _gift.frame_id < 0 or not d.has("gift_picker"): return false
	if d.gift_picker.get("protocol") == "shi_chiyun":
		_prompt.text = _gift.prompt(d)
		_detail.text = ""
	var enabled := _gift.available(d)
	for card: Dictionary in _view.hand:
		var id := int(card.id)
		var tile := _row.get_node_or_null("Hand_%d" % id) as Tile
		if tile != null: tile.set_interaction(not _gift.sending and id in enabled, id in _gift.cards, false, false)
	_row.reflow()
	# gs_specialSpell.DisCardBySpellId: >=5 hand, min>=3 and whitelisted skill 1504.
	# Neither RenDe (31) nor JieRenDe (699) has a one-key/invert button on this PC build.
	var confirm := _confirm_button(false)
	_flow.add_child(confirm)
	confirm.disabled = not _gift.can_confirm(d)
	confirm.pressed.connect(_confirm_gift)
	var cancel := _source_button("取消", "GiftCancel", false, &"game_btn_txt_cancel")
	_flow.add_child(cancel)
	cancel.disabled = _gift.sending
	cancel.pressed.connect(_cancel_gift)
	if _gift.sending: _advance_gift.call_deferred(int(d.gift_picker.frame), int(d.request_id), int(d.revision))
	return true


func _zhanlie_peer(d: Dictionary, seat: int) -> bool:
	return seat >= 0 and not ZhanDialog.option(d, "choose_peer", seat).is_empty()


static func _jingtu_options(d: Dictionary) -> bool:
	return d.get("kind") == "pc_native_sp4_stupa_ask" and d.get("effect") == "sp4_jingtu" and d.get("stage") == "colour"


func _build_zhongyong_choice(d: Dictionary) -> bool:
	_prompt.text = d.hint
	_detail.text = ""
	if d.pc_zhongyong_choice.mode == "sha":
		for op: Dictionary in d.options:
			var button := _confirm_button(false) if op.action == "j18_claim_sha" else _source_button("取消", "ZhongYongDecline", false, &"game_btn_txt_cancel")
			_flow.add_child(button)
			button.pressed.connect(_send.bind(op.id, int(d.request_id), int(d.revision)))
		return true
	for row: Array in [["获得【闪】","j18_claim_shan"],["交出【闪】","j18_share_shan"],["取消","pass"]]:
		var action := String(row[1])
		var choice := SelectedAct.make_button(String(row[0]))
		choice.name = "NativeOption_ZhongYong_" + action
		_flow.add_child(choice)
		if action == "j18_share_shan":
			choice.disabled = not d.pc_zhongyong_choice.can_give
			choice.pressed.connect(_open_zhongyong_shan.bind(int(d.request_id), int(d.revision)))
			continue
		for op: Dictionary in d.options:
			if op.action == action:
				choice.pressed.connect(_send.bind(op.id, int(d.request_id), int(d.revision)))
				break
	_queue_actions()
	return true


func _open_zhongyong_shan(request: int, revision: int) -> void:
	if not _auto_input_clear() or _autoplay or not _skill_input.mode.is_empty(): return
	var d: Dictionary = _view.decision
	if int(d.get("request_id", -1)) != request or int(d.get("revision", -1)) != revision: return
	if not d.get("pc_zhongyong_choice", {}).get("can_give", false): return
	# L188–190 enters a local portrait step, not a new room request.
	var pick := {
		"kind": d.kind, "pc_portrait_action": "j18_share_shan",
		"options": d.options.filter(func(o: Dictionary) -> bool: return o.action in ["j18_share_shan", "pass"]),
	}
	var stage := SkillInput.forced_portraits(pick, _view.players[_local_seat()].get("native_skill_buttons", []))
	if stage.is_empty(): return
	_skill_input.arm(stage.binding, stage, d)
	_clear_card_selection()
	_refresh_interaction()


func _build_pile_card_controls(d: Dictionary, action: String) -> bool:
	# The one selected card comes from the projected page, not from a row
	# of option text. All replies remain bound to the authoritative request.
	var confirm := _confirm_button(false)
	confirm.disabled = true
	_flow.add_child(confirm)
	for op: Dictionary in d.options:
		if op.action == action and int(op.card) == _selected_id:
			confirm.disabled = false
			confirm.pressed.connect(_send.bind(op.id, int(d.request_id), int(d.revision)))
		elif op.action == "pass":
			var cancel := _source_button("取消", "PilePageCancel", false, &"game_btn_txt_cancel")
			_flow.add_child(cancel)
			cancel.pressed.connect(_send.bind(op.id, int(d.request_id), int(d.revision)))
	_prompt.text = d.hint
	_detail.text = ""
	_queue_actions()
	return true


func _build_jingtu_options(d: Dictionary) -> bool:
	# JingTu:getOptionButtons / canPlay. Keep both colour slots even when a
	# pile is empty; only offered decisions can submit. The fourth slot is conditional.
	var labels := {"stupa_black": "获得黑色“业”牌", "stupa_red": "获得红色“业”牌", "stupa_both": "背水", "pass": "取消"}
	var options := {}
	for option: Dictionary in d.options: options[option.action] = option
	for action: String in labels:
		if action == "stupa_both" and not options.has(action): continue
		var b := SelectedAct.make_button(labels[action], action == "stupa_both")
		b.name = "JingTu_" + action
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.disabled = not options.has(action)
		_flow.add_child(b)
		if not b.disabled: b.pressed.connect(_send.bind(options[action].id, int(d.request_id), int(d.revision)))
	_prompt.text = d.hint
	_detail.text = ""
	_queue_actions()
	return true


func _build_zhanlie_controls(d: Dictionary) -> bool:
	var stage := ZhanDialog.stage(d)
	_prompt.text = ""
	_detail.text = ""
	if stage == "zhan_enhance":
		return true # The only buttons for this request live inside UIZhanLieDlg.
	var confirm: Dictionary = {}
	match stage:
		"zhan_first":
			_prompt.text = "你是否发动战烈，视为使用带有%d个额外效果的杀" % int(d.zhanlie_form.max_count)
			if _target >= 0: confirm = ZhanDialog.option(d, "choose_peer", _target)
		"zhan_second":
			_prompt.text = "你可以额外指定一名其他角色"
			if _target >= 0: confirm = ZhanDialog.option(d, "choose_peer", _target)
		"zhan_pay":
			_prompt.text = "请先弃置一张牌，否则你无法响应此杀"
			if _selected_id >= 0: confirm = ZhanDialog.option(d, "discard", _selected_id, "card")
		_: return false
	var confirm_button := _confirm_button(stage == "zhan_pay")
	_flow.add_child(confirm_button)
	confirm_button.disabled = confirm.is_empty()
	if not confirm.is_empty():
		confirm_button.pressed.connect(_send.bind(confirm.id, int(d.request_id), int(d.revision)))
	var pass_op := ZhanDialog.option(d, "pass")
	if not pass_op.is_empty():
		var cancel := _source_button("取消", "ZhanLieSkip", false, &"game_btn_txt_cancel")
		_flow.add_child(cancel)
		cancel.pressed.connect(_send.bind(pass_op.id, int(d.request_id), int(d.revision)))
	return true


func _open_skill_description(index: int) -> bool:
	var bindings: Array = _view.players[_local_seat()].get("native_skill_buttons", [])
	if index < 0 or index >= bindings.size(): return false
	var binding: Dictionary = bindings[index]
	var spell := int(binding.spell)
	var flags := Skill.style_flags(spell)
	var body: String = NativeSkillText.DESCRIPTIONS.get(spell,"")
	if flags.is_empty() or int(flags[0]) not in [1,2] or body.is_empty(): return false
	if _gift_help == null:
		_gift_help = GiftHelp.new()
		_gift_help.name = "NativeSkillDescTip"
		add_child(_gift_help)
	_desc_request = int(_view.get("decision",{}).get("request_id",-1))
	_gift_help.show_at(_standard_skills[index], String(binding.name), body, int(flags[0]) == 1)
	return true


func _build_zhouyu_controls(d: Dictionary) -> bool:
	match String(d.stage):
		"xiong_branch":
			_prompt.text = "你可发动雄姿，令你其他技能均只能在回合内发动指定选项，然后摸2张牌"
			for op: Dictionary in d.options:
				var b := ShiZhouForms.limited_button(int(op.get("branch", 0)))
				if b == null: continue
				b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				if op.action == "pass":
					# SelectedAct 613–634: the smaller cancel plate's center
					# is two units below the limited buttons, not on their baseline.
					var slot := Button.new()
					slot.name = "XiongZiCancelSlot"
					slot.self_modulate.a = 0.0
					slot.mouse_filter = MOUSE_FILTER_IGNORE
					slot.focus_mode = FOCUS_NONE
					slot.custom_minimum_size = Vector2(b.custom_minimum_size.x, 86)
					_flow.add_child(slot)
					slot.add_child(b)
					b.position = Vector2(0, 7)
					b.size = b.custom_minimum_size
				else:
					_flow.add_child(b)
				b.pressed.connect(_send.bind(op.id, int(d.request_id), int(d.revision)))
			_queue_actions()
			return true
		"chi_result":
			_prompt.text = "你已触发炽沄，请选择一项"
			for op: Dictionary in d.options:
				_zhou_choice(d, op, _send.bind(op.id, int(d.request_id), int(d.revision)))
			return true
		"yan_peer":
			_prompt.text = "你可发动焰洄，展示1名目标角色的1张手牌"
			_zhou_target_controls(_open_yanhui, ShiZhouForms.option(d, "pass"))
			return true
		"yan_tail":
			if _zhou.aim == "burn_peer":
				_prompt.text = "对1名满足条件的角色造成1点火焰伤害"
				_zhou_target_controls(_apply_yan_tail, {}, int(d.zhouyu_form.branch) == 0)
			else:
				_prompt.text = "你已触发焰洄，请选择一项"
				var burn := ShiZhouForms.option(d, "burn_peer")
				var draw := ShiZhouForms.option(d, "draw")
				if not burn.is_empty(): _zhou_choice(d, burn, _open_yan_tail)
				if not draw.is_empty(): _zhou_choice(d, draw, _send.bind(draw.id, int(d.request_id), int(d.revision)))
			return true
		"fen_choice", "fen_pay":
			if _zhou.paying:
				_build_fentao_cost(d)
			else:
				_prompt.text = "你已触发焚涛，请选择一项"
				for op: Dictionary in d.options:
					var cb := _open_fentao_cost if op.action == "retain_chain" and int(d.amount) > 0 else _send.bind(op.id, int(d.request_id), int(d.revision))
					_zhou_choice(d, op, cb)
			return true
	return false


func _zhou_choice(d: Dictionary, op: Dictionary, callback: Callable) -> void:
	var caption := ShiZhouForms.choice_caption(d, op, _name(int(d.source)))
	if caption.is_empty(): return
	var b := SelectedAct.make_button(caption)
	b.name = "ShiZhouAct_" + String(op.action)
	_flow.add_child(b)
	b.pressed.connect(callback)
	_queue_actions()


func _zhou_legal_peer(d: Dictionary, peer: int) -> bool:
	return peer >= 0 and not _zhou.aim.is_empty() and not ShiZhouForms.option(d, _zhou.aim, -1, peer).is_empty()


func _zhou_target_controls(confirm: Callable, pass_op: Dictionary, back_to_tail := false) -> void:
	var button := _confirm_button(false)
	button.disabled = not _zhou_legal_peer(_view.decision, _zhou.peer)
	_flow.add_child(button)
	button.pressed.connect(confirm)
	if back_to_tail or not pass_op.is_empty():
		var cancel := _source_button("取消", "ShiZhouCancel", false, &"game_btn_txt_cancel")
		_flow.add_child(cancel)
		if back_to_tail: cancel.pressed.connect(_back_from_yan_tail)
		else: cancel.pressed.connect(_send.bind(pass_op.id, int(_view.decision.request_id), int(_view.decision.revision)))


func _sync_yanhui_picker(d: Dictionary, enabled: bool) -> void:
	var open: bool = enabled and _zhou.choosing_back and d.get("stage") == "yan_peer" and _zhou_legal_peer(d, _zhou.peer)
	if open and _yan_picker == null:
		_yan_picker = ShiYanPicker.new()
		add_child(_yan_picker)
		_yan_picker.submitted.connect(_receive_yanhui)
		_yan_picker.canceled.connect(_back_from_yanhui)
	if _yan_picker != null:
		_yan_picker.present(d if open else {}, _zhou.peer, _name(_zhou.peer) if open else "", _view.get("decision_clock", {}))


func _yanhui_open() -> bool:
	return _yan_picker != null and _yan_picker.visible


func _open_yanhui() -> void:
	if not _auto_input_clear() or _autoplay or not _zhou_legal_peer(_view.decision, _zhou.peer): return
	_zhou.choosing_back = true
	_refresh_interaction()


func _back_from_yanhui() -> void:
	if not _zhou.choosing_back: return
	_zhou.choosing_back = false
	_refresh_interaction()


func _receive_yanhui(id: String, request: int, revision: int) -> void:
	var d: Dictionary = _view.decision
	if not _yanhui_open() or int(d.request_id) != request or int(d.revision) != revision: return
	if not d.options.any(func(o: Dictionary) -> bool: return o.action == "yan_reveal" and o.id == id and int(o.target) == _zhou.peer): return
	_zhou.choosing_back = false
	_yan_picker.present({}, -1, "", {})
	_send(id, request, revision)


func _open_yan_tail() -> void:
	if not _auto_input_clear() or _autoplay or _view.decision.get("stage") != "yan_tail": return
	_zhou.aim = "burn_peer"
	_refresh_interaction()


func _back_from_yan_tail() -> void:
	_zhou.aim = ""
	_zhou.peer = -1
	_clear_targets()
	_refresh_interaction()


func _apply_yan_tail() -> void:
	var d: Dictionary = _view.decision
	var op := ShiZhouForms.option(d, "burn_peer", -1, _zhou.peer) if _zhou.peer >= 0 else {}
	if not op.is_empty(): _send(op.id, int(d.request_id), int(d.revision))


func _open_fentao_cost() -> void:
	if not _auto_input_clear() or _autoplay or _view.decision.get("stage") != "fen_choice": return
	_zhou.paying = true
	_refresh_interaction()


func _build_fentao_cost(d: Dictionary) -> void:
	var count := int(d.amount)
	var available: Array = d.zhouyu_form.discard
	_prompt.text = "请选择弃置%d张牌" % count
	var open: Array = available.filter(func(id: int) -> bool:
		return id not in d.get("selected_cards", []) and (_zhou.paid.size() < count or id in _zhou.paid))
	# Actual hand/equipment material, not the generic list of textual equipment buttons.
	for tile: Tile in _row.get_children():
		var id := int(String(tile.name).trim_prefix("Hand_"))
		tile.set_interaction(id in open, id in _zhou.paid, tile._equipment, false)
	_row.reflow()
	var gear: Array = open.map(func(id: int) -> Dictionary: return {"card": id})
	_layout_seats[_local_seat()].equipment.allow_material_group(gear, _zhou.paid)
	var confirm := _confirm_button(false)
	_flow.add_child(confirm)
	confirm.disabled = _zhou.paid.size() != count
	confirm.pressed.connect(_confirm_fentao)
	if d.stage == "fen_choice":
		var cancel := _source_button("取消", "FenTaoBack", false, &"game_btn_txt_cancel")
		_flow.add_child(cancel)
		cancel.pressed.connect(func() -> void:
			_zhou.close_cost()
			_refresh_interaction())


func _confirm_fentao() -> void:
	if not _auto_input_clear() or _autoplay or not _zhou.paying: return
	var d: Dictionary = _view.decision
	if _zhou.paid.size() == int(d.amount):
		_send(ShiZhouForms.group_id("fen", int(d.actor), _zhou.paid), int(d.request_id), int(d.revision))


func _build_play_skill(d: Dictionary) -> bool:
	if _skill_input.mode == "target_draft":
		var local := _skill_input.local_target_draft()
		_prompt.text = String(_skill_input.edit.get("hint", "")) if local else d.hint
		_detail.text = ""
		if local:
			for tile: Tile in _row.get_children():
				tile.set_interaction(false, false, tile._equipment)
			_row.reflow()
		var response := _skill_input.selected()
		var weipo: bool = _skill_input.edit.get("weipo", false)
		var ok := _confirm_button(false)
		_flow.add_child(ok)
		ok.disabled = not PortraitDraft.valid(_skill_input.edit, _skill_input.picked_seats) if weipo else response.is_empty()
		if weipo and not ok.disabled:
			ok.pressed.connect(_open_weipo_counsel.bind(int(d.request_id), int(d.revision)))
		elif not response.is_empty():
			ok.pressed.connect(_send.bind(response.id, int(d.request_id), int(d.revision)))
		if local or _skill_input.edit.get("can_cancel", false):
			var cancel := _source_button("取消", "TargetDraftCancel", false, &"game_btn_txt_cancel")
			_flow.add_child(cancel)
			cancel.pressed.connect(_cancel_skill_input if local else _cancel_target_draft)
		return true
	if _skill_input.mode == "virtual_basic":
		return _build_virtual_basic(d)
	if _skill_input.mode == "material_edit":
		return _build_material_edit(d)
	for tile: Tile in _row.get_children():
		var id := int(String(tile.name).trim_prefix("Hand_"))
		tile.set_interaction(_skill_input.has_card(id), id==_skill_input.card, tile._equipment, false)
	_row.reflow()
	if _skill_input.zone_peer >= 0:
		_prompt.text = ""
		_detail.text = ""
		return true
	var receipt := _skill_input.selected()
	_prompt.text = "确定发动【%s】？" % _skill_input.title
	if _skill_input.mode == "material" and _skill_input.card < 0: _prompt.text = "请选择发动【%s】的手牌" % _skill_input.title
	elif receipt.is_empty(): _prompt.text = "请选择【%s】的目标角色" % _skill_input.title
	elif _skill_input.seat >= 0: _prompt.text = "对%s发动【%s】？" % [_name(_skill_input.seat), _skill_input.title]
	if _skill_input.mode == "card_target":
		_prompt.text = MOU_FANJIAN_PROMPT if _skill_input.needs_declaration else JIE_FANJIAN_PROMPT
	if _skill_input.key == "sp_beizhu" and _skill_input.mode == "portrait":
		_prompt.text = "你选择1角色观看手牌，根据有无杀进行操作"
	var jingtu_target: bool = _skill_input.mode == "forced_portrait" and _skill_input.spell == 1441 and d.get("stage") in ["hurt", "restore"]
	if jingtu_target or d.has("pc_portrait_action"): _prompt.text = d.hint
	for field in ["pc_qingshi", "pc_kaigong"]:
		if d.get(field, {}).get("stage") == "target":
			_prompt.text = String(d[field].get("hint", d.hint))
	if _skill_input.key == "jie5_zhongyong" and d.has("pc_zhongyong_choice"):
		_prompt.text = d.pc_zhongyong_choice.give_hint
	if _skill_input.spell == 1387: _prompt.text = _skill_input.material_hint(_prompt.text, "")
	var confirm := _confirm_button(false)
	_flow.add_child(confirm)
	confirm.disabled = receipt.is_empty()
	if not receipt.is_empty():
		if _skill_input.needs_declaration: confirm.pressed.connect(_open_mou_declaration)
		elif d.get("pc_dongjiao_zones", {}).has(_skill_input.seat):
			confirm.pressed.connect(_open_dongjiao_zone.bind(_skill_input.seat, int(d.request_id), int(d.revision)))
		else: confirm.pressed.connect(_send.bind(receipt.id,int(d.request_id),int(d.revision)))
	if jingtu_target: return true # Native JingTu:canCancel is false for both target decisions.
	var cancel := _source_button("取消","SkillCancel",false,&"game_btn_txt_cancel")
	_flow.add_child(cancel)
	if _skill_input.mode == "forced_portrait":
		cancel.disabled = not d.options.any(func(op:Dictionary)->bool:return op.action=="pass") and _skill_input.seat<0
	cancel.pressed.connect(_cancel_skill_input)
	return true


static func _is_jichou(d: Dictionary, stage: String) -> bool:
	return (d.get("kind") == "pc_native_sp4_strategy_ask" and d.get("effect") == "sp4_jichou"
		and d.get("stage") == stage)


func _jichou_palette_visible() -> bool:
	return (_magic_basic != null and _magic_basic.visible and _is_jichou(_view.get("decision", {}), "jichou_magic"))

func _jichou_option(d: Dictionary, action: String) -> Dictionary:
	for op: Dictionary in d.options:
		if op.action == action: return op
	return {}


func _build_jichou(d: Dictionary) -> bool:
	_detail.text = ""
	for tile: Tile in _row.get_children():
		var preview := tile.name == StringName("Hand_%d" % JICHOU_CARD_ID)
		tile.set_interaction(preview, preview, tile._equipment and not preview, preview)
	_row.reflow()
	_layout_seats[_local_seat()].equipment.allow_material([], -1)
	if _is_jichou(d, "jichou_menu"):
		const LABELS := {"book_branch_use": "使用锦囊牌", "book_branch_gift": "交出锦囊牌", "pass": "取消"}
		for action: String in LABELS:
			var row := _jichou_option(d, action)
			var button := SelectedAct.make_button(LABELS[action])
			button.name = "NativeOption_" + action
			button.disabled = row.is_empty()
			_flow.add_child(button)
			if not row.is_empty(): button.pressed.connect(_send.bind(row.id, int(d.request_id), int(d.revision)))
		_prompt.text = d.hint
		return true
	if _book_trick.key.is_empty():
		_prompt.text = ""
		return true # Only the dedicated MagicSkillDlg handles card-name input.
	var label := C.card_name(_book_trick.key)
	var seats := _book_trick.picked
	match _book_trick.key:
		"jiedao":
			_prompt.text = "借刀杀人 · 选择持武器的角色" if seats.is_empty() else (
				"选择%s出杀的目标" % _name(seats[0]) if seats.size() == 1 else "令%s向%s出杀" % [_name(seats[0]), _name(seats[1])])
		"tiesuo": _prompt.text = "铁索连环 · 选择1至2名角色"
		_: _prompt.text = "使用【%s】" % label if _book_trick.mode == "auto" else "请选择【%s】的目标角色" % label
	var receipt := _book_trick.selected()
	var button := _confirm_button(false)
	button.disabled = receipt.is_empty()
	_flow.add_child(button)
	if not receipt.is_empty(): button.pressed.connect(_send.bind(receipt.id, int(d.request_id), int(d.revision)))
	var cancel := _source_button("取消", "JiChouAimBack", false, &"game_btn_txt_cancel")
	_flow.add_child(cancel)
	cancel.pressed.connect(_back_jichou)
	return true


func _back_jichou() -> void:
	var d: Dictionary = _view.get("decision", {})
	if _autoplay or _settings_open or _round_open() or (not _is_jichou(d, "jichou_magic") and not _is_jichou(d, "jichou_gift")): return
	var back := _jichou_option(d, "book_back")
	if back.is_empty(): return
	if _magic_basic != null: _magic_basic.dismiss()
	_send(back.id, int(d.request_id), int(d.revision))


func _dao_modal_open() -> bool:
	return (_dao_material != null and _dao_material.visible) or (
		_dao.phase == DaoDraft.Phase.MAGIC and _magic_basic != null and _magic_basic.visible)


func _sync_dao_material(d: Dictionary) -> void:
	if _dao.phase != DaoDraft.Phase.MATERIAL or _dao.from_own_turn(d):
		if _dao_material != null: _dao_material.dismiss()
		return
	if _dao_material == null:
		_dao_material = DaoMaterial.new()
		add_child(_dao_material)
		_dao_material.confirmed.connect(_confirm_dao_material)
		_dao_material.canceled.connect(_cancel_dao_from)
	var spec: Dictionary = d.pc_daozhuan
	var at := int(spec.turn_seat)
	var names := {int(spec.actor): _name(int(spec.actor)), at: _name(at)}
	var nick := String(_view.players[at].get("nickname", "")) if at >= 0 and at < _view.players.size() else ""
	if nick.is_empty(): nick = "当前回合角色"
	_dao_material.present(spec, names, "你可以将你与%s的共1张牌置入弃牌堆，视为使用基本牌" % nick, _dao.stamp,
		_view.get("decision_clock", {}))


func _confirm_dao_material(key: String, stamp: Vector2i) -> void:
	if _settings_open or _autoplay or _round_open() or stamp != _dao.stamp:
		return
	if _dao.confirm_material(_view.decision, key):
		_refresh_interaction()


func _cancel_dao_from(stamp: Vector2i) -> void:
	if stamp == _dao.stamp:
		_cancel_dao()


func _cancel_dao() -> void:
	if not _dao.active(): return
	if _dao.phase == DaoDraft.Phase.MAGIC and _magic_basic != null:
		_magic_basic.dismiss()
	_dao.clear()
	_clear_card_selection()
	if _dao_material != null: _dao_material.dismiss()
	_refresh_interaction()


func _build_dao(d: Dictionary) -> bool:
	var own_payment := _dao.phase == DaoDraft.Phase.MATERIAL and _dao.from_own_turn(d)
	var own: Array = d.pc_daozhuan.own_ids if own_payment else []
	var selected := int(_dao.source(d).get("card", -1)) if own_payment else -1
	var gear_opts: Array[Dictionary] = []
	for id: int in own: gear_opts.append({"card": id})
	_layout_seats[_local_seat()].equipment.allow_material(gear_opts, selected)
	for tile: Tile in _row.get_children():
		var id := int(String(tile.name).trim_prefix("Hand_"))
		var virtual := id == DaoDraft.VIRTUAL_CARD_ID
		tile.set_interaction(id in own or virtual, id == selected or virtual, tile._equipment, false)
	_row.reflow()
	_detail.text = ""
	_response_band.hide()
	_prompt.text = ""
	if not own_payment and _dao.phase != DaoDraft.Phase.AIM:
		return true
	# The material confirmation is deliberately only a local draft action.
	var receipt := "" if own_payment else _dao.receipt(d)
	var accept := _confirm_button(false)
	accept.name = "DaoZhuanMaterialConfirm" if own_payment else "DaoZhuanCommit"
	accept.disabled = selected < 0 if own_payment else receipt.is_empty()
	_flow.add_child(accept)
	if own_payment:
		_prompt.text = "你可以将1张牌置入弃牌堆，视为使用基本牌"
		accept.pressed.connect(_confirm_dao_material.bind("", _dao.stamp))
	else:
		var form := _dao.form_key.split(":", true, 1)
		var card_name := C.card_name(form[0], form[1] if form.size() == 2 else "")
		_prompt.text = "请选择【%s】的目标" % card_name if _dao.needs_portrait(d) else "确定使用【%s】？" % card_name
		if not receipt.is_empty():
			accept.pressed.connect(_send.bind(receipt, _dao.stamp.x, _dao.stamp.y))
	var cancel := _source_button("取消", "DaoZhuanBack", false, &"game_btn_txt_cancel")
	_flow.add_child(cancel)
	cancel.pressed.connect(_cancel_dao)
	return true


func _sync_magic_basic(manual: bool) -> void:
	var d: Dictionary = _view.get("decision", {})
	var declaration: Dictionary = d.get("pc_magic_declare", {})
	var book := manual and _is_jichou(d, "jichou_magic")
	var stamp := Vector2i(int(d.get("request_id", -1)), int(d.get("revision", -1)))
	if not book or stamp != _book_request:
		_book_trick.clear()
		_book_request = stamp if book else Vector2i(-1, -1)
	var pick_book := book and _book_trick.key.is_empty()
	if not manual or (declaration.is_empty() and not _skill_input.choosing_basic() and not pick_book and _dao.phase != DaoDraft.Phase.MAGIC):
		if _magic_basic != null: _magic_basic.dismiss()
		return
	if _magic_basic == null:
		_magic_basic = MagicBasic.new()
		add_child(_magic_basic)
		_magic_basic.chosen.connect(_choose_virtual_basic)
		_magic_basic.canceled.connect(_cancel_virtual_basic)
	if _dao.phase == DaoDraft.Phase.MAGIC:
		_magic_basic.present(DaoMaterial.title_art(), _dao.forms(d), _dao.stamp, -1, _view.get("decision_clock", {}),
			{"hint": "选择视为使用的牌", "can_cancel": true})
		return
	if pick_book:
		var enabled: Array[String] = []
		var rows: Array = []
		for key: String in DECLARATION_ART:
			rows.append([key, C.card_name(key), DECLARATION_ART[key]])
			if d.options.any(func(o: Dictionary) -> bool: return o.action == "b4_cast" and o.effective == key):
				enabled.append(key)
		var title := LocalResources.get_local("original_pc/skill_zone_titles/game_skill_tittle_1192.png") as Texture2D
		_magic_basic.present(title, enabled, stamp, -1, _view.get("decision_clock", {}),
			{"left": [], "right": rows, "hint": d.hint, "can_cancel": true})
		return
	if not declaration.is_empty():
		var enabled: Array[String] = []
		var left: Array[String] = []
		var right: Array = []
		for op: Dictionary in d.options:
			if op.action != "yj4_des_name": continue
			var key := _magic_declaration_key(op)
			enabled.append(key)
			if DECLARATION_ART.has(key):
				right.append([key, String(op.label), DECLARATION_ART[key]])
			else:
				left.append(key)
		var title := LocalResources.get_local("original_pc/skill_zone_titles/game_skill_tittle_762.png") as Texture2D
		var card_types := "基本牌" if declaration.basic_only else "基本牌或普通锦囊牌"
		var hint := "%s展示手牌【%s】，选择你要声明的1种%s" % [_name(declaration.source), declaration.card_label, card_types]
		_magic_basic.present(title, enabled, Vector2i(d.request_id, d.revision), -1, _view.get("decision_clock", {}),
			{"left": left, "right": right, "hint": hint, "can_cancel": false})
		return
	if _skill_input.free_basic:
		var title := LocalResources.get_local("original_pc/skill_zone_titles/game_skill_tittle_1673.png") as Texture2D
		var choices := _skill_input.virtual_choices()
		_magic_basic.present(title, choices, stamp, -1, _view.get("decision_clock", {}),
			{"left":choices, "hint":"你可发动【武翊】，视为使用一张【杀】"})
		return
	_magic_basic.present(XIUGE_TITLE, _skill_input.virtual_choices(),
		Vector2i(_skill_input.request, _skill_input.revision), _skill_input.card, _view.get("decision_clock", {}))


func _magic_declaration_key(op: Dictionary) -> String:
	var nature := String(op.get("declared_nature", ""))
	return String(op.card_name) + (":" + nature if not nature.is_empty() else "")


func _choose_virtual_basic(key: String, stamp: Vector2i, material: int) -> void:
	if _autoplay or _settings_open: return
	var d: Dictionary = _view.get("decision", {})
	if stamp != Vector2i(int(d.get("request_id", -1)), int(d.get("revision", -1))): return
	if _dao.phase == DaoDraft.Phase.MAGIC:
		if stamp == _dao.stamp and _magic_basic.visible and not _round_open() and _dao.declare(d, key):
			_magic_basic.dismiss()
			_refresh_interaction()
		return
	if _is_jichou(d, "jichou_magic") and material == -1 and _magic_basic != null and _magic_basic.visible and not _round_open():
		if _book_trick.arm(key, d.options, key == "wuzhong" or C.has_group_targets(key)):
			_magic_basic.dismiss()
			_refresh_interaction()
		return
	if d.has("pc_magic_declare") and material == -1 and _magic_basic != null and _magic_basic.visible and not _round_open():
		for op: Dictionary in d.options:
			if op.action == "yj4_des_name" and _magic_declaration_key(op) == key:
				# Original onClickItem keeps WuXie's dialog until the receipt advances.
				if key == "wuxie":
					choice_requested.emit(stamp.x, stamp.y, op.id)
				else:
					_magic_basic.dismiss()
					_send(op.id, stamp.x, stamp.y)
				return
		return
	if not _skill_input.choosing_basic() or _skill_input.card != material or key not in _skill_input.virtual_choices():
		return
	_skill_input.virtual_choice = key
	_skill_input.seat = -1
	_refresh_interaction()


func _cancel_virtual_basic() -> void:
	if _dao.phase == DaoDraft.Phase.MAGIC:
		_cancel_dao()
		return
	if _is_jichou(_view.get("decision", {}), "jichou_magic"):
		_back_jichou()
		return
	if not _skill_input.choosing_basic() or _magic_basic == null: return
	_magic_basic.dismiss()
	_cancel_skill_input()


func _build_virtual_basic(d: Dictionary) -> bool:
	var enabled: Array[Dictionary] = []
	for op: Dictionary in _skill_input.options:
		if _skill_input.has_card(int(op.card)): enabled.append(op)
	_layout_seats[_local_seat()].equipment.allow_material(enabled, _skill_input.card)
	for tile: Tile in _row.get_children():
		var id := int(String(tile.name).trim_prefix("Hand_"))
		var selected: bool = id == _skill_input.card or id == (WUYI_CARD_ID if _skill_input.free_basic else XIUGE_CARD_ID)
		tile.set_interaction(_skill_input.has_card(id), selected, false, selected)
	_row.reflow()
	if _skill_input.choosing_basic():
		_prompt.text = ""
		_detail.text = ""
		return true
	if _skill_input.virtual_choice.is_empty():
		var suits := {}
		for face: Dictionary in _view.players[_local_seat()].get("faceup_hand", []):
			suits[face.suit] = true
		_prompt.text = "你可以发动褽装，%s1张对应副类别的装备牌，视为使用基本牌" % ("展示" if suits.size() == 4 else "弃置")
	else:
		var form := _skill_input.virtual_choice.split(":", true, 1)
		var card_name := C.card_name(form[0], form[1] if form.size() > 1 else "")
		_prompt.text = "请选择【%s】的目标" % card_name if form[0] == "sha" else "确定使用【%s】？" % card_name
		if _skill_input.free_basic and form[0] == "shan":
			_prompt.text = "是否发动【武翊】，视为使用一张【闪】"
		if d.get("kind") == "rescue":
			_prompt.text = "使用【%s】救援%s" % [card_name, _name(int(d.target))]
	_detail.text = ""
	var receipt := _skill_input.selected()
	var confirm := _confirm_button(false)
	_flow.add_child(confirm)
	confirm.disabled = receipt.is_empty()
	if not receipt.is_empty():
		confirm.pressed.connect(_send.bind(receipt.id, int(d.request_id), int(d.revision)))
	var cancel := _source_button("取消", "SkillCancel", false, &"game_btn_txt_cancel")
	_flow.add_child(cancel)
	cancel.pressed.connect(_cancel_skill_input)
	return true


func _open_dongjiao_zone(peer: int, request: int, revision: int) -> void:
	if not _auto_input_clear() or _autoplay or _skill_input.request != request or _skill_input.revision != revision:
		return
	if not _view.decision.get("pc_dongjiao_zones", {}).has(peer): return
	_skill_input.zone_peer = peer
	_refresh_interaction()


func _build_zai_answer(d: Dictionary) -> bool:
	var source := _name(int(d.pc_zai_answer.source))
	if _skill_input.mode == "material_edit" and _skill_input.key == "mou_zaiqi":
		return _build_material_edit(d, "%s发动了【再起】，你弃置1张牌令其回复体力" % source)
	_prompt.text = "%s发动了【再起】，你须选择1项" % source
	_detail.text = ""
	for tile: Tile in _row.get_children():
		tile.set_interaction(false, false, tile._equipment, false)
	_row.reflow()
	_layout_seats[_local_seat()].equipment.allow_material([], -1)
	var draw := SelectedAct.make_button("令%s摸牌" % source)
	draw.name = "ZaiQiAnswerDraw"
	draw.pressed.connect(_send.bind(d.pc_zai_answer.draw, int(d.request_id), int(d.revision)))
	_flow.add_child(draw)
	var pay := SelectedAct.make_button("你弃牌令%s回复体力" % source)
	pay.name = "ZaiQiAnswerPay"
	pay.disabled = d.pc_zai_answer.pay.is_empty()
	pay.pressed.connect(_open_zai_payment.bind(int(d.request_id), int(d.revision)))
	_flow.add_child(pay)
	_queue_actions()
	return true


func _open_zai_payment(request: int, revision: int) -> void:
	if not _auto_input_clear() or _autoplay or not _skill_input.mode.is_empty(): return
	var d: Dictionary = _view.decision
	var spec: Dictionary = d.get("pc_zai_answer", {}).get("pay", {})
	if spec.is_empty() or d.request_id != request or d.revision != revision: return
	_clear_card_selection()
	_skill_input.arm_material_edit({"key": "mou_zaiqi", "spell": 1176, "name": "再起"}, d, spec)
	_refresh_interaction()


func _build_material_edit(d: Dictionary, zai_hint := "") -> bool:
	var chosen := _skill_input.picked
	for tile: Tile in _row.get_children():
		var id := int(String(tile.name).trim_prefix("Hand_"))
		tile.set_interaction(_skill_input.has_card(id), id in chosen, false, false)
	_row.reflow()
	var slots: Array = []
	for slot in Military.SLOTS:
		var face: Dictionary = _view.players[_local_seat()].get(slot, {})
		if not face.is_empty() and _skill_input.has_card(int(face.id)):
			slots.append({"card": int(face.id)})
	_layout_seats[_local_seat()].equipment.allow_material_group(slots, chosen)
	var hint: String = _skill_input.edit.get("hint", d.get("hint", "")) if zai_hint.is_empty() else zai_hint
	if hint.is_empty():
		hint = "%s：请选择要使用的牌" % _skill_input.title
	# HeYuan:getOptTips already describes both the target and the cost.
	_prompt.text = hint if d.get("pc_heyuan_edit", false) or _yiji_reserve(d) else _skill_input.material_hint(hint, _name(_skill_input.seat) if _skill_input.seat >= 0 else "")
	var ready := _skill_input.selected()
	if not ready.is_empty() and _skill_input.key == "shen_powei" and d.has("pc_powei_branches"):
		ready = {"id": "pc_powei_damage:%d" % chosen[0]}
	var physical_discard: bool = d.get("pc_sifeng_discard", false) or d.get("pc_fa_discard", false)
	var bing_cost := FanPicker.is_bing_de(d, "bing_cost")
	if not ready.is_empty() and (bing_cost or physical_discard or not zai_hint.is_empty() or d.get("pc_shenshi_phase") == "gift" or d.get("pc_chenshi_gift", false)):
		# A single physical-card reply preserves its historic receipt; the
		# shared selector only edits the held card/equipment while pending.
		var action := "discard" if physical_discard else ("select" if d.get("pc_shenshi_phase") == "gift" else "zai_pay")
		if bing_cost: action = "sp4_bing_cost"
		if d.get("pc_chenshi_gift", false): action = "b5_zhi_gift"
		ready = {}
		for op: Dictionary in d.options:
			if op.action == action and int(op.card) == chosen[0]:
				ready = op
				break
	var confirm := _confirm_button(d.kind == "discard")
	_flow.add_child(confirm)
	confirm.disabled = ready.is_empty()
	if not ready.is_empty():
		confirm.pressed.connect(_send.bind(ready.id, int(d.request_id), int(d.revision)))
	if _skill_input.edit.get("can_cancel", true):
		var zhenwei: bool = d.get("pc_zhenwei_seal", false)
		var cancel := _source_button("不弃牌" if zhenwei else "取消", "SkillCancel", false,
			&"" if zhenwei else &"game_btn_txt_cancel")
		_flow.add_child(cancel)
		cancel.pressed.connect(_cancel_skill_input)
	return true


func _cancel_target_draft() -> void:
	if not _auto_input_clear() or _autoplay or _skill_input.mode != "target_draft" or not _skill_input.edit.get("can_cancel", false):
		return
	_send(PortraitDraft.CANCEL, _skill_input.request, _skill_input.revision)


func _cancel_skill_input() -> void:
	if not _auto_input_clear() or _autoplay: return
	if _skill_input.mode == "material_edit" and _skill_input.key == "shen_powei" and _view.decision.has("pc_powei_branches"):
		# PoWeiNew:162–174 returns to the same offer; only the initial third
		# option declines the trigger. No wire receipt and no clock reset.
		_skill_input.clear()
		_clear_card_selection()
		_refresh_interaction()
		return
	if _skill_input.free_basic and _skill_input.virtual_choice.get_slice(":", 0) == "sha":
		# ShiWuYi:399–407 removes the staged card and returns to MagicSkillDlg.
		_skill_input.virtual_choice = ""
		_skill_input.seat = -1
		_clear_card_selection()
		_refresh_interaction()
		return
	if _skill_input.mode == "material_edit" and not _skill_input.edit.get("can_cancel", true): return
	if _is_jichou(_view.decision, "jichou_gift"):
		_back_jichou()
		return
	if _skill_input.key == "jie5_zhongyong" and _view.decision.has("pc_zhongyong_choice"):
		# JieZhongYong:214–223 returns to the three choices locally.
		_skill_input.clear()
		_clear_card_selection()
		_refresh_interaction()
		return
	if _skill_input.mode == "material_edit" and _skill_input.key == "mou_zaiqi" and _view.decision.has("pc_zai_answer"):
		# MouZaiQi:154–173, local back and empty draft; no cancel receipt.
		_skill_input.clear()
		_clear_card_selection()
		_refresh_interaction()
		return
	var local_material: bool = _skill_input.mode == "material_edit" and _view.decision.get("pc_material_play", {}).has(_skill_input.key)
	if not local_material and _skill_input.mode in ["forced_portrait", "material_edit"]:
		var d: Dictionary = _view.decision
		for op: Dictionary in d.options:
			if op.action=="pass":
				_send(op.id,int(d.request_id),int(d.revision))
				return
		_skill_input.seat=-1
	else: _skill_input.clear()
	_clear_card_selection()
	_refresh_interaction()


func _cancel_gift() -> void:
	if not _auto_input_clear() or _autoplay or _gift.sending: return
	var d: Dictionary = _view.decision
	if not d.has("gift_picker"): return
	for op: Dictionary in d.options:
		if op.action == "pass":
			_send(op.id, int(d.request_id), int(d.revision))
			return


func _confirm_gift() -> void:
	if not _auto_input_clear() or _autoplay or not _view.decision.has("gift_picker"): return
	var d: Dictionary = _view.decision
	if d.gift_picker.get("protocol") == "shi_chiyun":
		if _gift.can_confirm(d): _send(ShiZhouForms.group_id("chi", _gift.target, _gift.cards), int(d.request_id), int(d.revision))
	elif _gift.start(d):
		_refresh_interaction()


func _advance_gift(frame: int, request: int, revision: int) -> void:
	if not is_inside_tree() or not _auto_input_clear() or _autoplay: return
	var d: Dictionary = _view.decision
	if _gift.frame_id != frame or int(d.request_id) != request or int(d.revision) != revision: return
	var op := _gift.next(d)
	if not op.is_empty(): _send(op.id, request, revision)


func _control(label: String, key: String, callback: Callable, primary: bool = false) -> Button:
	if key == "AutoStop":
		if _trusteeship == null:
			_trusteeship = Trusteeship.new()
			_trusteeship.name = "AutoStop"
			_trusteeship.z_index = 4
			add_child(_trusteeship)
			_trusteeship.arrange(size)
			_trusteeship.pressed.connect(_cancel_pc_trusteeship)
		if _trusteeship.available:
			return _trusteeship
		_trusteeship.name = "UnavailableTrusteeshipArt"
	if not _actions_at.is_empty() and key.begins_with("Action_"):
		var stable := _flow.get_node_or_null(NodePath(key)) as Button
		if stable != null:
			_flow.move_child(stable, -1) # After confirm/cancel, in option order.
			return stable
	var country_pass: bool = key == "Action_pass" and _country and not CountryAction.for_action("pass", _view.decision, {}, _name).is_empty()
	var native_yingzi := _is_source_yingzi(_view.decision)
	var source_cancel: bool = not country_pass and key == "Action_pass" and (_view.get("phase") == "opening_hand"
		or _view.decision.get("kind") == "pc_rende"
		or native_yingzi
		or _view.decision.get("kind") in ["guicai", "liuli", "fankui_offer"]
		or _is_batch02_choice(_view.decision)
		or _view.decision.has("judgment_frame")
		or _view.decision.has("card_use") or C.has_group_targets(_view.decision.get("effect", "")))
	if source_cancel:
		label = "取消"
	elif not country_pass and key == "Action_pass" and _view.decision.kind not in ["collateral_sha", "fire_pay"]:
		label = "不发动" if _view.decision.kind in ["jianxiong", "jizhi", "pack_end"] else "不响应"
	if key == "Action_pass" and _view.decision.get("kind") == "fire_pay":
		label = "放弃"
	elif key == "Action_pass" and _view.decision.get("kind") in ["fan_change", "swords_offer", "axe_pay",
			"blade_retry", "ice_offer", "bow_mount", "spear_pay", "spear_target", "ox_transfer"]:
		label = _action_name("pass", _view.decision, {})
	var word: StringName = WORDS.get(key, &"")
	if source_cancel:
		word = &"game_btn_txt_cancel"
	elif native_yingzi and key == "Action_invoke":
		# TYPE_TRIGGER_SPELL creates the ordinary confirm/cancel pair.
		label = "确定"
		word = &"game_btn_txt_confirm"
		primary = true
	var button := _source_button(label, key, primary or key == "Action_redraw", word)
	if _country and key in ["Action_gz_main", "Action_gz_vice", "Action_gz_both"]:
		button.background_texture = CountryArt.texture("gz_btn_liangjiang1")
		button.pressed_texture = CountryArt.texture("gz_btn_liangjiang2")
		if key == "Action_gz_both":
			button.word_texture = CountryArt.texture("gz_txt_liangjiang")
	if _country and key.begins_with("Action_pcgz_"):
		var mark_name := ""
		for action: String in CountryAction.MARK_KEYS:
			if key == "Action_" + action or key.begins_with("Action_" + action + "_"):
				mark_name = CountryAction.MARK_KEYS[action]
				break
		if not mark_name.is_empty():
			button.leading_texture = CountryArt.mark(mark_name)
			button.background_texture = CountryArt.mark_button(false)
			button.pressed_texture = CountryArt.mark_button(true)
			button.custom_minimum_size.x += button.custom_minimum_size.y * 0.84
	_flow.add_child(button)
	button.pressed.connect(callback)
	return button


func _source_button(label: String, key: String, primary: bool, word: StringName) -> Action:
	var button := Action.new()
	button.name = key
	button.text = label
	var kind: String = _view.get("decision", {}).get("kind", "")
	if (key == "Action_pass" and kind in ["collateral_sha", "fire_pay"]) or (key == "ConfirmAction" and kind == "fire_show"):
		if _tiny_response_font == null:
			_init_tiny_response_font()
		button.caption_font = _tiny_response_font
		button.fit_caption_to_plate = true
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.set_art(primary, word)
	_queue_actions()
	return button


func _build_country_counter(d: Dictionary) -> bool:
	# UIGameBaseDlg:1242–1255; normal Confirm/Cancel are replaced only
	# for the actually selected physical Guozhan Nullification.
	if (not _country or d.get("kind") != "counter" or int(d.get("actor", -1)) != _local_seat()
			or _selected_id < 0 or _selected_effect != "gz_wuxie" or not _selected_skill.is_empty()
			or not _skill_input.mode.is_empty()):
		return false
	var held := _drag_own_card(_selected_id)
	if held.get("type") != "gz_wuxie" or held.get("local_virtual_face", false):
		return false
	var single := ""
	var camp := ""
	var canceled := ""
	for op: Dictionary in d.options:
		if op.action == "pass":
			canceled = op.id
		elif int(op.card) == _selected_id and op.effective == "gz_wuxie" and op.skill.is_empty():
			if op.action == "respond":
				single = op.id
			elif op.action == "gz_counter_camp":
				camp = op.id
	if single.is_empty():
		return false
	var ordinary_cancel := _flow.get_node_or_null("Action_pass")
	if ordinary_cancel != null:
		_flow.remove_child(ordinary_cancel)
		ordinary_cancel.queue_free()
	_country_counter_button("CountryCounterSingle", "对单个", single, d)
	_country_counter_button("CountryCounterCamp", "对势力", camp, d)
	_country_counter_button("CountryCounterCancel", "取消", canceled, d)
	_detail.text = ""
	_queue_actions()
	return true


func _country_counter_button(key: String, caption: String, option: String, d: Dictionary) -> void:
	# Match the retail stock textures; the two scopes use 28px WenQ,
	# while the cancellation uses the baked original text image.
	var button := Action.make_dialog_confirm(key) as Action
	button.accessibility_name = caption
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.disabled = option.is_empty()
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	if key == "CountryCounterCancel":
		button.background_texture = preload("res://assets/local/original_pc/avatar_cards/game_skill_btn_cancel.png")
		button.word_texture = preload("res://assets/local/original_pc/avatar_cards/game_skill_label_cancel.png")
		button.custom_minimum_size = button.background_texture.get_size()
	else:
		button.word_texture = null
		var label := U.label(caption, 28, Color.WHITE)
		label.name = "Caption"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		U.fit(label, button)
	if not option.is_empty():
		button.pressed.connect(_submit_country_counter.bind(option, int(d.request_id), int(d.revision), _selected_id))
	_flow.add_child(button)


func _submit_country_counter(option: String, request: int, revision: int, card: int) -> void:
	if not _auto_input_clear() or _autoplay or card != _selected_id or _selected_effect != "gz_wuxie" or not _selected_skill.is_empty():
		return
	var current: Dictionary = _view.decision
	if current.get("kind") == "counter" and int(current.request_id) == request and int(current.revision) == revision:
		_send(option, request, revision)


func _selection_controls(decision: Dictionary) -> void:
	if _country and _selected_id >= 0 and _selected_effect == "gz_luli":
		for op: Dictionary in decision.get("options", []):
			if int(op.card) != _selected_id or op.effective != _selected_effect:
				continue
			if op.action == "use":
				var major: bool = _view.players[int(op.targets[0])].get("major", false)
				_control("选择大势力" if major else "选择小势力", "CountryLuliMajor" if major else "CountryLuliMinor",
					_send.bind(op.id, int(decision.request_id), int(decision.revision)))
	var plain_counter: bool = decision.get("kind") == "counter" and _selected_effect == "wuxie" \
		and _selected_skill.is_empty()
	if _selected_id >= 0 and not plain_counter and decision.get("kind") not in ["collateral_sha", "fire_pay", "guicai", "liuli"]:
		_control("取消选择", "ClearSelection", func() -> void: _cancel_selection())


# PC GameDragCardLogic.lua:40–61/UIDragCardLayer.lua:172–173,342–515.
# Keep the draft untouched until release; this is a pointer shortcut into the same
# choice as Confirm, not a new rule, hotkey, response assist, or automatic action.
func _drag_play_decision() -> Dictionary:
	if not Prefs.live().card_slide or _autoplay or not _auto_input_clear():
		return {}
	var d: Dictionary = _view.decision
	var mode: String = _view.get("mode_id", "")
	# GameDragCardLogic:17–28 does not disallow Model 47. Limit this lift
	# to the implemented six-seat standard branch and its proven prints.
	var standard_country := mode == Country.ID and Country.is_standard(_view.get("country_ruleset", ""))
	# GameDragCardLogic:L17–28 does not exclude Models 15 or 16.
	if ((not Army.MODES.has(mode) and not standard_country) or int(_view.get("viewer", -1)) != 0 or int(d.get("actor", -1)) != _local_seat()
			or d.get("kind") not in ["play", "dodge", "rescue"] or d.has("stage") or d.has("pc_hand_page")
			or d.has("pc_target_draft") or d.has("gift_picker") or not _skill_input.mode.is_empty()
			or _dao.active()):
		return {}
	if d.kind == "dodge" and (d.get("effect") not in ["sha", "wanjian"] or d.has("remaining")):
		return {}
	# Tao.lua:120–131 takes the rescuer's target from the live ask. Dragging
	# into the use area only confirms the response; it does not pick a seat.
	if d.kind == "rescue" and int(d.get("target", -1)) not in range(_view.players.size()):
		return {}
	return d


func _drag_own_card(card: int) -> Dictionary:
	for held: Dictionary in _view.hand:
		if int(held.id) == card:
			return held
	return {}


func _drag_use_choice(d: Dictionary, card: int) -> Dictionary:
	var face := _drag_own_card(card)
	var kind: String = d.get("kind", "")
	var response := kind != "play"
	var wanted := "shan" if kind == "dodge" else "tao"
	if kind == "play":
		var printed: String = face.get("type", "")
		# UIDragCardLayer:L539–545 tests the spell's selectable minimum.
		# Mode 47 uses an implicit same-camp group for Yiyi and no selected
		# portrait for equipment installation (Sanjian targets only on trigger).
		if (printed in ORDINARY_DRAG_USE_PRINTS
				or (C.definition(printed).get("kind", "") in C.Military.SLOTS and Army.has_face(printed, ""))
				or (_view.get("mode_id") == Country.ID and printed in ["gz_yiyi", "gz_sanjian", "gz_wuliu"])):
			wanted = printed
	if kind not in ["play", "dodge", "rescue"] or face.get("type") != wanted or card < 0 \
			or face.get("local_virtual_face", false) or face.has("native_convert_nature"):
		return {}
	var chosen: Dictionary = {}
	for op: Dictionary in d.options:
		if int(op.get("card", -1)) != card or op.get("effective") != wanted \
				or op.get("action") != ("respond" if response else "use"):
			continue
		# Only this exact physical copy and its unambiguous normal choice.
		# Play uses seat 0 for self or the implicit group; response target=-1
		# belongs to the request (including a rescue), not to the pointer.
		if (op.get("skill", "") != "" or int(op.get("target", -2)) != (-1 if response else 0)
				or op.has("targets") or op.has("borrowed_from") or op.has("materials")
				or op.has("skill_form") or op.has("provider") or not chosen.is_empty()):
			return {}
		chosen = op
	return chosen


func _drag_target_choices(d: Dictionary, card: int) -> Dictionary:
	if d.get("kind") != "play":
		return {}
	var face := _drag_own_card(card)
	var printed: String = face.get("type", "")
	# UIDragCardLayer L494–502 sends Confirm for a valid ordinary target.
	# Each of these prints starts with one target; later private inspection,
	# material requests and judgment are not part of the drag.
	var country: bool = _view.get("mode_id") == Country.ID
	if (printed not in ["sha", "juedou", "guohe", "shunshou", "huogong", "lebu", "bingliang"]
			and not (country and printed == "gz_zhibi")) or face.has("native_convert_nature") \
			or face.get("local_virtual_face", false):
		return {}
	if country and printed == "sha" and face.get("nature", "") not in ["", "fire", "thunder"]:
		return {}
	var choices := {}
	for op: Dictionary in d.options:
		if (int(op.card) != card or op.action != "use" or op.effective != printed
				or not op.skill.is_empty() or op.get("nature", "") != face.get("nature", "")):
			continue
		# A multi-target, converted or borrowed choice still belongs to the regular selector.
		var seat := int(op.target)
		# The original target hit loop includes the local portrait. Fire
		# Attack can offer that target; the kernel excludes its last card.
		if (seat < 0 or (seat == 0 and printed != "huogong") or seat >= _layout_seats.size() or choices.has(seat)
				or op.has("targets") or op.has("borrowed_from") or op.has("materials")
				or op.has("skill_form") or op.has("provider")):
			return {}
		choices[seat] = String(op.id)
	return choices


func _drag_hits(at: Vector2, control: Control) -> bool:
	return (is_instance_valid(control) and control.is_visible_in_tree()
		and Rect2(Vector2.ZERO, control.size).has_point(control.get_global_transform_with_canvas().affine_inverse() * at))


func _drag_hit_tile(at: Vector2) -> Button:
	if not _drag_hits(at, _scroll):
		return null
	for i in range(_row.get_child_count() - 1, -1, -1):
		var tile := _row.get_child(i) as Button
		if _drag_hits(at, tile):
			return tile
	return null


func _drag_hit_seat(at: Vector2, choices: Dictionary) -> int:
	var tip := _card_drag.target_rect(at)
	var candidate := -1
	for seat: int in choices:
		var face: Control = _layout_seats[seat].face_hit
		if not face.is_visible_in_tree():
			continue
		var touch := face.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, face.size)
		if touch.intersects(tip):
			if seat == _card_drag.hovered_seat:
				return seat
			if candidate < 0:
				candidate = seat
	return candidate


func _show_drag_targets(choices: Dictionary, hit: int, active: bool) -> void:
	var players: Array = _view.get("players", [])
	for i in _layout_seats.size():
		var cue := SourceSeat.DragTarget.NONE
		if active and i < players.size() and players[i].alive:
			if i == hit:
				cue = SourceSeat.DragTarget.HIT
			else:
				cue = SourceSeat.DragTarget.ELIGIBLE if choices.has(i) else SourceSeat.DragTarget.UNAVAILABLE
		_layout_seats[i].present_drag_target(cue)


func _cancel_card_drag() -> void:
	if is_instance_valid(_card_drag) and _card_drag.card >= 0:
		var had_preview := _card_drag.dragging
		var targeted := _card_drag.use_print.is_empty()
		_card_drag.reset()
		if had_preview and targeted:
			_row.present_drag(null)
			_show_drag_targets({}, -1, false)


func _check_card_drag() -> Dictionary:
	if not is_instance_valid(_card_drag) or _card_drag.card < 0:
		return {}
	var d := _drag_play_decision()
	if (d.is_empty() or not is_instance_valid(_card_drag.source_tile)
			or not _card_drag.source_tile.is_visible_in_tree()
			or _card_drag.stamp != Vector2i(int(d.request_id), int(d.revision))):
		_cancel_card_drag()
		return {}
	return d


func _input(event: InputEvent) -> void:
	if _drag_owns_left and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		# Recover if a fresh press arrives after a swallowed OS release.
		_cancel_card_drag()
		_drag_owns_left = false
	if _drag_owns_left:
		if event is InputEventKey and event.is_action_pressed("ui_cancel"):
			_cancel_card_drag()
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseMotion:
			# A resize/focus change can deliver hover-only motion during capture.
			# Do not move the dragged card without the button that owns the gesture.
			if event.button_mask & MOUSE_BUTTON_MASK_LEFT and not _check_card_drag().is_empty():
				var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
				if _card_drag.dragging or _card_drag.crosses_threshold(local):
					if not _card_drag.use_print.is_empty():
						if _drag_use_choice(_view.decision, _card_drag.card).is_empty():
							_cancel_card_drag()
						else:
							if not _card_drag.dragging and _draw_motion != null:
								_draw_motion.stop_local()
							_card_drag.move_to_zone(local, Prefs.live().motion == "full")
					else:
						var first := not _card_drag.dragging
						var choices := _drag_target_choices(_view.decision, _card_drag.card)
						if choices.is_empty():
							_cancel_card_drag()
						else:
							if first:
								_row.present_drag(_card_drag.source_tile)
							var hit := _drag_hit_seat(local, choices)
							if first or hit != _card_drag.hovered_seat:
								_show_drag_targets(choices, hit, true)
							_card_drag.move_to(local, hit)
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if not event.pressed:
				_drag_owns_left = false
				var d := _check_card_drag()
				if not d.is_empty():
					var card := _card_drag.card
					var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
					var dragged := _card_drag.dragging or _card_drag.crosses_threshold(local)
					var option := ""
					if dragged and not _card_drag.use_print.is_empty():
						var picked := _drag_use_choice(d, card)
						if not picked.is_empty() and _card_drag.use_zone.accepts(local):
							option = picked.id
							_drag_drop_card = card
							_drag_drop_face = _card_drag.use_zone.painted_rect(local)
					elif dragged:
						var choices := _drag_target_choices(d, card)
						var seat := _drag_hit_seat(local, choices)
						if seat >= 0:
							option = choices[seat]
					_cancel_card_drag()
					if not option.is_empty():
						_send(option, int(d.request_id), int(d.revision))
						_drag_drop_card = -1
						_drag_drop_face = Rect2()
					elif not dragged:
						var tile := _drag_hit_tile(event.position)
						if tile != null and not tile.disabled and tile.name == StringName("Hand_%d" % card):
							tile.grab_focus()
							_pick_card(card)
			get_viewport().set_input_as_handled()
		elif (event is InputEventMouseButton or event is InputEventKey) and event.is_pressed():
			# A second input can still act on the real draft. Do not leave
			# temporary presentation overlaying it or give the mouse release a second chance.
			_cancel_card_drag()
		return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	var d := _drag_play_decision()
	if d.is_empty():
		return
	var tile := _drag_hit_tile(event.position) as Tile
	if tile == null or tile.disabled or not String(tile.name).begins_with("Hand_"):
		return
	var id_text := String(tile.name).trim_prefix("Hand_")
	if not id_text.is_valid_int():
		return
	var id := int(id_text)
	var use_print := {}
	if _drag_target_choices(d, id).is_empty():
		if _drag_use_choice(d, id).is_empty():
			return
		use_print = _drag_own_card(id)
	if _card_drag == null:
		_card_drag = DragPlay.new()
		_card_drag.name = "NativeCardDrag"
		_card_drag.z_index = 4
		add_child(_card_drag)
	var inverse := get_global_transform_with_canvas().affine_inverse()
	_drag_owns_left = _card_drag.arm(id, Vector2i(int(d.request_id), int(d.revision)),
		tile, inverse * event.position, _ray_scale(), use_print, size)
	if _drag_owns_left:
		get_viewport().set_input_as_handled()


# The implicit target set belongs to the rule request. A click only commits
# an unambiguous printed group trick, never a response or a skill conversion.
func _direct_group_click(card: int, decision: Dictionary) -> Dictionary:
	if (_autoplay or not _auto_input_clear() or decision.get("kind") != "play"
			or int(decision.get("actor", -1)) != _local_seat() or decision.has("stage")
			or decision.has("pc_hand_page") or decision.has("pc_target_draft")
			or not _selected_skill.is_empty() or not _book_trick.key.is_empty()):
		return {}
	var face := _drag_own_card(card)
	var printed: String = face.get("type", "")
	if printed not in ["nanman", "wanjian"] or face.get("local_virtual_face", false) or face.has("native_convert_nature"):
		return {}
	var legal: Dictionary = {}
	for option: Dictionary in decision.options:
		if int(option.get("card", -1)) != card:
			continue
		if (not legal.is_empty() or option.get("action") != "use" or option.get("effective") != printed
				or not String(option.get("skill", "")).is_empty() or int(option.get("target", -1)) != _local_seat()
				or option.has("targets") or option.has("borrowed_from") or option.has("materials")
				or option.has("provider") or option.has("skill_form")):
			return {}
		legal = option
	return legal


func _pick_card(id:int)->void:
	var active_kai: Dictionary = _view.decision.get("pc_kaigong", {})
	if active_kai.get("stage") == "self":
		_toggle_kaigong_self(id, active_kai)
		return
	if _kaigong_play_page(_view.decision) and (not _auto_input_clear() or _autoplay
		or not _view.decision.options.any(func(o: Dictionary) -> bool: return o.action == "use" and int(o.card) == id)):
		return
	if _view.decision.has("pc_qingdao"):
		if _auto_input_clear() and not _autoplay and _qingdao.toggle_card(_view.decision, id):
			_refresh_interaction()
		return
	if _dao.active():
		if _auto_input_clear() and not _autoplay:
			if id == DaoDraft.VIRTUAL_CARD_ID:
				_cancel_dao()
			elif _dao.toggle_own(_view.decision, id):
				_refresh_interaction()
		return
	if id == JICHOU_CARD_ID:
		if not _book_trick.key.is_empty(): _back_jichou()
		return
	if _weiyan != null and _weiyan.request >= 0:
		if _auto_input_clear() and not _autoplay: _weiyan.toggle(id)
		return
	if _zhou.paying:
		if _auto_input_clear() and not _autoplay:
			_zhou.toggle_cost(_view.decision, id)
			_refresh_interaction()
		return
	if not _skill_input.mode.is_empty():
		if _auto_input_clear() and not _autoplay and _skill_input.has_card(id):
			if _skill_input.mode == "material_edit":
				_skill_input.toggle_material(id)
			else:
				_skill_input.card = -1 if _skill_input.card==id else id
				if _skill_input.mode != "card_target": _skill_input.seat = -1
			_refresh_interaction()
		return
	if _gift.frame_id >= 0:
		if _auto_input_clear() and not _autoplay:
			_gift.toggle_card(_view.decision, id)
			_refresh_interaction()
		return
	var direct := _direct_group_click(id, _view.decision)
	if not direct.is_empty():
		_send(direct.id, int(_view.decision.request_id), int(_view.decision.revision))
		return
	var old:=_selected_id
	super._pick_card(id)
	if _settings_open or _autoplay or _view.get("replay",false) or _view.get("decision",{}).get("kind")!="play":return
	if _selected_id<0 and old==id:
		local_hand_pick.emit({},{});return
	if _selected_id!=id or old==id:return
	# Announce only our visible hand, never another seat's hidden cards or an automatic selection.
	for card:Dictionary in _view.hand:
		if int(card.id)==id:
			local_hand_pick.emit(card,_view.players[_local_seat()]);return


func _cancel_selection() -> bool:
	if _zone_picker_visible() and (_view.decision.get("stage") == "powei_get_card"
			or _view.decision.get("pc_skill_zone", {}).get("no_cancel", false)):
		return true # The mandatory one-tap zone has no manual Cancel action.
	if _tanfeng_branches_open():
		_tanfeng_branches.back()
		return true
	if _tanfeng.active():
		if _tanfeng.in_zone and _zone_picker_visible(): _zone_picker.cancel_skill()
		elif _tanfeng.peer >= 0:
			_tanfeng.back_to_portraits()
			_refresh_interaction()
		return true
	if _zhenwei_open():
		if _zhenwei_effects != null and _zhenwei_effects.visible:
			_zhenwei_effects.back()
		return true
	if _weipo_open():
		_weipo_picker.cancel()
		return true
	if _counsel_open():
		_counsel_picker.cancel()
		return true
	if _sun.active():
		if not _settings_open and not _round_open() and not _autoplay:
			if _sun.counsel and _sun_counsel != null: _sun_counsel.cancel()
			elif _sun.aiming(): _cancel_sun_draft()
		return true # mandatory effect or card pick never opens an unrelated cancel
	if _qingdao.phase != QingDraft.Phase.BRANCH:
		_back_qingdao()
		return true
	if _dao.active():
		_cancel_dao()
		return true
	if _xiaoqiao_open():
		_xiaoqiao_back()
		return true # The forced gain cannot be dismissed by Esc either.
	if not _book_trick.key.is_empty() and _is_jichou(_view.decision, "jichou_magic"):
		_back_jichou()
		return true
	if _magic_basic != null and _magic_basic.visible:
		_magic_basic.cancel()
		return true
	if _zone_picker_visible() and (_view.decision.has("pc_skill_zone") or _skill_input.zone_peer >= 0):
		return _zone_picker.cancel_skill()
	if _zhan_dialog != null and _zhan_dialog.cancel():
		return true
	if _zhen != null and _zhen.back():
		return true
	if _weiyan != null and _weiyan.request >= 0 and _auto_input_clear() and not _autoplay:
		return _weiyan.cancel()
	if _charge_amount != null and _auto_input_clear() and not _autoplay and _charge_amount.cancel():
		return true
	if _yan_picker != null and _yan_picker.visible:
		_back_from_yanhui()
		return true
	if _zhou.paying and _view.decision.get("stage") == "fen_choice":
		_zhou.close_cost()
		_refresh_interaction()
		return true
	if _zhou.aim == "burn_peer" and _view.decision.get("zhouyu_form", {}).get("branch", 0) == 0:
		_back_from_yan_tail()
		return true
	if not _skill_input.mode.is_empty() and _auto_input_clear():
		if _skill_input.mode == "target_draft":
			if _skill_input.local_target_draft():
				_cancel_skill_input()
				return true
			if not _skill_input.edit.get("can_cancel", false):
				return false
			_cancel_target_draft()
			return true
		_cancel_skill_input()
		return true
	if _gift.frame_id >= 0 and not _gift.sending and _auto_input_clear():
		_cancel_gift()
		return true
	if _selected_id < 0 or _settings_open or _pc_modal_open():
		return false
	var old := _selected_id
	_clear_card_selection()
	local_hand_pick.emit({},{})
	_refresh_interaction()
	var card := _row.get_node_or_null("Hand_%d" % old) as Button
	if card != null and not card.disabled:
		card.grab_focus()
	return true


func _pick_target(seat: int) -> void:
	if _sun.active():
		if _auto_input_clear() and _sun.toggle(seat): _refresh_interaction()
		return
	if _tanfeng.active():
		if _auto_input_clear() and not _autoplay and _tanfeng.toggle_target(_view.decision, seat):
			_refresh_interaction()
		return
	if _view.decision.has("pc_qingdao"):
		if _auto_input_clear() and not _autoplay and _qingdao.toggle(_view.decision, seat):
			_refresh_interaction()
		return
	if _dao.active():
		if _auto_input_clear() and not _autoplay and _dao.toggle_target(_view.decision, seat):
			_refresh_interaction()
		return
	if _view.decision.has("pc_xiaoqiao_stage"):
		if _auto_input_clear() and not _autoplay and _xiaoqiao_is_peer(_view.decision, seat):
			_xiaoqiao_peer = -1 if _xiaoqiao_peer == seat else seat
			_refresh_interaction()
		return
	if not _book_trick.key.is_empty():
		if _auto_input_clear() and not _autoplay and _book_trick.toggle(seat): _refresh_interaction()
		return
	if ZhanDialog.stage(_view.decision) in ["zhan_first", "zhan_second"]:
		if not _autoplay and _auto_input_clear() and _zhanlie_peer(_view.decision, seat):
			_target = -1 if seat == _target else seat
			_refresh_interaction()
		return
	if not _zhou.aim.is_empty():
		if _auto_input_clear() and not _autoplay and _zhou_legal_peer(_view.decision, seat):
			_zhou.peer = -1 if _zhou.peer == seat else seat
			_refresh_interaction()
		return
	if not _skill_input.mode.is_empty():
		if _skill_input.zone_peer < 0 and _auto_input_clear() and not _autoplay and _skill_input.can_target(seat):
			if _skill_input.mode == "target_draft":
				_skill_input.toggle_target(seat)
			else:
				_skill_input.seat = -1 if seat == _skill_input.seat else seat
			_refresh_interaction()
		return
	if _gift.frame_id >= 0:
		if _auto_input_clear() and not _autoplay:
			_gift.choose_target(_view.decision, seat)
			_refresh_interaction()
		return
	if _country and _view.decision.get("kind") in CountryAction.PRACTICE_TARGET_KINDS:
		if not _layout_seats[seat].disabled and _auto_input_clear():
			for op: Dictionary in _view.decision.options:
				if int(op.target) == seat and op.action in CountryAction.PRACTICE_TARGET_ACTIONS:
					_send(op.id, int(_view.decision.request_id), int(_view.decision.revision))
					break
		return
	if (seat != _local_seat() or _view.decision.get("kind") == "wei_yiji_give"
			or _selected_effect in ["jiedao", "huogong", "tiesuo", "tiaojiyanmei"]) and not _layout_seats[seat].disabled:
		super._pick_target(seat)


func use_original_pc_card_cues() -> bool:
	return true


func source_played_lane_readable() -> bool:
	return _played.has_readable_lane()


func show_battle_events(events: Array[Dictionary], fast: bool) -> void:
	_offer_initial_deal(events, fast)
	_track_public_targets(events, fast)
	if not fast and not _view.replay and not _settings_open and not _pc_modal_open() and not _round_open():
		for event: Dictionary in events:
			if event.kind == "pc_weipo_stock_missing" and int(event.actor) == 0:
				# OnRoleSpellOptLogic L1784–91 reports the missing declared name
				# after requesting payment; no fallback card prompt or sound.
				_portrait_tip("牌堆中没有" + C.card_name(String(event.declared)))
	if not _view.replay and events.any(func(e: Dictionary) -> bool: return e.kind == "match_start"):
		_huanshi_declaration_seq = -1
	if _country_marks != null and _country_marks.visible and not fast and _mark_motion_allowed():
		_country_marks.offer(events, _seat_total)
	if not _opening_handled and not _view.replay and events.any(func(e: Dictionary) -> bool:
			return e.kind == "match_start"):
		_opening_handled = true
		if not (fast or _autoplay or _played_obscured() or _help.visible) and Prefs.live().motion == "full":
			_play_opening()
	if _settings_open or _pc_modal_open() or _round_open() or fast or Prefs.live().motion != "full":
		_cancel_public_impacts()
		return
	var replay_paused: bool = _view.replay and not _view.playing
	if _snatch_animation != null and events.any(func(e: Dictionary) -> bool:
			return e.kind == "nullified" and e.get("card") == "shunshou"):
		_snatch_animation.stop()
	var blocked_loan := events.any(func(e: Dictionary) -> bool:
		return e.kind == "nullified" and e.get("card") == "jiedao")
	if blocked_loan and _target_rays != null and _target_rays._card == "jiedao":
		_target_rays.stop()
	var held_equip := {}
	if not replay_paused and not _help.visible and (_view.winner.is_empty() or _result_waiting):
		if _played.public_arrival_pending():
			for e: Dictionary in events:
				if EquipTrigger.follows_impact(e, _view, _seat_total):
					held_equip[int(e.seq)] = true
		_offer_equip_landings(events)
		_offer_equip_triggers(events, held_equip)
		_offer_committed_attack_rays(events)
		_zhou_fx.offer(events, _view)
		_seat_spine.offer(events)
		if not _view.replay:
			_offer_dynamic_skin_events(events)
		for event: Dictionary in events:
			if event.kind == "phase" and event.get("phase") == "prepare":
				var active := int(event.get("actor",-1))
				if active >= 0 and active < _seat_total:
					_layout_seats[active].play_star_sweep(int(event.seq))
			_offer_tempest_cinematic(event)
			if not _view.replay and event.kind == "mission" and event.get("skill") == "shen_powei" and not bool(event.get("success", true)):
				var owner := int(event.get("actor", -1))
				if owner >= 0 and owner < _seat_total:
					_layout_seats[owner].play_powei_failure(int(event.get("seq", -1)))
			if not _view.replay and event.kind == "mission" and event.get("skill") == "sp_huanshi_1571" and event.get("complete", false):
				_offer_huanshi_declaration(event)
			var wuyi := BattleCues.wuyi_declaration(event, _view.players)
			if not wuyi.is_empty():
				_wuyi_card_fx.play(wuyi.effect, wuyi.nature)
			if event.kind == "skill" and event.get("native_clip") == "817_zhenfeng":
				var actor := int(event.actor)
				if actor >= 0 and actor < _view.players.size() and _view.players[actor].hero == SkillFaces.TAISHICI:
					_taishici_fx.play(int(event.action_id), Prefs.live().skin_for(SkillFaces.TAISHICI))
			if event.kind == "skill" and event.get("native_clip") == "835_haokua":
				var caster: Dictionary = _view.players[int(event.actor)]
				if caster.hero == SkillFaces.WEIYAN:
					_weiyan_fx.play_hao(SkillFaces.state(caster.hero, caster), Prefs.live().skin_for(caster.hero))
			if event.kind == "mission" and event.get("skill") == WeiYanForm.Rules.MISSION:
				var actor := int(event.actor)
				var caster: Dictionary = _view.players[actor]
				if caster.hero != SkillFaces.WEIYAN or not caster.get("zhongao", {}).has("sign"): continue
				_weiyan_fx.play_outcome(String(event.outcome), Prefs.live().skin_for(caster.hero))
				if event.outcome == "failed" and actor == _local_seat(): _layout_seats[_local_seat()].play_hao_end()
		if _view.get("native_hero_batch","")==NativeHeroRoster.REVISION_B5_V1:
			for event:Dictionary in events:
				if event.kind=="skill" and event.get("native_clip")=="smz_zhaoxiong":
					if _sima_cutin==null:
						_sima_cutin=SimaCutin.new();_sima_cutin.name="OriginalPCZhaoXiong"
						U.fit(_sima_cutin,_sha_layer)
						_sima_cutin.observe(int(_view.revision))
					_sima_cutin.offer(event)
				if event.kind=="strategy_result" and event.get("native_spell_id")==1186:
					if _wurong==null:
						_wurong=GroupTrick.new();_wurong.name="OriginalPCWuRong"
						U.fit(_wurong,_sha_layer)
						_wurong.observe(int(_view.revision))
					_wurong.offer_wurong(event)
		for i in range(events.size() - 1, -1, -1):
			var event := events[i]
			if event.kind == "target_redirect":
				_show_target_rays(event)
				break
			if event.kind == "use" and event.get("card") == "shunshou":
				_show_snatch(event)
				break
			if event.kind == "use" and (event.get("card") in ["taoyuan", "jiedao", "huogong", "tiesuo"] or C.DELAYED.has(event.get("card"))):
				if blocked_loan and event.card == "jiedao":
					continue
				_show_target_rays(event)
				break
			if event.kind == "use" and GroupTrick.EXPECTED_TICKS.has(StringName(event.get("card", ""))):
				_group_motion().offer(event)
				break
	if not replay_paused and _view.winner.is_empty() and events.any(func(e: Dictionary) -> bool:
			return e.kind == "respond" and e.get("card") == "wuxie"):
		for cue: Dictionary in ResponseEvents.counters(_view.events, int(events.front().seq) - 1):
			_play_counter(cue)
	var pips := _changed_pips(events)
	var shield_links := _shield_hit_links(events)
	var linked_receipts: Array = shield_links.values()
	var late: Array[Dictionary] = []
	var present_motion := not replay_paused and not _help.visible
	for event in events:
		var actor := int(event.get("actor", -1))
		# The Peach can be accepted before the previous strike is displayed.
		# Its later flight is not an arrival dependency of that strike.
		var await_face := present_motion and _played.public_arrival_pending(int(event.seq))
		if event.kind == "death" and _death_paints.get(actor, -1) == int(event.seq):
			late.append({"event": event, "paint_death": true})
			continue
		if event.kind == "shield_change":
			if present_motion and _shield_pending.has(int(event.seq)) and not linked_receipts.has(event):
				late.append({"event": event})
			continue
		var attached_shield: Dictionary = shield_links.get(int(event.seq), {})
		if held_equip.has(int(event.seq)):
			late.append({"event": event, "defense_equip": true,
				"arrival_deadline": Time.get_ticks_msec() + PUBLIC_EFFECT_MAX_WAIT_MS if await_face else -1})
			continue
		var hit_delay := BattleCues.card_hp_cue_ms(event) if present_motion else 0
		if (present_motion and pips.has(int(event.seq))
				and (await_face or _impact_drain_active or not late.is_empty() or hit_delay > 0 or event.kind == "hp_loss")):
			var pending := {"event": event, "pip": int(pips[int(event.seq)]), "hit_delay": hit_delay,
				"shield": attached_shield, "arrival_deadline": Time.get_ticks_msec() + PUBLIC_EFFECT_MAX_WAIT_MS if await_face else -1}
			if hit_delay > 0 and BattleCues.is_direct_lightning(event) and _lightning_started_us.has(int(event.target)):
				var seat := int(event.target)
				pending.due_us = int(_lightning_started_us[seat]) + 1000 * hit_delay
				pending.erase("arrival_deadline")
				_lightning_started_us.erase(seat)
				source_timed_hit_started.emit(int(event.seq), seat)
			late.append(pending)
			continue
		if event.kind == "link_changed" and present_motion and _chain_pending.has(int(event.seq)):
			late.append({"event": event, "chain_ink": true,
				"arrival_deadline": Time.get_ticks_msec() + PUBLIC_EFFECT_MAX_WAIT_MS if await_face else -1})
			continue
		if event.kind == "link_changed" and not replay_paused and not _help.visible:
			var target := int(event.target)
			var public_state: Dictionary = _view.players[target]
			if public_state.alive:
				var native_intro := int(event.get("native_animation_spell_id", 0)) == 1599 \
					and bool(public_state.get("linked", false)) \
					and int(public_state.get("pc_tingwei_link_source", -1)) == actor \
					and _tempest_fx.sync_tingwei_chain(target, true, actor, true)
				if not native_intro:
					_layout_seats[target].play_link_feedback(bool(event.linked))
		if event.kind == "judge" and event.get("effect") == "shandian" and event.effective:
			if not replay_paused and not _help.visible and actor >= 0 and actor < _seat_total:
				# PlayerView.lua 956–967 / 10546–10547: effect on the judged portrait.
				_play_card_effect(_lightning_nodes, load("res://assets/local/original_pc/lightning/lightning_hit.tscn"),
					"SourceLightning", actor)
				_lightning_started_us[actor] = Time.get_ticks_usec()
		# Damage may legally carry no source, but still has a real victim.
		if pips.has(int(event.seq)):
			_play_public_impact(event, int(pips[int(event.seq)]), replay_paused, attached_shield)
			continue
		if actor < 0 or actor >= _seat_total:
			continue
		if event.get("card") == "sha" and (event.kind == "use"
				or (event.kind == "respond" and not replay_paused and not _help.visible
					and (event.has("nature") or _physical_sha_reply(event)))):
			_play_card_effect(_sha_nodes, SHA, "SourceSha", actor)
			source_sha_played.emit(int(event.seq), actor)
		elif event.kind == "use" and event.get("card") == "jiu":
			if not replay_paused and not _help.visible:
				_play_card_effect(_wine_nodes, load(WINE), "SourceWine", actor)
				source_wine_played.emit(int(event.seq), actor)
		elif event.kind == "respond" and event.get("card") == "shan":
			# A successful Bagua response has a visual-only face, not material.
			if replay_paused and event.get("virtual", false) and not event.has("shown"):
				continue
			_play_card_effect(_shan_nodes, SHAN, "SourceShan", actor)
			source_shan_played.emit(int(event.seq), actor)
	if late.is_empty():
		return
	_waiting_impacts.append_array(late)
	if not _impact_drain_active:
		_impact_drain_active = true
		# The audio consumer reads the entire queue in this publication. Even
		# with no card flight the same hit must not play twice.
		_release_public_impacts.call_deferred(_impact_generation, int(_view.get("viewer", 0)))


func _can_show_public_impacts() -> bool:
	return (is_inside_tree() and not _view.is_empty() and not _played_obscured() and not _help.visible
		and not _view.fast and (_view.winner.is_empty() or _result_waiting)
		and (not _view.replay or _view.playing) and Prefs.live().motion == "full")


func _stage_death_paints(view: Dictionary, older_players: Array, tail: int) -> void:
	# Army uses a role stamp, not the special zhenwang CSB. Hold its paint
	# only when a real visual HP loss precedes death in the live sequence.
	if (tail < 0 or not Army.MODES.has(view.mode_id) or view.fast or _played_obscured()
			or _help.visible or Prefs.live().motion != "full"):
		_clear_death_paints()
		return
	for seat: int in _death_paints.keys():
		if (seat >= view.players.size() or seat >= older_players.size() or view.players[seat].alive
				or view.players[seat].hero != older_players[seat].hero):
			_release_death_paint(seat)
	var damaged := {}
	for row: Dictionary in _waiting_impacts:
		var prior: Dictionary = row.event
		if prior.kind in ["damage", "hp_loss"] and BattleCues.hp_lost(prior) > 0:
			damaged[BattleCues.hp_recipient(prior)] = true
	for event: Dictionary in view.events:
		if int(event.seq) <= tail:
			continue
		if event.kind in ["damage", "hp_loss"] and BattleCues.hp_lost(event) > 0:
			damaged[BattleCues.hp_recipient(event)] = true
		elif event.kind == "death":
			var seat := int(event.actor)
			if (seat < 0 or seat >= mini(_seat_total, mini(view.players.size(), older_players.size()))
					or not damaged.has(seat) or not older_players[seat].alive
					or view.players[seat].alive or view.players[seat].hero != older_players[seat].hero):
				continue
			_death_paints[seat] = int(event.seq)
			_layout_seats[seat].paper.defer_death_paint(true)


func _release_death_paint(seat: int) -> void:
	_death_paints.erase(seat)
	var panel := _layout_seats[seat]
	panel.paper.defer_death_paint(false)
	if _chain_held_seats.has(seat) and seat < _view.get("players", []).size() and not _view.players[seat].alive:
		_chain_held_seats.erase(seat)
		panel.hold_chain_ink(null)
		panel.display_chain_ink(false)


func _clear_death_paints() -> void:
	for seat: int in _death_paints.keys():
		_release_death_paint(seat)


func _stage_damage_health(view: Dictionary, older_players: Array, tail: int) -> void:
	if not _can_show_public_impacts() or tail < 0:
		_clear_damage_health()
		return
	var additions := {}
	for pending: Dictionary in _damage_hp_pending.values():
		additions[int(pending.seat)] = []
	for event: Dictionary in view.events:
		if int(event.seq) <= tail:
			continue
		var delta := _queued_hp_delta(event)
		if delta == 0:
			continue
		var seat := BattleCues.hp_recipient(event)
		if seat < 0 or seat >= older_players.size() or seat >= view.players.size():
			continue
		if not additions.has(seat):
			additions[seat] = []
		additions[seat].append({"seq": int(event.seq), "delta": delta})
	for seat: int in additions:
		var next: Dictionary = view.players[seat]
		var older: Dictionary = older_players[seat]
		var change := 0
		for row: Dictionary in additions[seat]:
			change += int(row.delta)
		# Only paint intermediate HP when the public deltas explain it exactly.
		# A queued lethal hit keeps its original strip until that impact.
		# The next reply can republish an already-dead seat while its
		# impact is still in flight (e.g. the next Nanman recipient).
		var same_portrait: bool = (next.alive and older.alive) or _death_paints.has(seat)
		if (same_portrait and next.hero == older.hero
				and int(next.max_hp) == int(older.max_hp) and int(next.hp) - int(older.hp) == change):
			for row: Dictionary in additions[seat]:
				_damage_hp_pending[int(row.seq)] = {"seat": seat, "delta": int(row.delta)}
		else:
			for seq: int in _damage_hp_pending.keys():
				if int(_damage_hp_pending[seq].seat) == seat:
					_damage_hp_pending.erase(seq)
	# apply_view redraws the authoritative snapshot for all seats. Restore
	# only the unpresented HP difference, not the prior rule or target state.
	for seat: int in additions:
		_draw_damage_health(seat)


func _draw_damage_health(seat: int) -> void:
	if seat < 0 or seat >= _seat_total or seat >= _view.players.size():
		return
	var p: Dictionary = _view.players[seat]
	if (not p.alive and not _death_paints.has(seat)) or not _layout_seats[seat].paper.visible:
		return
	var hp := _painted_hp(seat)
	_layout_seats[seat].paper.display_health(hp, int(p.max_hp))
	_present_rescue_paint(seat, hp, _can_show_public_impacts())


func _painted_hp(seat: int) -> int:
	var p: Dictionary = _view.players[seat]
	var hp := int(p.hp)
	for row: Dictionary in _damage_hp_pending.values():
		if int(row.seat) == seat:
			hp -= int(row.delta)
	return mini(hp, int(p.max_hp))


func _present_rescue_paint(seat: int, hp: int, animate: bool) -> void:
	# The real decision stays live. A rescue that was already visible stays
	# until healing reaches the portrait, but a resolved batch must not flash
	# a new, stale mask between the queued hit and heal.
	var p: Dictionary = _view.players[seat]
	var panel := _layout_seats[seat]
	panel.show_rescue(p.alive and hp <= 0 and (int(p.hp) <= 0 or panel.rescue_mark.visible), animate)


static func _queued_hp_delta(event: Dictionary) -> int:
	if event.kind == "heal":
		return maxi(0, int(event.amount))
	if event.kind == "hp_loss" or BattleCues.card_hp_cue_ms(event) > 0:
		return -BattleCues.hp_lost(event)
	return 0


func _clear_damage_health() -> void:
	var pending := _damage_hp_pending.values()
	_damage_hp_pending.clear()
	for row: Dictionary in pending:
		_draw_damage_health(int(row.seat))


static func _shield_hit_links(events: Array[Dictionary]) -> Dictionary:
	# Shi.absorb publishes the armor decrement before its actual damage.
	# Independent skill payments have a skill key and are never hit cues.
	var spending := {}
	var links := {}
	for event: Dictionary in events:
		if event.kind == "shield_change" and int(event.amount) < 0 and String(event.get("skill", "")).is_empty():
			spending[int(event.target)] = event
		elif BattleCues.absorbed_shield(event) > 0:
			var target := int(event.target)
			var change: Dictionary = spending.get(target, {})
			if not change.is_empty() and -int(change.amount) == BattleCues.absorbed_shield(event):
				links[int(event.seq)] = change
				spending.erase(target)
	return links


func _stage_shields(view: Dictionary, older: Array, tail: int) -> void:
	var animate := _can_show_public_impacts()
	if not animate or tail < 0:
		_shield_pending.clear()
	else:
		var deltas := {}
		for event: Dictionary in view.events:
			if int(event.seq) <= tail or event.kind != "shield_change":
				continue
			var target := int(event.target)
			if target < 0 or target >= _seat_total or target >= older.size():
				continue
			_shield_pending[int(event.seq)] = event
			deltas[target] = int(deltas.get(target, 0)) + int(event.amount)
		for seq: int in _shield_pending.keys():
			var seat := int(_shield_pending[seq].target)
			if (seat >= older.size() or seat >= view.players.size() or older[seat].hero != view.players[seat].hero
					or int(view.players[seat].get("shield", 0)) - int(older[seat].get("shield", 0)) != int(deltas.get(seat, 0))):
				_shield_pending.erase(seq)
	_sync_shield_paint(animate)


func _sync_shield_paint(animate: bool) -> void:
	var pending := {}
	for change: Dictionary in _shield_pending.values():
		var seat := int(change.target)
		pending[seat] = int(pending.get(seat, 0)) + int(change.amount)
	for seat in mini(_seat_total, _view.get("players", []).size()):
		var p: Dictionary = _view.players[seat]
		var visible_shield := int(p.get("shield", 0)) - int(pending.get(seat, 0)) if p.alive or _death_paints.has(seat) else 0
		_layout_seats[seat].paper.display_shield(visible_shield, animate)


func _apply_shield_receipt(event: Dictionary) -> void:
	if event.is_empty() or not _shield_pending.erase(int(event.seq)):
		return
	var seat := int(event.target)
	_layout_seats[seat].paper.display_shield(int(event.shield), true, true)
	source_shield_changed.emit(int(event.seq), seat, int(event.shield))


func _stage_chain_ink(view: Dictionary, older: Array, tail: int) -> void:
	if tail < 0 or view.fast or _played_obscured() or _help.visible or Prefs.live().motion != "full":
		_clear_chain_holds(false)
		return
	var players: Array = view.players
	var limit := mini(_layout_seats.size(), mini(older.size(), players.size()))
	var pending_seats := {}
	for change: Dictionary in _chain_pending.values():
		pending_seats[int(change.target)] = true
	for event: Dictionary in view.events:
		if int(event.seq) <= tail or event.kind != "link_changed":
			continue
		var seat := int(event.target)
		if seat >= 0 and seat < limit and (pending_seats.has(seat) \
				or (not event.linked and event.get("reason") == "damage")):
			# Ordinary card toggles already have their own notification path.
			# Only hold damage unlinks and changes that must follow them.
			_chain_pending[int(event.seq)] = event
			pending_seats[seat] = true
	var earliest := {}
	var latest := {}
	var nonstandard := {}
	for event: Dictionary in _chain_pending.values():
		var seat := int(event.target)
		if seat >= limit or not players[seat].alive or older[seat].hero != players[seat].hero 				or int(event.get("native_animation_spell_id", 0)) > 0 				or int(older[seat].get("pc_tingwei_link_source", -1)) >= 0 				or int(players[seat].get("pc_tingwei_link_source", -1)) >= 0:
			nonstandard[seat] = true
			continue
		if not earliest.has(seat):
			earliest[seat] = not bool(event.linked)
		latest[seat] = bool(event.linked)
	for seq: int in _chain_pending.keys():
		var seat := int(_chain_pending[seq].target)
		if nonstandard.has(seat) or bool(latest[seat]) != bool(players[seat].get("linked", false)):
			earliest.erase(seat)
			_chain_pending.erase(seq)
	# The rule clears a dead seat without a separate link event; do not
	# remove the chain from a portrait whose death is still held for impact.
	for seat: int in _death_paints:
		if (seat < limit and not players[seat].alive and older[seat].hero == players[seat].hero
				and int(older[seat].get("pc_tingwei_link_source", -1)) < 0
				and bool(_chain_held_seats.get(seat, older[seat].get("linked", false)))):
			earliest[seat] = true
	for seat: int in _chain_held_seats.keys():
		if not earliest.has(seat):
			_layout_seats[seat].hold_chain_ink(null)
			_chain_held_seats.erase(seat)
	for seat: int in earliest:
		_chain_held_seats[seat] = earliest[seat]
		_layout_seats[seat].hold_chain_ink(earliest[seat])


func _clear_chain_holds(snap: bool) -> void:
	_chain_pending.clear()
	var players: Array = _view.get("players", [])
	for seat: int in _chain_held_seats:
		var panel := _layout_seats[seat]
		panel.hold_chain_ink(null)
		if snap and seat < players.size():
			panel.display_chain_ink(players[seat].alive and players[seat].get("linked", false))
			panel.stop_link_feedback()
	_chain_held_seats.clear()


func _apply_chain_ink(event: Dictionary) -> void:
	if not _chain_pending.erase(int(event.seq)):
		return
	var seat := int(event.target)
	var linked := bool(event.linked)
	var panel := _layout_seats[seat]
	if _chain_pending.values().any(func(other: Dictionary) -> bool: return int(other.target) == seat):
		_chain_held_seats[seat] = linked
		panel.hold_chain_ink(linked)
	else:
		_chain_held_seats.erase(seat)
		panel.hold_chain_ink(null)
	panel.display_chain_ink(linked, true)
	source_link_played.emit(int(event.seq), seat, linked)


func _cancel_public_impacts() -> void:
	_impact_generation += 1
	_waiting_impacts.clear()
	_depleted_paint_frame.clear()
	_lightning_started_us.clear()
	_impact_drain_active = false
	_clear_damage_health()
	_clear_death_paints()
	_shield_pending.clear()
	_sync_shield_paint(false)
	_clear_chain_holds(true)


func _release_public_impacts(generation: int, viewer: int) -> void:
	while generation == _impact_generation and not _waiting_impacts.is_empty():
		if not _can_show_public_impacts() or viewer != int(_view.get("viewer", 0)):
			_cancel_public_impacts()
			return
		var row: Dictionary = _waiting_impacts.front()
		var event: Dictionary = row.event
		if (Time.get_ticks_msec() < int(row.get("arrival_deadline", -1))
				and _played.public_arrival_pending(int(event.seq))):
			await get_tree().process_frame
			continue
		if event.kind == "heal" and _depleted_paint_frame.get(BattleCues.hp_recipient(event), -1) == Engine.get_process_frames():
			# Fast inputs may queue both impacts in the same tick. Keep at
			# least one displayed frame of the hit, without a new timer.
			await get_tree().process_frame
			continue
		if row.get("paint_death", false):
			# Let the hit and pip change reach a rendered frame first.
			await get_tree().process_frame
			if not is_inside_tree() or generation != _impact_generation:
				return
			await get_tree().process_frame
			if generation != _impact_generation:
				return
			var seat := int(event.actor)
			if not _can_show_public_impacts() or viewer != int(_view.get("viewer", 0)):
				_cancel_public_impacts()
				return
			if _death_paints.get(seat, -1) == int(event.seq):
				_release_death_paint(seat)
				ordered_death.emit(event)
		elif row.get("chain_ink", false):
			_apply_chain_ink(event)
		elif event.kind == "shield_change":
			_apply_shield_receipt(event)
		elif row.get("defense_equip", false):
			_offer_equip_triggers([event])
			ordered_defense_equip.emit(event)
		elif int(row.get("hit_delay", 0)) > 0:
			var due := int(row.get("due_us", -1))
			if due < 0:
				_start_timed_card_hit(event)
				# Offline receipts may batch multiple recipients. Run the next
				# visual lead only after this seat's HP and ordinary hurt cue.
				# The rules and the running portrait clips need not wait.
				due = Time.get_ticks_usec() + 1000 * int(row.hit_delay)
				source_timed_hit_started.emit(int(event.seq), int(event.target))
			while is_inside_tree() and generation == _impact_generation and Time.get_ticks_usec() < due:
				await get_tree().process_frame
			if generation != _impact_generation:
				return
			if not _can_show_public_impacts() or viewer != int(_view.get("viewer", 0)):
				_cancel_public_impacts()
				return
			_finish_card_hit(event, int(row.pip), row.get("shield", {}))
			ordered_card_damage.emit(event)
		else:
			_play_public_impact(event, int(row.pip), false, row.get("shield", {}))
			if event.kind in ["damage", "hp_loss"]:
				ordered_card_damage.emit(event)
		if generation != _impact_generation:
			return
		_waiting_impacts.pop_front()
	if generation == _impact_generation:
		_impact_drain_active = false


func deferred_card_cue_sequences() -> Dictionary:
	var deferred := {}
	for row: Dictionary in _waiting_impacts:
		if row.event.kind in ["damage", "hp_loss", "death"] or row.get("defense_equip", false):
			deferred[int(row.event.seq)] = true
	return deferred


func _play_public_impact(event: Dictionary, pip: int, replay_paused: bool, shield := {}) -> void:
	if replay_paused or _help.visible:
		return
	var recipient := BattleCues.hp_recipient(event)
	if event.kind == "heal":
		_depleted_paint_frame.erase(recipient)
		_damage_hp_pending.erase(int(event.seq))
		_draw_damage_health(recipient)
		if event.get("card") != "jiu":
			_play_card_effect(_heal_nodes, RECOVER, "SourceRecover", recipient)
		_layout_seats[recipient].play_heal_feedback(pip, int(event.amount))
		source_heal_played.emit(int(event.seq), recipient, pip)
		return
	if event.kind == "hp_loss":
		if not _life_break_nodes.has(recipient):
			var effect := LifeBreak.new()
			effect.name = "SourceLifeBreak_%d" % recipient
			_sha_layer.add_child(effect)
			_life_break_nodes[recipient] = effect
		_place_card_effect(_life_break_nodes[recipient], recipient)
		_life_break_nodes[recipient].play_once()
		_finish_health_loss_paint(event, recipient)
		_layout_seats[recipient].play_hp_loss_feedback(pip, BattleCues.hp_lost(event))
		source_hp_loss_played.emit(int(event.seq), recipient, pip)
		return
	if int(event.get("native_animation_spell_id", 0)) == 1598 \
			and _tempest_fx.play_yuli_hit(recipient, BattleCues.hp_lost(event)):
		_finish_card_hit(event, pip, shield)
	elif BattleCues.uses_damage_blast(event):
		_show_damage_blast(event, func() -> void:
			_start_card_hit_art(event)
			_finish_card_hit(event, pip, shield))
	else:
		_start_card_hit_art(event)
		_finish_card_hit(event, pip, shield)


func _start_timed_card_hit(event: Dictionary) -> void:
	if BattleCues.uses_damage_blast(event):
		# The retail line itself lasts 300 ms. GamePlaytime's HP/sound
		# countdown starts alongside the line, not after this callback.
		_show_damage_blast(event, func() -> void: _start_card_hit_art(event))
	else:
		_start_card_hit_art(event)


func _start_card_hit_art(event: Dictionary) -> void:
	if event.get("card") in BattleCues.GROUP_DAMAGE:
		_start_group_hit(event)
		return
	if BattleCues.is_direct_lightning(event):
		# Judge result owns the original flash and thunder clap, not a
		# duplicate elemental clip or another sound on HP consumption.
		return
	var recipient := int(event.target)
	match event.get("nature", ""):
		"fire", "thunder":
			if event.get("card") == "sha":
				_start_sha_hit(event)
			elif event.nature == "fire":
				_play_card_effect(_fire_nodes, load(FIRE_HIT), "SourceFireHit", recipient)
			else:
				_play_card_effect(_thunder_nodes, load("res://assets/local/original_pc/chain/thunder_hit.tscn"),
					"SourceThunderHit", recipient)
		_:
			_play_card_effect(_hit_nodes, STRIKE, "SourceStrike", recipient)


func _start_group_hit(event: Dictionary) -> void:
	var recipient := int(event.target)
	var hit := GroupTrickHit.new()
	hit.name = "SourceGroupHit_%d_%d" % [recipient, int(event.seq)]
	var origins := _seat_origins()
	if origins.has(recipient) and hit.start(String(event.card), int(event.seq)):
		_sha_layer.add_child(hit)
		hit.position = origins[recipient]
		hit.scale = Vector2.ONE * _ray_scale()
	else:
		hit.free()
		_play_card_effect(_hit_nodes, STRIKE, "SourceStrike", recipient)


func _finish_health_loss_paint(event: Dictionary, recipient: int) -> void:
	_damage_hp_pending.erase(int(event.seq))
	_draw_damage_health(recipient)
	if _painted_hp(recipient) <= 0:
		_depleted_paint_frame[recipient] = Engine.get_process_frames()


func _finish_card_hit(event: Dictionary, pip: int, shield := {}) -> void:
	var recipient := int(event.target)
	_apply_shield_receipt(shield)
	if BattleCues.hp_lost(event) > 0:
		_finish_health_loss_paint(event, recipient)
		_layout_seats[recipient].play_hit_feedback(pip, BattleCues.hp_lost(event))
		source_hit_played.emit(int(event.seq), recipient, pip)


func _offer_huanshi_declaration(event: Dictionary) -> void:
	var caster := int(event.get("actor", -1))
	var seq := int(event.get("seq", -1))
	if caster < 0 or caster >= _seat_total or caster >= _view.players.size() or seq <= _huanshi_declaration_seq:
		return
	var player: Dictionary = _view.players[caster]
	if player.hero != SkillFaces.ZHUJI or not player.alive or player.get("pc_huanshi_mission") != 1:
		return
	_huanshi_declaration_seq = seq
	var seat: SourceSeat = _layout_seats[caster]
	seat.play_huanshi_skin_switch(seq)
	# GameAnimEffect L375–377 mounts its ordinary (no cultivation/rating) spell
	# declaration at the world-space face centre, not inside the cropped skin.
	var centre := seat.get_global_transform_with_canvas() * seat.native_frame_rect().get_center()
	var fx := PortraitDeclaration.new()
	fx.name = "HuanshiDeclaration_%d" % caster
	fx.spell_id = 1571
	fx.position = get_global_transform_with_canvas().affine_inverse() * centre
	fx.z_index = 2
	add_child(fx)


func _offer_tempest_cinematic(event: Dictionary) -> void:
	match int(event.get("native_animation_spell_id", 0)):
		1598:
			if event.kind == "damage_prevented":
				_tempest_fx.play_yuli_prevent(int(event.target))
		1600:
			if event.kind == "skill":
				_tempest_fx.play_jimie(int(event.actor), [int(event.target)])


func _show_damage_blast(event: Dictionary, impact: Callable) -> void:
	var actor := int(event.actor)
	var recipient := int(event.target)
	var origins := _seat_origins()
	if not origins.has(actor) or not origins.has(recipient):
		impact.call()
		return
	if not _wine_hits.has(recipient):
		var cue: Node2D = load(WINE_HIT).new()
		cue.name = "SourceWineHit_%d" % recipient
		_sha_layer.add_child(cue)
		_wine_hits[recipient] = cue
	_wine_hits[recipient].play(actor, origins[actor], origins[recipient], _ray_scale(), int(event.amount), impact)


# GameAnimLogic.onMsgUseCard:266–281 plays the source glyph before the
# useMode check for attack motion. A physical reply needn't have an element.
static func _physical_sha_reply(event: Dictionary) -> bool:
	var shown: Dictionary = event.get("shown", {})
	return not event.get("virtual", false) and shown.get("type") == "sha" and int(shown.get("id", -1)) >= 0


func _start_sha_hit(event: Dictionary) -> void:
	var recipient := int(event.target)
	var nature: String = event.get("nature", "")
	if nature in ["fire", "thunder"]:
		var is_fire := nature == "fire"
		# GameAnimEffect 1370–1417: ordinary unranked Fire/Thunder hits.
		var path := "res://assets/local/original_pc/elemental_sha/%s_hit.tscn" % nature
		_play_card_effect(_fire_sha_nodes if is_fire else _thunder_sha_nodes, load(path),
			"SourceFireShaHit" if is_fire else "SourceThunderShaHit", recipient)
	else:
		_play_card_effect(_hit_nodes, STRIKE, "SourceStrike", recipient)


func _changed_pips(events: Array[Dictionary]) -> Dictionary[int, int]:
	var changes: Dictionary[int, int] = {}
	if _view.is_empty():
		return changes
	var hp := PackedInt32Array()
	for seat: Dictionary in _view.players:
		hp.append(int(seat.hp))
	# The published view is already post-batch. Walk public HP changes in
	# reverse so a following recovery can't move the flash to another pip.
	for i in range(events.size() - 1, -1, -1):
		var event := events[i]
		var victim := BattleCues.hp_recipient(event)
		if victim < 0 or victim >= hp.size() or victim >= _seat_total:
			continue
		if event.kind in ["damage", "hp_loss"]:
			var lost := BattleCues.hp_lost(event)
			if lost > 0 or BattleCues.absorbed_shield(event) > 0:
				changes[int(event.seq)] = hp[victim] if lost > 0 else -1
			hp[victim] += lost
		elif event.kind == "heal":
			hp[victim] -= int(event.amount)
			changes[int(event.seq)] = hp[victim]
	return changes


func _play_card_effect(pool: Dictionary, scene: PackedScene, prefix: String, seat: int) -> void:
	if not pool.has(seat):
		var effect := scene.instantiate() as Node2D
		effect.name = "%s_%d" % [prefix, seat]
		_sha_layer.add_child(effect)
		pool[seat] = effect
	_place_card_effect(pool[seat], seat)
	pool[seat].play_once()


func _group_motion() -> GroupTrick:
	if _group_trick == null:
		_group_trick = GroupTrick.new()
		_group_trick.name = "OriginalPCGroupTrick"
		_group_trick.started.connect(source_group_trick_played.emit)
		U.fit(_group_trick, _sha_layer)
		_sha_layer.move_child(_group_trick, 0)
	return _group_trick


func _show_snatch(event: Dictionary) -> void:
	var origins := _seat_origins()
	if not origins.has(int(event.actor)) or not origins.has(int(event.target)):
		return
	if _snatch_animation == null:
		_snatch_animation = load(SNATCH_EFFECT).new()
		_snatch_animation.name = "SourceSnatchAnimation"
		_sha_layer.add_child(_snatch_animation)
	_snatch_animation.offer(event, origins[int(event.actor)], origins[int(event.target)], _ray_scale())


func _offer_committed_attack_rays(events: Array[Dictionary]) -> void:
	if not events.any(BattleCues.has_ordinary_committed_ray):
		return
	if _attack_rays == null:
		_attack_rays = load(COMMITTED_ATTACK_RAYS).new()
		_attack_rays.name = "CommittedAttackRays"
		_sha_layer.add_child(_attack_rays)
		_sha_layer.move_child(_attack_rays, 0)
	_attack_rays.offer(events, _seat_origins(), _ray_scale())


func _show_target_rays(event: Dictionary) -> void:
	if _target_rays == null:
		_target_rays = load(TARGET_RAYS).new()
		_target_rays.name = "PeachGardenRays"
		_sha_layer.add_child(_target_rays)
		_sha_layer.move_child(_target_rays, 0)
	_target_rays.relayout(_seat_origins(), _ray_scale())
	_target_rays.offer(event)


func _play_counter(cue: Dictionary) -> void:
	var seat := int(cue.seat)
	if seat < 0 or seat >= _seat_total:
		return
	if not _counter_nodes.has(seat):
		var scene := load(COUNTER_FX) as PackedScene
		var next := scene.instantiate() as Node2D
		next.name = "Wuxie_%d" % seat
		_sha_layer.add_child(next)
		_counter_nodes[seat] = next
	var effect: Node2D = _counter_nodes[seat]
	_place_card_effect(effect, seat)
	var label := &"play" if int(cue.ordinal) % 2 == 1 else &"play2"
	effect.clip = label
	effect.play_once()
	source_counter_played.emit(int(cue.seq), seat, int(cue.ordinal), label)


func _place_card_effect(effect: Node2D, seat: int) -> void:
	var panel := _layout_seats[seat]
	effect.place_at(panel.position + SourceSeat.PC_PIVOT * panel.scale, size)


func _play_opening() -> void:
	var own: Dictionary = _view.players[_local_seat()]
	var style := InteractionClip.opening_style(Prefs.live().opening_effect,
		int(own.get("officiallevel", 0)), int(own.get("officialrank", 0)))
	_opening = InteractionClip.mount(self, "opening_%d" % style, "SourceOpening")
	if _opening == null:
		return
	_opening.z_index = OPENING_BATTLE_Z
	_opening.set_meta("opening_style", style)
	_place_opening()
	_opening.player.animation_finished.connect(func(_clip: StringName) -> void: _stop_opening(), CONNECT_ONE_SHOT)
	_opening.present(true, true)
	# GameStartAnim:47–63 removes its node on the authored End, not a tick
	# later at the sampled resource's end. Leave the shared scene unmodified.
	_opening.player.set_section(0.0, float(OPENING_END_TICKS[style - 1]) / 60.0)


func _place_opening() -> void:
	if _opening != null:
		_opening.position = size * 0.5
		_opening.scale = Vector2.ONE * maxf(0.01, minf(size.x / 1334.0, size.y / 750.0))


func _stop_opening() -> void:
	if _opening != null:
		_opening.present(false, false)
		_opening.queue_free()
		_opening = null


func _sync_rank_notice(view: Dictionary) -> void:
	var suppressed: bool = (_played_obscured() or _help.visible or _menu.visible or _autoplay
		or view.fast or view.replay or Prefs.live().motion != "full")
	if suppressed:
		_stop_rank_entries()
	if _seat_rank_handled:
		return
	var entries := SeatRank.entries(view)
	if entries.is_empty():
		return
	_seat_rank_handled = true
	if not suppressed:
		for i in _seat_total:
			var id: int = view.players[i].id
			if entries.has(id):
				_layout_seats[i].play_rank_entry(entries[id])


func _stop_rank_entries() -> void:
	for seat: SourceSeat in _layout_seats:
		seat.stop_rank_entry()


func _track_public_targets(events: Array[Dictionary], fast: bool) -> void:
	if fast or _settings_open or _round_open() or _pc_modal_open() or _help.visible or (_view.replay and not _view.playing):
		_clear_public_targets()
		_sync_seat_status_effects()
		return
	for event in events:
		if event.kind in ["use", "target_redirect"]:
			_red_sequence = int(event.seq)
			_red_targets.clear()
			_source_use_seat = -1
			var target := int(event.get("target", -1))
			for id in event.get("targets", [target]):
				if int(id) >= 0 and int(id) < _seat_total:
					_red_targets.append(int(id))
			if event.kind == "use":
				_red_material = int(event.get("shown", {}).get("id", -1))
				# GameAnimLogic sets SOURCE on the actor, then TARGET on the destination.
				# Only accepted public physical uses opt in; preview and skill-form notices do not.
				var actor := int(event.get("actor", -1))
				if actor >= 0 and actor < _seat_total and _red_material >= 0 \
						and not event.get("virtual", false) and not event.has("source_skill") \
						and not event.has("skill_form") and not event.has("provider"):
					_source_use_seat = actor
			if not _red_targets.is_empty() or _source_use_seat >= 0:
				_red_hold.start(61.0 / 60.0)
		elif event.kind == "match_end" or (event.kind == "phase" and event.get("phase") == "prepare"):
			_clear_public_targets()
	_sync_seat_status_effects()


func _clear_public_targets() -> void:
	_red_targets.clear()
	_source_use_seat = -1
	_red_material = -1
	_red_sequence = -1
	if _red_hold != null:
		_red_hold.stop()


func _offer_dynamic_skin_events(events: Array[Dictionary]) -> void:
	if _seat_total != 8 or _view.get("mode_id") != Army.EIGHT:
		return
	for event: Dictionary in events:
		var actor := int(event.get("actor", -1))
		if actor < 0 or actor >= _seat_total or not _view.players[actor].alive:
			continue
		var seat: SourceSeat = _layout_seats[actor]
		# GameAnimLogic:onMsgUseSpell, not an empty select, badge update or preview.
		if event.get("kind") == "skill" and int(event.get("native_spell_id", -1)) in DYNAMIC_SPECIAL_SPELLS:
			seat.play_dynamic_skin_special()
			continue
		# GameAnimLogic:269–282, committed useMode=1, not a card response or material.
		if _autoplay or event.get("kind") != "use" or StringName(event.get("card", "")) not in DYNAMIC_ATTACK_CARDS:
			continue
		# PlayerView:7124–7130: only our own base skin consults the preference.
		var preferences := Prefs.live()
		if seat.is_local_seat and not preferences.skin_attack_enabled(preferences.skin_for(_view.players[actor].hero)):
			continue
		for slot in _seat_total:
			if _seat_at_layout(slot) == actor:
				var unit := _ray_scale()
				seat.play_dynamic_skin_attack(_skin_attack_world, DYNAMIC_ATTACK_EIGHT[slot] * unit, unit)
				break


func _shake_for_dynamic_skin() -> void:
	if is_inside_tree() and Prefs.live().skin_attack_shake and _mark_motion_allowed() and not _help.visible:
		_skin_screen_shake.play(self, _ray_scale())


func _sync_dynamic_skin_shake() -> void:
	if not Prefs.live().skin_attack_shake:
		_skin_screen_shake.stop()


func _exit_tree() -> void:
	_skin_screen_shake.stop()


func _offer_equip_landings(events: Array[Dictionary]) -> void:
	for event in events:
		if event.kind != "equip":
			continue
		var actor := int(event.get("actor", -1))
		if actor >= 0 and actor < _layout_seats.size():
			_layout_seats[actor].equipment.play_landing(String(event.get("card", "")))


func _clear_equip_landings() -> void:
	for seat: SourceSeat in _layout_seats:
		seat.equipment.stop_landings()


func _offer_equip_triggers(events: Array[Dictionary], deferred := {}) -> void:
	for e in events:
		if deferred.has(int(e.seq)):
			continue
		var key := EquipTrigger.visual_key(e, _view, _seat_total, Prefs.live().motion)
		if key.is_empty():
			continue
		var cue := EquipTrigger.cue(key)
		if cue == null:
			continue
		if _equip_trigger_fx == null:
			_equip_trigger_fx = Node2D.new()
			_equip_trigger_fx.name = "EquipTriggerFX"
			_equip_trigger_fx.z_index = 2
			add_child(_equip_trigger_fx)
		cue.name = "EquipTrigger_%s_%d" % [key, int(e.seq)]
		cue.position = _seat_origins()[int(e.actor)]
		cue.scale = Vector2.ONE * _ray_scale()
		_equip_trigger_fx.add_child(cue)
		EquipTrigger.play_cue(cue)


func _clear_equip_triggers() -> void:
	if _equip_trigger_fx == null:
		return
	for cue in _equip_trigger_fx.get_children():
		_equip_trigger_fx.remove_child(cue)
		cue.queue_free()


func _stop_source_card_effects() -> void:
	for child: Node in _sha_layer.get_children() if is_instance_valid(_sha_layer) else []:
		if child is GroupTrickHit:
			child.hide()
			child.queue_free()
	_cancel_public_impacts()
	for seat: SourceSeat in _layout_seats:
		seat.stop_star_sweep()
	_clear_equip_landings()
	_clear_equip_triggers()
	for seat: SourceSeat in _layout_seats:
		seat.stop_powei_failure()
	if _draw_motion != null:
		_draw_motion.stop()
	_skin_screen_shake.stop()
	source_dynamic_skin_canceled.emit(-1)
	if _zhou_fx != null:
		_zhou_fx.stop()
	if _weiyan_fx != null: _weiyan_fx.stop()
	if _taishici_fx != null: _taishici_fx.stop()
	if _seat_spine != null: _seat_spine.stop()
	if _wuyi_card_fx != null: _wuyi_card_fx.stop()
	if _tempest_fx != null: _tempest_fx.stop()
	if _hao_tip != null: _hao_tip.hide()
	if _zhan_tip != null: _zhan_tip.hide()
	if _country_fierce != null:
		_country_fierce.cancel_intro()
	_stop_opening()
	_stop_rank_entries()
	if _country_marks != null:
		_country_marks.stop()
	if _view.get("fast", false) or _settings_open or _round_open() or _pc_modal_open():
		_clear_public_targets()
	if _wurong!=null:_wurong.stop()
	if _sima_cutin!=null:_sima_cutin.stop()
	if _group_trick != null:
		_group_trick.stop()
	if _target_rays != null:
		_target_rays.stop()
	if _attack_rays != null:
		_attack_rays.stop()
	if _snatch_animation != null:
		_snatch_animation.stop()
	for pool in [_sha_nodes, _shan_nodes, _wine_nodes, _hit_nodes, _life_break_nodes, _heal_nodes, _counter_nodes, _lightning_nodes, _fire_nodes,
			_thunder_nodes, _fire_sha_nodes, _thunder_sha_nodes]:
		for effect in pool.values():
			effect.stop_and_hide()
	for cue: Node2D in _wine_hits.values():
		cue.stop()
	for seat: SourceSeat in _layout_seats:
		seat.stop_hit_feedback()
		seat.stop_link_feedback()
		seat.stop_hao_end()
		seat.stop_dynamic_skin_attack()


func _show_hao_tip(bank: Vector2i) -> void:
	if _settings_open or _pc_modal_open() or _round_open() or _help.visible or _menu.visible: return
	if _hao_tip == null:
		_hao_tip = WeiYanHud.Tip.new()
		add_child(_hao_tip)
	_hao_tip.open_at(bank, get_local_mouse_position(), size)


func set_settings_open(open: bool) -> void:
	if open:
		if _dingyi_tip != null: _dingyi_tip.hide()
		if _face_actions!=null:_face_actions.dismiss()
		if _card_library != null: _card_library.dismiss()
		if _dao.active(): _cancel_dao()
		_close_popups()
	super.set_settings_open(open)
	if open:
		_pc_phase.reset_motion()
		_stop_source_card_effects()
		_played.suspend_motion()
	elif not _view.is_empty() and not _pc_modal_open():
		_played.resume_view(_view, Prefs.live().motion)
	_sync_seat_status_effects()
	_sync_harvest()
	_sync_zone_picker()
	_sync_collateral_tips()
	_refresh_delay_motion()
	_sync_country_fierce()
	_queue_actions()


func _open_history(opener: Control) -> void:
	_open_pc_record(opener)


func _open_pc_record(opener: Control) -> void:
	if _view.is_empty() or _settings_open or _pc_result_open():
		return
	_board_deck.hide()
	var entries: Array[Dictionary] = []
	for i in _seat_total:
		var card_art: TextureRect = _layout_seats[i]._portrait
		var hero := String(_view.players[i].hero)
		entries.append({"name": _name(i), "hero": hero, "art": card_art.texture,
			"stock": SourceSeat.PC_PORTRAITS.get(hero)})
	_board_history.retail_army = _view.get("mode_id") == Army.EIGHT
	_board_history.select_roster(entries)
	_board_history.arrange(size, _screen_unit())
	_history_tail = -1
	super._open_pc_record(opener)


func _event_text(event: Dictionary) -> String:
	return "进入鏖战阶段" if event.kind == "gz_fierce" else super._event_text(event)


func _refilter_history() -> void:
	_history_tail = -1
	_refresh_history()


func _refresh_history() -> void:
	var events: Array = _view.events
	var tail := -2 if events.is_empty() else int(events.back().seq)
	if _history_tail == tail:
		return
	var offset := _board_history.begin_update(_history_tail == -1)
	_history_tail = tail
	_append_public_history(_board_history.seat, Color.WHITE if _board_history.native_layout else BoardArt.INK)
	_board_history.finish_update(offset)


func _open_deck(opener: Control) -> void:
	if _view.is_empty() or _settings_open or _pc_result_open():
		return
	_close_popups()
	_deck_opener = opener
	if opener == _deck_entry:
		menu_sound_requested.emit("pc_deck_tiny") # TableInfo:1819
	var mode := String(_view.get("mode_id", ""))
	var ruleset: String = (_view.get("country_ruleset", Country.CLASSIC) if _country
		else _view.get("military_ruleset", _view.get("pc_identity_ruleset", C.RULESET)))
	if mode == C.Events.YUANSHOU_MODE:
		ruleset = _view.get("variant_ruleset", C.RULESET)
	_board_deck.open(int(_view.deck_count), int(_view.discard_count), size, _screen_unit(), ruleset, mode)


func _handle_deck_dismiss(explicit_button: bool) -> void:
	if explicit_button:
		menu_sound_requested.emit("pc_deck_tiny")
	_dismiss_deck()


func _dismiss_deck() -> void:
	_board_deck.hide()
	if is_instance_valid(_deck_opener) and _deck_opener.is_visible_in_tree():
		_deck_opener.grab_focus()
	_deck_opener = null


func _close_popups() -> void:
	super._close_popups()
	_board_deck.hide()


func _pc_modal_open() -> bool:
	return _tanfeng_branches_open() or _zhenwei_open() or _weipo_open() or _sun_modal_open() or _counsel_open() or _xiaoqiao_open() or _dao_modal_open() or (_magic_basic != null and _magic_basic.visible) or (_card_library != null and _card_library.visible) or _fanjian_open() or (_yan_picker != null and _yan_picker.visible) or (_face_actions!=null and _face_actions.visible) or (_gift_help != null and _gift_help.visible) or _board_deck.visible or super._pc_modal_open()


func _tanfeng_branches_open() -> bool:
	return _tanfeng_branches != null and _tanfeng_branches.visible


func _sync_tanfeng_branches(d: Dictionary) -> void:
	var spec: Dictionary = d.get("pc_tanfeng_branches", {})
	var covered := _settings_open or _round_open() or _deck.visible or _menu.visible or _help.visible or _history_panel.visible
	if spec.is_empty() or covered:
		if _tanfeng_branches != null: _tanfeng_branches.dismiss()
		return
	var title := LocalResources.get_local(TanFengDraft.TITLE) as Texture2D
	if title == null: return
	if _tanfeng_branches == null:
		_tanfeng_branches = DaoStringPicker.new()
		_tanfeng_branches.z_index = 32
		add_child(_tanfeng_branches)
		_tanfeng_branches.name = "PCTanFengBranches"
		_tanfeng_branches.submitted.connect(_submit_tanfeng_branches)
		_tanfeng_branches.visibility_changed.connect(func() -> void: _sync_pc_menu_input.call_deferred())
	var cancel_id := ""
	for op: Dictionary in d.options:
		if op.action == "pass":
			cancel_id = String(op.id)
			break
	# UIDaoShuDlg L328–353 enables the empty confirm; TanFeng L249–252
	# treats its empty map as the same decline as the Cancel button.
	var receipts := {0: cancel_id} if not cancel_id.is_empty() else {}
	var rows: Array[Dictionary] = []
	var offered := 0
	for option: Dictionary in spec.options:
		var bit := int(option.id)
		offered |= bit
		rows.append({"index": bit, "bit": bit, "caption": String(option.label)})
	for mask in [1, 2, 3]:
		if (mask & offered) == mask:
			receipts[mask] = "pc_tanfeng_branches:%d" % mask
	_tanfeng_branches.present_multi(title, TAN_FENG_SCROLL, TAN_FENG_SCROLL_ON, rows, receipts,
		String(spec.hint), cancel_id, TanFengDraft.stamp_for(d), _view.get("decision_clock", {}), "TanFeng")


func _submit_tanfeng_branches(id: String, request: int, revision: int) -> void:
	var d: Dictionary = _view.get("decision", {})
	if not d.has("pc_tanfeng_branches") or TanFengDraft.stamp_for(d) != Vector2i(request, revision): return
	_tanfeng_branches.dismiss()
	_send(id, request, revision)


func _open_tanfeng_zone(stamp: Vector2i) -> void:
	if _auto_input_clear() and not _autoplay and _tanfeng.stamp == stamp and _tanfeng.enter_zone(_view.decision):
		_refresh_interaction()


func _zhenwei_open() -> bool:
	return (_zhenwei_reveal != null and _zhenwei_reveal.visible) or (
		_zhenwei_effects != null and _zhenwei_effects.visible)


func _sync_zhenwei(d: Dictionary, manual: bool) -> void:
	var compare: Dictionary = _view.get("pc_zhenwei_show", {})
	var frame := int(compare.get("frame", -1))
	var uncovered := not _settings_open and not _round_open() and not _menu.visible and not _help.visible and not _history_panel.visible and not _deck.visible
	var live: bool = not _autoplay and not _view.get("replay", false) and not _view.get("fast", false) and String(_view.get("winner", "")).is_empty()
	var clock: Dictionary = _view.get("decision_clock", {})
	if _zhenwei_reveal != null and (not live or not uncovered or frame < 0 or frame != _zhenwei_seen):
		_zhenwei_reveal.dismiss()
	if frame >= 0 and frame != _zhenwei_seen:
		_zhenwei_seen = frame
		if live and uncovered and not _pc_modal_open() and (d.has("pc_zhenwei_effects") or d.is_empty() or d.get("kind") == "play"):
			var now := Time.get_ticks_msec()
			var deadline := int(clock.get("deadline_ms", -1))
			var dwell := ZHENWEI_REVEAL_MS if deadline < 0 else mini(ZHENWEI_REVEAL_MS, deadline - now - 900)
			if dwell > 0:
				if _zhenwei_reveal == null:
					_zhenwei_reveal = DaoMaterial.new()
					_zhenwei_reveal.read_only_comparison = true
					add_child(_zhenwei_reveal)
					_zhenwei_reveal.visibility_changed.connect(_zhenwei_overlay_changed)
				var title := LocalResources.get_local(ZhenWeiEffects.TITLE) as Texture2D
				_zhenwei_reveal.present_reveal(frame, compare.get("rows", []), title,
					{"deadline_ms": now + dwell, "duration_ms": dwell})
				_zhenwei_reveal_serial += 1
				get_tree().create_timer(dwell * 0.001).timeout.connect(_finish_zhenwei_reveal.bind(_zhenwei_reveal_serial))
	var selecting: bool = manual and d.has("pc_zhenwei_effects")
	if selecting and _zhenwei_effects == null:
		_zhenwei_effects = ZhenWeiEffects.new()
		add_child(_zhenwei_effects)
		_zhenwei_effects.submitted.connect(_submit_zhenwei_effects)
		_zhenwei_effects.visibility_changed.connect(_zhenwei_overlay_changed)
	if _zhenwei_effects != null:
		var needs_overlay := _zhenwei_effects.visible or not _pc_modal_open()
		_zhenwei_effects.present(d if selecting else {}, clock, uncovered and needs_overlay)


func _finish_zhenwei_reveal(serial: int) -> void:
	if serial != _zhenwei_reveal_serial or _zhenwei_reveal == null or not _zhenwei_reveal.visible:
		return
	_zhenwei_reveal.dismiss()
	_refresh_interaction()


func _submit_zhenwei_effects(id: String, stamp: Vector2i) -> void:
	var d: Dictionary = _view.get("decision", {})
	if not d.has("pc_zhenwei_effects") or stamp != Vector2i(int(d.request_id), int(d.revision)):
		return
	_send(id, stamp.x, stamp.y)


func _zhenwei_overlay_changed() -> void:
	_sync_pc_menu_input.call_deferred()

func _fanjian_open()->bool:
	return _fanjian!=null and _fanjian.visible


func _sync_fanjian_dialog(d: Dictionary, manual: bool) -> void:
	var guessing := manual and FanPicker.matches(d)
	var decl: Array[Dictionary] = []
	if manual: decl = _skill_input.declarations()
	if (guessing or not decl.is_empty()) and _fanjian == null:
		_fanjian = FanPicker.new()
		add_child(_fanjian)
		_fanjian.submitted.connect(_send_fanjian)
		_fanjian.declaration_canceled.connect(_back_from_mou_declaration)
	if _fanjian == null: return
	if decl.is_empty():
		_fanjian.present(d if guessing else {}, _view.get("decision_clock", {}))
	else:
		for face: Dictionary in _view.hand:
			if int(face.id) == _skill_input.card:
				_fanjian.present_declaration(d, decl, C.card_name(face.type, face.get("nature", "")))
				return
		_fanjian.present({}, {})


func _open_mou_declaration() -> void:
	if not _auto_input_clear() or _autoplay or not _skill_input.needs_declaration or _skill_input.selected().is_empty(): return
	_skill_input.declaring = true
	_refresh_interaction()


func _back_from_mou_declaration() -> void:
	if not _skill_input.declaring: return
	_skill_input.declaring = false
	_refresh_interaction()


func _send_fanjian(id:String,request:int,revision:int)->void:
	var decision:Dictionary=_view.get("decision",{})
	if not _fanjian_open() or request != int(decision.get("request_id", -1)) or revision != int(decision.get("revision", -1)): return
	if not FanPicker.matches(decision) and not _skill_input.declarations().any(func(op: Dictionary) -> bool: return String(op.id) == id): return
	_fanjian.present({},{})
	_send(id,request,revision)

func _on_card_library(pointer: Vector2, index: int) -> void:
	if _view.is_empty() or index < 0 or index >= _view.players.size() or _settings_open or _round_open() or _pc_modal_open(): return
	if not String(_view.winner).is_empty() or _deck.visible or _help.visible or _menu.visible or _history_panel.visible: return
	if _layout_seats[index]._targetable: return
	for overlay: Variant in [_cuifu_dress, _zone_picker, _harvest_panel, _avatar_choices, _supreme_draft, _deck_order, _sifeng_dialog]:
		if is_instance_valid(overlay) and overlay.is_visible_in_tree(): return
	var player: Dictionary = _view.players[index]
	if not player.get("dingyi_sources", []).is_empty():
		_show_dingyi_tip(index, player.dingyi_sources, get_global_transform_with_canvas().affine_inverse() * pointer)
		return # The original has priority over opening the card library.
	if CardLibrary.rows(player).is_empty(): return
	if _card_library == null:
		_card_library = CardLibrary.new()
		U.fit(_card_library, self)
		_card_library.dismissed.connect(_queue_actions)
	move_child(_card_library, -1)
	_card_library.show_player(index, player)


func _show_dingyi_tip(seat: int, sources: Array, pointer: Vector2) -> void:
	const FORMATS := ["摸牌阶段摸牌数+%d", "手牌上限+%d", "攻击范围+%d", "脱离濒死回复%d点体力"]
	var paragraphs: Array[Dictionary] = []
	for source: Dictionary in sources:
		var at := int(source.source)
		if at < 0 or at >= _view.players.size(): continue
		var effects := PackedStringArray()
		for i in FORMATS.size():
			var value := int(source.values[i])
			if value > 0: effects.append(FORMATS[i] % (value * 2 if i == 1 else value))
		if effects.is_empty(): continue
		var nick := String(_view.players[at].get("nickname", ""))
		paragraphs.append({"source": nick if not nick.is_empty() else _name(at), "effects": effects})
	if paragraphs.is_empty(): return
	if _dingyi_tip == null:
		_dingyi_tip = WeiYanHud.Tip.new()
		add_child(_dingyi_tip)
		_dingyi_tip.name = "SourceDingYiPropTip"
	_dingyi_tip_seat = seat
	_dingyi_tip_rows = sources.duplicate(true)
	_dingyi_tip.open_source_status(paragraphs, pointer, size)


func _on_portrait(held:bool,index:int)->void:
	if not held and _sun.active(): return
	if not held and _skill_input.mode == "forced_portrait" and _skill_input.key == "shi_dingpin":
		# ShiDingPin 79–86 gives the short reason only on an ineligible other portrait.
		if index > 0 and _auto_input_clear() and not _skill_input.can_target(index):
			_portrait_tip("失去牌不足")
		return
	# In a staged choice an ineligible short tap is not an inspect action.
	# Keep explicit hold-to-inspect; don't cover the draft with a portrait menu.
	if not held and (_xiaoqiao_is_peer_stage(_view.get("decision", {}))
			or not _book_trick.key.is_empty() or _skill_input.mode == "target_draft" or _view.get("decision", {}).has("pc_charge_amount")
			or _view.get("decision", {}).has("pc_zhongyong_choice")
			or (_skill_input.mode == "forced_portrait" and _skill_input.key in ["mou_luoshen", "jie5_zhongyong"])
			or (_skill_input.mode == "portrait" and _skill_input.key == "sp_beizhu")
			or (_skill_input.mode == "material_edit" and (_skill_input.key in ["mou_heyuan", "sp_qianxin_letter"] or _skill_input.edit.get("targets_after_material", false)))):
		return
	if _view.is_empty() or index<0 or index>=_view.players.size() or _settings_open or _round_open() or _pc_modal_open():return
	if _view.get("replay",false) or not str(_view.get("winner","")).is_empty() or _deck.visible or _help.visible or _menu.visible or _history_panel.visible:return
	for overlay:Variant in [_cuifu_dress,_zone_picker,_harvest_panel,_avatar_choices,_supreme_draft,_deck_order]:
		if is_instance_valid(overlay) and overlay.is_visible_in_tree():return
	if _face_actions==null:
		_face_actions=PortraitActions.new();add_child(_face_actions)
		_face_actions.tiny_button.connect(func()->void:menu_sound_requested.emit("pc_portrait_tiny"))
		_face_actions.tip_requested.connect(_portrait_tip)
		_face_actions.skin_requested.connect(_commit_portrait_skin)
	move_child(_face_actions,-1)
	var mode:=str(_view.get("mode_id",""))
	_face_actions.show_face(index,_layout_seats[index],_view.players[index],mode,held,_portrait_room_reference and mode=="pc_military_eight")

func _commit_portrait_skin(hero: String, id: String) -> void:
	if _view.is_empty() or _view.get("replay", false) or not str(_view.get("winner", "")).is_empty():
		return
	var own: Dictionary = _view.players[0]
	if not own.get("alive", false) or own.get("hero") != hero:
		return
	var prefs := Prefs.live()
	var previous: String = prefs.skin_for(hero)
	if id == previous: return
	var seat: Control = _layout_seats[0]
	var old_face: Texture2D = seat._portrait.texture
	var dynamic := Motion.can_present(hero, previous) or Motion.can_present(hero, id)
	prefs.choose_skin(hero, id)
	if prefs.skin_for(hero) != id: return
	# Use the verified interface click on accepted local changes. Neither PC
	# change-skin timeline declares a separate swoosh/audio event.
	menu_sound_requested.emit("pc_portrait_tiny")
	if not own.has("gz_revealed"):
		seat.play_manual_skin_switch(old_face, dynamic)


func _portrait_tip(value:String)->void:
	if _face_tip_fade!=null:_face_tip_fade.kill()
	if not is_instance_valid(_face_tip):
		_face_tip=PortraitActions.A.label(self,value,Vector2.ZERO,Vector2(480,54),28)
		_face_tip.name="PCPortraitTip";_face_tip.z_index=37
	_face_tip.text=value;_face_tip.position=(size-_face_tip.size)*0.5
	_face_tip.modulate.a=1;_face_tip.show()
	_face_tip_fade=create_tween();_face_tip_fade.tween_interval(1)
	_face_tip_fade.tween_property(_face_tip,"modulate:a",0,0.3);_face_tip_fade.tween_callback(_face_tip.hide)


func _sync_pc_menu_input() -> void:
	if _tanfeng_branches != null and not _view.is_empty():
		_sync_tanfeng_branches(_view.decision if not _autoplay and not _view.replay else {})
	if _counsel_key.y >= 0 and not _view.is_empty():
		_sync_counsel(_view.decision if not _autoplay and not _view.replay else {})
	_check_card_drag()
	if is_instance_valid(native_replay_controls):
		native_replay_controls.visible=not (_pc_modal_open() or _settings_open)
	super._sync_pc_menu_input()
	if _tanfeng_branches != null:
		_tanfeng_branches.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED if _tanfeng_branches_open() else Control.MOUSE_BEHAVIOR_INHERITED
		_tanfeng_branches.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED if _tanfeng_branches_open() else Control.FOCUS_BEHAVIOR_INHERITED
	if _counsel_picker != null:
		_counsel_picker.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED if _counsel_open() else Control.MOUSE_BEHAVIOR_INHERITED
		_counsel_picker.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED if _counsel_open() else Control.FOCUS_BEHAVIOR_INHERITED
	if _weipo_picker != null:
		_weipo_picker.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED if _weipo_open() else Control.MOUSE_BEHAVIOR_INHERITED
		_weipo_picker.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED if _weipo_open() else Control.FOCUS_BEHAVIOR_INHERITED
	if _zhenwei_effects != null:
		_zhenwei_effects.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED if _zhenwei_effects.visible else Control.MOUSE_BEHAVIOR_INHERITED
		_zhenwei_effects.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED if _zhenwei_effects.visible else Control.FOCUS_BEHAVIOR_INHERITED
	if _judge_panel != null:
		_judge_panel.suppress(_played_obscured(), Prefs.live().motion != "full")
	if _pc_modal_open() or _round_open() or _settings_open:
		_stop_source_card_effects()
		_played.suspend_motion()
	elif not _view.is_empty() and not _played_obscured():
		_played.resume_view(_view, Prefs.live().motion)
	_sync_seat_status_effects()
	_sync_harvest()
	_sync_zone_picker()
	_sync_collateral_tips()
	_refresh_delay_motion()
	_queue_actions()


func _schedule_auto() -> void:
	super._schedule_auto()
	_sync_trusteeship()


func _sync_trusteeship() -> void:
	if _trusteeship == null:
		return
	var covered := _settings_open or _pc_modal_open() or _round_open() or _help.visible or _history_panel.visible or _menu.visible
	_trusteeship.present(_autoplay, covered, Prefs.live().motion)


func _cancel_pc_trusteeship() -> void:
	if _autoplay and _trusteeship.is_visible_in_tree():
		_toggle_auto()
		_restore_pc_focus()
