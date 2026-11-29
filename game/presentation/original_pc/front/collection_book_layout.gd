extends RefCounted
## UiCltWarr:L2770–2865, L3982–4098 and ItemSkinNew.
const ART := "lobby/collection_book/"
const GROUP_TITLE := 40.0
const GROUP_ROW := 280.0
const SKIN_CARD := Vector2(164,275)
const SKIN_GAP := 30.0
const NAME_PLATE := Vector2(45,164) # game_skill_name_bg logical sprite size.


static func read(base: String) -> Dictionary:
	var path := base+ART+"book-index.json"
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return doc if doc is Dictionary and int(doc.get("schema",0))==1 else {}


static func group_title(host: Control, node: Control, title: String, width: float) -> void:
	var label: Label = host._label(node,title,30,Vector2(width/2,20),Vector2(width,40))
	label.name = "GroupCaption"
	label.add_theme_color_override("font_color",Color("#d5ab5a"))
	label.add_theme_color_override("font_outline_color",Color("#3b2008"))
	label.add_theme_constant_override("outline_size",2)
	var span := label.get_theme_font("font").get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,30).x
	for side in [-1,1]:
		var x: float = width/2 + side*(span/2+24)
		var mark: TextureRect = host._tex(node,ART+"warr_light_group_1.png",Vector2(x,24),Vector2(23,22))
		mark.flip_h = side==1
		var length := width/2-span/2-24-10-16
		if length>=20:
			var rule: TextureRect = host._tex(node,ART+"warr_light_group_2.png",Vector2(x+side*(length/2+16),24),Vector2(length,2))
			rule.flip_h = side==1


static func skin_card(host: Control, button: Button, row: Dictionary, grade: int) -> void:
	var frame: TextureRect = host._tex(button,"lobby/skin_shelf/skinFrm%d.png"%(grade if grade in [2,3,4,5] else 1),
		Vector2(82,SKIN_CARD.y-123.5),Vector2(164,247))
	frame.name = "SkinBookFrame"
	var texture := load(row.path) as Texture2D
	if texture != null:
		var extent := texture.get_size()
		var art: TextureRect = host._tex(frame,"",frame.size-Vector2(10,10)-extent/2,extent)
		art.name = "SkinBookPortrait"
		art.texture = texture
	# ItemSkinNew has a separate vertical name and rarity state; no general stars,
	# account ownership, limited-time flags or skin count are synthesized here.
	var caption: String = String(row.name).get_slice("*",0)
	var name: Label = host._label(frame,"\n".join(caption.split("",false)),20,Vector2(16,102),Vector2(28,154))
	name.name = "SkinBookName"
	name.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	name.add_theme_constant_override("line_spacing",-3)
	name.clip_text = true
	var grade_icon := "lobby/skin_shelf/skinGrade%d.png"%grade
	if ResourceLoader.exists(host.BASE+grade_icon,"Texture2D"):
		var badge: Texture2D = load(host.BASE+grade_icon)
		host._tex(frame,grade_icon,Vector2(163-badge.get_width()/2.0,6),badge.get_size()).name = "SkinBookGrade"


# UIScrollView responds to a desktop pointer drag and suppresses the
# associated card activation; standard ScrollContainer only pans by touch.
class SkinLane extends ScrollContainer:
	var clip_view: Control
	var _tracking := false
	var _dragged := false
	var _origin := Vector2.ZERO
	var _start := 0

	func card_blocked() -> bool:
		return _dragged

	func _input(event: InputEvent) -> void:
		if not is_visible_in_tree():
			_tracking = false
			_dragged = false
			return
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				var canvas_pos: Vector2 = event.position
				var in_book := Rect2(Vector2.ZERO,clip_view.size).has_point(
					clip_view.get_global_transform_with_canvas().affine_inverse()*canvas_pos)
				_tracking = in_book and Rect2(Vector2.ZERO,size).has_point(
					get_global_transform_with_canvas().affine_inverse()*canvas_pos)
				_dragged = false
				_origin = get_global_transform_with_canvas().affine_inverse()*canvas_pos
				_start = scroll_horizontal
			elif _tracking:
				_tracking = false
				_release_drag.call_deferred()
		elif event is InputEventMouseMotion and _tracking:
			var delta: Vector2 = get_global_transform_with_canvas().affine_inverse()*event.position-_origin
			if not _dragged and absf(delta.y)>absf(delta.x) and absf(delta.y)>7.0:
				_tracking = false
				return
			if _dragged or absf(delta.x)>7.0:
				_dragged = true
				scroll_horizontal = _start-roundi(delta.x)

	func _release_drag() -> void:
		_dragged = false
