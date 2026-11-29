extends "res://tests/test_pc_shi_zhouyu.gd"
## Natural military-eight fixtures. Without a capture directory, runs rules only.

const Tiles := preload("res://presentation/original_pc/hand/card_tile.gd")
const KU := "sp4_kujian"
const KU_TAG := 1179
const WEAPON := 107 # 寒冰剑, seed 1 and 42.
const DODGE := 1 # 方片2闪, seed 1.
const ATTACK := 99 # 杀, seed 1.
const SNATCH := 88 # 顺手牵羊, seed 42.
var live_window := false


func ck(ok: bool, note: String) -> bool:
	if ok: print("PASS ", note)
	else:
		push_error("PC_YANXIANG_KUJIAN_FAIL " + note)
		quit(1)
	return ok


func start_seed(seed: int) -> bool:
	k = Kernel.new()
	var heroes := [3,755,7,9,11,13,16,5].map(func(id: int) -> String: return Heroes.key(id))
	return k.start_military_hero_batch(seed, heroes[0], Army.EIGHT,
		{"heroes": heroes, "roles": Army.roles(Army.EIGHT)}, Heroes.REVISION_B5_V1)


func fallback() -> bool:
	var d := decision()
	if d.is_empty(): return false
	var entry := op("pass")
	if entry.is_empty(): entry = op("end")
	if entry.is_empty(): entry = d.options.front()
	return apply(entry)


func until_choice(seat: int, kind: String) -> bool:
	for _i in 120:
		var d := decision()
		if d.get("actor", -1) == seat and d.get("kind") == kind: return true
		if not fallback(): return false
	return false


func has_tag(view: Dictionary, id: int) -> bool:
	return view.hand.any(func(f: Dictionary) -> bool: return f.id == id and KU_TAG in f.get("native_red_tags", []))


func marked_tile(id: int) -> bool:
	var tile := hand(id) as Tiles
	return tile != null and KU_TAG in tile._hand_red_tags


func note_owner(id: int) -> int:
	return int(k._v5_state.get("b4_ku_notes", {}).get(str(id), {}).get("t", -1))


func give(cards: Array[int]) -> bool:
	if not until_choice(1, "play") or not apply(op("pc_native_sp4_council_play")): return false
	for id: int in cards:
		if not apply(op("sp4_rec_pick", -1, id)): return false
	return apply(op("sp4_rec_give", 0))


func settled(after: int, draws: bool) -> bool:
	for i in range(after, k._events.size() - 2):
		var spell := k._events[i]
		if spell.kind != "skill" or spell.get("skill") != KU: continue
		var source := k._events[i + 1]
		var receiver := k._events[i + 2]
		if source.actor != 1 or receiver.actor != 0: continue
		if draws and source.kind == "draw" and receiver.kind == "draw" and source.amount == 2 and receiver.amount == 2:
			return true
		if not draws and source.kind == "discard" and receiver.kind == "discard" and source.reason == KU and receiver.reason == KU:
			return true
	return false


func refresh_board() -> void:
	if not live_window: return
	game._publish()
	game._timer.stop()


func await_opening() -> bool:
	for _i in 55:
		if table._opening == null: return true
		await create_timer(0.07).timeout
	return false


func click_material(option: Dictionary) -> bool:
	if option.is_empty(): return false
	if not live_window: return apply(option)
	refresh_board()
	if option.action == "sp4_rec_discard":
		var initial := b("ConfirmAction") as Button
		if not ck(initial != null and initial.disabled and b("Action_pass") == null,
				"forced Kujian discard starts disabled and has no cancel receipt"): return false
	var count := sends
	await press(hand(int(option.card)))
	if option.action == "sp4_rec_discard":
		var ready := b("ConfirmAction") as Button
		if not ck(sends == count and ready != null and not ready.disabled and ready.text == "确定",
				"selecting a legal hand card unlocks native Confirm without sending a command"): return false
	if sends == count:
		var confirm := b("ConfirmAction") as Button
		if confirm == null or confirm.disabled: return false
		await press(confirm)
	game._timer.stop()
	return sends == count + 1 and accepted


