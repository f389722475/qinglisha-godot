extends "res://tests/test_native_dengai_target_draft.gd"
const Camp := preload("res://rules/pc_native_divine_campaign_rules.gd")
const Tiles := preload("res://presentation/original_pc/hand/card_tile.gd")
const SHA_FIRE:=0
const BLACK_TRICK:=1
const RED_TRICK:=2
const BLACK_NONTRICK:=3
const DELAY:=33
const RED_REMAIN:=34

func _shift_log(k: K) -> String:
	return "phase=%s active=%d mode=%s hp=%d/%d hand=%s" % [
		k._phase,k._active,k._players[0].get("b42_mode",""),k._players[0].hp,k._players[0].max_hp,k._players[0].hand]


func _fixture(later := false) -> K:
	var heroes := ([2,439,9,10,14,19,25,28] if later else [439,3,9,10,14,19,25,28]).map(func(n: int)->String: return R.key(n))
	var fixed := {0:["heart",7,"tao"],1:["club",10,"tiesuo"],2:["heart",9,"wuzhong"],
		4:["diamond",3,"tao"],32:["spade",3,"guohe"],33:["spade",1,"shandian"],34:["diamond",6,"sha"]}
	var deck:Array=[]
	for i in 150:deck.append(fixed.get(i,["club",8,"sha"]))
	var k:=K.new()
	return k if _check(k.start_military_hero_batch(81,heroes[0],A.EIGHT,
		{"heroes":heroes,"roles":A.roles(A.EIGHT),"deck":deck},R.REVISION_B5_V1),"legal start military8; no injected hero state") else null


func _choice(k: K, actor: int, action: String, card := -2, target := -2, skill := "") -> Dictionary:
	var d:Dictionary=k.view_for(actor).decision
	for op: Dictionary in d.get("options",[]):
		if (op.action==action and (card==-2 or int(op.card)==card)
				and (target==-2 or int(op.target)==target) and (skill.is_empty() or op.skill==skill)):
			return op
	return {}


func _submit(k: K, actor: int, o: Dictionary) -> bool:
	var d:Dictionary=k.view_for(actor).decision
	return not o.is_empty() and k.submit(actor,d.request_id,d.revision,o.id).ok


func _reach(k: K, actor: int, phase: String) -> bool:
	for _i in 120:
		var seat:=k.waiting_seat()
		if seat<0:return false
		var d:Dictionary=k.view_for(seat).decision
		if seat==actor and d.kind==phase:return true
		var picked:=_choice(k,seat,"pass")
		if picked.is_empty():picked=_choice(k,seat,"end")
		if seat==0 and d.kind=="discard":
			for o:Dictionary in d.options:
				if o.action=="discard" and o.card not in [BLACK_TRICK,RED_TRICK,DELAY]:
					picked=o;break
		if picked.is_empty():picked=d.options.front()
		if not _submit(k,seat,picked):return false
	return false


func _display_shape(k: K, actor: int, id: int) -> String:
	for face: Dictionary in k.view_for(actor).hand:
		if int(face.id)==id:
			return String(face.get("native_convert_nature", ""))
	return ""

func _valid_replay(k: K) -> bool:
	return k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(),true).ok


