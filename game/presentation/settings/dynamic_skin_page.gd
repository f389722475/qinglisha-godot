extends VBoxContainer
## 十周年UI supplies the dynamic registry; 皮肤切换 selects a variant per hero.
## Entries can be previewed only if they have a verified local portrait clip.

const W := preload("res://presentation/settings/menu_widgets.gd")
const Prefs := preload("res://application/client_preferences.gd")
const C := preload("res://content/identity_catalog.gd")
const Data := preload("res://appearance/modern_dynamic_data.gd")
const StaticAssets := preload("res://appearance/skin_library.gd")
const Assets := preload("res://appearance/local_resources.gd")
const Motion := preload("res://appearance/motion_library.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const MotionPlayer := preload("res://presentation/dynamic_portrait.gd")

var preview_hero := ""
var _hero := ""
var _variants: OptionButton
var _info: Label
var _preview: TextureRect
var _live_preview: MotionPlayer
var _scroll: ScrollContainer
var _preview_caption: Label
var _apply: Button
var _clip: Motion.Clip
var _clip_path := ""
var _clip_failed := false
var _preview_ticket := 0


func _ready() -> void:
	name = "DynamicSkinPage"
	add_theme_constant_override("separation", 7)
	_hero = preview_hero if Data.ENTRIES.has(preview_hero) else C.HERO_ORDER[0]
	W.heading(self, "动皮管理")
	W.hint(self, "十周年 UI＋皮肤切换 · 已移植的条目可预览并启用，其余只保存预选。不会改静皮或语音。")
	var heroes := W.option(self, "武将", "DynamicHero")
	var labels := {}
	for id: String in Data.ENTRIES:
		labels[id] = C.hero_name(id)
	W.set_choices(heroes, labels, _hero)
	heroes.item_selected.connect(func(index: int) -> void:
		_hero = heroes.get_item_metadata(index)
		_load_variants())
	_variants = W.option(self, "骨骼皮肤", "DynamicVariant")
	_variants.item_selected.connect(func(_index: int) -> void: _refresh())
	_apply = W.action(self, "本机动皮", "SaveDynamicSkin", "保存预选", _save)
	_info = W.hint(self, "")
	_preview = TextureRect.new()
	_preview.name = "DynamicStill"
	_preview.custom_minimum_size = Vector2(172, 208)
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_preview)
	_live_preview = MotionPlayer.new()
	_live_preview.name = "DynamicLivePreview"
	_live_preview.custom_minimum_size = Vector2(172, 250)
	_live_preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(_live_preview)
	_live_preview.item_rect_changed.connect(_sync_preview_visibility)
	var ancestor := get_parent()
	while ancestor != null and not ancestor is ScrollContainer:
		ancestor = ancestor.get_parent()
	_scroll = ancestor as ScrollContainer
	if _scroll != null:
		_scroll.resized.connect(_sync_preview_visibility)
		_scroll.get_v_scroll_bar().value_changed.connect(_on_scroll)
	_preview_caption = W.hint(self, "")
	Prefs.live().dynamic_skin_changed.connect(_on_saved)
	_load_variants()


func _load_variants() -> void:
	var variants: Dictionary = Data.ENTRIES[_hero]
	var labels := {"": "不预选"}
	for id: String in variants:
		labels[id] = "%s（可播放）" % id if Motion.available(_hero, id) else id
	W.set_choices(_variants, labels, Prefs.live().dynamic_skin_for(_hero))
	_refresh()


func _refresh() -> void:
	var id: String = _variants.get_selected_metadata()
	var path := Motion.clip_path(_hero, id)
	if path != _clip_path:
		_clip_path = path
		_clip = null
		_clip_failed = false
		_preview_ticket += 1
		if not path.is_empty():
			Loads.live().prepare(PackedStringArray([path]), _finish_preview.bind(path, _preview_ticket))
	_paint_preview()


func _finish_preview(art: Dictionary, path: String, ticket: int) -> void:
	if ticket != _preview_ticket or not is_inside_tree():
		return
	_clip = Motion.as_clip(art.get(path), _hero, _variants.get_selected_metadata())
	_clip_failed = _clip == null
	_paint_preview()


func _paint_preview() -> void:
	var id: String = _variants.get_selected_metadata()
	var saved: String = Prefs.live().dynamic_skin_for(_hero)
	var playable := not _clip_path.is_empty() and not _clip_failed
	_apply.disabled = id == saved
	if id.is_empty() and not saved.is_empty():
		_apply.text = "关闭动皮"
	elif playable:
		_apply.text = "已启用" if id == saved else "启用动皮"
	else:
		_apply.text = "保存预选"
	var count: int = Data.ENTRIES[_hero].size()
	var note := "%s · %d 套通过文件检查 · 当前预选：%s" % [
		C.hero_name(_hero), count, "无" if saved.is_empty() else saved]
	var art: Texture2D = null
	if not id.is_empty():
		var info: Dictionary = Data.ENTRIES[_hero][id]
		if _clip != null:
			note += "\nSpine %s · 待机与背景 · %d 个图集页" % [_clip.source_version, _clip.tracks.size()]
		else:
			note += "\n骨骼：%s   图集：%d 张   版本：%s   待机：%s" % [
				info.format, info.pages, info.version if not info.version.is_empty() else "源配置默认",
				info.action if not info.action.is_empty() else "源配置默认"]
		if _clip == null:
			# Match by asset ID only. Never read or change the static manager's selected skin.
			art = Assets.get_local(StaticAssets.lookup(_hero, id).get("picture", "")) as Texture2D
	_info.text = note
	_preview.texture = art
	_preview.custom_minimum_size.y = _live_preview.custom_minimum_size.y if playable else 208.0
	_preview.visible = _clip == null and (art != null or playable)
	_live_preview.visible = _clip != null
	_live_preview.set_motion(_clip)
	_sync_preview_visibility.call_deferred()
	_preview_caption.visible = not id.is_empty()
	if _clip != null:
		_preview_caption.text = "待机＋背景实时预览。标准动效的实战显示；精简、关闭或疾速时用静皮。"
	elif playable:
		_preview_caption.text = "正在载入动皮…"
	elif _clip_failed:
		_preview_caption.text = "无法载入本机动皮；仍可保存预选。"
	else:
		_preview_caption.text = "同名静态参考图（暂不可播放）" if art != null else "暂不可播放；可以先保存预选。"


func _on_scroll(_position: float) -> void:
	# ScrollContainer arranges the content after the scrollbar signal.
	_sync_preview_visibility.call_deferred()


func _sync_preview_visibility() -> void:
	_live_preview.set_playback_enabled(_scroll == null or _scroll.get_global_rect().intersects(_live_preview.get_global_rect()))


func _save() -> void:
	Prefs.live().choose_dynamic_skin(_hero, _variants.get_selected_metadata())


func _on_saved(hero: String) -> void:
	if hero == _hero:
		_refresh()
