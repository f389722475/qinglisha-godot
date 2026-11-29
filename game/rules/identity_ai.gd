extends RefCounted

const B4AI := preload("res://rules/pc_native_batch04_ai.gd")

const C := preload("res://content/identity_catalog.gd")
const E := C.Events
const A := C.Advanced
const M := preload("res://content/identity_military_deck.gd")
const Practice := preload("res://content/pc_country_practice.gd")
const Flight := preload("res://rules/pc_native_yufeng_flight.gd")
const Slice := preload("res://rules/pc_native_zhengjing_slice.gd")
const Water := preload("res://rules/pc_native_qiaosi_water.gd")
const ChongGame := preload("res://rules/pc_native_chongxu_game.gd")
const Scratch := preload("res://rules/pc_native_pingcai_scratch.gd")
const MaterialEdit := preload("res://content/pc_material_edit.gd")
const Bells10 := preload("res://rules/pc_native_star_bells.gd")
const MouXunYu := preload("res://rules/pc_native_mougong_xunyu_rules.gd")
const MouStrategy := preload("res://rules/pc_native_mougong_strategy_rules.gd")
const Dong11 := preload("res://rules/pc_native_star_dongzhuo.gd")
const Campaign := preload("res://rules/pc_native_divine_campaign_rules.gd")
const Phases5 := preload("res://rules/pc_native_jie5_phases.gd")
const TargetDraft := preload("res://content/pc_target_draft.gd")
const JiTrio := preload("res://rules/pc_native_ji_trio_rules.gd")
const SkillZone := preload("res://content/pc_skill_zone.gd")
const Round4 := preload("res://rules/pc_native_batch04_round_campaign.gd")
const Ordinance5 := preload("res://rules/pc_native_zhi_ordinances.gd")
const SPCharge := preload("res://rules/pc_native_sp_chargeback_rules.gd")
const Advisers5 := preload("res://rules/pc_native_zhi_counsel.gd")
const MouBonds := preload("res://rules/pc_native_mougong_commitment_rules.gd")
const MouGan := preload("res://rules/pc_native_mougong_ganning_rules.gd")
const Shi := preload("res://rules/pc_native_shi_rules.gd")
const Divine := preload("res://rules/pc_native_divine_rules.gd")
const DivineCourt := preload("res://rules/pc_native_divine_court_rules.gd")
## Picks only offered options using the same seat projection given to a human.

static func pick(view: Dictionary) -> Dictionary:
	var decision: Dictionary = view.get("decision", {})
	if decision.is_empty():
		return {}
	var miao: Dictionary = decision.get("pc_miaolue", {})
	if not String(miao.get("draw", "")).is_empty():
		# All names are visible choices, not information about the pile.
		return {"id": miao.draw}
	if decision.get("kind","")=="pc_duel30_select":
		return decision.options[0] if not decision.get("options",[]).is_empty() else {}
	var mini: Dictionary = decision.get("minigame", {})
	match mini.get("type", ""):
		"yufeng":
			return {"id": Flight.ai_command()}
		"zhengjing":
			return {"id": Slice.ai_command(int(mini.seed), mini.books.size())}
		"qiaosi":
			return {"id": Water.ai_command()}
		"chongxu":
			return {"id": ChongGame.ai_command()}
		"pingcai":
			return {"id": Scratch.ai_command()}
	var hand: Dictionary = {}
	for c: Dictionary in view.hand:
		hand[int(c.id)] = c
	for c: Dictionary in view.get("cargo", []):
		hand[int(c.id)] = c
	for c: Dictionary in decision.get("materials", []):
		hand[int(c.id)] = c
	for group: Dictionary in view.get("borrowed_hand", []):
		for c: Dictionary in group.cards:
			hand[int(c.id)] = c
	var seat := int(view.viewer)
	var own: Dictionary = view.players[seat]
	if (decision.kind == Bells10.ASK and decision.get("effect") == Bells10.JIN
			and decision.has("pc_material_edit")):
		var spec: Dictionary = decision.pc_material_edit
		var legal: Array[int] = []
		legal.assign(spec.cards)
		legal.sort_custom(func(a: int, b: int) -> bool:
			var left := _keep(hand.get(a, {}).get("type", ""), own)
			var right := _keep(hand.get(b, {}).get("type", ""), own)
			return a < b if left == right else left < right)
		var fill: Array[int] = []
		for id: int in legal:
			if MaterialEdit.can_add(spec, fill, id):
				fill.append(id)
		if MaterialEdit.can_submit(spec, fill, -1):
			return {"id":MaterialEdit.option_id(fill, -1)}
	if (decision.kind == "pc_native_mougong_armor_choice" and decision.get("stage") == "ku_gift"
			and decision.has("pc_material_edit") and int(own.hp) >= 2 and int(own.get("shield", 0)) < 4):
		var spec: Dictionary = decision.pc_material_edit
		var gift := -1
		var value := 1000
		for id: int in spec.cards:
			var face: Dictionary = hand.get(id, {})
			if face.is_empty():
				for slot: String in M.SLOTS:
					var equipment: Dictionary = own.get(slot, {})
					if int(equipment.get("id", -1)) == id:
						face = equipment
						break
			var kind := String(face.get("type", ""))
			if kind.is_empty() or (kind in ["tao", "jiu"] and int(own.hp) <= 2):
				continue
			var reserve := _keep(kind, own)
			if reserve < value:
				value = reserve
				gift = id
		var peer := -1
		for target: int in spec.targets:
			if peer < 0 or _hostility(view, own, target) < _hostility(view, own, peer):
				peer = target
		var payment: Array[int] = [gift]
		if MaterialEdit.can_submit(spec, payment, peer):
			return {"id":MaterialEdit.option_id(payment, peer)}
	var xiayuan: bool = (decision.kind == "pc_native_mougong_armor_choice" and decision.get("stage") == "xia_pay"
		and _hostility(view, own, int(decision.get("target", -1))) < 0)
	var zhiyan: bool = decision.kind == Phases5.ASK and decision.get("effect") == Phases5.ZHI
	if decision.has("pc_material_edit") and (
			xiayuan or zhiyan or decision.get("stage") == "fen_hands"
			or (decision.kind == "pc_native_star5_dong_choice" and decision.get("stage") == "joint")):
		var spec: Dictionary = decision.pc_material_edit
		var legal: Array[int] = []
		legal.assign(spec.cards)
		legal.sort_custom(func(a: int, b: int) -> bool:
			var left := _keep(hand.get(a, {}).get("type", ""), own)
			var right := _keep(hand.get(b, {}).get("type", ""), own)
			return a < b if left == right else left < right)
		var target := -1
		for peer: int in spec.targets:
			var direction := -1 if zhiyan else 1
			if target < 0 or direction * _hostility(view, own, peer) > direction * _hostility(view, own, target):
				target = peer
		var batch: Array[int] = legal.slice(0, int(spec.min))
		if MaterialEdit.can_submit(spec, batch, target):
			return {"id": MaterialEdit.option_id(batch, target)}
	if (decision.kind == "pc_native_star5_bell_choice" and decision.get("stage") == "shoot_spear"
			and decision.has("pc_material_edit")):
		var spec: Dictionary = decision.pc_material_edit
		var legal: Array[int] = []
		legal.assign(spec.cards)
		legal.sort_custom(func(a: int, b: int) -> bool:
			var left := _keep(hand.get(a, {}).get("type", ""), own)
			var right := _keep(hand.get(b, {}).get("type", ""), own)
			return a < b if left == right else left < right)
		for first: int in legal:
			for second: int in legal:
				var pair: Array[int] = [first, second]
				if MaterialEdit.can_submit(spec, pair, -1):
					return {"id": MaterialEdit.option_id(pair, -1)}
	if decision.get("pc_wuyi_fix", false):
		var spec: Dictionary = decision.pc_material_edit
		var ids: Array[int] = []
		ids.assign(spec.cards)
		# Keep the same low-keep preference as the older one-at-a-time window.
		ids.sort_custom(func(a: int, b: int) -> bool:
			var left := _keep(hand.get(a, {}).get("type", ""), own)
			var right := _keep(hand.get(b, {}).get("type", ""), own)
			return a < b if left == right else left < right)
		return {"id": MaterialEdit.option_id(ids.slice(0, int(spec.min)), -1)}
	for c: Dictionary in own.get("general_piles", {}).get("mou_hu", {}).get("faces", []):
		hand[int(c.id)] = c
	for slot: String in (M.SLOTS + [C.Relics.MOUNT] if own.has(C.Relics.MOUNT) else M.SLOTS):
		if not own.get(slot, {}).is_empty():
			hand[int(own[slot].id)] = own[slot]
	if decision.get("stage") == Dong11.X_DISCARD and decision.get("effect") == Dong11.XIONG \
			and decision.has("pc_material_edit"):
		var spec: Dictionary = decision.pc_material_edit
		var costs: Array[int] = []
		costs.assign(spec.cards)
		if MaterialEdit.can_submit(spec,costs,-1):
			return {"id":MaterialEdit.option_id(costs,-1)}
	if decision.get("stage") == "ming_gift" and decision.get("effect") == MouStrategy.MING \
			and decision.has("pc_material_edit"):
		var spec: Dictionary = decision.pc_material_edit
		var best_id := -1
		var value := 1000
		for id: int in spec.cards:
			var reserve := _keep(String(hand.get(id, {}).get("type", "")), own)
			if reserve < value:
				value = reserve
				best_id = id
		var peer := -1
		for t: int in spec.targets:
			if peer < 0 or _hostility(view, own, t) < _hostility(view, own, peer):
				peer = t
		var gift: Array[int] = [best_id]
		if MaterialEdit.can_submit(spec,gift,peer):
			return {"id":MaterialEdit.option_id(gift,peer)}
	var zhan_fire := Campaign.zhan_second(decision)
	if (Campaign.zhan_first(decision) or zhan_fire) and decision.has("pc_target_draft"):
		var spec: Dictionary = decision.pc_target_draft
		var peers: Array[int] = []
		for t: int in spec.seats:
			if zhan_fire or (t != seat and _hostility(view, own, t) >= 0):
				peers.append(t)
		peers.sort_custom(func(a: int, b: int) -> bool:
			var left := _hostility(view, own, a)
			var right := _hostility(view, own, b)
			return a < b if left == right else left > right)
		var chosen: Array[int] = peers.slice(0,int(spec.max))
		if TargetDraft.valid(spec,chosen):
			return {"id":TargetDraft.option_id(chosen),"target":chosen[0]}
		if spec.get("can_cancel",false):
			return {"id":TargetDraft.CANCEL}
	if decision.kind == MouXunYu.ASK and decision.get("effect") == MouXunYu.QU:
		if decision.has("pc_target_draft"):
			var draft_spec: Dictionary = decision.pc_target_draft
			var peers: Array[int] = []
			peers.assign(draft_spec.seats)
			peers.sort_custom(func(a: int, b: int) -> bool:
				var left := _hostility(view, own, a)
				var right := _hostility(view, own, b)
				return a < b if left == right else left > right)
			var pair: Array[int] = peers.slice(0,2)
			if TargetDraft.valid(draft_spec, pair):
				return {"id":TargetDraft.option_id(pair)}
		elif decision.has("pc_material_edit"):
			var spec: Dictionary = decision.pc_material_edit
			var best_id := -1
			var value := 1000
			for id: int in spec.cards:
				var reserve := _keep(String(hand.get(id, {}).get("type", "")), own)
				if reserve < value:
					value = reserve
					best_id = id
			var payment: Array[int] = [best_id]
			if MaterialEdit.can_submit(spec,payment,-1):
				return {"id":MaterialEdit.option_id(payment,-1)}
	if decision.get("pc_zhenwei_seal", false):
		var costs: Array[int] = []
		costs.assign(decision.get("pc_material_edit", {}).get("cards", []))
		costs.sort_custom(func(a: int, b: int) -> bool:
			var left := _keep(hand.get(a, {}).get("type", ""), own)
			var right := _keep(hand.get(b, {}).get("type", ""), own)
			return a < b if left == right else left < right)
		var picked: Array[int] = []
		var suits := {}
		# Standalone AI never receives the other side's sealed cards. Buy a
		# small, diverse bid only with low-keep cards; don't discard for an ally's attack.
		var is_defender := seat == int(decision.get("target", -1))
		var source := int(decision.get("source", -1))
		if not is_defender or source < 0 or _hostility(view, own, source) >= 0:
			for id: int in costs:
				if picked.size() == 2: break
				if not hand.has(id): continue
				var face: Dictionary = hand[id]
				if _keep(String(face.type), own) > (20 if is_defender else 24): break
				var suit := String(face.get("suit", ""))
				if not suits.has(suit):
					picked.append(id)
					suits[suit] = true
		if not picked.is_empty():
			return {"id": MaterialEdit.option_id(picked, -1)}
		for row: Dictionary in decision.options:
			if row.action == "pass": return row
	if decision.has("pc_zhenwei_effects"):
		var plan: Dictionary = decision.pc_zhenwei_effects
		var target := int(decision.get("target", -1))
		var hostile := _hostility(view, own, target) if target >= 0 else 0
		var scored: Array[Dictionary] = []
		for row: Dictionary in plan.effects:
			var key := int(row.key)
			var score := 21 + hostile * 10 if key == 1 else 24
			if score > 18: scored.append({"key": key, "score": score})
		scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.score > b.score if a.score != b.score else a.key < b.key)
		var picked: Array[int] = []
		for row: Dictionary in scored:
			if picked.size() < int(plan.max): picked.append(int(row.key))
		if not picked.is_empty():
			return {"id": MouBonds.zhenwei_effect_id(picked)}
		for row: Dictionary in decision.options:
			if row.action == "pass": return row
	if decision.get("pc_heyuan_edit", false):
		return _heyuan_pick(view, own, hand, decision)
	if decision.has("pc_tanfeng_branches"):
		var mask := 0
		for rival: Dictionary in view.players:
			if not rival.alive or int(rival.id) == seat or _hostility(view, own, int(rival.id)) <= 0: continue
			if int(rival.hand_count) > int(own.hand_count) + 1:
				mask |= 1 # Prefer leaving enough cards to keep the draw phase.
			if int(rival.hp) > int(own.hp) + 1 or int(rival.hp) == 1:
				mask |= 2 # Keep play phase unless the target could be defeated.
		for row: Dictionary in decision.options:
			if (mask == 0 and row.action == "pass") or int(row.get("mask", -1)) == mask: return row
	if decision.has("pc_tanfeng_strip"):
		return _tanfeng_strip_pick(view, own, decision.pc_tanfeng_strip)
	if decision.has("pc_powei_branches"):
		return _powei_pick(view, own, hand, decision)
	if MouGan.is_qixi_strip(decision):
		var zone: Dictionary = decision.get("pc_skill_zone", {})
		if int(zone.get("spell", -1)) == MouGan.QI_SPELL:
			# Retain the older AI preference: visible cards before anonymous
			# ones, and prioritize harmful judgments when helping an ally.
			var equip: Array = zone.equip.values()
			var judge: Array = zone.judge
			var choices: Array = (judge + equip if _hostility(view, own, int(decision.target)) < 0 else equip + judge) + zone.hand
			var tokens := PackedStringArray()
			for row: Dictionary in choices.slice(0, int(zone.group.min)):
				tokens.append(String(row.id))
			return {"id": SkillZone.group_id(tokens)}
	var equip_group: Dictionary = decision.get("pc_skill_zone", {})
	if equip_group.get("spell") == 1346 and equip_group.has("group") and not equip_group.equip.is_empty():
		# Standard military DengFeng allows 1–2. The room's timeout/AI
		# declines the optional second slot; it uses the same group receipt.
		return {"id": SkillZone.group_id(PackedStringArray([equip_group.equip.values().front().id]))}
	var best: Dictionary = {}
	var high := -999999
	var abandoned: Array = decision.get("recently_canceled_openers", [])
	for op: Dictionary in decision.options:
		if op.id in abandoned:
			continue
		var score := _score(view, decision, own, hand, op)
		# Qixi's old second-stage choice preferred hostile targets. With
		# one cast receipt, keep that tie-break without reprioritizing skills.
		var qixi_tie: bool = (score == high and op.action == MouGan.PLAY and op.skill == MouGan.QI
			and best.get("action") == MouGan.PLAY and best.get("skill") == MouGan.QI
			and int(op.target) >= 0 and int(best.get("target", -1)) >= 0
			and _hostility(view, own, int(op.target)) > _hostility(view, own, int(best.target)))
		if score > high or qixi_tie:
			high = score
			best = op
	if best.get("action") == SPCharge.HUAN_EDIT:
		var wines: Dictionary = decision.get("pc_material_play", {}).get(SPCharge.HUAN, {})
		if not wines.is_empty():
			var ids: Array[int] = []
			ids.assign(wines.cards)
			return {"id": MaterialEdit.option_id(ids, -1)}
	if best.get("action") == Divine.PLAY and best.get("skill") == Divine.YE and decision.has("pc_yeyan_cast"):
		# Old scoring selected one point each, favoring hostiles. Keep that
		# policy, but send the complete damage draft with one receipt.
		var fire: Dictionary = decision.pc_yeyan_cast
		var hostile_targets: Array[int] = []
		for target: int in fire.targets:
			if target != seat and _hostility(view, own, target) > 1:
				hostile_targets.append(target)
		hostile_targets.sort_custom(func(a: int, b: int) -> bool:
			var left := _hostility(view, own, a)
			var right := _hostility(view, own, b)
			return a < b if left == right else left > right)
		if not hostile_targets.is_empty():
			var damage := {}
			for target: int in hostile_targets.slice(0, int(fire.max_damage)):
				damage[target] = 1
			var free: Array[int] = []
			return {"id": Divine.yeyan_id(damage, free)}
	if best.get("action") == Advisers5.PLAY and best.get("skill") == Advisers5.WEI:
		var binding := String(best.get("ui_key", ""))
		if not binding.is_empty():
			var cost: Dictionary = decision.get("pc_material_play", {}).get(binding, {})
			if not cost.is_empty():
				var ids: Array[int] = []
				ids.assign(cost.cards)
				ids.sort_custom(func(a: int, b: int) -> bool:
					var left := _keep(hand.get(a, {}).get("type", ""), own)
					var right := _keep(hand.get(b, {}).get("type", ""), own)
					return a < b if left == right else left < right)
				return {"id": Advisers5.weipo_pay_id(int(cost.source), ids[0])}
		var declaration: Dictionary = decision.get("pc_target_play", {}).get(Advisers5.WEI, {})
		if not declaration.is_empty() and not declaration.names.is_empty():
			var face: Dictionary = declaration.names[0]
			return {"id": Advisers5.weipo_declare_id(seat, int(face.spell), int(face.sub_type))}
	if best.get("action") == Advisers5.PLAY and best.get("skill") == Advisers5.JIAN:
		var plan: Dictionary = decision.get("pc_target_play", {}).get(Advisers5.JIAN, {})
		if not plan.is_empty():
			var peers: Array[int] = []
			for peer: int in plan.seats:
				if peer != seat: peers.append(peer)
			peers.sort_custom(func(a: int, b: int) -> bool:
				return _hostility(view, own, a) < _hostility(view, own, b))
			var pair: Array[int] = [seat, peers[0]]
			if TargetDraft.valid(plan, pair):return {"id": TargetDraft.option_id(pair)}
	if best.get("action") == MouBonds.PLAY and best.get("skill") == MouBonds.ZW:
		var targets: Dictionary = decision.get("pc_target_play", {}).get(MouBonds.ZW, {})
		var rival: Array[int] = [int(best.target)]
		if TargetDraft.valid(targets, rival):
			return {"id": TargetDraft.option_id(rival), "target": rival[0]}
	var sun: Dictionary = decision.get("pc_sun_shao", {})
	if not sun.is_empty() and not best.is_empty():
		match String(sun.stage):
			"dingyi":
				var allies: Array[int] = []
				for t: int in sun.targets:
					if t == seat or _hostility(view, own, t) < 0: allies.append(t)
				if allies.is_empty(): allies.append(int(sun.targets[0]))
				return {"id": Ordinance5.dingyi_id(int(best.effective), allies)}
			"zuici":
				if best.action != "pass" and not sun.names.is_empty():
					return {"id": Ordinance5.zuici_id(int(best.target), String(sun.names[0].id))}
			"fubi":
				if best.action != "pass":
					var branches: Dictionary = sun.branches.get(int(best.target), {})
					var id := String(branches.get("double", ""))
					if id.is_empty(): id = String(branches.get("grant", ""))
					if not id.is_empty(): return {"id": id}
	var draft: Dictionary = decision.get("pc_target_draft", {})
	if decision.get("effect") == Shi.TAN and decision.get("stage") == "tan_fire_peer" and not draft.is_empty():
		var chosen: Array[int] = [int(best.target)]
		return {"id": TargetDraft.option_id(chosen), "target": chosen[0]}
	if draft.get("tiantao", false) and not best.is_empty():
		var chosen: Array[int] = []
		for peer: int in draft.seats:
			if _hostility(view, own, peer) > 0 and chosen.size() < int(draft.max):
				chosen.append(peer)
		if chosen.is_empty():
			chosen.append(int(best.target))
		return {"id": TargetDraft.option_id(chosen), "target": chosen[0]}
	if best.get("action") == "strip" and decision.has("pc_qingdao"):
		return _qingdao_pick(view, own, decision.pc_qingdao.targets)
	var kai: Dictionary = decision.get("pc_kaigong", {})
	if kai.get("stage") == "self" and best.get("action") == "sp_ji_kai_pick":
		var selected: Array[int] = [int(best.card)]
		return {"id": JiTrio.kaigong_self_id(selected)}
	if decision.get("kind") == Round4.ASK and decision.get("effect") == Round4.BI:
		if draft.get("zhengpi", false):
			if best.get("action") == "pass":
				return {"id": TargetDraft.CANCEL}
			var peers: Array[int] = [int(best.target)]
			return {"id": TargetDraft.option_id(peers), "target": peers[0]}
		var zone: Dictionary = decision.get("pc_skill_zone", {})
		if zone.get("spell") == 1627:
			var items := PackedStringArray()
			for entry: Dictionary in zone.equip.values(): items.append(entry.id)
			for entry: Dictionary in zone.judge: items.append(entry.id)
			for entry: Dictionary in zone.hand: items.append(entry.id)
			return {"id": SkillZone.group_id(items.slice(0, int(zone.group.min)))}
		if decision.has("pc_material_edit"):
			var spec: Dictionary = decision.pc_material_edit
			var cards: Array[int] = []
			cards.assign(spec.cards)
			cards.sort_custom(func(a: int, b: int) -> bool:
				var left := _keep(hand.get(a, {}).get("type", ""), own)
				var right := _keep(hand.get(b, {}).get("type", ""), own)
				return a < b if left == right else left < right)
			return {"id": MaterialEdit.option_id(cards.slice(0, int(spec.min)), -1)}
	return best


static func _heyuan_pick(view: Dictionary, own: Dictionary, hand: Dictionary, decision: Dictionary) -> Dictionary:
	var spec: Dictionary = decision.pc_material_edit
	var costs: Array[int] = []
	costs.assign(spec.cards)
	costs.sort_custom(func(a: int, b: int) -> bool:
		var left := _keep(String(hand.get(a, {}).get("type", "")), own)
		var right := _keep(String(hand.get(b, {}).get("type", "")), own)
		return a < b if left == right else left < right)
	var picked := costs.slice(0, int(spec.min))
	var damage: bool = decision.get("last_effect") == "damage"
	var target := -1
	var value := 0
	for seat: int in spec.targets:
		var direction := _hostility(view, own, seat) * (1 if damage else -1)
		var score := 18 + direction * 12 - int(spec.min) * 6
		if score > value:
			value = score
			target = seat
	if MaterialEdit.can_submit(spec, picked, target):
		return {"id": MaterialEdit.option_id(picked, target), "target": target}
	for option: Dictionary in decision.options:
		if option.action == "pass":
			return option
	return {}


static func _powei_pick(view: Dictionary, own: Dictionary, hand: Dictionary, decision: Dictionary) -> Dictionary:
	var take := {}
	var decline := {}
	for option: Dictionary in decision.options:
		if option.action == "powei_take": take = option
		elif option.action == "pass": decline = option
	var cost := -1
	var keep := 0
	for card: int in decision.pc_powei_branches.damage_cards:
		if not hand.has(card): continue
		var rank := _keep(String(hand[card].type), own)
		if cost < 0 or rank < keep or (rank == keep and card < cost):
			cost = card
			keep = rank
	var score := 10 + _hostility(view, own, int(decision.target)) * 8
	if cost >= 0 and score >= (1 if take.is_empty() else 16):
		return {"id": DivineCourt.powei_damage_id(cost)}
	return decline if take.is_empty() else take


static func _tanfeng_strip_pick(view: Dictionary, own: Dictionary, plan: Dictionary) -> Dictionary:
	var best := {}
	var high := -999999
	for row: Dictionary in plan.targets:
		var target := int(row.seat)
		var hidden := int(row.hand_count)
		var maximum := int(plan.max)
		var picks: Array[int] = []
		for card: Dictionary in row.cards:
			# Don't take a small equipment-loss benefit ahead of a useful enemy hand.
			if card.get("slot", "") == "armor" and card.face.type == "baiyin" and hidden > 0: continue
			picks.append(int(card.id))
			if picks.size() >= maximum: break
		var anonymous := mini(hidden, maximum - picks.size())
		# Discard one less rather than sacrificing draw when close to the boundary.
		if hidden - anonymous <= int(own.hand_count) and hidden > int(own.hand_count) + 1:
			anonymous = maxi(1, hidden - int(own.hand_count) - 1)
		if picks.is_empty() and anonymous == 0: continue
		var score := _hostility(view, own, target) * 20 + 4 * (picks.size() + anonymous)
		if hidden - anonymous <= int(own.hand_count): score -= 8
		if target == int(own.id): score -= 30
		if score > high:
			high = score
			best = {"id": Shi.tan_strip_id(target, anonymous, picks), "target": target}
	return best


