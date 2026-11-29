extends RefCounted
## PC 4.6.1.0: 炽沄 1643 / 焰洄 1644 / 焚涛 1645 / 雄姿 1646.
## The phase/turn ledgers keep different identities: real hand cards, the
## seats shown by this copy of the skill, and the current fire chain.

const C := preload("res://content/identity_catalog.gd")
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const Wu := preload("res://rules/pc_country_wu_battle.gd")
const FRAME := "pc_native_shi_zhouyu"
const ASK := "pc_native_shi_zhouyu_choice"
const CHI := "shi_chiyun"
const YAN := "shi_yanhui"
const FEN := "shi_fentao"
const XIONG := "shi_xiongzi"
const FAMILY := [1643, 1644, 1645, 1646]
const GROUP := "zhou914:"


static func _stamp(sim) -> int:
	return int(sim._v5_state.get("b9_phase", 0))


static func _branch(sim, actor: int) -> int:
	return int(sim._players[actor].get("b9_xiong_branch", 0))


static func present_skill(sim, actor: int, button: Dictionary) -> void:
	if int(button.spell) in FAMILY and sim._hero_profile(sim._players[actor].hero).get("native_id") == 914:
		var branch := _branch(sim, actor)
		# ShiJinLan.getSpellLevel / XiongZiNode: branch 1 is blue (2), branch 2 red (1).
		button.xiongzi_level = 0 if branch == 0 else 3 - branch


static func project_portrait(sim, p: Dictionary, public: Dictionary) -> void:
	# skin.lua:91401 uses the spent flag even after death. The seat hides
	# the limited-skill badge there, not the transformed portrait.
	if sim._hero_profile(p.hero).get("native_id") != 914: return
	var spent := _branch(sim, int(p.id))
	if spent > 0 or sim._has_skill(int(p.id), XIONG, true):
		public.zhouyu_limited = spent


static func present_choice(sim, choice: Dictionary, f: Dictionary) -> void:
	var mode := _branch(sim, int(f.source))
	# All selectors remain scoped to this receiver's private request.
	choice.zhouyu_form = {"frame": int(f.id), "branch": mode}
	match String(f.step):
		"chi_peer", "chi_gifts":
			var owner := int(f.source)
			var seats: Array = Ledger.seats(sim, owner, false) if f.step == "chi_peer" else [int(f.target)]
			choice.gift_picker = {"frame": int(f.id), "targets": seats, "locked": f.get("paid", []).duplicate(),
				"cards": sim._players[owner].hand.duplicate(), "protocol": CHI}
		"yan_tail":
			choice.zhouyu_form.draw = int(f.amount)
		"fen_choice", "fen_pay":
			choice.zhouyu_form.discard = Ledger.he(sim, int(choice.actor))


static func shown_mark(sim, id: int) -> bool:
	return sim._hero_turn.get("b9_yan_marked", {}).has(id)


static func input_group(sim, actor: int, f: Dictionary, raw: String) -> Dictionary:
	# The native UI submits a single target/count/materials receipt. Validate
	# every material against the live request before performing any mutation.
	if f.kind != FRAME or raw.length() > 2048:
		return {}
	var atoms := raw.split(":", true)
	if atoms.size() != 4 or not atoms[2].is_valid_int():
		return {}
	var peer := int(atoms[2])
	var legal: Array = []
	if atoms[1] == "chi" and f.step in ["chi_peer", "chi_gifts"] and actor == int(f.source):
		if peer == actor or not Ledger.seats(sim, actor, false).has(peer) or (f.step == "chi_gifts" and peer != int(f.target)):
			return {}
		legal = sim._players[actor].hand
	elif atoms[1] == "fen" and f.step in ["fen_choice", "fen_pay"] and actor == int(f.target) and peer == actor:
		legal = Ledger.he(sim, actor)
	else:
		return {}
	var cards: Array[int] = []
	for token in atoms[3].split(",", true):
		if not token.is_valid_int(): return {}
		var id := int(token)
		if token != str(id) or id not in legal or id in cards: return {}
		cards.append(id)
	if cards.is_empty(): return {}
	if atoms[1] == "fen" and cards.size() != int(f.count): return {}
	if not f.get("paid", []).all(func(id: int) -> bool: return id in cards): return {}
	var op := Ledger.op(sim, f, "group_" + atoms[1], -1, peer)
	op.materials = cards
	return op

static func _announce(sim, actor: int, key: String, moment: int) -> void:
	if sim._native_shi_zhouyu_forms():
		sim._emit("skill", {"actor": actor, "skill": key, "native_sound_time": moment})
	else:
		Ledger.skill(sim, actor, key)

static func _usable(sim, actor: int, key: String) -> bool:
	return sim._present(actor) and sim._has_skill(actor, key) and (_branch(sim, actor) == 0 or actor == sim._active)


