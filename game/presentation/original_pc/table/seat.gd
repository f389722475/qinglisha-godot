extends "res://presentation/seat_appearance.gd"
## The original frame consumes the visible seat only. The existing hero
## script still owns static skin lookup and the single live portrait slot.

const Paper := preload("res://presentation/original_pc/player_panel.gd")
const Country := preload("res://content/country_catalog.gd")
const CourtFaces := preload("res://presentation/original_pc/table/attendant_faces.gd")
const FormRoster := preload("res://content/pc_hero_batch01.gd")
const Brands := preload("res://appearance/pc_seat_brands.gd")
const NativeFace := preload("res://appearance/pc_general_faces.gd")
const DressingPortrait := preload("res://appearance/pc_cuifu_portrait.gd")
const CountryFaces := preload("res://presentation/original_pc/country/country_faces.gd")
const Equipment := preload("res://presentation/original_pc/hud/equipment.gd")
const DivineMarkArea := preload("res://presentation/original_pc/hud/divine_mark_area.gd")
const AskTao := preload("res://presentation/original_pc/hit/dying_feedback.gd")
const HandArt := preload("res://presentation/original_pc/hand/hand_art.gd")
const ZhouArt := preload("res://presentation/original_pc/table/shi_zhouyu_forms.gd")
const WeiYanHud := preload("res://presentation/original_pc/table/shi_weiyan_hud.gd")
const SkillFaces := preload("res://appearance/pc_skill_portraits.gd")
const WeiYanSkin := preload("res://appearance/pc_weiyan_motion.gd")
const FormMotion := preload("res://appearance/pc_skill_spine_portrait.gd")
const WuyiFrame := preload("res://presentation/original_pc/table/wuyi_portrait_frame.gd")
const WuyiProgress := preload("res://presentation/original_pc/table/wuyi_progress_icon.gd")
const FujiPortraitWater := preload("res://presentation/original_pc/table/fuji_portrait_water.gd")
const SKILL_MOTION_SWITCH := WeiYanSkin.ROOT + "switch/transition.tscn"
const LimitGray := preload("res://presentation/original_pc/player_defeat.gdshader")
const PortraitSpellSign := preload("res://presentation/original_pc/table/portrait_spell_sign.gd")
const MissionFailureSpine := preload("res://presentation/original_pc/table/mission_failure_spine.gd")
const StaticSkinSweep := preload("res://presentation/original_pc/table/static_skin_sweep.gdshader")
const StaticSkinSwitch := preload("res://presentation/original_pc/table/static_skin_switch.gd")
const LOST_PIP := preload("res://presentation/original_pc/hit/lost_pip.tscn")
const GAINED_PIP := preload("res://presentation/original_pc/hit/recover_pip.tscn")
const PC_PIVOT := Vector2(96.5, 141.5)
const FaceGesture := preload("res://presentation/original_pc/table/face_gesture.gd")
signal portrait_requested(held:bool)
signal library_requested(pointer: Vector2)
signal hao_tip_requested(bank: Vector2i)
signal dynamic_skin_cue(cue: StringName)
signal dynamic_skin_shake
signal dynamic_skin_canceled
var face_hit := FaceGesture.new()
const InteractionClip := preload("res://presentation/original_pc/table/interaction_clip.gd")
const FLAMES := "res://assets/local/original_pc/seat_flames/seat_flames.tscn"
const SeatRank := preload("res://presentation/original_pc/table/seat_rank.gd")
const CHAIN_WIPE := 8.0 / 60.0
const PC_PORTRAITS := {
	"guanyu": preload("res://assets/local/original_pc/player/portrait_2.png"),
	"zhangfei": preload("res://assets/local/original_pc/player/portrait_3.png"),
	"zhaoyun": preload("res://assets/local/original_pc/live/zhaoyun.png"),
	"huangyueying": preload("res://assets/local/original_pc/live/huangyueying.png"),
	"ganning": preload("res://assets/local/original_pc/live/ganning.png"),
	"caocao": preload("res://assets/local/original_pc/live/caocao.png"),
}

@onready var paper: Paper = $PanelArt
@onready var _origin: Node2D = $PanelArt/FrameOrigin
@onready var _badge: Sprite2D = $PanelArt/FrameOrigin/Role
@onready var _highlight: Panel = $Highlight
@onready var _order: Label = $DuelOrder
@onready var _status: Label = $SeatStatus

# The empty-slot plate is independent of occupied seat feedback.
var _targetable := false
var _picked := false
var _active := false
var _flames: Node2D
var _turn_flame: AnimatedSprite2D
var _picked_flame: AnimatedSprite2D
var _flame_motion := false
var _target_swords: InteractionClip
enum DragTarget { NONE, UNAVAILABLE, ELIGIBLE, HIT }
var _drag_target := DragTarget.NONE
var _drag_unavailable: Sprite2D
var _sha_distance_blocked := false
var _sha_distance_mask: Sprite2D
var _use_red: InteractionClip
var _use_violet: InteractionClip
var _target_cues_allowed := true
var _red_active := false
var _skill_aim := false
var _skill_eligible := false
var _skill_single := false
var _red_sequence := -1
var _source_sequence := -1
var is_local_seat := false
var country_faces: CountryFaces
var equipment: Equipment
var _brand := Sprite2D.new()
var divine_marks: DivineMarkArea
var _rest_position: Vector2
var _shake: Tween
var _loss_layer: Node2D
var _loss: Dictionary[int, Node2D] = {}
var _gain: Dictionary[int, Node2D] = {}
var rescue_mark: AskTao
var _collateral_tip: Sprite2D
var _wine_mask: Sprite2D
var _turnover: Sprite2D
var _xiongzi_sign: Sprite2D
var _xiongzi_used: Sprite2D
var _public_rongbei_sign: PortraitSpellSign
var _huanshi_sign: PortraitSpellSign
var _powei_sign: PortraitSpellSign
var _powei_failure: MissionFailureSpine
var _powei_state := -1
var _powei_failure_waiting := false
var _manual_motion_switch: Node2D
var _static_skin_previous: Texture2D
var _static_skin_switch: StaticSkinSwitch
var _static_skin_last_event := -1
var _hao_gauge: WeiYanHud
var _zhongao_sign: Sprite2D
var _zhongao_failed: Sprite2D
var _hao_end_fx: WeiYanHud.Motion
var _yin_eye: WeiYanHud.Motion
var _yin_eye_wanted := false
var _yin_eye_form := -1
var _skill_face_state := 0
var _form_motion: FormMotion
var _skill_attachment_state := 0
var _wuyi_frame_active := false
var _wuyi_frame_missing := false
var _wuyi_frame_particles: WuyiFrame
var _wuyi_progress: WuyiProgress
var _wuyi_progress_count := 0
var _fuji_portrait_water: FujiPortraitWater
var _fuji_portrait_water_missing := false
var _requested_motion_form := -1
var _requested_motion_source: GDScript
var attack_world: Control
var _motion_generation := 0
var _skill_motion_switch: Node2D
var _linked := false
var _chain_paint_hold: Variant
var _tingwei_link_art := false
var _chain_clip: Control
var _chain_flash: TextureRect
var _chain_width := 0.0
var _chain_motion: Tween
var _star_dragon: TextureRect
var _star_dragon_eligible := false
var _star_sweep: Control
var _star_sweep_seq := -1
var _star_dragon_mode := "none"
var _lava_roar: Node2D
var _dragon_particles: Node2D
const StarFX := preload("res://presentation/original_pc/table/general_star_fx.gd")
const DRAGON_ART := "original_pc/five_star/"
const DRAGONS := {"silver":"game_dragon1.png","gold":"game_dragon0.png","jade":"game_dragon3.png","lava":"game_dragon2.png"}