static func _qingdao_pick(view: Dictionary, own: Dictionary, targets: Array) -> Dictionary:
	var best := {}
	var high := -999999
	for entry: Dictionary in targets:
		var peer := int(entry.seat)
		var zone: Dictionary = entry.get("zone", {})
		var score := _hostility(view, own, peer) if peer != int(own.id) else -20
		var id: String
		if entry.has("own"):
			id = entry.own.front().id
		elif not zone.equip.is_empty():
			id = zone.equip.values().front().id
		elif not zone.hand.is_empty():
			id = zone.hand.front().id
		elif not zone.judge.is_empty():
			id = zone.judge.front().id
		if not id.is_empty() and score > high:
			high = score
			best = {"id": id, "target": peer}
	return best


static func _score(view: Dictionary, d: Dictionary, own: Dictionary, cards: Dictionary, op: Dictionary) -> int:
	var actor := int(own.id)
	var target := int(op.target)
	var id := int(op.card)
	var held: Dictionary = cards.get(id, {})
	var keep := _keep(held.get("type", ""), own)
	if view.get("mode_id","")=="pc_supreme_1v1":
		match String(op.action):
			"duel30_mouzhu_play","duel30_accept":return 48
			"duel30_as_sha":return 27
			"duel30_as_juedou":return 25
			"duel30_give":return 15-keep
			"duel30_strip":return 30 if int(own.hp)<=1 else 8
			"duel30_damage":return 14

	if view.has("native_hero_batch"):
		var native_score: Variant = _native_hero_score(view, d, own, op, keep, held)
		if native_score != null:
			return int(native_score)
	var ruleset: String = view.get("country_ruleset", "")
	if ruleset == Practice.QUN_RULESET:
		var qun_score: Variant = _qun_score(view, d, own, op, held, keep)
		if qun_score != null:
			return int(qun_score)
	if Practice.has_wu(ruleset):
		var wu_score: Variant = _wu_score(view, d, own, cards, op, keep)
		if wu_score != null:
			return int(wu_score)
	if Practice.has_shu(ruleset):
		var shu_score: Variant = _shu_score(view, d, own, cards, op, keep)
		if shu_score != null:
			return int(shu_score)
	if Practice.has_wei_completion(ruleset):
		var new_score: Variant = _wei_completion_score(view, d, own, cards, op, keep)
		if new_score != null:
			return int(new_score)
	if Practice.has_wei(ruleset):
		var wei_score: Variant = _wei_score(view, d, own, cards, op, keep)
		if wei_score != null:
			return int(wei_score)
	if ruleset == Practice.RULESET or Practice.has_wei(ruleset):
		var practice_score: Variant = _practice_score(view, d, own, cards, op, keep)
		if practice_score != null:
			return int(practice_score)
	if view.get("mode_id") == C.Guozhan.ID:
		var country_score: Variant = _country_score(view, d, own, op, keep)
		if country_score != null:
			return int(country_score)
	if view.get("variant_ruleset") in A.RULESETS:
		var advanced: Variant = _advanced_score(view, d, own, op, cards, keep)
		if advanced != null:
			return int(advanced)
	if view.get("variant_ruleset") in E.RULESETS:
		var activity: Variant = _event_score(view, d, own, op)
		if activity != null:
			return int(activity)
	if view.has("variant_ruleset"):
		var variant_score: Variant = _variant_score(view, d, own, op, keep)
		if variant_score != null:
			return int(variant_score)
	if view.get("variant_ruleset") == C.Lantern.RULESET:
		if d.kind == "rl_answer":
			# AI has only the same three choices as a human; never read the key.
			return 5 if op.get("answer", 0) == 1 + ((actor + int(d.question.id)) % 3) else 0
		if d.kind == "play" and op.action == "use" and op.effective == C.Lantern.RIDDLE:
			return 12
	match d.kind:
		"sp_choose_mark":
			return 10 if op.action == "sp_unexpected" else 0
		"sp_respond":
			return 40 - keep if op.action == "respond" else -1
		"sp_beauty_give", "sp_give_back", "sp_balance_discard":
			return 30 - keep
		"sp_take":
			return 10 if op.action == "hidden" else 20
		"sp_blessing":
			return 20 if op.action == "sp_heal" else 0
		"sp_balance_give":
			return 0 if op.action == "pass" else 10 - _hostility(view, own, target)
		"yj_draw_poison":
			return 0 if op.action == "pass" else 10 + _hostility(view, own, int(op.target))
		"yj_bloom_pay":
			return 40 if op.action == "yj_done" else 20 - keep
		"yj_cure":
			return 25 if op.action == "discard" else 0
		"yj_take":
			return 0 if op.action == "yj_done" else (14 if op.action == "hidden" else 22)
		"yj_return":
			return 50 - keep
		"yj_extort":
			return 10 if op.action == "yj_give" else 0
		"yj_stab_pay", "yj_sword":
			return (15 - keep) if op.action == "discard" and held.get("type", "") != "du" else -1
		"pack_end":
			return 100 if op.action == "invoke" else 0
		"opening_hand":
			return 100 if op.action == "pass" else 0
		"play":
			if op.action == "end":
				return 0
			if op.skill == C.Yongjian.GIFT:
				if view.players[target].get("defensive_mount", {}).get("type") == "zhanxiang":
					return -10
				return 23 + _hostility(view, own, target) if op.effective in ["zheji", "nvzhuang", "yinfengyi"] else -12
			if op.action == "store":
				return 19 - keep / 3
			if op.action == "spear":
				if _num_type(cards, "sha") > 0:
					return -10
				for other: Dictionary in view.players:
					if other.alive and other.id != actor and _hostility(view, own, int(other.id)) > 0:
						return 21
				return -10
			if op.action == "recast":
				# Bound the AI's recast heuristic, not the player's rule.
				# A depleted and reshuffled deck can return the same card.
				var recast_already: bool = view.events.any(func(e: Dictionary) -> bool:
					return e.turn == view.turn and e.get("reason") == "recast" and e.actor == actor)
				return 6 if not recast_already and int(view.deck_count) + int(view.discard_count) > 0 else -1
			var score := 0
			match op.effective:
				"tao": score = 115 - int(own.hp) * 8
				"jiu":
					# Keep self-rescue wine unless a hostile Sha is already offered.
					for reply: Dictionary in d.options:
						if (reply.effective == "sha" and int(reply.card) != id
								and _hostility(view, own, int(reply.target)) >= 2):
							return 112
					return -6
				"wuzhong": score = 104
				"kaihua": score = 17
				"guaguliaodu": score = 90 if target == actor else -_hostility(view, own, target) * 9
				"tuixinzhifu", "chenghuodajie": score = 17 + _hostility(view, own, target) * 6
				"zheji", "nvzhuang", "yinfengyi": score = -10
				"mantianguohai", "tiaojiyanmei", "putiantongqing": score = 19
				"binglinchengxiax", "xiaolicangdao", "meirenji", "qizhengxiangsheng": score = 20 + _hostility(view, own, target) * 8
				"wugu": score = 68 if _living(view) > 2 else 46
				"lebu": score = 18 + _hostility(view, own, target) * 7 + mini(6, int(view.players[target].hand_count)) * 2
				"bingliang": score = 12 + _hostility(view, own, target) * 6
				"shunshou":
					var other: Dictionary = view.players[target]
					score = 32 + _hostility(view, own, target) * 5
					if _hostility(view, own, target) < 0 and other.get("judgment", []).any(
							func(row: Dictionary) -> bool: return row.card.type in ["lebu", "bingliang"]):
						score = 45
				"jiedao":
					var victim := int(op.collateral_victim)
					if victim == actor:
						return -15
					var foe := _hostility(view, own, victim)
					var holder := _hostility(view, own, target)
					score = 12 + foe * 5 + holder * 2
				"huogong":
					if target == actor:
						return -20
					# Evaluate only one's own suits, not the other seat's hand.
					var suits := {}
					for card: Dictionary in view.hand:
						if int(card.id) != id:
							suits[card.suit] = true
					score = -11 + 6 * suits.size() + _hostility(view, own, target) * 3
				"tiesuo":
					score = -2
					for linked_seat: int in op.targets:
						var threat := _hostility(view, own, linked_seat)
						score += -threat if view.players[linked_seat].linked else (
							threat if _num_type(cards, "huogong") > 0 else 0)
				"shandian":
					# A source-less gamble; prefer it only with HP to spare
					# and some protection, before ending an idle turn.
					score = 3 if int(own.hp) >= 4 and _num_type(cards, "wuxie") > 0 else -8
				"taoyuan":
					score = -12
					for target_row: Dictionary in view.players:
						if target_row.alive and target_row.hp < target_row.max_hp:
							score += 88 - 5 * int(own.hp) if int(target_row.id) == actor else (
								-_hostility(view, own, int(target_row.id)) * 4)
				"bagua": score = 79 if own.armor.is_empty() else -5
				"zhuge":
					score = 67 if own.weapon.is_empty() else -5
					if own.weapon.get("type") == "qinggang":
						score = 42 if _num_type(cards, "sha") >= 2 else -5
				"qinggang": score = 63 if own.weapon.is_empty() else -5
				"nanman", "wanjian":
					score = 15
					for affected: Dictionary in view.players:
						if affected.alive and int(affected.id) != actor:
							score += _hostility(view, own, int(affected.id)) * 3
				"sha", "juedou", "guohe":
					var other: Dictionary = view.players[target]
					var enemy := _hostility(view, own, target)
					score = 20 + enemy * 6
					if op.effective == "sha":
						score += 13 - int(other.hp) * 2
						if other.hand_count == 0:
							score += 6
						if not other.armor.is_empty() and own.weapon.get("type") != "qinggang":
							score -= 8
						if op.has("nature") and other.get("linked", false):
							# A direct hit may affect other linked seats. Use
							# public visibility (including one's own seat).
							for peer: Dictionary in view.players:
								if peer.alive and peer.id != target and peer.linked:
									score += _hostility(view, own, int(peer.id))
					elif op.effective == "juedou":
						score += 13 + mini(4, _num_type(cards, "sha")) * 3 - int(other.hand_count) * 2
					else:
						score += 11 if not other.armor.is_empty() or not other.weapon.is_empty() else -7
						if not other.get("judgment", []).is_empty() and enemy < 0:
							score = 43
				_:
					var slot: String = C.definition(op.effective).get("kind", "")
					if slot in M.SLOTS or slot == C.Relics.MOUNT:
						score = 63 if own[slot].is_empty() else -5
			if not op.skill.is_empty():
				score -= 4 + keep / 5
				if op.effective == "guohe" and held.get("type") == "sha":
					score -= 9
				if id == int(own.weapon.get("id", -1)) or id == int(own.armor.get("id", -1)):
					score -= 27
			return score
		"discard":
			return -keep
		"harvest_pick":
			for slot: Dictionary in view.harvest.slots:
				if int(slot.card.id) == id:
					return _keep(slot.card.type, own)
		"dodge":
			if op.action == "armor":
				return 110
			return 100 - keep if op.action == "respond" else 0
		"duel", "aoe_sha":
			if op.action == "spear":
				return 28
			return 100 - keep if op.action == "respond" else 0
		"guicai":
			if op.action != "replace":
				return 0
			var helped := _judgment_helps(d.effect, held)
			if helped == _judgment_helps(d.effect, d.shown):
				return -1
			return 32 - keep / 4 if helped == (_hostility(view, own, int(d.target)) < 0) else -1
		"liuli":
			if op.action != "redirect":
				return 0
			var foe := _hostility(view, own, target)
			return 25 + foe * 3 - keep / 3 if foe > 0 else -10
		"fankui_offer":
			return 10 if op.action == "invoke" and _hostility(view, own, target) > 0 else 0
		"fankui_pick":
			return 20 if op.action == "hidden" else 35
		"fan_change":
			if op.action == "pass":
				return 0
			var defender: Dictionary = view.players[int(d.target)]
			return 30 if defender.armor.get("type") == "tengjia" else (
				5 if defender.get("linked", false) and not own.get("linked", false) else -1)
		"swords_offer":
			return 20 if op.action == "invoke" else 0
		"swords_choice":
			return 63 - keep if op.action == "discard" else 12
		"axe_pay":
			return 41 - keep / 3 if op.action == "discard" else 0
		"blade_retry":
			return (24 + _hostility(view, own, int(d.target)) * 4 - keep / 6) if op.action == "use_sha" else 0
		"ice_offer":
			if op.action == "pass":
				return 0
			var defender: Dictionary = view.players[int(d.target)]
			return 15 if int(defender.hp) > 1 and (defender.hand_count >= 2 or not defender.weapon.is_empty()) else -2
		"ice_pick":
			return 24 if op.action == "hidden" else (20 if op.effective == "baiyin" else 36)
		"bow_mount":
			return 15 if op.action == "remove_defensive_mount" else (8 if op.action == "remove_offensive_mount" else 0)
		"spear_pay":
			return 130 - keep if op.action == "select" else 0
		"spear_target":
			return maxi(1, _hostility(view, own, target) + 4) if op.action == "aim" else 0
		"ox_transfer":
			return 0 if op.action == "pass" else -1
		"collateral_sha":
			if op.action == "spear":
				var victim := int(d.collateral_victim)
				return 10 if _hostility(view, own, victim) >= 2 else -5
			if op.action != "use_sha":
				return 0
			var foe := _hostility(view, own, target)
			# Unlike Nanman / Duel, accepting means attacking a real seat.
			# Save the weapon unless the requested target is an ally.
			return (33 + 6 * foe - keep / 4) if foe >= 0 else -10
		"fire_show":
			# Prefer a suit less common among defensive cards. No access to
			# the caster's hand. Keep same-suit choices deterministic.
			return int({"club": 14, "spade": 12, "heart": 9, "diamond": 5}.get(held.suit, 0)) - keep / 20
		"fire_pay":
			if op.action != "discard" or int(d.target) == actor:
				return 0
			var foe := _hostility(view, own, int(d.target))
			var lethal: bool = int(view.players[int(d.target)].hp) == 1
			return 22 + foe * 6 + (18 if lethal else 0) - keep
		"rescue":
			if op.action != "respond":
				return 0
			var patient := int(d.target)
			if patient == actor:
				return 121 if op.effective == "jiu" else 120
			if patient == int(view.lord):
				if own.role == "zhong" or (own.role == "nei" and _living(view) > 2):
					return 110
			return -1
		"counter":
			if op.action != "respond":
				return 0
			var protected := int(d.target)
			var should_apply := false
			if d.effect == "shandian":
				should_apply = protected != actor and _hostility(view, own, protected) > 0
			elif d.effect == "jiedao":
				var victim := int(d.collateral_victim)
				should_apply = victim != actor and protected != actor and _hostility(view, own, victim) > 0
			elif d.effect == "huogong":
				should_apply = protected != actor and _hostility(view, own, protected) > 0
			elif d.effect == "tiesuo":
				var ally := _hostility(view, own, protected) < 0
				should_apply = bool(view.players[protected].linked) == ally
			elif d.effect in ["wuzhong", "wugu", "taoyuan"]:
				should_apply = protected == actor or _hostility(view, own, protected) < 0
			else:
				should_apply = protected != actor and _hostility(view, own, protected) >= 3
			return 10 if should_apply == bool(d.negated) else -5
		"dismantle":
			if op.action == "remove_judgment":
				if d.effect == "shunshou" and op.effective in ["bingliang", "lebu"]:
					return 49 if _hostility(view, own, target) < 0 else 32
				return 42 if _hostility(view, own, target) < 0 else -20
			if op.action == "remove_armor":
				return 31
			if op.action == "remove_weapon":
				return 35 if op.effective == "zhuge" else 28
			return 20
		"jianxiong", "jizhi":
			return 10 if op.action == "invoke" else 0
	return 0



static func _qun_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, card: Dictionary, keep: int) -> Variant:
	var action := String(op.action)
	var kind := String(d.kind)
	var target := int(op.target)
	var hostility := _hostility(view, own, target) if target >= 0 else 0
	var hp := int(own.hp)
	if kind == "play":
		match action:
			"qun_chuli": return 24 if int(own.hand_count) > 1 else 7
			"qun_luanji": return 24 if view.hand.size() >= 3 else 5
			"qun_luanwu": return 17 if view.players.filter(func(p: Dictionary) -> bool:
				return p.alive and p.id != own.id and _hostility(view, own, int(p.id)) > 0).size() >= 2 else -4
			"qun_xiongyi": return 49
			"qun_huoshui": return 21
			"qun_qingcheng": return 33 if view.players.any(func(p: Dictionary) -> bool:
				return p.alive and int(p.gz_revealed) == 3 and _hostility(view, own, int(p.id)) > 0) else -5
	if not kind.begins_with("qun_"):
		return null
	if action == "qun_commit":
		return 100
	if action == "pass":
		return 0
	if action == "select" and int(op.card) in d.get("selected_ids", []):
		return -300
	match kind:
		"qun_chuli_targets":
			return 45 + hostility * 9 if not d.get("selected_targets", []).has(target) else -300
		"qun_lirang_pay":
			return 40 if int(op.card) >= 0 else -1
		"qun_lirang_peer":
			return 26 - hostility * 15
		"qun_shuangren_first", "qun_shuangren_second":
			return int(card.get("rank", 1)) * 6 - keep
		"qun_shuangren_peer":
			return 13 + hostility * 7 if view.hand.any(func(c: Dictionary) -> bool: return int(c.rank) >= 9) else -1
		"qun_shuangren_sha", "qun_leiji", "qun_sijian", "qun_qingcheng_peer", "qun_qingcheng_next":
			return (41 if hostility > 0 else -10) + absi(hostility) - (int(view.players[target].hp) if target >= 0 else 0)
		"qun_qingcheng_pay", "qun_chuli_self", "qun_luanji_pay", "qun_luanwu_spear", "qun_limit_pay", "qun_beige_discard":
			return 100 - keep
		"qun_luanwu_aim":
			return 20 + hostility * 5
		"qun_luanwu_use":
			if action == "qun_lose_hp":
				return 2 if hp > 1 else -25
			return 33 + hostility * 8 - keep
		"qun_suishi_death":
			return (37 if hp > 1 and view.hand.size() >= 3 else 2) if action == "qun_lose_hp" else 20
		"qun_guidao":
			var is_ally := _hostility(view, own, int(d.target)) < 0 or int(d.target) == int(own.id)
			var is_source_ally := _hostility(view, own, int(d.get("source", -1))) < 0
			if d.effect == "qun_leiji":
				return 24 if (card.get("suit") == "spade") != is_ally and card.get("suit") != d.shown.get("suit") else -1
			if d.effect in ["bagua", "lebu"]:
				var good: bool = C.is_red(card.get("suit", "")) if d.effect == "bagua" else card.get("suit") == "heart"
				var was_good: bool = C.is_red(d.shown.get("suit", "")) if d.effect == "bagua" else d.shown.get("suit") == "heart"
				return 21 - keep if good == is_ally and good != was_good else -2
			if d.effect == "qun_beige":
				return 22 - keep if (is_ally and card.get("suit") == "heart") or (not is_source_ally and card.get("suit") == "spade") else -2
			return -1
		"qun_beige":
			return 32 - keep if _hostility(view, own, int(d.target)) <= 0 else -10
		"qun_mingshi", "qun_weimu", "qun_wansha", "qun_suishi_draw", "qun_luanji_draw", "qun_jianchu":
			return 40 if action == "invoke" else -1
		"qun_kuangfu":
			return 40 if action == "qun_take" else 20
		"qun_jianchu_pick":
			return 29 if action.begins_with("remove_") and action != "remove_judgment" else 8
		"qun_chuli_pick", "qun_sijian_pick", "qun_kuangfu_pick":
			return 25 if action.begins_with("remove_") else 22
		"qun_qingcheng_slot", "qun_duanchang":
			return 13 if action == "qun_main" else 12
	return 1


static func _wu_score(view: Dictionary, d: Dictionary, own: Dictionary, cards: Dictionary, op: Dictionary, keep: int) -> Variant:
	var action: String = op.action
	var kind: String = d.kind
	var peer := int(op.target)
	var target: Dictionary = view.players[peer] if peer >= 0 else {}
	var hostility := _hostility(view, own, peer)
	var hp := int(own.hp)
	match kind:
		"play":
			match action:
				"wu_fanjian": return 25 if cards.size() > 1 else 1
				"wu_jieyin": return 40 if hp < int(own.max_hp) else 8
				"wu_tianyi":
					return 50 if view.hand.any(func(card: Dictionary) -> bool: return int(card.rank) >= 11) else -3
				"wu_dimeng": return 12 if view.hand.size() >= 2 else -2
				"wu_zhijian": return 35
				"wu_dushi_fire": return 31
		"wu_hongyan":
			return 20 if action == "invoke" and d.effect in ["shandian", "lebu", "bagua"] else 0
		"wu_xiaoji", "wu_buqu", "wu_qianxun", "wu_yingzi", "wu_keji", "wu_haoshi", "wu_guzheng_gain":
			return 17 if action == "invoke" else 0
		"wu_fenji":
			return 20 if action == "invoke" and _hostility(view, own, int(d.target)) < 0 and hp >= 2 else 0
		"wu_fanjian_pay", "wu_zhijian_pay":
			return 98 - keep if action == "select" else -1
		"wu_fanjian_peer", "wu_tianyi_peer", "wu_duanbing", "wu_fenxun", "wu_tianxiang_peer":
			return 30 + hostility * 5 - int(target.get("hp", 0)) if action == "wu_target" else 0
		"wu_fanjian_effect":
			var matching := cards.values().filter(func(c: Dictionary) -> bool:
				return String(c.suit) == d.suit or (d.suit == "heart" and c.suit == "spade" and own.get("gz_skills", []).any(
					func(s: Dictionary) -> bool: return s.key == "hongyan" and s.revealed)))
			return 15 if (action == "wu_fanjian_show" and (matching.size() < 2 or hp <= 1)) or action == "wu_fanjian_lose" else 0
		"wu_tianyi_first", "wu_tianyi_second":
			var rank := int(cards.get(int(op.card), {}).get("rank", 1))
			return 30 + rank * 7 - keep if action == "wei_pindian_lock" else -1
		"wu_jieyin_peer", "wu_haoshi_peer", "wu_zhijian_peer":
			return 50 - hostility * 7 - int(target.get("hp", 0)) if action == "wu_target" else 0
		"wu_yinghun_peer":
			return 20 + absi(hostility) * 5 if action == "wu_target" else 0
		"wu_yinghun_branch":
			return 15 if (action == "wu_yinghun_draw") == (_hostility(view, own, int(d.target)) <= 0) else 1
		"wu_jieyin_pay", "wu_dimeng_pay", "wu_yinghun_pay", "wu_haoshi_give":
			if action == "wu_commit":
				return 200
			return 101 - keep if action == "select" and int(op.card) not in d.selected_ids else -5
		"wu_dimeng_first":
			return 30 - hostility * 3 - int(target.get("hand_count", 0)) if action == "wu_target" else 0
		"wu_dimeng_second":
			return 20 + hostility * 3 + int(target.get("hand_count", 0)) if action == "wu_target" else -1
		"wu_mouduan_first", "wu_mouduan_second":
			return 15 - hostility if action == "wu_target" else 0
		"wu_mouduan_board":
			if action == "wei_move_field":
				var owner := _hostility(view, own, int(op.from))
				return 7 + (hostility - owner if op.zone == "judgment" else owner - hostility) * 2
			return 0
		"wu_tianxiang_pay":
			return (90 if hp <= 2 else 55) - keep if action == "select" else 0
		"wu_tianxiang_effect":
			return 20 if action == "wu_tian_lose" else 5
		"wu_dushi":
			return 20 + hostility * 4 + int(op.effective == "sha") if action == "wu_basic" else 0
		"wu_guzheng_return":
			return 110 - _keep(op.face.type, own) if action == "wu_public" else 0
	return null


