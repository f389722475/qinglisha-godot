extends Control
## Short-lived, input-transparent effects. No animation callback owns game state.

signal effect_spawned(kind: String, sequence: int)
const Prefs := preload("res://application/client_preferences.gd")
const Assets := preload("res://appearance/local_resources.gd")
const Art := preload("res://presentation/liuli/archived_materials.gd")
const C := preload("res://content/identity_catalog.gd")
const LIMIT_FULL := 10
const LIMIT_LITE := 4
const EFFECTS := ["draw", "use", "respond", "skill", "damage", "heal", "death", "nullified", "snatch_taken", "collateral_given"]
var _limit := LIMIT_FULL
var _glow: Dictionary = {}
var _card_back: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	clip_contents = true
	resized.connect(clear)
	Prefs.live().motion_changed.connect(clear)


func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()


const Cues := preload("res://presentation/public_battle_cues.gd")
static func is_plain_sha_damage(e:Dictionary)->bool: return Cues.is_plain_sha_damage(e)
static func is_wine_strike(e:Dictionary)->bool: return Cues.is_wine_strike(e)
static func original_pc_cues(events:Array[Dictionary])->Array[Dictionary]: return Cues.original_pc_cues(events)


func present(events: Array[Dictionary], arena: Control, fast: bool, original_pc := false) -> void:
	var quality: String = Prefs.live().motion
	if quality == "off":
		return
	var lite := fast or quality == "reduced"
	_limit = LIMIT_LITE if lite else LIMIT_FULL
	var visible: Array[Dictionary] = []
	for e in (original_pc_cues(events) if original_pc else events):
		if e.kind not in EFFECTS or (lite and e.kind in ["draw", "snatch_taken", "collateral_given"]):
			continue
		if original_pc and (Cues.is_card_hp_hit(e) or is_plain_sha_damage(e) or is_wine_strike(e)
				or (e.kind == "damage" and (e.get("card") == "shandian" or e.get("nature") in ["fire", "thunder"]))):
			continue # A native strike owns this effect, including reduced/fast suppression.
		if original_pc and e.kind == "heal":
			continue # Source recovery shares neither pulse nor particles with the default UI.
		if original_pc and e.kind == "use" and (e.get("card") in ["taoyuan", "shunshou", "jiedao", "huogong", "jiu"] or C.DELAYED.has(e.get("card"))):
			continue # The source motion component owns this, not the legacy pulse.
		if original_pc and (e.kind == "nullified"
				or (e.kind == "skill" and e.get("skill") == "bagua")
				or (e.kind == "respond" and (e.get("card") == "wuxie"
					or (e.get("card") == "shan" and e.get("virtual", false) and not e.has("shown"))))):
			continue # The original result/response paths own these, never a duplicate pulse.
		if e.kind == "draw":
			# Initial dealing and the first draw can arrive in one batch.
			# Merge only the visual cue so two identical flight paths don't overlap.
			var index := -1
			for i in range(visible.size()):
				if visible[i].kind == "draw" and visible[i].actor == e.actor:
					index = i
					break
			if index >= 0:
				var combined := e.duplicate()
				combined.amount += int(visible[index].amount)
				visible.remove_at(index)
				visible.append(combined)
				continue
		visible.append(e)
	for e in visible.slice(maxi(0, visible.size() - _limit)):
		if _animate(e, arena, lite, original_pc):
			effect_spawned.emit(e.kind, int(e.seq))


func _animate(event: Dictionary, arena: Control, lite: bool, native_played_row: bool) -> bool:
	var actor := int(event.get("actor", -1))
	var target := int(event.get("target", actor))
	var from: Rect2 = arena.effect_bounds("seat", actor)
	var onto: Rect2 = arena.effect_bounds("seat", target)
	match event.kind:
		"draw":
			var deck: Rect2 = arena.effect_bounds("deck")
			var hand: Rect2 = arena.effect_bounds("hand") if actor == 0 else from
			if _card_back == null:
				_card_back = Assets.get_local("liuli/board/cardback1.png") as Texture2D
			return _fly(event, _card_back, deck, hand, Rect2(), "+%d" % event.amount)
		"snatch_taken":
			if not native_played_row or (arena._view.replay and not arena._view.playing):
				return false
			# Even the local recipient's flight never paints a hidden face.
			var destination: Rect2 = arena.effect_bounds("hand") if actor == 0 else from
			return _fly(event, load("res://presentation/original_pc/hand/hand_art.gd").frame_texture(&"card0"),
				onto, destination, Rect2(), "")
		"collateral_given":
			if not native_played_row or (arena._view.replay and not arena._view.playing):
				return false
			var destination: Rect2 = arena.effect_bounds("hand") if target == 0 else onto
			var back: Texture2D = load("res://presentation/original_pc/hand/hand_art.gd").frame_texture(&"card0")
			return _fly(event, back, from, destination, Rect2(), C.card_name(event.shown.type))
		"use", "respond":
			var card := C.card_name(event.card)
			if lite or not event.has("shown") or (native_played_row and not arena.source_played_lane_readable()):
				return _pulse(event, from, card, "blue" if event.kind == "respond" else "orange", Color("#f6dfa7"), 0.21)
			if native_played_row:
				# The original PC row already moves this same card face.
				# Keep the established indication of who was targeted.
				if actor == target or not from.has_area() or not onto.has_area():
					return false
				var trace := _item(event)
				_add_target_line(trace, from.get_center(), onto.get_center())
				var fade := trace.create_tween()
				fade.tween_property(trace, ^"modulate:a", 0.0, 0.20).set_delay(0.20)
				fade.tween_callback(trace.queue_free)
				return true
			var pile: Rect2 = arena.effect_bounds("played")
			return _fly(event, Art.card_face(event.card), from, pile, onto if target != actor else Rect2(), "")
		"skill":
			return _pulse(event, from, event.get("skill_label", _skill_name(event.skill)), "orange", Color("#ffe5a0"), 0.32 if lite else 0.60)
		"damage":
			return _pulse(event, onto, "-%d" % event.amount, "red", Color("#fff1db"), 0.32 if lite else 0.56)
		"heal":
			return _pulse(event, onto, "+%d" % event.amount, "blue", Color("#bbffc0"), 0.32 if lite else 0.56)
		"death":
			return _pulse(event, from, "阵亡", "red", Color("#ffc59a"), 0.35 if lite else 0.70)
		"nullified":
			return _pulse(event, onto, "无懈可击", "blue", Color("#baeaff"), 0.30 if lite else 0.52)
	return false


