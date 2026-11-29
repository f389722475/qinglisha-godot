extends Control
## Responsive menu shell only. Session, preferences and both skin managers keep separate state.

signal close_requested
signal return_to_lobby_requested
signal start_requested(mode: String)
signal speed_requested
signal sound_requested
signal voice_preview_requested(hero: String)
signal state_changed
signal menu_sound_requested(key: String)

const Prefs := preload("res://application/client_preferences.gd")
const C := preload("res://content/identity_catalog.gd")
const S := preload("res://presentation/liuli/skin.gd")
const U := preload("res://presentation/ui_kit.gd")
const W := preload("res://presentation/settings/menu_widgets.gd")
const MATCH_PAPER := preload("res://assets/local/original_pc/front/lobby/collection_voice/public-dialog-bg.png")
const CHECK_ON := preload("res://assets/local/original_pc/front_sound_widgets/checkbtn_selected.png")
const CHECK_OFF := preload("res://assets/local/original_pc/front_sound_widgets/checkbtn_unselected.png")
const MATCH_LABEL := Color("#332316")
const Catalog := preload("res://presentation/settings/menu_catalog.gd")
const DynamicPage := preload("res://presentation/settings/dynamic_skin_page.gd")
const StaticPage := preload("res://presentation/settings/static_skin_page.gd")
const DataPackPage := preload("res://presentation/settings/data_pack_page.gd")
const PackRepository := preload("res://application/data_pack_repository.gd")
const HeroTile := preload("res://presentation/liuli/hero.tscn")
const CardTile := preload("res://presentation/liuli/card.tscn")
const Duel := preload("res://rules/dianjiang_rules.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Country := preload("res://content/country_catalog.gd")

@export_range(1.05, 1.8, 0.01) var sidebar_breakpoint := 1.42
@export_range(0.11, 0.20, 0.005) var sidebar_width_fraction := 0.145

var pack_repository: PackRepository
var initial_tab := "options"
var initial_section := ""
var initial_mode := "identity"
var source_table_options := false
var qingli_match := false
var country_available := false
var military_available := false
var safe_area := Rect2()
var preparing := false
var _tab := ""
var _mode := "identity"
var _category := "general"
var _extension := "desktop"
var _preview_hero := ""
var _top_buttons: Dictionary = {}
var _side_buttons: Dictionary = {}
var _speed: TextureButton
var _sound: TextureButton
var _status: Label
var _display_mode: OptionButton
var _resolution: OptionButton
var _resolution_kind := "window"
var _resolution_choices: Dictionary = {}
var _display_note: Label
var _link: TextureButton
var _more := false
var _match_paper: NinePatchRect

@onready var _top: HBoxContainer = $TopTabs
@onready var _back: TextureButton = $CloseSettings
@onready var _side_scroll: ScrollContainer = $MenuSidebar
@onready var _side: BoxContainer = $MenuSidebar/SideTabs
@onready var _scroll: ScrollContainer = $MenuBody
@onready var _body: VBoxContainer = $MenuBody/Rows
@onready var _start: TextureButton = $ModeStart
@onready var _notice: Label = $Notice


func _ready() -> void:
	S.bind(self)
	if qingli_match:
		_extension = "qingli"
		_match_paper = NinePatchRect.new()
		_match_paper.name = "NativeSettingsPaper"
		_match_paper.texture = MATCH_PAPER
		_match_paper.patch_margin_left = 70
		_match_paper.patch_margin_right = 70
		_match_paper.patch_margin_top = 35
		_match_paper.patch_margin_bottom = 85
		_match_paper.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_match_paper)
		move_child(_match_paper,0)
	_mode = "single" if initial_mode == Duel.ID else (Country.ID if country_available and initial_mode == Country.ID else "identity")
	if military_available and Army.MODES.has(initial_mode):
		_mode = initial_mode
	_back.pressed.connect(_click_back)
	_start.pressed.connect(_start_mode)
	var tabs := {"options":"对局设置","extension":"青璃杀扩展"} if qingli_match else Catalog.TABS
	for id: String in tabs:
		var b := S.button(tabs[id], "Page_" + id, "menu.tab", Vector2(65, 52), 24)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		W.min_size(b, b.custom_minimum_size)
		b.pressed.connect(_click_tab.bind(id))
		_top.add_child(b)
		_top_buttons[id] = b
	Prefs.live().save_failed.connect(func() -> void: _notice.text = "已在本次运行生效，但未能写入本地配置。")
	Prefs.live().voice_link_changed.connect(_sync_voice_link)
	_side.minimum_size_changed.connect(_sync_extent.bind(_side_scroll))
	_body.minimum_size_changed.connect(_sync_extent.bind(_scroll))
	resized.connect(arrange)
	if initial_tab == "options" and _option_entries().has(initial_section):
		_category = initial_section
	elif initial_tab == "extension" and _extension_entries().has(initial_section):
		_extension = initial_section
	_open_tab(initial_tab)