static func _shu_score(view: Dictionary, d: Dictionary, own: Dictionary, cards: Dictionary, op: Dictionary, keep: int) -> Variant:
	var action: String = op.action
	var target := int(op.target)
	var skill: String = op.skill
	var hostile := _hostility(view, own, target)
	var hp := int(own.hp)
	match String(d.kind):
		"play":
			if action == "shu_rende":
				if view.hand.size() > 2 and view.players.any(func(p: Dictionary) -> bool:
					return p.alive and p.id != own.id and _hostility(view, own, int(p.id)) < 0):
					return 12
				return -5
			if action == "shu_fangquan":
				if view.hand.size() > 1 and view.players.any(func(p: Dictionary) -> bool:
					return p.alive and p.id != own.id and int(p.hand_count) > view.hand.size() + 2 and _hostility(view, own, int(p.id)) < 0):
					return 10
				return -1
		"shu_strike":
			return 20 if action == "invoke" and hostile >= 0 else 0
		"shu_tieqi_slot":
			return 10 if int(op.slot) == 1 else 5
		"shu_tieqi_pay":
			return (92 if hp <= 1 else 56) - keep if action == "discard" else 0
		"shu_xiangle_pay":
			return (65 if _hostility(view, own, int(d.target)) > 0 else 12) - keep if action == "discard" else 0
		"shu_longdan_hurt":
			return hostile * 12 - int(view.players[target].hp) if action == "shu_target" else 0
		"shu_longdan_heal":
			return -hostile * 12 - int(view.players[target].hp) if action == "shu_target" else 0
		"shu_niepan", "shu_kongcheng", "shu_xiangle_reveal", "shu_nanman", "shu_guanxing":
			return 10 if action == "invoke" else 0
		"shu_stash":
			return 10 if action == "invoke" and hp <= 2 else (0 if action == "pass" else -5)
		"shu_zaiqi":
			return 8 if action == "invoke" and int(own.max_hp) - hp > 1 else (0 if action == "pass" else -1)
		"shu_shenzhi":
			return 15 if action == "invoke" and hp < int(own.max_hp) and hp <= view.hand.size() and view.hand.size() <= 3 else (0 if action == "pass" else -1)
		"shu_stargaze":
			if action == "shu_star_top" and int(d.shu_top) < 2:
				return 40 + _keep(op.face.type, own)
			return 10 if action == "shu_star_done" else -1
		"shu_rende_peer", "shu_fangquan_peer":
			return -hostile * 10 + (int(view.players[target].hand_count) if d.kind == "shu_fangquan_peer" else -int(view.players[target].hand_count)) if action == "shu_target" else 0
		"shu_rende_gift", "shu_limit":
			if action == "shu_commit":
				return 110 if d.kind == "shu_limit" or d.selected_ids.size() >= 2 else 65
			if action == "select" and int(op.card) not in d.selected_ids:
				return 100 - keep
			return 0 if action == "pass" else -5
		"shu_rende_basic":
			if action == "pass":
				return 0
			if op.effective == "tao":
				return 200
			if op.effective == "sha":
				return maxf(0, hostile * 10) + (2 if op.get("nature") == "fire" else 0)
			return 3 if cards.values().any(func(c: Dictionary) -> bool: return c.type == "sha") else -1
		"shu_fangquan_pay":
			return 98 - keep if action == "discard" else 0
		"shu_shushen":
			return 25 - int(view.players[target].hand_count) if action == "shu_target" else 0
		"shu_lieren_first", "shu_lieren_second":
			if action == "wei_pindian_lock":
				var face: Dictionary = cards.get(int(op.card), {})
				return int(face.get("rank", 1)) * 9 - keep - (35 if d.kind == "shu_lieren_first" else 0)
			return 0
		"shu_lieren_take":
			return 35 if action.begins_with("remove_") else 30
	return null


static func _country_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int) -> Variant:
	var target := int(op.target)
	if view.get("country_ruleset") == C.Buchen.RULESET:
		match d.kind:
			"wh_branch":
				var pays := int(view.players[target].hand_count)
				var hostile := _hostility(view, own, target) > 0
				return int((op.action == "wh_let_discard") == (hostile and (own.role != "qun" or pays > 2)))
			"wh_self_discard":
				return 40 - keep
			"wh_source_discard":
				return _keep(op.shown.type, view.players[target]) if _hostility(view, own, target) > 0 else -_keep(op.shown.type, own)
			"play":
				if op.effective == C.Buchen.WENHE:
					return 35 if own.role == "qun" else 18
	if view.get("country_ruleset") in [C.Factions.RULESET, C.Buchen.RULESET]:
		var faction: Variant = _faction_score(view, d, own, op, keep)
		if faction != null:
			return faction
	if view.get("country_ruleset") in [C.Relics.RULESET, C.Factions.RULESET, C.Buchen.RULESET]:
		var relic: Variant = _relic_score(view, d, own, op, keep)
		if relic != null:
			return relic
	if view.get("country_ruleset") in [C.Shibei.RULESET, C.Relics.RULESET, C.Factions.RULESET, C.Buchen.RULESET]:
		var expanded: Variant = _shibei_score(view, d, own, op, keep)
		if expanded != null:
			return expanded
	match d.kind:
		"gz_reveal":
			return 25 if op.action == "gz_both" else (12 if op.action != "pass" else 0)
		"gz_inspect":
			return 20 if op.action == "gz_look_hand" else 10
		"gz_read":
			return 10
		"gz_discard":
			return -keep
		"gz_sanjian":
			if op.action == "pass":
				return 0
			var foe := _hostility(view, own, target)
			return 8 + foe * 4 - keep / 3 if foe > 0 else -10
		"rescue":
			var patient := int(d.target)
			if op.action == "respond" and (patient == int(own.id) or _hostility(view, own, patient) < 0):
				return 121 if op.effective == "jiu" else 120
			return 0 if op.action == "pass" else -1
		"counter":
			if op.action == "pass":
				return 0
			var defended := int(d.target)
			var ally := defended == int(own.id) or _hostility(view, own, defended) < 0
			var other := _hostility(view, own, defended) >= 3
			var helpful: bool = d.effect in ["wuzhong", "wugu", "taoyuan", "gz_yiyi", "gz_yuanjiao", "gz_guguoanbang", "gz_kefuzhongyuan"]
			if d.effect == "gz_yuanjiao":
				defended = int(d.source) # The three-card beneficiary matters most.
				ally = defended == int(own.id) or _hostility(view, own, defended) < 0
				other = _hostility(view, own, defended) >= 3
			var useful := (other if helpful else ally) != bool(d.negated)
			if not ally and not other:
				return -2
			return (22 if op.action == "gz_counter_camp" else 20) if useful else -6
		"play":
			if op.action == "use":
				match op.effective:
					"gz_yiyi": return 27
					"gz_yuanjiao": return 45
					"gz_zhibi": return 11 if int(view.players[target].gz_revealed) != 3 else 5
	return null


static func _wei_score(view: Dictionary, d: Dictionary, own: Dictionary, cards: Dictionary, op: Dictionary, keep: int) -> Variant:
	var target := int(op.target)
	var hostility := _hostility(view, own, target)
	var action: String = op.action
	match String(d.kind):
		"wei_tuxi":
			if action == "wei_commit":
				return 3
			return 7 + hostility if target >= 0 else 0
		"wei_luoyi":
			if action == "pass":
				return 0
			var held_type: String = cards.get(int(op.card), {}).get("type", "")
			var attacks := _num_type(cards, "sha") + _num_type(cards, "juedou")
			if held_type in ["sha", "juedou"]:
				attacks -= 1
			return 16 - keep if attacks > 0 else -1
		"wei_shensu":
			if action == "pass":
				return 0
			if d.skip_phase == "judge":
				return -4 + 9 * int(not own.judgment.is_empty()) + hostility
			return 4 + hostility - 7 * _num_type(cards, "sha")
		"wei_qiangxi_cost":
			if action == "pass":
				return -100
			return 14 - keep if int(op.card) >= 0 else -3
		"wei_qiangxi_target":
			return 10 + hostility if target >= 0 else -100
		"wei_jushou":
			return 10 if action == "invoke" and int(d.amount) in [2, 3] else (1 if action == "invoke" and int(d.amount) > 0 and own.hand_count < 2 else -int(action == "invoke"))
		"wei_jushou_pay":
			return (20 if action == "wei_equip" else 0) - keep
		"wei_xiaoguo":
			var against := _hostility(view, own, int(d.target))
			return 52 + 4 * against - keep if int(op.card) >= 0 and against >= 0 else (0 if action == "pass" else -1)
		"wei_xiaoguo_reply":
			return 60 - keep if int(op.card) >= 0 else -8
		"wei_ganglie":
			return 12 + _hostility(view, own, int(d.target)) if action == "invoke" and int(d.target) != int(own.id) else (0 if action == "pass" else -20)
		"wei_ganglie_reply":
			return 10 if action == "wei_discard_two" else -8
		"wei_ganglie_pay":
			return -keep
		"wei_tiandu", "wei_yiji":
			return 15 if action == "invoke" else 0
		"wei_yiji_give":
			return 10 if target == int(own.id) else (15 if hostility < 0 and int(view.players[target].hand_count) < 2 else -8)
	if action == "wei_start_qiangxi":
		return 10 if int(own.hp) > 2 else -10
	return null


# Rank comparison and transfers use only the current seat projection.
static func _wei_completion_score(view: Dictionary, d: Dictionary, own: Dictionary, cards: Dictionary, op: Dictionary, keep: int) -> Variant:
	var action: String = op.action
	var target := int(op.target)
	var hostile := _hostility(view, own, target)
	var rank := int(cards.get(int(op.card), {}).get("rank", 0))
	match d.kind:
		"wei_qiao_pay":
			if action == "pass":
				return 0
			match d.skip_phase:
				"judge":
					return 52 - keep if not own.judgment.is_empty() else -10
				"draw":
					var enemies: Array = view.players.filter(func(p: Dictionary) -> bool:
						return p.alive and p.hand_count > 0 and _hostility(view, own, int(p.id)) > 1)
					return 28 - keep if enemies.size() >= 2 and own.hand_count > 2 else -10
				"play":
					var score := -10
					for p: Dictionary in view.players:
						score = maxi(score, _qiao_pair_score(view, own, int(p.id), -1))
					return score - keep - 8 * _num_type(cards, "sha")
				"discard":
					return 19 * (int(own.hand_count) - int(own.hand_limit) - 1) - keep
		"wei_qiao_hands":
			if action == "wei_qiao_commit":
				return 5
			return 9 + hostile if target >= 0 and target not in d.selected_targets else -10
		"wei_qiao_first":
			return _qiao_pair_score(view, own, target, -1) if target >= 0 else 0
		"wei_qiao_second":
			return _qiao_pair_score(view, own, int(d.target), target) if target >= 0 else 0
		"wei_qiao_board":
			return _qiao_gain(view, own, int(op.from), target, op.zone, op.effective) if action == "wei_move_field" else 0
		"wei_quhu_peer":
			return 25 + hostile - int(view.players[target].hand_count) if target >= 0 else 0
		"wei_pindian_first", "wei_pindian_second":
			return rank * 9 - keep + 7 if action == "wei_pindian_lock" else 0
		"wei_quhu_hit":
			return 5 * hostile - int(view.players[target].hp)
		"wei_jieming":
			var draws: int = d.draw_counts.get(target, 0)
			return draws * (11 - 2 * hostile) if action != "pass" and hostile <= 1 else 0
		"wei_fangzhu":
			if target < 0:
				return 0
			var flipped: bool = view.players[target].wei_turned
			var value := hostile * (7 - 2 * int(d.amount))
			return -value if flipped else value
		"wei_xingshang":
			return 30 if action == "invoke" else 0
	if action == "wei_start_quhu":
		var best := 0
		var payable := false
		for c: Dictionary in view.hand:
			best = maxi(best, int(c.rank))
			payable = payable or int(c.rank) * 9 - _keep(c.type, own) + 7 > 0
		# Do not start a request the same heuristic would immediately
		# cancel; otherwise low last cards can repeat play → compare → pass.
		return 35 + 3 * (best - 10) if payable and (best >= 10 or int(own.hp) >= 2) else -30
	return null


static func _qiao_pair_score(view: Dictionary, own: Dictionary, seat: int, bound: int) -> int:
	var first: Dictionary = view.players[seat]
	if not first.alive:
		return -10
	var score := -10
	for second: Dictionary in view.players:
		if not second.alive or second.id == seat or (bound >= 0 and second.id != bound):
			continue
		for pair: Array in [[first, second], [second, first]]:
			var a: Dictionary = pair[0]
			var b: Dictionary = pair[1]
			for slot: String in M.SLOTS:
				if not a[slot].is_empty() and b[slot].is_empty():
					score = maxi(score, _qiao_gain(view, own, int(a.id), int(b.id), slot, a[slot].type))
			for pending: Dictionary in a.judgment:
				if not b.judgment.any(func(x: Dictionary) -> bool: return x.card.type == pending.card.type):
					score = maxi(score, _qiao_gain(view, own, int(a.id), int(b.id), "judgment", pending.card.type))
	return score


static func _qiao_gain(view: Dictionary, own: Dictionary, source: int, target: int, zone: String, effect: String) -> int:
	var swing := _hostility(view, own, source) - _hostility(view, own, target)
	if zone == "judgment":
		return -swing * (3 if effect == "shandian" else 7)
	return swing * (8 if zone in ["weapon", "armor"] else 3)


static func _practice_score(view: Dictionary, d: Dictionary, own: Dictionary, cards: Dictionary, op: Dictionary, keep: int) -> Variant:
	var action: String = op.action
	match String(d.kind):
		"pcgz_luoshen", "pcgz_shuangxiong", "pcgz_biyue", "pcgz_wushuang":
			return 30 if action == "invoke" else 0
		"pcgz_damage_order":
			return 15 if action == "pcgz_first_jianxiong" else (12 if action != "pass" else 0)
		"pcgz_kuanggu":
			return 26 if action == "pcgz_kuanggu_heal" else (20 if action != "pass" else 0)
		"pcgz_zhiheng_cards":
			if action == "pass":
				return 0
			if action == "pcgz_balance_commit":
				return 28
			if d.selected_ids.has(int(op.card)):
				return -100
			return 60 - mini(56, keep) if d.selected_ids.is_empty() else 26 - keep
		"pcgz_lijian_pay":
			return 48 - mini(46, keep) if action != "pass" else 0
		"pcgz_lijian_first", "pcgz_lijian_second":
			return 35 + 3 * _hostility(view, own, int(op.target)) if action != "pass" else 0
		"pcgz_vanguard_target":
			return 20 if action != "pass" else 0
		"pcgz_inspect", "pcgz_read":
			return 20
		"discard":
			if action == "pcgz_fish_keep": return 40
		"rescue":
			if action == "pcgz_bond_peach":
				return 122 if d.target == own.id or _hostility(view, own, int(d.target)) < 0 else -1
		"play":
			match action:
				"pcgz_prelight": return 5
				"pcgz_zhiheng":
					return 8 if cards.values().any(func(card: Dictionary) -> bool:
						return _keep(card.type, own) <= 22) else -1
				"pcgz_lijian": return 25
				"pcgz_kurou": return 33 - keep if int(own.hp) >= 3 else -10
				"pcgz_fish_draw": return 17 if int(own.hand_count) < int(own.hp) + 2 else -5
				"pcgz_bond_draw": return 10 if int(own.hp) > 1 and int(own.hand_count) < 3 else -5
				"pcgz_bond_peach": return 46
				"pcgz_vanguard_begin": return 36 - 6 * int(own.hand_count)
	return null


static func _faction_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int) -> Variant:
	match d.kind:
		"gf_hao_reply":
			if op.action == "pass":
				return 0
			var hostile := _hostility(view, own, int(d.target))
			if hostile < 0:
				return -5
			var axe := 12 if own.role == "wei" else 3
			return axe + hostile * 2 if op.action == "gf_hao_sha" else 10
		"gf_hao_pay":
			return 50 - keep
		"gf_hao_card":
			return 15 if op.action == "hidden" else 20
		"gf_ke_reply":
			if op.action == "gf_ke_draw":
				return 12 + int(d.bonus) * 4
			return _hostility(view, own, int(op.target)) * 3 + 4 * int(d.bonus)
		"gf_gu_pay":
			return 100 if op.action == "gf_gu_commit" else 70 - keep
		"gf_gu_assign":
			return 0 if op.action == "pass" else 15
		"play":
			if op.action == "use":
				match op.effective:
					"gz_guguoanbang": return 55
					"gz_haolingtianxia": return 18 + 3 * _hostility(view, own, int(op.target))
					"gz_kefuzhongyuan":
						var result := 6
						for mate: int in op.targets:
							result -= _hostility(view, own, mate) * 2
						return result
	return null


static func _relic_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int) -> Variant:
	match d.kind:
		"gz_ox_end":
			return 15 if op.action == "gz_ox_take" else (10 if op.action == "gz_ox_store" else 0)
		"gz_feilong_hit":
			if op.action == "pass":
				return 0
			return -5 if _hostility(view, own, int(op.target)) < 0 else (20 if op.action == "gz_fei_hand" else 25)
		"gz_pearl_pay":
			if op.action == "gz_pearl_exchange":
				return 1
			return 27 - keep if op.action == "gz_pearl_select" else 0
		"discard":
			if op.action == "gz_fish_keep":
				return 1
		"play":
			if op.action == "gz_fish_draw":
				return 6 if view.hand.size() < 4 else -1
			if op.action == "gz_pearl_begin":
				for c: Dictionary in view.hand:
					if _keep(c.type, own) < 26:
						return 6
				return -1
	return null


static func _shibei_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int) -> Variant:
	match d.kind:
		"sb_feast":
			return 35 if op.action == "sb_heal" and own.hp <= 2 else 15 if op.action == "sb_draw" else 5
		"sb_chiling":
			return 30 if op.action in ["sb_show_main", "sb_show_vice"] else 5 - keep if op.action == "sb_gear_discard" else -15
		"sb_flood":
			return 35 if (op.action == "sb_strip" and own.hp <= 1) or (
				op.action == "sb_lightning_damage" and own.hp > 1) else 12
		"sb_mirror":
			return 30 if op.action == "sb_protect" else 0
		"sb_xie_pay":
			return 40 - keep if op.action == "sb_extra_pay" else 0
		"sb_lianheng":
			if op.action == "sb_send":
				return 40
			return 10 - keep if op.action == "sb_select_marked" else 0
		"sb_seal":
			return 10 + _hostility(view, own, int(op.target))
		"play":
			if op.action == "sb_lianheng_begin":
				return -12
			if op.action == "use":
				match op.effective:
					"gz_huoshao", "gz_luli":
						var value := -1
						for seat: int in op.targets:
							value += _hostility(view, own, seat) * (3 if op.effective == "gz_huoshao" else 1)
						return value
					"gz_shuiyan":
						return 12 + 4 * _hostility(view, own, int(op.target))
					"gz_feast":
						return 12 + 3 * op.targets.size()
					"gz_diaohu":
						return 4
					"gz_chiling":
						return 13
					"gz_xietianzi":
						return 2 if view.hand.size() >= 2 else -5
	return null


static func _variant_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int) -> Variant:
	var actor := int(own.id)
	var target := int(op.target)
	match d.kind:
		"cv_fangtian":
			var reward := 0
			for seat: int in op.get("targets", []):
				reward += _hostility(view, own, seat)
			return reward
		"cv_clash":
			return 90 - keep if op.action == "respond" else -1
		"cv_crown":
			return 10 + _hostility(view, own, target) if op.action == "strike" else 0
		"cv_armor":
			return 20 if op.action == "invoke" and d.effect != "tao" else -1 if op.action == "invoke" else 0
		"cv_halberd_hit":
			return 15 if op.action == "draw" else (0 if op.action == "pass" else 10 + _hostility(view, own, int(d.target)))
		"rescue":
			if view.mode_id == C.Variants.HULAO_MODE:
				return 10 if op.action == "respond" and C.Variants.same_camp(actor, int(d.target)) else 0 if op.action == "pass" else -10
		"play":
			if op.action in ["use", "equip"]:
				match op.effective:
					"pc_chuanguoyuxi":
						return 36 if actor == int(view.lord) else (9 if int(own.hp) >= 3 else -5)
					"pc_qingnangshu", "pc_shufazijinguan":
						return 36 if own.treasure.is_empty() else 11
					"pc_wushuangfangtianji":
						return 36 if own.weapon.is_empty() else 20
					"pc_linglongshimandai":
						return 37 if own.armor.is_empty() else 15
					"pc_shenjuchitu":
						return 32 if own.offensive_mount.is_empty() else 12
					"pc_jinshangtianhua":
						return 26 - _hostility(view, own, target) * 4
					"pc_luojingxiashi", "pc_zhenqianjiaofeng":
						return 8 + _hostility(view, own, target) * 4
	return null


static func _advanced_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, cards: Dictionary, keep: int) -> Variant:
	match d.kind:
		"ae_foundry":
			if op.action == "pass":
				return 0
			var target := int(op.target)
			return (60 if target == int(own.id) else -_hostility(view, own, target)) + int(op.effective == A.JINJI)
		"ae_boost":
			return 9 + (_hostility(view, own, int(op.target)) * 3) + int(op.amount) if op.action == "invoke" else 0
		"ae_banner":
			if op.action == "pass":
				return 0
			return 60 - keep + (20 if int(own.hp) <= 2 else 0)
		"ae_abolish":
			var victim: Dictionary = view.players[int(op.target)]
			var held: Dictionary = victim.get(String(op.slot), {})
			return 50 + _keep(held.get("type", ""), victim) if not held.is_empty() else 1 + int(op.slot == "weapon")
	if op.skill == A.XUAN and d.kind in ["aoe_sha", "duel", "collateral_sha"]:
		var payment := 0
		for material: int in op.materials:
			payment += _keep(cards[material].type, own)
		return 120 - payment
	return null


static func _event_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary) -> Variant:
	var seat := int(own.id)
	var target := int(op.target)
	match d.kind:
		"ec_piliche":
			return 20 if op.action == "strip" and _hostility(view, own, target) > 0 else 0
		"counter":
			if d.effect in E.ALLY_TRICKS + ["ec_snow", "ec_wuku", "ec_lianji"]:
				var want := _hostility(view, own, int(d.target)) <= 0
				return 12 if op.action == "respond" and want == bool(d.negated) else 0
		"rescue":
			if op.effective in E.FOOD:
				return 90
			if view.mode_id == E.YUANSHOU_MODE:
				return 10 if op.action == "respond" and E.allied(seat, int(d.target)) else (0 if op.action == "pass" else -10)
		"play":
			if op.action == "recast" and op.effective == "ec_lianji":
				return 17
			if op.action != "use":
				return null
			if op.effective in E.PICK_TRICKS:
				var score := 3
				for t: int in op.targets:
					if view.players[t].armor.get("type") != "ys_tengjia":
						score += 3 * _hostility(view, own, t)
				return score
			if op.effective in E.ENEMY_TRICKS:
				return 54
			match op.effective:
				"ys_liangcao":
					return 87
				"ys_shengyan":
					var score := -4
					for p: Dictionary in view.players:
						if E.allied(seat, int(p.id)) and p.alive and p.hp < p.max_hp:
							score += 35
					return score
				"ys_jiguan":
					return 77 if own.weapon.is_empty() else 35
				"ec_baozhu":
					return 13 + _hostility(view, own, target) * 6 + 10 * int(view.players[target].get("event_resources", {}).get("bao", 0))
				"ec_chizong", "ec_qingguo":
					return 57 if own.hp < own.max_hp else 3
				"ec_snow":
					return 17
				"ec_wuku":
					return 57
				"ec_lianji":
					return 18 # Spend ordinary action options first.
	return null


static func _judgment_helps(effect: String, face: Dictionary) -> bool:
	var suit := String(face.suit)
	match effect:
		"bagua": return C.is_red(suit)
		"pc_linglongshimandai": return suit == "heart"
		"ec_xiantian_bagua": return suit != "spade"
		"shandian": return suit != "spade" or not (int(face.rank) in range(2, 10))
		"pcgz_luoshen": return not C.is_red(suit)
		"pcgz_shuangxiong": return true
		_: return suit == C.DELAYED.get(effect, {}).get("safe_suit", "")


static func _num_type(cards: Dictionary, name: String) -> int:
	var count := 0
	for card: Dictionary in cards.values():
		if card.type == name:
			count += 1
	return count


static func _living(view: Dictionary) -> int:
	var count := 0
	for player: Dictionary in view.players:
		if player.alive:
			count += 1
	return count


