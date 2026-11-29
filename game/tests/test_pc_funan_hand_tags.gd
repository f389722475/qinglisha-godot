extends "res://tests/test_pc_mou_luoshen_anchor.gd"
const Fun := preload("res://rules/pc_native_yj5_admonition.gd")
const CAPTURED := 4
const ENEMY_FOLLOWUP := 50
const FUN_TAG := 1371
const BASE_TWIN := 1

func check(ok: bool, note: String) -> bool:
	if ok: print("PASS ", note)
	else:
		failures += 1
		push_error("1371 " + note + " " + str(decision()))
	return ok

func exercise(action: String, card := -1, peer := -1, effective := "") -> bool:
	for o: Dictionary in decision().get("options", []):
		if o.action == action and (card < 0 or o.card == card) and (peer < 0 or o.target == peer) and (effective.is_empty() or o.effective == effective):
			return check(submit(o), "accepted %s id=%d peer=%d type=%s" % [action, card, peer, effective])
	return check(false, "available %s id=%d peer=%d type=%s" % [action, card, peer, effective])

func make_game(quick := false) -> bool:
	var heroes := [394, 3, 9, 10, 14, 19, 25, 28].map(func(id: int) -> String: return H.key(id))
	var fixed := {0: ["spade",7,"sha"], 5:["spade",5,"qinglong"], 6:["club",2,"bagua"],
		7:["spade",5,"jueying"],34:["spade",5,"qinglong"],ENEMY_FOLLOWUP:["spade",7,"sha"]}
	if quick: fixed[5] = ["spade",7,"sha"]
	var deck: Array = []
	for i in 150: deck.append(fixed.get(i, ["heart",2,"shan"]))
	kernel = K.new()
	return kernel.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"heroes": heroes, "roles": M.roles(M.EIGHT), "deck": deck}, H.REVISION_B5_V1) and reach(0,"play")

func private_history(seat: int) -> Array:
	return kernel._players[seat].get("b5_fun_got", [])

func has_captured() -> bool:
	return kernel.view_for(0).hand.any(func(f:Dictionary) -> bool: return f.id==CAPTURED)

func mark_on(seat: int, id: int) -> bool:
	return kernel.view_for(seat).hand.any(func(f: Dictionary) -> bool:
		return int(f.id) == id and FUN_TAG in f.get("native_red_tags", []))


func enter_collect() -> bool:
	return (make_game(true) and exercise("use", 0, 1) and exercise("respond", CAPTURED)
		and check(decision().get("stage") == "collect" and decision().actor == 0
			and int(decision().target) == 1 and decision().get("pc_funan_collect", false)
			and not option("pass").is_empty(), "natural zero-card/target collect is private, optional and binds its responder"))


func test_rules() -> void:
	if not (enter_collect() and exercise("pass") and reach(0, "play")): return
	check(not has_captured() and private_history(0).is_empty()
		and Replay.validate_replay(kernel.replay_record()).ok, "decline doesn't acquire the response card")
	if not (enter_collect() and exercise("b5_fun_take") and reach(0, "play")): return
	check(mark_on(0, CAPTURED) and not mark_on(0, BASE_TWIN) and not mark_on(1, CAPTURED)
		and Fun.funan_marked(kernel, 0, CAPTURED) and not Fun.funan_marked(kernel, 1, CAPTURED)
		and not Fun.funan_marked(kernel, -1, CAPTURED) and not kernel._public_card(CAPTURED).has("native_red_tags"),
		"only the original holder's one exact receipt; no same-print twin, peer, public or invalid seat")
	if not (exercise("end") and reach(1, "play") and exercise("use", 5, 0)): return
	check(mark_on(0, CAPTURED) and Fun.funan_marked(kernel, 0, CAPTURED), "base-level receipt spans the next player's turn")
	if not (exercise("respond", CAPTURED) and reach(1, "play")): return
	check(not has_captured() and not Fun.funan_marked(kernel, 0, CAPTURED)
		and private_history(0).is_empty() and Replay.validate_replay(kernel.replay_record()).ok,
		"responsive use consumes the captured physical card and its mark, no base-level bonus")
	level_two()


