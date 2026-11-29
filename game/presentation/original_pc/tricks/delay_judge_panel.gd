extends Control
## UIDelayJudgeSkillDlg: an original trick and an independent judgment slot.
## The panel accepts public pending/result data, never a top-deck prediction.

const Tile := preload("res://presentation/original_pc/hand/card_tile.gd")
const Art := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const Sweep := preload("res://presentation/original_pc/table/static_skin_switch.gd")
const C := preload("res://content/identity_catalog.gd")
const Sheet := preload("res://assets/local/original_pc/harvest/harvest_atlas.gd")
const BACK := preload("res://assets/local/original_pc/response/banner.png")
const TITLE_PLATE := preload("res://assets/local/original_pc/response/vertical-label.png")
const DESIGN := Vector2(655, 223)
const HOLD := 2.0

signal arrangement_changed

var _trick: Tile
var _judged: Tile
var _old_face: Tile
var _clip: Control
var _wipe: Sweep
var _wipe_progress := 0.0
var _judge_slot := Rect2()
var _revealed := {}
var _pending_frame := -1
var _results: Array[Dictionary] = []
var _trick_well: TextureRect
var _well: TextureRect
var _title_plate: TextureRect
var _portrait: TextureRect
var _portrait_plate: TextureRect
var _rail: Label
var _caption: Label
var _rules: Label
var _earlier: Label
var _banner: TextureRect
var _tiny: SystemFont
var _seen := -1
var _at_revision := -1
var _covered := false
var _pending := false
var _animated := false
var _effective := false
var _outcome := ""
var _full_line := ""
var _short_line := ""
var _held_verdict := PackedStringArray()
var _seat_name := ""
var _card_face := {}
var _earlier_text := ""
var _movement: Timer
var _effect: Node2D
var _check: Node2D
var _cross: Node2D
var _mark_waiting := false


func _ready() -> void:
	z_index = 3
	mouse_filter = MOUSE_FILTER_IGNORE
	mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	var fill := AtlasTexture.new()
	fill.atlas = BACK
	fill.region = Rect2(100, 72, 1100, 25)
	fill.filter_clip = true
	_banner = _picture("DelayedDialogBacking", fill)
	_banner.self_modulate.a = 1.0
	_tiny = SystemFont.new()
	_tiny.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "PingFang SC"])
	_tiny.font_weight = 600
	_title_plate = _picture("TitleBacking", TITLE_PLATE)
	_trick_well = _picture("TrickWell", _atlas(&"game_skill_cardbg"))
	_well = _picture("JudgmentWell", _trick_well.texture)
	_portrait_plate = _picture("JudgeOwnerBacking", _atlas(&"game_skill_cha_bg"))
	_portrait = _picture("JudgeOwner", null)
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_rail = _label("DelayedTitle", "判\n定\n结\n果")
	_rail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rail.add_theme_constant_override("line_spacing", -3)
	_caption = _label("DelayedOutcome", "")
	_rules = _label("DelayedRules", "")
	_earlier = _label("PreviousDelayedOutcome", "")
	_trick = Tile.new()
	_judged = Tile.new()
	for t in [_trick, _judged]:
		add_child(t)
	_clip = Control.new()
	_clip.name = "RetrialClip"
	_clip.clip_contents = true
	add_child(_clip)
	_old_face = Tile.new()
	_clip.add_child(_old_face)
	_clip.hide()
	_movement = Timer.new()
	_movement.one_shot = true
	add_child(_movement)
	_movement.timeout.connect(_next_result)
	hide()


func _atlas(key: StringName) -> Texture2D:
	var crop := AtlasTexture.new()
	crop.atlas = Sheet.TEXTURE
	crop.region = Rect2(Sheet.REGIONS[key])
	crop.filter_clip = true
	return crop


func _picture(key: String, texture: Texture2D) -> TextureRect:
	var picture := TextureRect.new()
	picture.name = key
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(picture)
	return picture


func _label(key: String, content: String) -> Label:
	var row := Art.caption(content, 24, Color("#f1dec0"))
	row.name = key
	row.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.clip_text = true
	add_child(row)
	return row


func pending(data: Dictionary, who: String, head: Texture2D, earlier: Dictionary = {}, animate := false) -> void:
	var frame := int(data.frame)
	if not _pending or _pending_frame != frame:
		_stop_motion()
		_stop_wipe()
		_revealed = {}
		_results.clear()
	_pending = true
	_pending_frame = frame
	_effective = false
	_animated = false
	_movement.stop()
	_show_subject(data.card, who, head)
	_describe_earlier(earlier)
	var face: Dictionary = data.get("revealed", {})
	_show_judged(face, animate)
	if face.is_empty():
		_outcome = "waiting"
		_full_line = "%s · %s" % [who, "无懈结算中" if data.negated else "等待判定"]
		_short_line = "将失效 · 待无懈" if data.negated else "待判定 · 未翻牌"
	else:
		_outcome = "revealed"
		_short_line = "%s · 判定中" % _face_rank(face)
		_full_line = "%s · %s" % [who, _short_line]
	accessibility_name = C.card_name(_card_face.type) + "：" + _full_line + _earlier_text
	_render()