static func _start(sim, skill: String, step: String, actor: int, target := -1, extra := {}) -> void:
	var f := {"source": actor, "target": target, "effect": skill, "step": step}
	f.merge(extra, true)
	sim._new_frame(FRAME, f)


static func prepare(sim, actor: int) -> bool:
	if (not sim._present(actor) or not sim._has_skill(actor, XIONG) or _branch(sim, actor) > 0
			or sim._hero_turn.asked.has(XIONG)):
		return false
	sim._hero_turn.asked[XIONG] = true
	_start(sim, XIONG, "xiong_branch", actor)
	return true


static func note_gain(sim, actor: int) -> void:
	if sim._hero_turn.get("turn", -1) != sim._turn or not _usable(sim, actor, CHI):
		return
	var p: Dictionary = sim._players[actor]
	if p.get("b9_chi_phase", -1) == _stamp(sim):
		return
	p.b9_chi_phase = _stamp(sim)
	var queue: Array = sim._v5_state.get("b9_chi_queue", [])
	queue.append(actor)
	sim._v5_state.b9_chi_queue = queue


static func flush(sim) -> bool:
	var queue: Array = sim._v5_state.get("b9_chi_queue", [])
	while not queue.is_empty():
		var actor := int(queue.pop_front())
		if _usable(sim, actor, CHI) and not sim._players[actor].hand.is_empty() and not Ledger.seats(sim, actor, false).is_empty():
			_start(sim, CHI, "chi_peer", actor)
			return true
	return false


static func _show(sim, source: int, target: int, key: String, ids: Array) -> void:
	var faces: Array[Dictionary] = []
	for id: int in ids:
		faces.append(Wu.face(sim, target, id))
	sim._emit("cards_revealed", {"actor": source, "target": target, "skill": key, "cards": faces})


static func note_reveal(sim, kind: String, ev: Dictionary) -> void:
	if kind not in ["cards_revealed", "fire_show", "hand_revealed", "skill_reveal"]:
		return
	var faces: Array = ev.get("cards", [])
	if ev.has("shown"):
		faces = [ev.shown]
	if faces.is_empty():
		return
	var ledger: Dictionary = sim._hero_turn.get("b9_hand_shown", {})
	for card: Dictionary in faces:
		var id := int(card.get("id", -1))
		if id >= 0 and sim._players.any(func(p: Dictionary) -> bool: return p.hand.has(id)):
			ledger[id] = true
	sim._hero_turn.b9_hand_shown = ledger


static func _card_target_phase(f: Dictionary) -> bool:
	if f.effect == "sha":
		return f.step == "sha_guard" and int(f.get("index", 0)) == 1
	return f.step == "start" and not f.get("delay_resolution", false)


static func card_targeted(sim, f: Dictionary, targets: Array) -> bool:
	if f.get("b9_yan_seen", false) or not _card_target_phase(f) or not _usable(sim, int(f.source), YAN):
		return false
	f.b9_yan_seen = true
	var choices: Array = targets.filter(func(seat: int) -> bool:
		return sim._present(seat) and not sim._players[seat].hand.is_empty())
	if choices.is_empty():
		return false
	_start(sim, YAN, "yan_peer", int(f.source), -1, {"targets": choices})
	return true


static func _yan_choose(sim, actor: int, target: int, id: int) -> void:
	_announce(sim, actor, YAN, 1)
	var prior: bool = sim._hero_turn.get("b9_hand_shown", {}).has(id)
	if sim._native_shi_zhouyu_forms() and not prior:
		var marked: Dictionary = sim._hero_turn.get("b9_yan_marked", {})
		marked[id] = true
		sim._hero_turn.b9_yan_marked = marked
	var p: Dictionary = sim._players[actor]
	if p.get("b9_yan_turn", -1) != sim._turn:
		p.b9_yan_turn = sim._turn
		p.b9_yan_people = []
	if not p.b9_yan_people.has(target):
		p.b9_yan_people.append(target)
	if p.get("b9_yan_phase", -1) != _stamp(sim):
		p.b9_yan_phase = _stamp(sim)
		p.b9_yan_stripped = []
	p.b9_yan_pending = true
	_show(sim, actor, target, YAN, [id])
	if prior:
		sim._discard_held(target, id, YAN, false, false, actor)
		if not p.b9_yan_stripped.has(target):
			p.b9_yan_stripped.append(target)


static func _pending(sim, actor: int) -> bool:
	var p: Dictionary = sim._players[actor]
	return sim._present(actor) and p.get("b9_yan_pending", false) and p.get("b9_yan_phase", -1) == _stamp(sim)


static func phase_pending(sim, next: String) -> bool:
	return next not in ["play_end", "finished"] and next != sim._phase and sim._players.any(func(p: Dictionary) -> bool: return _pending(sim, int(p.id)))


