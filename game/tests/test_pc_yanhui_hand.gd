extends "res://tests/test_pc_shi_zhouyu.gd"
## Isolated 1334×750 Windows acceptance for the 1644 physical-card lifecycle.

const TestTile := preload("res://presentation/original_pc/hand/card_tile.gd")
const EFFECT := "NativeYanHuiGlow"


func fixture(owner: int, version := Kernel.SHI_ZHOUYU_FORM_RULES) -> bool:
	k = Kernel.new()
	k._military_form_revision = version
	var heroes := [914, 3, 5, 7, 9, 11, 13, 16].map(func(id: int) -> String: return Heroes.key(id))
	var cards := [["club", 1, "zhuge"], ["spade", 3, "shunshou"], ["heart", 2, "huogong"], ["spade", 5, "sha"]]
	var deck: Array = cards.duplicate(true)
	deck.append_array(cards.duplicate(true))
	for i in range(8, 96):
		deck.append(FILL if i % 4 != 0 else ["heart", 10, "sha"])
	var setup := {"roles": Army.roles(Army.EIGHT), "heroes": heroes, "deck": deck}
	return owner == 0 and k.start_military_hero_batch(9842, heroes[0], Army.EIGHT, setup, Heroes.REVISION_B5_V1)


func glow_at(id: int) -> Node2D:
	var tile := hand(id)
	return tile.get_node_or_null(EFFECT) as Node2D if tile != null else null


func visible_mark(seat: int, id: int) -> bool:
	return k.view_for(seat).hand.any(func(c: Dictionary) -> bool: return c.id == id and c.get("yanhui", false))


func publish() -> void:
	game._publish()
	game._timer.stop()