func _ready() -> void:
	super._ready()
	portrait_overrides.assign(PC_PORTRAITS)
	# Preserve draw order inside this seat, without putting the old panel's
	# role/HP z-indices above the picker, overlays or other seats.
	for layer: CanvasItem in _origin.get_children():
		layer.z_index = 0
	var source_slot: Sprite2D = _origin.get_node("Portrait")
	_portrait.reparent(source_slot, false)
	source_slot.self_modulate.a = 0.0
	_portrait.material = _origin.material
	_court_faces = CourtFaces.new()
	_court_faces.name = "AttendantPair"
	_portrait.add_child(_court_faces)
	if is_local_seat:
		# SelfPlayView.lua:411; ordinary bottom inset 20, unlike PlayerView's remote 36.
		_origin.get_node("Health").position = Vector2(7, 213)
	equipment = Equipment.new()
	equipment.name = "Equipped"
	equipment.local = is_local_seat
	equipment.position = Vector2(33, 122)
	_origin.add_child(equipment)
	# Source puts equipment over the face but below the name/HP/identity.
	_origin.move_child(equipment, _origin.get_node("NameBackground").get_index())
	_brand.name = "NativeGeneralBrand"
	_brand.use_parent_material = true # Inherit the same defeat filter as the portrait.
	_origin.add_child(_brand)
	divine_marks = DivineMarkArea.new()
	divine_marks.name = "PublicDivineMarks"
	divine_marks.library_requested.connect(library_requested.emit)
	_origin.add_child(divine_marks)
	_origin.move_child(divine_marks, _origin.get_node("NameBackground").get_index())
	_turnover = Sprite2D.new()
	_turnover.name = "SourceTurnover"
	_turnover.texture = Assets.get_local("original_pc/mou_fanjian/game_turnover.png") as Texture2D
	_turnover.centered = false
	# PlayerView.setTurnOver: top-left of the PC frame + (26,6), with 1.04× scale.
	_turnover.position = Vector2(26, 6)
	_turnover.scale = Vector2.ONE * 1.04
	_origin.add_child(_turnover)
	_origin.move_child(_turnover, equipment.get_index())
	_rest_position = _origin.position
	# The plate's transparent exterior, name strip and attached equipment are not face taps.
	face_hit.position = Vector2(32,0)
	face_hit.size = Vector2(143,233)
	_origin.add_child(face_hit)
	_origin.move_child(face_hit, 0)
	face_hit.gui_input.connect(func(e:InputEvent)->void:
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
			face_hit.was_target=not disabled)
	face_hit.face_released.connect(func(was_target:bool)->void:
		if was_target==disabled:return
		if was_target:pressed.emit()
		else:portrait_requested.emit(false))
	face_hit.inspect_held.connect(func()->void:portrait_requested.emit(true))
	_star_dragon = TextureRect.new()
	_star_dragon.name = "NativeFiveStarDragonFrame"
	_star_dragon.mouse_filter = MOUSE_FILTER_IGNORE
	_star_dragon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_star_dragon.position = Vector2(-7,-40)
	_star_dragon.size = Vector2(227,290)
	_origin.add_child(_star_dragon)
	_origin.move_child(_star_dragon, _origin.get_node("NameBackground").get_index())
	# Keep the native 24 px package legible over the five-star dragon tail.
	_origin.move_child(_brand, _star_dragon.get_index() + 1)
	_star_dragon.hide()
	Prefs.live().battle_style_changed.connect(_sync_star_dragon)
	Prefs.live().motion_changed.connect(_sync_star_dragon)
	Prefs.live().damage_shake_changed.connect(_sync_damage_shake)
	_mount_flames()
	_use_violet = InteractionClip.mount(_origin, "violet", "SourceUseActor")
	if _use_violet != null:
		_use_violet.position = PC_PIVOT - _rest_position
		_origin.move_child(_use_violet, equipment.get_index())
	_use_red = InteractionClip.mount(_origin, "red", "SourceUseTarget")
	if _use_red != null:
		_use_red.position = PC_PIVOT - _rest_position
		_origin.move_child(_use_red, equipment.get_index())
	_target_swords = InteractionClip.mount(_origin, "swords", "SourceTargetSwords")
	if _target_swords != null:
		_target_swords.position = PC_PIVOT - _rest_position
	rescue_mark = AskTao.new()
	rescue_mark.name = "SourceRescue"
	rescue_mark.position = PC_PIVOT - _rest_position
	rescue_mark.hide()
	_origin.add_child(rescue_mark)
	_origin.move_child(rescue_mark, _origin.get_node("NameBackground").get_index())
	_loss_layer = Node2D.new()
	_loss_layer.name = "SourceHpLoss"
	_origin.add_child(_loss_layer)
	for label in [_order, _status]:
		label.add_theme_font_override("font", Paper.NAME_FONT)
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", Color("#f9ecd2"))
		label.add_theme_color_override("font_outline_color", Color("#211810"))
		label.add_theme_constant_override("outline_size", 5)
	# A vacant draft slot has a different source renderer; never draw a synthetic occupied seat.
	_highlight.hide()
	focus_entered.connect(_paint_ring)
	focus_exited.connect(_paint_ring)
	mouse_entered.connect(_paint_ring)
	mouse_exited.connect(_paint_ring)
	visibility_changed.connect(_paint_ring)
	show_empty()


func show_empty(role := "", local := false) -> void:
	_stop_manual_motion_switch()
	_stop_static_skin_switch()
	_star_dragon_eligible = false
	_sync_star_dragon()
	stop_star_sweep()
	_star_sweep_seq = -1
	_static_skin_previous = null
	_static_skin_last_event = -1
	set_fuji_portrait_motion(false, false)
	_wuyi_frame_active = false
	set_wuyi_portrait_motion(false, false)
	present_wuyi_progress(0)
	face_hit.hide()
	if country_faces != null:
		country_faces.hide_all()
	_red_active = false
	_targetable = false
	_picked = false
	_sha_distance_blocked = false
	_sync_target_cues()
	_linked = false
	_chain_paint_hold = null
	_tingwei_link_art = false
	stop_link_feedback()
	stop_hit_feedback()
	show_collateral_tip("")
	rescue_mark.present(false, false)
	display_dynamic("", false)
	_court_ids = []
	_court_faces.hide()
	_hero_id = ""
	_present_brand("", false)
	_apply_dress_face(0)
	_portrait.texture = null
	_portrait.hide()
	paper.apply_public_state({"role": role, "alive": true, "hp": 0, "max_hp": 1, "hand_count": 0}, "空席", "")
	for part: CanvasItem in _origin.get_children():
		part.visible = part == _badge
	equipment.present({}, {}, false)
	divine_marks.present({})
	_present_xiongzi_sign(-1)
	_present_weiyan({}, false)
	_present_huanshi_sign(0)
	_present_powei(-1)
	stop_hao_end()
	_order.hide()
	_status.hide()
	_highlight.hide()
	_targetable = false
	_picked = false
	_active = false
	_sync_flames()
	disabled = true
	focus_mode = FOCUS_NONE
	tooltip_text = "你的席位" if local else ""


func _sync_star_dragon() -> void:
	var prefs := Prefs.live()
	var variant: String = prefs.dragon_frame if _star_dragon_eligible and not _wuyi_frame_active else "none"
	var motion_mode := variant + ("/full" if prefs.motion == "full" else "")
	if motion_mode == _star_dragon_mode:
		return
	_star_dragon_mode = motion_mode
	if is_instance_valid(_lava_roar):
		_lava_roar.hide()
		_lava_roar.queue_free()
		_lava_roar = null
	if is_instance_valid(_dragon_particles):
		_dragon_particles.hide()
		_dragon_particles.queue_free()
		_dragon_particles = null
	if not DRAGONS.has(variant):
		_star_dragon.hide()
		return
	_star_dragon.texture = Assets.get_local(DRAGON_ART+DRAGONS[variant]) as Texture2D
	_star_dragon.visible = _star_dragon.texture != null
	if prefs.motion != "full" or _star_dragon.texture == null: return
	var center := _star_dragon.texture.get_size()/2
	if variant == "lava":
		_lava_roar = StarFX.lava(_star_dragon,center)
	if variant in ["jade","lava"]:
		_dragon_particles = StarFX.dragon_particles(_star_dragon,center,Vector2.ONE,variant)


func play_star_sweep(seq: int) -> void:
	if not _star_dragon_eligible or seq <= _star_sweep_seq: return
	_star_sweep_seq = seq
	stop_star_sweep()
	_star_sweep = StarFX.sweep(_origin,Rect2(Vector2.ZERO,Paper.FRAMES[""].get_size()))


func stop_star_sweep() -> void:
	if is_instance_valid(_star_sweep):
		_star_sweep.hide()
		_star_sweep.queue_free()
	_star_sweep = null


func native_frame_rect() -> Rect2:
	# FrameOrigin is the top-left of the 175×233 plate, excluding the hair
	# and shadow margins. Use the rest pose, not transient damage shake.
	return Rect2(_rest_position, Paper.FRAMES[""].get_size())


