extends Control
## Local, first-ring view of the authored ChrRelationFrameLayer graph.
const ART := "lobby/collection_relations/"
const DESIGN := Vector2(1334,750)
const CENTER := Vector2(667,355)
const PAGE_SIZE := 8
const COLORS := ["blue","red","yellow"]

var _app: Control
var _area := Rect2(Vector2.ZERO,DESIGN)
var _source: Dictionary
var _paper: TextureRect
var _atlas: Texture2D
var _icon_mask: Shader
var _graph: Control
var _story: ColorRect
var _story_button: Button
var _title: Label
var _pager: Label
var _prev: Button
var _next: Button
var _origin: String
var _hero: String
var _page := 0
var _trail: Array[Vector2i] = []
var _home: Button


static func read_source(base: String) -> Dictionary:
	var path := base + ART + "relation-index.json"
	if not FileAccess.file_exists(path) or not ResourceLoader.exists(base+ART+"chr_relation_bg.jpg") 			or not ResourceLoader.exists(base+ART+"relation-icons.png") or not ResourceLoader.exists(base+ART+"pubtn_chr_relation.png"):
		return {}
	var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if decoded is Dictionary and decoded.get("links") is Dictionary and decoded.get("stories") is Dictionary 			and decoded.get("names") is Dictionary and decoded.get("icons") is Dictionary:
		return decoded
	return {}


func build(host: Control, data: Dictionary, starting_hero: String) -> void:
	_app = host
	_source = data
	_origin = starting_hero
	_hero = starting_hero
	size = DESIGN
	mouse_filter = MOUSE_FILTER_IGNORE
	_paper = _app._tex(self,ART+"chr_relation_bg.jpg",CENTER,DESIGN)
	_paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_atlas = load(_app.BASE+ART+"relation-icons.png")
	_icon_mask = Shader.new()
	_icon_mask.code = """
		shader_type canvas_item;
		uniform vec4 uv_box;
		void fragment() {
			vec2 local_uv = (UV - uv_box.xy) / uv_box.zw;
			COLOR.a *= 1.0 - smoothstep(0.485, 0.5, distance(local_uv, vec2(0.5)));
		}
	"""
	_title = _app._label(self,"",33,Vector2(667,50),Vector2(600,60))
	_title.name = "CollectionRelationTitle"
	_title.add_theme_color_override("font_color",Color("#f7dea8"))
	_app._label(self,"点击武将切换中心 · 点击关系查看原包典故",19,Vector2(667,652),Vector2(620,30))
	_pager = _app._label(self,"",20,Vector2(667,699),Vector2(150,44))
	_pager.name = "CollectionRelationPage"
	_prev = _control(self,"CollectionRelationPrevious","上一组",Vector2(499,699),_turn.bind(-1))
	_next = _control(self,"CollectionRelationNext","下一组",Vector2(835,699),_turn.bind(1))
	_home = _control(self,"CollectionRelationHome","回到起点",Vector2(205,699),_go_home)
	_render(true)


func relayout(area: Rect2) -> void:
	_area = area
	_paper.position = area.position
	_paper.size = area.size
	if is_instance_valid(_story):
		# Full viewport hit blocker, with its content staying on the design plane.
		var curtain := _story.get_node("Curtain") as ColorRect
		curtain.position = area.position
		curtain.size = area.size


func back() -> bool:
	# The top-right corner and Escape use the same nested back order.
	if is_instance_valid(_story):
		_close_story()
		return true
	if not _trail.is_empty():
		var previous: Vector2i = _trail.pop_back()
		_hero = str(previous.x)
		_page = previous.y
		_render(true)
		return true
	return false


func _control(parent: Control,id: String, label: String, point: Vector2, cb: Callable) -> Button:
	return _app._image_button(parent,id,label,"lobby/person_info/public-btn7-bg.png",point,Vector2(142,46),cb,label,"MidButton")


