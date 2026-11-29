extends "res://tests/test_pc_hongyan_corner_1199.gd"
## #915 legitimately borrows #1199 and loses it at the next Yin Hui; the same hand tile survives.
const Qiao := preload("res://rules/pc_native_shi_xiaoqiao_rules.gd")


func copied_setup() -> bool:
	var ids := [915, 715, 3, 9, 10, 14, 19, 25].map(func(n: int) -> String: return H.key(n))
	var deck: Array = []
	for i in 150:
		var kind := "sha" if i == 0 else "huogong" if i == 4 else "shan"
		var suit := "spade" if i in [0, 2] else "heart"
		deck.append([suit, i % 13 + 1, kind])
	k = K.new()
	return check(k.start_military_hero_batch(81, ids[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": ids, "deck": deck}, H.REVISION_B5_V1)
		and reach(0, Qiao.ASK, "yin_peer"), "normal fixed military eight and genuine first Yin Hui")


func pick_copy(seat: int, skill_id: int) -> bool:
	for row: Dictionary in decision().options:
		if row.get("action") == "learn_spell" and int(row.get("spell_id", 0)) == skill_id and int(row.target) == seat:
			return check(submit(row.id).ok, "legal selected actual native ID %d from seat %d" % [skill_id, seat])
	return check(false, "no legal native #%d from seat %d" % [skill_id, seat])


func plain_spade(label: String) -> bool:
	var card := first_card(k.view_for(0))
	var painted := Corner.paint(card, true)
	return check(not card.is_empty() and not card.has("pc_hongyan_hand") and card.suit == "spade"
		and not painted.has("pc_corner"), "#0 same physical black Spade, no replacement tag: " + label)


func next_copy_offer() -> bool:
	return reach(0, Qiao.ASK, "yin_peer") and check(k._round == 2 and k._has_skill(0, "jie_hongyan"),
		"normal next round: borrowed #1199 remains until source confirmation")


func strict_round_trip() -> bool:
	return check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
		"strict replay and zone conservation; no injected skills or card state")


func headless_case() -> bool:
	if not (copied_setup() and plain_spade("before any copy") and play("choose_peer", -1, 1)):
		return false
	if not check(decision().stage == "yin_spell" and k.view_for(1).decision.is_empty(),
		"same room trigger privately offers exact skill IDs"):
		return false
	if not (pick_copy(1, 1199) and reach(0, "play")
			and check(k._players[0].get("b9_yin_skill") == 1199 and k._has_skill(0, "jie_hongyan")
				and k._has_skill(1, "jie_hongyan"), "donor keeps the real skill; the exact copied ID takes effect")
			and rule_view(true, "915 borrowed, own use") and play("end") and reach(0, "discard")
			and rule_view(true, "915 borrowed, actual discard") and reach(1, "play")
			and rule_view(false, "915 borrowed, waiting during other's play")
			and to_show() and rule_view(false, "915 borrowed, Fire Attack asks to Show")
			and play("reveal", 0)):
		return false
	if not (next_copy_offer() and play("choose_peer", -1, 2)
			and plain_spade("cleared by next true Yin Hui target confirmation")
			and pick_copy(2, 34) and reach(0, "play") and plain_spade("own play after acquiring another skill")):
		return false
	return strict_round_trip()


func window_snapshot(tile: Tile, heart: bool, label: String) -> bool:
	if not check(is_instance_valid(tile) and hand(0) == tile and tile.is_visible_in_tree() and tile_corner(tile, heart),
		"same rendered hand #0, printed black A, %s: %s" % ["heart corner" if heart else "spade corner", label]):
		return false
	await take_photo(label)
	return true


func window_open_gain(source: int) -> bool:
	var sent := sends
	if not await click(table._layout_seats[source].face_hit): return false
	if not check(sends == sent and not button("ConfirmAction").disabled, "portrait click is local until Confirm"):
		return false
	if not await click(button("ConfirmAction")): return false
	await create_timer(0.76).timeout
	return check(accepted and sends == sent + 1 and decision().get("stage") == "yin_spell"
		and int(decision().target) == source and table._xiaoqiao_open(),
		"native gain window opened from the actual portrait receipt")


func window_choose_skill(id: int) -> bool:
	var pane: Control = table._xiaoqiao
	var item: Control = pane.find_child("YinHuiSkill_%d" % id, true, false)
	var confirm: Control = pane.find_child("YinHuiConfirm", true, false)
	if not await click(item): return false
	var sent := sends
	if not await click(confirm): return false
	return check(accepted and sends == sent + 1 and int(k._players[0].get("b9_yin_skill", 0)) == id
		and not table._xiaoqiao_open(), "actual skill-card confirm learns exact #%d" % id)


func window_case_copied() -> bool:
	if not copied_setup(): return false
	await begin_table()
	var tile := hand(0)
	if not await window_snapshot(tile, false, "01-before-copy-printed-spade"):
		return false
	if not await window_open_gain(1): return false
	if not await window_choose_skill(1199): return false
	if not reach(0, "play"): return false
	await publish()
	if not await window_snapshot(tile, true, "02-borrowed-play-heart-black-rank"):
		return false
	if not await click(button("Action_end")): return false
	if not check(accepted and decision().kind == "discard", "actual End Play opens the discard decision"): return false
	if not await window_snapshot(tile, true, "03-borrowed-discard-heart-black-rank"):
		return false
	if not reach(1, "play"): return false
	await publish()
	if not await window_snapshot(tile, false, "04-borrowed-waiting-printed-spade"):
		return false
	if not to_show(): return false
	await publish()
	if not await window_snapshot(tile, false, "05-borrowed-pure-show-printed-spade"):
		return false
	if not (play("reveal", 0) and next_copy_offer()): return false
	await publish()
	if not await window_open_gain(2): return false
	if not plain_spade("cleared at receipt before second grant"): return false
	if not await window_choose_skill(34): return false
	if not reach(0, "play"): return false
	await publish()
	if not await window_snapshot(tile, false, "06-copy-cleared-next-play-printed-spade"):
		return false
	return strict_round_trip()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in args and (capture.is_empty()
		or (capture.is_absolute_path() and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750))),
		"isolated native window or headless rules check"):
		quit(2)
		return
	var ok: bool
	if capture.is_empty():
		ok = headless_case()
	else:
		DirAccess.make_dir_recursive_absolute(capture)
		Prefs.live().choose_motion("off")
		ok = await window_case_copied()
		if is_instance_valid(host): await end_table()
	print("PC_YINHUI_1199_NATURAL_HAND_GATE_" + ("PASS" if ok and failures == 0 else "FAIL"))
	quit(int(not ok or failures != 0))
