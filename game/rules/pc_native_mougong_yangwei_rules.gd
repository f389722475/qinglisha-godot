extends RefCounted
## Native PC 690: 696 already runs in the common 耀武 damage hook; 1021 is the new rule.
const Ledger := preload("res://rules/pc_native_ledger_rules.gd")
const SKILL := "mou_yangwei"
const PLAY := "pc_native_mougong_yangwei"


static func live(sim, actor: int) -> bool:
	return sim._phase == "play" and actor == sim._active and int(sim._players[actor].get("b20_yang_phase", -1)) == int(sim._v5_state.get("b9_phase", 0))


static func append_play(sim, actor: int, opts: Array[Dictionary]) -> void:
	if sim._has_skill(actor, SKILL) and not sim._players[actor].has("b20_yang_lock"):
		opts.append(sim._opt(PLAY, -1, -1, SKILL, SKILL))


static func start(sim, actor: int) -> void:
	var p: Dictionary = sim._players[actor]
	p.b20_yang_lock = sim._turn
	p.b20_yang_phase = int(sim._v5_state.get("b9_phase", 0))
	Ledger.skill(sim, actor, SKILL)
	sim._draw(actor, 2)
	sim._emit("skill_mark", {"actor": actor, "skill": SKILL, "mark": "威", "amount": 1})


static func phase_entered(sim, actor: int, phase: String) -> void:
	var p: Dictionary = sim._players[actor]
	if phase != "play" and p.has("b20_yang_phase"):
		p.erase("b20_yang_phase")
		sim._emit("skill_mark", {"actor": actor, "skill": SKILL, "mark": "威", "amount": 0})
	if phase == "end" and p.has("b20_yang_lock") and int(p.b20_yang_lock) < sim._turn:
		p.erase("b20_yang_lock")


static func project(sim, actor: int, state: Dictionary) -> void:
	if live(sim, actor):
		state.yangwei = true
	if sim._players[actor].has("b20_yang_lock"):
		state.yangwei_cooling = true