static func phase_end(sim) -> bool:
	for actor: int in Ledger.seats(sim, sim._active):
		if not _pending(sim, actor):
			continue
		var p: Dictionary = sim._players[actor]
		p.b9_yan_pending = false
		if not _usable(sim, actor, YAN):
			continue
		var peers: Array = p.b9_yan_stripped.filter(sim._present)
		var choice := _branch(sim, actor)
		if choice != 2 and not peers.is_empty():
			_start(sim, YAN, "yan_tail", actor, -1, {"targets": peers, "amount": p.b9_yan_people.size()})
			return true
		if choice != 1:
			_announce(sim, actor, YAN, 3)
			sim._draw(actor, p.b9_yan_people.size())
			return true
	return false


static func _fire(sim, source: int, target: int, key: String) -> void:
	if sim._present(target):
		sim._new_frame("damage", {"source": source, "target": target, "effect": key, "material": -1, "nature": "fire"})


static func _chi_deliver(sim, actor: int, f: Dictionary) -> void:
	var peer := int(f.target)
	f.colors = []
	for id: int in f.paid:
		var color := C.is_red(Wu.suit(sim, actor, id))
		if not f.colors.has(color):
			f.colors.append(color)
		sim._take(actor, id)
		sim._gain_hand(peer, id, CHI)
	_announce(sim, actor, CHI, 1)
	sim._emit("skill_given", {"actor": actor, "target": peer, "amount": f.paid.size(), "skill": CHI})
	f.step = "chi_result"


static func _chi_result(sim, f: Dictionary, branch: int) -> void:
	sim._frames.pop_back()
	var actor := int(f.source)
	var peer := int(f.target)
	if branch == 1:
		var shown: Array = sim._players[peer].hand.filter(func(id: int) -> bool:
			return f.colors.has(C.is_red(Wu.suit(sim, peer, id))))
		if not shown.is_empty():
			_show(sim, peer, peer, CHI, shown)
		_fire(sim, actor, peer, CHI)
	else:
		if sim._present(actor):
			sim._draw(actor, 2)
		sim._set_linked(peer, true, CHI)


static func fire_defense(sim, hit: Dictionary) -> bool:
	var target := int(hit.target)
	if (int(hit.b9_damage_amount) <= 0 or hit.get("nature", "") != "fire" or not sim._present(target)
			or not sim._players[target].linked):
		return false
	if not hit.has("b9_fen_queue"):
		hit.b9_fen_queue = Ledger.seats(sim, target, false).filter(func(actor: int) -> bool: return _usable(sim, actor, FEN))
	while not hit.b9_fen_queue.is_empty():
		var owner := int(hit.b9_fen_queue.pop_front())
		if _usable(sim, owner, FEN):
			_announce(sim, owner, FEN, 1)
			_start(sim, FEN, "fen_choice", owner, target, {"hit": hit, "paid": [],
				"count": ceili(Ledger.he(sim, target).size() / 2.0)})
			return true
	return false


static func _fen(sim, f: Dictionary, branch: int) -> void:
	if branch == 1:
		sim._frames.pop_back()
		f.hit.b9_damage_amount += 1
		if f.hit.has("chain_from"):
			for i in range(sim._frames.size() - 2, -1, -1):
				var root: Dictionary = sim._frames[i]
				if root.kind == "damage" and root.step == "chain_scan":
					root.b9_chain_bonus = int(root.get("b9_chain_bonus", 0)) + 1
					break
	else:
		if int(f.count) == 0:
			f.hit.b9_keep_link = true
			sim._frames.pop_back()
		else:
			f.step = "fen_pay"


static func _finish_fen_payment(sim, actor: int, f: Dictionary) -> void:
	sim._frames.pop_back()
	for id: int in f.paid:
		sim._discard_held(actor, id, FEN)
	f.hit.b9_keep_link = true


static func _branch_option(sim, f: Dictionary, opts: Array[Dictionary], action: String, branch: int) -> void:
	var op := Ledger.op(sim, f, action, -1, int(f.target))
	op.branch = branch
	op.id += ":%d" % branch
	opts.append(op)