func show_results(entries: Array[Dictionary], animate: bool, revision: int) -> void:
	if not animate:
		_results.clear()
		var last: Dictionary = entries.back()
		result(last.event, last.name, last.portrait, false, revision, last.prior, last.next)
		return
	var after := _seen if _results.is_empty() else int(_results.back().event.seq)
	for entry: Dictionary in entries:
		if int(entry.event.seq) > after:
			entry.revision = revision
			_results.append(entry)
			after = int(entry.event.seq)
	if _movement.is_stopped() and (_wipe == null or _pending) and not _results.is_empty():
		_next_result()


func _next_result() -> void:
	if _results.is_empty():
		clear_display()
		return
	var next: Dictionary = _results.pop_front()
	result(next.event, next.name, next.portrait, true, int(next.revision), next.prior, next.next)
	arrangement_changed.emit()


func result(event: Dictionary, who: String, head: Texture2D, animate: bool, revision: int,
		earlier: Dictionary = {}, next_name := "") -> void:
	var seq := int(event.seq)
	if seq <= _seen:
		return
	_seen = seq
	var same_subject := _pending and _pending_frame == int(event.frame)
	if not same_subject:
		_stop_wipe()
		_revealed = {}
	_pending = false
	_pending_frame = -1
	_at_revision = revision
	_animated = animate
	_stop_motion()
	_show_subject(event.trick, who, head)
	_describe_earlier(earlier)
	var flipped: bool = event.kind == "judge"
	_effective = bool(event.get("effective", false))
	_outcome = "skip" if _effective else ("no_effect" if flipped else String(event.kind))
	var face: Dictionary = event.get("shown", {})
	_show_judged(face if flipped else {}, animate)
	var rank := _face_rank(face) if flipped else ""
	if _card_face.type == "shandian":
		var retained := int(event.get("next_seat", -1)) == int(event.get("target", event.actor))
		_lightning_result(who, rank, retained, next_name)
	else:
		_phase_result(who, rank)
	if animate:
		if _wipe == null:
			_movement.start(HOLD)
		else:
			_held_verdict = PackedStringArray([_full_line, _short_line])
			_full_line = "%s · 判定中" % who
			_short_line = "判定中"
		if flipped:
			_effect = _effect_for(_effective)
			_mark_waiting = true
	accessibility_name = C.card_name(_card_face.type) + "：" + _full_line + _earlier_text
	_render()


func _face_rank(face: Dictionary) -> String:
	return "%s%s" % [C.SUITS[face.suit], C.RANKS[face.rank]]


func _show_judged(face: Dictionary, animate: bool) -> void:
	if face.is_empty():
		_stop_wipe()
		_revealed = {}
		_judged.hide()
		return
	# The current public face may be published by a retrial decision and
	# then repeated by its result. Do not restart an in-progress clip.
	if _revealed.get("id") != face.id or _revealed.get("suit") != face.suit \
			or _revealed.get("rank") != face.rank or not _judged.visible:
		var changed_card := not _revealed.is_empty() and int(_revealed.id) != int(face.id)
		if animate and changed_card:
			_start_wipe(_revealed)
		_judged.setup(face, false, false, false, true)
		_judged.name = "DelayedJudgeMaterial"
	_revealed = face
	_judged.show()


func _start_wipe(previous: Dictionary) -> void:
	_stop_wipe()
	_old_face.setup(previous, false, false, false, true)
	_wipe_progress = 0.0
	_clip.show()
	_wipe = Sweep.new()
	_wipe.sweep_height = Tile.FACE.y
	_wipe.sweep_duration = 0.5
	_wipe.sweep_changed.connect(_wipe_changed)
	_wipe.finished.connect(func() -> void:
		_wipe = null
		_clip.hide()
		_release_verdict()
		if not _pending and _animated:
			_movement.start(HOLD)
		_render()
		arrangement_changed.emit())
	_position_wipe()
	add_child(_wipe)


func _wipe_changed(progress: float) -> void:
	_wipe_progress = progress
	_clip.size.y = _judge_slot.size.y * (1.0 - progress)


func _position_wipe() -> void:
	if _wipe == null:
		return
	var unit := _judge_slot.size.x / Tile.FACE.x
	_clip.position = _judge_slot.position
	_clip.size.x = _judge_slot.size.x
	_wipe_changed(_wipe_progress)
	_old_face.set_slot(Vector2.ZERO, _judge_slot.size.x, unit)
	_wipe.position = _judge_slot.position + _judge_slot.size * Vector2(0.5, 1.0)
	_wipe.scale = Vector2.ONE * unit