func set_preview_hero(hero: String) -> void:
	_preview_hero = hero


func arrange() -> void:
	var area := safe_area if safe_area.has_area() else Rect2(Vector2.ZERO, size)
	if area.size.y < 1.0:
		return
	if qingli_match:
		var inset := Vector2(clampf(area.size.x*0.045,24.0,88.0),24.0)
		area = Rect2(area.position+inset,area.size-2.0*inset)
		S.rect(_match_paper,area)
		area = area.grow(-26.0)
	var aspect := area.size.aspect()
	var compact := aspect < sidebar_breakpoint
	# Portrait windows retain a readable content scale instead of shrinking the desktop menu as one image.
	var type_scale := clampf(1.0 + (1.34 - aspect) * 0.63, 1.0, 1.42)
	for group in [_top, _side, _body]:
		W.scale_controls(group, type_scale)
	var gap := clampf(minf(area.size.x, area.size.y) * 0.025, 12.0, 23.0)
	var edge := area.size.x * (0.034 if compact else 0.038)
	var corner := clampf(area.size.x * 0.098, 101.0, 158.0)
	var top_h := clampf(area.size.y * 0.082, 52.0, 68.0) * type_scale
	var head_left := area.position.x + area.size.x * (0.035 if compact else 0.085)
	var back_pos := area.position.y
	if qingli_match:
		head_left = area.position.x + 14.0
		edge = 16.0
		gap = 13.0
		corner = 72.0
		back_pos += 8.0
	S.rect(_back, Rect2(area.end.x - corner, back_pos, corner, corner * 1080.0 / 1434.0))
	S.rect(_top, Rect2(head_left, area.position.y + gap * 0.83, area.end.x - corner - gap - head_left, top_h))
	var side_visible := _tab in ["start", "options", "extension"]
	_side_scroll.visible = side_visible
	var top := area.position.y + top_h + gap * 2.13
	var left := area.position.x + edge
	var foot := area.end.y - gap * 1.5
	var nav_w := clampf(area.size.x * sidebar_width_fraction, 158.0, 235.0)
	var nav_h := 76.0 * type_scale if compact else foot - top
	_side.vertical = not compact
	_side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if compact else ScrollContainer.SCROLL_MODE_DISABLED
	_side_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if compact else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	S.rect(_side_scroll, Rect2(left, top, area.size.x - 2.0 * edge if compact else nav_w, nav_h))
	var body_x := left + (nav_w + gap * (2.55 if qingli_match else 3.9) if side_visible and not compact else 0.0)
	var body_y := top + (nav_h + gap * 1.2 if side_visible and compact else gap * 0.9)
	var action_size := clampf(minf(area.size.x * 0.177, area.size.y * 0.31), 142.0, 248.0)
	var reserved := action_size * 0.68 if _start.visible else 0.0
	S.rect(_scroll, Rect2(body_x, body_y, area.end.x - edge * 2.0 - body_x, maxf(1.0, foot - body_y - reserved)))
	S.rect(_start, Rect2(area.end.x - action_size - gap * 0.45, area.end.y - action_size - gap * 0.31, action_size, action_size))
	S.rect(_notice, Rect2(left, foot, maxf(1.0, area.size.x - edge * 2.0 - (action_size if _start.visible else 0.0)), gap * 1.24))


func _sync_extent(container: ScrollContainer) -> void:
	# Godot beta3 caches the content extent when minimum size is queried.
	container.get_minimum_size()
	container.queue_sort()


func _click_tab(id: String) -> void:
	menu_sound_requested.emit("xuanzhe")
	_open_tab(id)


