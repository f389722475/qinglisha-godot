extends "res://presentation/seat_appearance.gd"
## Historical seat frame. Skin services are shared, its paint is not.
const S := preload("res://presentation/liuli/skin.gd")
var _painted_hp := -1
var _sidi_tip:TextureRect

func show_sidi_subject(enabled:bool)->void:
	if not enabled:
		if _sidi_tip!=null:_sidi_tip.hide()
		return
	if _sidi_tip==null:
		var path:="res://assets/local/original_pc/sidi_tip/paiju_txt_957.png"
		if not ResourceLoader.exists(path):return
		_sidi_tip=TextureRect.new()
		_sidi_tip.name="SidiSubject"
		_sidi_tip.mouse_filter=Control.MOUSE_FILTER_IGNORE
		_sidi_tip.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		_sidi_tip.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_sidi_tip.texture=load(path)
		add_child(_sidi_tip)
		_sidi_tip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_sidi_tip.anchor_left=0.39;_sidi_tip.anchor_right=0.71
		_sidi_tip.anchor_top=0.12;_sidi_tip.anchor_bottom=0.88
	_sidi_tip.show()


func _ready() -> void:
	S.bind(self)
	Prefs.live().skin_changed.connect(_on_skin_changed)


func show_empty(role: String = "", local: bool = false) -> void:
	display_dynamic("", false)
	_hero_id = ""
	_portrait.hide()
	$FactionRail.hide()
	$Name.hide()
	$Equipment.hide()
	$Defeat.hide()
	$RankFrame.hide()
	$TurnGlow.hide()
	$TargetGlow.hide()
	$TurnTag.hide()
	$PickFrame.hide()
	$SwapMark.hide()
	$Count.visible = not local
	$Count/Number.text = ""
	$Identity.texture = S.ui_texture("role.%s" % ("cai" if role.is_empty() else role))
	$Identity.show()
	$DuelRole.hide()
	_show_hp(0, 0)
	disabled = true


func show_candidate(hero: String, profile := {}) -> void:
	var info: Dictionary = C.HEROES[hero] if profile.is_empty() else profile
	_show_portrait(hero, info, "preview")
	$Identity.hide()
	$DuelRole.hide()
	$Count.hide()
	$TurnTag.hide()
	$RankFrame.hide()
	$PickFrame.show()
	$SwapMark.hide()
	$Equipment.hide()
	_show_hp(info.hp, info.hp)
	disabled = false
	tooltip_text = "%s · %s\n%s" % [info.name, info.skill_name, info.desc]


func show_player(p: Dictionary, active: bool, can_target: bool, target: bool, local: bool, phase: String, order_label: String = "") -> void:
	var info := C.player_profile(p)
	var dead := not bool(p.alive)
	_show_portrait(p.hero, info)
	(_portrait.material as ShaderMaterial).set_shader_parameter("defeated", dead)
	$RankFrame.texture = frame_overrides.get(p.hero, S.ui_texture("hero.rank_frame")) as Texture2D
	$RankFrame.visible = not dead
	$PickFrame.hide()
	$SwapMark.hide()
	$Count.visible = not local and not dead
	$Count/Number.text = str(p.hand_count)
	$Identity.visible = order_label.is_empty()
	$DuelRole.visible = not order_label.is_empty()
	$DuelRole.text = order_label
	$Identity.texture = S.ui_texture("role.%s" % ("cai" if String(p.role).is_empty() else p.role))
	$Defeat.visible = dead
	if dead:
		$Defeat.texture = S.ui_texture("defeat.%s" % ("player" if not order_label.is_empty() or String(p.role).is_empty() else p.role))
	_show_hp(maxi(0, int(p.hp)), int(p.max_hp))

	var equipment: Array[String] = []
	for slot in ["weapon", "armor"]:
		if not p[slot].is_empty():
			equipment.append(("⚔ " if slot == "weapon" else "◈ ") + C.card_name(p[slot].type))
	$Equipment.text = "\n".join(equipment)
	$Equipment.visible = not equipment.is_empty() and not dead
	$TurnGlow.visible = active and not dead
	$TurnTag.visible = active and not local and not dead
	$TurnTag/Caption.text = "%s  思考中…" % phase
	$TargetGlow.visible = can_target or target
	$TargetGlow.self_modulate.a = 1.0 if target else 0.52
	disabled = not can_target
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_target else Control.CURSOR_ARROW
	var description := NativeSkillText.describe(info) if info.has("spell_ids") else "%s：%s" % [info.skill_name, info.get("desc", "")]
	tooltip_text = "%s · %s · %d/%d\n%s" % [
		info.name, C.ROLE_LABEL.get(p.role, "暗置") if order_label.is_empty() else order_label, p.hp, p.max_hp, description
	]


func _show_portrait(hero: String, info: Dictionary, style := "arena") -> void:
	if hero != _hero_id:
		display_dynamic("", false)
	_hero_id = hero
	_update_portrait()
	_portrait.show()
	var camp: String = CAMPS.get(info.faction, "")
	$FactionRail.texture = S.ui_texture("faction.%s.%s" % [style, camp]) if camp in ["wei", "shu", "wu"] else null
	$FactionRail.show()
	$Name.text = ("群\n" if camp == "qun" else "") + "\n".join(String(info.name).split(""))
	$Name.show()


func _show_hp(hp: int, capacity: int) -> void:
	var rail: VBoxContainer = $Health
	if _painted_hp == hp and rail.get_child_count() == capacity:
		return
	_painted_hp = hp
	while rail.get_child_count() > capacity:
		var extra := rail.get_child(-1)
		rail.remove_child(extra)
		extra.queue_free()
	var state := 1 if hp > 2 else (2 if hp == 2 else 3)
	for i in range(capacity):
		var filled := capacity - 1 - i < hp
		var slot := "hp.%d" % (state if filled else 4)
		var image := rail.get_child(i) as TextureRect if i < rail.get_child_count() else null
		if image == null:
			image = S.image(slot, Vector2(13, 13))
			rail.add_child(image)
		elif image.get_meta("ui_texture") != slot:
			image.set_meta("ui_texture", slot)
			image.texture = S.ui_texture(slot)
		image.self_modulate = Color.WHITE if filled else Color(0.30, 0.30, 0.29, 0.72)