func _go_home() -> void:
	_trail.clear()
	_hero = _origin
	_page = 0
	_render(true)


func _turn(delta: int) -> void:
	_page += delta
	_render(false)
	var arrow := _next if delta>0 else _prev
	if arrow.disabled: arrow = _prev if delta>0 else _next
	if not arrow.disabled: arrow.grab_focus()


func _recenter(hero: String) -> void:
	if hero==_hero or not _source.links.has(hero): return
	_trail.append(Vector2i(int(_hero),_page))
	_hero = hero
	_page = 0
	_render(true)


func _render(focus_story: bool) -> void:
	if is_instance_valid(_graph):
		remove_child(_graph)
		_graph.queue_free()
	_graph = Control.new()
	_graph.name = "RelationGraph"
	_graph.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_graph)
	move_child(_graph,1)
	var refs: Array = _source.links.get(_hero,[])
	var pages := maxi(1,ceili(float(refs.size())/PAGE_SIZE))
	_page = clampi(_page,0,pages-1)
	_pager.text = "%d / %d" % [_page+1,pages]
	_prev.disabled = _page==0
	_next.disabled = _page>=pages-1
	for button: Button in [_prev,_next]:
		button.modulate = Color("#83847e") if button.disabled else Color.WHITE
	_home.visible = _hero!=_origin or not _trail.is_empty()
	var hero_name: String = _source.names.get(_hero,_hero)
	_title.text = "武将关系图 · "+hero_name
	_figure(_graph,_hero,hero_name,CENTER,126)
	var first: Button
	var entries := refs.slice(_page*PAGE_SIZE,(_page+1)*PAGE_SIZE)
	for i in entries.size():
		var rid := str(int(entries[i]))
		var data: Dictionary = _source.stories.get(rid,{})
		if data.is_empty(): continue
		# Fixed first ring and local pagination. The original additionally draws multi-hop chains.
		var arc := -PI/2 + TAU*float(i)/maxi(2,entries.size())
		var point := CENTER + Vector2(cos(arc)*410,sin(arc)*220)
		var kind := COLORS[clampi(int(data.type)-1,0,2)] as String
		var line := _app._tex(_graph,ART+"rel_line_"+kind+".png",(CENTER+point)/2,Vector2(120,2)) as TextureRect
		var length := CENTER.distance_to(point)
		line.size.x = length
		line.position = (CENTER+point)/2-Vector2(length/2,1)
		line.pivot_offset = line.size/2
		line.rotation = (point-CENTER).angle()
		_graph.move_child(line,0)
		var members: Array = data.members.filter(func(member:Dictionary)->bool:return str(int(member.id))!=_hero)
		if members.is_empty(): members = data.members
		var shown := mini(members.size(),3)
		for j in shown:
			var member: Dictionary = members[j]
			var id := str(int(member.id))
			var where := point + Vector2(82*(j-float(shown-1)/2),-8)
			_figure(_graph,id,member.name,where,64)
			if _source.links.has(id) and id!=_hero:
				var jump := _app._hit(_graph,"CollectionRelationHero_%s_%s"%[rid,id],"查看"+str(member.name)+"的关系",where,
					Vector2(69,69),_recenter.bind(id),"MidButton") as Button
				jump.tooltip_text = jump.accessibility_name
		var more := "  +%d"%(members.size()-shown) if members.size()>shown else ""
		var b := _app._hit(_graph,"CollectionRelationStory_"+rid,data.name+"·查看典故",
			point+Vector2(0,58),Vector2(156,40),_open_story.bind(rid),"MidButton") as Button
		var backing := ColorRect.new()
		backing.color = Color("#141c31ed")
		backing.position = Vector2(1,7)
		backing.size = Vector2(154,26)
		backing.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(backing)
		_app._tex(b,ART+"rel_story_"+kind+".png",Vector2(23,20),Vector2(36,12))
		var caption: Label = _app._label(b,data.name+more,20,Vector2(100,20),Vector2(110,40))
		caption.clip_text = true
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if not is_instance_valid(first): first = b
	if focus_story and is_instance_valid(first): first.grab_focus()


