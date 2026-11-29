extends SceneTree
## An opt-in local game, not a test runner: seed/hero/roles are fixed only so that
## all three buttons from the reference are visible. Deck, prompts and AI are real.
const Scene := preload("res://presentation/original_pc/front/demo_match.tscn")
const Session := preload("res://application/match_session.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Heroes := preload("res://content/pc_hero_batch01.gd")

func _initialize() -> void:
	_open.call_deferred()

func _open() -> void:
	var app := Scene.instantiate()
	root.add_child(app)
	var hero:=802
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hero="):
			hero=int(arg.trim_prefix("--hero="))
			if hero not in [1,299,802,817,860]:
				push_error("Unsupported preview hero: %d"%hero);quit(1);return
	var kernel := Session.Kernel.new()
	var setup := {"roles":["zhu","zhong","fan","nei","fan","fan","zhong","fan"],
			"heroes":[hero,9,10,5,13,7,11,16].map(func(id:int)->String:return Heroes.key(id))}
	if not kernel.start_military_hero_batch(278, Heroes.key(hero), Army.EIGHT, setup, Heroes.REVISION_B5_V1):
		push_error("Could not start the local military skill preview for %d."%hero)
		quit(1)
		return
	app._rule_mode=Army.EIGHT
	app._new_table()
	var session:=app.get_node("MatchSession") as Session
	# Never replace the normal saved military match with the preview's replay.
	var folder:=ProjectSettings.globalize_path("user://native-skill-preview")
	if "--qingli-offline-reference" in OS.get_cmdline_user_args():
		folder=ProjectSettings.globalize_path("user://offline-pc-reference")
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		push_error("Could not open preview replay directory.")
		quit(1)
		return
	session.military_identity_replay_root=folder
	session.local_pc_play_seconds=Session.DEMO_PLAY_SECONDS
	session._begin_live(kernel,Army.EIGHT)
	print("QINGLI_SKILL_PREVIEW_READY hero=%d seats=8"%hero)