static func _native_hero_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int, held: Dictionary) -> Variant:
	var skill: String = d.effect
	var action: String = op.action
	var target: int = op.target
	# Only the owner's projected options/hand, never the target's hidden role or cards.
	if action=="pc_native_yj5_household_play":return 62
	if d.kind=="pc_native_yj5_household_choice":
		match action:
			"b5_cai_heal":return 85 if own.hp<=1 else 0
			"b5_cai_limit":return 1 if own.hand_count<2 else -10
			"b5_h_price","b5_shou_pay":return 74-keep
			"b5_h_peer":return 70+(_hostility(view,own,target) if skill=="yj5_zhongjian" else -_hostility(view,own,target))*6
			"b5_h_start","b5_wen_bottom","b5_zhong_draw","b5_shou_name":return 82
			"b5_hui_publish":return 140
			"b5_hui_toggle":return -20 if op.get("selected",false) else 95-keep
			"b5_hui_first":return 95-_hostility(view,own,target)*6
			"b5_hui_take","b5_shou_take":return 82+keep
			"pass":return 0
	if action=="pc_native_yj5_strings_play":return 55
	if action=="compare_native_top":return 50
	if d.kind=="pc_native_yj5_strings_choice":
		match action:
			"b5_string_commit","b5_string_cost":return 134
			"b5_string_peer":return -20 if op.get("selected",false) else 88
			"b5_string_card":return -20 if op.get("selected",false) else 85-keep
			"b5_jue_give":return 94-_hostility(view,own,target)*6
			"b5_jue_club":return 83+_hostility(view,own,target)*4
			"pass":return 0
	if d.kind=="pc_native_yj5_debate_choice":
		match action:
			"b5_duel_begin":return 74
			"b5_jian_top":return 68-keep if own.hp>=3 else -4
			"pass":return 0
	if d.kind=="pc_native_yj5_fortune_choice":
		match action:
			"b5_fu_draw":return 85 if own.hand_count<4 else 65
			"b5_fu_extra":return 75
			"b5_fu_commit":return 140
			"b5_fu_target":return -20 if op.get("selected",false) else 95
			"b5_dai_peer":return 94-_hostility(view,own,target)*4
			"pass":return 0
	if d.kind=="pc_native_yj5_admonition_choice":
		match action:
			"b5_fun_take","b5_jie_pay":return 140
			"b5_jie_suit":return 75+int(op.amount)
			"b5_jie_seat":return 85-_hostility(view,own,target)*6
			"b5_jie_card":return -20 if op.get("selected",false) else 80-keep
			"pass":return 0
	if action=="pc_native_yj4_stratagem_play" and op.get("skill")=="jie5_dingpin":return 28
	if d.kind=="pc_native_yj4_stratagem_choice" and d.get("effect")=="jie5_dingpin":
		match action:
			"pass":return 0
			"yj4_strat_price":return 28-keep
			"yj4_ding_target":return 30-12*_hostility(view,own,target)+mini(3,int(view.players[target].hp))
	if action=="pc_native_jie5_fields_play":return 31
	if d.kind in ["pc_native_jie5_fields_choice","pc_native_jie5_vanguard_choice"]:
		match action:
			"pass":return 0
			"j18_en":return (-18 if "摸" in String(op.get("label","")) else 18)*_hostility(view,own,target)
			"j18_give","j18_mark":return 26-keep if not op.get("selected",false) else -5
			"j18_ok","j18_weapon","j18_claim_sha","j18_claim_shan":return 52
			"j18_flip":return 37 if own.hp<=2 else 16
			"j18_move","j18_strip","j18_drawer","j18_punish","j18_victim":return 25+8*_hostility(view,own,target)
			"j18_share_sha","j18_share_shan":return 26-10*_hostility(view,own,target)
			"j18_bonus","j18_attack","j18_take":return 33
			"j18_silence":return 34 if target>=0 and view.players[target].get("hand_count",0)>2 else 23
			"j18_hp","j18_yield":return 8
	if action=="pc_native_jsrg_sima_play":return 24+5*_hostility(view,own,target)
	if d.kind=="pc_native_jsrg_sima_choice":
		match action:
			"pass":return 0
			"m22_transform","m22_boost","m22_stack":return 28
			"m22_provider","m22_siege":return 24+5*_hostility(view,own,target)
			"m22_accept":return 32 if d.get("stage","")=="show" else 10
			"m22_mark":return -8 if op.get("selected",false) else 18-keep if d.get("stage","")=="show" else 14 if keep>5 else 4
	if d.kind=="pc_native_jie5_benxi_choice":
		match action:
			"pass":return 0
			"j21_cost":return -7 if op.get("selected",false) else 19-keep
			"j21_pay","j21_commit":return 40
			"j21_target":return -6 if op.get("selected",false) else 8*_hostility(view,own,target)
			"j21_victim":return 10+8*_hostility(view,own,target)
	if d.kind=="pc_native_jie5_forecast_choice":
		match action:
			"j20_subject":return 26+6*_hostility(view,own,target)
			"j20_predict":return 24 if target==own.id else 19
			"j20_draw":return 30
			"j20_veto":return 33 if own.hp>1 else 24
	if action=="pc_native_jie5_council_play":return 23+4*_hostility(view,own,target)
	if d.kind in ["pc_native_jie5_council_choice","pc_native_jie5_household_choice"]:
		match action:
			"j19_contest","j19_accuse","j19_add","j19_join","j19_victim":return 26+6*_hostility(view,own,target)
			"j19_mark":return 33-8*_hostility(view,own,target)
			"j19_lower","j19_top","j19_prevent","j19_zone","j19_take","j19_allow":return 32
			"j19_lose_hp":return 35
			"j19_equips","j19_lose_max","j19_remove":return 16
	if action=="j19_study_give":return 24-8*_hostility(view,own,target)
	if action=="pc_native_jie5_exchange_play":return 29
	if d.kind in ["pc_native_jie5_exchange_choice","pc_native_jie5_battle_choice"]:
		match action:
			"pass":return 0
			"j17_zhen":return 14 if own.hp>1 and _hostility(view,own,target)>0 else -5
			"j17_strip","j17_hidden","j17_equip","j17_take_read","j17_move":return 40+keep
			"j17_mi_draw":return 36+int(op.amount)
			"j17_mi_card","j17_give":return 26-keep
			"j17_mi_peer","j17_few":return -12*_hostility(view,own,target)
			"j17_peer":return 30+(-8 if d.get("hint","")=="选择获牌者" else 8)*_hostility(view,own,target)
			"j17_read":return 44
			"j17_draw":return 32
			"j17_press":return 40 if own.hp<=2 else 35
			"j17_soothe":return 41 if own.get("hand_count",0)<2 and own.hp>2 else 30
			"j17_resist":return 40 if own.hp>=3 else 26
			"j17_submit":return 37 if own.hp<3 else 28
	if action=="pc_native_jie5_hand_table_play":return 30 if op.skill=="jie5_zongxuan" else 36
	if d.kind=="pc_native_jie5_hand_table_choice":
		match action:
			"pass":return 0
			"j16_put":return 55-keep
			"j16_remove":return 48+10*_hostility(view,own,target)
			"j16_draw":return 48-10*_hostility(view,own,target)
			"j16_zone":return 45 if op.get("zone",{}).get("action","")!="hidden" else 32
	if action=="pc_native_caomao_play":
		if op.skill=="dx_fangzhu":return 22+12*_hostility(view,own,target)
		return 10 if int(own.hp)<=2 else -4
	if d.kind=="pc_native_caomao_choice":
		match action:
			"pass":return 0
			"dx_cost":return 24
			"dx_peer":return 22+10*_hostility(view,own,target)
			"dx_strip":return 38+keep
			"dx_restrict":return 43 if op.effective=="skills" else 36
			"dx_advance":return 45
	if d.kind=="pc_native_yj5_jiebiao_choice":
		match action:
			"pass":return 0
			"b514_qian_use":return 44
			"b514_qian_drop":return 49-keep
			"b514_qian_peer":return 27+9*_hostility(view,own,target)
	if action=="pc_native_xinghe5_gong_play":return 46
	if d.kind in ["pc_native_xinghe5_history_choice","pc_native_xinghe5_martial_choice"]:
		match action:
			"pass":return 0
			"b513_bi_cancel":return 44 if own.hp>1 and op.get("origin_card","") in ["sha","juedou","nanman","wanjian","huogong"] else -2
			"b513_su_take":return 48 if int(own.get("general_piles",{}).get("lxxh_suwang",{}).get("count",0))>=2 else -1
			"b513_su_peer":return 19-22*_hostility(view,own,target)
			"b513_dan_pay","b513_gong_cost","b513_qing_card":return 38-keep
			"b513_gong_peer","b513_gong_drop","b513_qing_offer":return 31+9*_hostility(view,own,target)
			"b513_qing_plus":return 27 if own.hp>=3 else 1
			"b513_qing_discard":return 42 if own.hp<=2 else 19
	if action in ["pc_native_xinghe5_minister_play","pc_native_xinghe5_front_play"]:
		if op.skill=="xinghe_xiongsi":return 67 if own.hand_count<=4 and own.hp>1 else -9
		return 55
	if d.kind.begins_with("pc_native_xinghe5_"):
		match action:
			"pass":return 0
			"b12_ming_pick","b12_bei_draw":return 47-6*_hostility(view,own,target)
			"b12_cui_peer","b12_cui_hit","b12_mang_peer","b12_ding_peer","b12_bei_peer":return 38+7*_hostility(view,own,target)
			"b12_ding_heal":return 70 if own.hp<=2 else 40
			"b12_mang_hit","b12_pan_more","b12_pan_less":
				var hate:=_hostility(view,own,target)
				if action=="b12_pan_less":return 48-8*hate
				return 48+8*hate
			"b12_ming_done","b12_cui_done":return 33
			"b12_zuo_discard":return 50-keep
			"b12_bei_gain":return 56
			"b12_bei_sha":return 45+5*_hostility(view,own,target)
		return 35
	if action=="pc_native_star5_frontier_play":
		if op.skill=="star_guli":return 54+5*_hostility(view,own,target) if own.hand_count<=3 else 7
		return 48 if own.hp>=3 else -9
	if action=="pc_native_star5_fazheng_play":return 63
	if d.kind in ["pc_native_star5_frontier_choice","pc_native_star5_dong_choice","pc_native_star5_fazheng_choice","pc_native_star5_wang_choice"]:
		match action:
			"b11_gu_pay":return 70 if own.hp>1 and own.hand_count<own.max_hp else -8
			"b11_x_draw","b11_fa_draw","b11_fu_compare":return 44
			"b11_que_draw","b11_que_heal":return 85 if action=="b11_que_heal" and own.hp<=2 else (75 if action=="b11_que_draw" else 20)
			"b11_que_to","b11_hui_from":return 54-6*_hostility(view,own,target)
			"b11_hui_to","b11_bao_target":return 54+6*_hostility(view,own,target)
			"b11_hui_pair":return 54+6*(_hostility(view,own,target)-_hostility(view,own,int(op.targets[0])))
			"b11_yi_take":return 34+keep
			"b11_bao_sha","b11_bao_juedou":return 42 if own.max_hp>2 else -8
			"b11_bao_card","b11_zhan_cost","b11_fa_give","b11_fa_return":return 50-keep
			"b11_zhan_begin":return 40
			"b11_zhan_seat":return 34-3*_hostility(view,own,target)
			"b11_zhan_ready":return 67
			"pass":return 0
		if action.begins_with("b11_fa_clear_"):return 30
	if action=="pc_native_star5_plan_play":return 65 if own.hp>1 else -10
	if d.kind in ["pc_native_star5_vanguard_choice","pc_native_star5_bell_choice"]:
		match action:
			"b10_fear_mark","b10_plan_sha","b10_bell_sha":return 43+12*_hostility(view,own,target)
			"b10_bell_spear":return 40+12*_hostility(view,own,target)
			"b10_fear_take","wei_move_field":return 58
			"b10_bell_card":return 65
			"b10_bell_store":return 60
			"pass":return 0
	if action in ["pc_native_zhi5_guardpost_play","pc_native_zhi5_heirloom_play","pc_native_zhi5_wenyang_play","pc_native_zhi5_regent_play"]:
		if skill=="zhi_jincui":return 64 if own.get("zhenting_uses",0)>=own.hp else -10
		if skill=="zhi_zhuifeng":return 60+6*_hostility(view,own,target) if own.hp>2 else -14
		return 62
	if d.kind in ["pc_native_zhi5_guardpost_choice","pc_native_zhi5_heirloom_choice","pc_native_zhi5_province_choice","pc_native_zhi5_wenyang_choice","pc_native_zhi5_regent_choice"]:
		match action:
			"b9_gu_pay","b9_mu_give","b9_pearl","b9_ju_store","b9_y_pay","b9_q_pay":return 54-keep
			"b9_gu_return","b9_pearl_cancel","b9_zhen_draw","b9_q_take","b9_chong_take","b9_mu_take":return 69
			"b9_mate","b9_y_victim":return 52+5*_hostility(view,own,target)
			"b9_gu_gift","b9_y_refuse":return 40
			"b9_zhen_discard","b9_y_sha","b9_y_take","b9_y_faction","b9_q_boost":return 58
			"b9_zhen_both","b9_q_both":return 73 if own.hp>=4 else 31
			"pass":return 0
	if action in ["pc_native_zhi5_envoy_play","pc_native_zhi5_appraisal_play","pc_native_zhi5_hunt_play"]:
		if skill=="zhi_rongbei":return 68-8*_hostility(view,own,target)
		return 62+5*_hostility(view,own,target) if target>=0 else 60
	if d.kind in ["pc_native_zhi5_envoy_choice","pc_native_zhi5_appraisal_choice","pc_native_zhi5_pursuit_choice","pc_native_zhi5_hunt_choice"]:
		match action:
			"b8_yin_sha","b8_chi_judge","b8_chu_read","b8_ya_top","b8_ming_take":return 82
			"b8_yin_skip":return 10
			"b8_duan_card","b8_tong_card","b8_zun_card":return 66-keep
			"b8_ming_show","b8_ya_fix":return 45+int(op.get("shown",{}).get("rank",0))
			"b8_appraise_duel","b8_he_sha","b8_he_duel":return 41+9*_hostility(view,own,target)
			"b8_tong_peer","b8_duan_give","b8_zun_peer":return 59-9*_hostility(view,own,target)
			"wei_move_field":return 50
			"pass":return 0
	if action=="pc_native_zhi5_vanguard_play":
		if skill=="zhi_fenming":return 55+7*_hostility(view,own,target)
		if skill=="zhi_jungong" and own.hp<2 and own.hand_count<2:return -15
		return 63
	if d.kind in ["pc_native_zhi5_deliberation_choice","pc_native_zhi5_vanguard_choice","pc_native_zhi5_flower_choice"]:
		match action:
			"b7_prepare_peer":return 65 + (int(view.players[target].hp)*3 if skill=="zhi_fengjie" else 6*_hostility(view,own,target))
			"b7_qing_draw","b7_deng_draw","b7_yong_gain","b7_zao_done":return 92
			"b7_yi_both":return 81 if own.hp>=4 and own.hand_count>=3 else 15
			"b7_yi_draw","b7_yi_extra":return 72 if action=="b7_yi_draw" else 68
			"b7_zhi_heal","b7_zhi_both":return 78 if own.hp<own.max_hp else 45
			"b7_yu_give","b7_feng_trim","b7_xi_discard","b7_jun_card","b7_zao_card":return 67-keep
			"b7_fen_take","b7_zhi_move","b7_jun_pay":return 70
			"b7_jun_target":return 58+10*_hostility(view,own,target)
			"b7_jun_hp","b7_xi_hp":return 28 if own.hp>2 else -30
			"b7_yu_cancel","pass":return 0
	if action in ["pc_native_zhi5_command_play","pc_native_zhi5_conduct_play"]:return 59
	if d.kind in ["pc_native_zhi5_command_choice","pc_native_zhi5_conduct_choice","pc_native_zhi5_drill_choice"]:
		match action:
			"b5_ju_hit","b5_yang_direct":return 81 if _hostility(view,own,int(d.target))>0 else -20
			"b5_tao_fire":return 88 if _hostility(view,own,target)>0 else -10
			"b5_tao_take","b5_shi_see","b5_shi_settle","b5_dian_refill","b5_di_draw","b5_jian_take","b5_li_pick","b5_shang_seen","b5_shang_take":return 78
			"b5_li_grant","b5_drill_share":return 71 if _hostility(view,own,target)<=0 else -6
			"b5_drill_mode","b5_drill_draw","b5_yan_suit","b5_li_done":return 67
			"b5_drill_heal":return 90 if int(own.hp)<int(own.max_hp) else 48
			"b5_conduct_peer":return 66 + 6*_hostility(view,own,target)
			"wei_move_field":return 63 - 6*_hostility(view,own,target)
			"b5_shang_cost","b5_ming_pay","b5_di_discard":return 64-keep
			"pass":return 0
	if action in ["pc_native_zhi5_reserve_play","pc_native_zhi5_ren_play","pc_native_zhi5_gift_play"]:return 58
	if d.kind in ["pc_native_zhi5_reserve_choice","pc_native_zhi5_ren_choice","pc_native_zhi5_gift_choice","pc_native_zhi5_oath_choice"]:
		match action:
			"b5_res_peer","b5_bing_peer","b5_bo_peer","b5_yi_peer":return 80 - _hostility(view,own,target)*8
			"b5_bo_card","b5_yi_discard","b5_bing_card":return 76-keep
			"b5_she_card":return 80-keep if _hostility(view,own,int(d.target))<=0 else -80
			"b5_she_commit":return 140
			"b5_e_discard":return 110 if int(own.hp)<=1 else 65-int(own.hand_count)
			"b5_e_damage":return 75 if int(own.hp)>1 else -30
			"b5_bing_heal":return 84 if int(own.hp)<int(own.max_hp) else 5
			"b5_bing_draw","b5_res_name","b5_ren_pick":return 75
			"b5_ren_accept":return 74 if skill!="zhi_songshu" or _hostility(view,own,int(d.target))>0 else -5
			"pass":return 0
	if action in ["pc_native_zhi5_ordinance_play","pc_native_zhi5_counsel_play"]:return 63
	if action == "pc_native_zhi5_lifesaving_play":
		for peer: Dictionary in view.players:
			if peer.alive and peer.id != own.id and peer.hp < peer.max_hp and _hostility(view,own,int(peer.id)) < 0 and (int(peer.hp) <= 1 or own.hp == 1):return 61
		return -90
	if d.kind == "pc_native_zhi5_ordinance_choice":
		match action:
			"b5_ding_effect":return 83 - int(op.effective)
			"b5_ding_double":return 86
			"b5_ding_toggle":return -100 if op.get("selected",false) else 73 - _hostility(view,own,target)*8
			"b5_ding_commit":return 75
			"b5_ding_peer":return 72 + _hostility(view,own,target)*(4 if skill == "zhi_zuici" else -4)
			"b5_ding_name":return 82 if op.effective == "wuzhong" else 73
			"pass":return 0
	if d.kind == "pc_native_zhi5_counsel_choice":
		match action:
			"b5_zhi_peer":return 80 - _hostility(view,own,target)*5
			"b5_zhi_name","b5_sheng_name":return 79 if op.effective in ["binglinchengxiax","wuzhong"] else 70
			"b5_zhi_mark","b5_sheng_salt":return 82
			"b5_sheng_draw":return 83
			"b5_zhi_sha","b5_zhi_gift":return 74 - keep
			"pass":return 0
	if d.kind == "pc_native_zhi5_lifesaving_choice":
		match action:
			"b5_wan_heal":return 75 - _hostility(view,own,target)*15 - int(view.players[target].hp)*2
			"b5_life_price":return -90 if op.get("selected",false) else 90 - keep
			"b5_life_commit":return 155
			"b5_xuan_draw":return 15 - _hostility(view,own,target)*8
			"pass":return 0
	if d.kind == "pc_native_yj5_library_choice":
		match action:
			"b5_book_top", "b5_book_swap":return 155
			"b5_book_out", "b5_book_gift":return -20 if op.get("selected",false) else 115 + keep
			"b5_book_in":return -20 if op.get("selected",false) else 115 - keep
			"b5_book_recipient":return 80 - _hostility(view, own, target) * 6
			"pass":return -12
	if action == "pc_native_yj5_phase_play":
		return 55 if op.mode == "fill" else 38
	if d.kind == "pc_native_yj5_phase_choice":
		match action:
			"b5_stride_pay":return 100 - keep if own.hand_count >= 4 else 35 - keep
			"b5_stride_draw":return 80
			"b5_jing_draw":return 150
			"b5_jie_gift":return 112 - keep
			"b5_phase_peer", "b5_zhi_give":return 150 - _hostility(view, own, target) * 5
			"b5_jie_draw":return 90 if _hostility(view, own, int(d.source)) <= 0 else 40
			"b5_jie_keep":return 120 if own.hand_count < 3 else 48
			"b5_jie_retain":return 85 + keep
			"b5_zhi_select":return -20 if op.get("selected",false) else 110 - keep
			"pass":return -15
	if action == "pc_native_zhi5_court_play":return 55
	if d.kind == "pc_native_zhi5_court_choice":
		match action:
			"b5_qi_card", "b5_court_self_discard", "b5_court_discard":return 115 - keep
			"b5_qi_peer":return 80 - _hostility(view, own, target) * 6
			"b5_qi_heal":return 90 if _hostility(view, own, int(d.source)) < 1 else 45
			"b5_qi_draw":return 75
			"b5_xi_mark":return 80 + _hostility(view, own, target) * 5
			"b5_court_select", "b5_hui_price":return -20 if op.get("selected",false) else 115 - keep
			"b5_hui_show", "b5_hui_discard", "b5_xi_pay", "b5_court_begin":return 160
			"b5_xi_lose":return 30
			"b5_court_seat":return -20 if op.get("selected",false) else 80 + _hostility(view, own, target) * 5
			"b5_hui_accept":return 90 + keep
			"b5_hui_pay_instead":return 65
			"pass":return -15
	if action == "pc_native_zhi5_transform_play":
		return 29 if op.skill == "yj5_taoluan" and int(own.hp) <= 1 else 53
	if d.kind == "pc_native_zhi5_transform_choice":
		match action:
			"zhi5_form_material":return 110 - keep
			"zhi5_form_name":
				if op.card_key == "tao" and int(own.hp) < int(own.max_hp):return 140
				return 126 if op.card_key == "wuzhong" else 119 if op.card_key in ["shunshou", "guohe", "sha"] else 70
			"zhi5_form_cast":
				var hostile := _hostility(view, own, target) if target >= 0 else 0
				return 110 + (hostile if op.effective in ["sha","guohe","juedou","shunshou","lebu","bingliang"] else 0)
			"zhi5_taoluan_debtor":return 80 - _hostility(view, own, target) * 5
			"zhi5_taoluan_give":return 110 - keep - _hostility(view, own, int(d.source)) * 20
			"zhi5_taoluan_refuse":return 75 + _hostility(view, own, int(d.source)) * 20
			"pass":return -10
	if action == "pc_native_zhi5_pact_play":
		return 48 if int(own.hand_count) >= 4 else 34
	if d.kind == "pc_native_zhi5_pact_choice":
		match action:
			"zhi5_pact_card": return 110 - keep
			"zhi5_pact_peer": return 40 - _hostility(view, own, target) * 5
			"pass": return -10
	if (action.begins_with("pc_native_yj4_") or action.begins_with("pc_native_sp4_") or action.begins_with("pc_native_jsrg_") or
			String(d.kind).begins_with("pc_native_yj4_") or String(d.kind).begins_with("pc_native_sp4_") or String(d.kind).begins_with("pc_native_jsrg_")):
		var cheap := 0
		if action=="pc_native_yj4_hand_play":
			for face:Dictionary in view.hand:
				cheap+=int(_keep(face.type,own)<55)
		if action=="sp4_front_toll" or (action=="pc_native_yj4_field_card_play" and op.skill=="yj_jiushi"):
			var needed:="shan" if action=="sp4_front_toll" else "sha"
			for face:Dictionary in view.hand:
				cheap+=int(face.type==needed and int(face.id)!=int(op.card))
		var b4:Variant=B4AI.score(d,own,op,_hostility(view,own,target) if target>=0 else 0,keep,cheap)
		if b4!=null:return b4
	var closing: Variant = _native_closing_score(view, d, own, op, keep, held)
	if closing != null:
		return closing
	var tactics: Variant = _tactics_score(view, d, own, op, keep, held)
	if tactics != null:
		return tactics
	var sharing: Variant = _sharing_score(view, d, own, op, keep)
	if sharing != null:
		return sharing
	var routes: Variant = _route_score(view, d, own, op, keep, held)
	if routes != null:
		return routes
	var advanced_shi: Variant = _bingshi_score(view, d, own, op, keep, held)
	if advanced_shi != null:
		return advanced_shi
	var shi: Variant = _shi_score(view, d, own, op, keep, held)
	if shi != null:
		return shi
	if d.kind == "pc_native_you_counsel_choice":
		match action:
			"yan_begin": return 19
			"yan_trick": return 14
			"yan_token": return 14 if op.value in ["category", "basic", "red"] else 10
			"yan_public": return 12 if own.hp > 2 else -2
			"man_pick": return 14 - keep
			"man_done": return 12
			"yang_begin", "yang_use": return 16 if target < 0 or op.effective not in ["sha","huogong","juedou"] or _hostility(view, own, target) > 0 else -3
			"yan_drop": return 14 - keep
			"pass": return 0
	if d.kind == "pc_native_sp_foundry_choice":
		match action:
			"pay_xia": return 18
			"pay_marks": return 9 if op.mark == "equip" else 8
			"qi_heal": return 23 if own.hp < 2 else 9
			"qi_draw": return 17
			"qi_free": return 7
			"pass": return 0
	if d.kind == "pc_native_danggu_choice":
		# Same legal IDs as the player; never read the hidden conflict table.
		return 7 + [731, 738, 739, 740].count(int(op.effective)) * 3
	if d.kind == "pc_native_attendant_choice":
		match action:
			"att_repeat": return 11
			"att_gift_judges": return 15 if int(op.target) == int(own.id) else 7 - _hostility(view, own, int(op.target))
			"att_k_card": return 7 + _hostility(view, own, int(op.target))
			"att_x_give": return 9 - _hostility(view, own, int(op.target))
			"att_x_drop": return 5
			"att_show_two", "att_park", "att_black", "att_discard", "att_x_card": return 9
			"pass": return 0
	if action == "pc_native_attendant_play":
		return 15 + _hostility(view, own, int(op.target)) if int(op.target) >= 0 else 13
	if d.kind == "pc_native_cuifu_choice":
		match action:
			"cx_dress": return 23 if op.effective == "sp_weizhuang_xiuge" else 16
			"cx_keep": return 12 if d.get("picked", []).size() < 2 else -2
			"cx_done": return 5
			"cx_stat": return 15 if str(op.effective) == ("0" if d.stage == "raise" else "2") else 3
			"cx_take_from": return 8 + _hostility(view, own, int(op.target))
			"cx_take_zone": return 10
			"cx_gift_draw": return 17 if int(op.target) == int(own.id) else 9 - _hostility(view, own, int(op.target))
			"pass": return 0
	if action == "pc_native_sunhanhua_play":
		return 33
	if d.kind == "pc_native_sunhanhua_choice":
		match action:
			"cx_up": return 22 if op.effective == "sp_miaojian" else 21
			"cx_draw": return 14
			"cx_lian_pay": return 12 if _hostility(view, own, int(op.target)) > 0 else -3
			"pass": return 0
	if action == "pc_native_sp_pingcai_play":
		return 24
	if d.kind == "pc_native_sp_pingcai_choice":
		match action:
			"ping_treasure":
				var has_enemy: bool = view.players.any(func(p: Dictionary) -> bool:
					return bool(p.alive) and p.id != own.id and _hostility(view, own, int(p.id)) > 0)
				var healing: bool = view.players.any(func(p: Dictionary) -> bool:
					return bool(p.alive) and p.hp < p.max_hp and (p.id == own.id or _hostility(view, own, int(p.id)) < 0))
				if int(op.treasure) == 3:
					return 26 if healing else 11
				return 18 if int(op.treasure) == 0 and has_enemy else -3
			"ping_pick":
				var peer: Dictionary = view.players[target]
				var hostility := _hostility(view, own, target) if target != own.id else -15
				if int(op.treasure) == 3:
					return (21 if peer.hp < peer.max_hp else 14) - hostility
				return 12 + hostility if hostility > 0 else -1
			"ping_resolve": return 4
			"ping_move": return 12 - _hostility(view, own, target)
			"ping_sender": return 10 + _hostility(view, own, target)
			"pass": return 0
	if action == "pc_native_batch02_play":
		return 18 if own.hp >= 3 and view.hand.filter(func(card: Dictionary) -> bool: return card.type == "sha").size() >= 2 else -3
	if d.kind == "pc_native_jie_hongyan":
		var ally: bool = _hostility(view, own, target) <= 0 or target == own.id
		var safe := "club" if skill == "bingliang" else "heart"
		if skill in ["bingliang", "lebu", "bagua", "pc_lord_bagua"]:
			return 25 if (op.suit == safe) == ally else 0
		if skill == "shandian":
			return 25 if (op.suit != "spade") == ally else 0
		return 25 if op.suit == "heart" else 0
	if d.kind == "pc_native_batch02_board_choice":
		if action == "pass":
			return 0
		match action:
			"invoke": return 20 if own.hand_count <= 4 else -2
			"select": return 18 - keep if skill == "jie_jushou" else 45 - keep
			"select_target", "transfer_damage": return 15 + _hostility(view, own, target)
			"lose_hp": return 17 + _hostility(view, own, target)
			"wei_move_field": return 10 + _hostility(view, own, int(op.from)) - _hostility(view, own, target)
	if d.kind == "pc_native_faction_choice":
		return 20 if op.faction == "蜀" else 10
	if action == "pc_native_charge_play":
		return 22 if target == own.id and own.hand_count <= 5 else -4
	if d.kind == "pc_native_charge_choice":
		if action == "charge_peer":
			var peer: Dictionary = view.players[target]
			return 20 + int(peer.charge_cap) - int(peer.charge) - _hostility(view, own, target)
		return 15 - keep
	if d.kind == "pc_native_jie_yanyan_choice":
		match action:
			"invoke": return 35 if d.rising else 20
			"commit": return 35
			"select_target": return 20 + _hostility(view, own, target)
			"pass": return 0
			_: return 15 - keep
	if d.kind == "pc_native_jie_zhoufei_choice":
		if action == "pass":
			return 0
		match action:
			"commit": return 35
			"select_hidden": return 12 + _hostility(view, own, target)
			"select": return 12 - keep if target == own.id else 12 + _hostility(view, own, target)
			"discard": return 30 - keep
			"choose_peer": return 10 + _hostility(view, own, target) if d.stage == "strip_peer" else 10 - _hostility(view, own, target)
			"recover": return 25 - _hostility(view, own, target)
			"lose_hp": return 15 + _hostility(view, own, target)
			"use":
				if op.effective in ["juedou", "sha", "guohe", "shunshou", "huogong", "lebu", "bingliang"]:
					return 20 + _hostility(view, own, target)
				return 8
	if d.kind == "pc_native_batch02_choice":
		if action == "pass":
			return 0
		match action:
			"lose_hp": return 20 if op.amount == 1 and own.hp >= 3 else -5
			"recover": return 30 if own.hp <= 2 else 10
			"draw", "invoke": return 22
			"select_target": return 8 + _hostility(view, own, target)
	if action in ["pc_native_turn_skill", "pc_native_card_skill_start"] or d.kind in [
			"pc_native_turn_choice", "pc_native_card_skill_choice", "pc_native_provoked_sha"]:
		return _native_phase_score(view, d, own, op, keep, held)
	if action == "pc_native_compare_start":
		var high := 0
		for card: Dictionary in view.hand:
			high = maxi(high, int(card.rank))
		if op.skill == "zhiba":
			return 6 if _hostility(view, own, target) < 0 and own.hand_count > 2 else -8
		if high < 9 or _hostility(view, own, target) < 0:
			return -5
		return 18 + high
	if action == "pc_native_battle_start":
		return 19 if own.hand_count >= 4 else 4
	if action == "pc_native_huangtian":
		return 27 - keep if _hostility(view, own, target) < 0 and own.hand_count > 2 else -9
	if d.kind == "pc_native_compare_choice":
		if action == "lock_compare":
			var rank := int(held.get("rank", 0))
			if held.get("type") == "jiu":
				var rival := int(d.target) if int(d.source) == int(own.id) else int(d.source)
				if rival >= 0 and "mou_jinjiu" in view.players[rival].get("profile", {}).get("skills", []):
					rank = 1
			if skill == "zhiba" and d.source == own.id:
				return 100 - rank * 5 - keep
			return rank * 7 - keep / 2
		return 25 + (0 if target < 0 else _hostility(view, own, target)) if action != "pass" else 0
	if d.kind == "pc_native_songwei":
		return 8 if action != "pass" and _hostility(view, own, target) < 0 else 0
	if d.kind == "pc_native_guidao":
		if action == "pass":
			return 0
		var old: String = d.shown.suit
		if d.effect == "lebu" and old == "heart":
			return 30 - keep if _hostility(view, own, int(d.target)) > 0 else -5
		return -3
	if d.kind in ["pc_native_battle_choice", "pc_native_reaction_choice"]:
		return _native_reaction_score(view, d, own, op, keep)
	if action == "pc_lord_request":
		if d.kind == "play":
			return 9 + _hostility(view, own, target)
		return 28
	if d.kind == "pc_lord_reply":
		if action == "pass":
			return 0
		if _hostility(view, own, int(d.source)) >= 0:
			return -5
		if action == "offer_armor":
			return 60
		if action == "offer_spear":
			return 9
		return 53 - keep / 2
	if action == "pc_rende_gift":
		return 16 if op.rende_count < 2 and own.hand_count >= 2 and (own.hp < own.max_hp or op.skill == "jie_rende") else -5
	if d.kind == "pc_rende":
		if action == "give":
			return 75 - _hostility(view, own, target) if int(d.material_count) >= 2 else 5
		if action == "pc_rende_basic":
			if op.effective == "tao":
				return 85
			return 18 + _hostility(view, own, target) if op.effective == "sha" else 5
		return 22 - keep / 6 if action == "select" else 0
	if action == "jie_fanjian_give":
		var enemy := _hostility(view, own, target)
		return 21 + enemy - roundi(keep * 0.25) if enemy > 0 and int(own.hand_count) > 1 else -5
	if action == "pc_use_hero_skill":
		match String(op.skill):
			"kurou":
				return 15 if own.hp >= 3 and own.hand_count < 5 and view.deck_count + view.discard_count >= 2 else -5
			"qingnang", "jie_qingnang":
				return 52 if view.players.any(func(p: Dictionary) -> bool:
					return p.alive and p.hp < p.max_hp and _hostility(view, own, int(p.id)) < 0) else -5
			"lijian", "fanjian", "jie_fanjian":
				return 18 if own.hand_count > 1 else -5
			"qiangxi", "jie_qiangxi":
				return 24 if own.hp >= 3 and _native_hostile_reachable(view, own, op) else -5
			"zhiheng", "jie_zhiheng":
				return 9
			"jie_guose":
				return 10 if op.get("reachable", []).any(func(seat: int) -> bool: return _hostility(view, own, seat) < 0) else -5
			"jie_niepan":
				return 40 if own.hp <= 2 and own.hand_count < 4 else -4
			"jieyin":
				return 35 if own.hp < own.max_hp else -5
	if d.kind == "pc_hero_tiandu":
		return 20 if action == "invoke" else 0
	if d.kind != "pc_hero_skill":
		return null
	if action == "pass":
		return 0
	if skill in ["yaowu", "jie_yaowu"]:
		return 18 if action == "recover" else 12
	if skill in ["guanxing", "jie_guanxing"] and action in ["deck_top", "deck_bottom"]:
		for face: Dictionary in d.materials:
			if face.id == op.card:
				var value := _keep(face.type, own)
				return value if action == "deck_top" else 25 - value / 2
	if skill in ["zhiheng", "jie_zhiheng"] and action == "commit":
		return 60
	if skill in ["qiangxi", "jie_qiangxi"]:
		if action == "hp_cost":
			return 30 if own.hp > 2 and _native_hostile_reachable(view, own, op) else -5
		if action == "select":
			return 75 - keep if _native_hostile_reachable(view, own, op) else -5
	if skill == "fanjian" and action == "guess":
		return 30 if op.suit == "diamond" else 20
	if skill == "jie_fanjian" and action in ["reveal", "lose_hp"]:
		if d.get("native_selected_act", false):
			if action == "lose_hp":
				return 45 if int(own.hp) > 1 else -1
			var suit: String = d.shown.suit
			var cost := 0
			for face: Dictionary in view.hand:
				if face.suit == suit:
					cost += _keep(face.type, own)
			for slot: String in M.SLOTS:
				var face: Dictionary = own.get(slot, {})
				if face.get("suit", "") == suit:
					cost += _keep(face.get("type", ""), own)
			return 100 - cost if int(own.hp) > 1 else 100
		return 30 if action == "reveal" else 10
	if skill == "yiji" and action == "give":
		return 20 - _hostility(view, own, target)
	if skill == "jie_yiji" and action == "give":
		return -_hostility(view, own, target) - keep / 8
	if skill == "yinghun":
		if action == "discard":
			return -keep
		var direction := -1 if action == "replenish" else 1
		return direction * _hostility(view, own, target)
	if skill == "polu":
		if action == "commit":
			return 15
		return 20 if _hostility(view, own, target) < 0 else -5
	if skill == "jie_jiuyuan":
		return 32 if int(own.hp) > 0 and _hostility(view, own, int(d.target)) < 0 else -3
	if skill == "jie_guose" and action == "select_target":
		return 20 - _hostility(view, own, target)
	if skill == "ganglie":
		if action == "invoke":
			return 15 if _hostility(view, own, int(d.target)) >= 0 else -5
		return 0 if action == "take_damage" else 105 - keep + (30 if own.hp <= 1 else 0)
	if action == "select":
		return 95 - keep
	if action == "select_target":
		var hostility := _hostility(view, own, target)
		if skill in ["qingnang", "jie_qingnang", "jieyin"]:
			return 15 - hostility
		if skill == "lijian":
			return 20 + hostility
		return 10 + hostility
	return 18


