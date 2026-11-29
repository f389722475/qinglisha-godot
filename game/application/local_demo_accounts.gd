extends RefCounted
## This is a local profile selector, NOT authentication. No password, password hash, token or online identifier is stored.
const SCHEMA := 1
const Hall := preload("res://application/lobby_catalog.gd")
var base := "user://qingli-demo-v1/profiles"
var current := {}
var _key := ""
var _rev := 0
var last_error := ""

func _fail(msg: String) -> bool:
	last_error=msg
	return false

func _dir(id: String) -> String:
	return base.path_join(id)

func _versions(id: String) -> Array[int]:
	var result: Array[int]=[]
	var d:=DirAccess.open(_dir(id))
	if d:
		for name in d.get_directories():
			if name.length()==10 and name.is_valid_int() and name=="%010d"%name.to_int() and name.to_int()>0:result.append(name.to_int())
	result.sort();return result

func _read(id: String, rev: int) -> Dictionary:
	var f:=FileAccess.open(_dir(id).path_join("%010d/profile.json"%rev),FileAccess.READ)
	if f==null or f.get_length()>1024*1024:return {}
	var json:=JSON.new()
	if json.parse(f.get_as_text())!=OK:return {}
	var envelope=json.data
	if not envelope is Dictionary or not envelope.get("body") is String or String(envelope.body).sha256_text()!=envelope.get("hash"):return {}
	if json.parse(envelope.body)!=OK:return {}
	var item=json.data
	if not item is Dictionary or int(item.get("schema",0))!=SCHEMA or int(item.get("rev",0))!=rev:return {}
	if not item.get("account") is String or String(item.account).sha256_text()!=id or not item.get("prefs") is String or not item.get("progress") is Dictionary:return {}
	return item

func _commit(id: String, snap: Dictionary, expected: int) -> bool:
	var dir:=ProjectSettings.globalize_path(_dir(id))
	if DirAccess.make_dir_recursive_absolute(dir)!=OK:return _fail("无法写入本地档案")
	var versions:=_versions(id)
	if (0 if versions.is_empty() else versions.back())!=expected:return _fail("档案已在其他窗口更新，请重新登录")
	# Publish a complete immutable generation. A failed write never truncates an earlier save;
	# an interrupted unpublished stage is ignored. Concurrent writers cannot replace a nonempty directory.
	var n:=expected+1
	var stage:=dir.path_join("pending-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec()))
	if DirAccess.make_dir_absolute(stage)!=OK:return _fail("无法创建本地档案")
	var next:=snap.duplicate(true);next.rev=n;next.schema=SCHEMA
	var payload:=JSON.stringify(next)
	var f:=FileAccess.open(stage.path_join("profile.json"),FileAccess.WRITE)
	if f==null:return _fail("无法写入本地档案")
	var ok:=f.store_string(JSON.stringify({"body":payload,"hash":payload.sha256_text()}));f.flush()
	var err:=f.get_error();f.close()
	if not ok or err!=OK or DirAccess.rename_absolute(stage,dir.path_join("%010d"%n))!=OK:return _fail("本地档案未保存")
	current=next;_key=id;_rev=n;last_error="";return true

func login(account: String, password: String, restore_previous:=false) -> bool:
	if account.is_empty() or password.is_empty():return _fail("请输入账号和密码")
	if not _key.is_empty():return _fail("请先退出当前账号")
	var id:=account.sha256_text(); var versions:=_versions(id);var last:=0 if versions.is_empty() else int(versions.back())
	var record:Dictionary
	if last:
		record=_read(id,last)
		if record.is_empty():
			if not restore_previous:return _fail("档案损坏，可选择恢复上一份")
			for i in range(versions.size()-2,-1,-1):
				record=_read(id,versions[i])
				if not record.is_empty():break
			if record.is_empty():return _fail("未找到完好的旧档案")
	else:record={"account":account,"prefs":"","progress":{}}
	# Add display fields to a new generation of old profiles without changing the login key or replays.
	if not valid_nickname(str(record.get("nickname",""))):
		var suggested:=account.strip_edges().left(16)
		record.nickname=suggested if valid_nickname(suggested) else "本地玩家"
	if not Hall.heads().has(str(record.get("avatar",""))):record.avatar=Hall.DEFAULT_HEAD
	for key:String in Hall.CHOICES:
		if not Hall.CHOICES[key].has(record.get(key,"")):record[key]=Hall.CHOICES[key].keys()[0]
	record.last_login=Time.get_unix_time_from_system()
	return _commit(id,record,last)

static func valid_nickname(value:String)->bool:
	if value.is_empty() or value.length()>16 or value!=value.strip_edges():return false
	for i in value.length():
		var c:=value.unicode_at(i)
		if c<32 or (c>=127 and c<=159) or c==0x2028 or c==0x2029:return false
	return true

func update_identity(nick:String, avatar_id:String)->bool:
	if _key.is_empty():return _fail("未登录")
	nick=nick.strip_edges()
	if not valid_nickname(nick):return _fail("请输入 1 至 16 个可显示的昵称字符")
	if not Hall.heads().has(avatar_id):return _fail("请选择本机可用的头像")
	if current.nickname==nick and current.avatar==avatar_id:return true
	var next:=current.duplicate(true);next.nickname=nick;next.avatar=avatar_id
	return _commit(_key,next,_rev)

func set_lobby_choice(key:String,value:String)->bool:
	if _key.is_empty() or not Hall.CHOICES.has(key) or not Hall.CHOICES[key].has(value):return _fail("无效的大厅选项")
	if current[key]==value:return true
	var next:=current.duplicate(true);next[key]=value;return _commit(_key,next,_rev)

func _hall_app_path() -> String:
	return base.get_base_dir().path_join("hall-app-settings-v1.cfg")

func hall_blank_switch_enabled() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(_hall_app_path()) != OK: return true
	# UserConfig appData / SetMenuLobbyStyleSet: absent (nil) defaults on.
	return cfg.get_value("lobby","lobbytouchtwo_2026",true) != false

func set_hall_blank_switch_enabled(enabled: bool) -> bool:
	var path := _hall_app_path()
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(path) and cfg.load(path) != OK:
		return _fail("本机大厅开关配置无法读取")
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir())) != OK:
		return _fail("无法创建本机大厅开关配置")
	cfg.set_value("lobby","lobbytouchtwo_2026",enabled)
	if cfg.save(path) != OK: return _fail("本机大厅开关未保存")
	last_error = ""
	return true