func _stop_wipe() -> void:
	if _wipe != null:
		_wipe.hide()
		_wipe.set_process(false)
		_wipe.queue_free()
		_wipe = null
	_clip.hide()
	_release_verdict()


func _release_verdict() -> void:
	if _held_verdict.is_empty():
		return
	_full_line = _held_verdict[0]
	_short_line = _held_verdict[1]
	_held_verdict.clear()
	accessibility_name = C.card_name(_card_face.type) + "：" + _full_line + _earlier_text


func _lightning_result(who: String, rank: String, retained: bool, next_name: String) -> void:
	if _effective:
		_outcome = "hit"
		_full_line = "%s · %s\n受到3点雷电伤害" % [who, rank]
		_short_line = "%s · 3点雷伤" % rank
		return
	var cause := rank
	if cause.is_empty():
		cause = "无懈抵消" if _outcome == "nullified" else "未翻牌"
	var move := "本席下回合再判" if retained else "传给%s" % next_name
	_outcome = "retained" if retained else "transfer"
	_full_line = "%s · %s\n%s" % [who, cause, move]
	_short_line = "%s · %s" % [cause, move]


func _phase_result(who: String, rank: String) -> void:
	var phase := _skipped_phase(_card_face.type)
	match _outcome:
		"skip":
			_full_line = "%s · %s\n跳过%s阶段" % [who, rank, phase]
			_short_line = "%s · 跳过%s" % [rank, phase]
		"no_effect":
			_full_line = "%s · %s\n%s失效" % [who, rank, C.card_name(_card_face.type)]
			_short_line = "%s · %s失效" % [rank, C.DELAYED[_card_face.type].short]
		"nullified":
			_full_line = "%s · 无懈抵消\n未翻判定牌" % who
			_short_line = "无懈抵消 · 未翻牌"
		_:
			_full_line = "%s · 无牌可判" % who
			_short_line = "无牌可判"


func _skipped_phase(type: String) -> String:
	return C.PHASE_LABEL[C.DELAYED[type].skip_phase]


func _describe_earlier(entry: Dictionary) -> void:
	_earlier_text = ""
	if entry.is_empty():
		return
	var type: String = entry.trick.type
	var word := "无懈抵消" if entry.kind == "nullified" else "未翻牌"
	if type == "shandian":
		if entry.get("effective", false):
			word = "3点雷伤"
		else:
			var seat := int(entry.target) if entry.kind == "nullified" else int(entry.actor)
			word = "留至下回合" if int(entry.get("next_seat", -1)) == seat else "已传递"
	elif entry.kind == "judge":
		word = "跳过" + _skipped_phase(type) if entry.effective else "判定未生效"
	_earlier_text = "%s：%s" % [C.DELAYED[type].short, word]


func _show_subject(face: Dictionary, who: String, head: Texture2D) -> void:
	if _card_face != face:
		_card_face = face
		_trick.setup(face, false, false, false, true)
		_trick.name = "DelayedTrickMaterial"
	_seat_name = who
	_portrait.texture = head


