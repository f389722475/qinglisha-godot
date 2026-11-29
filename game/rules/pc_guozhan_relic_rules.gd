extends RefCounted
## Additional Shibei equipment policies. The shared kernel owns every card
## move, deterministic request and public/seat-scoped projection.

const Relics := preload("res://content/pc_guozhan_relics.gd")
const M := preload("res://content/identity_military_deck.gd")
const J := preload("res://content/pc_guozhan_junwei.gd")
const SLOTS := M.SLOTS + [Relics.MOUNT]
const DECISIONS := ["gz_ox_end", "gz_feilong_hit", "gz_pearl_pay"]


static func fresh_turn() -> Dictionary:
	return {"fish_limit": 0, "ox_done": false, "pearl_used": false}


static func give_fish(sim, seat: int) -> void:
	sim._players[seat].gz_fish += 1
	sim._emit("gz_fish_gained", {"actor": seat, "amount": 1})


static func hand_limit(sim, seat: int) -> int:
	var p: Dictionary = sim._players[seat]
	var limit := int(p.hp)
	if sim._pc_relics:
		if seat == sim._active:
			limit += int(sim._rel.fish_limit)
		if sim._equipment(seat, "armor") == "gz_taiping":
			# 自己包括暗将；其他人必须有已确定的同一势力且在场。
			for row: Dictionary in sim._players:
				if sim._present(int(row.id)) and (row.id == seat or (not String(p.role).is_empty() and p.role == row.role)):
					limit += 1
	return maxi(0, limit)


static func prevent_damage(sim, f: Dictionary, target: int) -> bool:
	if (f.get("ignore_armor", false) or String(f.get("nature", "")).is_empty()
			or sim._equipment(target, "armor") != "gz_taiping"):
		return false
	sim._emit("skill", {"actor": target, "skill": "gz_taiping"})
	sim._emit("damage_prevented", {"actor": f.source, "target": target, "card": f.effect, "skill": "gz_taiping"})
	return true


static func resolve_armor_loss(sim) -> void:
	# Take() only queues an equipped loss; the caller commits its real
	# destination first, including when an empty draw pile needs recycling.
	var seat := int(sim._rel_losses.pop_front())
	if not sim._players[seat].alive:
		return
	sim._emit("skill", {"actor": seat, "skill": "gz_taiping"})
	sim._draw(seat, 2)
	var p: Dictionary = sim._players[seat]
	if int(p.hp) > 1:
		p.hp -= 1
		sim._emit("hp_loss", {"actor": seat, "amount": 1, "card": "gz_taiping"})


static func mount_blocked(sim, actor: int, slot: String) -> bool:
	return (sim._pc_relics and slot in ["offensive_mount", "defensive_mount"]
		and sim._players[actor].combined_mount >= 0)


static func prepare_equip(sim, actor: int, slot: String) -> void:
	if slot == Relics.MOUNT:
		for replaced: String in ["offensive_mount", "defensive_mount"]:
			sim._discard_equipment(actor, replaced, "replace")


static func weapon_reach(sim, actor: int, weapon: String, normal: int) -> int:
	match weapon:
		"gz_feilong": return 2
		"gz_jilin":
			var p: Dictionary = sim._players[actor]
			return maxi(0, int(p.max_hp) - int(p.hp))
	return normal


static func can_save(sim, actor: int) -> bool:
	# 戢鳞潜翼 only limits card use. Do not block a non-target from
	# discarding, moving a card or answering a non-use skill choice.
	for frame: Dictionary in sim._frames:
		if frame.kind != "card" or not frame.has("sha_targets") or actor in frame.sha_targets:
			continue
		var user := int(frame.source)
		if sim._present(user) and sim._equipment(user, "weapon") == "gz_jilin" \
				and sim._sha_in_range(user, actor, "gz_jilin"):
			return false
	return true


static func offer_feilong(sim, f: Dictionary) -> bool:
	var actor := int(f.source)
	var victim := int(f.target)
	if (f.get("rel_feilong_done", false) or not f.get("direct_sha", false) or actor < 0
			or not sim._present(actor) or not sim._present(victim)):
		return false
	var weapon: String = sim._equipment(actor, "weapon")
	if weapon == J.DRAGON:
		var user: Dictionary = sim._players[actor]
		if int(user.get("jw_dragon_turn", 0)) == int(sim._turn):
			return false
		user.jw_dragon_turn = sim._turn
	elif weapon != "gz_feilong":
		return false
	var target: Dictionary = sim._players[victim]
	var options: Array[Dictionary] = []
	if int(target.gz_fish) > 0:
		options.append(sim._opt("gz_fei_fish", -1, victim, weapon))
	# FeiLongDuoFeng.lua also has an all-zone build; this recipe pins its
	# obtainType == 2 path. Hidden hand options never contain an ID.
	if not target.hand.is_empty():
		options.append(sim._opt("gz_fei_hand", -1, victim, weapon))
	if options.is_empty():
		return false
	options.append(sim._opt("pass"))
	f.rel_feilong_done = true
	f.step = "gz_feilong_done"
	sim._open("gz_feilong_hit", actor, options, {"source": actor, "target": victim, "effect": weapon})
	return true