func _figure(parent: Control, id: String, text: String, at: Vector2, span: float) -> void:
	var base := _app._tex(parent,ART+"rel_icon_bg.png",at,Vector2.ONE*span) as TextureRect
	base.name = "RelationIcon_"+id
	var coords: Array = _source.icons.get(id,[])
	if coords.size()==4:
		var tile := AtlasTexture.new()
		tile.atlas = _atlas
		tile.region = Rect2(float(coords[0]),float(coords[1]),float(coords[2]),float(coords[3]))
		tile.filter_clip = true
		var face := _app._tex(base,"",base.size/2,base.size*0.86) as TextureRect
		face.name = "RelationPortrait"
		face.texture = tile
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var mat := ShaderMaterial.new()
		mat.shader = _icon_mask
		var extent := _atlas.get_size()
		mat.set_shader_parameter("uv_box",Vector4(tile.region.position.x/extent.x,tile.region.position.y/extent.y,
			tile.region.size.x/extent.x,tile.region.size.y/extent.y))
		face.material = mat
	var label: Label = _app._label(base,text,20 if span>90 else 17,Vector2(span/2,span+8),Vector2(92 if span<90 else 152,31))
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _open_story(id: String) -> void:
	if is_instance_valid(_story): return
	var data: Dictionary = _source.stories.get(id,{})
	if data.is_empty(): return
	_story_button = _graph.get_node("CollectionRelationStory_"+id)
	_story = ColorRect.new()
	_story.name = "CollectionRelationStoryPanel"
	_story.color = Color.TRANSPARENT
	_story.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_story)
	# A veil above the graph but below the shared top-right back button.
	var curtain := ColorRect.new()
	curtain.name = "Curtain"
	curtain.color = Color(0,0,0,0.58)
	curtain.mouse_filter = MOUSE_FILTER_STOP
	_story.add_child(curtain)
	relayout(_area)
	var fill := ColorRect.new()
	fill.color = Color("#221b19")
	fill.mouse_filter = MOUSE_FILTER_IGNORE
	fill.size = Vector2(630,310)
	fill.position = CENTER-fill.size/2
	_story.add_child(fill)
	_app._tex(_story,"lobby/collection/chr_detail_des_bg.png",CENTER,Vector2(650,332))
	_app._label(_story,data.name,35,CENTER-Vector2(0,110),Vector2(550,64))
	var names: PackedStringArray = []
	for member: Dictionary in data.members: names.append(member.name)
	_app._label(_story," · ".join(names),21,CENTER-Vector2(0,56),Vector2(560,55))
	var text := RichTextLabel.new()
	text.name = "CollectionRelationStoryText"
	text.mouse_filter = MOUSE_FILTER_IGNORE
	text.scroll_active = false
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.add_theme_font_override("normal_font",load(_app.FONT))
	text.add_theme_font_size_override("normal_font_size",22)
	text.add_theme_color_override("default_color",Color("#f4dfbb"))
	text.text = data.story if not str(data.story).is_empty() else "原包未提供典故正文。"
	text.position = CENTER+Vector2(-272,-26)
	text.size = Vector2(544,111)
	_story.add_child(text)
	var close := _control(_story,"CollectionRelationStoryClose","返回关系图",CENTER+Vector2(0,122),_close_story)
	close.focus_neighbor_left = NodePath(".")
	close.focus_neighbor_right = NodePath(".")
	close.focus_neighbor_top = NodePath(".")
	close.focus_neighbor_bottom = NodePath(".")
	close.focus_next = NodePath(".")
	close.focus_previous = NodePath(".")
	close.grab_focus()


func _close_story() -> void:
	remove_child(_story)
	_story.queue_free()
	_story = null
	if is_instance_valid(_story_button): _story_button.grab_focus()
	_story_button = null
