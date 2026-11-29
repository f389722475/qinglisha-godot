extends "res://tests/test_pc_pojiang_zhangming_hand.gd"
## Fixed legal physical prints, real start, commands and view. No injected gain state.
const Supply := preload("res://rules/pc_native_yijiang_supply_rules.gd")
const TAG := 765
const ARMOR := 32
const DRAWN := 33
const DULIANG_GAIN := 6


func ck(ok: bool, note: String) -> bool:
	if ok: print("PASS ", note)
	else:
		push_error("PC_FULIN_HAND_FAIL " + note + " :: " + str(decision()))
		quit(1)
	return ok


func make_li_yan() -> bool:
	k = Kernel.new()
	var keys := [381,3,9,10,14,19,25,28].map(func(id: int) -> String: return Heroes.key(id))
	var deck: Array = []
	for id in 150:
		deck.append(["club",2,"bagua"] if id == ARMOR else ["heart",2,"shan"])
	return k.start_military_hero_batch(81, keys[0], Army.EIGHT,
		{"heroes": keys, "roles": Army.roles(Army.EIGHT), "hp": [3,4,4,4,4,4,4,4], "deck": deck}, Heroes.REVISION_B5_V1)


func action_button(action: String) -> Button:
	var prefix := "Action_" + action
	for child in table._flow.get_children():
		if str(child.name) == prefix or str(child.name).begins_with(prefix + "_"):
			return child as Button
	return null


func duliang() -> bool:
	var entry := op(Supply.PLAY,1)
	if not ck(entry.get("skill") == Supply.DU, "real Du Liang command can choose a single peer"): return false
	if not live_window:
		return apply(entry) and apply(op("yj4_du_next",1))
	if not ck(await stable_input(), "ordinary equipment flight no longer intercepts input"): return false
	var keys: Array = game.current_view().players[0].native_skill_buttons
	var slot := keys.find_custom(func(b: Dictionary) -> bool: return int(b.spell) == 764)
	if not ck(slot >= 0, "existing 764 rail entry in the actual table"): return false
	var count := sends
	await press(table._standard_skills[slot])
	if not ck(sends == count and b("ConfirmAction").disabled, "tapping Du Liang only opens the existing portrait picker"): return false
	await press(peer(1))
	if not ck(sends == count and not b("ConfirmAction").disabled, "target portrait lifts Du Liang confirmation without a transfer"): return false
	await press(b("ConfirmAction"))
	game._timer.stop()
	if not ck(sends == count + 1 and accepted and decision().get("stage") == "du_option",
			"confirm really takes one private physical hand card and opens the follow-up choice"): return false
	await press(action_button("yj4_du_next"))
	game._timer.stop()
	return ck(sends == count + 2 and accepted, "actual 764 follow-up choice commits once")


func end_play_for_discard() -> bool:
	if not live_window: return apply(op("end")) and until_choice(0,"discard")
	if not ck(await stable_input(), "follow-up UI has released the local end-play input"): return false
	var count := sends
	await press(action_button("end"))
	game._timer.stop()
	return sends == count + 1 and accepted and until_choice(0,"discard")


func fulin() -> bool:
	if not ck(make_li_yan() and until_choice(0,"play"), "seed 81 Li Yan normal play phase with legal HP fixture"): return false
	if not ck(tags(0,TAG) == [ARMOR,DRAWN] and tags(1,TAG).is_empty() and tags(2,TAG).is_empty()
			and held(0,0) and 0 not in tags(0,TAG) and Supply.fulin_marked(k,0,DRAWN) and not Supply.exempt(k,0,DRAWN),
			"drawn cards are tagged privately during play; same-print initial card and other seats are unmarked; rules not yet discard-only"): return false
	if live_window:
		if not await prepare_window(): return false
		if not ck(tile_tag(ARMOR,TAG) and tile_tag(DRAWN,TAG) and not tile_tag(0,TAG), "actual production row marks only the draw receipt"): return false
		await capture_frame("01-two-ordinary-draw-tags")
	if not ck(await click_material(op("use",0,ARMOR)) and until_choice(0,"play") and tags(0,TAG) == [DRAWN],
			"actual armor use consumes only its own mark"): return false
	var armor: Dictionary = k.view_for(0).players[0].armor
	if not ck(armor.get("id",-1) == ARMOR and not armor.has("native_red_tags") and not Supply.fulin_marked(k,0,ARMOR),
			"equipment and public face do not retain the hand-only tag"): return false
	if live_window:
		refresh_board()
		if not ck(hand(ARMOR) == null and tile_tag(DRAWN,TAG), "equipped card leaves the row, untouched physical twin remains"): return false
		await capture_frame("02-equipment-is-not-hand-tag")
	if not ck(await duliang() and until_choice(0,"play") and tags(0,TAG) == [DRAWN,DULIANG_GAIN]
			and held(0,DULIANG_GAIN) and not held(1,DULIANG_GAIN) and not Supply.fulin_marked(k,1,DULIANG_GAIN)
			and tags(1,TAG).is_empty() and tags(2,TAG).is_empty(),
			"real non-draw obtain gains a new hand-only mark on its physical card, no old holder or spectator tag"): return false
	var take := event("skill_taken", Supply.DU)
	if not ck(take.size() == 1 and take[0].zone == "hand" and not take[0].has("shown"), "opponent hand take exposes no face in public log"): return false
	if live_window:
		refresh_board()
		if not await compare_tag_pixels(TAG,DULIANG_GAIN,DRAWN,"03-fulin-du-liang"): return false
	if not ck(await end_play_for_discard() and tags(0,TAG) == [DRAWN,DULIANG_GAIN] and Supply.exempt(k,0,DRAWN)
			and Supply.exempt(k,0,DULIANG_GAIN) and decision().options.all(func(o: Dictionary) -> bool:
				return o.card not in [DRAWN,DULIANG_GAIN]), "discard enters real protection without relabeling old same-print cards"): return false
	if live_window:
		refresh_board()
		if not ck(hand(DRAWN).disabled and hand(DULIANG_GAIN).disabled and not hand(0).disabled,
				"both marked cards are disabled only by the actual discard rule; old same-print card remains selectable"): return false
		await capture_frame("04-discard-protection")
	var retained: Control = hand(DRAWN) if live_window else null
	if not ck(await click_material(op("discard",-1,0)) and until_choice(1,"play") and held(0,DRAWN)
			and tags(0,TAG).is_empty() and tags(1,TAG).is_empty() and not Supply.fulin_marked(k,0,DRAWN)
			and not k._hero_turn.get("yj4_fulin_cards",[]).is_empty() and k.audit_zones().is_empty()
			and Replay.validate_replay(k.replay_record(),true).ok,
			"naturally expire when a non-owner next plays even though that turn also records ordinary gains; no rule delta or replay error"): return false
	if live_window:
		refresh_board()
		if not ck(hand(DRAWN) == retained and not tile_tag(DRAWN,TAG), "the retained physical tile stays in place and its old tag disappears"): return false
		await capture_frame("05-next-turn-no-stale-tag")
		await end_board()
	return true


func run() -> void:
	create_timer(65).timeout.connect(func() -> void: ck(false, "timeout"))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	live_window = not capture.is_empty()
	if not ck("--isolated-prefs" in OS.get_cmdline_user_args() and (not live_window
			or (capture.is_absolute_path() and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334,750))),
			"isolated prefs and optional native Windows canvas"): return
	if not await fulin(): return
	print("PC_FULIN_HAND_", "WINDOW_PASS" if live_window else "RULES_PASS")
	quit(0)
