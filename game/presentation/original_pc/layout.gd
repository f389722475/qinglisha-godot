extends RefCounted
## Small layout primitives; no asset lookup, button theme or fallbacks from another client.
const SUB:=Color("#e0d0b5")
const GOLD:=Color("#f1ce85")
const ERROR:=Color("#ffac96")

static func fit(node:Control,parent:Control)->void:
	parent.add_child(node);node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func clear(node:Node)->void:
	for child in node.get_children():node.remove_child(child);child.queue_free()

static func hbox(gap:int)->HBoxContainer:
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",gap);row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return row

static func label(words:String,points:int,ink:Color)->Label:
	var l:=Label.new();l.text=words;l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font",preload("res://assets/local/original_pc/player/wenq.ttf"))
	l.add_theme_font_size_override("font_size",points);l.add_theme_color_override("font_color",ink);return l

static func box(bg:Color,edge:=Color.TRANSPARENT,radius:=0,inset:=0,weight:=1)->StyleBoxFlat:
	var b:=StyleBoxFlat.new();b.bg_color=bg;b.border_color=edge;b.set_corner_radius_all(radius);b.set_border_width_all(weight)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:b.set_content_margin(side,inset)
	return b