static func _tactics_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int, held: Dictionary) -> Variant:
	var action := String(op.action)
	var seat := int(op.target)
	var hostile := 0 if seat < 0 or seat == int(own.id) else _hostility(view, own, seat)
	var stage := String(d.get("stage", ""))
	match action:
		"pc_native_shi_huanjie_play":
			if op.skill == "qice":
				return 26 - int(own.hand_count) * 4
			return 21 if int(own.hand_count) <= 3 else -4
		"pc_native_shi_tuntian":
			return 24 if int(own.get("charge", 0)) >= 3 else 11
		"pc_native_shi_sizi":
			return 20 if int(own.hp) >= 2 and int(own.get("charge", 0)) >= 2 else -3
		"pc_native_shi_nigu":
			return 22 if int(own.hand_count) >= 3 else -4
		"pc_native_shi_heyun":
			return 16 if own.has("replicated_skill") and _living(view) > 2 else -8
		"pc_native_mougong_xuanhuo":
			return 18 if int(own.hand_count) >= 1 else 10
		"pc_native_mougong_caopi_play":
			return 29 if op.skill == "mou_xingshang" else 32 if int(own.get("song", 0)) >= 7 else 18
		"pc_native_mougong_jiefan":
			return 20
		"pc_native_mougong_ganning_play":
			return 23 if op.skill == "mou_qixi" else 20
		"pc_native_mougong_daobing_play":
			return 24
		"pc_native_mougong_guose_remove":
			return 30 if seat == int(own.id) else 12 - hostile * 9
		"pc_native_mougong_yangwei":
			return 30
		"pc_native_mougong_quhu":
			return 24
		"pc_native_mougong_tiaoxin":
			return 25
		"pc_native_mougong_crowd_play":
			return 19 if op.skill == "mou_lijian" else 15
		"pc_native_mougong_tianxiang_qingjian_play":
			if op.skill == "mou_ganglie":
				return 30
			# Check willingness to pay before entering an optional skill.
			var affordable: bool = view.hand.any(func(card: Dictionary) -> bool:
				return C.is_red(card.suit) and _keep(card.type, own) < 21)
			return 19 if affordable else -1
		"pc_native_mougong_jiang":
			return 21 + hostile * 5 if int(own.hand_count) <= 2 else 6 + hostile * 3
		"pc_native_divine_rage_play":
			return 24 + hostile * 7 if op.skill == "shen_wuqian" else 32
		"pc_native_divine_raiders_play":
			return 16 + hostile * 6
		"pc_native_divine_campaign_play":
			return 22 if int(own.get("stratagem_marks", 0)) >= 3 else 10
		"pc_native_divine_diplomacy_play":
			if op.skill == "shen_wuling":
				return 16 - hostile * 8
			if op.skill == "shen_youyi":
				return 19 if int(own.hp) < int(own.max_hp) else -3
			var board: Dictionary = view.players[seat]
			var cost: int = board.get("judgment", []).size()
			var affordable := 0
			for card: Dictionary in view.hand:
				affordable += int(_keep(card.type, own) < 56)
			for slot: String in M.SLOTS:
				cost += int(not board.get(slot, {}).is_empty())
				var gear: Dictionary = own.get(slot, {})
				affordable += int(not gear.is_empty() and _keep(gear.get("type", ""), own) < 56)
			return 18 + hostile * 7 if affordable >= cost else -1
		"pc_native_divine_court_play":
			return 18 + hostile * 8 if int(own.max_hp) > 1 else -16
		"pc_native_divine_awakening_play":
			if op.skill == "shen_huishi_11268":
				return 21 - hostile * 9 if int(own.max_hp) > 2 else -3
			return 20
		"pc_native_divine_play":
			return 20 if int(own.hp) >= 2 else 9
		"pc_native_mougong_commitment_play":
			return 19 + hostile * 5 if op.skill == "mou_zhenwei" else 10 - hostile * 5
		"pc_native_mougong_yanyu":
			return 18 if int(own.hand_count) > 1 else -2
		"pc_native_mougong_martial_play":
			return 22 if hostile > 0 else -4
		"pc_native_mougong_huoji":
			return 24 + hostile * 5
		"pc_native_mougong_rende_gift":
			return 24 if int(own.hand_count) >= 2 else 9
		"pc_native_mougong_rende_form":
			return 42 if op.effective == "tao" and int(own.hp) <= 2 else (13 + hostile * 8 if op.effective == "sha" else 7)
		"pc_native_mougong_disclose_play":
			return 11
		"pc_native_mou_fanjian_declare":
			# Prefer inexpensive materials and opponents; choose a declaration
			# using only our own card, never a recipient's private information.
			return 23 + hostile - roundi(keep * 0.24) + int(op.declared_suit != held.get("suit", "")) if hostile > 0 else -6
		"pc_native_mougong_govern_play":
			return 24
		"pc_native_mougong_renqi_play":
			return 23 if op.skill == "mou_qicai" else 18
		"pc_native_mougong_armor_play":
			if op.skill == "mou_keji":
				return 16 if int(own.get("shield", 0)) < 5 and int(own.hp) > 1 else -15
			if op.skill == "mou_jushou":
				return 12 if int(own.get("shield", 0)) < 3 and int(own.hand_count) >= 2 else -15
			return 23
		"pc_native_divine_tempest_play":
			return 26
		"pc_native_majun_play":
			return 27 if op.skill == "mobile_jingxie" else 22
		"pc_native_shanjia_play":
			return 27
		"pc_native_sp_blood_play": return 22
		"pc_native_sp_tempo_play": return 23
		"pc_native_sp_judgment_play": return 28 if op.skill == "sp_qiangwu" else 14
		"pc_native_sp_raid_play":
			var rival: bool = view.players.any(func(p: Dictionary) -> bool: return p.alive and int(p.id) != int(own.id) and int(p.hand_count) > 0 and _hostility(view, own, int(p.id)) >= 0)
			return 13 if int(own.hp) > 1 and rival else -5
		"pc_native_sp_momentum_play": return 20
		"pc_native_sp_supply_play":
			if op.skill == "sp_quji":
				return 25
			# Decline a marginal offer before opening the target picker instead of
			# canceling and immediately proposing the exact same skill again.
			var relevant: bool = view.players.any(func(p: Dictionary) -> bool:
				return p.alive and _hostility(view, own, int(p.id)) > 0 and ["weapon","armor","offensive_mount","defensive_mount","treasure"].any(func(slot: String) -> bool: return not p.get(slot, {}).is_empty()))
			return 14 if relevant else -20
		"pc_native_sp_legacy_play":
			if op.skill == "sp_wuyuan":
				var recipient: bool = view.players.any(func(p: Dictionary) -> bool: return p.alive and int(p.id) != int(own.id) and _hostility(view, own, int(p.id)) <= 0)
				return 19 if recipient else -20
			return 26 if op.skill == "sp_guolun" else 19
		"pc_native_sp_field_play": return 22 if op.skill == "sp_lueming" else 15
		"pc_native_sp_chambers_play": return 21
		"pc_native_sp_links_play": return 19
		"pc_native_sp_edict_play": return 19
		"pc_native_sp_posts_play": return (-2 if op.skill == "sp_qianxin_letter" else 21)
		"pc_native_sp_phase_play": return 18 if op.skill == "sp_huxiao" else (14 if int(own.hp) < int(own.max_hp) else -4)
		"pc_native_sp_view_as_play": return 19 if int(own.hp) >= 3 and int(own.hand_count) > 1 else -12
		"sp_grant_read": return 15
		"pc_native_sp_grant_play": return 18 if op.skill == "sp_tunan" else -4
		"pc_native_sp_kinship_play": return 13 if int(own.hp) >= 4 else -10
		"pc_native_sp_chargeback_play": return 14
		SPCharge.HUAN_EDIT: return 8 if own.get("huanshi_success", false) else 18
		"pc_native_sp_schemes_play": return 18 if op.skill == "sp_lianji" else -2
		"pc_native_sp_tactics_play":
			if op.skill == "sp_weijing":
				return 19 + hostile * 9 if hostile > 0 else -10
			return 18 if int(own.hand_count) >= 3 else 6
		"pc_native_sp_parcel_play":
			var peer: Dictionary = view.players[int(op.target)]
			return -hostile * 14 if int(peer.hand_count) < int(peer.hp) else hostile * 13
		"pc_native_sp_hand_play":
			if op.skill == "sp_weikui":
				return 23 + 4 * hostile if int(own.hp) > 2 else -5
			return 22 if own.hand_count <= 3 else 10
		"pc_native_sp_contest_play":
			if String(op.skill) == "sp_mizhao":
				return 16 if own.hand_count == 1 else -4
			var best := 0
			for card: Dictionary in view.hand:
				best = maxi(best, int(card.rank))
			return (11 + best + hostile) if best >= 9 else -4
		"pc_native_sp_exchange_play":
			match String(op.skill):
				"sp_daoji": return 28
				"sp_duanfa": return 19
				"sp_juesi": return 10 if view.players.any(func(peer: Dictionary) -> bool:
					return peer.alive and int(peer.id) != int(own.id) and _hostility(view, own, int(peer.id)) > 0) else -4
				"sp_fuman", "sp_ziyuan":
					return 14 if view.players.any(func(peer: Dictionary) -> bool:
						return peer.alive and int(peer.id) != int(own.id) and _hostility(view, own, int(peer.id)) < 0) else -2
		"pc_native_sp_strike_play":
			return 18 if view.players.any(func(peer: Dictionary) -> bool:
				return peer.alive and int(peer.id) != int(own.id) and _hostility(view, own, int(peer.id)) > 0) else -3
		"pc_native_zhengjing_play":
			return 24
		"pc_native_yufeng_play":
			return 28
		"pc_native_shanli_play":
			return 24 if op.skill == "mobile_jinglue" else (9 if int(own.hp) < int(own.max_hp) else -8)
		"pc_native_mougong_strategy_play":
			if op.skill == "mou_duanliang_1059":
				return 32
			return 20 if view.players.any(func(peer: Dictionary) -> bool:
				return peer.alive and int(peer.hp) >= 2 and _hostility(view, own, int(peer.id)) < 0) else -2
	if d.kind == "pc_native_sp_vitals_choice":
		match action:
			"sp_vit_kun": return 12 if int(own.hp) > 1 else -20
			"sp_vit_canshi": return 20 if int(d.get("draw_count", 0)) >= 4 else -8
			"sp_vit_tax": return 35 - keep
			"sp_vit_han_draw": return 23
			"sp_vit_han_hit": return 11
			"sp_vit_han_both": return 4
			"sp_vit_feng": return 55 - keep
			"sp_vit_lang": return 12 * hostile
			"sp_vit_yisuan": return 10 if int(own.max_hp) >= 5 else -7
			_: return 0
	if d.kind == "pc_native_sp_schemes_choice":
		match action:
			"sp_schemes_kuang": return 22
			"sp_schemes_peer": return maxi(1, 9 + (0 if stage == "lian_first" else hostile * 11))
			"sp_schemes_jin_use": return maxi(2, 26 - keep + hostile * 10)
			_: return 9 if action != "pass" else 0
	if d.kind == "pc_native_ji_trio_choice":
		match action:
			"sp_ji_peer": return 5 + hostile * 12 if op.skill != "sp_kaigong" else 8 - hostile * 4
			"sp_ji_kai_pick", "sp_ji_pay_pick": return -100 if op.get("selected", false) else maxi(2, 27 - keep)
			"sp_ji_kai_swap", "sp_ji_pay_done": return 35
			"sp_ji_dang_pay": return 21 if int(own.hp) <= 2 else 13
			"sp_ji_dang_hit": return 16
			"sp_ji_xian_strip": return 16 + _hostility(view, own, int(d.target)) * 8
			"sp_ji_xian_gear": return 13 + _hostility(view, own, int(d.target)) * 9
			_: return 9 if action != "pass" else 0
	if d.kind == "pc_native_sp_chargeback_choice":
		match action:
			"sp_charge_qu_hit", "sp_charge_jian_hit": return 4 + hostile * 18
			"sp_charge_jie_pick": return -100 if op.get("selected", false) else 3 + hostile * 13
			"sp_charge_jie_card": return -100 if op.get("selected", false) else maxi(3, 30 - keep)
			"sp_charge_jie_use", "sp_charge_jie_aim": return 40
			"sp_charge_jian_reset": return 18
			_: return 1 if action != "pass" else 0
	if d.kind == "pc_native_sp_trial_choice":
		match action:
			"sp_trial_gain": return 13
			"sp_trial_cost": return 25 - keep
			"sp_trial_backs": return 28 - keep
			"sp_trial_fen_take": return 17
			"sp_trial_fen_swap": return -3
			"sp_trial_shou_begin": return 6 + _hostility(view, own, int(d.target)) * 12
			"sp_trial_strategy": return 16 + int((int(d.turn if d.has("turn") else view.get("turn", 0)) + int(own.id)) % 2 == int(op.index))
			"sp_trial_lie_toggle": return -100 if op.get("selected", false) else hostile * 12 + 1
			"sp_trial_lie_start": return 28
			"sp_trial_lie_discard": return 20 + keep
			_: return 0
	if d.kind == "pc_native_sp_kinship_choice":
		match action:
			"sp_kin_chen_peer": return 10 - _hostility(view, own, int(d.target)) * 13
			"sp_kin_xu_begin": return 15 if int(op.get("count", 1)) < int(own.hp) else -15
			"sp_kin_zhen_hit": return 20 + hostile * 15 if seat != int(own.id) else -100
			"sp_kin_shu_peer": return 4 + hostile * 13
			"sp_kin_mo_use": return 20 + hostile * 6 - keep
			"sp_kin_zhen_pay": return 15 - keep
			"sp_kin_xu_gift": return 13 - hostile * 4
			_: return 8 if action != "pass" else 0
	if d.kind == "pc_native_sp_grant_choice":
		match action:
			"sp_grant_peer": return maxi(1, 20 + (1 if op.skill == "sp_duwu" else -1) * hostile * 10)
			"sp_grant_printed": return 18
			"sp_grant_as_sha": return 9 + hostile * 10
			"sp_grant_du_pick": return -100 if op.get("selected", false) else 7 - keep
			"sp_grant_du_hit": return 25 + hostile * 12
			"sp_grant_ao_use": return 30
			"sp_grant_bi_mark": return 7 - keep
			"sp_grant_bi_throw": return 30 - keep
			_: return 1 if action != "pass" else 0
	if d.kind == "pc_native_sp_view_as_choice":
		match action:
			"sp_view_pay": return maxi(2, 18 - keep)
			"sp_view_throw": return 25 - keep
			"sp_view_take": return 10 + keep
			_: return 0
	if d.kind == "pc_native_sp_phase_choice":
		match action:
			"sp_phase_mu_discard": return hostile * 12
			"sp_phase_mu_take": return 10 + hostile * 9
			"sp_phase_mei_cost": return 2 + _hostility(view, own, int(d.target)) * 15 - keep
			"sp_phase_xue_pick": return -100 if op.get("selected", false) else 22 - keep
			"sp_phase_xue_show": return 20
			"sp_phase_hu_damage", "sp_phase_hu_both": return 10 + hostile * 15
			"sp_phase_hu_cost": return 7 - keep
			"sp_phase_hu_distance": return 4
			_: return 0
	if d.kind == "pc_native_sp_posts_choice":
		match action:
			"sp_posts_card": return -100 if op.get("selected", false) else 15 - keep
			"sp_posts_mail_target": return -100 if op.get("selected", false) else 15 - hostile * 9
			"sp_posts_send": return 35
			"sp_posts_draw": return 20 - hostile * 12
			"sp_posts_cap": return 9 + hostile * 6
			"sp_posts_zhou_pay": return maxi(2, 19 - keep)
			"sp_posts_zhou_target": return maxi(1, 18 + hostile * 6)
			"sp_posts_predict": return 20 if op.get("prediction", "") == "sha" else 11
			"sp_posts_top_take": return 20 + keep
			"sp_posts_allocate": return 30 if int(op.target) == int(own.id) else 12 - hostile * 6
			_: return 8 if action != "pass" else 0
	if d.kind == "pc_native_sp_recon_choice":
		match action:
			"sp_recon_name": return 10 + (5 if op.get("declared", "") == "sha" else 0)
			"sp_recon_set", "sp_recon_tong_pay": return 17 - keep
			"sp_recon_ambush": return 9 + _hostility(view, own, int(d.target)) * 8
			"sp_recon_ben_pick": return -100 if op.get("selected", false) else (14 - keep if _hostility(view, own, int(d.target)) > 0 else -4)
			"sp_recon_ben_commit": return 40
			"sp_recon_peer": return 10 + hostile * 9
			_: return 9 if action != "pass" else 0
	if d.kind == "pc_native_sp_targets_choice":
		match action:
			"sp_tgt_peer": return 10 + hostile * 8
			"sp_tgt_wei_cost": return 25 - keep - _hostility(view, own, int(d.target)) * 12
			"sp_tgt_pick": return -100 if op.get("selected", false) else hostile * 11 + 2
			"sp_tgt_append": return 35
			"sp_tgt_she_add": return hostile * 13
			"sp_tgt_she_remove": return -hostile * 13
			"sp_tgt_can_cancel": return 20
			"sp_tgt_bing_strip": return 8 if int(view.players[int(op.target)].hand_count) > int(view.players[int(op.target)].hp) else 0
			"sp_tgt_bing_draw": return 9 if hostile < 0 else 2
			"sp_tgt_bing_give": return -_hostility(view, own, int(d.target)) * 8 - keep
			"sp_tgt_zhi_take": return 23 + keep
			_: return 8 if action != "pass" else 0
	if d.kind == "pc_native_sp_edict_choice":
		match action:
			"sp_ed_jian_id": return 100 - keep
			"sp_ed_toggle": return -100 if op.get("selected", false) else 28 - keep
			"sp_ed_commit": return 90
			"sp_ed_tushe": return 24
			"sp_ed_peer": return 5 + (-hostile if d.effect == "sp_yongdi" else hostile) * 14
			_: return 0
	if d.kind == "pc_native_sp_links_choice":
		match action:
			"sp_link_peer": return 11 + hostile * 8
			"sp_link_card": return 100 - keep if d.stage == "lian_card" else 23 - keep
			"sp_link_claim": return 23
			"sp_link_lian_return": return 18 - keep
			"sp_link_lian_draw": return 11
			"sp_link_tan_exclude": return 10 + 12 * _hostility(view, own, int(d.source))
			"sp_link_tan_free": return 12
			"sp_link_qian": return 18 if op.get("category") == "basic" else 10
			_: return 0
	if d.kind == "pc_native_sp_policy_choice":
		match action:
			"sp_pol_kind": return 22 if op.get("kind_name") == "basic" else 11
			"sp_pol_recast": return 21 - keep
			"sp_pol_du_draw": return 26
			"sp_pol_du_strip": return 16 - keep + _hostility(view, own, int(d.source)) * 19
			"sp_pol_pick": return -100 if op.get("selected", false) else 21 - keep
			"sp_pol_gong_pay": return 90
			"sp_pol_gong_peer": return hostile * 12
			"sp_pol_gong_name": return 17 if op.get("card_name") == "sha" else 14
			_: return 14 if action != "pass" else 0
	if d.kind == "pc_native_sp_chambers_choice":
		match action:
			"sp_room_toggle": return -100 if op.get("selected", false) else 33 - keep
			"sp_room_store": return 19
			"sp_room_hit": return 14 * hostile - 6
			"sp_room_chou_peer": return hostile * 12 + 5
			"sp_room_show": return 17
			"sp_room_prevent":
				return 25 - _hostility(view, own, int(d.source)) * 14
			"sp_room_give": return 24 - keep
			_: return 14 if action != "pass" else 0
	if d.kind == "pc_native_sp_field_choice":
		match action:
			"sp_field_peer":
				return 11 + (-hostile if op.skill in ["sp_tongqu", "sp_tunjun"] else hostile) * 13
			"sp_field_rank": return 1 if int(op.get("rank", 0)) == 1 + ((int(view.get("turn", 0)) + int(own.id) * 3) % 13) else 0
			"sp_field_canal_id": return 28 - keep
			"sp_field_category": return 18 if op.get("category") == "trick" else 13
			"sp_field_move": return 12
			"sp_field_wan": return 30 - hostile * 40
			_: return 2 if action != "pass" else 0
	if d.kind == "pc_native_sp_legacy_choice":
		match action:
			"sp_leg_peer":
				if d.stage == "play_peer":
					return 100 + clampi(-hostile if d.effect == "sp_wuyuan" else hostile, -9, 9) * 10
				return 9 + (hostile if d.effect in ["sp_hongyi", "sp_guolun", "sp_yechou"] else -hostile) * 10
			"sp_leg_trade":
				return 12 - keep + (10 if int(held.get("rank", 0)) < int(d.get("shown", {}).get("rank", 0)) else 0)
			"sp_leg_wy_id": return 100 - keep
			"sp_leg_biao_store": return 28 - keep
			"sp_leg_mercy": return 16 - hostile * 11
			"sp_leg_invoke": return 24
			_: return 1 if action != "pass" else 0
	if d.kind == "pc_native_sp_ward_choice":
		match action:
			"sp_ward_open", "sp_ward_blade_spend": return 24 - keep
			"sp_ward_toggle": return -100 if op.get("selected", false) else 23 - keep
			"sp_ward_target":
				return 8 + (hostile if d.effect != "sp_zengdao" else -hostile) * 12
			"sp_ward_pin": return 22
			"sp_ward_whirl": return 7 + hostile * 10
			"sp_ward_blade_next": return 16 if int(own.hp) > 2 else 90
			"sp_ward_dance_next": return 100
			_: return 0
	if d.kind == "pc_native_sp_supply_choice":
		match action:
			"sp_sup_card": return -100 if op.get("selected", false) else (100 - keep if d.stage == "qu_pick" else 38 - keep)
			"sp_sup_peer": return 2 - hostile * 11
			"sp_sup_jun": return 20 if int(d.source) == int(own.id) else 12 - _hostility(view, own, int(d.source)) * 8
			"sp_sup_ding":
				var foe: int = _hostility(view, own, int(op.target))
				return 80 + 5 * clampi(foe, -10, 10)
			"sp_sup_ding_return": return 12 if int(own.hp) > 2 else -2
			"sp_sup_qu_peer": return -100 if op.get("selected", false) else -15 * hostile + 5
			"sp_sup_jun_commit", "sp_sup_qu_next": return 100
			"sp_sup_qu_commit": return 18
			"sp_sup_up", "sp_sup_down":
				var seen := 0
				for face: Dictionary in view.hand:
					seen += int(face.rank) - 7
				return 22 if (seen >= 0) == (action == "sp_sup_down") else 3
			_: return 6 if action != "pass" else 0
	if d.kind == "pc_native_sp_tactics_choice":
		match action:
			"sp_tac_qing_draw": return 24
			"sp_tac_qing_swap": return -hostile * 8
			"sp_tac_ji_peer": return -100 if op.get("selected", false) else 6 + hostile * 4
			"sp_tac_ji_start": return 16
			"sp_tac_ji_yes", "sp_tac_ji_no":
				var probable := int(view.players[int(d.source)].hand_count) >= 2 + int(own.id) % 2
				return int(probable == (action == "sp_tac_ji_yes"))
			_: return 8 if action != "pass" else 0
	if d.kind == "pc_native_sp_momentum_choice":
		match action:
			"sp_mom_rage", "sp_mom_sha": return 12 + hostile * 10
			"sp_mom_basic": return (14 + hostile * 10) if op.effective == "sha" else 18 if op.effective == "tao" else -1
			"sp_mom_draw": return 8
			_: return 0
	if d.kind == "pc_native_sp_parcel_choice":
		match action:
			"sp_parcel_pen_id": return 21 - keep
			"sp_parcel_pen_set": return 7 + hostile * 8
			"sp_parcel_pen_pay": return 25 - keep if int(own.hp) <= 2 else 8 - keep
			"sp_parcel_pen_loss": return 2 if int(own.hp) > 2 else -12
			"sp_parcel_xia_give": return 2 + hostile * 4 + int(view.players[int(op.target)].hand_count) - int(own.hand_count)
			"sp_parcel_kuan": return 4 - hostile * 7 + (4 - int(view.players[int(op.target)].hp))
			"sp_parcel_toggle":
				if op.get("selected", false):
					return -100
				return 10 - keep if d.get("stage") == "xia_reveal" else 24 - keep
			"sp_parcel_song_end": return 90
			"sp_parcel_show_end": return 6 if int(own.hand_count) > 1 else 20
			"sp_parcel_take_shown", "sp_parcel_take_hidden":
				return int(op.get("declared_count", 0))
			_: return 0
	if d.kind == "pc_native_sp_raid_choice":
		match action:
			"sp_raid_beipeer": return 80 + clampi(hostile, -9, 9) * 6 - mini(15, int(view.players[int(op.target)].hand_count))
			"sp_raid_beihand", "sp_raid_beizone": return 25 + keep
			"sp_raid_beiaward": return -hostile * 10
			"sp_raid_niuse": return 10 + _hostility(view, own, int(d.target)) * 12 - keep
			"sp_raid_mark": return 10 + hostile * 10
			"sp_raid_plus": return 16
			"sp_raid_take": return 12
			"sp_raid_backwater": return 22 if int(view.players[int(d.target)].hp) <= 2 else 11
			"sp_raid_gift": return -hostile * 6 - keep
			_: return 15 if action != "pass" else 0
	if d.kind == "pc_native_sp_accord_choice":
		match action:
			"sp_acc_peer":
				if op.skill == "sp_xuewei":
					return -hostile * 15 + (int(own.hp) - int(view.players[int(op.target)].hp)) * 2
				return 15 - hostile * 8 + int(view.players[int(op.target)].hand_count)
			"sp_acc_lie": return 20 - keep
			_: return 0
	if d.kind == "pc_native_sp_talisman_choice":
		match action:
			"sp_zhen_spade", "sp_zhen_heart":
				var shown: Dictionary = d.get("shown", {})
				var foe := _hostility(view, own, int(d.target))
				if d.get("effect") == "sp_zhenyi" and shown.has("suit") and foe != 0:
					return 11 if (foe > 0) == (action == "sp_zhen_spade") and (shown.suit != "spade" or action == "sp_zhen_heart") else -2
				return -2
			"sp_dian_sort": return 17 + keep
			"sp_dian_finish": return 0
			_: return 17 if action != "pass" else 0
	if d.kind == "pc_native_sp_judgment_choice":
		match action:
			"sp_j_zhou_id": return 100 - keep
			"sp_j_huan_replace": return 33 - keep
			"sp_j_pick_id": return -100 if op.get("selected", false) else 33 - keep
			"sp_j_zhou_peer": return 7 + hostile * 7
			"sp_j_pick_peer": return -100 if op.get("selected", false) else -hostile * 8 - 1
			"sp_j_commit": return 100
			"sp_j_huan": return 13 if _hostility(view, own, int(d.target)) < 0 and int(own.hand_count) > 2 else -1
			"sp_j_take_rice": return 18 - keep if d.get("stage") == "bu_rice" else -1
			_: return 25 if action != "pass" else 0
	if d.kind == "pc_native_sp_tempo_choice":
		match action:
			"sp_t_peer": return 18 + hostile * 5 if d.effect != "sp_jimeng" or int(own.hp) <= 2 else -5
			"sp_t_give", "sp_t_pick": return -100 if op.get("selected", false) else 60 - keep
			"sp_t_pay": return 120
			"sp_t_tun": return 80
			"sp_t_guanwei": return 36 - keep - _hostility(view, own, int(d.target)) * 21
			"sp_t_tide_up", "sp_t_tide_down":
				var upward := ((int(view.get("turn", 1)) * 7 + int(own.id) * 316 + int(d.source) * 17) % 11) < 6
				return int((action == "sp_t_tide_up") == upward)
			_: return 20 if action != "pass" else 0
	if d.kind == "pc_native_sp_blood_choice":
		match action:
			"sp_b_xian": return -hostile * 10 + int(view.players[int(op.target)].hp)
			"sp_b_liang_self": return 11
			"sp_b_liang_peer": return 16 - 9 * hostile
			"sp_b_zhen": return 10 + _hostility(view, own, int(d.target)) * 8 - keep
			"sp_b_attack": return 13 + 7 * hostile
			"sp_b_jian_red", "sp_b_jian_black": return 12
			"sp_b_jian_basic", "sp_b_jian_trick", "sp_b_jian_equip": return 18
			"sp_b_jian_give": return 40 - hostile * 9
			"sp_b_chou": return 26
			"sp_b_chou_peer": return 30 + (hostile if d.get("stage") == "chou_black" else -hostile) * 11
			_: return 10 if action != "pass" else 0
	if d.kind == "pc_native_sp_stock_choice":
		match action:
			"sp_p_xun_start": return 35
			"sp_p_xun_choose": return 100 - int(op.card) % 4
			"sp_p_bi": return 18 if own.hand_count >= 4 and int(own.hp) < 3 else -4
			"sp_p_tun": return 26
			"sp_p_pick":
				return -100 if op.get("selected", false) else (40 - keep if d.effect != "sp_tunchu" or own.hand_count >= 5 else -6)
			"sp_p_commit": return 110
			"sp_p_drop": return (30 - hostile * 13) if d.effect == "sp_shuliang" else 50
			"sp_p_jue_self": return 60 if own.hand_count + 2 < int(own.max_hp) else 12
			"sp_p_jue_gift": return 25 - 10 * hostile
			"sp_p_wang": return 13 - 5 * hostile
			"sp_p_li_draw": return 20 if int(op.target) == int(own.id) else 0
			_: return 0
	if d.kind == "pc_native_sp_hand_choice":
		match action:
			"sp_h_chong_take": return 15 + 4 * hostile
			"sp_h_hun_cost", "sp_h_pick", "sp_h_yuan_equip":
				return -100 if op.get("selected", false) else 70 - keep
			"sp_h_hun_peer": return 10 + hostile * 4 + int(view.players[int(op.target)].hand_count) * 3
			"sp_h_commit": return 160
			"sp_h_wei_sha": return 100
			"sp_h_wei_discard": return 100 - keep
			"sp_h_li_pick": return -100 if op.get("selected", false) else (18 - hostile * 9)
			"sp_h_yuan_peer": return 16 - hostile * 6
			"sp_h_yuan_victim": return 19 + hostile * 6
			"sp_h_po_draw": return 34
			"sp_h_po_damage": return 19
			_: return 20 if action != "pass" else 0
	if d.kind == "pc_native_sp_contest_choice":
		match action:
			"sp_cmp_tian": return 18 if own.hand_count <= 2 else 8
			"sp_cmp_pick":
				if op.get("selected", false):
					return -100
				return 55 - keep if String(op.skill) != "sp_qianya" or own.hand_count >= 4 else -5
			"sp_cmp_commit": return 160
			"sp_cmp_mi_recv", "sp_cmp_qian_give": return 18 - hostile * 6
			"sp_cmp_mi_rival": return 26 + hostile * 5
			"sp_cmp_target", "sp_cmp_gu_pick":
				if op.get("selected", false):
					return -100
				var high := 0
				for card: Dictionary in view.hand:
					high = maxi(high, int(card.rank))
				return 24 + hostile * 4 if high >= 9 else -4 + hostile
			"sp_cmp_gu_lock": return int(held.get("rank", 0)) * 7 - keep
			"sp_cmp_ci_rank", "sp_cmp_ci_extra": return 80
			"sp_cmp_gu_draw": return 70 - hostile * 20
			"sp_cmp_gu_discard": return 59 - keep
			_: return 0
	if d.kind == "pc_native_sp_exchange_choice":
		if action.begins_with("sp_ex_zone_"):
			return 25 if action.begins_with("sp_ex_zone_remove_") else 12
		match action:
			"sp_ex_one": return 100 - keep
			"sp_ex_multi": return -100 if op.get("selected", false) else 60 - keep
			"sp_ex_many_done": return 200
			"sp_ex_peer":
				var social := String(op.skill) in ["sp_ziyuan", "sp_fuman"]
				# The prior activation is already committed to an offer. Finish
				# its deterministic choice instead of repeating cancel/reopen.
				var bias := -hostile if social else hostile
				return 50 + bias * 5
			"sp_ex_jue_pay":
				return 60 - keep + (10 if held.get("type", "") == "sha" else 0)
			"sp_ex_kang_draw":
				return 10 if int(op.target) == int(own.id) else -9 * hostile
			"sp_ex_kang_give": return 80 - keep
			"sp_ex_kang_wear": return 35
			"sp_ex_you_peer": return 25 + 2 * hostile
			"sp_ex_you_drop": return 20
			_: return 0
	if d.kind == "pc_native_sp_strike_choice":
		match action:
			"sp_fen_bill": return 100 - keep
			"sp_fen_peer": return 50 + 5 * hostile
			"sp_extra_pick":
				return -100 if op.get("selected", false) else 20 * hostile - 1
			"sp_extra_commit": return 200
			"sp_mou_draw": return 21
			"sp_mou_offer_discard": return 12 * hostile
			"sp_strike_zone": return 26 if String(op.zone_move).begins_with("remove_") else 12
			"sp_kuang_equip": return 30
			"sp_kuang_discard": return 24
			"sp_xiao_pay":
				return 12 * _hostility(view, own, int(d.get("target", -1))) - keep
			"sp_xiao_yield": return 60 - keep
			"sp_xiao_hit": return 4
			"sp_xing_take", "sp_jili_draw": return 35
			_: return 0
	if d.kind == "pc_native_shanjia_choice":
		match action:
			"commit": return 200
			"shanjia_pay":
				if op.get("selected", false):
					return -100
				var family := String(C.definition(held.get("type", "")).get("kind", ""))
				return 100 - keep + (26 if family in M.SLOTS else 0)
			"shanjia_sha": return 10 * hostile - 1
			_: return 0
	if d.kind == "pc_native_majun_choice":
		match action:
			"pass": return 0
			"jing_pay": return 120 - keep
			"qiao_discard": return 5
			"qiao_give":
				return 16 if view.players.any(func(peer: Dictionary) -> bool:
					return peer.alive and int(peer.id) != int(own.id) and _hostility(view, own, int(peer.id)) < -1) else 2
			"qiao_pick": return -100 if String(op.get("label", "")).begins_with("已选") else 90 - keep
			"qiao_commit": return 300
			"choose_peer": return 40 - hostile * 5
		return 0
	if d.kind == "pc_native_zhengjing_choice":
		match action:
			"book_targets": return 30
			"book_toggle": return 16
			"book_back": return -30
			"choose_peer": return 10 + hostile * 4
		return 0
	if d.kind == "pc_native_yufeng_choice":
		match stage:
			"wind_targets":
				return 7 if action == "wind_finish" else hostile * 4
			"book_cost":
				return 0 if action == "pass" else (78 - keep if own.get("armor", {}).is_empty() else 20 - keep)
			"book_target":
				if action == "pass":
					return -2
				return 19 - 6 * hostile - (11 if not view.players[int(op.target)].get("armor", {}).is_empty() else 0)
		return 0
	if d.kind == "pc_native_shanli_choice":
		if action == "pass":
			return 0
		if stage == "jing_target":
			return 10 + hostile
		if action == "jing_mark":
			var face: Dictionary = op.get("shown", {})
			return 18 + (7 if face.get("type") in ["tao", "wuxie", "sha"] else 0)
		if stage == "shan_target":
			return 40 - hostile * 4
		return 17
	if d.kind == "pc_native_divine_tempest_choice":
		match action:
			"pass", "wave_finish", "thunder_end": return 0
			"star_sort", "star_keep_order": return 40
			"star_target", "rain_target", "silence_target": return hostile * 10 + (6 if int(op.target) != int(own.id) else -20)
			"star_show_hand", "star_show_top": return 10
			"wave_hand": return -3 * int(own.hand_count)
			"wave_equip": return -8 * int(not own.get("armor", {}).is_empty()) - 5 * int(not own.get("weapon", {}).is_empty())
			"wave_judge": return 8
			"wave_target": return hostile * 10
			"thunder_choose": return 16 + hostile
			"thunder_lock": return 8 if int(own.hp) > 1 else 4
			"thunder_hit": return -20
			"return_invoke": return 8 if int(own.hp) == 1 else -20
		return -5 if stage == "star_edit" else 1
	if d.kind in ["pc_native_mougong_shu_choice", "pc_native_mougong_caopi_choice", "pc_native_mougong_archer_choice"]:
		return _mougong_next_score(view, d, own, op, keep, hostile)
	if d.kind == "pc_native_mougong_armor_choice":
		return _mougong_armor_score(view, d, own, op, keep, hostile)
	if d.kind in ["pc_native_mougong_disclose_choice", "pc_native_mougong_govern_choice", "pc_native_mougong_renqi_choice",
			"pc_native_mougong_daobing_choice", "pc_native_mougong_liuli_choice", "pc_native_mougong_liubei_choice",
			"pc_native_mougong_xunyu_choice", "pc_native_mougong_zhugeliang_choice", "pc_native_mougong_jiangwei_choice",
			"pc_native_mougong_shangxiang_choice", "pc_native_mougong_crowd_choice", "pc_native_mougong_martial_choice",
			"pc_native_mougong_cooperation_choice", "pc_native_mougong_sunce_zhurong_choice", "pc_native_mougong_tianxiang_qingjian_choice", "pc_native_mougong_deck_choice", "pc_native_mougong_jiaxu_choice", "pc_native_mougong_movement_choice", "pc_native_mougong_phase_choice", "pc_native_mougong_strike_choice", "pc_native_mougong_commitment_choice", "pc_native_divine_choice", "pc_native_divine_rage_choice", "pc_native_divine_dragon_choice", "pc_native_divine_awakening_choice", "pc_native_divine_court_choice", "pc_native_divine_diplomacy_choice", "pc_native_divine_campaign_choice", "pc_native_divine_raiders_choice"]:
		return _mougong_choice_score(view, d, own, op, keep, held, hostile)
	if d.kind == "pc_native_mougong_ganning_choice":
		return _mougong_ganning_score(view, d, own, op, keep, hostile)
	if d.kind in ["pc_native_shi_zhouyu_choice", "pc_native_shi_xiaoqiao_choice", "pc_native_shi_heqi_choice",
			"pc_native_shi_zhaoyun_choice", "pc_native_mougong_tong_choice", "pc_native_mougong_strategy_choice"]:
		return _phase_hero_choice_score(view, d, own, op, keep, held, hostile)
	if d.kind not in ["pc_native_shi_huanjie_choice", "pc_native_shi_dengai_choice",
			"pc_native_shi_zhonghui_choice", "pc_native_shi_sunchen_choice",
			"pc_native_shi_chengpu_choice", "pc_native_shi_caozhen_choice", "pc_native_shi_chenqun_choice"]:
		return null
	if action == "pass":
		if stage == "ni_collect":
			return 0
		return 0 if stage in ["gong_peer", "ji_cost", "du_peer", "bi_peer", "si_offer", "ding_peer", "fa_choice"] else -1000
	match stage:
		"gong_peer":
			return 6 + (int(view.players[seat].hand_count) - int(own.hand_count)) * max(2, hostile)
		"zheng_confirm":
			return 30
		"qice_cast":
			match String(op.effective):
				"wuzhong":
					return 23
				"juedou":
					return 16 + hostile + (17 if view.players[seat].hp == 1 else 0)
				"nanman", "wanjian":
					return 11 + op.targets.reduce(func(total: int, s: int) -> int: return total + _hostility(view, own, s), 0)
				"shunshou":
					return 17 + hostile
				"guohe":
					return 9 + hostile
				"taoyuan":
					return 6 - op.targets.reduce(func(total: int, s: int) -> int:
						return total + (_hostility(view, own, s) if int(view.players[s].hp) < int(view.players[s].max_hp) else 0), 0)
				_:
					return -5
		"tun_amount":
			return 12 + int(op.amount)
		"tun_peers":
			return 14 if action == "commit" else 33 if seat == int(own.id) else 14 - hostile
		"ji_cost":
			return 20 - keep if seat == int(own.id) else 18 + hostile
		"ji_targets":
			return 12 if action == "commit" else 14 + hostile
		"si_amount":
			return 50 - absi(int(op.amount) - (3 if int(own.hp) >= 3 else 2)) * 6
		"ni_pay":
			return 80 if action == "commit" else 40 - keep
		"ni_collect":
			return 14 - keep if hostile < 0 else -10
		"lu_fire":
			return hostile
		"du_peer", "ding_peer":
			return 18 - hostile
		"bi_peer":
			var hurt := int(d.target)
			if hurt != int(own.id) and _hostility(view, own, hurt) > 0:
				return -30
			return 30 - maxi(0, int(view.players[seat].hand_count) - int(view.players[seat].hp)) * 8
		"bi_pay", "si_discard", "fa_pay":
			return 50 - keep
		"si_offer":
			return 20
		"si_assign":
			return 15 + hostile
		"si_finish":
			return 18 + hostile if action == "burn_pile" else 20
		"fa_choice":
			return 15 - hostile * 2 if action == "draw" else 13 + hostile * 2
	return 0