func show_public_rongbei(spent: Variant) -> void:
	# Missing is not a ready indication. The table supplies only the authoritative visible boolean.
	if not spent is bool:
		if _public_rongbei_sign != null:
			_public_rongbei_sign.hide()
		return
	if _public_rongbei_sign == null:
		_public_rongbei_sign = PortraitSpellSign.new()
		_public_rongbei_sign.setup(863)
		_origin.add_child(_public_rongbei_sign)
		_origin.move_child(_public_rongbei_sign, _origin.get_node("NameBackground").get_index())
	# Existing special signs own their original slots. Keep an acquired spell on its own row.
	var rows := int(_xiongzi_sign != null and _xiongzi_sign.visible) \
		+ int(_zhongao_sign != null and _zhongao_sign.visible) \
		+ int(_huanshi_sign != null and _huanshi_sign.visible) \
		+ int(_powei_sign != null and _powei_sign.visible)
	_public_rongbei_sign.present(spent, Vector2(native_frame_rect().size.x + 12.0, 45.0 + rows * 40.0))


func _present_huanshi_sign(outcome: int) -> void:
	if outcome not in [1, 2]:
		if _huanshi_sign != null: _huanshi_sign.hide()
		return
	if _huanshi_sign == null:
		_huanshi_sign = PortraitSpellSign.new()
		_huanshi_sign.setup(1571)
		_origin.add_child(_huanshi_sign)
		_origin.move_child(_huanshi_sign, _origin.get_node("NameBackground").get_index())
	var rows := int(_xiongzi_sign != null and _xiongzi_sign.visible) \
		+ int(_zhongao_sign != null and _zhongao_sign.visible)
	_huanshi_sign.present(outcome == 2, Vector2(native_frame_rect().size.x + 12.0, 45.0 + rows * 40.0))


func _present_powei(outcome: int) -> void:
	# PlayerView L4684, L4715: synchronize a settled state silently. Only a
	# witnessed pending→failed update can arm the later one-shot event.
	if outcome not in [1, 2]:
		stop_powei_failure()
		if _powei_sign != null: _powei_sign.hide()
		_powei_state = outcome
		return
	if _powei_state != outcome:
		_powei_failure_waiting = _powei_state == 0 and outcome == 2
		_powei_state = outcome
	if _powei_sign == null:
		_powei_sign = PortraitSpellSign.new()
		_powei_sign.setup(1009)
		_origin.add_child(_powei_sign)
		_origin.move_child(_powei_sign, _origin.get_node("NameBackground").get_index())
	var rows := (int(_xiongzi_sign != null and _xiongzi_sign.visible)
		+ int(_zhongao_sign != null and _zhongao_sign.visible)
		+ int(_huanshi_sign != null and _huanshi_sign.visible))
	_powei_sign.present(outcome == 2, Vector2(native_frame_rect().size.x + 12.0, 45.0 + rows * 40.0))


func play_powei_failure(event_sequence: int) -> void:
	if event_sequence < 0 or not _powei_failure_waiting or _powei_state != 2:
		return
	stop_powei_failure()
	_powei_failure = MissionFailureSpine.new()
	_powei_failure.name = "SourcePoWeiFailure"
	_powei_failure.position = native_frame_rect().size * 0.5
	_powei_failure.z_index = 6
	_origin.add_child(_powei_failure)
	_powei_failure.start(1009)


func stop_powei_failure() -> void:
	_powei_failure_waiting = false
	if is_instance_valid(_powei_failure):
		_powei_failure.hide()
		_powei_failure.queue_free()
	_powei_failure = null


func play_huanshi_skin_switch(event_sequence: int) -> void:
	# Only a fresh live event, not the initial projection/restored snapshot, animates.
	if _hero_id != SkillFaces.ZHUJI or _skill_face_state != 1 or not is_instance_valid(_static_skin_previous) \
			or event_sequence <= _static_skin_last_event or Prefs.live().motion != "full":
		return
	var old := _static_skin_previous
	_static_skin_previous = null
	if _portrait.texture == null or old == _portrait.texture or old.get_size() != _portrait.texture.get_size():
		return
	_static_skin_last_event = event_sequence
	_play_static_skin_switch(old)


func play_manual_skin_switch(old: Texture2D, dynamic: bool) -> void:
	_stop_manual_motion_switch()
	_stop_static_skin_switch()
	if Prefs.live().motion != "full" or old == null or _portrait.texture == null or old == _portrait.texture:
		return
	if dynamic:
		_manual_motion_switch = _mount_motion_switch("SourceManualDynamicSkinSwitch")
		return
	if old.get_size() == _portrait.texture.get_size():
		_play_static_skin_switch(old)


func _play_static_skin_switch(old: Texture2D) -> void:
	_stop_static_skin_switch()
	var fx := StaticSkinSwitch.new()
	fx.name = "SourceStaticSkinSwitch"
	fx.sweep_height = old.get_height()
	# Original starts centered at the bottom edge of the 175×233 name/faction plate.
	var plate := native_frame_rect().size
	fx.position = Vector2(plate.x * 0.5, plate.y)
	_static_skin_switch = fx
	var wipe := ShaderMaterial.new()
	wipe.shader = StaticSkinSweep
	wipe.set_shader_parameter("old_skin", old)
	fx.sweep_changed.connect(func(progress: float) -> void:
		if _static_skin_switch == fx:
			wipe.set_shader_parameter("reveal", progress))
	fx.finished.connect(func() -> void:
		if _static_skin_switch == fx:
			_portrait.material = _origin.material
			_static_skin_switch = null)
	_portrait.material = wipe
	_origin.add_child(fx)
	_origin.move_child(fx, _origin.get_node("Portrait").get_index() + 1)


func _stop_static_skin_switch() -> void:
	if not is_instance_valid(_static_skin_switch): return
	_static_skin_switch.hide()
	_static_skin_switch.queue_free()
	_static_skin_switch = null
	_portrait.material = _origin.material


func _present_xiongzi_sign(branch: int) -> void:
	if branch < 0:
		if _xiongzi_sign != null: _xiongzi_sign.hide()
		return
	if _xiongzi_sign == null:
		var art := ZhouArt.art("state_1646")
		var crossed := ZhouArt.art("state_unuse")
		if art == null or crossed == null: return
		_xiongzi_sign = Sprite2D.new()
		_xiongzi_sign.name = "SourceXiongZiSign"
		_xiongzi_sign.texture = art
		_xiongzi_sign.centered = false
		# PlayerView.spellSignSort: RIGHT_TOP at plate right + 12, top + 45.
		_xiongzi_sign.position = Vector2(native_frame_rect().size.x + 12.0 - art.get_width(), 45.0)
		var gray := ShaderMaterial.new()
		gray.shader = LimitGray
		_xiongzi_sign.material = gray
		_origin.add_child(_xiongzi_sign)
		_origin.move_child(_xiongzi_sign, _origin.get_node("NameBackground").get_index())
		_xiongzi_used = Sprite2D.new()
		_xiongzi_used.name = "SourceXiongZiUsed"
		_xiongzi_used.texture = crossed
		_xiongzi_used.centered = false
		# PlayerView:4840 aligns the 55px-wide tag BOTTOM_RIGHT at (55,0).
		_xiongzi_sign.add_child(_xiongzi_used)
	(_xiongzi_sign.material as ShaderMaterial).set_shader_parameter("defeated", branch > 0)
	_xiongzi_used.visible = branch > 0
	_xiongzi_sign.show()


func _present_weiyan(p: Dictionary, alive: bool) -> void:
	_yin_eye_wanted = alive and p.get("yinzhan_red_eye", false)
	_sync_yinzhan_eye()
	var bank: Variant = p.get("hao_bank") if alive else null
	if bank != null and _hao_gauge == null:
		_hao_gauge = WeiYanHud.new()
		_origin.add_child(_hao_gauge)
		_hao_gauge.request_tip.connect(hao_tip_requested.emit)
	if _hao_gauge != null: _hao_gauge.present(bank)
	var outcome := int(p.get("zhongao", {}).get("sign", 0)) if alive else 0
	if outcome == 0:
		if _zhongao_sign != null: _zhongao_sign.hide()
		return
	if _zhongao_sign == null:
		var stamp := WeiYanHud.Form.art("state_1398")
		if stamp == null: return
		_zhongao_sign = Sprite2D.new()
		_zhongao_sign.name = "SourceZhongAoSign"
		_zhongao_sign.texture = stamp
		_zhongao_sign.centered = false
		_zhongao_sign.position = Vector2(native_frame_rect().size.x + 12 - stamp.get_width(), 45)
		var gray := ShaderMaterial.new()
		gray.shader = LimitGray
		_zhongao_sign.material = gray
		_origin.add_child(_zhongao_sign)
		_origin.move_child(_zhongao_sign, _origin.get_node("NameBackground").get_index())
		_zhongao_failed = Sprite2D.new()
		_zhongao_failed.name = "SourceZhongAoFailure"
		_zhongao_failed.texture = WeiYanHud.Form.art("state_unuse")
		_zhongao_failed.centered = false
		_zhongao_sign.add_child(_zhongao_failed)
	(_zhongao_sign.material as ShaderMaterial).set_shader_parameter("defeated", outcome == 2)
	_zhongao_failed.visible = outcome == 2
	_zhongao_sign.show()