static func step(sim, f: Dictionary) -> void:
	var actor := int(f.source)
	var opts: Array[Dictionary] = []
	var choice := _branch(sim, actor)
	match String(f.step):
		"xiong_branch":
			_branch_option(sim, f, opts, "pick_branch", 1)
			_branch_option(sim, f, opts, "pick_branch", 2)
		"chi_peer":
			for peer: int in Ledger.seats(sim, actor, false):
				opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
		"yan_peer":
			if sim._native_shi_zhouyu_forms():
				# Slot receipts include a seat and a position, never a face/ID.
				# Passing or canceling the local window does not reorder the backs.
				if not f.has("sealed_rows"):
					f.sealed_rows = {}
					for peer: int in f.targets:
						var held: Array = sim._players[peer].hand.duplicate()
						sim._rng.shuffle(held)
						f.sealed_rows[peer] = held
				for peer: int in f.targets:
					for i in f.sealed_rows[peer].size():
						var op := Ledger.op(sim, f, "yan_reveal", -1, peer)
						op.slot = i
						op.id += ":%d" % i
						opts.append(op)
			else:
				for peer: int in f.targets:
					opts.append(Ledger.op(sim, f, "choose_peer", -1, peer))
		"chi_gifts":
			for id: int in sim._players[actor].hand:
				if not f.paid.has(id):
					opts.append(Ledger.op(sim, f, "select", id, int(f.target)))
			if not f.paid.is_empty():
				opts.append(Ledger.op(sim, f, "commit"))
		"chi_result":
			if choice > 0:
				_chi_result(sim, f, choice)
				return
			actor = int(f.target)
			_branch_option(sim, f, opts, "show_and_burn", 1)
			_branch_option(sim, f, opts, "draw_and_chain", 2)
		"yan_back":
			for i: int in f.backs.size():
				var op := Ledger.op(sim, f, "reveal_back", -1, int(f.target))
				op.slot = i
				op.id += ":%d" % i
				opts.append(op)
		"yan_tail":
			for peer: int in f.targets:
				opts.append(Ledger.op(sim, f, "burn_peer", -1, peer))
			if choice != 1:
				var op := Ledger.op(sim, f, "draw")
				op.amount = int(f.amount)
				opts.append(op)
		"fen_choice":
			if choice > 0:
				_fen(sim, f, choice)
				return
			actor = int(f.target)
			_branch_option(sim, f, opts, "more_fire", 1)
			_branch_option(sim, f, opts, "retain_chain", 2)
		"fen_pay":
			actor = int(f.target)
			for id: int in Ledger.he(sim, actor):
				if not f.paid.has(id):
					opts.append(Ledger.op(sim, f, "select", id, actor))
	Ledger.ask(sim, f, actor, opts, f.step in ["xiong_branch", "chi_peer", "chi_gifts", "yan_peer", "yan_back"], ASK)
	if not sim._choice.is_empty():
		if f.has("count"):
			sim._choice.amount = f.count
		if f.has("paid"):
			sim._choice.selected_cards = f.paid.duplicate()


static func apply(sim, actor: int, op: Dictionary, f: Dictionary) -> void:
	var peer := int(op.target)
	if op.action == "group_chi":
		f.target = peer
		f.paid = op.materials
		_chi_deliver(sim, actor, f)
		return
	if op.action == "group_fen":
		f.paid = op.materials
		_finish_fen_payment(sim, actor, f)
		return
	if op.action == "pass":
		match String(f.step):
			"chi_gifts":
				f.paid.clear()
				f.step = "chi_peer"
			"yan_back":
				f.erase("backs")
				f.step = "yan_peer"
			_:
				sim._frames.pop_back()
		return
	match String(f.step):
		"xiong_branch":
			sim._frames.pop_back()
			sim._players[actor].b9_xiong_branch = int(op.branch)
			_announce(sim, actor, XIONG, int(op.branch))
			sim._emit("skill_choice", {"actor": actor, "skill": XIONG, "branch": op.branch})
			sim._draw(actor, 2)
		"chi_peer":
			f.target = peer
			f.paid = []
			f.step = "chi_gifts"
		"chi_gifts":
			if op.action == "commit":
				_chi_deliver(sim, actor, f)
			else:
				f.paid.append(int(op.card))
		"chi_result":
			_chi_result(sim, f, int(op.branch))
		"yan_peer":
			if sim._native_shi_zhouyu_forms():
				sim._frames.pop_back()
				_yan_choose(sim, actor, peer, int(f.sealed_rows[peer][int(op.slot)]))
			else:
				f.target = peer
				f.backs = sim._players[peer].hand.duplicate()
				sim._rng.shuffle(f.backs)
				f.step = "yan_back"
		"yan_back":
			sim._frames.pop_back()
			_yan_choose(sim, actor, int(f.target), int(f.backs[int(op.slot)]))
		"yan_tail":
			sim._frames.pop_back()
			_announce(sim, actor, YAN, 3 if op.action == "draw" else 2)
			if op.action == "draw":
				sim._draw(actor, int(op.amount))
			else:
				_fire(sim, actor, peer, YAN)
		"fen_choice":
			_fen(sim, f, int(op.branch))
		"fen_pay":
			f.paid.append(int(op.card))
			if f.paid.size() == int(f.count):
				_finish_fen_payment(sim, actor, f)
