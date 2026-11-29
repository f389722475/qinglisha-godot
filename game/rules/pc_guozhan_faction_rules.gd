extends RefCounted
## Each faction trick pushes decisions onto the same ordered card stack.
## No surrogate physical material is created for either kind of virtual Sha.

const Gear := preload("res://rules/military_equipment.gd")
const DECISIONS := ["gf_hao_reply", "gf_hao_pay", "gf_hao_card", "gf_ke_reply", "gf_gu_pay", "gf_gu_assign"]


static func append_options(sim, opts: Array[Dictionary], actor: int, id: int, effect: String) -> void:
	var present: Array[int] = []
	for offset in range(sim._seat_count):
		var seat := (actor + offset) % int(sim._seat_count)
		if sim._present(seat):
			present.append(seat)
	match effect:
		"gz_haolingtianxia":
			var min_hp := int(sim._players[actor].hp)
			for seat in present:
				min_hp = mini(min_hp, int(sim._players[seat].hp))
			for seat in present:
				if seat != actor and int(sim._players[seat].hp) > min_hp:
					opts.append(sim._opt("use", id, seat, effect))
		"gz_kefuzhongyuan":
			for mask in range(1, 1 << present.size()):
				var targets: Array[int] = []
				for i in range(present.size()):
					if mask & (1 << i):
						targets.append(present[i])
				var option: Dictionary = sim._opt("use", id, targets.front(), effect)
				option.targets = targets
				for seat: int in targets.slice(1):
					option.id += ":%d" % seat
				opts.append(option)
		"gz_guguoanbang":
			opts.append(sim._opt("use", id, actor, effect))


static func begin(sim, f: Dictionary) -> void:
	match f.effect:
		"gz_haolingtianxia":
			f.gf_cursor = 0
			f.step = "gf_hao_reply"
		"gz_kefuzhongyuan":
			f.step = "gf_ke_reply"
		"gz_guguoanbang":
			var seat := int(f.target)
			sim._draw(seat, 8)
			f.gf_picked = []
			f.gf_minimum = mini(6, sim._players[seat].hand.size())
			f.step = "gf_gu_pay" if int(f.gf_minimum) > 0 else "finish"


static func step(sim, f: Dictionary) -> void:
	var victim := int(f.target)
	var opts: Array[Dictionary] = []
	match f.step:
		"gf_hao_reply":
			while sim._present(victim) and int(f.gf_cursor) < int(sim._seat_count):
				var actor := (int(f.source) + int(f.gf_cursor)) % int(sim._seat_count)
				if actor == victim or not sim._present(actor):
					f.gf_cursor += 1
					continue
				if sim._players[actor].role == "wei" or not sim._owned_cards(actor).is_empty():
					opts.append(sim._opt("gf_hao_sha", -1, victim, f.effect))
				if not sim._zone_choices(victim, false).is_empty():
					opts.append(sim._opt("gf_hao_gain" if sim._players[actor].role == "wei" else "gf_hao_discard",
						-1, victim, f.effect))
				if opts.is_empty():
					f.gf_cursor += 1
					continue
				opts.append(sim._opt("pass"))
				f.gf_actor = actor
				sim._open(f.step, actor, opts, f)
				return
			f.step = "finish"
		"gf_hao_pay":
			for id: int in sim._owned_cards(int(f.gf_actor)):
				opts.append(sim._opt("discard", id, victim, f.effect))
			sim._open(f.step, int(f.gf_actor), opts, f)
		"gf_hao_card":
			sim._open(f.step, int(f.gf_actor), sim._zone_choices(victim, false), f)
		"gf_ke_reply":
			var weapon: String = sim._equipment(victim, "weapon")
			for seat in range(sim._seat_count):
				if sim._sha_in_range(victim, seat, weapon):
					opts.append(sim._opt("gf_ke_sha", -1, seat, f.effect))
			opts.append(sim._opt("gf_ke_draw", -1, victim, f.effect))
			sim._open(f.step, victim, opts, f)
			sim._choice.bonus = int(sim._players[victim].role == "shu")
		"gf_gu_pay":
			for id: int in sim._players[victim].hand:
				if not f.gf_picked.has(id):
					opts.append(sim._opt("gf_gu_select", id))
			if f.gf_picked.size() >= int(f.gf_minimum):
				opts.append(sim._opt("gf_gu_commit"))
			sim._open(f.step, victim, opts, f)
			sim._choice.minimum = f.gf_minimum
			sim._choice.selected_ids = f.gf_picked.duplicate()
		"gf_gu_assign":
			if int(f.gf_assigned) < 6:
				for row: Dictionary in sim._players:
					var seat := int(row.id)
					if seat == victim or row.role != "wu" or not sim._present(seat) or int(f.gf_given.get(seat, 0)) >= 2:
						continue
					for id: int in f.gf_picked:
						if sim._discard.has(id):
							opts.append(sim._opt("gf_gu_give", id, seat, f.effect))
			if opts.is_empty():
				f.step = "finish"
			else:
				opts.append(sim._opt("pass"))
				sim._open(f.step, victim, opts, f)


static func _advance_hao(f: Dictionary) -> void:
	f.gf_cursor += 1
	f.step = "gf_hao_reply"


static func apply(sim, kind: String, actor: int, op: Dictionary, f: Dictionary) -> void:
	var target := int(f.target)
	match kind:
		"gf_hao_reply":
			match op.action:
				"gf_hao_sha":
					if sim._players[actor].role == "wei":
						_advance_hao(f)
						Gear.begin_sha(sim, actor, target, [], f.effect, false, [])
					else:
						f.step = "gf_hao_pay"
				"gf_hao_gain", "gf_hao_discard":
					f.step = "gf_hao_card"
				_:
					_advance_hao(f)
		"gf_hao_pay":
			_advance_hao(f)
			sim._discard_held(actor, int(op.card), f.effect)
			Gear.begin_sha(sim, actor, target, [], f.effect, false, [])
		"gf_hao_card":
			_advance_hao(f)
			if sim._players[actor].role == "wei":
				sim._snatch_card(actor, target, op, f.effect)
			else:
				sim._remove_zone_card(target, op, f.effect, actor)
		"gf_ke_reply":
			f.step = "next_target"
			var bonus := int(sim._players[actor].role == "shu")
			if op.action == "gf_ke_sha":
				Gear.begin_sha(sim, actor, int(op.target), [], f.effect, false, [], false, bonus)
			else:
				sim._draw(actor, 1 + bonus)
		"gf_gu_pay":
			if op.action == "gf_gu_select":
				f.gf_picked.append(int(op.card))
			else:
				for id: int in f.gf_picked:
					sim._discard_held(actor, id, f.effect)
				f.gf_given = {}
				f.gf_assigned = 0
				f.step = "gf_gu_assign" if sim._players[actor].role == "wu" else "finish"
		"gf_gu_assign":
			if op.action == "pass":
				f.step = "finish"
			else:
				var id := int(op.card)
				var mate := int(op.target)
				f.gf_given[mate] = int(f.gf_given.get(mate, 0)) + 1
				f.gf_assigned += 1
				sim._discard.erase(id)
				sim._players[mate].hand.append(id)
				sim._emit("faction_give", {"actor": actor, "target": mate, "shown": sim._public_card(id), "card": f.effect})
