extends "res://tests/test_pc_wuyi_input.gd"
## Physical/virtual CardTile and the public stack are mounted from real commits, never forged card events.
const Played := preload("res://presentation/original_pc/table/played_stack.gd")
const Cues := preload("res://presentation/public_battle_cues.gd")
const FACES := { "": "1_0", "fire": "1_6", "thunder": "1_7", "shan": "2_0" }


func confirm_event() -> Dictionary:
	for e: Dictionary in k._events:
		if Cues.is_wuyi_virtual(e, 8): return e
	return {}


func illustration(tile: Tile) -> Dictionary:
	if tile == null: return {}
	for layer: Dictionary in tile._layers:
		if String(layer.frame).begins_with("card_texture_"): return layer
	return {}


func expected(layer: Dictionary, printed: String, y: float) -> bool:
	var tex := layer.get("texture") as Texture2D
	return (tex != null and tex.get_size() == Vector2(118,110) and layer.get("at") == Vector2(9,y)
		and tex.resource_path.get_file() == "card_texture_925_%s.png" % printed)


func stack_view(viewer: int) -> Dictionary:
	var view := k.view_for(viewer)
	view.merge({"fast":false,"replay":true,"playing":false})
	return view


func actual_case(style: String) -> bool:
	if not (boot() and reach(0,"play") and play("use",1,0)): return false
	if style == "shan":
		if not (reach(1,"play") and play("use",4,0) and reach(0,"dodge") and submit(form_op("respond","").id).ok):
			return false
	else:
		if not submit(form_op("use",style,1).id).ok: return false
	return not confirm_event().is_empty()


func public_rules() -> void:
	for style: String in FACES:
		if not check(actual_case(style), "natural committed event "+style): return
		var e := confirm_event()
		var stamp := "Played_%d" % int(e.seq)
		var own := stack_view(0)
		var other := stack_view(1)
		for view: Dictionary in [own, other]:
			var stack := Played.new()
			root.add_child(stack)
			stack.sync_view(view,"off",false)
			var tile := stack.get_node_or_null(stamp) as Tile
			if not check(expected(illustration(tile), FACES[style], 61) and tile._virtual_mark != null,
				"public native 925 face from true event at (9,61), observer=%d style=%s" % [view.viewer,style]):
				stack.free()
				return
			stack.sync_view(view,"off",false)
			check(tile == stack.get_node_or_null(stamp) and not e.has("shown") and e.materials.is_empty(),
				"same event only once, no fake physical material")
			stack.free()
		# Observer fallback for a copied/out-of-character skill is a presenter A/B:
		# the real card event stays byte-identical; only the source's public roster identity varies.
		other.players[e.actor].hero = H.key(3)
		var fallback := Played.new()
		root.add_child(fallback)
		fallback.sync_view(other,"off",false)
		var generic := fallback.get_node_or_null(stamp) as Tile
		check(generic != null and not illustration(generic).has("texture") and generic._virtual_mark != null,
			"copied 1673 uses a public standard virtual face, not 925 art")
		fallback.free()
		check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(),true).ok,
			"public-only artwork preserves zones and strict replay")
	var probe := Tile.new()
	root.add_child(probe)
	probe.setup({"type":"shan","id":VIRTUAL_ID,"rank":0,"suit":"","local_virtual_face":true,
		"skill_virtual_mark":true,"pc_wuyi_private_face":true}, false,false,false)
	check(expected(illustration(probe),"2_0",66), "private virtual Dodge art at QiCe y66")
	probe.setup({"type":"sha","id":VIRTUAL_ID,"rank":0,"suit":"","nature":"thunder","local_virtual_face":true,
		"skill_virtual_mark":true,"pc_wuyi_private_face":false},false,false,false)
	check(not illustration(probe).has("texture") and float(illustration(probe).at.y) == 66.0,
		"same tile reused by private virtual Sha, stays an ordinary illustration at QiCe y66")
	probe.setup_back("暗牌")
	check(probe._layers.is_empty() and probe._skill_virtual_mark == null, "card reuse cannot leak art onto a concealed tile")
	probe.free()


func presented_window(style: String, index: int) -> void:
	if not check(boot() and reach(0,"play") and play("use",1,0), "natural mounted play decision"):
		return
	if style == "shan" and not check(reach(1,"play") and play("use",4,0) and reach(0,"dodge"), "natural mounted Dodge decision"):
		return
	await begin_table()
	await click(rail())
	if style != "shan":
		await click(chooser("sha" if style.is_empty() else "sha:"+style))
	var staged := hand(VIRTUAL_ID)
	var layer := illustration(staged)
	check(staged != null and staged.selected and staged._skill_virtual_mark != null and sends == 0
		and not k._events.any(func(e: Dictionary)->bool: return Cues.is_wuyi_virtual(e,8))
		and (expected(layer,"2_0",66) if style == "shan" else not layer.has("texture") and float(layer.at.y) == 66.0),
		"native draft keeps 1673 artwork exclusive to the temporary Dodge")
	await take_photo("%02d-%s-private" % [index, FACES[style]])
	if style != "shan":
		await click(table._layout_seats[1].face_hit)
	await click(button("ConfirmAction"))
	await create_timer(0.58).timeout
	var e := confirm_event()
	var row := table._played.get_node_or_null("Played_%d" % int(e.get("seq",-1))) as Tile
	check(sends == 1 and accepted and row != null and row.is_visible_in_tree()
		and expected(illustration(row), FACES[style], 61) and row._virtual_mark != null and hand(VIRTUAL_ID) == null,
		"confirmed event paints actual public %s art with original marker and no duplicate staged card" % FACES[style])
	await take_photo("%02d-%s-public" % [index+1, FACES[style]])
	await publish()
	check(row == table._played.get_node_or_null("Played_%d" % int(e.get("seq",-1))), "public refresh does not replay its card")
	await end_table()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and (capture.is_empty()
		or (capture.is_absolute_path() and DisplayServer.get_name()=="Windows" and root.size==Vector2i(1334,750))),
		"isolated native-size runtime when capturing"):
		quit(2)
		return
	if capture.is_empty():
		public_rules()
	else:
		var i := 1
		for style: String in FACES:
			await presented_window(style,i)
			i += 2
	print("PC_WUYI_CARD_FACES_PASS" if failures == 0 else "PC_WUYI_CARD_FACES_FAIL")
	quit(int(failures != 0))