static func _mougong_ganning_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int, hostile: int) -> int:
	if op.action == "pass":
		return -1000
	match String(d.stage):
		"qixi_peer":
			return 25 + hostile * 2
		"qixi_guess":
			# Check public discards, not the opponent's concealed hand.
			var unavailable := 0
			for event: Dictionary in view.get("events", []):
				if event.kind == "discard" and event.get("shown", {}).get("suit") == op.guess:
					unavailable += 1
			return 25 - unavailable
		"qixi_retry":
			return 30 if op.action == "invoke" else 0
		"qixi_strip":
			return 23 if op.action == "hidden" else (38 if op.action == "remove_judgment" and hostile < 0 else 30)
		"fen_cards":
			return 38 if op.action == "commit" else 96 - keep
		"fen_peer":
			return 28 - hostile + 6 * int(op.target == own.id)
		"fen_defend":
			var harmful: bool = d.get("trick") in ["nanman", "wanjian", "juedou", "shunshou", "guohe", "huogong", "bingliang", "lebu"]
			if op.action == "fen_cancel":
				return 35 if harmful and (hostile < 0 or int(op.target) == int(own.id)) else -5
			return 12
	return 0


static func _mougong_choice_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int, held: Dictionary, hostile: int) -> int:
	var action := String(op.action)
	var stage := String(d.stage)
	if action == "pass":
		return -200 if stage in ["fan_peer", "fan_commit", "fan_claim", "zhi_cards", "mou_qi_equip", "mou_qi_target", "zhen_peer", "zhen_pay", "rd_cards", "rd_peer", "jg_victim"] else 0
	match stage:
		"shen_pairs":
			return 14 if action == "commit" else (17 if op.effective == "jd" else -3)
		"shen_strikes":
			return 10 + hostile * 8
		"zi_offer":
			return 40
		"qb_cost":
			return 16 if action == "commit" else 17 - keep
		"qb_phases":
			return 19 if op.effective == "draw" else (17 if op.effective == "discard" else 6)
		"qb_steal":
			return 9 if action == "commit" else 10 + hostile * 5
		"qb_move", "qb_benefit":
			return 8 - hostile * 5
		"tamo_choose":
			if action == "commit":
				return 30
			if int(d.get("selected_target", -1)) == int(op.target):
				return -10
			return -5 if int(d.get("selected_target", -1)) < 0 else 12
		"wuling_order":
			return {"crane": 25, "deer": 20, "bear": 15, "monkey": 14, "tiger": 13}.get(op.effective, 9)
		"wuling_monkey":
			return 12 + hostile * 5
		"youyi_park":
			return 23
		"dingzhou_pay":
			# This route was evaluated before entering; finish the disjoint
			# selection instead of canceling a partially affordable exchange.
			return maxi(1, 100 - keep)
		"zhimeng_peer":
			var peer: Dictionary = view.players[int(op.target)]
			return (int(peer.hand_count) - int(own.hand_count)) * 8 + hostile * 4
		"liu_camp_peer":
			return 5 + hostile * 7
		"cuike_peer":
			return 8 + hostile * 9
		"cuike_strip":
			return 20 if action == "remove_weapon" else 10
		"cuike_big":
			return 18
		"zhanhuo_peers":
			return 16 if action == "commit" else 7 + hostile * 8
		"zhanhuo_fire":
			return 24 + hostile * 8
		"duorui_slot":
			return 19 if op.effective == "defensive_mount" else (13 if op.effective == "offensive_mount" else 8)
		"duorui_skill", "zhiti_restore":
			return 18
		"poxi_pick":
			return 30 if action == "commit" else (22 if int(op.target) != int(own.id) else 15 - keep)
		"gan_camp_peer":
			return hostile * 6 + int(view.players[int(op.target)].hand_count) - 3
		"powei_branches":
			return 10 + hostile * 8 if action == "powei_damage" else 16
		"powei_card":
			return 13 - keep
		"pinghe_card":
			return 30 - keep
		"pinghe_peer":
			return 19 - hostile * 9
		"dinghan_edit":
			return 12 if op.effective in ["shandian", "lebu", "guohe", "juedou", "huogong", "nanman", "wanjian"] and String(op.get("label", "")).begins_with("记录") else -4
		"shenzhu_branch":
			return 27 if action == "shenzhu_three" and int(own.hand_count) <= 2 else (18 if action == "shenzhu_one" else 14)
		"jilve_choose":
			return 17 + int(op.get("amount", 0)) if action == "jilve_draw" else 22
		"lianpo_choose":
			return 25 if action == "lianpo_turn" else 20
		"huishi_again":
			return 22
		"huishi_reward":
			if action == "huishi_choose_gift":
				for p: Dictionary in view.players:
					if (p.alive and int(p.id) != int(own.id) and _hostility(view, own, int(p.id)) < -4
							and int(p.hand_count) + 2 < int(own.hand_count)):
						return 24
			return 22 if action == "huishi_keep" else 12
		"huishi_gift", "tianyi_peer", "endow_awake":
			return 18 - hostile * 9 + (4 if int(op.target) == int(own.id) else 0)
		"zuoxing_name":
			return 16 if op.effective == "wuzhong" else 10
		"zuoxing_target":
			return 19 if op.effective == "wuzhong" else 8 + hostile * 6
		"dragon_strip":
			return 14 if action == "remove_weapon" else 8
		"fen_hands":
			return 20 - keep
		"hun_peer":
			return 30 + hostile * 6
		"gui_offer", "shelie_offer":
			return 20
		"gui_cards":
			return 14 if action == "remove_weapon" else (13 if action == "remove_armor" else 7)
		"shelie_pick", "stars_pile":
			return 20 + keep
		"stars_hand":
			return 9 if action == "commit" else 12 - keep - int(d.get("selected_count", 0)) * 3
		"weather_peer":
			if action == "commit":
				return 17
			return 10 + hostile * 9 if d.effect == "shen_kuangfeng" else 10 - hostile * 9
		"weather_star":
			return 20 - keep
		"yeyan_peer":
			return 15 if action == "commit" else 5 + hostile * 10
		"yeyan_amount":
			return 20 if int(op.amount) == 1 else 18 - int(op.amount)
		"yeyan_cost":
			return 20 if action == "commit" else 16 - keep
		"qin_offer":
			var score := 0
			for peer: Dictionary in view.players:
				if peer.alive and (action != "qin_heal" or int(peer.hp) < int(peer.max_hp)):
					var relation := _hostility(view, own, int(peer.id))
					score += relation * (4 if int(peer.hp) > 1 else 9)
			return -score if action == "qin_heal" else score
		"zw_seal":
			return 16 if action == "commit" else (18 - keep - int(d.get("selected_count", 0)) * 2 if action == "select" else -9)
		"zw_effects":
			return 24 if action == "zw_draw" else (21 + hostile * 10 if action == "zw_damage" else 18)
		"hy_peer":
			var value := 18 + hostile * 12 if d.get("last_effect") == "damage" else 18 - hostile * 12
			return value - int(d.get("amount", 0)) * 6
		"hy_pay", "bq_trim":
			return 26 if action == "commit" else (18 - keep if action == "select" else -9)
		"bq_give":
			return 14 if action == "commit" else (17 - keep - hostile * 4 if action == "select" else -9)
		"bq_adjust":
			return 22 if int(d.get("amount", 0)) > int(own.hand_count) else -8
		"zc_give":
			return 14 - hostile * 10 + mini(keep, 5)
		"zc_use":
			return 10 + hostile * 7 if op.effective in ["sha", "juedou", "guohe", "shunshou", "huogong"] else 12
		"li_pick":
			return (20 + hostile * 4 + (int(d.get("amount", 1)) - int(d.get("selected_count", 0))) * 3) if action != "commit" else 20
		"li_choice":
			return 25 if action == "li_acquire" else 10
		"li_peer":
			return 19 + hostile * 6
		"zhen_mode":
			return (24 if op.effective == "both" else 13 if op.effective == "drop" else 10) + hostile * 6
		"zhen_drop":
			return int(op.get("amount", 0)) * (4 if hostile > 0 else -3)
		"zhen_move":
			return 12 - hostile * 4
		"huan_offer":
			return 9
		"huan_replace":
			var rule := String(d.get("judgment_effect", ""))
			var good: bool = held.get("suit") == "heart" if rule == "lebu" else held.get("suit") == "club" if rule == "bingliang" else C.is_red(held.get("suit", ""))
			var friend := _hostility(view, own, int(d.target)) <= 0
			return 14 - keep if good == friend else -5
		"hong_gain":
			return 9 if action == "commit" else 17 - hostile * 7
		"hong_loss":
			return 12 - hostile * 8
		"ming_peer":
			return 18 - hostile * 7
		"tu_pay":
			return 10 if action == "commit" else 18 - keep
		"tu_peer":
			return 2 if action == "commit" else 12 + hostile * 4
		"deng_peer":
			return 20 + hostile * 3
		"deng_mode":
			return 20 if op.effective == "sha" else 18 if op.effective == "equip" else (21 if int(own.hp) > 2 else -9)
		"deng_equip":
			return 18 if action == "commit" else 25
		"wan_offer":
			return hostile * 9
		"wan_pick":
			return 8 if action == "commit" else 12 - keep
		"wan_branch":
			return 12 if action == "wan_share" else 6
		"wan_gift_card":
			return keep + 5
		"wan_gift_peer":
			return 9 - hostile * 8 + 8 * int(int(op.target) == int(own.id))
		"jia_upgrade":
			return 27 if op.effective == "mou_weimu" else 15
		"qian_store":
			return 10 if action == "commit" else 14 - keep
		"qian_remove", "tian_trick":
			return 25 if op.effective in ["wuzhong", "nanman", "wanjian"] else 7
		"tian_cost":
			return 21 if action == "commit" else (16 - keep if int(own.hand_count) > 3 else -2)
		"deck_cast":
			if op.effective in ["taoyuan", "wuzhong", "wugu", "putiantongqing"]:
				return 21
			return 10 + hostile * 6
		"mou_ly_offer", "yiji_offer":
			return 18
		"deck_assign":
			if d.effect == "mou_yiji" and action == "commit":
				# Yiji can keep all drawn cards. Do that up front if accepting a
				# recipient would lose to pass, rather than select/cancel forever.
				var has_recipient: bool = view.players.any(func(peer: Dictionary) -> bool:
					return peer.alive and int(peer.id) != int(own.id) and _hostility(view, own, int(peer.id)) <= 0)
				return 20 if has_recipient else 100
			return 2 if action == "commit" else 10 + keep
		"deck_receiver":
			return -hostile * 8 + 5 * int(int(op.target) == int(own.id))
		"jing_card":
			return 20 - keep
		"jing_receiver":
			return 7 if action == "jing_none" else 13 if int(op.target) != int(own.id) else 5
		"tian_peer":
			return maxi(1, 15 - hostile * 4)
		"tian_pay":
			return maxi(1, 21 - keep)
		"tian_repay":
			return 21 - keep
		"tian_mark":
			return 8 + hostile * 8 + (10 if op.marker == "heart" else 0)
		"gang_peer":
			return 7 if action == "commit" else hostile * 9
		"qing_assign":
			return keep + 9
		"qing_receiver":
			return 10 - hostile * 7 + 4 * int(own.id == op.target)
		"jiang_extra":
			return hostile * 6 - (15 if int(own.hp) <= 1 else 4)
		"zhiba_offer":
			return 24
		"lieren_victim":
			return hostile * 9
		"juxiang_peer":
			return 10 - hostile * 5
		"coop_peer":
			return 15 + mini(7, int(view.players[int(op.target)].hand_count)) - hostile * 2
		"coop_mode":
			return 20 if op.effective == "use" else (15 if op.effective == "draw" else 10)
		"xie_targets":
			return 9 if action == "commit" else hostile * 8 + 5
		"xie_draft":
			if action != "b27_xie_group":
				return 0
			var total := 0
			for peer: int in op.targets:
				var weight := _hostility(view, own, peer)
				if weight < 0: return -1
				total += 8 * weight
			return maxi(1,total)
		"yanyu_pay":
			return maxi(1, 19 - keep)
		"yanyu_gift":
			return -hostile * 9
		"qiao_help":
			return 14 - hostile * 5 if int(d.amount) < 3 else 11 - hostile * 8
		"ws_target":
			return hostile * 6
		"yi_charge":
			return 9 + int(op.amount) if int(own.get("general_piles", {}).get("mou_hu", {}).get("count", 0)) < 3 else -1
		"yi_direction":
			return 10 if (op.effective == "defense") == (int(own.hp) <= 2) else 7
		"qiao_mode":
			return 19 if action == "qiao_charge" else 13 + hostile * 7
		"qiao_pick":
			return 12 if action == "hidden" else (8 if action == "remove_judgment" else 16)
		"lj_peer":
			return 25 if action == "commit" else (14 if int(d.get("selected_count", 0)) < 2 else -4) + hostile * 3
		"lj_material":
			return 25 if action == "commit" else maxi(1, 15 - keep)
		"zai_peer":
			return 7 if action == "commit" else (10 if hostile >= 0 else 2) + int(op.target == own.id) * 5
		"zai_answer":
			var owner: Dictionary = view.players[int(d.source)]
			return 7 if action == "zai_draw" else (21 if int(owner.hp) <= 2 and hostile <= 0 else 0) - keep
		"fan_peer", "qing_peer", "zhen_peer", "hu_redirect":
			return hostile * 8
		"lei_peer":
			return 12 + hostile * 5
		"liuli_mark_peer":
			return -hostile * 8
		"rd_cards":
			return 12 if action == "commit" else 22 - keep - int(d.get("selected_count", 0)) * 5
		"rd_peer":
			return 10 - hostile * 7
		"jg_helper":
			return 8 - hostile * 3
		"jg_victim":
			return 4 + hostile * 8
		"jg_answer":
			return 10 if action == "jg_skip" else 30 + hostile * 9
		"zw_color":
			return 25 if own.get("zhangwu_colors", []).has(op.effective) else (10 if op.effective == "black" else 5)
		"quhu_first", "quhu_second":
			return 17 + hostile * 5
		"quhu_seal":
			return 15 if action == "commit" else 23 - keep - int(d.get("selected_count", 0)) * 8
		"jm_peer":
			return (5 if int(own.hp) > 1 else -4) - hostile * 7 + int(int(op.target) == int(own.id)) * 7
		"kan_record":
			if action == "commit":
				return 28
			return 20 if op.effective == "sha" else 12 if op.effective in ["tao", "wuzhong", "wuxie"] else -1
		"kan_veto":
			return 22 if String(d.get("played_card", "")) != "tao" or _hostility(view, own, int(d.target)) > 0 else -2
		"star_top":
			return 5 if action == "commit" else -6
		"tx_pick":
			return 16 if action == "commit" else 18 + hostile * 5 - maxi(0, 5 - int(own.hp)) * 2
		"tx_reply":
			if action == "tx_give":
				return 9
			return 15 + _hostility(view, own, int(d.source)) * 8 - keep if action != "tx_spear" else 10
		"tx_material", "tx_spear_cards":
			return 14 - keep
		"beifa_pick":
			return 15 if action == "commit" else 12 + hostile * 6
		"jieyin_bind":
			return 18 - hostile * 6
		"jieyin_branch":
			return 20 if (action == "jieyin_armor") == (_hostility(view, own, int(d.target)) <= 0) else 10
		"jieyin_loot":
			return 3 if action == "commit" else 13 if action == "jieyin_take_equip" else 11
		"liangzhu_equip":
			return 10
		"xiaoji_peer":
			return hostile * 8
		"xiaoji_field":
			return 14 if action.begins_with("remove_") and action != "remove_judgment" else 6
		"jm_pay":
			var count := int(d.get("selected_count", 0))
			var threshold := int(d.get("required", 1))
			var ally := _hostility(view, own, int(d.source)) <= 0
			if not ally:
				return -5
			if action == "commit":
				return 24 if count >= threshold else -5
			return 20 - keep if count < threshold else -5
		"gui_guard":
			return 21 if int(d.get("damage_amount", 1)) >= 2 or int(own.hp) <= 2 or int(own.get("daobing", 0)) >= 6 else 11
		"fan_commit", "ren_start":
			return 30 - keep
		"ren_swap":
			var pile: Dictionary = own.get("general_piles", {}).get("mou_ren", {})
			var faces: Array = pile.get("faces", [])
			return 12 - keep if not faces.is_empty() and faces[0].type in ["shan", "tao"] else -3
		"fan_claim":
			return 2
		"fan_guess":
			if int(own.hp) <= 1 and not own.get("face_down", false) and action == "fan_flip":
				return 25
			return 10 if action == "guess_different" else 4
		"luo_anchor":
			var seen := 0
			var limit := ceili(float(_living(view)) / 2.0)
			var score := 0
			var seating: Array = view.get("seating", [])
			var anchor := int(op.target) if seating.is_empty() else seating.find(int(op.target))
			for offset in view.players.size():
				var slot := posmod(anchor + offset, view.players.size())
				var peer: Dictionary = view.players[slot if seating.is_empty() else int(seating[slot])]
				if not peer.alive or int(peer.id) == int(own.id):
					continue
				if int(peer.hand_count) > 0:
					score += 4 + _hostility(view, own, int(peer.id))
				seen += 1
				if seen >= limit:
					break
			return score
		"luo_reveal":
			var red := String(held.get("suit", "")) in ["heart", "diamond"]
			var foe := _hostility(view, own, int(d.source)) > 0
			return 20 - keep + (9 if red == foe else 0)
		"jian_initial":
			return 20 if String(op.effective) == "1" else 8
		"jian_after", "jian_remove", "qing_mark":
			return 20
		"qing_suit":
			return 12 - 3 * int(op.count)
		"qing_other_suit":
			var n := int(op.count)
			return 20 + n if n < int(d.limit) else n
		"zhi_cards":
			if action == "finish":
				return 6
			return 15 - maxi(0, keep) - 2 * int(d.get("selected_count", 0))
		"zhen_pay":
			return 24 - keep
		"zhen_draw":
			return 15 if int(op.target) == int(own.id) else 4 - hostile * 5
		"mou_qi_equip":
			return 25 if not String(op.get("label", "")).is_empty() else 15 - keep
		"mou_qi_target":
			return 14 - hostile
	return 0