func capture_frame(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	ck(image != null and image.save_png(capture.path_join(name + ".png")) == OK, name)
	return image


func retained_tile_probe() -> bool:
	var current := game.current_view()
	var tiles := [hand(WEAPON) as Tiles, hand(DODGE) as Tiles]
	if not ck(marked_tile(WEAPON) and marked_tile(DODGE) and tiles[0] != tiles[1], "two projected red tags on two distinct physical tiles"): return false
	var red := Tiles._red_tag_textures.get(KU_TAG) as Texture2D
	if not ck(red != null and red.get_size() == Vector2(34, 29)
			and red.resource_path.ends_with("/card_tag_1179.png"), "native 34x29 Kujian asset, not a text fallback"): return false
	var with_tag := await capture_frame("01-two-natural-red-tags")
	var one_removed := current.duplicate(true)
	for f: Dictionary in one_removed.hand:
		if f.id == WEAPON: f.erase("native_red_tags")
	table.apply_view(one_removed)
	var without_tag := await capture_frame("02-one-tag-cancelled-same-tile")
	var tile: Tiles = tiles[0]
	# RED anchor at x=0 and y=half card height+25, vertically centered.
	var pos := tile.get_global_transform_with_canvas() * (Vector2(0, Tiles.FACE.y * 0.5 + 25.0 - 14.5) * tile._unit)
	var extent := Vector2i((red.get_size() * tile._unit).ceil())
	var pixel_delta := 0
	for y in extent.y:
		for x in extent.x:
			var at := Vector2i(pos) + Vector2i(x, y)
			if Rect2i(Vector2i.ZERO, with_tag.get_size()).has_point(at):
				pixel_delta += int(with_tag.get_pixelv(at) != without_tag.get_pixelv(at))
	print("PC_KUJIAN_RED_PIXELS ", pixel_delta, " origin=", pos, " extent=", extent)
	if not ck(pixel_delta > 15 and hand(WEAPON) == tile and not marked_tile(WEAPON) and marked_tile(DODGE),
			"real pixel change at the original anchor; only the dropped tag clears without replacing its tile"): return false
	var coexisting := current.duplicate(true)
	for f: Dictionary in coexisting.hand:
		if f.id == WEAPON: f.yingji = true
	table.apply_view(coexisting)
	if not ck(hand(WEAPON) == tile and tile._yingji and marked_tile(WEAPON), "red tag and independent Yingji badge can coexist on the same face renderer"): return false
	await capture_frame("03-independent-hand-badge-coexists")
	table.apply_view(current)
	if not ck(hand(WEAPON) == tile and not tile._yingji and marked_tile(WEAPON), "clearing an independent badge does not clear the red tag"): return false
	var back := Tiles.new()
	back.setup(current.hand.filter(func(f: Dictionary) -> bool: return f.id == WEAPON).front(), true, false)
	back.set_hand_red_tags([KU_TAG])
	var before := KU_TAG in back._hand_red_tags
	back.setup_back("他人暗手")
	back.set_hand_red_tags([KU_TAG])
	var clean := back._hand_red_tags.is_empty()
	back.free()
	return ck(before and clean, "concealing a reused physical tile clears and rejects its old tag")


func double_gift() -> bool:
	if not ck(start_seed(1) and give([WEAPON,DODGE]), "seed 1: Yan Xiang legally gives two normal-deck cards to the local player"): return false
	var viewer := k.view_for(0)
	var giver := k.view_for(1)
	var observer := k.view_for(2)
	var receipt: Array = event("skill_given", KU)
	if not ck(has_tag(viewer, WEAPON) and has_tag(viewer, DODGE) and note_owner(WEAPON) == 0 and note_owner(DODGE) == 0
			and not has_tag(giver, WEAPON) and not has_tag(observer, WEAPON) and not held(1, WEAPON) and not held(2, WEAPON)
			and receipt.size() == 1 and receipt[0].amount == 2 and receipt[0].shown_cards.is_empty(),
			"recipient-only private tags; public gift reveals count but no card faces"): return false
	if live_window:
		await begin(60)
		game._timer.stop()
		if not ck(await await_opening(), "real opening cue has completed before hand comparison"): return false
		if not await retained_tile_probe(): return false
	var after := k._events.size()
	if not ck(until_choice(1, "play") and apply(op("use", 0, ATTACK)), "legal Sha opens the local private Dodge response"): return false
	var dodge := {}
	for _i in 35:
		dodge = op("respond", -1, DODGE)
		if not dodge.is_empty(): break
		if not fallback(): return false
	if not ck(await click_material(dodge) and settled(after, true) and note_owner(DODGE) == -1 and note_owner(WEAPON) == 0
			and not has_tag(k.view_for(0), DODGE) and has_tag(k.view_for(0), WEAPON),
			"actual Dodge consumes one physical tag; source and responder each draw two, other tag remains"): return false
	if live_window:
		if not ck(hand(DODGE) == null and marked_tile(WEAPON), "response clears only the spent hand card visually"): return false
		await capture_frame("04-dodge-clears-only-its-tag")
	if not ck(until_choice(0, "play") and has_tag(k.view_for(0), WEAPON), "unused physical tag survives naturally until the next local turn"): return false
	after = k._events.size()
	if not ck(await click_material(op("use", 0, WEAPON)) and settled(after, true), "actual use of the marked weapon draws two for each side"): return false
	var equip: Dictionary = k.view_for(0).players[0].weapon
	if not ck(equip.id == WEAPON and not equip.has("native_red_tags") and note_owner(WEAPON) < 0
			and k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(), true).ok,
			"equipment never carries the red tag; natural double-gift replay and zones are valid"): return false
	if live_window:
		if not ck(hand(WEAPON) == null, "equipped weapon leaves the hand renderer"): return false
		await capture_frame("05-equipped-without-hand-tag")
		await end_board()
	return true