func _click_section(id: String) -> void:
	menu_sound_requested.emit("xuanzhe")
	_open_section(id)


func _open_tab(id: String) -> void:
	_tab = id
	for key in _top_buttons:
		_nav_style(_top_buttons[key], "menu.tab", key == id)
	U.clear(_side)
	_side_buttons.clear()
	_side_scroll.name = "ModesScroll" if id == "start" else ("ExtensionsScroll" if id == "extension" else "OptionCategories")
	_side_scroll.scroll_vertical = 0
	_side_scroll.scroll_horizontal = 0
	var entries: Dictionary = {}
	var selected := ""
	match id:
		"start":
			entries = _mode_entries()
			selected = _mode
		"options":
			entries = _option_entries()
			selected = _category
		"extension":
			entries = _extension_entries()
			selected = _extension
	for key: String in entries:
		var name_at := key if id == "start" else ("Ext_" if id == "extension" else "Tab_") + key
		var caption: String = entries[key][0] if id == "extension" else entries[key]
		var b := S.button(caption, name_at, "menu.side", Vector2(132, 62), 25)
		W.min_size(b, b.custom_minimum_size)
		b.pressed.connect(_click_section.bind(key))
		_side.add_child(b)
		_side_buttons[key] = b
	_open_section(selected)
	if _side_buttons.has(selected):
		_side_scroll.ensure_control_visible.call_deferred(_side_buttons[selected])


func _nav_style(button: Button, slot: String, selected: bool) -> void:
	S.set_button(button, slot + ".selected" if selected else slot)
	button.add_theme_color_override("font_color", Color("#ffedc8") if selected else Color("#d7c197"))
	if qingli_match and selected:
		button.add_theme_stylebox_override("normal",U.box(Color("#525838"),Color("#ad9b62"),6))


func _open_section(id: String) -> void:
	if preparing:
		set_preparing(false)
	match _tab:
		"start": _mode = id
		"options": _category = id
		"extension": _extension = id
	for key in _side_buttons:
		_nav_style(_side_buttons[key], "menu.side", key == id)
	U.clear(_body)
	_scroll.scroll_vertical = 0
	_speed = null
	_sound = null
	_status = null
	_display_mode = null
	_resolution = null
	_resolution_choices = {}
	_display_note = null
	_link = null
	_start.visible = _tab == "start"
	_start.disabled = not _mode_is_playable()
	_start.self_modulate = Color(0.65, 0.61, 0.55, 0.75) if _start.disabled else Color.WHITE
	_start.tooltip_text = "此模式暂未接入" if _start.disabled else "开始游戏"
	match _tab:
		"start": _build_start()
		"options": _build_options()
		"extension": _build_extension()
		"hero": _build_gallery(true)
		"card": _build_gallery(false)
		"other":
			W.heading(_body, "本机游戏")
			W.hint(_body, "Godot 原生单机。身份和点将单挑的录像分开保存，在对应模式的选将或结算页面查看。")
	if qingli_match: _tint_match_copy(_body)
	arrange()
	state_changed.emit()


func _tint_match_copy(node: Node) -> void:
	if node is Label:
		node.add_theme_color_override("font_color",MATCH_LABEL)
		node.add_theme_constant_override("outline_size",0)
	for child in node.get_children(): _tint_match_copy(child)


func _mode_entries() -> Dictionary:
	if not military_available:
		return Catalog.MODES
	var entries := {}
	for id: String in Catalog.MODES:
		entries[id] = Catalog.MODES[id]
		if id == "identity":
			for military: String in Army.MODES:
				entries[military] = Army.MODES[military].label
	return entries


func _mode_is_playable() -> bool:
	return (_mode in Catalog.PLAYABLE or (country_available and _mode == Country.ID)
		or (military_available and Army.MODES.has(_mode)))


func _start_mode() -> void:
	if _tab == "start" and _mode_is_playable() and not preparing:
		start_requested.emit(Duel.ID if _mode == "single" else _mode)


func set_preparing(value: bool) -> void:
	preparing = value
	_start.disabled = value or not _mode_is_playable()
	_notice.text = "正在准备牌桌…" if value else ""


func _show_option(id: String) -> void:
	_category = id
	_open_tab("options")


func _show_extension(id: String) -> void:
	_extension = id
	_open_tab("extension")


