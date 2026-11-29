extends SceneTree
const Acc:=preload("res://application/local_demo_accounts.gd")
func _initialize():call_deferred("_run")
func check(ok:bool,label:String)->bool:
	if not ok:printerr("PROFILE TEST FAIL ",label);quit(1)
	return ok
func _run()->void:
	if not check("--isolated-prefs" in OS.get_cmdline_user_args(),"fixture only"):return
	var a:=Acc.new();var b:=Acc.new();a.base="user://profile-tests-"+str(OS.get_process_id());b.base=a.base
	var login_id:="../用户:甲";var pass_hint:="fixture-password-never-store"
	if not check(a.login(login_id,pass_hint),"new profile"):return
	var before:=a.current.duplicate(true);var key:=login_id.sha256_text();var raw:=ProjectSettings.globalize_path(a.base.path_join(key))
	if not check(not a.update_identity("  ","310") and not a.update_identity("坏\n名","310") and not a.update_identity("甲","../../bad") and not a.set_lobby_choice("hall_theme","../../no") and a.current==before,"invalid identity and resource keys preserve disk generation"):return
	if not check(a.update_identity(" 小将 ","311") and a.current.nickname=="小将" and a.current.account==login_id,"rename is atomic, trims edges"):return
	if not check(b.login(login_id,"different") and not a.update_identity("过期窗口","311"),"concurrent version rejects stale writer"):return
	if not check(b.set_lobby_choice("hall_theme","185"),"persist theme"):return
	var latest:=raw.path_join("%010d/profile.json"%int(b.current.rev));var previous:=raw.path_join("%010d/profile.json"%(int(b.current.rev)-1))
	if not check(FileAccess.file_exists(previous) and not FileAccess.get_file_as_string(latest).contains(pass_hint),"previous immutable generation is preserved; password absent"):return
	var backup_sha:=FileAccess.get_sha256(previous);a.logout();b.logout()
	# Damage the dedicated synthetic test record, never a live profile. Recovery must be explicit.
	var out:=FileAccess.open(latest,FileAccess.WRITE);out.store_string("QA deliberately truncated");out.close()
	if not check(not a.login(login_id,"next") and a.current.is_empty() and a.last_error.begins_with("档案损坏"),"no silent reset"):return
	if not check(a.login(login_id,"next",true) and a.current.nickname=="小将" and a.current.avatar=="311" and a.current.rev>=5 and FileAccess.get_sha256(previous)==backup_sha and FileAccess.get_file_as_string(latest)=="QA deliberately truncated","recovery appends without overwriting either source"):return
	a.logout()
	if not check(a.login("乙","anything") and a.current.avatar=="310" and a.current.nickname=="乙" and a.current.progress.is_empty(),"separate non-sensitive local profiles"):return
	print("LOCAL_PROFILE_TRANSACTIONS_PASS");quit(0)