func snatched() -> bool:
	if not ck(start_seed(42) and give([WEAPON]) and has_tag(k.view_for(0), WEAPON), "seed 42: a single private tag is gifted"): return false
	if live_window:
		await begin(60)
		game._timer.stop()
		if not ck(await await_opening(), "real opening cue has completed before the Snatch case"): return false
		if not ck(marked_tile(WEAPON), "snatch case has red tag before transfer"): return false
		await capture_frame("06-before-snatch")
	var after := k._events.size()
	if not ck(until_choice(1, "play") and apply(op("use", 0, SNATCH)) and until_choice(1, "dismantle"),
			"caster legally plays Snatch; resolve real Wuxie windows until anonymous hand selection"): return false
	var concealed := op("hidden")
	if not ck(not concealed.is_empty() and concealed.card == -1 and apply(concealed)
			and held(1, WEAPON) and not held(0, WEAPON) and note_owner(WEAPON) < 0 and not has_tag(k.view_for(1), WEAPON),
			"anonymous actual transfer consumes the old holder's tag; the new holder gets the same physical card unmarked"): return false
	refresh_board()
	if live_window and not ck(hand(WEAPON) == null, "transferred card immediately leaves the actual local row"): return false
	if not ck(apply(op("sp4_rec_discard")) and decision().get("actor") == 0, "non-use loss prompts source and then previous holder to discard"): return false
	if not ck(await click_material(op("sp4_rec_discard")) and settled(after, false)
			and k.audit_zones().is_empty() and Replay.validate_replay(k.replay_record(), true).ok,
			"both sides really discard once; anonymous transfer replay and card zones remain valid"): return false
	if live_window:
		await capture_frame("07-after-snatch-and-double-discard")
		await end_board()
	return true


func run() -> void:
	create_timer(70).timeout.connect(func() -> void: ck(false, "timeout"))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	live_window = not capture.is_empty()
	if not ck("--isolated-prefs" in OS.get_cmdline_user_args() and (not live_window
			or (capture.is_absolute_path() and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334,750))),
			"isolated prefs and optional native Windows canvas"): return
	if not await double_gift() or not await snatched(): return
	print("PC_YANXIANG_KUJIAN_HAND_", "WINDOW_PASS" if live_window else "RULES_PASS")
	quit(0)