func arrange(lane: Rect2, pixels: float, art_unit: float, center_y := -1.0) -> void:
	var band := lane.size.x * pixels < 380.0 or lane.size.y * pixels < 105.0
	var extent: Vector2
	var unit: float
	if band:
		extent = Vector2(minf(lane.size.x, 220.0 / pixels), minf(lane.size.y, 44.0 / pixels))
		unit = maxf(0.001, (extent.y - 6.0 / pixels) / Tile.FACE.y)
	else:
		unit = minf(art_unit, minf(lane.size.x / DESIGN.x, lane.size.y / DESIGN.y))
		extent = DESIGN * unit
	var preferred_y := center_y if center_y >= 0.0 else lane.get_center().y - (0.0 if band else 80.0 * unit)
	var mid := Vector2(lane.get_center().x, clampf(preferred_y,
		lane.position.y + extent.y * 0.5, lane.end.y - extent.y * 0.5))
	position = mid - extent * 0.5
	size = extent
	for c: Control in [_title_plate, _rail, _portrait_plate, _portrait, _rules]:
		c.visible = not band
	_earlier.visible = not band and not _earlier_text.is_empty()
	_set_rect(_banner, Rect2(Vector2.ZERO, extent))
	var card_span := Tile.FACE * unit
	var first := Vector2(3, 3) / pixels if band else Vector2(65, 21) * unit
	var second := first + Vector2(card_span.x + (4.0 / pixels if band else 23.0 * unit), 0)
	_trick.set_slot(first, card_span.x, unit)
	_judged.set_slot(second, card_span.x, unit)
	_judge_slot = Rect2(second, card_span)
	_position_wipe()
	_set_rect(_well, Rect2(second, card_span).grow(1.0 / pixels))
	_set_rect(_trick_well, Rect2(first, card_span).grow(1.0 / pixels))
	_well.visible = _pending or _outcome != ""
	_well.modulate.a = 1.0 if _judged.visible else 0.55
	if band:
		var x := second.x + card_span.x + 5.0 / pixels
		_caption.add_theme_font_override(&"font", _tiny)
		var title := _seat_name + " · " + String(C.DELAYED[_card_face.type].short) if _pending else C.card_name(_card_face.type)
		var line := "%s\n%s" % [title, _short_line]
		if not _earlier_text.is_empty():
			line += "\n" + _earlier_text
		_text(_caption, line,
			Rect2(x, 0, maxf(1, extent.x - x - 2.0 / pixels), extent.y), ceili(12.0 / pixels))
	else:
		_caption.add_theme_font_override(&"font", Art.FONT)
		_set_rect(_title_plate, Rect2(Vector2(11, 30) * unit, Vector2(42, 158) * unit))
		_text(_rail, _rail.text, _title_plate.get_rect(), roundi(26.0 * unit))
		_set_rect(_portrait_plate, Rect2(Vector2(407, 21) * unit, Vector2(53, 53) * unit))
		_set_rect(_portrait, Rect2(Vector2(413, 27) * unit, Vector2(41, 41) * unit))
		if _earlier.visible:
			_text(_earlier, _earlier_text, Rect2(Vector2(468, 27) * unit, Vector2(176, 38) * unit), roundi(21.0 * unit))
		_text(_caption, _full_line, Rect2(Vector2(407, 76) * unit, Vector2(236, 62) * unit), roundi(26.0 * unit))
		var rule := "♠♦♣：跳过出牌\n♥：乐不思蜀失效"
		match _card_face.type:
			"bingliang": rule = "♥♠♦：跳过摸牌\n♣：兵粮寸断失效"
			"shandian": rule = "♠2～9：3点雷伤\n其他：转移闪电"
		_text(_rules, rule, Rect2(Vector2(407, 143) * unit, Vector2(236, 68) * unit), roundi(24.0 * unit))
	if _effect != null:
		_effect.position = second + card_span * 0.5
		_effect.scale = Vector2.ONE * unit * Tile.FACE.x / 124.0
	_render()


func _effect_for(applies: bool) -> Node2D:
	var fx := _check if applies else _cross
	if fx == null:
		var path := "res://presentation/original_pc/response/check.tscn" if applies else "res://presentation/original_pc/response/judge_fail.tscn"
		fx = load(path).instantiate()
		fx.z_index = 1
		add_child(fx)
		fx.playback_finished.connect(func() -> void:
			if _animated and _effect == fx and visible:
				fx.show())
		if applies:
			_check = fx
		else:
			_cross = fx
	return fx


func _text(row: Label, content: String, box: Rect2, points: int) -> void:
	row.text = content
	var font := row.get_theme_font("font")
	var lines := content.split("\n")
	while points > 1 and (font.get_height(points) * lines.size() > box.size.y
			or not Array(lines).all(func(line: String) -> bool:
				return font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x <= box.size.x)):
		points -= 1
	row.add_theme_font_size_override("font_size", maxi(1, points))
	_set_rect(row, box)


func _set_rect(item: Control, box: Rect2) -> void:
	item.position = box.position
	item.size = box.size


func suppress(covered: bool, still: bool) -> void:
	_covered = covered
	if still or covered:
		if still:
			_animated = false
			_movement.stop()
			_results.clear()
		_stop_wipe()
		_stop_motion()
	_render()


func on_revision(revision: int) -> void:
	if not _animated and not _pending and _at_revision >= 0 and revision > _at_revision:
		clear_display()


func pending_ended() -> void:
	if _pending:
		clear_display()


func has_display() -> bool:
	return not _covered and (_pending or not _outcome.is_empty())


func _render() -> void:
	visible = has_display() and size.x > 1.0 and size.y > 1.0
	if visible and _wipe == null and _mark_waiting and _effect != null:
		_mark_waiting = false
		_effect.play_once()


func _stop_motion() -> void:
	if _effect != null:
		_effect.stop_and_hide()
	_effect = null
	_mark_waiting = false


func clear_display() -> void:
	var was_visible := has_display()
	_pending = false
	_pending_frame = -1
	_revealed = {}
	_results.clear()
	_outcome = ""
	_at_revision = -1
	_animated = false
	_movement.stop()
	_stop_wipe()
	_stop_motion()
	hide()
	if was_visible:
		arrangement_changed.emit()


func reset() -> void:
	_seen = -1
	clear_display()