func _sync_yinzhan_eye() -> void:
	# YinZhan:143,151–177 excludes 83502 and gives each stock form a
	# different skeleton and face-relative offset. The threshold is unchanged.
	var show_eye: bool = _yin_eye_wanted and _flame_motion and _hero_id == SkillFaces.WEIYAN \
			and SkillFaces.skin(_hero_id, Prefs.live().skin_for(_hero_id)) == "83501" \
			and (_motion == null or not _motion.visible)
	if is_instance_valid(_yin_eye) and (not show_eye or _yin_eye_form != _skill_face_state):
		_yin_eye.hide()
		_yin_eye.queue_free()
		_yin_eye = null
	if not show_eye or is_instance_valid(_yin_eye): return
	var stems := [WeiYanHud.RED_EYE, "skill_forms/yinzhan/SS_SWY_zhuangtai2hongyan",
			"skill_forms/yinzhan/SS_SWY_zhuangtai31hongyan"]
	var offsets := [Vector2(13,-15), Vector2(11,-16), Vector2(10,-17)]
	var rig := WeiYanHud.Motion.new()
	rig.name = "SourceYinZhanRedEye"
	rig.position = PC_PIVOT - _rest_position + offsets[_skill_face_state]
	_origin.add_child(rig)
	_origin.move_child(rig, _origin.get_node("NameBackground").get_index())
	if rig.start(stems[_skill_face_state], "play", true):
		_yin_eye = rig
		_yin_eye_form = _skill_face_state


func play_hao_end() -> void:
	if not is_local_seat or _hao_gauge == null: return
	stop_hao_end()
	_hao_end_fx = WeiYanHud.Motion.new()
	_hao_end_fx.name = "SourceHaoKuaEnd"
	_hao_end_fx.position = WeiYanHud.ANCHOR
	_origin.add_child(_hao_end_fx)
	_hao_end_fx.start(WeiYanHud.GAUGE_CLOSE, "play")


func stop_hao_end() -> void:
	if is_instance_valid(_hao_end_fx):
		_hao_end_fx.hide()
		_hao_end_fx.queue_free()
	_hao_end_fx = null


var _court_faces: CourtFaces
var _court_ids: Array = []
var _xishang_outfit := 0
var _dress_face: DressingPortrait
var _dress_face_slot := 0
var _dress_seat_alive := true
var _retail_portrait_form := 0


func _apply_dress_face(slot:int)->void:
	if _dress_face_slot==slot:return
	_dress_face_slot=slot
	if _dress_face!=null:
		_portrait.remove_child(_dress_face)
		_dress_face.queue_free()
		_dress_face=null
	if slot>0:
		var face:=DressingPortrait.new()
		_portrait.add_child(face)
		if face.configure(slot):
			# PlayerView L3150–3188: dressing LEFT_TOP +33,+12; static L3228 +31,+25 (Y up).
			face.position=Vector2(2,13)
			_dress_face=face
		else:
			face.queue_free()
	_sync_motion_visibility()


func _sync_motion_visibility()->void:
	super._sync_motion_visibility()
	if is_instance_valid(_form_motion) and _form_motion.visible:
		_portrait.self_modulate.a = 0.0
	if _dress_face!=null:
		_dress_face.visible=_dress_seat_alive and (_motion==null or not _motion.visible)
		if _dress_face.visible:_portrait.self_modulate.a=0.0
	_sync_yinzhan_eye()


func display_dynamic(variant: String, onscreen: bool) -> void:
	var source := SkillFaces.motion_for(_hero_id, variant)
	if source == null or not onscreen:
		_stop_skill_motion_switch()
	if source == null:
		_clear_skill_motion()
		super.display_dynamic(variant, onscreen)
		return
	super.display_dynamic("", false)
	if not onscreen:
		_clear_skill_motion()
		_sync_motion_visibility()
		return
	var wanted := _skill_attachment_state if _hero_id == SkillFaces.ZERONG else _skill_face_state
	if _requested_motion_form != wanted or _requested_motion_source != source:
		if _requested_motion_source == source and is_instance_valid(_form_motion) and _form_motion.switch_form(wanted):
			_requested_motion_form = wanted
			return
		_clear_skill_motion()
		_requested_motion_form = wanted
		_requested_motion_source = source
		_sync_motion_visibility()
		var paths: PackedStringArray = source.parts(wanted)
		if not paths.is_empty():
			Loads.live().prepare(paths, _mount_skill_motion.bind(source, wanted, _motion_generation, paths.size()))


func _clear_skill_motion() -> void:
	if _requested_motion_form < 0: return
	_motion_generation += 1
	_requested_motion_form = -1
	_requested_motion_source = null
	if is_instance_valid(_form_motion):
		var old := _form_motion
		old.cancel_attack()
		_form_motion = null
		_portrait.remove_child(old)
		old.queue_free()


func _mount_skill_motion(art: Dictionary, source: GDScript, form: int, generation: int, count: int) -> void:
	if not is_inside_tree() or _motion_generation != generation or art.size() != count: return
	var skin: FormMotion = source.new()
	_portrait.add_child(skin)
	skin.position = Vector2(2, 13) # Normal dynamic LEFT_TOP +33,+12; static base +31,+25.
	if skin.build(form):
		skin.attach_attack_clip(attack_world)
		_form_motion = skin
		skin.authored_cue.connect(dynamic_skin_cue.emit)
		skin.authored_shake.connect(dynamic_skin_shake.emit)
		skin.attack_canceled.connect(dynamic_skin_canceled.emit)
		skin.visibility_changed.connect(_sync_motion_visibility)
		_sync_motion_visibility()
	else:
		skin.queue_free()


func play_dynamic_skin_attack(layer: Control, offset: Vector2, unit: float) -> void:
	if not is_instance_valid(_form_motion):
		return
	# PlayerView:3192–3207: actor frame top-left, with the native self inset.
	var inset := Vector2(33, 6) if is_local_seat else Vector2.ZERO
	var anchor := position + (_rest_position + inset + Vector2(69, 110)) * scale
	_form_motion.play_attack(layer, anchor, offset, unit)


func play_dynamic_skin_special() -> void:
	if is_instance_valid(_form_motion):
		_form_motion.play_special()


func stop_dynamic_skin_attack() -> void:
	if is_instance_valid(_form_motion):
		_form_motion.cancel_attack()


func _play_skill_motion_switch() -> void:
	_stop_skill_motion_switch()
	_skill_motion_switch = _mount_motion_switch("SourceSkillMotionSwitch")


func _mount_motion_switch(effect_name: String) -> Node2D:
	if not ResourceLoader.exists(SKILL_MOTION_SWITCH, "PackedScene"): return null
	var art := (load(SKILL_MOTION_SWITCH) as PackedScene).instantiate() as Node2D
	art.name = effect_name
	art.position = PC_PIVOT - _rest_position + Vector2(15, 0)
	_origin.add_child(art)
	_origin.move_child(art, equipment.get_index())
	var player: AnimationPlayer = art.get_node("AnimationPlayer")
	player.animation_finished.connect(func(_clip: StringName) -> void:
		if _skill_motion_switch == art: _skill_motion_switch = null
		if _manual_motion_switch == art: _manual_motion_switch = null
		art.queue_free()
	, CONNECT_ONE_SHOT)
	player.play(&"native")
	player.advance(0.0)
	return art


func _stop_manual_motion_switch() -> void:
	if is_instance_valid(_manual_motion_switch):
		_manual_motion_switch.hide()
		_manual_motion_switch.queue_free()
	_manual_motion_switch = null


func _stop_skill_motion_switch() -> void:
	if is_instance_valid(_skill_motion_switch):
		_skill_motion_switch.hide()
		_skill_motion_switch.queue_free()
		_skill_motion_switch = null


