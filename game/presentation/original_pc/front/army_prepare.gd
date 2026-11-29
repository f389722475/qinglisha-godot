extends Control
## Local Army8 preparation. Nothing here selects generals, starts a kernel
## or knows a seed/hidden role. Completion means local assets are prepared,
## not that eight remote players got matched.
signal canceled
signal prepared

const Ui := preload("res://presentation/original_pc/front/army_opening_ui.gd")
const Art := preload("res://appearance/local_resources.gd")
const Prefs := preload("res://application/client_preferences.gd")
const WaitParticles := preload("res://presentation/original_pc/front/army_wait_particles.gd")
const Tips := preload("res://presentation/original_pc/front/waiting_tips.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const Hud := preload("res://presentation/original_pc/hud/hud_art.gd")
const Lobby := preload("res://application/lobby_catalog.gd")
const NativeFaces := preload("res://appearance/pc_general_faces.gd")
const PROFILE_ART := "res://assets/local/original_pc/demo_integration/"
const PROFILE_EXTENT := Vector2(178, 272)
const U := preload("res://presentation/original_pc/layout.gd")
const BASE := "original_pc/army_wait/"
const BOARD := "original_pc/board_surface/table_19_1.jpg"
const BACK := "original_pc/player/portrait_default.png"
const FRAME := "original_pc/army_draft/game_chr_bk.png"
const DESIGN := Vector2(1334,750)
# Hold only the offline presentation when the real assets are already ready.
const MIN_PREPARING_MS := 1250
const TIP_BAND := 47.0
const SEAT_STAGGER := 0.2 # WaitScene:755,958.
const SEAT_MOVE := 0.2 # WaitScene:756,931.

var seat_count := 0
var local_seat := 0
var local_profile_card: Dictionary = {}
var stage := "preparing"
var _background := TextureRect.new()
var _match_caption := Control.new()
var _tip: Label
var _tips := Tips.new()
var _back_corner: TextureRect
var _count := HBoxContainer.new()
var _digits: Array[Texture2D] = []
var _seconds_drawn := -1
var _since := -1
var _back := TextureButton.new()
var _audio := AudioStreamPlayer.new()
var _clip: Node2D
var _timeline: AnimationPlayer
var _lineup: Array[Control] = []
var _lineup_layer: Control
var _reveal_tween: Tween
var _resources: Dictionary[String, Resource] = {}


## Added above the existing picker after the anonymous lineup. This is a
## per-viewer caption, not an array of seat roles or a real pending lord pick.
class IdentityHint extends Control:
	const ROLE_NAMES := {"zhu":"主公", "zhong":"忠臣", "fan":"反贼", "nei":"内奸"}
	var self_role := ""
	var lord_seat := -1
	var _label := Label.new()

	func _ready() -> void:
		name = "ArmyIdentityHint"
		mouse_filter = MOUSE_FILTER_IGNORE
		_label.name = "LocalIdentityAndPublicLord"
		_label.mouse_filter = MOUSE_FILTER_IGNORE
		_label.text = "我（%s）　主公：%d 号位" % [ROLE_NAMES.get(self_role, ""), lord_seat + 1]
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_label.add_theme_font_override(&"font", Hud.FONT)
		_label.add_theme_font_size_override(&"font_size", 19)
		_label.add_theme_color_override(&"font_color", Color("#efcca2"))
		_label.add_theme_color_override(&"font_outline_color", Color("#312a29"))
		_label.add_theme_constant_override(&"outline_size", 3)
		add_child(_label)
		_label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		accessibility_name = _label.text


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	_background.texture = Art.get_local(BOARD)
	_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_background.mouse_filter = MOUSE_FILTER_IGNORE
	U.fit(_background, self)
	_match_caption.name = "NativeMatchingCaption"
	_match_caption.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_match_caption)
	Ui.art(_match_caption,"MatchingWord",Ui.KIT+"table_matching.png",Rect2(0,0,140,59))
	_match_caption.add_child(_count)
	_count.position = Vector2(140,4)
	_count.add_theme_constant_override("separation",-8)
	_count.mouse_filter = MOUSE_FILTER_IGNORE
	for n in 10:
		_digits.append(Art.get_local(Ui.KIT+"levelnums/level_num%d.png"%n) as Texture2D)
	_tip=Ui.label(self,"NativeWaitTip",Tips.WAITING,24,Rect2(),Color8(228,212,153))
	_tip.add_theme_constant_override("outline_size",0)
	_tip.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_tip.hide()
	_match_caption.hide()
	_back_corner=Ui.art(self,"NativeWaitBackCorner","original_pc/front/lobby/ui/pub_corner_bg.png",Rect2(0,0,214,134))
	_back_corner.flip_v=true
	_back.name = "CancelArmyPreparation"
	_back.accessibility_name = "取消本地准备"
	_back.texture_normal = Art.get_local("original_pc/front/pubbtn_back.png")
	_back.ignore_texture_size = true
	_back.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_back.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_back.pressed.connect(_cancel)
	add_child(_back)
	# Label fallback remains a real hit target in source-only checkouts.
	if _back.texture_normal == null:
		var label := Label.new()
		_style_label(label, 20)
		label.text = "返回"
		U.fit(label, _back)
	_audio.name = "PreparationSound"
	add_child(_audio)
	Prefs.live().motion_changed.connect(_motion_changed)
	Prefs.live().audio_changed.connect(_audio_level)
	resized.connect(_arrange)
	_arrange()
	_begin.call_deferred()


