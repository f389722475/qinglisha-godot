extends RefCounted
## Native YiZan / ZhanYiNew, IDs 11030/11031/11082. View-as payments
## use their real materials; two-card YiZan is one use, never Longhun.

const Morph := preload("res://rules/pc_native_attendant_forms.gd")
const C := preload("res://content/identity_catalog.gd")
const Gear := preload("res://rules/military_equipment.gd")
const CV := preload("res://rules/pc_card_variant_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Recon := preload("res://rules/pc_native_sp_recon_rules.gd")
const Phase := preload("res://rules/pc_native_sp_phase_rules.gd")
const FRAME := "pc_native_sp_view_as"
const ASK := "pc_native_sp_view_as_choice"
const PLAY := "pc_native_sp_view_as_play"
const YI := "sp_yizan"
const LONG := "sp_longyuan"
const ZHAN := "sp_zhanyi"
const FIRE := "_as_fire"
const THUNDER := "_as_thunder"
const BASIC := ["sha", "shan", "tao", "jiu"]


static func root(form: String) -> String:
	return form.trim_suffix(FIRE).trim_suffix(THUNDER)


static func nature(form: String) -> String:
	if root(form) not in [YI, ZHAN]:
		return ""
	if form.ends_with(FIRE):
		return "fire"
	return "thunder" if form.ends_with(THUNDER) else ""


static func _epoch(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _zan_mode(sim, actor: int) -> int:
	var p: Dictionary = sim._players[actor]
	if actor == sim._active and sim._phase == "play" and int(p.get("b77_zhan_epoch", -1)) == _epoch(sim):
		return int(p.get("b77_zhan_type", -1))
	return -1


static func _forms(sim, effect: String, base: String) -> Array[String]:
	var result: Array[String] = [base]
	if effect == "sha" and sim._pc_elemental_sha:
		result.append_array([base + FIRE, base + THUNDER])
	return result


static func _single_modes(sim, actor: int, id: int) -> Array[String]:
	var result: Array[String] = []
	var p: Dictionary = sim._players[actor]
	if id in p.hand and Recon.category(String(sim._cards[id].type)) == 0:
		if sim._has_skill(actor, YI) and p.get("b77_long", false):
			result.append(YI)
		if _zan_mode(sim, actor) == 0:
			result.append(ZHAN)
	return result


static func single_play(sim, actor: int, id: int, variants: Array) -> void:
	for base in _single_modes(sim, actor, id):
		for effect in ["sha", "tao", "jiu"]:
			for form in _forms(sim, effect, base):
				variants.append([effect, form])


static func _pairs(sim, actor: int, using_card: bool) -> Array:
	if not sim._has_skill(actor, YI) or sim._players[actor].get("b77_long", false):
		return []
	var ids: Array[int] = Ledger.he(sim, actor).filter(func(id: int) -> bool:
		return sim._native_material_allowed(actor, id, using_card) and not Phase.xue_marked(sim, actor, id))
	var out := []
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			if Recon.category(String(sim._cards[ids[i]].type)) == 0 or Recon.category(String(sim._cards[ids[j]].type)) == 0:
				out.append([ids[i], ids[j]])
	return out


static func pair(op: Dictionary) -> bool:
	return op.get("j17_hun",false) or op.get("b77_pair", false) or Morph.miao_op(op)


static func _join(op: Dictionary, ids: Array) -> void:
	op.materials = ids
	op.b77_pair = true
	op.id += ":yz:%d" % int(ids[1])


static func copy_pair(out: Dictionary, incoming: Dictionary) -> void:
	if incoming.get("j17_hun",false):
		var ids:Array=incoming.materials
		out.materials=ids.duplicate();out.j17_hun=true;out.id+=":fh:"+str(ids[1])
	elif Morph.miao_op(incoming):
		Morph.tag_miao(out, incoming.materials)
	elif pair(incoming):
		_join(out, incoming.materials)


static func _option(sim, actor: int, action: String, id: int, target: int, effect: String, form: String, ids := []) -> Dictionary:
	var row: Dictionary = sim._sha_option(action, id, target, form, actor) if effect == "sha" else sim._opt(action, id, target, effect, form)
	if not ids.is_empty():
		_join(row, ids)
	return row


static func responses(sim, actor: int, effect: String, options: Array[Dictionary], using_card: bool) -> void:
	if effect not in BASIC:
		return
	for id: int in sim._players[actor].hand:
		if _single_modes(sim, actor, id).is_empty() or not sim._native_material_allowed(actor, id, using_card):
			continue
		for base in _single_modes(sim, actor, id):
			for form in _forms(sim, effect, base):
				options.append(_option(sim, actor, "respond", id, -1, effect, form))
	for ids: Array in _pairs(sim, actor, using_card):
		for form in _forms(sim, effect, YI):
			options.append(_option(sim, actor, "respond", int(ids[0]), -1, effect, form, ids))


static func append_play(sim, actor: int, options: Array[Dictionary]) -> void:
	var p: Dictionary = sim._players[actor]
	if (sim._has_skill(actor, ZHAN) and int(p.get("b77_zhan_epoch", -1)) != _epoch(sim)
			and not sim._native_sp_discard_cards(actor, Ledger.he(sim, actor)).is_empty()):
		options.append(sim._opt(PLAY, -1, -1, ZHAN, ZHAN))
	if sim._native_no_more_uses(actor):
		return
	for ids: Array in _pairs(sim, actor, true):
		if sim._can_recover(actor) and sim._native_peach_usable(actor):
			options.append(_option(sim, actor, "use", int(ids[0]), actor, "tao", YI, ids))
		if sim._pc_wine and not sim._wine_used:
			options.append(_option(sim, actor, "use", int(ids[0]), actor, "jiu", YI, ids))
		if sim._native_sha_forbidden(actor):
			continue
		var weapon: String = "" if int(p.weapon) in ids else sim._equipment(actor, "weapon")
		var spent: bool = int(p.offensive_mount) in ids or int(p.get("combined_mount", -1)) in ids
		for peer in Ledger.seats(sim, actor, false):
			if sim._native_free_sha(actor, peer, weapon) and sim._sha_in_range(actor, peer, weapon, spent):
				for form in _forms(sim, "sha", YI):
					options.append(_option(sim, actor, "use", int(ids[0]), peer, "sha", form, ids))


static func _take(sim, actor: int, ids: Array, ordered: bool, effect: String) -> Array[Dictionary]:
	var faces: Array[Dictionary] = []
	var lion := false
	sim._native_move_begin()
	for id: int in ids:
		var face := Wu.face(sim, actor, id)
		faces.append(face)
		lion = sim._native_take_for_use(actor, id) or lion
		if ordered:
			sim._ordering.append(id)
		else:
			sim._to_discard(id, face.suit, effect != "sha")
	sim._native_move_end()
	if lion:
		sim._heal(actor, actor, "baiyin")
	return faces


static func use_pair(sim, actor: int, op: Dictionary, count_sha: bool, rescue_wine := false) -> void:
	if Morph.miao_op(op):
		Morph.use_miao(sim, actor, op, count_sha)
		return
	var ids: Array = op.materials
	var target := int(op.target)
	var effect := String(op.effective)
	var skill := String(op.skill)
	if effect == "sha":
		Gear.begin_sha(sim, actor, target, ids, skill, count_sha, op.get("targets", []), false, 0, nature(skill))
		return
	var hand: bool = ids.all(func(id: int) -> bool: return sim._players[actor].hand.has(id))
	var first_suit: bool = sim._native_first_suit_use(actor, ids, hand)
	var faces := _take(sim, actor, ids, true, effect)
	Ledger.skill(sim, actor, skill)
	sim._new_frame("card", {"source": actor, "target": target, "effect": effect, "material": int(ids[0]),
		"materials": ids, "wine_rescue": rescue_wine, "b7_no_count": first_suit, "hero_played_skill": skill})
	sim._emit("use", {"actor": actor, "target": target, "card": effect, "virtual": true,
		"materials": faces, "skill_form": skill, "native_hand": hand})


static func respond_pair(sim, actor: int, op: Dictionary, target: int, ordered: bool, effect: String) -> void:
	if Morph.miao_op(op):
		Morph.respond(sim, actor, op, target, ordered, effect)
		return
	var ids: Array = op.materials
	var hand: bool = ids.all(func(id: int) -> bool: return sim._players[actor].hand.has(id))
	var faces := _take(sim, actor, ids, ordered, effect)
	Ledger.skill(sim, actor, String(op.skill))
	var event := {"actor": actor, "target": target, "card": effect, "virtual": true,
		"materials": faces, "skill_form": op.skill, "native_hand": hand}
	if effect == "sha" and not nature(String(op.skill)).is_empty():
		event.nature = nature(String(op.skill))
	sim._emit("respond", event)


static func observe(sim, kind: String, event: Dictionary) -> void:
	var actor := int(event.get("actor", -1))
	if actor < 0:
		return
	var p: Dictionary = sim._players[actor]
	if kind == "skill" and root(String(event.get("skill", ""))) == YI:
		p.b77_yi_count = int(p.get("b77_yi_count", 0)) + 1
		return
	if _zan_mode(sim, actor) != 0 or p.get("b77_zhan_basic_seen", false):
		return
	var effect := String(event.get("card", ""))
	if (kind == "use" or (kind == "respond" and effect in ["shan", "tao"])) and Recon.category(effect) == 0:
		p.b77_zhan_basic_seen = true
		if not sim._frames.is_empty():
			var parent: Dictionary = sim._frames.back()
			if kind == "use" and parent.kind == "card" and parent.source == actor and parent.effect == effect:
				parent.b77_basic_bonus = true
			elif kind == "respond" and effect == "tao" and parent.kind == "rescue":
				parent.b77_rescue_bonus = true


static func prepare(sim, actor: int) -> bool:
	var p: Dictionary = sim._players[actor]
	if not sim._present(actor) or p.get("b77_long", false) or int(p.get("b77_yi_count", 0)) < 3 or not sim._has_skill(actor, LONG):
		return false
	p.b77_long = true
	if sim._native_succession_hero_rules():
		Ledger.skill(sim, actor, LONG)
	sim._emit("awaken", {"actor": actor, "skill": LONG})
	return true


static func project(sim, actor: int, state: Dictionary) -> void:
	var p: Dictionary = sim._players[actor]
	if p.has("b77_yi_count"):
		state.yizan_count = p.b77_yi_count
		state.yizan_level = 2 if p.get("b77_long", false) else 1
	var mode := _zan_mode(sim, actor)
	if mode >= 0:
		state.zhanyi_mode = Recon.TYPES[mode]


static func uncounterable(sim, f: Dictionary) -> bool:
	return not f.get("delay_resolution", false) and Recon.category(String(f.effect)) == 1 and _zan_mode(sim, int(f.source)) == 1


static func decorate_damage(f: Dictionary, card: Dictionary) -> void:
	if (card.get("b77_basic_bonus", false) and card.source == f.source and card.effect == f.effect
			and int(card.get("material", -1)) == int(f.get("material", -1))):
		f.amount = int(f.get("amount", 1)) + 1


static func equipment_sha(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	if f.get("b77_equip_seen", false) or _zan_mode(sim, actor) != 2 or f.sha_targets.size() != 1:
		return false
	f.b77_equip_seen = true
	var target := int(f.sha_targets[0])
	if not sim._present(target) or sim._native_sp_discard_cards(target, Ledger.he(sim, target)).is_empty():
		return false
	sim._new_frame(FRAME, {"source": actor, "target": target, "effect": ZHAN, "step": "strip_sha", "lost": []})
	return true


static func begin_play(sim, actor: int) -> void:
	sim._new_frame(FRAME, {"source": actor, "target": -1, "effect": ZHAN, "step": "arm", "lost": []})


static func _show_cards(sim, f: Dictionary, owner: int, ids: Array, action: String, hint: String, optional := false) -> bool:
	var rows: Array[Dictionary] = []
	for id: int in ids:
		var card: Dictionary = sim._cards[id]
		var op := Ledger.op(sim, f, action, id)
		op.label = "%s · %s %d" % [C.definition(card.type).name, card.suit, card.rank]
		op.direct_material = true
		rows.append(op)
	if rows.is_empty():
		return false
	Ledger.ask(sim, f, owner, rows, optional, ASK)
	sim._choice.hint = hint
	return true


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if not sim._present(actor):
		sim._frames.pop_back()
		return
	match String(f.step):
		"arm":
			if _show_cards(sim, f, actor, sim._native_sp_discard_cards(actor, Ledger.he(sim, actor)), "sp_view_pay", "战意：弃一张牌并失去1点体力", true):
				return
		"armed":
			if int(f.category) == 1:
				Recon.draw(sim, actor, 3, ZHAN)
		"strip_sha":
			var target := int(f.target)
			if f.lost.size() < 2 and sim._present(target):
				if _show_cards(sim, f, target, sim._native_sp_discard_cards(target, Ledger.he(sim, target)), "sp_view_throw", "战意：须弃置%d张牌" % (2 - f.lost.size())):
					return
			f.step = "get_strip"
			return
		"get_strip":
			if _show_cards(sim, f, actor, f.lost.filter(func(id: int) -> bool: return id in sim._discard), "sp_view_take", "战意：获得其中一张牌"):
				return
	sim._frames.pop_back()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var id := int(op.card)
	match String(op.action):
		"pass":
			sim._frames.pop_back()
		"sp_view_pay":
			var p: Dictionary = sim._players[actor]
			p.b77_zhan_epoch = _epoch(sim)
			p.b77_zhan_type = Recon.category(String(sim._cards[id].type))
			p.b77_zhan_basic_seen = false
			f.category = p.b77_zhan_type
			f.step = "armed"
			Ledger.skill(sim, actor, ZHAN)
			sim._discard_held(actor, id, ZHAN)
			CV.lose_hp(sim, actor, 1, ZHAN)
		"sp_view_throw":
			sim._discard_held(actor, id, ZHAN)
			f.lost.append(id)
		"sp_view_take":
			sim._discard.erase(id)
			sim._gain_hand(actor, id, ZHAN)
			sim._emit("skill_taken", {"actor": actor, "target": f.target, "skill": ZHAN, "shown": sim._public_card(id), "amount": 1})
			sim._frames.pop_back()
