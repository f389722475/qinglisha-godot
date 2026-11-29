extends Panel
## Original PC ChrTip: nonmodal help at the caller's original anchor, constrained to the view.
const Local := preload("res://appearance/local_resources.gd")
const NativeData := "original_pc/character_inspection/candidate-info.json"
const Ink := preload("res://presentation/original_pc/hud/board_hud_art.gd")
const BODY_WIDTH := 400.0
# ChrTip:L8 shadow extents + L18 padding. Bottom shadow is deliberately deeper.
const LEADING := Vector2(48,30) # left 18+30, top 10+20
const TRAILING := Vector2(59,59) # right 29+30, bottom 39+20
const FONT_SIZE := 26
const NAME_COLOR := Color("#fcff0a")
const TEXT_COLOR := Color("#ded5a7")

static var _source_rows: Dictionary
static var _source_loaded := false

var _anchor := Vector2.ZERO
var _body: RichTextLabel
var _paragraphs := 0


static func source_data(native_key: String) -> Dictionary:
	if not _source_loaded:
		_source_loaded = true
		var path := Local.path_for(NativeData)
		if FileAccess.file_exists(path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary: _source_rows = parsed
	return _source_rows.get(native_key,{})


func configure(brief: String, anchor: Vector2, bounds: Rect2) -> void:
	accessibility_name = brief
	_paragraphs = brief.count("\n")+1
	_anchor = anchor
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel",Ink.style(&"deck_paper",45))
	_body = RichTextLabel.new()
	_body.name = "Brief"
	_body.mouse_filter = MOUSE_FILTER_IGNORE
	_body.add_theme_font_override("normal_font",Ink.FONT)
	_body.add_theme_font_size_override("normal_font_size",FONT_SIZE)
	_body.add_theme_color_override("default_color",TEXT_COLOR)
	_body.add_theme_constant_override("line_separation",0)
	_body.scroll_active = false
	add_child(_body)
	_body.position = LEADING
	for line: String in brief.split("\n"):
		if _body.get_total_character_count()>0:
			_body.add_text("\n")
		var colon := line.find("：")
		if colon>0 and not line.left(colon).contains(" ") and not line.left(colon).contains("\t"):
			_body.push_color(NAME_COLOR)
			_body.add_text(line.left(colon))
			_body.pop()
			_body.add_text(": "+line.substr(colon+1))
		else:
			_body.add_text(line)
	fit(bounds)


func reanchor(anchor: Vector2, bounds: Rect2) -> void:
	_anchor = anchor
	fit(bounds)


func fit(bounds: Rect2) -> void:
	_body.size = Vector2(minf(BODY_WIDTH,maxf(1.0,bounds.size.x-LEADING.x-TRAILING.x)),1.0)
	# Shrinking a wrapped line to the widest glyph run can rewrap the last line.
	# Preserve the wrap width for multi-line runs and measure at the final width.
	if _body.get_line_count()<=_paragraphs:
		_body.size.x = minf(_body.size.x,ceilf(_body.get_content_width())+2)
	var text_height := ceilf(_body.get_content_height())
	var usable_height := maxf(1.0,bounds.size.y-LEADING.y-TRAILING.y)
	_body.scroll_active = text_height>usable_height
	_body.size = Vector2(_body.size.x,minf(usable_height,text_height+2))
	size = _body.size + LEADING + TRAILING
	# The original is bottom-left anchored at (touchX,touchY) in Y-up.
	position = Vector2(
		clampf(_anchor.x,bounds.position.x,maxf(bounds.position.x,bounds.end.x-size.x)),
		clampf(_anchor.y-size.y,bounds.position.y,maxf(bounds.position.y,bounds.end.y-size.y))
	)