func _begin() -> void:
	# A replay replaces this page during the same event; no animation or
	# sound is started until the preparation page has had a real frame.
	if not is_inside_tree() or stage != "preparing":
		return
	await get_tree().process_frame
	if not is_inside_tree() or stage != "preparing":
		return
	_since = Time.get_ticks_msec()
	_match_caption.show()
	_tips.start(Tips.CARD_TIPS.size())
	_tip.show()
	_update_seconds()
	if Prefs.live().motion == "full":
		if _mount_clip("preparing"):
			_play_cue("pipei1")
	await get_tree().process_frame
	if not is_inside_tree() or stage != "preparing":
		return
	var paths := PackedStringArray()
	for relative: String in [BOARD, BACK, FRAME, "original_pc/army_draft/game_chr_bg_selectable.png",
			"original_pc/army_draft/game_sel_chr_list_header.png", "original_pc/army_draft/change_chr_free.png"]:
		paths.append(Art.path_for(relative))
	Loads.live().prepare(paths, _assets_ready)


func _assets_ready(resources: Dictionary[String, Resource]) -> void:
	if not is_inside_tree() or stage != "preparing":
		return
	_resources = resources # Hold until the actual chooser mounts.
	if _clip != null and Prefs.live().motion == "full":
		var remaining := MIN_PREPARING_MS - (Time.get_ticks_msec() - _since)
		if remaining > 0:
			await get_tree().create_timer(remaining / 1000.0).timeout
			if not is_inside_tree() or stage != "preparing": return
	_update_seconds()
	stage = "ready_motion"
	# WaitScene changes the wheel and hides its counter, not the scene-level tips.
	_match_caption.hide()
	_back.hide()
	_back_corner.hide()
	_unmount_clip()
	if Prefs.live().motion == "full" and _mount_clip("ready"):
		_play_cue("pipei2")
		# Original WaitScene:223–225 lays out the seats at the authored End.
		_timeline.animation_finished.connect(_reveal, CONNECT_ONE_SHOT)
	else:
		_reveal(&"")


func _mount_clip(clip_name: String) -> bool:
	var art := Art.get_local(BASE + clip_name + ".tscn") as PackedScene
	if art == null:
		return false
	_clip = art.instantiate() as Node2D
	_clip.name = "NativeWait_" + clip_name
	_timeline = _clip.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if _timeline == null or not _timeline.has_animation(&"native"):
		_clip.queue_free()
		_clip = null
		_timeline = null
		return false
	add_child(_clip)
	move_child(_clip, 1)
	_arrange()
	_timeline.play(&"native")
	_timeline.advance(0.0)
	if clip_name == "preparing":
		var particles := WaitParticles.new()
		if not particles.attach(_clip):
			particles.free()
	return true