static func _mougong_armor_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int, hostile: int) -> int:
	var stage := String(d.stage)
	var action := String(op.action)
	if action == "pass":
		return -1000 if stage in ["ke_pay", "ju_cards", "wei_peer"] else 0
	match stage:
		"ke_pay":
			return (25 if own.hp > 1 else -20) if action == "ke_hp" else 118 - keep
		"duo_offer":
			return 10 + hostile * 3 + (12 if int(view.players[int(op.target)].hp) <= 1 else 0)
		"xia_pay":
			var ally := _hostility(view, own, int(d.target)) < 0
			return 96 - keep + 10 * d.get("selected_cards", []).size() if ally else -15
		"yue_peer":
			return 2 - 2 * hostile
		"yue_gift":
			return 70 - keep - maxi(0, _hostility(view, own, int(d.source))) * 8
		"ku_gift":
			return 85 - keep if own.hp >= 2 and int(own.get("shield", 0)) < 4 else -20
		"ku_peer":
			return 10 - 2 * hostile
		"ju_cards":
			return 34 if action == "commit" else 91 - keep
		"ju_hurt":
			return 35 + int(own.get("shield", 0)) * 3 if action == "ju_up" else 20
		"wei_peer":
			return 15 + hostile
		"wei_pick":
			var name := String(op.label)
			return 35 + (20 if "桃" in name else 12 if "无懈可击" in name else 0)
	return 0


static func _mougong_next_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int, hostile: int) -> int:
	var action := String(op.action)
	var stage := String(d.stage)
	if action == "pass":
		return 0 if stage in ["lie_offer", "lian_offer", "gong_pay", "nie_offer"] else -1000
	match stage:
		"xuan_gift", "en_return", "jie_pay":
			return 120 - keep
		"xuan_peer":
			return 25 + hostile
		"lian_offer":
			var peers: Array = d.get("targets", [])
			var balance: int = peers.reduce(func(score: int, seat: int) -> int:
				return score + _hostility(view, own, seat) if not view.players[seat].linked and int(view.players[seat].hand_count) > 0 else score, 0)
			return int(balance) - (20 if own.hp <= 2 else 8)
		"nie_offer":
			return 100
		"song_peer":
			if d.effect == "mou_fangzhu":
				return 25 + 3 * hostile
			var t: Dictionary = view.players[int(op.target)]
			return 25 - 2 * hostile + 6 * (int(t.max_hp) - int(t.hp)) + (5 if int(t.id) == int(own.id) else 0)
		"song_power":
			match action:
				"xing_draw": return 31 - hostile
				"xing_heal": return 23 + (18 if int(view.players[int(op.target)].hp) <= 2 else 0)
				"xing_reset": return 41 if view.players[int(op.target)].get("face_down", false) else 14
				"xing_remember": return 27 if own.hp >= 2 else 9
				"fang_flip": return 34 + hostile if not view.players[int(op.target)].get("face_down", false) else -5
				"fang_reply": return 37 + hostile
				"fang_skills": return 38 + hostile
				"fang_basic": return 21 + hostile
				_: return 25 + hostile
		"song_dead":
			return view.players[int(op.target)].get("profile", {}).get("skills", []).size() * 8
		"gong_pay":
			return 66 - keep if int(own.hand_count) >= 3 else -6
		"jie_peer":
			return 18 - hostile * 2
		"jie_choice":
			var discard_pressure := 0
			for peer: int in d.get("reachers", []):
				if int(view.players[peer].hand_count) > 0:
					discard_pressure += _hostility(view, own, peer)
			var draw_value := maxi(0, int(op.amount)) * 12
			if action == "jie_backwater":
				return draw_value + discard_pressure - (14 if _hostility(view, own, int(d.source)) <= 0 else 2)
			return draw_value if action == "jie_draw" else discard_pressure
		"lie_offer":
			var suits: Array = own.get("liegong_suits", [])
			return 9 * suits.size() + hostile - 8
	return 0