func _build_start() -> void:
	if military_available and Army.MODES.has(_mode):
		var roles := Army.roles(_mode)
		W.value(_body, "游戏模式", Army.MODES[_mode].label + " · 单机")
		W.value(_body, "游戏人数", "%d 人" % roles.size())
		W.value(_body, "身份配比", "主 %d／忠 %d／反 %d／内 %d" % [
			roles.count("zhu"), roles.count("zhong"), roles.count("fan"), roles.count("nei")])
		W.hint(_body, "使用原生 PC 普通军争牌表。当前开放已接入的 8 名武将，其他座位由本机 AI 接手，录像按人数分开。")
		return
	if _mode == Country.ID and country_available:
		W.value(_body, "游戏模式", "国战 · 本地双将")
		W.value(_body, "游戏人数", "经典及势备四席／君威六席")
		W.hint(_body, "进入后选择国战规则和主副将；其他席位由本机 AI 接手，录像按规则分开。")
		return
	if not _mode_is_playable():
		W.value(_body, "游戏模式", Catalog.MODES[_mode])
		W.value(_body, "移植状态", "未接入", true)
		W.hint(_body, "保留琉璃入口以便逐项移植。当前不会用其它模式替代开局。")
		return
	var duel := _mode == "single"
	W.value(_body, "游戏模式", "点将单挑" if duel else "标准")
	W.value(_body, "游戏人数", "两人" if duel else "四人")
	if duel:
		W.toggle(_body, "双方控制", "UnportedSingleControl")
		W.toggle(_body, "双将模式", "UnportedDualDuel")
	else:
		var redraw := W.option(_body, "开局换牌", "IdentityOpeningRedraw")
		W.set_choices(redraw, Prefs.OPENING_REDRAW_CHOICES, Prefs.live().identity_opening_redraw)
		redraw.tooltip_text = "只影响新开的身份局。单机不消耗道具；连续换牌单局最多 %d 次。" % C.OPENING_REDRAW_LIMITS.unlimited
		redraw.item_selected.connect(func(i: int) -> void:
			Prefs.live().choose_identity_opening_redraw(redraw.get_item_metadata(i)))
		W.toggle(_body, "阴间模式", "UnportedWild")
		W.toggle(_body, "双内奸", "UnportedDoubleSpy")
		W.toggle(_body, "神／魔武将选择势力", "UnportedFaction")
		W.toggle(_body, "双将模式", "UnportedDualIdentity")
	var details := Button.new()
	details.name = "ModeDetails"
	details.theme_type_variation = &"Flat"
	details.text = "更多 〉" if not _more else "收起 〉"
	details.add_theme_color_override("font_color", W.INK)
	details.add_theme_font_size_override("font_size", 25)
	details.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	W.min_size(details, Vector2(0, 44))
	W.ink(details)
	details.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	details.pressed.connect(func() -> void:
		_more = not _more
		_open_section(_mode))
	_body.add_child(details)
	if _more:
		W.hint(_body, "原生单机验证版。身份与单将点将使用现有武将和牌池；灰色选项未接入，不会改变规则。")


func _option_entries() -> Dictionary:
	return {"general":"对局","appearance":"表现","sound":"音效"} if qingli_match else Catalog.OPTIONS