func _update_portrait() -> void:
	super._update_portrait()
	if _hero_id == C.Midautumn.WUGANG:
		var art := Assets.get_local("original_pc/front/activity_midautumn/4017.png") as Texture2D
		_portrait.texture = art if art != null else Paper.DEFAULT_PORTRAIT
	if _court_faces != null:
		_court_faces.present(_court_ids, not Prefs.live().skin_for(_hero_id).is_empty() and _portrait.texture != null)
	var native_id := int(_hero_id.trim_prefix("pc_hero_")) if _hero_id.begins_with("pc_hero_") else 0
	var use_dress:bool=native_id==860 and _xishang_outfit in [1,2,3] and (Prefs.live().skin_for(_hero_id).is_empty() or _portrait.texture==null)
	_apply_dress_face(_xishang_outfit if use_dress else 0)
	var formed := SkillFaces.portrait(_hero_id, Prefs.live().skin_for(_hero_id), _skill_face_state)
	if formed != null:
		_portrait.texture = formed
		return
	if Prefs.live().skin_for(_hero_id).is_empty() or _portrait.texture == null:
		if _xishang_outfit in [1, 2, 3] and native_id == 860:
			var outfit_path := DressingPortrait.STATIC_FACE
			var outfit := Assets.get_local(outfit_path) as Texture2D
			if outfit == null and FileAccess.file_exists(Assets.path_for(outfit_path)):
				var raw_outfit := Image.load_from_file(Assets.path_for(outfit_path))
				if raw_outfit != null and raw_outfit.get_size() == Vector2i(138, 253):
					outfit = ImageTexture.create_from_image(raw_outfit)
			if outfit != null:
				_portrait.texture = outfit
				return
		if _retail_portrait_form > 0:
			var variant := Assets.get_local("original_pc/player/portrait_%d.png" % _retail_portrait_form) as Texture2D
			if variant != null:
				_portrait.texture = variant
				return
		if native_id > 0:
			var relative := NativeFace.relative(native_id)
			var art := Assets.get_local(relative) as Texture2D
			var raw := Assets.path_for(relative)
			if art == null and FileAccess.file_exists(raw):
				var image := Image.load_from_file(raw)
				if image != null and image.get_size() == Vector2i(138, 253):
					art = ImageTexture.create_from_image(image)
			if art == null:
				art = Assets.get_local("original_pc/player/portrait_%d.png" % NativeFace.art_id(native_id)) as Texture2D
			_portrait.texture = art if art != null else Paper.DEFAULT_PORTRAIT


