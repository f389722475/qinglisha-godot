extends VBoxContainer
## 千幻聆音: native static selection, preview, and optional voice routing. No dynamic selection API.

signal voice_preview_requested(hero: String)

const W := preload("res://presentation/settings/menu_widgets.gd")
const Prefs := preload("res://application/client_preferences.gd")
const C := preload("res://content/identity_catalog.gd")
const Library := preload("res://appearance/skin_library.gd")

var preview_hero := ""
var _hero := ""
var _skins: OptionButton
var _picture: TextureRect
var _link: TextureButton


func _ready() -> void:
	name = "StaticSkinPage"
	add_theme_constant_override("separation", 7)
	_hero = preview_hero if C.HEROES.has(preview_hero) else C.HERO_ORDER[0]
	W.heading(self, "静皮管理")
	var heroes := W.option(self, "武将", "SkinHero")
	var labels := {}
	for id: String in C.HERO_ORDER:
		labels[id] = C.hero_name(id)
	W.set_choices(heroes, labels, _hero)
	heroes.item_selected.connect(func(index: int) -> void:
		_hero = heroes.get_item_metadata(index)
		_load_choices())
	_skins = W.option(self, "静态皮肤", "CharacterSkin")
	_skins.item_selected.connect(func(index: int) -> void:
		Prefs.live().choose_skin(_hero, _skins.get_item_metadata(index)))
	_link = W.toggle(self, "语音跟随静皮", "SkinVoiceLink",
		func() -> void: Prefs.live().link_skin_voices(_link.button_pressed))
	_link.set_pressed_no_signal(Prefs.live().skin_voices)
	Prefs.live().voice_link_changed.connect(_update_link)
	W.action(self, "技能语音", "PreviewSkinVoice", "试听",
		func() -> void: voice_preview_requested.emit(_hero))
	_picture = TextureRect.new()
	_picture.name = "SkinPreview"
	_picture.custom_minimum_size = Vector2(176, 216)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)
	W.hint(self, "千幻聆音 · 静皮与语音。这里只换静态武将图；没有匹配语音时使用原声，不写入动皮设置。")
	Prefs.live().skin_changed.connect(_sync_portrait)
	_load_choices()


func _load_choices() -> void:
	var choices := {"": "原画"}
	for id: String in Library.variants(_hero):
		choices[id] = id
	W.set_choices(_skins, choices, Prefs.live().skin_for(_hero))
	_sync_portrait(_hero)


func _sync_portrait(hero: String) -> void:
	if hero == _hero:
		_picture.texture = Library.portrait(hero, Prefs.live().skin_for(hero))


func _update_link() -> void:
	_link.set_pressed_no_signal(Prefs.live().skin_voices)