func _unmount_clip() -> void:
	if _timeline != null:
		_timeline.stop()
		_timeline = null
	if _clip != null:
		remove_child(_clip)
		_clip.queue_free()
		_clip = null


func _audio_level() -> void:
	_audio.volume_linear = Prefs.live().audio_level("effects") / 100.0
	if _audio.volume_linear <= 0:
		_audio.stop()


func _play_cue(key: String) -> void:
	_audio.stop()
	_audio_level()
	if _audio.volume_linear <= 0:
		return
	var stream := Art.get_local(BASE + key + ".mp3") as AudioStreamMP3
	if stream == null:
		return
	var local := stream.duplicate() as AudioStreamMP3
	local.loop = key == "pipei1"
	_audio.stream = local
	_audio.play()


func _reveal(_clip_name: StringName) -> void:
	if stage != "ready_motion":
		return
	stage = "lineup"
	_audio.stop()

	_lineup_layer = Control.new()
	_lineup_layer.name = "AnonymousLineup"
	_lineup_layer.mouse_filter = MOUSE_FILTER_IGNORE
	_lineup_layer.clip_contents = true
	U.fit(_lineup_layer, self)
	_lineup_layer.offset_bottom = -TIP_BAND
	# WaitScene passes TableSeatUI a player profile, not a battle selection.
	# Only the local account has a saved avatar/name; AI has no rank or profile.
	var frame := _profile_texture("table_bg_seat.png")
	var info := _profile_texture("table_userinfo_bg.png")
	var avatar := str(local_profile_card.get("avatar", ""))
	var own_face: Texture2D
	if Lobby.heads().has(avatar):
		own_face = Art.get_local(NativeFaces.relative(int(avatar))) as Texture2D
		if own_face == null: own_face = Lobby.face(avatar)
	var hidden := Art.get_local(BACK) as Texture2D
	for index: int in seat_count:
		var card := Control.new()
		card.name = "LocalLineupSeat%d" % index
		card.mouse_filter = MOUSE_FILTER_IGNORE
		_lineup_layer.add_child(card)
		_lineup.append(card)
		var body := Control.new()
		body.name = "ProfileCard"
		body.size = PROFILE_EXTENT
		body.clip_contents = true
		body.mouse_filter = MOUSE_FILTER_IGNORE
		card.add_child(body)
		Ui.art(body, "NativeSeatFrame", "", Rect2(Vector2.ZERO, PROFILE_EXTENT)).texture = frame if frame != null else Art.get_local(FRAME)
		var has_profile := index == local_seat and own_face != null
		var face := Ui.art(body, "ProfilePortrait" if has_profile else "AnonymousBack", "", Rect2(20, 0, 138, 253))
		face.texture = own_face if has_profile else hidden
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if info != null: Ui.art(body, "NativeProfilePlate", "", Rect2(10, 151, 158, 112)).texture = info
		var nickname := str(local_profile_card.get("nickname", "")) if has_profile else ""
		var label := Ui.label(body, "ProfileName", nickname if not nickname.is_empty() else (
			"%d号  %s" % [index + 1, "我" if index == local_seat else "AI"]), 20, Rect2(12, 218, 154, 46))
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		card.accessibility_name = label.text
	move_child(_tip, -1) # The scene tip must remain above every sliding card.
	_arrange()
	if Prefs.live().motion != "full" or _clip == null:
		_finish_lineup()
		return
	var length := SEAT_STAGGER * (seat_count - 1) + SEAT_MOVE
	_animate_lineup(0.0)
	_reveal_tween = create_tween()
	_reveal_tween.tween_method(_animate_lineup, 0.0, length, length)
	_reveal_tween.tween_callback(_finish_lineup)