func _run_rules() -> void:
	var k:=_fixture()
	if k==null:
		quit(1)
		return
	var later := _fixture(true)
	_check(later!=null and later._active==0 and 4 in later._players[1].hand
		and _display_shape(later,1,4).is_empty() and Camp.form(later,1,4).is_empty(),
		"before owning a play phase, second seat's true red card remains unconverted")
	if not _check(_reach(k,0,"play"),"normal first play reached"):
		quit(1)
		return
	print("fire ",_shift_log(k))
	var fire:=_choice(k,0,"use",SHA_FIRE,4,Camp.FIRE)
	if not _check(k._players[0].b42_mode=="fire" and k._players[0].hp==int(k._players[0].max_hp)-1
		and _display_shape(k,0,SHA_FIRE)=="fire" and _display_shape(k,0,RED_TRICK)=="fire" and _display_shape(k,0,RED_REMAIN)=="fire"
		and _display_shape(k,0,BLACK_TRICK).is_empty() and _display_shape(k,0,BLACK_NONTRICK).is_empty()
		and not fire.is_empty() and fire.effective=="sha" and _choice(k,0,"heal",SHA_FIRE).is_empty()
		and _choice(k,0,"use",SHA_FIRE,0).is_empty(),
		"actual red physical Tao offers a no-range fire Sha as part of first phase; black twin excluded"):
		quit(1)
		return
	if not _check(_submit(k,0,fire) and _reach(k,0,"play") and SHA_FIRE not in k._players[0].hand
		and _display_shape(k,0,SHA_FIRE).is_empty() and _display_shape(k,0,RED_TRICK)=="fire"
		and _choice(k,0,"use",RED_TRICK,4,Camp.FIRE).is_empty(),
		"after real fire use old tile leaves, other red tiles still convert even after Sha quota exhausted"):
		quit(1)
		return
	if not _check(_submit(k,0,_choice(k,0,"use",32,1)) and _reach(k,0,"dismantle")
		and Camp.form(k,0,RED_TRICK)==Camp.FIRE and _display_shape(k,0,RED_TRICK).is_empty()
		and _submit(k,0,k.view_for(0).decision.options.front()) and _reach(k,0,"play")
		and _display_shape(k,0,RED_TRICK)=="fire",
		"normal black Dismantle opens a non-use card-picker, removes preview only until ordinary play resumes"):
		quit(1)
		return
	var t:int=k._turn
	var hp:int=k._players[0].max_hp
	var active_ev:Array=k._events.filter(func(e:Dictionary)->bool:
		return e.kind=="use" and e.actor==0 and e.get("nature","")=="fire" and int(e.get("target",-1))==4)
	_check(active_ev.size()==1,"engine emitted a real elemental attack at the distant player")
	if not _check(_submit(k,0,_choice(k,0,"end")) and _display_shape(k,0,RED_TRICK).is_empty()
		and RED_TRICK in k._players[0].hand and not Camp.form(k,0,RED_TRICK).is_empty() and k._turn==t,
		"locally still held and rule book has turn stamp, but stage ends overlay immediately"):
		quit(1)
		return
	print("fire display removed ",_shift_log(k))
	if not _check(_reach(k,1,"play") and _display_shape(k,0,RED_TRICK).is_empty() and Camp.form(k,0,RED_TRICK).is_empty() and not k._public_card(RED_TRICK).has("native_convert_nature")
		and _reach(k,0,"play"),"intervening real other playing phase contains no cross-seat conversion"):
		quit(1)
		return
	print("thunder ",_shift_log(k))
	if not _check(k._players[0].b42_mode=="thunder" and k._players[0].max_hp==hp-1
		and _display_shape(k,0,BLACK_TRICK)=="thunder" and _display_shape(k,0,RED_TRICK)=="thunder"
		and _display_shape(k,0,DELAY)=="thunder" and _display_shape(k,0,BLACK_NONTRICK).is_empty()
		and _choice(k,0,"use",BLACK_TRICK,0).is_empty(),"second real play's thunder group includes red/black tricks, delayed and not black basic"):
		quit(1)
		return
	var thunder1:=_choice(k,0,"use",BLACK_TRICK,1,Camp.THUNDER)
	var fired:=_submit(k,0,thunder1) and _reach(k,0,"play")
	var thunder2:=_choice(k,0,"use",DELAY,7,Camp.THUNDER)
	_check(fired and BLACK_TRICK not in k._players[0].hand and not thunder2.is_empty()
		and _submit(k,0,thunder2) and _reach(k,0,"play") and DELAY not in k._players[0].hand
		and _display_shape(k,0,RED_TRICK)=="thunder", "actual normal trick and delayed trick are used as repeated lightning Sha, without quota")
	_check(_submit(k,0,_choice(k,0,"end")) and _display_shape(k,0,RED_TRICK).is_empty() and _valid_replay(k),
		"leaving play clears visual even when same physical card retained; exact old replay and zone balances")
	print("PC_LONGNU_172_HAND_CONVERT_", "PASS" if _errors.is_empty() else "FAIL")
	quit(int(not _errors.is_empty()))
func _shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var pixels:=root.get_texture().get_image()
	_check(pixels!=null and pixels.save_png(_out.path_join(name+".png"))==OK,"capture "+name)
	return pixels


func _pixel_pair(table, host: Session, id: int, nature: String, name: String) -> void:
	var tile := table._row.get_node_or_null("Hand_%d" % id) as Tiles
	var tex := Tiles._convert_names.get(nature) as Texture2D
	if not _check(tile!=null and tile._native_convert_nature==nature and tex!=null
		and tex.get_size()==Vector2(111,38) and tex.resource_path.ends_with("/"+String(Tiles.CONVERT_FRAMES[nature]))
		and Tiles._convert_bg!=null and Tiles._convert_bg.texture.resource_path.ends_with("/guhuotextbg.png"),
		"exact native convert art on a real physical card: "+nature): return
	var active := await _shot(name+"-real")
	var control:=host.current_view().duplicate(true)
	for f: Dictionary in control.hand:
		if f.id==id: f.erase("native_convert_nature")
	table.apply_view(control)
	var plain := await _shot(name+"-same-tile-control")
	var origin := Vector2i(tile.get_global_transform_with_canvas() * ((Tiles.FACE-Tiles.CONVERT_SIZE)*0.5*tile._unit))
	var extent := Vector2i((Tiles.CONVERT_SIZE*tile._unit).ceil())
	var delta := 0
	for x in extent.x:
		for y in extent.y:
			var at:=origin+Vector2i(x,y)
			if Rect2i(Vector2i.ZERO, active.get_size()).has_point(at):
				delta += int(active.get_pixelv(at)!=plain.get_pixelv(at))
	print("PC_LONGNU_REAL_OVERLAY_PIXELS nature=",nature," changed=",delta," extent=",extent)
	_check(delta>150 and tile==table._row.get_node("Hand_%d"%id) and tile._native_convert_nature.is_empty(),
		"actual overlay pixel delta and authoritative removal on reused physical tile")
	table.apply_view(host.current_view())
	_check(tile._native_convert_nature==nature,"restored true live projection on same physical tile")