func show_player(p: Dictionary, active: bool, can_target: bool, target: bool, local: bool,
		phase: String, order_label := "") -> void:
	var hero: String = p.hero
	var is_country := p.has("gz_revealed")
	_dress_seat_alive=bool(p.alive) and not is_country
	if is_country:_apply_dress_face(0)
	elif _dress_face!=null:_sync_motion_visibility()
	var info := C.player_profile(p)
	var camp := str(info.get("faction", ""))
	if _motion_faction != camp:
		_motion_faction = camp
		if not _motion_id.is_empty(): super.display_dynamic("", false)
	var shown_name := "" if is_country else SkillFaces.display_name(hero, info.name, p)
	var portrait_form := int(p.get("native_portrait_variant", 0))
	var skill_form := SkillFaces.state(hero, p) if not is_country else 0
	_skill_attachment_state = int(p.get("stupa_spine", 0)) if not is_country else 0
	var outfit := int(p.get("xishang_scene", 0))
	var attendant_portraits: Array = p.get("attendant_faces", [])
	if is_country or hero != _hero_id or not p.alive or Prefs.live().motion != "full":
		_stop_manual_motion_switch()
		_stop_static_skin_switch()
		_static_skin_previous = null
		if is_country or hero != _hero_id: _static_skin_last_event = -1
	if is_country and _court_faces != null:
		_court_faces.hide()
		_court_ids = []
	if not is_country and (_hero_id != hero or _retail_portrait_form != portrait_form or
			_xishang_outfit != outfit or _court_ids != attendant_portraits or _skill_face_state != skill_form):
		if hero == SkillFaces.ZHUJI and _hero_id == hero and p.alive and _skill_face_state == 0 and skill_form == 1 \
				and Prefs.live().motion == "full" and SkillFaces.skin(hero, Prefs.live().skin_for(hero)) == "89001":
			_static_skin_previous = _portrait.texture
		var keep_rig := _hero_id == hero and hero == SkillFaces.ZERONG
		var transitioning := not keep_rig and _hero_id == hero and _skill_face_state != skill_form and bool(p.alive) \
				and is_instance_valid(_form_motion) and _form_motion.visible
		if not keep_rig: display_dynamic("", false)
		_hero_id = hero
		_skill_face_state = skill_form
		_court_ids = attendant_portraits.duplicate()
		_retail_portrait_form = portrait_form
		_xishang_outfit = outfit
		_update_portrait()
		if transitioning: _play_skill_motion_switch()
	var seat := p
	if not order_label.is_empty():
		seat = p.duplicate()
		seat.role = "" # A duel's order is not a revealed identity stamp.
	for part: CanvasItem in _origin.get_children():
		if part != rescue_mark and part != _chain_clip and part != _wine_mask and part != _flames \
				and part != _target_swords and part != _drag_unavailable and part != _sha_distance_mask and part != _use_red and part != _use_violet \
				and part != divine_marks and part != _turnover and part != _public_rongbei_sign \
				and part != _wuyi_frame_particles and part != _fuji_portrait_water and part != _huanshi_sign \
				and part != _static_skin_switch and part != _manual_motion_switch and part != _powei_sign and part != _powei_failure and part != _star_dragon and part != _star_sweep and part != _brand:
			part.show()
	_star_dragon_eligible = bool(p.alive) and not is_country and hero.begins_with("pc_hero_")
	_wuyi_frame_active = false
	if is_country:
		_show_country(p, local)
	else:
		if country_faces != null and country_faces.visible: country_faces.hide_all()
		var panel_valid := paper.apply_public_state(seat, shown_name, CAMPS.get(info.faction, ""), null,
			local and order_label.is_empty())
		_wuyi_frame_active = panel_valid and bool(p.alive) and bool(p.get("pc_wuyi_face_frame", false))
		if _wuyi_frame_active:
			var art := WuyiFrame.frame_texture()
			if art != null:
				paper._frame.texture = art
		if _dress_face!=null:_dress_face.set_frame_faction(info.faction)
		_badge.visible = order_label.is_empty()
		_portrait.show()
	var brand_hero := hero
	if is_country:
		# gz_main is a viewer-projected value: empty for an unrevealed peer.
		brand_hero = str(p.get("gz_main", "")) if local or (int(p.gz_revealed) & 1) else ""
	_present_brand(brand_hero, not p.get("treasure", {}).is_empty())
	_sync_star_dragon()
	if not _wuyi_frame_active:
		set_wuyi_portrait_motion(false, false)
	_origin.get_node("HandBadge").visible = not local and p.alive
	_order.text = order_label
	_order.visible = not order_label.is_empty()
	equipment.present(p.weapon, p.armor, p.alive, p)
	divine_marks.present(p, local, can_target)
	_present_xiongzi_sign(int(p.get("zhouyu_limited", -1)) if p.alive and not is_country else -1)
	_present_weiyan(p, p.alive and not is_country)
	_present_huanshi_sign(int(p.get("pc_huanshi_mission", 0)) if p.alive and not is_country else 0)
	_present_powei(int(p.get("powei_mission", 0)) if p.alive and hero == "pc_hero_221" and not is_country else -1)
	var native_turnover: bool = p.alive and not is_country and p.get("face_down", false)
	_turnover.visible = native_turnover
	var turned: bool = p.alive and (native_turnover or p.get("wei_turned", false))
	_status.text = ("已翻面" if not native_turnover else "") if turned else ("暂时离场" if p.get("away", false) else (phase + "…" if active and not local else ""))
	_status.visible = p.alive and (turned or not equipment.visible) and not _status.text.is_empty()
	_active = active and p.alive
	_targetable = can_target
	face_hit.show()
	face_hit.mouse_default_cursor_shape=CURSOR_POINTING_HAND if can_target else CURSOR_ARROW
	_picked = target and p.alive
	disabled = not can_target
	focus_mode = FOCUS_ALL if can_target else FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if can_target else CURSOR_ARROW
	if is_country:
		var pair := "%s／%s" % [Country.name_for(p.gz_main), Country.name_for(p.gz_vice)]
		accessibility_name = pair + " · " + Country.camp_label(p.role)
		tooltip_text = "%s · %d/%d" % [accessibility_name, p.hp, p.max_hp]
	else:
		var visible_role: String = C.ROLE_LABEL.get(p.role, "暗置") if order_label.is_empty() else order_label
		var description := String(p.get("skill_description", ""))
		if description.is_empty():
			description = NativeSkillText.describe(info) if info.has("spell_ids") else "%s：%s" % [info.skill_name, info.get("desc", "")]
		tooltip_text = "%s · %s · %d/%d\n%s" % [shown_name, visible_role, p.hp, p.max_hp, description]
		accessibility_name = shown_name + " · " + visible_role
		if p.has("avatar"):
			var a: Dictionary = p.avatar
			tooltip_text += "\n化身牌：%d 张"%int(a.count)
			if int(a.form) > 0:
				var form := FormRoster.profile(FormRoster.key(int(a.form)))
				var slot: int = form.skills.find(a.skill)
				var label := String(form.skill_names[slot]) if slot >= 0 else "无可获得技能"
				var title := "化身 · " + String(form.name)
				tooltip_text += "\n%s（%s） · %s"%[title,a.faction,label]
				accessibility_name += " · %s · %s"%[title,label]
				if p.alive and not turned and not p.get("away",false) and not equipment.visible:
					_status.text = title
					_status.show()
		if p.has("ting"):
			tooltip_text += "\n霆：%d" % int(p.ting)
		if p.get("interaction_set") == "shanli":
			tooltip_text += "\n擅立 · 已获得专属交互资格"
		var piles: Dictionary = p.get("general_piles", {})
		for key: String in ["咒", "米", "笔伐", "舞", "赠刀", "闪袭", "表", "望", "酬"]:
			var count := int(piles.get(key, {}).get("count", 0))
			if count > 0:
				tooltip_text += "\n%s：%d" % [key, count]
		if p.has("attendant_remaining"):
			var party := PackedStringArray(p.get("attendant_names", []))
			var resting := " · 休整" if p.get("attendant_resting", false) else ""
			tooltip_text += "\n常侍：" + "、".join(party) + resting + " · 尚余%d张" % p.attendant_remaining.size()
			if p.get("attendant_resting", false):
				_status.text = "休整"
				_status.show()
		if p.has("xishang_form"):
			tooltip_text += "\n袭裳：" + String(p.xishang_form)
		if p.has("faceup_count"):
			var names := PackedStringArray()
			for face: Dictionary in p.get("faceup_hand", []):
				names.append("%s %s" % [C.definition(String(face.type)).get("name", face.type), face.rank])
			tooltip_text += "\n明置：%s" % ("、".join(names) if not names.is_empty() else str(p.faceup_count) + "张")
		if p.has("talismans"):
			tooltip_text += "\n法箓：" + "、".join(p.talismans)
		if p.get("taomie", false):
			tooltip_text += "\n讨灭"
		if p.has("baoli"):
			tooltip_text += "\n暴戾：%d" % int(p.baoli)
		if p.has("zhengjian_from"):
			tooltip_text += "\n诤荐"
		if p.has("kuanshi_from"):
			tooltip_text += "\n宽释"
		if p.get("canal", false):
			tooltip_text += "\n渠"
		if p.has("puppet_from"):
			tooltip_text += "\n傀"
		if p.has("luan"):
			tooltip_text += "\n乱：%d" % int(p.luan)
		if p.has("bone_marks"):
			tooltip_text += "\n疽：%d" % int(p.bone_marks)
		if p.has("ambush_names"):
			tooltip_text += "\n伏兵：" + "、".join(p.ambush_names)
		if p.get("lingren_borrow", false):
			tooltip_text += "\n凌人：奸雄、行殇"
		if p.has("letter_count"):
			tooltip_text += "\n信：%d" % int(p.letter_count)
		if p.get("zhouxuan_mark", false):
			tooltip_text += "\n周旋"
		if p.get("mu_no_sha", false):
			tooltip_text += "\n穆穆：本回合不能使用或打出杀"
		if p.get("zhixi", false):
			tooltip_text += "\n止息"
		if p.has("xuehen_faces"):
			tooltip_text += "\n雪恨：%d张" % p.xuehen_faces.size()
		if p.has("xuehen_level"):
			tooltip_text += "\n雪恨 · 二级"
		if p.has("yizan_count"):
			tooltip_text += "\n翊赞：%d次 · %d级" % [int(p.yizan_count), int(p.yizan_level)]
		if p.has("zhanyi_mode"):
			tooltip_text += "\n战意：" + String(p.zhanyi_mode)
		if p.has("bijing_count"):
			tooltip_text += "\n闭境：%d张" % int(p.bijing_count)
		if p.get("duwu_disabled", false):
			tooltip_text += "\n黩武：本回合已失效"
		if p.has("meiying"):
			tooltip_text += "\n梅影：%d" % int(p.meiying)
		if p.get("liezhi_disabled", false):
			tooltip_text += "\n烈直暂时失效"
		if p.has("jieyuan_level"):
			tooltip_text += "\n竭缘 · %d级" % int(p.jieyuan_level)
		if p.get("huanshi_success", false):
			tooltip_text += "\n还施使命成功 · 兼虑%d张" % int(p.jianlv_required)
		if p.has("xianjian_slots"):
			tooltip_text += "\n陷坚：%d个装备栏" % p.xianjian_slots.size()
		if p.has("lianji_marks"):
			tooltip_text += "\n连计：%d" % int(p.lianji_marks)
		if p.has("kuangcai_seconds"):
			tooltip_text += "\n狂才：主动用牌限时%d秒" % int(p.kuangcai_seconds)
	if turned:
		tooltip_text += "\n已翻面，下个回合跳过"
		accessibility_name += " · 已翻面"
	var n := int(p.get("shu_kongcheng", 0))
	if p.alive and n > 0:
		tooltip_text += "\n空城 · 暂存 %d 张牌" % n
	for key: String in ["wu_jie", "wu_chuang"]:
		var pile: Array = p.get(key, [])
		if p.alive and not pile.is_empty():
			tooltip_text += "\n%s · %s" % ["节" if key == "wu_jie" else "创",
				"、".join(pile.map(func(c: Dictionary) -> String: return C.RANKS[int(c.rank)] + " " + C.card_name(c.type)))]
	var sealed := int(p.get("shu_sealed", 0))
	if p.alive and sealed != 0:
		tooltip_text += "\n铁骑 · %s非锁定技失效" % {1: "主将", 2: "副将", 3: "两名武将"}.get(sealed, "武将")
		accessibility_name += " · 铁骑封技"
	var wine_ready: bool = p.alive and p.get("wine_ready", false)
	_show_wine_mask(wine_ready)
	if wine_ready:
		tooltip_text += "\n已饮酒"
		accessibility_name += " · 已饮酒"
	var linked: bool = p.alive and p.get("linked", false)
	display_chain_ink(linked if _chain_paint_hold == null else bool(_chain_paint_hold))
	if linked:
		tooltip_text += "\n已连环"
		accessibility_name += " · 已连环"
	_paint_ring()


func _present_brand(hero: String, treasure_occupied: bool) -> void:
	_brand.texture = Brands.texture(hero) if not hero.is_empty() else null
	_brand.visible = _brand.texture != null
	if _brand.visible:
		# Model plate width 175, right edge 171.5; stock icon scaled to 24 px wide.
		var ratio := 24.0 / _brand.texture.get_width()
		_brand.scale = Vector2.ONE * ratio
		# Retail treasure offset: equipOffY +22 and extraOffsetY −4 instead of 19.
		_brand.position = Vector2(159.5, 215.0 if treasure_occupied else 214.0)
	equipment.set_brand_visible(_brand.visible)


func _show_country(p: Dictionary, local: bool) -> void:
	# Only the shared pips, hand count and defeat shader come from Paper.
	# The faction/figures use the dedicated retail country atlas.
	var shared := p.duplicate()
	shared.role = ""
	paper.apply_public_state(shared, "暗置", "")
	_origin.get_node("NameBackground").hide()
	_origin.get_node("Name").hide()
	_portrait.hide()
	_portrait.texture = null
	if country_faces == null:
		country_faces = CountryFaces.new()
		country_faces.name = "CountryFaces"
		_origin.add_child(country_faces)
		_origin.move_child(country_faces, _origin.get_node("Portrait").get_index() + 1)
	country_faces.present(p, _origin.get_node("FactionFrame"), _badge, _origin.get_node("DeathStamp"), local)


