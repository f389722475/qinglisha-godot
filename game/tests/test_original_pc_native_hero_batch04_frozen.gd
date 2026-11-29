extends SceneTree
## Read immutable captures, never regenerate expected values from this build.
const Replay := preload("res://rules/replay_codec.gd")
const K := preload("res://rules/match_kernel.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var files := OS.get_cmdline_user_args()
	if files.is_empty():
		quit(1)
		return
	var count := 0
	for path in files:
		var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not rows is Array or rows.is_empty():
			push_error("empty frozen fixture: " + path)
			quit(1)
			return
		for r: Dictionary in rows:
			var rev := K.native_hero_revision(r.mode, r.ruleset)
			var actual := Replay.validate_replay(r, false)
			if rev.is_empty() or rev.begins_with("hero-batch04") or not actual.ok or actual.get("hash", "") != r.hash:
				push_error("frozen diverged %s seed=%s expected=%s result=%s" % [path, r.seed, r.hash, actual])
				quit(1)
				return
			count += 1
			print("PHASE04_FROZEN ", path.get_file(), " ", rev, " ", r.seed, " ", r.hash)
	print("PHASE04_FROZEN_PASS ", count, " recordings from ", files.size(), " immutable files")
	quit()
