extends RefCounted

const Rules := preload("res://rules/match_kernel.gd")
const Deck := preload("res://content/pc_event_cards.gd")
const Ai := preload("res://rules/identity_ai.gd")
const LOCAL := Deck.LOCAL_SWITCH_SEATS
const REPLIES := ["dodge", "duel", "aoe_sha", "counter", "collateral_sha"]
const SIMPLE := ["ys_liangcao","ys_shengyan","ys_fenbing","ys_jianyu","sha","wuzhong","jiu","nanman","wanjian","tao","juedou"]


static func choose(view: Dictionary, casts: Dictionary, replies: Dictionary) -> Dictionary:
	var d: Dictionary = view.decision
	var actor := int(d.actor)
	var local := actor in LOCAL
	if d.kind == "play":
		if local and casts.size() == 3 and replies.size() == 3:
			for op: Dictionary in d.options:
				if op.action == "use" and op.skill == "" and op.effective in Deck.GROUP_TRICKS:
					return op
		for op: Dictionary in d.options:
			if not local and op.action == "use" and op.skill == "" and op.effective in ["ys_fenbing","ys_jianyu"]:
				return op
		for op: Dictionary in d.options:
			if op.action != "use" or op.skill != "" or op.effective not in SIMPLE:
				continue
			if local:
				if not casts.has(actor) and op.effective not in ["jiu","tao"]: return op
			elif (op.target in LOCAL and not replies.has(op.target)) or op.effective in ["nanman","wanjian"]:
				return op
		for op: Dictionary in d.options:
			if op.action == "end": return op
	elif d.kind in REPLIES:
		if local and not replies.has(actor):
			for op: Dictionary in d.options:
				if op.action == "respond" and op.card >= 0 and op.skill == "": return op
		for op: Dictionary in d.options:
			if op.action == "pass":
				return op
	elif d.kind == "discard":
		for op: Dictionary in d.options:
			if op.action == "discard":
				return op
	else:
		for op: Dictionary in d.options:
			if op.action == "pass": return op
	return Ai.pick(view)
