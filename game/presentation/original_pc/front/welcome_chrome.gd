extends Control
## LoginScene: native images have their own edge anchors, independent of the center form.

signal panel_requested(topic: String)

const FRONT := "res://assets/local/original_pc/front/"
const CHROME := "res://assets/local/original_pc/front_welcome/"
const FONT := "res://assets/local/original_pc/player/wenq.ttf"
const DESIGN := preload("res://presentation/display_surface.gd").RETAIL_PC

var _right := Control.new()
var _footer := Control.new()
var _scrim := ColorRect.new()
var _version := Label.new()
var _age: TextureButton


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	# LoginScene L673–716: narrow artwork above a separate, full-width translucent layer.
	_scrim.name = "WelcomeFooterScrim"
	_scrim.mouse_filter = MOUSE_FILTER_IGNORE
	_scrim.color = Color(0, 0, 0, 128.0 / 255)
	add_child(_scrim)
	_add_group(_footer, "WelcomeFooter")
	_sprite(_footer, "LogoStrip", FRONT + "bottom.png", Vector2.ZERO)
	var disclosure := Label.new()
	disclosure.name = "LocalDisclosure"
	disclosure.text = "青璃杀 · 本地演示\n界面参考《三国杀》PC 4.6.1.0；原版素材归相应权利方。\n本客户端不连接官方服务，请勿输入真实账号密码。"
	_style_text(disclosure, 20, Color8(215, 192, 156), Color.BLACK, 2, -4.0)
	_footer.add_child(disclosure)
	disclosure.position = Vector2(295, 43)

	# L1126–1150 gives the version label its own top-left anchor. Never show Unity's V1.0.
	_version.name = "WelcomeVersion"
	var release := String(ProjectSettings.get_setting("application/config/version", ""))
	_version.text = "青璃杀" if release.is_empty() else "V" + release
	_style_text(_version, 25, Color.WHITE, Color8(55, 48, 44), 3, -3.0)
	add_child(_version)

	# L1152–1185: the three decorative pieces use one right anchor, not a scaled screenshot.
	_add_group(_right, "WelcomeTopRight")
	_sprite(_right, "RightCorner", FRONT + "login-btns-right-top-03.png", Vector2(-249, 0))
	_sprite(_right, "RightFill", FRONT + "login-btns-right-top-02.png", Vector2(-294, 0))
	_sprite(_right, "RightEnd", FRONT + "login-btns-right-top-01.png", Vector2(-444, 0))
	# L1283–1344: service comes first from the right, then the announcement.
	var service := _button(_right, "WelcomeService", "客服 · 本地帮助", "login-btn-customservice.png", "service")
	if service:
		service.position = Vector2(-service.size.x, 10)
	var notice := _button(_right, "WelcomeNotice", "公告", "login-btn-gonggao.png", "notice")
	if notice:
		notice.position = Vector2(-notice.size.x - (service.size.x if service else 0), 0)
	_age = _button(self, "WelcomeAge", "适龄提醒", "login_age_alert.png", "age")
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var k := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	if k <= 0.0:
		return
	_right.position = Vector2(size.x, 0)
	_right.scale = Vector2.ONE * k
	_footer.position = Vector2((size.x - DESIGN.x * k) * 0.5, size.y - 118 * k)
	_footer.scale = Vector2.ONE * k
	_scrim.position = Vector2(0, size.y - 81 * k)
	_scrim.size = Vector2(size.x, 81 * k)
	_version.position = Vector2(10, 15) * k
	_version.scale = Vector2.ONE * k
	if _age:
		_age.position = Vector2(10 * k, size.y - (117 + _age.size.y) * k)
		_age.scale = Vector2.ONE * k


func _add_group(group: Control, id: String) -> void:
	group.name = id
	group.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(group)


func _sprite(parent: Control, id: String, path: String, at: Vector2) -> void:
	if not ResourceLoader.exists(path):
		return
	var view := TextureRect.new()
	view.name = id
	view.texture = load(path)
	view.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(view)
	view.position = at


func _button(parent: Control, id: String, title: String, file: String, topic: String) -> TextureButton:
	var path := CHROME + file
	if not ResourceLoader.exists(path):
		return null
	var button := TextureButton.new()
	button.name = id
	button.accessibility_name = title
	button.tooltip_text = title
	button.texture_normal = load(path)
	button.size = button.texture_normal.get_size()
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	parent.add_child(button)
	button.button_down.connect(func() -> void: button.self_modulate = Color("#d4bfa2"))
	button.button_up.connect(func() -> void: button.self_modulate = Color.WHITE)
	button.pressed.connect(func() -> void: panel_requested.emit(topic))
	return button


func _style_text(label: Label, px: int, color: Color, outline: Color, stroke: int, kerning: float) -> void:
	label.mouse_filter = MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(FONT):
		var face := FontVariation.new()
		face.base_font = load(FONT)
		face.spacing_glyph = int(kerning)
		label.add_theme_font_override("font", face)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", outline)
	label.add_theme_constant_override("outline_size", stroke)
	label.add_theme_constant_override("line_spacing", 2)