func _on_skin_changed(hero: String) -> void:
	if country_faces != null and country_faces.visible:
		country_faces.reskin(hero)
	else:
		super._on_skin_changed(hero)
		if hero == _hero_id: _sync_yinzhan_eye()


func _show_wine_mask(ready: bool) -> void:
	if ready and _wine_mask == null:
		# PlayerView.lua:3724–3732. Restore the untrimmed face mask and
		# its RGB filter; neither the portrait resource nor the skin changes.
		_wine_mask = Sprite2D.new()
		_wine_mask.name = "WineMask"
		_wine_mask.texture = load("res://assets/local/original_pc/wine/player_mask.png")
		_wine_mask.self_modulate = Color(1, 0, 0)
		_wine_mask.position = PC_PIVOT - _rest_position
		_origin.add_child(_wine_mask)
		_origin.move_child(_wine_mask, equipment.get_index())
	if _wine_mask != null:
		_wine_mask.visible = ready


## Only the portrait paint is held. The published link and decisions remain
## authoritative and can be inspected independently of the clip.
func hold_chain_ink(value: Variant) -> void:
	_chain_paint_hold = value


func display_chain_ink(linked: bool, animate := false) -> void:
	if linked == _linked:
		return
	_linked = linked
	if linked:
		_make_link_overlay()
	else:
		_tingwei_link_art = false
	if animate:
		play_link_feedback(linked)
	else:
		stop_link_feedback()


func _make_link_overlay() -> void:
	if _chain_clip != null:
		return
	var dimensions := HandArt.extent(&"tiesuo")
	_chain_width = dimensions.x
	_chain_clip = Control.new()
	_chain_clip.name = "LinkedChains"
	_chain_clip.mouse_filter = MOUSE_FILTER_IGNORE
	_chain_clip.clip_contents = true
	# Original playTieSuo: center relative to the face, 20 px upward.
	_chain_clip.position = PC_PIVOT - _rest_position - dimensions * 0.5 - Vector2(0, 20)
	_chain_clip.size = dimensions
	_origin.add_child(_chain_clip)
	_origin.move_child(_chain_clip, _origin.get_node("Health").get_index())
	for key in [&"tiesuo", &"tiesuo_light"]:
		var sprite := TextureRect.new()
		sprite.name = "ChainFlash" if key == &"tiesuo_light" else "ChainArt"
		sprite.mouse_filter = MOUSE_FILTER_IGNORE
		sprite.texture = HandArt.frame_texture(key)
		sprite.size = dimensions
		_chain_clip.add_child(sprite)
		if key == &"tiesuo_light":
			_chain_flash = sprite


func play_link_feedback(linked: bool) -> void:
	if linked != _linked or _chain_clip == null or _tingwei_link_art:
		return
	stop_link_feedback()
	_chain_clip.show()
	var begin := 0.0 if linked else _chain_width
	var end := _chain_width if linked else 0.0
	_chain_clip.size.x = begin
	_chain_motion = create_tween()
	_chain_motion.tween_property(_chain_clip, ^"size:x", end, CHAIN_WIPE)
	if linked:
		_chain_motion.tween_callback(_show_chain_flash)
		_chain_motion.tween_property(_chain_flash, ^"modulate:a", 0.0, 1.0)
		_chain_motion.tween_callback(_chain_flash.hide)
	else:
		_chain_motion.tween_callback(_chain_clip.hide)


func _show_chain_flash() -> void:
	_chain_flash.modulate.a = 1.0
	_chain_flash.show()


func use_tingwei_link_art(visible_art: bool) -> void:
	var next := visible_art and _linked
	if _tingwei_link_art == next:
		return
	_tingwei_link_art = next
	stop_link_feedback()


func stop_link_feedback() -> void:
	if _chain_motion != null:
		_chain_motion.kill()
		_chain_motion = null
	if _chain_clip != null:
		_chain_clip.visible = _linked and not _tingwei_link_art
		_chain_clip.size.x = _chain_width if _linked else 0.0
		_chain_flash.hide()


func show_rescue(active: bool, animate: bool) -> void:
	rescue_mark.present(active, animate)


func show_sidi_subject(enabled:bool)->void:
	if enabled:show_collateral_tip("paiju_txt_957")
	elif _collateral_tip!=null and _collateral_tip.get_meta("key","")=="paiju_txt_957":show_collateral_tip("")


func show_collateral_tip(key: String) -> void:
	if key.is_empty():
		if _collateral_tip != null:
			_collateral_tip.hide()
		return
	if _collateral_tip == null:
		_collateral_tip = Sprite2D.new()
		_collateral_tip.name = "CollateralTip"
		_collateral_tip.position = PC_PIVOT
		add_child(_collateral_tip)
	if _collateral_tip.get_meta("key", "") != key:
		if key=="paiju_txt_957":
			if not ResourceLoader.exists("res://assets/local/original_pc/sidi_tip/paiju_txt_957.png"):_collateral_tip.hide();return
			_collateral_tip.texture=load("res://assets/local/original_pc/sidi_tip/paiju_txt_957.png")
		else:_collateral_tip.texture = HandArt.frame_texture(StringName(key))
		_collateral_tip.set_meta("key", key)
	_collateral_tip.show()


func play_hit_feedback(first_lost: int, amount: int) -> void:
	# Portrait-only shake: original PlayerView 12018–12025. The Button and
	# its focus target remain still; the current view's HP updates immediately.
	_stop_shake()
	if Prefs.live().damage_shake:
		_shake = create_tween()
		_shake.tween_property(_origin, ^"position:x", _rest_position.x - 18.0, 2.0 / 60.0)
		_shake.tween_property(_origin, ^"position:x", _rest_position.x, 0.11)
	play_hp_loss_feedback(first_lost, amount)


func play_hp_loss_feedback(first_lost: int, amount: int) -> void:
	_play_pips(_loss, LOST_PIP, "Pip", first_lost, amount)


func play_heal_feedback(first_gained: int, amount: int) -> void:
	_play_pips(_gain, GAINED_PIP, "Gain", first_gained, amount)


func _play_pips(pool: Dictionary, scene: PackedScene, prefix: String, first: int, amount: int) -> void:
	var start := 0 if paper.uses_numeric_health() else maxi(0, first)
	var end := int(amount > 0) if paper.uses_numeric_health() else mini(Paper.MAX_PIPS, first + amount)
	for pip in range(start, end):
		if not pool.has(pip):
			var flash := scene.instantiate() as Node2D
			flash.name = "%s_%d" % [prefix, pip]
			_loss_layer.add_child(flash)
			pool[pip] = flash
		pool[pip].position = paper.health_pip_center(pip)
		pool[pip].play_once()


func stop_hit_feedback() -> void:
	_stop_shake()
	for flash in _loss.values():
		flash.stop_and_hide()
	stop_heal_feedback()


func stop_heal_feedback() -> void:
	for flash in _gain.values():
		flash.stop_and_hide()


func _sync_damage_shake() -> void:
	if not Prefs.live().damage_shake: _stop_shake()


func _stop_shake() -> void:
	if _shake != null:
		_shake.kill()
		_shake = null
	_origin.position = _rest_position


func play_rank_entry(data: Dictionary) -> void:
	if not _origin.has_node("SourceSeatRank"):
		SeatRank.mount(_origin, data, PC_PIVOT - _rest_position)


func stop_rank_entry() -> void:
	var entry := _origin.get_node_or_null("SourceSeatRank") as SeatRank
	if entry != null and not entry.is_queued_for_deletion():
		entry.cancel()


func _mount_flames() -> void:
	# Only source-table seats load this shared local atlas. With a
	# source-only checkout, keep the old playable outline instead.
	if not ResourceLoader.exists(FLAMES, "PackedScene"):
		return
	var clip := load(FLAMES) as PackedScene
	if clip == null:
		return
	_flames = clip.instantiate() as Node2D
	_flames.position = PC_PIVOT - _rest_position
	_origin.add_child(_flames)
	# The glow belongs to the face, not the role badge, name or skin.
	_origin.move_child(_flames, equipment.get_index())
	_turn_flame = _flames.get_node("TurnFlame")
	_picked_flame = _flames.get_node("PickedFlame")