static func offer_ox(sim) -> bool:
	var actor: int = sim._active
	if sim._rel.ox_done or not sim._present(actor) or sim._equipment(actor, "treasure") != "gz_muniu":
		return false
	sim._rel.ox_done = true
	var options: Array[Dictionary] = []
	if not sim._deck.is_empty() or not sim._discard.is_empty():
		options.append(sim._opt("gz_ox_store", -1, actor, "gz_muniu"))
	if not sim._cargo_for(actor).is_empty():
		options.append(sim._opt("gz_ox_take", -1, actor, "gz_muniu"))
	if options.is_empty():
		return false
	options.append(sim._opt("pass"))
	sim._open("gz_ox_end", actor, options, {"source": actor, "effect": "gz_muniu"})
	return true


static func append_play(sim, opts: Array[Dictionary], actor: int) -> void:
	if int(sim._players[actor].gz_fish) > 0 and (not sim._deck.is_empty() or not sim._discard.is_empty()):
		opts.append(sim._opt("gz_fish_draw", -1, actor, "", "gz_fish"))
	if not sim._rel.pearl_used and sim._equipment(actor, "treasure") == "gz_pearl" and _pearl_cards(sim, actor).size() >= 1:
		opts.append(sim._opt("gz_pearl_begin", -1, actor, "gz_pearl", "gz_pearl"))


static func play(sim, actor: int, action: String) -> void:
	if action == "gz_fish_draw":
		sim._players[actor].gz_fish -= 1
		sim._emit("gz_fish_spent", {"actor": actor, "reason": "draw"})
		sim._draw(actor, 1)
	else:
		sim._new_frame("gz_pearl", {"source": actor, "effect": "gz_pearl", "picked": []})


static func extend_limit(sim, actor: int) -> void:
	sim._players[actor].gz_fish -= 1
	sim._rel.fish_limit += 2
	sim._emit("gz_fish_spent", {"actor": actor, "reason": "hand_limit", "amount": 2})


static func _pearl_cards(sim, actor: int) -> Array[int]:
	var cards: Array[int] = sim._owned_cards(actor)
	cards.erase(int(sim._players[actor].treasure))
	return cards


static func pearl_step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	if f.step == "draw":
		sim._draw(actor, f.picked.size())
		sim._frames.pop_back()
		return
	var opts: Array[Dictionary] = []
	if f.picked.size() < int(sim._players[actor].max_hp):
		for id in _pearl_cards(sim, actor):
			if not f.picked.has(id):
				opts.append(sim._opt("gz_pearl_select", id, -1, "gz_pearl"))
	if not f.picked.is_empty():
		opts.append(sim._opt("gz_pearl_exchange"))
	opts.append(sim._opt("pass"))
	sim._open("gz_pearl_pay", actor, opts, f)
	sim._choice.material_count = f.picked.size()
	sim._choice.selected_ids = f.picked.duplicate()


static func apply(sim, kind: String, actor: int, op: Dictionary) -> void:
	match kind:
		"gz_ox_end":
			var treasure := int(sim._players[actor].treasure)
			if op.action == "gz_ox_store":
				var id := int(sim._pop_draw())
				assert(id >= 0)
				if not sim._ox_cargo.has(treasure):
					sim._ox_cargo[treasure] = []
				sim._ox_cargo[treasure].append(id)
				sim._emit("ox_stored", {"actor": actor, "card": "gz_muniu", "amount": sim._ox_cargo[treasure].size()})
			elif op.action == "gz_ox_take":
				var stored: Array = sim._ox_cargo[treasure]
				sim._players[actor].hand.append_array(stored)
				sim._ox_cargo.erase(treasure)
				sim._emit("ox_taken", {"actor": actor, "card": "gz_muniu", "amount": stored.size()})
		"gz_feilong_hit":
			var victim := int(op.target)
			if op.action == "gz_fei_fish":
				sim._players[victim].gz_fish -= 1
				sim._players[actor].gz_fish += 1
				sim._emit("gz_fish_taken", {"actor": actor, "target": victim, "skill": op.effective, "amount": 1})
			elif op.action == "gz_fei_hand":
				sim._snatch_card(actor, victim, {"action": "hidden", "card": -1}, op.effective)
		"gz_pearl_pay":
			var f: Dictionary = sim._frames.back()
			if op.action == "gz_pearl_select":
				f.picked.append(int(op.card))
			elif op.action == "gz_pearl_exchange":
				sim._rel.pearl_used = true
				sim._emit("skill", {"actor": actor, "skill": "gz_pearl"})
				for id: int in f.picked:
					sim._discard_held(actor, id, "gz_pearl")
				f.step = "draw"
			else:
				sim._frames.pop_back()
