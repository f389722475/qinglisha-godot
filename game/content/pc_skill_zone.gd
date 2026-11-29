extends RefCounted
## Only known single-pick UISelCardDlg requests. Keep the engine option ID
## intact, including wrapped legacy IDs; this is a view, not a second rule.
const HAND := 1
const EQUIP := 2
const JUDGE := 4
const GROUP := "pc_zone_group:"
const SLOTS := ["weapon", "armor", "offensive_mount", "defensive_mount", "treasure"]
const SLOT_LABELS := ["武器牌", "防具牌", "-1马", "+1马", "宝物"]
# spell, choice kind, stage, wrapper (empty for standard receipts), zone flags
const PROFILES := {
	"yj_gongqi": [433, "pc_native_yj4_field_choice", "gong_zone", "yj4_field_zone", 3],
	"yj_anguo": [745, "pc_native_yj4_field_choice", "anguo_zone", "yj4_field_zone", 2],
	"yj_qiaomeng": [729, "pc_native_yj4_field_choice", "qiao", "yj4_field_zone", 2],
	"jie_yj_gongqi": [11188, "pc_native_xinghe5_martial_choice", "gong_drop", "b513_gong_drop", 3],
	"mou_qiaomeng": [1259, "pc_native_mougong_martial_choice", "qiao_pick", "", 7],
	"mou_duanliang_1059": [1059, "pc_native_mougong_strategy_choice", "strategy_take", "", 3],
	"mou_tieji": [1023, "pc_native_mougong_strategy_choice", "strategy_take", "", HAND | EQUIP],
	"jie5_yanzhu": [991, "pc_native_jie5_household_choice", "take", "j19_zone", HAND | EQUIP | JUDGE],
	"star_yishi": [983, "pc_native_star5_frontier_choice", "gear", "b11_yi_take", EQUIP],
	"shi_ganggeng": [1410, "pc_native_shi_tianfeng_choice", "geng_strip", "", HAND | EQUIP | JUDGE],
	"shen_cuike": [175, "pc_native_divine_campaign_choice", "cuike_strip", "", 7],
}
const GROUP_PROFILES := {
	"shi_duanyang": [1416, "pc_native_shi_huangzu_choice", "duan_recast", "pc_native_shi_huangzu"],
	"mou_liyu": [1389, "pc_native_mougong_strike_choice", "li_pick", "pc_native_mougong_strike"],
	"shi_jixi_1544": [1544, "pc_native_shi_dengai_choice", "ji_cost", "pc_native_shi_dengai"],
}


static func group_spec(d: Dictionary, frame: Dictionary, hand_count: int) -> Dictionary:
	var row: Array = GROUP_PROFILES.get(d.get("effect", ""), [])
	if row.is_empty() or d.kind != row[1] or d.stage != row[2] or frame.get("kind") != row[3] \
		or frame.get("step") != row[2] or d.target != frame.target or d.target == d.actor:
		return {}
	var max_count: int
	var flags := HAND | EQUIP | JUDGE
	var invoke := int(row[0]) == 1544
	match int(row[0]):
		1416:
			if frame.get("recast", -1) != 0:
				return {} # retained legacy staged requests are not reinterpreted
			max_count = 2
		1389:
			if not frame.get("picked", [-1]).is_empty():
				return {}
			max_count = int(frame.amount)
		1544:
			# The configured standard military trait costs one hand/equip
			# on the current turn holder; self cost is not a zone picker.
			max_count = 1
			flags = HAND | EQUIP
	if max_count < 1 or not d.options.any(func(o: Dictionary) -> bool: return o.action == "pass"):
		return {}
	var offered := _group_offers(d, hand_count)
	return {"spell": row[0], "min": 1, "max": max_count, "offered": offered,
		"flags": flags, "invoke": invoke} if not offered.is_empty() else {}


