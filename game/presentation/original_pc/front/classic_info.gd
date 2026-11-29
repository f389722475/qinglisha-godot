extends RefCounted
## Read-only ModeViews text/inline frames. No account state, markup execution
## or external URLs are involved.
const DATA := "res://presentation/original_pc/front/classic_mode_info.json"
const BADGES := "res://assets/local/original_pc/front/lobby/badges/"
const EXTRA := "res://assets/local/original_pc/classic/info_marks/"

static var _data: Dictionary = {}

static func section(mode: int, id: int) -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		if parsed is Dictionary: _data = parsed
	return _data.get("sections", {}).get("%d/%d" % [mode, id], {})


static func fill(label: RichTextLabel, parts: Array) -> int:
	label.clear()
	var count := 0
	for part: Variant in parts:
		if part is String:
			label.add_text(part)
		else:
			var file: String = _data.get("marks", {}).get(str(int(part[0])), "")
			if file.is_empty(): continue
			var path := BADGES + file
			if not ResourceLoader.exists(path): path = EXTRA + file
			if not ResourceLoader.exists(path): continue
			var icon := load(path) as Texture2D
			var extent := Vector2i((icon.get_size()*float(part[1])).round())
			label.add_image(icon, extent.x, extent.y, Color.WHITE, INLINE_ALIGNMENT_CENTER)
			count += 1
	return count
