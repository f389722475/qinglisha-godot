extends RefCounted
## The four 914 controls are laid out by XiongZiNode, not by the ordinary skill columns.
const ROOT := "original_pc/shi_zhouyu/"
const Assets := preload("res://appearance/local_resources.gd")
const Action := preload("res://presentation/original_pc/hand/decision_button.gd")
const RAIL_BACK := ["huang", "hong", "lan"]

var frame := -1
var aim := ""
var peer := -1
var choosing_back := false
var paying := false
var paid: Array[int] = []


func sync(d: Dictionary) -> void:
	var next := int(d.get("zhouyu_form", {}).get("frame", -1))
	if next != frame:
		frame = next
		aim = ""
		peer = -1
		choosing_back = false
		close_cost()
	if frame < 0: return
	if d.stage == "yan_peer":
		aim = "yan_reveal"
	elif d.stage == "yan_tail" and int(d.zhouyu_form.branch) == 1:
		aim = "burn_peer"
	elif d.stage == "fen_pay":
		paying = true
		for card: int in d.selected_cards:
			if card not in paid: paid.append(card)


func close_cost() -> void:
	paying = false
	paid.clear()


func toggle_cost(d: Dictionary, id: int) -> void:
	if not paying or id not in d.zhouyu_form.discard: return
	if id in d.get("selected_cards", []): return # A timed/AI receipt is already locked.
	if id in paid: paid.erase(id)
	elif paid.size() < int(d.amount): paid.append(id)


static func group_id(kind: String, seat: int, cards: Array[int]) -> String:
	return "zhou914:%s:%d:%s" % [kind, seat, ",".join(cards.map(func(card: int) -> String: return str(card)))]

static func art(file: String) -> Texture2D:
	return Assets.get_local(ROOT + file + ".png") as Texture2D


static func title(spell: int, level: int) -> Texture2D:
	# PlayerViewDataExtend marks these rows bXiongZi. In PassiveSkillButton
	# that flag bypasses the 1646_0 (ordinary skill row) asset at level zero.
	var suffix := "_%d" % level if level > 0 else ""
	return art("%d%s" % [spell, suffix])


static func rail(level: int, spells: Array) -> Dictionary:
	# XiongZiNode.lua:29–37,65–123: the rail starts at the face's left,
	# grows bottom-up and uses *lower-left* button positions. The painted
	# word is centered inside its button (PassiveSkillButton.lua:157–161).
	var ids := spells.duplicate()
	ids.sort()
	ids.reverse()
	var background := art("szy_jinengdi_" + RAIL_BACK[level])
	if background == null or ids.is_empty(): return {}
	var extent := background.get_size()
	var includes_xiongzi := 1646 in ids
	var x := 15.0 if includes_xiongzi else -10.0
	var y := 0.0 if includes_xiongzi else 23.0
	var layout := {}
	for id: int in ids:
		var word := title(id, level)
		if word == null: return {}
		var words := word.get_size()
		if layout.is_empty(): x -= words.x * 0.5
		var baseline := y if id == 1646 else y - 10.0
		layout[id] = Rect2(Vector2(x - words.x * 0.5, -baseline - words.y), words)
		y += words.y
	return {"buttons": layout, "texture": background, "back": Rect2(Vector2(x, -100.0) - extent * 0.5, extent)}


static func option(d: Dictionary, action: String, branch := -1, peer := -1) -> Dictionary:
	for op: Dictionary in d.get("options", []):
		if op.action == action and (branch < 0 or int(op.get("branch", -1)) == branch) and (peer < 0 or int(op.target) == peer):
			return op
	return {}


static func choice_caption(d: Dictionary, op: Dictionary, caster: String) -> String:
	match String(op.action):
		"show_and_burn": return "展示同颜色手牌，受到火焰伤害"
		"draw_and_chain": return "%s摸牌，你进入连环状态" % caster
		"burn_peer": return "对1名满足条件的角色造成火焰伤害"
		"draw": return "摸%d张牌" % int(op.amount)
		"more_fire": return "此次传导中伤害+1"
		"retain_chain": return "弃置%d张牌并维持连环状态" % int(d.amount)
	return ""


static func limited_button(branch: int) -> Action:
	var plate := art("paiju_btn_xiandingji" if branch > 0 else "game_btn_bg2")
	if plate == null: return null
	var b := Action.new()
	b.name = "XiongZi_%d" % branch if branch > 0 else "XiongZiCancel"
	b.text = "选项一" if branch == 1 else ("选项二" if branch == 2 else "取消")
	b.set_art(branch > 0, &"")
	b.background_texture = plate
	b.word_texture = art("choice_1646_%d" % branch if branch > 0 else "game_btn_txt_cancel")
	b.word_centered = true # GameButton.initUI: center fontSprite within animSprite.
	b.custom_minimum_size = b.background_texture.get_size()
	return b
