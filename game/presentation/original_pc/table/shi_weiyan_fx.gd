extends Node2D
## ZhongAo's 3.6 Spine tracks are separate from the portrait and from the rule reply.
const Hud := preload("res://presentation/original_pc/table/shi_weiyan_hud.gd")
const Loads := preload("res://presentation/visual_loads.gd")
var _size := Vector2(1334, 750)
var _generation := 0
var _rig: Hud.Motion


func layout(board: Vector2) -> void:
	_size = board
	if is_instance_valid(_rig): _place(_rig)


func play_outcome(outcome: String, skin := "") -> void:
	if outcome not in ["success", "failed"]: return
	# ZhongAo.lua:35–58 (cast index 2/3); SoundCfg groups 2/3 identify
	# credited kill and failure, respectively.
	var stem := _skin_asset(skin, "skill_forms/zhongao/SS_ShiWeiYanSkill2026", Hud.MISSION_CUTIN)
	_play(stem, "play2" if outcome == "success" else "play1", "SourceZhongAoWorld")


func play_hao(form := 0, skin := "") -> void:
	var normal := "skill_forms/haokua/SS_SWY_yinzhan" if form == 1 else Hud.HAO_CUTIN
	if Hud.Spine.effect_paths(Hud.Spine.WEIYAN_EFFECT_ROOT + normal).is_empty(): normal = Hud.HAO_CUTIN
	var stem := _skin_asset(skin, "skill_forms/haokua/SS_SWY_zhuangshi%d" % (2 if form == 1 else 1), normal)
	_play(stem, "play", "SourceHaoKuaWorld")


static func _skin_asset(skin: String, authored: String, fallback: String) -> String:
	return authored if skin == "83502" and not Hud.Spine.effect_paths(Hud.Spine.WEIYAN_EFFECT_ROOT + authored).is_empty() else fallback


func _play(stem: String, track: String, node_name: String) -> void:
	stop()
	var files := Hud.Spine.effect_paths(Hud.Spine.WEIYAN_EFFECT_ROOT + stem)
	if files.is_empty(): return
	Loads.live().prepare(files, _mount.bind(_generation, stem, track, node_name, files.size()))


func _mount(resources: Dictionary, generation: int, stem: String, track: String, node_name: String, pages: int) -> void:
	if not is_inside_tree() or _generation != generation or resources.size() != pages: return
	var fx := Hud.Motion.new()
	fx.name = node_name
	fx.set_meta("source_stem", stem)
	fx.z_index = 10
	add_child(fx)
	_place(fx)
	if fx.start(stem, track): _rig = fx


func _place(node: Node2D) -> void:
	node.position = _size * 0.5
	node.scale = Vector2.ONE * (_size.x / 1334.0)


func stop() -> void:
	_generation += 1
	if is_instance_valid(_rig):
		_rig.hide()
		_rig.queue_free()
	_rig = null