func _build_options() -> void:
	if qingli_match:
		_build_qingli_options()
		return
	match _category:
		"general":
			W.value(_body, "◇一键加速", "未接入", true)
			W.value(_body, "◇如真修复", "未接入", true)
			W.value(_body, "◇技能强化", "未接入", true)
			_speed = W.toggle(_body, "疾速模式", "MatchSpeed", func() -> void: speed_requested.emit())
			W.toggle(_body, "流畅模式", "UnportedSmooth")
			W.toggle(_body, "兼容模式", "UnportedLegacy")
			W.toggle(_body, "屏蔽报错", "UnportedErrorFilter")
			W.toggle(_body, "对局分设", "UnportedSeparate")
			W.toggle(_body, "屏蔽发言", "UnportedChatFilter")
			W.value(_body, "显示开始界面", "每次启动")
			W.hint(_body, "疾速缩短本机等待与录像间隔，并自动精简动效；不修改规则。其他选项尚未接入。")
		"appearance":
			var choice := W.option(_body, "界面主题", "UiTheme")
			W.set_choices(choice, Prefs.THEMES, Prefs.live().ui_theme)
			choice.item_selected.connect(func(i: int) -> void: Prefs.live().choose_theme(choice.get_item_metadata(i)))
			W.action(_body, "静态武将皮肤", "GoStaticSkins", "静皮管理", _show_extension.bind("static"))
			W.action(_body, "骨骼武将皮肤", "GoDynamicSkins", "动皮管理", _show_extension.bind("dynamic"))
			W.hint(_body, "界面主题与两套武将皮肤各自保存；这套手杀菜单的素材不随武将皮肤更换。")
		"display":
			_display_mode = W.option(_body, "显示模式", "DisplayMode", 287.0)
			W.set_choices(_display_mode, Prefs.DISPLAY_MODES, Prefs.live().display_mode)
			_display_mode.item_selected.connect(func(i: int) -> void: Prefs.live().choose_display_mode(_display_mode.get_item_metadata(i)))
			_resolution = W.option(_body, "分辨率", "DisplayResolution", 287.0)
			_resolution.item_selected.connect(func(i: int) -> void: Prefs.live().choose_resolution(_resolution_kind, _resolution.get_item_metadata(i)))
			var choice := W.option(_body, "屏幕比例", "AspectRatio", 287.0)
			var labels := {}
			for id: String in Prefs.ASPECTS:
				labels[id] = "自动（横屏）" if id == "auto" else id
			W.set_choices(choice, labels, Prefs.live().aspect)
			choice.item_selected.connect(func(i: int) -> void: Prefs.live().choose_aspect(choice.get_item_metadata(i)))
			_status = W.hint(_body, "")
			_display_note = W.hint(_body, "")
			var motion := W.option(_body, "战斗动效", "BattleMotion")
			W.set_choices(motion, Prefs.MOTION_LEVELS, Prefs.live().motion)
			motion.item_selected.connect(func(i: int) -> void: Prefs.live().choose_motion(motion.get_item_metadata(i)))
			if source_table_options:
				var entry := W.option(_body, "开战特效", "SourceOpeningEffect")
				W.set_choices(entry, Prefs.OPENING_EFFECTS, Prefs.live().opening_effect)
				entry.item_selected.connect(func(i: int) -> void: Prefs.live().choose_opening_effect(entry.get_item_metadata(i)))
				W.hint(_body, "开战样式下一局生效。离线自动使用普通样式；手动选择只改外观，不代表官阶。")
			W.hint(_body, "精简档缩短动效并省去开场和飞牌；不改变牌局和录像。" if source_table_options
				else "精简档缩短动效并省去飞牌；不改变牌局和录像。")
			W.hint(_body, "游戏仅使用横屏布局；固定比例等比留边，不拉伸。窗口分辨率可单独调整。")
		"sound":
			_sound = W.toggle(_body, "播放游戏声音", "MatchSound", func() -> void: sound_requested.emit())
			_audio_level("背景音乐", "music", "MusicVolume")
			_audio_level("技能与阵亡语音", "voice", "VoiceVolume")
			_audio_level("牌桌与菜单音效", "effects", "EffectsVolume")
			_link = W.toggle(_body, "语音跟随静皮", "SettingsVoiceLink",
				func() -> void: Prefs.live().link_skin_voices(_link.button_pressed))
			_sync_voice_link()
		"skill":
			W.heading(_body, "当前原生武将技能")
			for id: String in C.HERO_ORDER:
				var spec: Dictionary = C.HEROES[id]
				W.value(_body, spec.name, spec.skill_name)
				W.hint(_body, spec.desc)
		"files":
			W.heading(_body, "本机数据")
			W.hint(_body, "显示、音量、主题、静皮和动皮预选保存在 Godot 用户配置中。不会读写琉璃或现代无名杀的存档。")
		_:
			W.hint(_body, "当前不载入旧版浏览器脚本或在线配置。")


