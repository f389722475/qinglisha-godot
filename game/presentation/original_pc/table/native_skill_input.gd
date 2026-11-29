extends RefCounted
## Only maps the private decision's opaque options to player input; never infers validity from a name.
## Mixed forms, ordered multiple targets, piles and special prompts must retain their own controller.
const Style := preload("res://presentation/original_pc/hud/skill_button.gd")
const CONTRACTS := preload("res://content/pc_skill_input_contracts.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const TargetDraft := preload("res://content/pc_target_draft.gd")
const Advisers5 := preload("res://rules/pc_native_zhi_counsel.gd")
## Effective PC getOptTips literals for the material stage. Dynamic wording
## (ZiYuan 121–141) below follows draft state, not the old staged-request hint.
const MATERIAL_HINTS := {
	102: "选择2张相同花色的手牌，当做【万箭齐发】使用", # LuanJi:36
	11072: "你可以将2张手牌当【万箭齐发】使用", # JieLuanJi:37
	1147: "你可发动【乱击】，将2张手牌当【万箭齐发】使用", # MouLuanJi:48
	282: "选择1张杀弃置，并选择1名角色令其弃置1张牌", # JueSi:54
	360: "是否选择1名角色给1张杀，之后你有机会摸1张牌", # FuMan:16
	223: "选择1张手牌置于1名没有“咒”的其他角色上，当做该角色的判定牌", # ZhouFu:19
	2104: "请选择弃置1张牌并指定1名角色，使你与其距离为1", # FenXun:20
	11122: "交给1名角色1张【杀】，你回1血，他摸1牌，红【杀】他回1血，属性【杀】他再摸1牌", # WuYuan:22
	1463: "你可以发动【制衡】，弃置选定的牌并摸牌", # MouZhiHeng:65 (base wording)
	489: "请选择2张手牌或装备牌弃置，然后摸1张牌", # ShenXing:18
	869: "请弃置2张牌，颜色不同摸2张牌，否则摸1张", # JieShenXing:29
	750: "请选择1张黑色锦囊牌及1名其他角色，令其弃置1张锦囊牌或2张非锦囊牌", # MieJiNew:42
	433: "弃置1张牌（装备牌则可弃别人的牌），使你攻击范围无限", # GongQi:20
	1179: "你可将至多2张手牌给其他角色，其用谏你们摸牌，否则你们弃牌", # KuJian:54–58, standard rules
	890: "你可发动破降，交给1名角色1张牌，发动相应效果", # PoXiang:33
	1387: "是否发动【计御】，弃置1张手牌，获得与此牌不同类型的牌各1张", # JiYu:47,64
}
var mode := ""
var key := ""
var spell := -1
var title := ""
var request := -1
var revision := -1
var options: Array[Dictionary] = []
var card := -1
var seat := -1
var zone_peer := -1
var needs_declaration := false
var declaring := false
var virtual_choice := ""
var free_basic := false
var edit: Dictionary = {}
var picked: Array[int] = []
var picked_seats: Array[int] = []

static func binding_key(b: Dictionary) -> String:
	return String(b.get("ui_key", b.get("key", "")))


static func option_key(o: Dictionary) -> String:
	return String(o.get("ui_key", o.get("skill", "")))


static func classify(b: Dictionary, d: Dictionary, hand: Array) -> Dictionary:
	var play: bool = d.get("kind") == "play"
	var binding := binding_key(b)
	var xiuge: bool = int(b.spell) == 1479 and b.key == "sp_weizhuang_xiuge"
	var xiuge_reply: bool = xiuge and d.get("kind") in ["dodge", "rescue"]
	if not b.get("enabled", false): return {}
	if int(b.spell) == 1673 and b.key == "shi_wuyi" and d.get("kind") in ["play", "dodge", "collateral_sha"]:
		var wu_ops: Array[Dictionary] = []
		for o: Dictionary in d.get("options", []):
			if o.skill == b.key and o.get("pc_wuyi", false): wu_ops.append(o)
		if not wu_ops.is_empty():
			return {"mode":"virtual_basic", "ops":wu_ops, "free_basic":true,
				"virtual_choice":"shan" if d.kind == "dodge" else ""}
	if not play and not xiuge_reply: return {}
	var target_play: Dictionary = d.get("pc_target_play", {}).get(binding, {})
	if play and not target_play.is_empty():
		# The rail click starts a local draft in the current play request.
		return {"mode": "target_draft", "edit": target_play}
	var direct: Dictionary = d.get("pc_material_play", {}).get(binding, {})
	if not direct.is_empty():
		return {"mode":"material_edit", "edit":direct}
	var flags := Style.style_flags(int(b.spell))
	if flags.is_empty() or int(flags[0])!=1: return {}
	var ops: Array[Dictionary] = []
	for o: Dictionary in d.get("options", []):
		if option_key(o) == binding: ops.append(o)
	if ops.is_empty(): return {}
	var first: Dictionary = ops.front()
	# BiDie_GuiGe 1479: the cost can be in the equipped zone, and the
	# material can have more than one permitted resulting card/subtype.
	if xiuge:
		var action := "use" if play else "respond"
		if ops.all(func(o: Dictionary) -> bool:
			return (o.action == action and int(o.card) >= 0 and o.effective in ["sha", "shan", "tao", "jiu"]
				and not o.has("targets") and not o.has("materials"))):
			return {"mode": "virtual_basic", "ops": ops}
		return {}
	# Tapping active TunTian enters the numeric GameButton; it spends nothing.
	if int(b.spell) == 1542 and first.action == "pc_native_shi_tuntian" and first.skill == "shi_tuntian_1542" and ops.size() == 1:
		return {"mode": "open", "ops": ops}
	if (int(b.spell) == 11135 and b.key == "sp_qianxin_letter" and first.action == "pc_native_sp_posts_play"
			and ops.size() == 1 and first.get("pc_qianxin_open", false)):
		return {"mode": "open", "ops": ops}
	if (int(b.spell) == 1192 and b.key == "sp4_jichou" and first.action == "pc_native_sp4_strategy_play"
			and ops.size() == 1 and first.get("pc_jichou_open", false)):
		return {"mode": "open", "ops": ops}
	if (int(b.spell) == 1647 and b.key == "shi_heyun" and first.action == "pc_native_shi_heyun"
			and ops.size() == 1 and first.get("pc_heyun_open", false)):
		return {"mode": "open", "ops": ops}
	if (int(b.spell) == 1677 and b.key == "zhi_fubi" and first.action == "pc_native_zhi5_ordinance_play"
			and ops.size() == 1 and first.get("pc_sun_fubi_open", false)):
		return {"mode": "open", "ops": ops}
	if first.action == "pc_rende_gift" and int(b.spell) in [31,699]: return {"mode":"gift","ops":ops}
	var same := ops.all(func(o: Dictionary) -> bool: return o.action==first.action and o.effective==first.effective and o.get("nature","")==first.get("nature",""))
	# A two-material, multi-seat, recast or combined-mode declaration is NOT a singleton.
	if not same or ops.any(func(o: Dictionary) -> bool: return o.has("targets") or o.has("collateral_victim") or o.get("materials",[]).size()>1 or o.get("b37_auto_aim",false)): return {}
	if ops.size()==1 and int(first.card)<0 and int(first.target)<0:
		# pc_use_hero_skill's _new() only opens a cancellable selection frame for these costs.
		# For other openers, never dispatch a potentially irreversible effect on a rail click.
		var explicit_open: bool = first.action=="pc_use_hero_skill" and first.skill in ["zhiheng","jie_zhiheng","jieyin","fanjian","jie_fanjian","qiangxi","jie_qiangxi","qingnang","jie_qingnang","lijian","jie_guose"]
		# Clicking the limited mark begins ShiZhenFeng's option row; the
		# opener itself never casts the skill. Do not insert an extra OK.
		explicit_open = explicit_open or (int(b.spell) == 1352 and first.action == "pc_native_shi_attack_play" and first.skill == "shi_zhenfeng")
		explicit_open = explicit_open or (int(b.spell) == 1441 and first.action == "pc_native_sp4_stupa_play" and first.skill == "sp4_jingtu")
		explicit_open = explicit_open or (not first.has("materials") and CONTRACTS.opens_material_selection(int(b.spell), first.action, first.skill))
		return {"mode":"open" if explicit_open else "confirm","ops":ops}
	if ops.all(func(o: Dictionary) -> bool: return int(o.card)<0 and int(o.target)>=0):
		if ops.size()==1 and int(first.target)==int(d.actor): return {"mode":"confirm","ops":ops}
		if not CONTRACTS.has_target(int(b.spell)): return {}
		var seats := {}
		for o in ops:
			if seats.has(int(o.target)):return {}
			seats[int(o.target)]=true
		return {"mode":"portrait","ops":ops}
	var mou: bool = first.action == "pc_native_mou_fanjian_declare" and int(b.spell) == 1104 and CONTRACTS.has_target(1104)
	var mixed: bool = mou or (first.action == "jie_fanjian_give" and int(b.spell) == 713 and CONTRACTS.has_target(713))
	# JiYu:74–96,139–145 selects a single own hand material and only then submits.
	var jiyu: bool = (int(b.spell) == 1387 and b.key == "shi_jiyu"
		and first.action == "pc_native_shi_play" and first.effective == b.key)
	if (first.action != "use" and not mixed and not jiyu) or not CONTRACTS.has_cards(int(b.spell)): return {}
	var held := {}
	for face: Dictionary in hand:held[int(face.id)]=true
	var pairs := {}
	for o in ops:
		var pair := Vector2i(int(o.card),int(o.target))
		if not held.has(pair.x):return {}
		if jiyu and (pair.y != int(d.actor) or o.has("materials")): return {}
		if mixed and (pair.y < 0 or pair.y == int(d.actor)): return {}
		if mou:
			var suit: String = o.get("declared_suit", "")
			var claims: Array = pairs.get(pair, [])
			if suit not in ["heart", "diamond", "spade", "club"] or suit in claims: return {}
			claims.append(suit)
			pairs[pair] = claims
		else:
			if pairs.has(pair):return {}
			pairs[pair]=true
	if mou and pairs.values().any(func(claims: Array) -> bool: return claims.size() != 4): return {}
	return {"mode":"card_target" if mixed else "material","ops":ops,"needs_declaration":mou}

static func forced_portraits(d: Dictionary, rail: Array) -> Dictionary:
	# Only truly homogeneous seat-only phases. A different effect/form at the same seat
	# must NEVER be silently selected; richer dialogs retain their own controls.
	if d.get("kind","")=="play" or not String(d.get("kind","")).begins_with("pc_") or d.get("kind")=="pc_rende" or d.has("private_card_action") or d.has("minigame"):return {}
	var ops:Array[Dictionary]=[]
	for o: Dictionary in d.get("options",[]):
		if o.action=="pass":continue
		if d.has("pc_portrait_action"):
			if o.action != d.pc_portrait_action: return {}
		elif o.action not in ["aim","select_target","give_to","target","choose_target"] and not String(o.action).ends_with("_target"):return {}
		if int(o.card)>=0 or int(o.target)<0 or String(o.skill).is_empty() or o.has("targets") or o.has("materials"):return {}
		if not ops.is_empty() and (o.action!=ops[0].action or o.skill!=ops[0].skill or o.effective!=ops[0].effective or o.get("nature","")!=ops[0].get("nature","")):return {}
		if ops.any(func(p: Dictionary)->bool:return p.target==o.target):return {}
		ops.append(o)
	if ops.is_empty():return {}
	# DongJiao's equip reward still requires the portrait selection when
	# its lone eligible recipient is oneself (BiDie_YeWai:154–172,227–235).
	if (ops.size()==1 and int(ops[0].target)==int(d.actor) and d.get("pc_portrait_action") != "cx_gift_draw"
			and not d.get("pc_portrait_self", false)): return {}
	for b: Dictionary in rail:
		if b.key==ops[0].skill and CONTRACTS.has_target(int(b.spell)):return {"mode":"forced_portrait","ops":ops,"binding":b}
	return {}

func arm(b: Dictionary, spec: Dictionary, d: Dictionary) -> void:
	clear()
	mode=spec.mode;key=binding_key(b);spell=int(b.spell);title=b.name
	request=int(d.request_id);revision=int(d.revision)
	if mode == "target_draft":
		edit = spec.edit
		return
	options.assign(spec.ops)
	free_basic = spec.get("free_basic", false)
	virtual_choice = spec.get("virtual_choice", "")
	needs_declaration = spec.get("needs_declaration", false)

func arm_material_edit(b: Dictionary, d: Dictionary, spec := {}) -> void:
	clear()
	mode = "material_edit"
	key = binding_key(b)
	spell = int(b.spell)
	title = String(b.name)
	request = int(d.request_id)
	revision = int(d.revision)
	edit = spec if not spec.is_empty() else d.pc_material_edit

func arm_target_draft(d: Dictionary) -> void:
	clear()
	mode = "target_draft"
	request = int(d.request_id)
	revision = int(d.revision)
	edit = d.pc_target_draft


func local_target_draft() -> bool:
	return mode == "target_draft" and not key.is_empty()


func toggle_target(id: int) -> void:
	if mode != "target_draft" or not can_target(id): return
	if id in picked_seats: picked_seats.erase(id)
	else: picked_seats.append(id)


func clear() -> void:
	mode="";key="";spell=-1;title="";request=-1;revision=-1;card=-1;seat=-1;options.clear()
	zone_peer = -1
	needs_declaration = false
	declaring = false
	virtual_choice = ""
	free_basic = false
	edit = {}
	picked.clear()
	picked_seats.clear()

func has_card(id: int) -> bool:
	if mode == "virtual_basic": return not free_basic and card < 0 and options.any(func(o: Dictionary) -> bool: return int(o.card) == id)
	if mode == "material_edit":
		var current: Array[int] = []
		if int(edit.max) > 1:
			current = picked
		return MaterialEdit.can_add(edit, current, id)
	if mode == "card_target":
		return options.any(func(o: Dictionary) -> bool: return int(o.card) == id and (seat < 0 or int(o.target) == seat))
	return mode=="material" and options.any(func(o: Dictionary)->bool:return int(o.card)==id)

func implicit_self() -> bool:
	return mode=="material" and card>=0 and options.all(func(o:Dictionary)->bool:return int(o.card)!=card or int(o.target)<=0)

func can_target(id: int) -> bool:
	if mode == "target_draft": return TargetDraft.can_pick(edit, picked_seats, id)
	if mode == "virtual_basic":
		return virtual_choice.get_slice(":", 0) == "sha" and virtual_receipts().any(func(o: Dictionary) -> bool: return int(o.target) == id)
	if mode == "material_edit":
		return MaterialEdit.allows_target(edit, picked, id)
	if mode in ["portrait","forced_portrait"]:return options.any(func(o: Dictionary)->bool:return int(o.target)==id)
	if mode == "card_target":
		return options.any(func(o: Dictionary) -> bool: return int(o.target) == id and (card < 0 or int(o.card) == card))
	return mode=="material" and card>=0 and not implicit_self() and options.any(func(o:Dictionary)->bool:return int(o.card)==card and int(o.target)==id)


func declarations() -> Array[Dictionary]:
	if not needs_declaration or not declaring or card < 0 or seat < 0: return []
	return options.filter(func(op: Dictionary) -> bool: return int(op.card) == card and int(op.target) == seat)

func selected() -> Dictionary:
	if mode == "target_draft":
		if not edit.get("weipo", false) and TargetDraft.valid(edit, picked_seats):
			return {"id": TargetDraft.option_id(picked_seats)}
		return {}
	if mode == "virtual_basic":
		for op: Dictionary in virtual_receipts():
			if op.effective != "sha" or (seat >= 0 and int(op.target) == seat): return op
		return {}
	if mode == "material_edit":
		if not MaterialEdit.can_submit(edit, picked, seat): return {}
		if edit.get("weipo", false):
			return {"id": Advisers5.weipo_pay_id(int(edit.source), picked[0])}
		return {"id": MaterialEdit.option_id(picked, seat)}
	if mode=="confirm" and options.size()==1:return options[0]
	for o in options:
		if mode in ["portrait","forced_portrait"] and seat>=0 and int(o.target)==seat:return o
		if mode == "card_target" and card >= 0 and seat >= 0 and int(o.card) == card and int(o.target) == seat: return o
		if mode=="material" and card>=0 and int(o.card)==card and (implicit_self() or (seat>=0 and int(o.target)==seat)):return o
	return {}


func virtual_choices() -> Array[String]:
	var result: Array[String] = []
	for op: Dictionary in options:
		if int(op.card) != card: continue
		var choice := virtual_key(op)
		if not result.has(choice): result.append(choice)
	return result


func virtual_receipts() -> Array[Dictionary]:
	if virtual_choice.is_empty(): return []
	return options.filter(func(op: Dictionary) -> bool: return int(op.card) == card and virtual_key(op) == virtual_choice)


static func virtual_key(op: Dictionary) -> String:
	var nature := String(op.get("nature", ""))
	return String(op.effective) + (":" + nature if not nature.is_empty() else "")


func choosing_basic() -> bool:
	return mode == "virtual_basic" and (free_basic or card >= 0) and virtual_choice.is_empty()



func toggle_material(id: int) -> void:
	if not has_card(id):
		return
	if id in picked:
		picked.erase(id)
	else:
		if int(edit.max) == 1:
			picked.clear()
		picked.append(id)
	if edit.get("targets_after_material", false) and picked.size() < int(edit.min):
		seat = -1


func material_hint(fallback: String, recipient: String) -> String:
	if spell == 291:
		var complete := MaterialEdit.point_sum(edit, picked) == 13
		if recipient.is_empty():
			return "选择1名角色交给他，并让他回复1体力" if complete else "将点数之和13的手牌交给1名角色，然后他回1体力"
		return ("将这些手牌交给%s，并让他回复1体力" if complete else "选择点数之和13的手牌交给%s，并让他回复1体力") % recipient
	if MATERIAL_HINTS.has(spell):
		return MATERIAL_HINTS[spell]
	if not edit.targets.is_empty() and recipient.is_empty():
		return fallback + "，并选择目标角色"
	return fallback