func present_wuyi_progress(count: int, animation_index := 0, stop_animation := false) -> void:
	if count < 1 or count > 4:
		if _wuyi_progress != null:
			_wuyi_progress.hide()
			_wuyi_progress.queue_free()
			_wuyi_progress = null
		_wuyi_progress_count = 0
		return
	if _wuyi_progress == null:
		_wuyi_progress = WuyiProgress.new()
		_wuyi_progress.name = "PCWuYiProgress"
		_wuyi_progress.position = Vector2(48,25)
		_wuyi_progress.badge_pressed.connect(func() -> void: library_requested.emit(get_viewport().get_mouse_position()))
		_origin.add_child(_wuyi_progress)
		_origin.move_child(_wuyi_progress, _origin.get_node("Portrait").get_index() + 1)
	if count != _wuyi_progress_count or (stop_animation and _wuyi_progress.is_animating()):
		if animation_index <= 0 or not _wuyi_progress.play_progress(animation_index):
			_wuyi_progress.play_progress(count, false)
		_wuyi_progress_count = count
	_wuyi_progress.set_clickable(not _targetable)


func set_wuyi_portrait_motion(visible_fx: bool, animate: bool) -> void:
	if not _wuyi_frame_active or not visible_fx:
		if _wuyi_frame_particles != null:
			_wuyi_frame_particles.hide()
			_wuyi_frame_particles.queue_free()
			_wuyi_frame_particles = null
		return
	if _wuyi_frame_particles == null and not _wuyi_frame_missing:
		var effect := WuyiFrame.new()
		var frame: Sprite2D = paper._frame
		var box := frame.get_rect()
		if not effect.begin(Rect2(frame.position + box.position, box.size)):
			effect.free()
			_wuyi_frame_missing = true
			return
		_wuyi_frame_particles = effect
		_origin.add_child(effect)
		_origin.move_child(effect, frame.get_index() + 1)
	if _wuyi_frame_particles != null:
		_wuyi_frame_particles.set_process(animate)


func set_fuji_portrait_motion(visible_fx: bool, animate: bool) -> void:
	if visible_fx and _fuji_portrait_water == null and not _fuji_portrait_water_missing:
		var effect := FujiPortraitWater.new()
		if not effect.begin(PC_PIVOT - _rest_position, animate):
			effect.free()
			_fuji_portrait_water_missing = true
			return
		_fuji_portrait_water = effect
		# Source layer 62: above face/equipment, underneath target interaction.
		# Keep it inside the seat's draw order, not above table overlays.
		_origin.add_child(effect)
		if _target_swords != null:
			_origin.move_child(effect, _target_swords.get_index())
	if _fuji_portrait_water != null:
		_fuji_portrait_water.present(visible_fx, animate)


func set_flame_motion(animate: bool) -> void:
	if _flame_motion != animate:
		_flame_motion = animate
		_sync_flames()
		_sync_target_cues()
		_sync_yinzhan_eye()


func set_target_cues(allowed: bool, use_target: bool, sequence: int, source_sequence: int) -> void:
	if _target_cues_allowed == allowed and _red_active == use_target \
		and _red_sequence == sequence and _source_sequence == source_sequence:
		return
	if use_target and _red_sequence != sequence and _use_red != null:
		# PlayerView replaces the previous mask when even the same seat
		# is targeted by a new public action.
		_use_red.present(false, false)
	if source_sequence >= 0 and _source_sequence != source_sequence and _use_violet != null:
		_use_violet.present(false, false)
	_source_sequence = source_sequence
	_target_cues_allowed = allowed
	_red_active = use_target
	_red_sequence = sequence if use_target else -1
	_sync_target_cues()


func present_drag_target(state: DragTarget) -> void:
	if _drag_target == state:
		return
	_drag_target = state
	if state == DragTarget.UNAVAILABLE and _drag_unavailable == null:
		# PlayerView.lua:321–326 and 7749. Same original gray sprite used
		# by the ask view, with its Cocos y-up anchor translated.
		_drag_unavailable = Sprite2D.new()
		_drag_unavailable.name = "DragTargetUnavailable"
		_drag_unavailable.texture = preload("res://assets/local/original_pc/hit/ask-mask.png")
		_drag_unavailable.position = PC_PIVOT - _rest_position + Vector2(13, -15)
		_origin.add_child(_drag_unavailable)
		_origin.move_child(_drag_unavailable, _turnover.get_index())
	_sync_target_cues()
	_sync_flames()


func present_sha_distance(blocked: bool) -> void:
	if _sha_distance_blocked == blocked:
		return
	_sha_distance_blocked = blocked
	if blocked and _sha_distance_mask == null:
		# PlayerView.lua:321–326,1078–1088; OtherPlayerView.lua:632–634.
		# The text sits at the separate face pivot, not the gray sprite's center.
		_sha_distance_mask = Sprite2D.new()
		_sha_distance_mask.name = "SourceShaDistanceMask"
		_sha_distance_mask.texture = preload("res://assets/local/original_pc/hit/ask-mask.png")
		_sha_distance_mask.position = PC_PIVOT - _rest_position + Vector2(13, -15)
		_origin.add_child(_sha_distance_mask)
		_origin.move_child(_sha_distance_mask, _turnover.get_index())
		var tip := Label.new()
		tip.name = "SourceShaDistanceTip"
		tip.text = "距\n离\n不\n够"
		tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tip.z_index = 10
		tip.add_theme_font_override(&"font", Paper.NAME_FONT)
		tip.add_theme_font_size_override(&"font_size", 22)
		tip.add_theme_color_override(&"font_color", Color("#fff7a0"))
		tip.add_theme_color_override(&"font_outline_color", Color("#851f1f"))
		tip.add_theme_constant_override(&"outline_size", 2)
		tip.add_theme_constant_override(&"line_spacing", -5)
		_sha_distance_mask.add_child(tip)
		tip.reset_size()
		tip.position = Vector2(-13, 15 - tip.size.y * 0.5)
	_sync_target_cues()


func _sync_target_cues() -> void:
	var allowed := _target_cues_allowed and is_visible_in_tree()
	var skill_cue := _skill_aim and _skill_eligible and (not _skill_single or _picked)
	var swords := skill_cue if _skill_aim else (_targetable and not _picked)
	if _drag_target != DragTarget.NONE:
		swords = _drag_target == DragTarget.ELIGIBLE
	if _target_swords != null:
		_target_swords.present(allowed and swords, _flame_motion, 20)
	if _drag_unavailable != null:
		_drag_unavailable.visible = allowed and _drag_target == DragTarget.UNAVAILABLE
	if _sha_distance_mask != null:
		_sha_distance_mask.visible = allowed and _sha_distance_blocked and not _targetable \
			and _drag_target == DragTarget.NONE
	var red := _red_active or (skill_cue and not _skill_single)
	if _use_red != null:
		_use_red.present(allowed and red, _flame_motion, 20)
	if _use_violet != null:
		_use_violet.present(allowed and _source_sequence >= 0 and not red, _flame_motion, 20)


func set_skill_aim(active: bool, eligible: bool, one_selected: bool) -> void:
	if not active and not _skill_aim: return
	_skill_aim = active
	_skill_eligible = eligible
	_skill_single = one_selected
	# Only shade the face: frames, health, identity and the selected outline keep their own colors.
	_portrait.self_modulate = Color("#797979") if active and eligible and one_selected and not _picked else Color.WHITE
	_sync_target_cues()


func _sync_flames() -> void:
	if _flames == null:
		return
	_flames.visible = _has_seat_face()
	var animate := _flame_motion and is_visible_in_tree()
	_update_flame(_turn_flame, _active, animate)
	var picked := _picked if _drag_target == DragTarget.NONE else (_target_cues_allowed and _drag_target == DragTarget.HIT)
	_update_flame(_picked_flame, picked, animate)


func _update_flame(sprite: AnimatedSprite2D, shown: bool, animate: bool) -> void:
	sprite.visible = shown
	if shown and animate:
		if not sprite.is_playing():
			sprite.play()
	elif sprite.is_playing():
		# Stop hidden loops and retain a readable first frame in reduced/off.
		sprite.stop()


func _has_seat_face() -> bool:
	return not _hero_id.is_empty() or (country_faces != null and country_faces.visible)


func _paint_ring() -> void:
	_sync_target_cues()
	if not _has_seat_face():
		return
	_sync_flames()
	# Selection and active-turn feedback belong to the retail animations.
	# Do not draw a second fabricated rectangular highlight when the pointer is over a general.
	_highlight.hide()
