extends RefCounted
## RenDe.lua:79–100,136–166. The live client keeps an editable set and ONE seat
## until Confirm. Only then adapt it to existing recorded kernel operations.
var frame_id := -1
var actor := -1
var skill := ""
var cards: Array[int] = []
var target := -1
var sending := false
var sent_request := -1
var expected_locked: Array[int] = []

func clear() -> void:
	frame_id = -1
	actor = -1
	skill = ""
	cards.clear()
	target = -1
	sending = false
	sent_request = -1
	expected_locked.clear()

func sync(d: Dictionary) -> void:
	var p: Dictionary = d.get("gift_picker", {})
	if p.is_empty():
		if frame_id >= 0: clear()
		return
	if frame_id != int(p.frame) or actor != int(d.actor) or skill != String(d.effect):
		clear()
		frame_id = int(p.frame)
		actor = int(d.actor)
		skill = String(d.effect)
		cards.assign(p.locked)
	elif sending and sent_request >= 0 and sent_request != int(d.request_id) and expected_locked != p.locked:
		# A different input won this request. Never finish a superseded confirm.
		sending = false
		cards.assign(p.locked)
		target = -1
	if target not in p.targets: target = -1

func available(d: Dictionary) -> Array[int]:
	var ids: Array[int] = []
	if d.gift_picker.get("protocol") == "shi_chiyun":
		ids.assign(d.gift_picker.cards)
		return ids
	for op: Dictionary in d.get("options", []):
		if op.action == "select" and op.skill == skill: ids.append(int(op.card))
	return ids

func toggle_card(d: Dictionary, id: int) -> void:
	if sending or id not in available(d): return
	if id in cards: cards.erase(id)
	else: cards.append(id)

func choose_target(d: Dictionary, id: int) -> void:
	if not sending and id in d.gift_picker.targets: target = -1 if target == id else id

func can_confirm(d: Dictionary) -> bool:
	return not sending and not cards.is_empty() and target in d.gift_picker.targets

func start(d: Dictionary) -> bool:
	if not can_confirm(d): return false
	sending = true
	sent_request = -1
	return true

func next(d: Dictionary) -> Dictionary:
	if not sending or frame_id < 0 or not d.has("gift_picker") or sent_request == int(d.request_id): return {}
	var locked: Array = d.gift_picker.locked
	if target not in d.gift_picker.targets or not locked.all(func(id: int) -> bool: return id in cards):
		sending = false
		return {}
	var missing := -1
	for id in cards:
		if id not in locked:
			missing = id
			break
	for op: Dictionary in d.options:
		if op.skill != skill: continue
		if (missing >= 0 and op.action == "select" and int(op.card) == missing) or (missing < 0 and op.action == "give" and int(op.target) == target):
			expected_locked.assign(locked)
			if missing >= 0: expected_locked.append(missing)
			sent_request = int(d.request_id)
			return op
	sending = false
	return {}

func prompt(d: Dictionary) -> String:
	if d.gift_picker.get("protocol") == "shi_chiyun":
		return "你可发动炽沄，交给1名其他角色任意张手牌"
	var remaining := 2 - int(d.gift_picker.given)
	if remaining <= 0: return "选择任意张手牌交给1名角色"
	var extra := "视为使用1张基本牌" if skill == "jie_rende" else "回复1点体力"
	if cards.size() >= remaining:
		return "选择任意张手牌交给1名角色（%s）" % (extra if skill == "jie_rende" else "可以" + extra)
	return "选择任意张手牌交给1名角色（再给%d张%s）" % [remaining - cards.size(), extra if skill == "jie_rende" else "可以" + extra]