func run() -> void:
	create_timer(55).timeout.connect(func() -> void: ck(false, "YanHui hand lifecycle timed out"))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750) and capture.is_absolute_path(), "native Windows canvas"): return
	if not ck(fixture(0) and advance(0, "play"), "military eight in the live play phase"): return
	var weapon_id := int(face(1, "zhuge").get("id", -1))
	# Deterministic fixture: one hidden weapon remains, so the legal random
	# 顺手牵羊 selection below cannot choose a different physical instance.
	for card: Dictionary in k.view_for(1).hand:
		if card.id != weapon_id:
			k._take(1, int(card.id), false, false)
			k._deck.push_back(int(card.id))
	var twin := int(face(0, "zhuge").get("id", -1))
	if not ck(weapon_id >= 0 and twin >= 0 and twin != weapon_id and k.audit_zones().is_empty()
			and use_card("shunshou", 0, 1) and decision().get("stage") == "yan_peer", "real 顺手牵羊 opens 焰洄; twin print has a different physical ID"): return
	await begin()
	await press(peer(1))
	await press(b("ConfirmAction"))
	var back := b("YanHuiCardBack_0")
	if not ck(back != null and back.find_child(EFFECT, true, false) == null and sends == 0, "unrevealed selector has no hand Spine"): return
	await press(back)
	game._timer.stop()
	if not ck(sends == 1 and accepted and event("cards_revealed", YAN).size() == 1
			and visible_mark(1, weapon_id) and not visible_mark(0, weapon_id) and not visible_mark(2, weapon_id)
			and glow_at(twin) == null, "first reveal qualifies only the currently authorized holder's hand projection"): return
	# Render the same unmodified holder/observer hand snapshots using the
	# production hand row. The live table itself still belongs to seat 0.
	table._sync_hand(k.view_for(1).hand, [], true)
	if not ck(glow_at(weapon_id) == null, "feeding another player's hand as auxiliary faces cannot mount a foreign effect"): return
	var held_view := game.current_view()
	held_view.hand = k.view_for(1).hand
	table.apply_view(held_view)
	if not ck(glow_at(weapon_id) != null, "holder's projected physical face mounts the effect"): return
	table.apply_view(game.current_view())
	if not ck(hand(weapon_id) == null and advance(0, "dismantle"), "return to the live viewer before anonymous snatch"): return
	publish()
	var hidden := b("ZoneBack_0")
	if not ck(hidden != null and hidden.find_child(EFFECT, true, false) == null, "trick's anonymous hand zone never inherits the holder's effect"): return
	await press(hidden)
	if not ck(sends == 2 and accepted and held(0, weapon_id) and not held(1, weapon_id)
			and visible_mark(0, weapon_id) and not visible_mark(1, weapon_id) and not visible_mark(2, weapon_id), "actual snatch moves the qualification to the new holder without leaking private hand data"): return
	if not ck(advance(0, "play"), "finish the snatch"): return
	publish()
	var tile := hand(weapon_id)
	var first := glow_at(weapon_id)
	if not ck(first != null and glow_at(twin) == null, "only the transferred physical copy lights"): return
	await create_timer(0.25).timeout
	if not ck(first.duration > 0 and first.state != null and first._layers.any(func(layer: Node2D) -> bool:
			return layer.visible and not layer.idx.is_empty()), "real Spine 3.6 mesh appears on the transferred hand card"): return
	for _i in 48:
		if table._zhou_fx._running.is_empty(): break
		await create_timer(0.08).timeout
	await photo("01-transferred-hand-spine")
	var qualified := game.current_view()
	table.apply_view(qualified)
	table.apply_view(qualified)
	if not ck(hand(weapon_id) == tile and glow_at(weapon_id) == first and first.position == TestTile.FACE * tile._unit * 0.5,
			"same physical tile keeps one centered, uninterrupted clip across refresh"): return
	var revoked := qualified.duplicate(true)
	for card: Dictionary in revoked.hand:
		if card.id == weapon_id: card.erase("yanhui")
	# Mirror native setSpellData replacement, including two updates before
	# the next frame. No new node may share the old node's lifetime/slot.
	table.apply_view(revoked)
	if not ck(glow_at(weapon_id) == null and first.get_parent() == null and hand(weapon_id) == tile,
			"qualification revoke detaches the clip immediately without replacing the tile"): return
	table.apply_view(qualified)
	var again := glow_at(weapon_id)
	if not ck(again != null and again != first and again.get_parent() == tile,
			"same-frame reentry mounts exactly one clip with its native name"): return
	tile.setup_back("背面")
	if not ck(again.get_parent() == null and glow_at(weapon_id) == null, "concealing a reused tile immediately clears the visible-face effect"): return
	tile.set_yanhui(true, true)
	if not ck(glow_at(weapon_id) == null, "a back-only tile rejects a stale qualification receipt"): return
	tile.setup(qualified.hand.filter(func(card: Dictionary) -> bool: return card.id == weapon_id).front(), true, false)
	table.apply_view(qualified)
	if not ck(hand(weapon_id) == tile and glow_at(weapon_id) != null, "returning the same tile to a qualified face mounts a single clip"): return
	if not ck(apply(op("use", 0, weapon_id)) and advance(0, "play"), "equip the marked weapon through the legal live command"): return
	publish()
	var equip: Dictionary = k.view_for(0).players[0].weapon
	if not ck(int(equip.id) == weapon_id and not equip.has("yanhui") and hand(weapon_id) == null,
			"leaving hand removes the clip; equipped card exposes no qualification field"): return
	var auxiliary := equip.duplicate()
	auxiliary.yanhui = true
	var faces: Array[Dictionary] = game.current_view().hand.duplicate()
	faces.append(auxiliary)
	table._sync_hand(faces, [], true)
	if not ck(hand(weapon_id) != null and glow_at(weapon_id) == null, "auxiliary equipment tile cannot carry a stale mark"): return
	publish()
	await photo("02-equipped-without-hand-spine")

	# Exercise a same-turn zone round trip through kernel zone operations
	# without adding unrelated skill/AI decisions to this rendering case.
	k._take(0, weapon_id)
	k._gain_hand(0, weapon_id)
	publish()
	if not ck(visible_mark(0, weapon_id) and glow_at(weapon_id) != null and k.audit_zones().is_empty(),
			"reentering actual hand while still qualified restores the clip on the physical copy"): return
	if not ck(advance(1, "play"), "enter the next turn through live commands"): return
	publish()
	if not ck(held(0, weapon_id) and not visible_mark(0, weapon_id) and glow_at(weapon_id) == null and k.audit_zones().is_empty(),
			"natural qualification expiry clears the effect without removing the hand card"): return
	await photo("03-expired-in-hand")
	await end_board()
	print("PC_YANHUI_HAND_LIFECYCLE_PASS")
	quit(0)