static func exact_group(d: Dictionary, hand_count: int, spell: int, flags: int, exact: int) -> Dictionary:
	# The caller pins the authorized actor, peer, stage and spell. Unlike
	# optional groups, the native exact-count selector has no pass button.
	if exact < 1 or d.options.any(func(o: Dictionary) -> bool: return o.action == "pass"):
		return {}
	for op: Dictionary in d.options:
		var mask := HAND if op.action == "hidden" else (JUDGE if op.action == "remove_judgment" else EQUIP)
		if (flags & mask) == 0:
			return {}
	var offered := _group_offers(d, hand_count)
	return {"spell": spell, "min": exact, "max": exact, "offered": offered, "flags": flags} if offered.size() >= exact else {}


static func _group_offers(d: Dictionary, hand_count: int) -> Dictionary:
	var offered := {}
	for op: Dictionary in d.options:
		if op.action == "pass":
			continue
		if op.target != d.target:
			return {}
		if op.action == "hidden" and int(op.card) == -1:
			for i in hand_count:
				offered["h%d" % i] = op
		elif op.action.begins_with("remove_"):
			var id := int(op.get("field_card", op.card))
			if id < 0 or offered.has("c%d" % id):
				return {}
			var choice := op.duplicate()
			choice.card = id
			offered["c%d" % id] = choice
		else:
			return {}
	return offered


static func group_id(tokens: PackedStringArray) -> String:
	return GROUP + ",".join(tokens)


static func checked_group(spec: Dictionary, key: String) -> Dictionary:
	if spec.is_empty() or not key.begins_with(GROUP) or key.length() > 4096:
		return {}
	var keys := key.trim_prefix(GROUP).split(",")
	if keys.size() < int(spec.min) or keys.size() > int(spec.max):
		return {}
	var seen := {}
	var chosen: Array[Dictionary] = []
	for token: String in keys:
		if seen.has(token) or not spec.offered.has(token):
			return {}
		seen[token] = true
		chosen.append(spec.offered[token])
	return {"id": key, "action": "pc_zone_group", "card": -1, "target": -1, "zone_choices": chosen}