static func _profile_texture(file: String) -> Texture2D:
	var path := PROFILE_ART + file
	if not FileAccess.file_exists(path): return null
	var art := Image.load_from_file(path)
	return ImageTexture.create_from_image(art) if art != null and not art.is_empty() else null


func _animate_lineup(elapsed: float) -> void:
	for i in _lineup.size():
		var card := _lineup[i]
		var progress := clampf((elapsed - SEAT_STAGGER * i) / SEAT_MOVE, 0, 1)
		var target := _seat_position(i, card.size)
		card.position = Vector2((size.x-card.size.x)*0.5, size.y).lerp(target, progress)


func _finish_lineup() -> void:
	if stage != "lineup":
		return
	stage = "lineup_ready"
	_arrange()
	# A rendered/stable local lineup, then automatic continuation; no extra
	# continue gate, countdown or mock network waiting.
	await get_tree().process_frame
	if is_inside_tree() and stage == "lineup_ready":
		_tip.hide()
		prepared.emit()


func _cancel() -> void:
	if stage != "preparing":
		return
	stage = "canceled"
	_match_caption.hide()
	_tip.hide()
	_audio.stop()
	_unmount_clip()
	canceled.emit()


func _motion_changed() -> void:
	if Prefs.live().motion == "full":
		return
	_unmount_clip()
	_audio.stop()
	if stage == "ready_motion":
		_reveal(&"")
	elif stage == "lineup":
		if _reveal_tween != null and _reveal_tween.is_valid():
			_reveal_tween.kill()
		_finish_lineup()


func _style_label(label: Label, points: int) -> void:
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override(&"font", Hud.FONT)
	label.add_theme_font_size_override(&"font_size", points)
	label.add_theme_color_override(&"font_color", Color("#d7c09c"))
	label.add_theme_color_override(&"font_outline_color", Color("#302929"))
	label.add_theme_constant_override(&"outline_size", 3)


func _seat_position(index: int, card_size: Vector2) -> Vector2:
	return Vector2(size.x * 0.5 + (index - (seat_count - 1) * 0.5)*(card_size.x+6.0) - card_size.x*0.5,
		size.y * 0.40 - card_size.y*0.5)


func _arrange() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	var scale_hint := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	_match_caption.position = Vector2(size.x/2-108,size.y-97)
	_tip.position=Vector2(0,size.y-TIP_BAND)
	_tip.size=Vector2(size.x,39)
	_back_corner.position=Vector2(size.x-114,0)
	_back.size = Vector2(44,44)
	_back.position = Vector2(size.x-45,55)-_back.size/2
	if _clip != null:
		_clip.scale = Vector2.ONE * scale_hint
		_clip.position = Vector2(size.x * 0.5, size.y)
	var width := minf(150.0*scale_hint, (size.x - 24.0)/maxi(1, seat_count)-6.0)
	for i in _lineup.size():
		var card := _lineup[i]
		card.size = PROFILE_EXTENT * (width / PROFILE_EXTENT.x)
		card.get_node("ProfileCard").scale = Vector2.ONE * (width / PROFILE_EXTENT.x)
		if stage == "lineup_ready" or _reveal_tween == null:
			card.position = _seat_position(i, card.size)

func _process(_delta: float) -> void:
	if stage == "preparing" and _since >= 0:
		_update_seconds()
	if _tip.visible:
		_tips.paint(_tip, Tips.CARD_TIPS, Tips.WAITING)


func _update_seconds() -> void:
	# WaitScene L1038–1083: original word glyph and elapsed whole-second sprites.
	var seconds := maxi(0,int((Time.get_ticks_msec()-_since)/1000.0))
	if seconds==_seconds_drawn: return
	_seconds_drawn = seconds
	for child in _count.get_children():
		_count.remove_child(child)
		child.queue_free()
	for glyph in str(seconds):
		var digit := TextureRect.new()
		digit.texture = _digits[int(glyph)]
		digit.mouse_filter = MOUSE_FILTER_IGNORE
		_count.add_child(digit)
