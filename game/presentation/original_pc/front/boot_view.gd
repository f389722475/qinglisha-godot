extends Control
## Retail LoadView.initUI:149–200 ordinary fullscreen presentation.
## Paints the actual wait; decorative clocks do not control completion.

const Tips := preload("res://presentation/original_pc/front/waiting_tips.gd")
const Rig := preload("res://appearance/pc_spine36.gd")
const ART := "res://assets/local/original_pc/spine36/front_boot/"
const BACKGROUND := ART + "fullScrLoadBg.jpg"
const MESSAGE := "游戏正在加载中..." # LoadView L17: cold-start fallback.
const INK := Color("#f3e2a5")
const TYPEFACE := "res://assets/local/original_pc/player/wenq.ttf"
const NATIVE_LOOPS := {
	"LoadingParticles": "SS_jiazaizhong_beijinglizi",
	"LoadingLogo": "SS_jiazaizhong_sanguosha",
}

var animate := true
var lobby_entry := false
var _tips := Tips.new()
var _loading_word: Label
var _word_since := 0
var _rigs: Array[Rig] = []
var _background: TextureRect
var _strip: TextureRect
var _status: Label


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	var clear := ColorRect.new()
	clear.color = Color("#0a1015")
	clear.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(clear)
	clear.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_background = _picture("LoadingBackground", BACKGROUND)
	_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for layer: String in NATIVE_LOOPS:
		if not animate and layer == "LoadingParticles":
			continue
		var rig := Rig.new()
		if rig.open(ART + NATIVE_LOOPS[layer], "play", {}): # loops at scale 1 in PC design units
			rig.name = layer
			add_child(rig)
			_rigs.append(rig)
		else:
			rig.free() # Background and status still work on hosts without the native renderer.
	_strip = _picture("LoadingTipPlate", ART + "load_view_text_bg.png")
	_status = Label.new()
	_status.name = "LoadingStatus"
	_status.mouse_filter = MOUSE_FILTER_IGNORE
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 24)
	_status.add_theme_color_override("font_color", INK)
	if ResourceLoader.exists(TYPEFACE):
		_status.add_theme_font_override("font", load(TYPEFACE))
	_status.text = MESSAGE
	_strip.add_child(_status)
	_status.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if lobby_entry:
		_tips.start(Tips.LOBBY_TIPS.size())
		_tips.paint(_status, Tips.LOBBY_TIPS)
		# Logo's original play rig already contains jiazai/dian; don't draw it twice.
		if not has_node("LoadingLogo"):
			_loading_word = _status.duplicate() as Label
			_loading_word.name = "LoadingWordFallback"
			add_child(_loading_word)
			_word_since = Time.get_ticks_msec()
			_paint_fallback_word()
	resized.connect(_arrange)
	_arrange()
	set_process(lobby_entry or (animate and not _rigs.is_empty()))


func _picture(id: String, path: String) -> TextureRect:
	var image := TextureRect.new()
	image.name = id
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	add_child(image)
	return image


func _arrange() -> void:
	for rig: Rig in _rigs:
		rig.position = size * 0.5
	if _loading_word != null:
		_loading_word.size = Vector2(220, 42)
		_loading_word.position = size * 0.5 + Vector2(-110, 85)
	var span := _strip.texture.get_size() if _strip.texture != null else Vector2(1169, 40)
	span.x = minf(span.x, size.x)
	_strip.position = Vector2((size.x - span.x) * 0.5, size.y - 30.0 - span.y)
	_strip.size = span


func _process(delta: float) -> void:
	for rig: Rig in _rigs:
		if animate or rig.name == "LoadingLogo":
			rig.advance(delta)
	if lobby_entry:
		_tips.paint(_status, Tips.LOBBY_TIPS)
		if _loading_word != null:
			_paint_fallback_word()


func _paint_fallback_word() -> void:
	@warning_ignore("integer_division")
	var step := (Time.get_ticks_msec() - _word_since) / 350
	_loading_word.text = "加载中" + ".".repeat(1 + step % 4)


func fail(message: String) -> void:
	set_process(false)
	_status.text = message