static func project(d: Dictionary, public_players: Array, group := {}, explicit_route: Array = []) -> Dictionary:
	var route: Array = PROFILES.get(String(d.get("effect", "")), []) if explicit_route.is_empty() else explicit_route
	if not group.is_empty():
		route = [group.spell, d.kind, d.stage, "", group.flags]
	if route.is_empty() or d.get("kind", "") != route[1] or d.get("stage", "") != route[2]:
		return {}
	var target_id := int(d.get("target", -1))
	var options: Array = d.get("options", [])
	var flat_receipts: bool = route[3] == "j19_zone"
	var equipment_receipt: bool = route[3] == "b11_yi_take"
	# F.start leaves the frame target at -1; only explicit flat receipts
	# can supply the peer. Every remaining option must agree below.
	if flat_receipts and target_id == -1 and not options.is_empty():
		target_id = int(options.front().get("target", -1))
	if target_id < 0 or target_id >= public_players.size() or target_id == int(d.actor):
		return {}
	var target: Dictionary = public_players[target_id]
	var flags := int(route[4])
	var pick := {"spell": route[0], "target": target_id, "flags": flags, "hand": [], "equip": {}, "judge": [], "pass": ""}
	var required_single := int(route[0]) in [991, 1023, 1410]
	if required_single or equipment_receipt:
		pick.clock = true
	if equipment_receipt:
		pick.equip_center = true
	if equipment_receipt or int(route[0]) == 1410:
		pick.equip_order = [0, 1, 3, 2, 4] # UISelCardDlg:1111–1121
	if not group.is_empty():
		pick.group = {"min": group.min, "max": group.max}
	var seen := {}
	var count := 0
	for op: Dictionary in options:
		if op.action == "pass":
			if required_single or not pick.pass.is_empty():
				return {}
			pick.pass = String(op.id)
			continue
		# YiShi's legacy engine receipt names the public equipment ID only;
		# bind it to the frame peer's actual public slot, never by label.
		if int(op.target) != (-1 if equipment_receipt else target_id):
			return {}
		var raw := op
		if equipment_receipt:
			var slot := _equipment_slot(target, int(op.card))
			if op.action != route[3] or slot.is_empty():
				return {}
			raw = {"action": "remove_" + slot, "target": target_id, "card": op.card}
		elif int(route[0]) == 1410:
			if op.get("skill") != "shi_ganggeng" or not String(op.id).ends_with(":shi_ganggeng"):
				return {}
		elif flat_receipts:
			if op.action != route[3] or not op.get("zone_action") is String:
				return {}
			raw = {"action": op.zone_action, "target": op.target, "card": op.card}
		elif not String(route[3]).is_empty():
			if op.action != route[3] or not op.get("zone") is Dictionary:
				return {}
			raw = op.zone
		if int(raw.target) != target_id:
			return {}
		var action := String(raw.action)
		var id := int(raw.get("field_card", raw.card) if not group.is_empty() else raw.card)
		var receipt := String(op.id) if group.is_empty() else "c%d" % id
		match action:
			"hidden":
				if (flags & HAND) == 0 or id != -1 or not pick.hand.is_empty() or int(target.hand_count) <= 0:
					return {}
				# Backs are anonymous slots. No other seat's hand is consulted.
				for i in int(target.hand_count):
					pick.hand.append({"back": i, "id": ("h%d" % i) if not group.is_empty() else receipt})
			"remove_judgment":
				var face := _judgment(target, id)
				if (flags & JUDGE) == 0 or face.is_empty() or seen.has(id):
					return {}
				seen[id] = true
				pick.judge.append({"face": face, "id": receipt})
			_:
				var slot := action.trim_prefix("remove_")
				if (flags & EQUIP) == 0 or slot not in SLOTS or not action.begins_with("remove_") or pick.equip.has(slot):
					return {}
				var face: Dictionary = target.get(slot, {})
				if face.is_empty() or (id >= 0 and id != int(face.id)):
					return {}
				pick.equip[slot] = {"face": face, "id": receipt}
		count += 1
	if equipment_receipt or group.get("invoke", false):
		if pick.pass.is_empty(): return {}
		# Only the initial invocation may be declined. The subsequent
		# confirm-only picker has no close button (ShiJiXi1544:276–291).
		pick.invoke_pass = pick.pass
		pick.pass = ""
		pick.clock = true
		pick.invoke_caption = ("你可发动义释，令本次伤害-1，并获得%s1张装备牌" if equipment_receipt
				else "你可以发动急袭，弃置%s1张牌并执行后续效果")
	return pick if count > 0 else {}


static func _equipment_slot(target: Dictionary, id: int) -> String:
	if id >= 0:
		for slot: String in SLOTS:
			if int(target.get(slot, {}).get("id", -1)) == id:
				return slot
	return ""


static func _judgment(target: Dictionary, id: int) -> Dictionary:
	for row: Dictionary in target.get("judgment", []):
		if int(row.card.id) == id:
			return row.card
	return {}


static func caption(effect: String, who: String, max_count := 0, picked := 0) -> String:
	match effect:
		"yj_anguo": return "请选择对方需要收回的装备" # UISelCardDlg:235
		"yj_gongqi", "jie_yj_gongqi", "yj_qiaomeng", "mou_qiaomeng", "shen_cuike": return "弃置%s1张牌" % who
		"mou_duanliang_1059": return "获得%s1张牌" % who
		"mou_tieji": return "你发动了铁骑, 获得%s1张牌" % who
		"jie5_yanzhu": return "你发动了宴诛，获得%s区域内的1张牌" % who
		"star_yishi": return "你发动了义释，获得%s1张装备牌" % who
		"shi_ganggeng": return "你已触发刚鲠，请弃置%s区域里的1张牌" % who
		"shi_duanyang": return "选择重铸至多2张牌"
		"shi_jixi_1544": return "请选择并弃置%s1张牌" % who
		"mou_liyu":
			var ask := "请获得其中的1张牌" if max_count == 1 else "请获得其中的至多%d张牌" % max_count
			return ask + "，然后%s摸%d张牌" % [who, picked] if picked > 0 else ask
	return ""
