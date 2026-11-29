extends "res://tests/test_native_demo_front.gd"
## Real Windows hall input and framebuffer; no official account or graph services.
const Collection := preload("res://presentation/original_pc/front/hall_collection_view.gd")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out),"isolated Windows client"): return
	create_timer(80.0).timeout.connect(func()->void:printerr("PC_HALL_RELATIONS timeout");quit(1))
	root.size=Vector2i(1334,750)
	app=(load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",10.0) or not await tap("EnterGame") or not await wait_for("login") 			or not await signin("local-hall-relations",PASS_A): return
	AudioServer.set_bus_mute(0,true)
	var account: Dictionary=app.accounts.current.duplicate(true)
	if not await tap("Characters"): return
	var pane: Collection=app._overlay.get_node("CollectionPane")
	if not await collection_query("刘备"):return
	if not await tap("SearchResult_1"): return
	if not ck(pane._relations.links.size()==103 and pane._relations.stories.size()==151
			and btn("CollectionRelations").get_child(0).texture.get_size()==Vector2(103,80),
			"source-driven entry and complete installed lookup, not an unconditional button"): return
	if not await tap("CollectionSpell1") or not await tap("CollectionVoicePreview") or not await tap("CollectionTake_32_1") or not ck(pane._voice.playing,"preview the second skill before leaving detail"): return
	if not await tap("Close"): return
	await _draw("01-detail-entry.png")
	if not await tap("CollectionRelations"): return
	var graph: Control=pane._relation_view
	var label: Label=graph.get_node("CollectionRelationTitle")
	var pages: Label=graph.get_node("CollectionRelationPage")
	if not ck(not pane._detail.visible and not pane._voice.playing and label.text.ends_with("刘备")
			and pages.text=="1 / 4" and not btn("CollectionRelationNext").disabled
			and graph._paper.texture.resource_path.ends_with("chr_relation_bg.jpg")
			and graph._graph.get_node("RelationIcon_1/RelationPortrait").texture is AtlasTexture,
			"real separate graph, authored Liu Bei groups and matching native portrait"): return
	await _draw("02-liubei-graph.png")
	if not await tap("CollectionRelationStory_1"): return
	var story: RichTextLabel=graph._story.get_node("CollectionRelationStoryText")
	if not ck(story.text.contains("肝胆相照两昆仑") and story.size.x==544 and story.get_content_height()<=story.size.y and story.get_content_width()<=story.size.x and btn("CollectionRelationStoryClose").has_focus(),
			"same source row opens its exact story and receives focus"): return
	root.size=Vector2i(1024,768)
	await frames(8)
	var jump:=btn("CollectionRelationHero_1_2")
	await click_here(jump.get_global_transform_with_canvas()*(jump.size/2))
	if not ck(graph._hero=="1" and is_instance_valid(graph._story),"4:3 veil blocks recentering underneath the story"): return
	await _draw("03-peach-garden-4x3.png")
	var esc:=InputEventKey.new()
	esc.keycode=KEY_ESCAPE
	esc.pressed=true
	root.push_input(esc,true)
	await frames()
	if not ck(graph._story==null and btn("CollectionRelationStory_1").has_focus(),"Escape restores story-button focus only"): return
	if not await tap("CollectionRelationHero_1_2") or not ck(label.text.ends_with("关羽") and pages.text=="1 / 3"
			and btn("CollectionRelationHome").visible,"linked installed profile becomes the graph center"): return
	if not await tap("Close") or not ck(label.text.ends_with("刘备") and pages.text=="1 / 4","corner back returns to prior graph subject"): return
	if not await tap("CollectionRelationNext") or not ck(pages.text=="2 / 4" and btn("CollectionRelationStory_1")==null,
			"actual second page has different authored groups"): return
	if not await tap("Close") or not ck(pane._detail.visible and pane._skill==1 and btn("CollectionRelations").has_focus(),
			"return restores originating detail, previously chosen skill and focus"): return
	if not await tap("Close"): return
	var unsupported: Dictionary = {}
	for row: Dictionary in pane._all:
		if not pane._relations.links.has(str(row.hero_id)):
			unsupported=row
			break
	if not ck(not unsupported.is_empty(),"has a locally installed general without relationship data"): return
	if not await collection_query("#"+unsupported.id):return
	if not await tap("SearchResult_"+unsupported.id) or not ck(btn("CollectionRelations")==null,
			"uncatalogued subject does not get an invented entry"): return
	if not await tap("Close") or not await tap("Close") or not await tap("Skins"): return
	pane=app._overlay.get_node("CollectionPane")
	var skin: Dictionary={}
	for row: Dictionary in pane._all:
		if str(row.hero_id)=="1":
			skin=row
			break
	if not ck(not skin.is_empty(),"installed Liu Bei skin"): return
	if not await collection_query("#"+skin.id):return
	if not await tap("SearchResult_"+skin.id) or not await tap("CollectionRelations"): return
	root.size=Vector2i(1580,650)
	await frames(8)
	graph=pane._relation_view
	if not ck(graph._hero=="1" and graph._paper.size.x>1334 and graph._paper.texture!=null,
			"skin route shares general relationship data and the background follows an ultrawide viewport"): return
	await _draw("04-skins-relationship-wide.png")
	if not await tap("Close") or not ck(pane._selection==skin.id and pane._detail.visible,"skin preview remains unchanged after returning"): return
	if not ck(account==app.accounts.current,"graph does not write local or official account status"): return
	_write()
	print("PC_HALL_RELATIONS PASS ",proofs.size())
	quit()
