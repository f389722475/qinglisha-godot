extends "res://tests/test_pc_bijing_wanglie_hand_tags.gd"
## Windows viewport clicks through an actual forms27 military-8 match. The
## setup uses legal commands only, no view replacement or injected zones.
const Ji := preload("res://rules/pc_native_ji_trio_rules.gd")
const Draft := preload("res://presentation/original_pc/table/qingdao_draft.gd")
var _wires: Array[String] = []


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture = arg.trim_prefix("--capture-dir=")
	if not check("--isolated-prefs" in OS.get_cmdline_user_args() and capture.is_absolute_path()
		and DisplayServer.get_name() == "Windows" and root.size == Vector2i(1334, 750),
		"isolated actual Windows viewport, 1334x750"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(capture)
	var ok := await _exchange_other()
	if is_instance_valid(host): await end_table()
	if ok: ok = await _exchange_own()
	if is_instance_valid(host): await end_table()
	print("PC_KAIGONG_087_WINDOW_", "PASS" if ok and failures == 0 else "FAIL")
	quit(int(not ok or failures != 0))


func _boot_kaigong() -> bool:
	var heroes := [874, 3, 9, 10, 14, 19, 25, 26].map(func(id: int) -> String: return H.key(id))
	var setup := {
		0: ["heart", 7, "sha"], 1: ["club", 1, "juedou"], 2: ["diamond", 6, "shan"],
		134: ["heart", 7, "tao"], 135: ["spade", 7, "sha"],
	}
	var deck: Array = []
	for id in 136: deck.append(setup.get(id, ["diamond", id % 13 + 1, "shan"]).duplicate())
	k = K.new()
	return (check(k.start_military_hero_batch(81, heroes[0], M.EIGHT,
		{"roles": M.roles(M.EIGHT), "heroes": heroes, "deck": deck}, H.REVISION_B5_V1)
		and k._native_087_skill_cast_rules(), "natural match with native exchange rules, seed81")
		and reach(0, "play") and play("use", 0, 1)
		and reach(1, "dodge") and play("pass") and reach(0, Ji.ASK, "kai_peer"))


func _choose_holder(holder: int) -> bool:
	if not _boot_kaigong(): return false
	await begin_table()
	_wires.clear()
	table.choice_requested.connect(func(_req: int, _rev: int, wire: String) -> void: _wires.append(wire))
	var d := decision()
	var stamp := Draft.stamp_for(d)
	var original_hash := k.fingerprint()
	var peer := offer("sp_ji_peer", -1, holder)
	var confirm := button("ConfirmAction")
	if not check(not peer.is_empty() and confirm != null and confirm.disabled
		and not table._layout_seats[0].disabled and not table._layout_seats[1].disabled
		and table._layout_seats[2].disabled, "only the real damage participants can be confirmed"):
		return false
	if not (await click(table._layout_seats[holder].face_hit)
		and _untouched(stamp, original_hash, 0, "portrait draft")): return false
	if holder == 1: await take_photo("01-kaigong-holder-selected")
	confirm = button("ConfirmAction")
	if not check(confirm != null and not confirm.disabled, "choose holder then confirm"):
		return false
	if not await click(confirm): return false
	return check(sends == 1 and accepted and _wires == [peer.id] and decision().stage == "kai_cards",
		"holder sends only the corresponding authority receipt into material selection")


func _exchange_other() -> bool:
	if not await _choose_holder(1): return false
	var picker: Control = table._zone_picker
	var d := decision()
	var zone: Dictionary = d.get("pc_skill_zone", {})
	var stamp := Draft.stamp_for(d)
	var original_hash := k.fingerprint()
	if not check(picker != null and picker.visible and picker._groups.size() == 1
		and picker._groups[0].label.text == "手\n牌" and picker._title.texture != null
		and picker._yin_clock.visible and not table._self_timebar.visible and zone.get("group") == {"min": 1, "max": 2}
		and k.view_for(1).decision.is_empty(), "actual hand-only modal, one original timer, remote decisions private"):
		return false
	var confirm := button("SourceZoneConfirm")
	var one := button("ZoneBack_0") as Tile
	var two := button("ZoneBack_2") as Tile
	var deadline: int = picker._yin_clock.deadline_ms
	if not check(confirm != null and confirm.disabled and one != null and two != null and one._back and two._back,
		"only anonymized backs can be selected and empty selection cannot confirm"):
		return false
	if not (await click(one) and await click(two) and _untouched(stamp, original_hash, 1, "two opaque clicks")):
		return false
	if not check(one.selected and two.selected and not confirm.disabled and picker._yin_clock.deadline_ms == deadline,
		"two real selected tile visuals, no request or countdown restart"):
		return false
	await take_photo("02-kaigong-other-two-backs")
	if not await click(confirm): return false
	if not check(sends == 2 and accepted and _wires.back() == zone.receipts_by_count[2] and not picker.visible
		and decision().stage == "kai_use" and k._deck.slice(-2) == [4, 5] and 135 in k._players[1].hand
		and 134 in k._players[1].hand, "one two-card receipt moves real cards, then closes the modal"):
		return false
	if not await _check_page([4, 5], "2号位", "03-kaigong-private-use-page"): return false
	var d_use := decision()
	var use_sha := offer("sp_ji_kai_use", 135, 7)
	if not check(not use_sha.is_empty() and offer("sp_ji_kai_use", 135, 3).is_empty(),
		"only authority-issued real Sha target receipts"):
		return false
	original_hash = k.fingerprint()
	stamp = Draft.stamp_for(d_use)
	if not (await click(hand(135)) and _untouched(stamp, original_hash, 2, "real Sha draft")): return false
	confirm = button("ConfirmAction")
	if not check(hand(135).selected and confirm != null and confirm.disabled
		and not table._layout_seats[1].disabled and not table._layout_seats[7].disabled
		and table._layout_seats[3].disabled,
		"real Sha requires a legal target, both distance-one seats lit and seat 3 disabled"):
		return false
	if not (await click(table._layout_seats[7].face_hit) and _untouched(stamp, original_hash, 2, "real aimed seat seven")):
		return false
	await take_photo("04-kaigong-legal-sha-seat-seven")
	confirm = button("ConfirmAction")
	if not check(confirm != null and not confirm.disabled, "legal target enables the shared confirmation"): return false
	if not await click(confirm): return false
	var realized: Array = k.view_for(0).events.filter(func(e: Dictionary) -> bool:
		return e.kind == "use" and e.get("shown", {}).get("id") == 135 and e.actor == 0 and e.target == 7)
	return check(sends == 3 and accepted and _wires.back() == use_sha.id and realized.size() == 1
		and 135 not in k._players[1].hand and not decision().has("pc_hand_page") and hand(135) == null,
		"one exact card command aims at seat seven and consumes that physical card, temporary row clears") and _strict()


func _exchange_own() -> bool:
	if not await _choose_holder(0): return false
	var confirm := button("KaiGongConfirmOwn")
	if not check(confirm != null and confirm.disabled and not table._zone_picker_visible()
		and hand(1) != null and hand(2) != null, "self exchange uses own actual hand and no modal"):
		return false
	var d := decision()
	var stamp := Draft.stamp_for(d)
	var original_hash := k.fingerprint()
	if not (await click(hand(1)) and await click(hand(2)) and _untouched(stamp, original_hash, 1, "two own hand picks")):
		return false
	if not check(hand(1).selected and hand(2).selected, "own cards are both raised, no staged material command"):
		return false
	await take_photo("05-kaigong-own-hand-selection")
	if not await click(button("KaiGongConfirmOwn")): return false
	if not check(sends == 2 and accepted and _wires.back() == Ji.kaigong_self_id([1, 2])
		and k._deck.slice(-2) == [1, 2] and 135 in k._players[0].hand,
		"one true grouped receipt exchanges real selected physical cards"):
		return false
	if not await _check_page([1, 2], "1号位", "06-kaigong-own-private-use-page"): return false
	var reused := hand(135)
	if not await click(button("Action_pass")): return false
	if not check(sends == 3 and accepted and not decision().has("pc_hand_page") and hand(135) == reused
		and reused._card_tip.is_empty() and hand(1) == null and hand(2) == null,
		"declining page preserves real exchanged hand; even same tile loses the source tag"): return false
	await take_photo("07-kaigong-normal-hand-after-cancel")
	return _strict()


func _check_page(bottom: Array[int], holder_name: String, screenshot: String) -> bool:
	var d := decision()
	var page: Dictionary = d.get("pc_hand_page", {})
	var shown: Array = page.get("cards", [])
	if not check(shown.size() == 4 and shown.map(func(f: Dictionary) -> int: return int(f.id)) == bottom + [135, 134]
		and k.view_for(7).decision.is_empty() and hand(bottom.front()) != null and hand(135) != null,
		"only authorized real exchange faces, original order and no observer leak"): return false
	var holder := hand(135)
	if not check(holder._card_tip == holder_name and holder._card_tip_center == 98.0 and not holder._equipment
		and not holder.disabled and not holder._back and holder._type == "sha" and hand(134).disabled,
		"hand-source real Sha shows correct centered y98 title; unusable full-health Tao stays dim"): return false
	for id: int in bottom:
		var tile := hand(id)
		if not check(tile != null and tile._card_tip == "牌堆底" and tile._card_tip_center == 98.0 and not tile._equipment
			and (tile._type != "shan" or tile.disabled), "deck-source tag y98, original face, Shan stays visible but disabled"):
			return false
	await take_photo(screenshot)
	return true


func _untouched(stamp: Vector2i, hash_before: String, expected: int, label: String) -> bool:
	return check(Draft.stamp_for(decision()) == stamp and k.fingerprint() == hash_before and sends == expected
		and _wires.size() == expected, label + " is local only, same authority fingerprint/request")


func _strict() -> bool:
	return check(k.audit_zones().is_empty() and REPLAY.validate_replay(k.replay_record(), true).ok,
		"strict independent replay and conserved physical card zones")