func _item(event: Dictionary) -> Control:
	while get_child_count() >= _limit:
		var first := get_child(0)
		remove_child(first)
		first.queue_free()
	var node := Control.new()
	node.name = "Fx_%s_%d" % [event.kind, event.seq]
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(node)
	return node


func _fly(event: Dictionary, art: Texture2D, source: Rect2, destination: Rect2, target: Rect2, caption: String) -> bool:
	if art == null or not source.has_area() or not destination.has_area():
		return false
	var node := _item(event)
	var start := source.get_center()
	var finish := destination.get_center()
	if event.kind == "draw" and int(event.actor) == 0:
		finish.x = destination.position.x + minf(135.0, destination.size.x * 0.25)
	var bend := start.lerp(finish, 0.52) - Vector2(0.0, minf(size.y * 0.09, start.distance_to(finish) * 0.22))
	if target.has_area():
		_add_target_line(node, start, target.get_center())
	var ghost := _image(art)
	node.add_child(ghost)
	var width := clampf(size.y * (0.070 if event.kind == "draw" else 0.109), 49.0, 88.0)
	ghost.size = Vector2(width, width / art.get_size().aspect())
	ghost.position = start - ghost.size * 0.5
	ghost.pivot_offset = ghost.size * 0.5
	if not caption.is_empty():
		var label := _caption(caption, 20, Color("#fff0cd"), true)
		label.position = Vector2(0.0, ghost.size.y * 0.72)
		label.size = Vector2(ghost.size.x, 25.0)
		ghost.add_child(label)
	var tween := node.create_tween()
	tween.tween_method(func(t: float) -> void:
		ghost.position = start.bezier_interpolate(bend, finish.lerp(bend, 0.4), finish, t) - ghost.size * 0.5
		ghost.rotation = sin(t * PI) * (0.15 if finish.x > start.x else -0.15)
		ghost.scale = Vector2.ONE * lerpf(0.74, 1.02, t)
		node.modulate.a = clampf((1.0 - t) * 4.5, 0.0, 1.0)
	, 0.0, 1.0, 0.31 if event.kind == "draw" else 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(node.queue_free)
	return true


func _add_target_line(parent: Control, origin: Vector2, target: Vector2) -> void:
	var line := Line2D.new()
	line.antialiased = true
	line.width = 2.5
	line.default_color = Color(1.0, 0.74, 0.40, 0.52)
	line.points = PackedVector2Array([origin, origin.lerp(target, 0.54) - Vector2(0, 13), target])
	parent.add_child(line)


func _pulse(event: Dictionary, bounds: Rect2, text: String, tint: String, ink: Color, duration: float) -> bool:
	if not bounds.has_area():
		return false
	var node := _item(event)
	if not _glow.has(tint):
		_glow[tint] = Assets.get_local("battle/glow_" + tint + ".png")
	var art := _glow[tint] as Texture2D
	if art != null:
		var ring := _image(art)
		node.add_child(ring)
		ring.size = bounds.size / Vector2(0.68, 0.78)
		ring.position = bounds.get_center() - ring.size * 0.5
	var numeric: bool = event.kind in ["damage", "heal"]
	var label := _caption(text, 38 if numeric else 25, ink, numeric)
	node.add_child(label)
	label.size = Vector2(maxf(154.0, bounds.size.x * 1.22), 45)
	var anchor := bounds.position + bounds.size * Vector2(0.5, 0.68 if numeric else 0.56)
	label.position = anchor - label.size * 0.5
	var tween := node.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - minf(38.0, bounds.size.y * 0.24), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "modulate:a", 0.0, duration * 0.71).set_delay(duration * 0.29)
	tween.chain().tween_callback(node.queue_free)
	return true


func _image(texture: Texture2D) -> TextureRect:
	var node := TextureRect.new()
	node.texture = texture
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


func _caption(text: String, size_px: int, color: Color, numeric := false) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if numeric:
		# Legible counts even over a busy portrait; keep the themed font for skill names.
		label.add_theme_font_override("font", ThemeDB.fallback_font)
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("#20110be6"))
	label.add_theme_constant_override("outline_size", 5)
	return label


func _skill_name(skill: String) -> String:
	if C.CARDS.has(skill):
		return C.card_name(skill)
	return C.hero_skill_name(skill)