func _build_qingli_options() -> void:
	var prefs := Prefs.live()
	match _category:
		"general":
			_match_choice("游戏速度（人机）","BattleSpeed",Prefs.BATTLE_SPEEDS,prefs.battle_speed,prefs.choose_battle_speed)
			_match_toggle("限制结算速度","SettleWithCards",prefs.settle_with_cards,prefs.choose_settle_with_cards)
			W.hint(_body,"只影响本地人机：等桌上飞牌落位再继续，不影响你的倒计时或录像。")
			_match_toggle("拖动出牌","CardSlide",prefs.card_slide,prefs.choose_card_slide)
			_match_toggle("拖拽指示线","DragTargetLine",prefs.drag_line,prefs.choose_drag_line)
			_match_toggle("响应预选","ResponsePreselection",prefs.response_preselection,prefs.choose_response_preselection)
			_match_toggle("自动牌序","AutoSort",prefs.auto_sort,prefs.choose_auto_sort)
			_match_toggle("显示帧率","ShowFPS",prefs.show_fps,prefs.choose_show_fps)
			_match_toggle("对局内屏幕常亮","KeepAwake",prefs.keep_awake,prefs.choose_keep_awake)
			W.action(_body,"对局操作","MatchReturnLobby","返回大厅",func()->void:return_to_lobby_requested.emit())
			W.action(_body,"本页各分组设置","ResetMatchSettings","恢复默认",func()->void:
				prefs.reset_match_settings()
				_open_section(_category)
				if _side_buttons.has(_category): _side_buttons[_category].grab_focus())
		"appearance":
			_match_choice("手牌样式","HandStyle",Prefs.HAND_STYLES,prefs.hand_style,prefs.choose_hand_style)
			_match_choice("指示线样式","TargetLineStyle",Prefs.LINE_STYLES,prefs.line_style,prefs.choose_line_style)
			_match_choice("特殊武将边框","DragonFrame",Prefs.DRAGON_FRAMES,prefs.dragon_frame,prefs.choose_dragon_frame)
			_match_choice("战斗动效","BattleMotion",Prefs.MOTION_LEVELS,prefs.motion,prefs.choose_motion)
			_match_toggle("伤害震动","DamageShake",prefs.damage_shake,prefs.choose_damage_shake)
			_match_toggle("皮肤抖屏效果","SkinShake",prefs.skin_attack_shake,prefs.choose_skin_attack_shake)
			_match_choice("开战特效（下局）","SourceOpeningEffect",Prefs.OPENING_EFFECTS,prefs.opening_effect,prefs.choose_opening_effect)
		"sound":
			_audio_level("背景音乐","music","MusicVolume")
			_match_toggle("武将语音开关","VoiceEnabled",prefs.audio_enabled("voice"),func(active:bool)->void:prefs.set_audio_enabled("voice",active))
			_audio_level("武将语音音量","voice","VoiceVolume")
			_audio_level("牌桌与菜单音效","effects","EffectsVolume")
			_link = _match_toggle("语音跟随皮肤","SettingsVoiceLink",prefs.skin_voices,prefs.link_skin_voices)


func _match_toggle(label: String, name_here: String, selected: bool, callback: Callable) -> TextureButton:
	var button := W.texture_button(name_here,"")
	button.texture_normal = CHECK_OFF
	button.texture_pressed = CHECK_ON
	button.texture_hover = CHECK_OFF
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.toggle_mode = true
	button.accessibility_name = label
	button.set_pressed_no_signal(selected)
	W.min_size(button,Vector2(52,40))
	W.row(_body,label).add_child(button)
	button.toggled.connect(callback)
	return button


func _match_choice(title: String, name_here: String, options: Dictionary, selected: String, callback: Callable) -> void:
	var choice := W.option(_body,title,name_here,224.0)
	choice.accessibility_name = title
	choice.add_theme_stylebox_override("normal",U.box(Color("#4c4130"),Color("#817052"),6))
	choice.add_theme_stylebox_override("hover",U.box(Color("#5c5840"),Color("#a58c56"),6))
	choice.add_theme_color_override("font_color",Color("#fff2d1"))
	W.set_choices(choice,options,selected)
	choice.item_selected.connect(func(i: int) -> void: callback.call(choice.get_item_metadata(i)))


func _audio_level(label: String, channel: String, key: String) -> void:
	W.slider(_body, label, key, Prefs.live().audio_slider_level(channel),
		func(level: int) -> void: Prefs.live().choose_audio_level(channel, level))