func _click_use(table, id: int, peer: int) -> void:
	await _press(table._row.get_node("Hand_%d"%id))
	await _tap_portrait(table._layout_seats[peer].face_hit)
	await _press(table._flow.get_node("ConfirmAction"))


func _longnu_window() -> void:
	var k:=_fixture()
	if k==null:return
	var table = Board.instantiate()
	table.assemble(8)
	root.add_child(table)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host:=Session.new()
	host.local_pc_play_seconds=50
	root.add_child(host)
	var replies:Array[String]=[]
	var rejects:Array[String]=[]
	host.changed.connect(table.apply_view)
	table.choice_requested.connect(func(stamp:int,revision:int,id:String)->void:
		replies.append(id)
		if not host.local_choice(stamp,revision,id):rejects.append(id))
	host._begin_live(k,A.EIGHT)
	for _i in 10:await process_frame
	var old_type:String=table._row.get_node("Hand_0")._type
	if _check(old_type=="tao" and (table._row.get_node("Hand_1") as Tiles)._native_convert_nature.is_empty()
		and _display_shape(k,0,0)=="fire","red 桃 print unchanged, eligible before any click; black 铁索 not fire"):
		await _pixel_pair(table,host,0,"fire","01-172-fire")
		var fire:=_choice(k,0,"use",0,4,Camp.FIRE)
		await _click_use(table,0,4)
		if _check(replies.size()==1 and replies.back()==fire.id and _reach(k,0,"play") and 0 not in k._players[0].hand
			and _display_shape(k,0,RED_TRICK)=="fire","one actual distant fire Sha sends matching physical ID, other red copy retains preview"):
			host._publish()
			await _click_use(table,32,1)
			if _check(_reach(k,0,"dismantle") and _display_shape(k,0,RED_TRICK).is_empty()
				and Camp.form(k,0,RED_TRICK)==Camp.FIRE,"active-phase non-USE/PLAY actual Dismantle private choice clears overlays"):
				host._publish()
				await _shot("02-172-non-use-subrequest")
				_check(_submit(k,0,k.view_for(0).decision.options.front()) and _reach(k,0,"play"),"legal card selection resumes own play")
				host._publish()
				var retained := table._row.get_node("Hand_2") as Tiles
				_check(retained._native_convert_nature=="fire" and _submit(k,0,_choice(k,0,"end")),"actual end after firing and normal card")
				host._publish()
				_check(retained._native_convert_nature.is_empty() and int(k._players[0].b42_long_turn)==k._turn,"same physical card no longer paints at end")
				await _shot("03-172-retained-card-after-play")
				if _check(_reach(k,1,"play") and _reach(k,0,"play"),"normal turns continue into second true Dragon Rage"):
					host._publish()
					_check(table._row.get_node("Hand_2")==retained and retained._native_convert_nature=="thunder"
						and retained._type=="wuzhong","same true card changes to thunder badge, not its printed type")
					await _pixel_pair(table,host,33,"thunder","04-172-delayed-trick-thunder")
					var a:=_choice(k,0,"use",1,1,Camp.THUNDER)
					await _click_use(table,1,1)
					_check(_reach(k,0,"play") and replies.back()==a.id,"first actual thunder Sha via physical black Iron Chain")
					host._publish()
					var b:=_choice(k,0,"use",33,7,Camp.THUNDER)
					await _click_use(table,33,7)
					_check(_reach(k,0,"play") and replies.back()==b.id and 33 not in k._players[0].hand
						and rejects.is_empty() and _valid_replay(k),"next actual thunder via delayed card works beyond quota, replay clean")
					host._publish()
					await _shot("05-172-thunder-consumed")
	host.stop()
	host.queue_free()
	table.queue_free()
	await process_frame


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):_out=arg.trim_prefix("--capture-dir=")
	if not _check("--isolated-prefs" in OS.get_cmdline_user_args() and
		(_out.is_empty() or (_out.is_absolute_path() and DisplayServer.get_name()=="Windows")),"isolated execution"):
		quit(2);return
	if _out.is_empty():
		_run_rules()
		return
	root.size=Vector2i(1334,750)
	await _longnu_window()
	print("PC_LONGNU_172_HAND_CONVERT_", "PASS" if _errors.is_empty() else "FAIL")
	quit(int(not _errors.is_empty()))