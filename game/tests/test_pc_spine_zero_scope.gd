extends SceneTree
## Known-good one-page stock portrait, independent of the native 900 card effect.
const Spine := preload("res://appearance/pc_spine36.gd")
const PORTRAIT := "res://assets/local/original_pc/spine36/cuifu/860_001"
const MISSING := "never_a_real_tingwei_track_082"

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	var native := Spine.new()
	var pinned_static := native.open_effect(Spine.TEMPEST_TINGWEI, "play2", true) and native.duration == 0.0
	native.free()
	var fresh := Spine.new()
	var unrelated_missing := not fresh.open(PORTRAIT, "play2", {})
	fresh.free()
	var retry := Spine.new()
	var denied_first := not retry.open_effect(Spine.TEMPEST_TINGWEI, MISSING)
	var reused_missing := retry.open(PORTRAIT, "play2", {})
	var erroneous_state := retry.state != null
	retry.free()
	var ok := pinned_static and unrelated_missing and denied_first and not reused_missing and not erroneous_state
	print("PC_082_SPINE_SCOPE ", JSON.stringify({"pinned_static": pinned_static, "fresh_missing_denied": unrelated_missing,
		"failed_initial_open": denied_first, "reused_missing_accepted": reused_missing, "reused_bound_state": erroneous_state}))
	print("PC_082_SPINE_ZERO_SCOPE_PASS" if ok else "PC_082_SPINE_ZERO_SCOPE_REPRO")
	quit(0 if ok else 1)