func level_two() -> bool:
	if not (make_game() and exercise("use",0,1) and exercise("respond",CAPTURED)
			and check(decision().get("stage") == "collect" and decision().actor == 0 and not option("pass").is_empty(),
				"the real responder opens owner's single optional collect prompt")
			and exercise("b5_fun_take") and reach(0,"play")): return false
	if not check(private_history(0) == [CAPTURED] and has_captured() and mark_on(0, CAPTURED), "only acquired Dodge joins the production receipt state"): return false
	if not (exercise("end") and reach(0, Fun.ASK,"suit") and exercise("b5_jie_suit",-1,-1,"heart")
			and exercise("b5_jie_seat",-1,1) and reach(1,"play")): return false
	if not check(private_history(0) == [CAPTURED] and kernel._players[0].b5_jie_uses==1,
			"first level persists past the first full turn boundary"): return false
	for equip: int in [5,6,7,34]:
		if not (exercise("use",equip,1) and reach(1,"play")): return false
	if not check(kernel._players[1].hand == [35], "right player naturally reaches exactly one hand after four real equipped cards"): return false
	if not (exercise("end") and reach(0,"play") and exercise("end") and reach(0,Fun.ASK,"suit")
			and exercise("b5_jie_suit",-1,-1,"heart") and exercise("b5_jie_seat",-1,1)
			and exercise("b5_jie_card",35) and exercise("b5_jie_pay") and reach(1,"play")):
		return false
	if not check(kernel._players[0].get("b5_fun_upgraded",false) and kernel.view_for(0).events.any(func(e:Dictionary) -> bool:
				return e.kind=="skill_upgrade" and e.get("skill")==Fun.FUN and e.get("level")==2)
			and private_history(0)==[CAPTURED] and has_captured() and mark_on(0, CAPTURED),
			"natural second Jiexun discards actual last hand card, reaches level 2 without changing mark identity"):
		return false
	if not (exercise("use",ENEMY_FOLLOWUP,0) and decision().get("kind")=="dodge" and decision().actor==0):
		return false
	var old_count: int = kernel._players[0].hand.size()
	var first_reward: int = kernel._deck.front()
	var before_seq: int = kernel._events.back().seq
	if not (exercise("respond",CAPTURED) and reach(1,"play")): return false
	var resulting: Array = kernel.view_for(0).events.filter(func(e: Dictionary) -> bool: return int(e.seq) > before_seq)
	return check(not has_captured() and private_history(0).is_empty() and kernel._players[0].hand.size()==old_count
			and first_reward in kernel._players[0].hand
			and not Fun.funan_marked(kernel, 0, first_reward) and not mark_on(0, first_reward)
			and resulting.any(func(e:Dictionary) -> bool: return e.kind=="skill" and e.get("actor")==0 and e.get("skill")==Fun.FUN)
			and resulting.any(func(e:Dictionary) -> bool: return e.kind=="draw" and e.get("actor")==0 and e.get("amount")==1)
			and kernel.audit_zones().is_empty() and Replay.validate_replay(kernel.replay_record()).ok,
			"real upgraded Dodge consumes the physical receipt and creates the unanswered-use bonus draw")


func compare_mark(physical: Tile) -> void:
	await create_timer(0.24).timeout
	var present := await shot("02-funan-captured-dodge")
	var contrast := host.current_view().duplicate(true)
	for f: Dictionary in contrast.hand:
		if f.id == CAPTURED: f.erase("native_red_tags")
	table.apply_view(contrast)
	await create_timer(0.12).timeout
	var blank := await shot("02-funan-control")
	if present == null or blank == null: return
	var origin := Vector2i(physical.get_global_transform_with_canvas()
		* (Vector2(0, Tile.FACE.y * 0.5 + 25.0 - 14.5) * physical._unit))
	var extent := Vector2i((Vector2(67, 29) * physical._unit).ceil())
	var delta := 0
	for y in extent.y:
		for x in extent.x:
			var pixel := origin + Vector2i(x, y)
			if Rect2i(Vector2i.ZERO, present.get_size()).has_point(pixel):
				delta += int(present.get_pixelv(pixel) != blank.get_pixelv(pixel))
	check(delta > 30 and hand(CAPTURED) == physical, "same actual tile draws the original 1371 tag; pixel delta %d" % delta)
	await publish()


func window_branch(decline: bool) -> void:
	if not enter_collect(): return
	await mount()
	var before := kernel.fingerprint()
	var confirm := button("ConfirmAction")
	var cancel := button("FunanCancel")
	var t := "你是否发动【复难】，获得%s用于响应的牌" % String(kernel._hero_profile(kernel._players[1].hero).name)
	var time: Dictionary = host.current_view().get("decision_clock", {})
	if not check(confirm != null and not confirm.disabled and cancel != null and not cancel.disabled
			and table._flow.get_child_count() == 2 and table._prompt.visible and table._prompt.text == t
			and table._self_timebar.visible and table._self_timebar.deadline_ms == time.get("deadline_ms", -1)
			and kernel.fingerprint() == before and sent.is_empty(),
			"standard one Confirm plus Cancel and real original wording; no material/target choice"):
		await unmount()
		return
	if decline:
		var wire: String = option("pass").id
		await press(cancel)
		check(accepted and sent == [wire] and not has_captured() and private_history(0).is_empty(),
			"real Cancel commits only decline; no card or tag appears")
		await unmount()
		return
	await shot("01-funan-optional")
	var wire: String = option("b5_fun_take").id
	await press(confirm)
	var physical := hand(CAPTURED)
	var same_print := hand(BASE_TWIN)
	if check(accepted and sent == [wire] and physical != null and physical._hand_red_tags == [FUN_TAG]
			and same_print != null and same_print._hand_red_tags.is_empty(),
			"live Confirm acquires the exact physical response, not identically printed hand card"):
		await compare_mark(physical)
		if exercise("end") and reach(1, "play"):
			await publish()
			check(hand(CAPTURED) == physical and physical._hand_red_tags == [FUN_TAG],
				"holder's exact node retains original tag across the next global turn")
			await shot("03-funan-next-turn")
			if exercise("use", 5, 0):
				await publish()
				await press(physical)
				if sent.size() == 1 and button("ConfirmAction") != null:
					await press(button("ConfirmAction"))
				if reach(1,"play"):
					await publish()
					check(sent.size() == 2 and accepted and hand(CAPTURED) == null
							and private_history(0).is_empty() and hand(BASE_TWIN) == same_print,
						"normal live Dodge uses the tagged card and leaves the untagged twin node alone")
					await shot("04-funan-consumed")
	await unmount()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and (capture.is_empty() or (capture.is_absolute_path()
			and root.size == Vector2i(1334, 750) and DisplayServer.get_name() == "Windows")),
			"isolated rules script, or actual 1334×750 Windows board"):
		quit(2)
		return
	if capture.is_empty():
		test_rules()
	else:
		DirAccess.make_dir_recursive_absolute(capture)
		await window_branch(true)
		await window_branch(false)
	print("PC_FUNAN_1371_PASS" if failures == 0 else "PC_FUNAN_1371_FAIL")
	quit(int(failures != 0))