func _extension_entries() -> Dictionary:
	if qingli_match: return {"qingli":["青璃杀","原生"]}
	if pack_repository == null:
		return Catalog.EXTENSIONS
	var entries := {"data_packs": ["武将数据包", "本机"]}
	entries.merge(Catalog.EXTENSIONS)
	return entries


func _build_extension() -> void:
	if qingli_match:
		W.heading(_body,"青璃杀")
		W.hint(_body,"此局不加载旧版浏览器扩展。原生表现设置可在「对局设置 → 表现」切换。")
		W.action(_body,"青璃杀 · 原生牌桌","NativeAppearance","表现设置",_show_option.bind("appearance"))
		return
	match _extension:
		"data_packs":
			var page := DataPackPage.new()
			page.name = "DataPackPage"
			page.repository = pack_repository
			_body.add_child(page)
		"static":
			var page := StaticPage.new()
			page.preview_hero = _preview_hero
			page.voice_preview_requested.connect(func(hero: String) -> void: voice_preview_requested.emit(hero))
			_body.add_child(page)
		"dynamic":
			var page := DynamicPage.new()
			page.preview_hero = _preview_hero
			_body.add_child(page)
		_:
			var entry: Array = Catalog.EXTENSIONS[_extension]
			W.heading(_body, entry[0])
			W.value(_body, "来源", entry[1], true)
			W.hint(_body, Catalog.DESCRIPTIONS.get(_extension, "保留独立入口。原扩展功能尚未移植，不会在后台执行。"))
			if _extension == "desktop":
				W.action(_body, "窗口与比例", "OpenDisplayOptions", "显示设置", _show_option.bind("display"))
			elif _extension == "base":
				W.action(_body, "界面主题", "OpenThemeOptions", "外观设置", _show_option.bind("appearance"))


func _build_gallery(heroes: bool) -> void:
	W.heading(_body, "当前原生武将" if heroes else "当前原生卡牌")
	var gallery := HFlowContainer.new()
	gallery.add_theme_constant_override("h_separation", 17)
	gallery.add_theme_constant_override("v_separation", 13)
	_body.add_child(gallery)
	if heroes:
		for id: String in C.HERO_ORDER:
			var hero := HeroTile.instantiate()
			hero.custom_minimum_size = Vector2(122, 166)
			gallery.add_child(hero)
			hero.show_candidate(id)
	else:
		var shown := {}
		for spec: Array in C.DECK.SPECS:
			if shown.has(spec[2]):
				continue
			var card := CardTile.instantiate()
			card.custom_minimum_size = Vector2(98, 132)
			gallery.add_child(card)
			card.setup({"id": shown.size(), "suit": spec[0], "rank": spec[1], "type": spec[2]}, false, false, false, true)
			shown[spec[2]] = true
	W.hint(_body, "这里只展示当前已接入的内容。")


func _sync_voice_link() -> void:
	if _link != null:
		_link.set_pressed_no_signal(Prefs.live().skin_voices)


func sync(fast: bool, sound: bool, device: String) -> void:
	if _speed != null:
		_speed.set_pressed_no_signal(fast)
	if _sound != null:
		_sound.set_pressed_no_signal(sound)
	if _status != null:
		_status.text = device


func sync_window_options(options: Dictionary) -> void:
	if _resolution == null:
		return
	_display_mode.disabled = not options.mode_available
	_display_mode.select(1 if options.mode == "fullscreen" and options.mode_available else 0)
	_resolution_kind = options.resolution_kind
	var label := _resolution.get_parent().get_child(0) as Label
	label.text = options.resolution_label
	if _resolution_choices != options.resolution_choices:
		_resolution_choices = options.resolution_choices
		W.set_choices(_resolution, _resolution_choices, options.resolution)
	else:
		for i in range(_resolution.item_count):
			if _resolution.get_item_metadata(i) == options.resolution:
				_resolution.select(i)
				break
	_display_note.text = "窗口预设改变游戏窗口像素；全屏预设改变渲染像素。不修改系统显示模式。"
	if not options.mode_available:
		_display_note.text = "窗口大小由宿主管理；可以选择渲染分辨率。独立运行时可调整窗口。"
	if options.fallback:
		_display_note.text += " 所保存的预设不适合当前屏幕，已回退到自动。"


func _click_back() -> void:
	menu_sound_requested.emit("label")
	close_requested.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_click_back()