func last_welcome_options()->Dictionary:
	var pick:={"theme":Hall.DEFAULT_THEME,"motion":true,"music":50}
	var names:=recent()
	if names.is_empty():return pick
	var id:=names[0].sha256_text();var versions:=_versions(id)
	for i in range(versions.size()-1,-1,-1):
		var rec:=_read(id,versions[i])
		if not rec.is_empty():
			var key:=str(rec.get("welcome_theme","follow"))
			if key=="follow":key=str(rec.get("hall_theme",Hall.DEFAULT_THEME))
			pick.theme=key if key in ["185","186","stock"] else Hall.DEFAULT_THEME
			var cfg:=ConfigFile.new()
			if cfg.parse(str(rec.get("prefs","")))==OK:
				pick.motion=cfg.get_value("display","motion","full")!="off"
				var volume:Variant=cfg.get_value("audio","music",50)
				var enabled:Variant=cfg.get_value("audio","music_enabled",true)
				if enabled is bool and not enabled:pick.music=0
				elif volume is int:pick.music=clampi(volume,0,100)
			break
	return pick

func logout() -> void:
	current={};_key="";_rev=0;last_error=""

func recent() -> Array[String]:
	var rows:Array[Dictionary]=[];var names:Array[String]=[];var d:=DirAccess.open(base)
	if d:
		for id in d.get_directories():
			if id.length()!=64 or not id.is_valid_hex_number(false):continue
			var vs:=_versions(id)
			for j in range(vs.size()-1,-1,-1):
				var record:=_read(id,vs[j])
				if not record.is_empty():rows.append(record);break
	rows.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return float(a.last_login)>float(b.last_login))
	for i in mini(rows.size(),8): names.append(rows[i].account)
	return names

func save_preferences(encoded: String) -> bool:
	if _key.is_empty():return _fail("未登录")
	if current.prefs==encoded:return true
	var next:=current.duplicate(true);next.prefs=encoded;return _commit(_key,next,_rev)

func record_finish(id: String) -> bool:
	if _key.is_empty() or id not in ["army8","country","landlord",preload("res://content/pc_event_cards.gd").YUANSHOU_MODE,preload("res://content/pc_native_1v1_table.gd").ID,preload("res://content/pc_card_variants.gd").HULAO_MODE,preload("res://content/pc_midautumn_cards.gd").MODE]:
		return _fail("无效的对局记录")
	var next:=current.duplicate(true);next.progress[id]=int(next.progress.get(id,0))+1
	return _commit(_key,next,_rev)

func replay_dir() -> String:
	return _dir(_key).path_join("replays") if not _key.is_empty() else ""