static func _phase_hero_choice_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary,
		keep: int, held: Dictionary, hostile: int) -> int:
	var action := String(op.action)
	var stage := String(d.stage)
	var seat := int(op.target)
	if action == "pass":
		return -1000 if stage in ["chi_gifts", "yan_back", "he_peer", "he_spell", "qi_card", "mx_spear", "duan_peer", "ming_gift"] else 0
	match stage:
		"xiong_branch":
			return 25 if int(op.branch) == 2 else 20
		"chi_peer":
			return 14 + hostile
		"chi_gifts":
			return 95 if action == "commit" else 70 - keep
		"chi_result":
			return 20 if action == "draw_and_chain" else 10 + int(own.hp) * 3
		"yan_peer", "xian_peer":
			return 14 + hostile if stage == "yan_peer" else 16 - hostile
		"yan_back":
			return 20
		"yan_tail":
			return int(op.get("amount", 0)) * 13 if action == "draw" else 6 + hostile * 2
		"fen_choice":
			return (25 - int(d.get("amount", 0)) * 4) if action == "retain_chain" else (22 if own.hp >= 3 else 0)
		"fen_pay", "wu_fix", "mx_spear":
			return 100 - keep
		"yin_peer":
			return 15 + mini(4, int(view.players[seat].threat))
		"yin_spell":
			return 22 if String(op.ability) in ["jizhi", "paoxiao", "jie_paoxiao", "jie_kanpo", "bazhen", "mou_zhichi"] else 10
		"he_peer":
			if op.has("spell_id"):
				return 20 - hostile + (30 if String(op.ability) == own.get("replicated_skill", "") else (0 if op.ability == "shi_yinhui" else 5))
			return 20 - hostile
		"he_spell":
			return 30 if String(op.ability) == own.get("replicated_skill", "") else (0 if op.ability == "shi_yinhui" else 5)
		"qi_peer":
			return 9 + hostile if seat != int(own.id) else 14 if int(own.hand_count) > 2 else 2
		"qi_card":
			return 38 if held.get("type") == "sha" else 100 - keep if int(op.card) >= 0 else 20
		"cui_offer":
			return hostile + (18 if int(own.hand_count) >= 3 else 3) - (18 if int(op.amount) >= int(own.hp) else 0)
		"duan_peer", "ce_peer", "chui_peer":
			return 6 + hostile * 2 if hostile >= 0 else hostile * 2
		"strategy_attack", "strategy_defend":
			# Both seats score only their own offers and public state.
			var opponent: Dictionary = view.players[seat]
			var prefers_draw := int(opponent.hand_count) == 0
			var pick_second := prefers_draw if d.effect == "mou_tieji" and stage == "strategy_attack" else (
				int(own.hand_count) <= 1 if d.effect == "mou_tieji" and stage == "strategy_defend" else
				(int(view.turn) + int(own.id) + seat) % 2 == 1)
			return (20 + hostile if stage == "strategy_attack" and d.effect == "mou_tieji" else 20) + int(pick_second == (op.plan_index == 1))
		"strategy_take":
			return 30 if action == "hidden" else 35
		"ming_gift", "xian_pay":
			return (125 if stage == "ming_gift" else 68 + hostile * 2) - keep
		"ming_peer":
			return 20 - hostile
		"ming_reply":
			return (11 - _hostility(view, own, int(d.source))) if action == "lose_hp" and int(own.hp) > 2 else (18 if action == "draw" else -8)
		"po_group":
			if action == "choose_group":
				return 6 + op.targets.reduce(func(total: int, peer: int) -> int: return total + _hostility(view, own, peer), 0)
			return hostile * 2
		"po_reply":
			return (68 - keep + (25 if int(own.hp) <= 1 else 0) - hostile) if action == "give" else 14
		"po_give_peer":
			return -hostile
		"po_give_cards":
			return 1 if action == "commit" else 17 - int(keep / 10.0)
		"mx_choose":
			return 25 if action == "commit" else 72 - keep
		"mx_reply":
			if action == "use_sha":
				return 28 + hostile * 2 if int(op.card) >= 0 else 35 + hostile * 2
			if action == "spear":
				return 13 + hostile
			if action == "give":
				return 81 - keep - hostile
			return -7
	return 0


static func _sharing_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int) -> Variant:
	var action := String(op.action)
	var stage := String(d.get("stage", ""))
	var seat := int(op.target)
	var hostile := 0 if seat < 0 or seat == int(own.id) else _hostility(view, own, seat)
	match action:
		"pc_native_shi_dimeng":
			return 12 if own.hp < own.max_hp else -4
		"pc_native_xiongtu":
			return 25
		"pc_native_jiejie":
			return 11 - hostile if hostile <= 0 or seat == int(own.id) else -3
	if d.kind not in ["pc_native_shi_lusu_choice", "pc_native_shi_sunjun_choice",
			"pc_native_shi_xinxianying_choice", "pc_native_shi_chenzhi_choice"]:
		return null
	if action == "pass":
		return -1000 if stage in ["di_pair", "di_pay", "xiong_peer", "xiong_pick", "xiong_pay", "ren_peers", "ren_pay"] else 0
	match stage:
		"hao_peer":
			return 8 - hostile
		"di_pair":
			var a := int(op.targets[0])
			var b := int(op.targets[1])
			return 15 + (_hostility(view, own, a) - _hostility(view, own, b)) * (
				int(view.players[a].hand_count) - int(view.players[b].hand_count))
		"di_choice":
			return 25 - hostile if action == "draw" else 7
		"di_pay", "xiong_pay", "qing_self", "ren_pay":
			return 28 - keep
		"xiong_peer", "ren_peers":
			return 18 + hostile
		"xiong_pick":
			return 18
		"xiong_choice":
			return 24 - int(op.get("amount", 0)) * 4 if action == "damage_pay" else 11
		"jie_suit":
			var hands: Array = d.get("materials", [])
			var matching: int = hands.filter(func(face: Dictionary) -> bool: return face.suit == op.suit).size()
			if matching == 0:
				return 22
			var other := int(d.target)
			var enemy: bool = other != own.id and _hostility(view, own, other) > 0
			var attacks: int = hands.filter(func(face: Dictionary) -> bool: return face.suit == op.suit and face.type == "sha").size()
			return 16 + int(hands.size() - matching) * 5 if enemy else 13 + attacks * 11 - int(hands.size() - matching) * 5
		"qing_peer":
			return 29 if seat == int(own.id) else 12 + hostile
		"qing_strip":
			return 20 if action.begins_with("remove") else 12
		"ren_choice":
			var fellow := int(view.active) == int(own.id) or _hostility(view, own, int(view.active)) <= 0
			return (21 if fellow else 5) if action == "draw" else 14
	return 0


static func _route_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int, held: Dictionary) -> Variant:
	var action := String(op.action)
	var stage := String(d.get("stage", ""))
	if action == "pc_native_ganggeng":
		return 12 if int(own.hand_count) >= 5 else -3
	if d.kind not in ["pc_native_shi_tianfeng_choice", "pc_native_shi_huangzu_choice",
			"pc_native_shi_guoyuan_choice", "pc_native_shi_zhangyan_choice"]:
		return null
	if action == "pass":
		# Avoid cancel/reopen on an unchanged hand after starting GangGeng.
		return -1000 if stage in ["geng_cards", "geng_peer"] else 0
	var seat := int(op.target)
	var hostile := 0 if seat < 0 or seat == int(own.id) else _hostility(view, own, seat)
	match stage:
		"geng_cards":
			return 100 if action == "commit" else 30 - keep
		"geng_peer":
			return 20 - hostile
		"geng_strip", "qing_strip", "duan_recast":
			return 5 if action == "commit" else 12 + int(action.begins_with("remove_")) * 3
		"si_options":
			var against := _hostility(view, own, int(view.active)) if view.active != own.id else -12
			if action == "draw":
				return 12 - against
			if action == "beishui":
				return 25 - against if int(op.amount) == 0 else (10 - against if int(op.amount) < own.hp - 1 else -12)
			return 6 + against
		"si_target", "qing_peers":
			return 12 + hostile
		"si_pay", "fei_commit":
			return 30 - keep
		"chi_pay":
			var paid: Array = d.get("selected_cards", [])
			return 20 if action == "commit" else (26 - keep if paid.is_empty() else -2)
		"duan_offer":
			return 17
		"duan_cast":
			return 30 + hostile
		"xiu_choose":
			return 9 if action == "commit" else 22 - hostile
		"qing_choice":
			return 18 if action == "obtain" else 9
		"qing_use":
			if op.effective in ["tao", "wuzhong"]:
				return 35
			return 10 + hostile if op.effective in ["sha", "juedou", "guohe", "shunshou"] else 4
		"chen_offer":
			return 30 - _hostility(view, own, int(d.target)) * 3 if int(d.target) >= 0 else -5
		"chen_pay":
			var suits: Array = d.get("suits", [])
			return 35 + (60 if not suits.is_empty() and held.get("suit") == suits[0] else 0) - keep / 3
		"fei_route":
			var score := 2
			for peer: int in op.targets:
				score += int(view.players[peer].hand_count > 0) * _hostility(view, own, peer)
			return score
		"fei_color":
			return 5 + (5 if own.hp < own.max_hp else 0) + op.targets.size() * 2
	return 0


static func _bingshi_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int, held: Dictionary) -> Variant:
	var action := String(op.action)
	var stage := String(d.get("stage", ""))
	var seat := int(op.target)
	var peer_attitude := 0 if seat < 0 or seat == int(own.id) else _hostility(view, own, seat)
	match action:
		"pc_native_fuji_start":
			var expendable: bool = view.hand.any(func(card: Dictionary) -> bool: return _keep(card.type, own) <= 45)
			return 18 if int(own.hand_count) >= 3 and expendable else -5
		"pc_native_daozhuan":
			if d.kind == "play":
				if op.effective == "tao":
					return 17 + (8 if own.hp <= 2 else 0)
				if op.effective == "sha":
					return 8 + peer_attitude + int(op.get("nature", "") == "fire")
				return -1
			if d.kind == "rescue":
				return 30 if peer_attitude <= 0 else -10
			return 14 + (8 if own.hp <= 2 else 0)
		"pc_native_jianji":
			return 16
		"pc_native_runwei":
			return 22
	var key := String(d.effect)
	if d.kind not in ["pc_native_shi_yuji_choice", "pc_native_shi_weiyan_choice",
			"pc_native_shi_yanghong_choice", "pc_native_shi_luyusheng_choice"]:
		return null
	if action == "pass":
		# Do not re-open an unchanged play/response choice forever after
		# voluntarily entering a skill with at least one legal payment.
		var needs_first_gift: bool = stage == "fu_pick" and d.get("selected_cards", []).is_empty()
		return -1000 if needs_first_gift or stage in ["dao_pay", "jian_secret", "jian_peers"] else 0
	match key:
		"shi_fuji":
			if action == "select":
				return 19 - keep if d.get("selected_cards", []).size() < 2 else 0
			if action == "commit":
				return 14
			return 10 - peer_attitude
		"shi_daozhuan":
			return 24 + peer_attitude if seat != int(own.id) else 12 - keep
		"shi_haokua":
			if action == "hao_pay":
				if int(op.card) >= 0:
					return maxi(1, (54 if own.hp <= 2 else 40) - keep)
				return 12 if own.hp >= 3 else -40
			if action == "select":
				var pay: Array = d.get("selected_cards", [])
				return 31 - keep if pay.size() < 2 else 2
			if action == "commit":
				return 22
			var cost := int(op.get("amount", 0))
			return 23 if cost == 1 and own.hp >= 3 else (18 if cost == 0 else -50)
		"shi_kuanggu":
			match action:
				"recover": return 26 if own.hp <= 2 else 15
				"beishui": return 21 if d.stage == "gu_choice" and view.active == int(own.id) else -2
				"draw": return 18
				"discard": return 30 - keep
		"shi_yinzhan":
			return 20 + (3 if action == "remove_weapon" else 0)
		"shi_jianji":
			if action == "lock_secret":
				return 6
			if action in ["select", "lock_compare"]:
				return (8 if action == "select" and held.get("type") == "sha" else 0) + int(held.get("rank", 0))
			return 18 + peer_attitude
		"shi_yuanmo":
			if action == "draw":
				return 20 - peer_attitude
			var from := int(op.get("from", -1))
			return 4 - peer_attitude + (_hostility(view, own, from) if from >= 0 else 0)
		"shi_runwei":
			return int(op.amount) if action == "reveal_count" else 12 + int(op.amount) - peer_attitude
		"shi_shuanghuai":
			return 12 - peer_attitude if action == "prevent" else 6 - peer_attitude
	return 0


static func _shi_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int, held: Dictionary) -> Variant:
	var action := String(op.action)
	if action not in ["pc_native_shi_play", "pc_native_shi_attack_play"] and d.kind not in ["pc_native_shi_choice", "pc_native_shi_attack_choice"]:
		if action == "use" and op.effective == "mantianguohai":
			var score := 5
			for seat: int in op.get("targets", []):
				score += _hostility(view, own, seat)
			return score
		return null
	var key := String(op.skill if not String(op.skill).is_empty() else d.effect)
	var seat := int(op.target)
	var hostile := _hostility(view, own, seat) if seat >= 0 and seat != int(own.id) else 0
	var stage := String(d.get("stage", ""))
	var lost := int(own.max_hp) - int(own.hp)
	if action in ["pc_native_shi_play", "pc_native_shi_attack_play"]:
		match key:
			"shi_zhenfeng": return 40 if lost >= 2 else (11 if lost == 0 and _living(view) >= 4 else 1)
			"shi_hanzhan":
				var other: Dictionary = view.players[seat]
				return 13 + hostile - maxi(0, int(other.max_hp) - int(other.hand_count)) * 2
			"shi_jiyu": return 25 - keep
			"shi_kuangxiang":
				var other: Dictionary = view.players[seat]
				return 13 - (int(own.hand_count) - int(other.hand_count)) * 4 - hostile
	if action == "pass":
		if stage == "zhan_second":
			return -100
		return 0
	match key:
		"shi_tanfeng":
			if action == "strip":
				return 9 if own.hand_count <= 4 and _living(view) >= 4 else -2
			if action == "fire":
				return 9 if own.hp >= 2 and _living(view) >= 3 else -2
			if action == "choose_peer":
				return 3 + hostile + (4 if stage == "tan_fire_peer" and view.players[seat].hp > own.hp else 0)
		"shi_wanglie":
			return 20 if held.get("type") == "sha" else (16 if held.get("type") in ["juedou", "huogong"] else -1)
		"shi_zhenfeng":
			if action == "recover":
				return 18 + lost * 6
			if action == "rewrite_zhenfeng":
				var measures := {"": 0, "lost_hp": 1, "current_hp": 4, "living": 7}
				return 6 + int(measures[op.han]) + int(measures[op.lie])
			if action == "choose_measure":
				return 20
			if action == "set_measure":
				return 10 if op.choice == "living" else (6 if op.choice == "current_hp" else 1)
		"shi_hongyi":
			return 22 if action == "draw" else 15
		"shi_zhanlie":
			if action == "choose_peer":
				return 10 + hostile
			if action == "enhance":
				return {"extra_target": 18, "extra_damage": 20, "response_discard": 15, "draw_after": 21}.get(op.choice, 1)
			if action == "zhanlie_effects":
				var sum := 0
				for effect: int in op.effects:
					sum += [18, 20, 15, 21][effect - 1]
				return sum
			if action == "discard":
				return 30 - keep
		"shi_kaiji":
			if action == "select_peer":
				return 10 - hostile + int(seat == int(own.id)) * 6
		"shi_miaolue":
			if action == "counsel":
				return 24 if op.effective == "wuzhong" else 7
			return 21
		"shi_yingjia":
			return 13 - (keep if action == "discard" else hostile)
		"shi_xuye":
			return 20 - hostile if action == "invoke" else 18 - keep
		"shi_guansha":
			var nonbasic: int = view.hand.filter(func(face: Dictionary) -> bool: return C.definition(face.type).get("kind") != "basic").size()
			return 12 if nonbasic > 1 else -2
		"shi_zhuji":
			return (32 if lost >= 1 else 3) if action == "recover" else (24 if action == "shield" else 21 - keep)
		"shi_shepan":
			var peer: Dictionary = view.players[int(d.target)]
			return 28 if int(peer.hand_count) == int(own.hand_count) + 1 else (15 if action == "draw" else 18)
	if action == "commit":
		return 10
	return 12 - keep


static func _native_closing_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int, held: Dictionary) -> Variant:
	var action := String(op.action)
	var skill := String(d.effect if not String(d.effect).is_empty() else op.skill)
	var target := int(op.target)
	var hostile := _hostility(view, own, target) if target >= 0 and target != int(own.id) else -6
	if action == "pc_hero_guhuo_begin":
		return 9 if own.hand_count >= 4 else -4
	if action == "pc_hero_guhuo_reply":
		match d.kind:
			"rescue":
				var helped := int(d.target)
				return 38 if helped == int(own.id) or (helped >= 0 and _hostility(view, own, helped) < 0) else -6
			"counter":
				var defended := int(d.target)
				return 17 if defended == int(own.id) or (defended >= 0 and _hostility(view, own, defended) < 0 and not d.negated) else -3
			_: return 18 if own.hp <= 2 else 6
	if d.kind == "pc_hero_guhuo_choice":
		if action == "doubt":
			var against := _hostility(view, own, int(d.source))
			# The AI cannot know the user's material. Challenge risky
			# hostile claims when the armor/HP budget can afford it.
			var risk := 5 if own.hp > 1 else -8
			return against + risk if against > 0 else -10
		if action == "bluff_pay":
			# Entering the subprompt was already the AI commitment.
			# A cancelled selection would reopen the same response.
			return 150 - keep
		if action == "bluff_declare":
			var truth: bool = held.get("type") == op.effective and (op.effective != "sha" or held.get("nature", "") == op.get("nature", ""))
			var tact := 9 + hostile if op.effective in ["sha", "juedou", "guohe", "shunshou", "huogong"] else 4
			if op.effective == "wuzhong" or op.effective == "tao":
				tact = 17
			if d.get("bluff_stage") == "reply_nature":
				return 26 if truth else 5
			return tact + (38 if truth else 3)
		return 0
	if action in ["pc_hero_ledger_play", "pc_hero_cycle_play", "pc_native_restriction_start"]:
		match String(op.skill):
			"chenglve": return 17 if own.hand_count > 3 else -5
			"shenshi", "zhenliang", "yijue": return 13 + hostile
			"qingce": return 15
			"jueyan": return 27 if op.get("slot_group") == "armor" else 9
			"xiongluan": return 13 + hostile if own.hand_count >= 3 else -2
			"luanwu": return 9 if own.hp == 1 else -4
	if d.kind == "pc_native_luanwu_sha":
		return 25 + hostile - int(keep / 2.0) if action != "pass" else 0
	if d.kind in ["pc_hero_ledger_choice", "pc_hero_cycle_choice", "pc_native_restriction_choice"]:
		var committed: bool = ((skill == "yijue" and d.get("stage") == "cost")
			or (skill == "shenshi" and d.get("stage") in ["strike", "gift"])
			or (skill == "zhenliang" and d.get("stage") == "pay"))
		if action == "pass":
			return -100 if committed else 0
		match action:
			"select", "discard": return (140 if committed else 30) - keep
			"reveal_hand": return 20 if C.is_red(held.get("suit", "")) and own.hp < own.max_hp else 16 - keep
			"grant_heal": return 18 if hostile < 0 else -5
			"choose_peer":
				return 20 + (hostile if skill in ["zhengrong", "chezheng"] else -hostile)
			"invoke": return 15 if skill != "jie_tieqi" or hostile > 0 else -3
			"commit": return 45
			"deck_top", "reward", "wangzun", "yield_sha", "grant_draw": return 23
			"strike": return 1
			"lord_skills": return 18
			"lose_hp": return -9
			"back": return -6
		return 12
	return null


static func _native_phase_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int, held: Dictionary) -> int:
	var action := String(op.action)
	var skill := String(d.effect if not String(d.effect).is_empty() else op.skill)
	var stage := String(d.get("stage", ""))
	var target := int(op.target)
	var ally := -_hostility(view, own, target) if target >= 0 else 0
	if action == "pass":
		return 0
	if action in ["pc_native_turn_skill", "pc_native_card_skill_start"]:
		match String(op.skill):
			"jijie": return 39
			"zhijian", "jie_zhijian": return 32 if ally > 0 else -3
			"gongxin": return 32 - ally
			"dimeng":
				var set_a: int = view.players[target].hand_count
				var set_b: int = view.players[int(op.second)].hand_count
				var favor := _hostility(view, own, int(op.second)) - _hostility(view, own, target)
				return ((set_b - set_a) * favor) - int(op.count) * 5
			"jie_kurou": return 57 - keep if own.hp >= 2 else -6
			"tiaoxin", "jie_tiaoxin": return 12 - ally if own.hp > 1 else -8
			"jie_jieyin": return 38 - keep if ally > 0 or (own.hp < view.players[target].hp and own.hp < own.max_hp) else -8
			"feijun": return 53 - keep
	if d.kind == "pc_native_provoked_sha":
		if _hostility(view, own, int(d.source)) > 0:
			return 32 - keep / 4 if action == "respond" else 10
		return -9
	match action:
		"invoke":
			match skill:
				"fangquan", "jie_fangquan": return 19 if own.hand_count < 4 else -3
				"jiyuan": return 24 if ally > 0 else -4
				"wanglie": return 25 if own.hand_count <= 2 else -6
				"jinqu": return 20 if own.hand_count <= 2 else -6
				_: return 23
		"turn_peer", "card_peer", "gift_peek":
			if skill in ["qiaobian", "qizhi"]:
				return 14 - ally
			if skill == "fenwei":
				return ally
			return 18 + ally
		"discard_drawn":
			return 7 - keep
		"select", "discard", "give":
			if skill == "qiaobian" and stage == "start":
				var phase: String = d.get("skip_phase", "")
				return 37 - keep if phase == "judge" and not own.judgment.is_empty() else -7
			if skill in ["fangquan", "jie_fangquan"] and stage == "cost":
				return 54 - keep
			return 60 - keep
		"feijun_hand": return 55 - ally
		"feijun_equip": return 50 - ally
		"commit": return 12
		"return_card", "claim_rest": return 36 - keep
		"draw_two": return 16
		"recover": return 36 if own.hp <= 2 else 9
		"use_orange": return 23
		"lose_hp": return -12
		"top_revealed": return 9
		"discard_revealed": return 19
		"reveal_card", "forced_duel", "lose_together": return 20 - ally
		"keep_revealed", "deck_top":
			for face: Dictionary in d.get("materials", []):
				if face.id == op.card:
					return _keep(face.type, own)
		"wei_move_field":
			return 4 + _hostility(view, own, int(op.from)) - _hostility(view, own, target)
	return 0


static func _native_reaction_score(view: Dictionary, d: Dictionary, own: Dictionary, op: Dictionary, keep: int) -> int:
	var action: String = op.action
	var skill: String = d.effect
	var target := int(op.target)
	var hostile := _hostility(view, own, target) if target >= 0 else 0
	if action == "pass":
		return 0
	match action:
		"invoke":
			match skill:
				"shuangxiong", "jie_shuangxiong":
					return 14 if own.hand_count > 3 else -6
				"zaiqi":
					return 18 if own.max_hp - own.hp >= 2 else -5
				"baonue":
					return 16 if _hostility(view, own, int(d.target)) < 0 else -6
				_:
					return 22
		"replenish":
			if skill == "fenji":
				return 22 if own.hp > 1 and hostile < 0 else -4
			return -hostile + maxi(0, int(view.players[target].max_hp) - int(view.players[target].hand_count))
		"banish_target", "thunder_judge", "transfer_damage":
			return hostile
		"choose_beneficiary":
			return 20 - hostile
		"commit":
			return 15
		"mourn_heal":
			return 45 if own.hp <= 2 else 12
		"inherit", "gain_replies":
			return 32
		"lose_max_hp":
			return 19 if own.hp <= 2 else 1
		"lose_hp":
			return 14
		"flip_draw":
			return 18
		"discard_hp":
			return -12
		"zaiqi_heal":
			return 25 if hostile < 0 and view.players[target].hp <= 2 else 0
		"zaiqi_draw":
			return 15
		"take_revealed":
			for face: Dictionary in d.get("materials", []):
				if face.id == op.card:
					return _keep(face.type, own)
			return 0
		"trim_buqu":
			var face_rank := -1
			for face: Dictionary in d.materials:
				if face.id == op.card:
					face_rank = int(face.rank)
			return d.materials.filter(func(face: Dictionary) -> bool: return int(face.rank) == face_rank).size()
		"select":
			if skill in ["beige", "jie_beige"] and _hostility(view, own, int(d.target)) >= 0:
				return -5
			return 32 - keep / 3
		"discard":
			return 40 - keep
	return 0


static func _native_hostile_reachable(view: Dictionary, own: Dictionary, op: Dictionary) -> bool:
	return op.get("reachable", []).any(func(seat: int) -> bool: return _hostility(view, own, seat) > 0)


static func _hostility(view: Dictionary, own: Dictionary, seat: int) -> int:
	if view.get("mode_id") == "pc_supreme_1v1":return -10 if seat==int(own.id) else 10
	if view.get("mode_id") == E.YUANSHOU_MODE:
		if seat < 0:
			return 0
		return -12 if E.allied(int(own.id), seat) else (15 if E.is_commander(seat) else 10)
	if view.get("mode_id") == C.Variants.HULAO_MODE:
		if seat < 0:
			return 0
		return -12 if C.Variants.same_camp(int(own.id), seat) else 12
	if view.get("mode_id") == C.Guozhan.ID:
		if seat < 0:
			return 0
		if seat == int(own.id):
			return -8
		var camp: String = view.players[seat].role
		if String(own.role).is_empty() or camp.is_empty():
			return 1
		return -4 if camp == own.role else 4
	if seat == int(own.id):
		return -12
	var other: Dictionary = view.players[seat]
	var lord := seat == int(view.lord)
	var threat := mini(4, int(other.threat))
	match own.role:
		"zhu":
			return 2 + threat * 2
		"zhong":
			return -12 if lord else 2 + threat * 2
		"fan":
			return 12 if lord else 2 - threat
		"nei":
			if lord:
				return 12 if _living(view) <= 2 else -12
			return 5 + threat
	return 1


static func _keep(kind: String, own: Dictionary) -> int:
	match kind:
		"tao": return 84 if int(own.hp) <= 2 else 68
		"jiu": return 66 if int(own.hp) <= 2 else 48
		"shan": return 58
		"wuxie": return 55
		"wuzhong": return 60
		"sha": return 45
		"bagua": return 47 if own.armor.is_empty() else 14
		"zhuge", "qinggang": return 43 if own.weapon.is_empty() else 17
		"lebu": return 48
		"bingliang": return 40
		"huogong": return 34
		"guohe", "juedou": return 37
	return 10

