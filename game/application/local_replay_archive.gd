extends RefCounted
## Immutable account-local snapshots of completed games. Payloads keep the existing ReplayCodec schema.
const Replay := preload("res://rules/replay_codec.gd")
const SanJun := preload("res://content/pc_event_cards.gd")
const Supreme := preload("res://content/pc_native_1v1_table.gd")
const SupremeMatch := preload("res://rules/pc_native_1v1_match.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Country := preload("res://content/country_catalog.gd")
const Variants := preload("res://content/pc_card_variants.gd")
const Mid := preload("res://content/pc_midautumn_cards.gd")
const MIDAUTUMN_LATEST := "last-midautumn-pc-card-practice-v2.json"
const HULAO_LATEST := "last-hulao-pc-card-practice-v1.json"
const MAX_RECORD_BYTES := 2 * 1024 * 1024
const MAX_HEADER_BYTES := 1024
const SUBDIR := "archive-v1"
const SUFFIX := ".replay"
const RESULTS := {"lord":"主忠方胜","fan":"反贼方胜","nei":"内奸胜","draw":"平局","coalition":"联军胜","boss":"吕布方胜",
	"wei":"魏势力胜","shu":"蜀势力胜","wu":"吴势力胜","qun":"群势力胜"}


static func result_label(result: String) -> String:
	if result.begins_with("wild_") and result.trim_prefix("wild_").is_valid_int():
		return "野心家胜"
	if result.begins_with("ma_seat_") and result.trim_prefix("ma_seat_").is_valid_int():
		return "%d 号席胜" % (result.trim_prefix("ma_seat_").to_int()+1)
	return str(RESULTS.get(result, "已结算" if not result.is_empty() else "历史录像"))


static func entries(root: String) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	if root.is_empty():
		return items
	items = _headers(root)
	for id: String in _legacy_names():
		var prior := _legacy(root, id)
		if not prior.is_empty() and not _contains_payload(root,items,prior.sha256):
			prior.erase("payload")
			items.append(prior)
	items.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return a.finished_at > b.finished_at if a.finished_at != b.finished_at else a.id > b.id)
	return items


static func read_entry(root: String, id: String) -> Dictionary:
	if root.is_empty():
		return {"error":"尚未登录本地账号。"}
	if id.begins_with("legacy-"):
		var prior := _legacy(root,id)
		if prior.is_empty():
			return {"error":"旧录像缺失或无法读取。"}
		return {"data":JSON.parse_string(prior.payload),"mode":prior.mode,"ruleset":prior.ruleset}
	if not _valid_id(id):
		return {"error":"无效的录像编号。"}
	var path := root.path_join(SUBDIR).path_join(id + SUFFIX)
	var file := FileAccess.open(path, FileAccess.READ)
	var header := _header(file)
	if header.is_empty():
		return {"error":"录像索引不完整或无法读取。"}
	var raw := file.get_buffer(file.get_length()-file.get_position()).get_string_from_utf8()
	if raw.is_empty() or raw.sha256_text() != header.sha256:
		return {"error":"录像文件校验失败。"}
	var data: Variant = JSON.parse_string(raw)
	if not data is Dictionary or _mode(data) != header.mode or data.get("ruleset") != header.ruleset:
		return {"error":"录像格式或模式不匹配。"}
	return {"data":data,"mode":header.mode,"ruleset":header.ruleset}


static func capture(root: String, latest: String, record: Dictionary, winner: String, payload: String) -> Dictionary:
	var mode := _mode(record)
	var ruleset := String(record.get("ruleset",""))
	if root.is_empty() or mode.is_empty() or winner.is_empty() or payload.to_utf8_buffer().size() > MAX_RECORD_BYTES:
		return {"ok":false,"message":"当前录像无法归档。"}
	var legacy_id := _legacy_id(mode,ruleset)
	var preserve := false
	if FileAccess.file_exists(latest):
		var prior := _legacy(root,legacy_id)
		if prior.is_empty():
			# Keep a damaged prior file untouched. The new game can still be opened from its own entry.
			preserve = true
		elif not _contains_payload(root,_headers(root),prior.sha256):
			if not _append(root,prior.mode,prior.ruleset,"",prior.payload,prior.finished_at):
				return {"ok":false,"message":"无法保留上一局，未覆盖原录像。"}
	if not _append(root,mode,ruleset,winner,payload):
		return {"ok":false,"message":"本局录像无法归档，未覆盖原录像。"}
	return {"ok":true,"preserve_latest":preserve}


static func _contains_payload(root: String, items: Array[Dictionary], checksum: String) -> bool:
	for item: Dictionary in items:
		if item.sha256 == checksum and not read_entry(root,item.id).has("error"):
			return true
	return false


static func _append(root: String,mode: String,ruleset: String,winner: String,raw: String,stamp := -1) -> bool:
	var folder := root.path_join(SUBDIR)
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)) != OK:
		return false
	var micros := roundi(Time.get_unix_time_from_system()*1000000.0)
	var id := "%020d-%s" % [micros if stamp < 0 else stamp*1000000, Crypto.new().generate_random_bytes(8).hex_encode()]
	var path := folder.path_join(id+SUFFIX)
	var staged := path+".tmp"
	if FileAccess.file_exists(path) or FileAccess.file_exists(staged):
		return false
	var h := {"schema":1,"mode":mode,"ruleset":ruleset,"result":winner,
		"finished_at":int(micros / 1000000.0) if stamp < 0 else stamp,"sha256":raw.sha256_text()}
	var file := FileAccess.open(staged, FileAccess.WRITE)
	if file == null:
		return false
	var ok := file.store_line(JSON.stringify(h))
	ok = file.store_string(raw) and ok
	file.flush()
	ok = file.get_error() == OK and ok
	file.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(staged),ProjectSettings.globalize_path(path)) == OK


static func _headers(root: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var folder := root.path_join(SUBDIR)
	if not DirAccess.dir_exists_absolute(folder):return out
	for name: String in DirAccess.get_files_at(folder):
		var id := name.trim_suffix(SUFFIX)
		if not name.ends_with(SUFFIX) or not _valid_id(id):
			continue
		var h := _header(FileAccess.open(folder.path_join(name), FileAccess.READ))
		if not h.is_empty():
			h.id = id
			h.legacy = String(h.result).is_empty()
			out.append(h)
	return out


static func _header(file: FileAccess) -> Dictionary:
	if file == null or file.get_length() > MAX_RECORD_BYTES+MAX_HEADER_BYTES:
		return {}
	var buf := file.get_buffer(mini(MAX_HEADER_BYTES,file.get_length()))
	var newline := buf.find(10)
	if newline <= 0 or file.get_length()-newline-1 > MAX_RECORD_BYTES:
		return {}
	var h: Variant = JSON.parse_string(buf.slice(0,newline).get_string_from_utf8())
	if not h is Dictionary or h.get("schema") != 1 or not h.get("sha256") is String or not _valid_sha(h.sha256):
		return {}
	if not h.get("ruleset") is String or not h.get("result") is String or not (h.get("finished_at") is float or h.get("finished_at") is int):
		return {}
	if h.get("mode") not in ["army8","country",Supreme.ID,Variants.HULAO_MODE,Mid.MODE,SanJun.YUANSHOU_MODE] or (h.mode == "country" and not Country.OPTIONS.has(h.ruleset)) \
		or (h.mode == Variants.HULAO_MODE and h.ruleset != Variants.HULAO) \
		or (h.mode == SanJun.YUANSHOU_MODE and h.ruleset != SanJun.YUANSHOU) \
		or (h.mode == Supreme.ID and h.ruleset != SupremeMatch.RULESET) \
		or (h.mode == Mid.MODE and h.ruleset != Mid.SKILL_RULESET):
		return {}
	h.finished_at = int(h.finished_at)
	file.seek(newline+1)
	return h


static func _legacy_names() -> Dictionary:
	var names := {"legacy-army8":Army.MODES[Army.EIGHT].replay, "legacy-hulao-practice":HULAO_LATEST, "legacy-midautumn-practice":MIDAUTUMN_LATEST}
	for rule: String in Country.RECORD_NAMES:
		names[_legacy_id("country",rule)] = Country.RECORD_NAMES[rule]
	return names


static func _legacy_id(mode: String, ruleset: String) -> String:
	if mode == "army8":return "legacy-army8"
	if mode == Variants.HULAO_MODE:return "legacy-hulao-practice"
	if mode == Mid.MODE:return "legacy-midautumn-practice"
	if ruleset == Country.QUN:return "legacy-country"
	return "legacy-country-"+ruleset


static func _legacy(root: String, id: String) -> Dictionary:
	var name: String = _legacy_names().get(id,"")
	if name.is_empty():return {}
	var path := root.path_join(name)
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_RECORD_BYTES:return {}
	var raw := file.get_as_text()
	var data: Variant = JSON.parse_string(raw)
	if not data is Dictionary:return {}
	var mode := _mode(data)
	if mode.is_empty() or _legacy_id(mode,String(data.get("ruleset",""))) != id:return {}
	return {"id":id,"mode":mode,"ruleset":data.ruleset,"result":"","legacy":true,"finished_at":FileAccess.get_modified_time(path),
		"sha256":raw.sha256_text(),"payload":raw}


static func _mode(data: Dictionary) -> String:
	var mode := Replay.mode_id(data)
	if mode == Army.EIGHT:return "army8"
	if mode == SanJun.YUANSHOU_MODE and data.get("ruleset")==SanJun.YUANSHOU:return mode
	if mode == Supreme.ID and data.get("ruleset")==SupremeMatch.RULESET:return mode
	if mode == Country.ID and Country.OPTIONS.has(data.get("ruleset")):return "country"
	if mode == Variants.HULAO_MODE and data.get("ruleset") == Variants.HULAO:return mode
	if mode == Mid.MODE and data.get("ruleset") == Mid.SKILL_RULESET:return mode
	return ""


static func _valid_id(id: String) -> bool:
	return id.length() == 37 and id[20] == "-" and id.left(20).is_valid_int() and not id.left(20).begins_with("-") and id.right(16).is_valid_hex_number(false)


static func _valid_sha(digest: String) -> bool:
	return digest.length() == 64 and digest.is_valid_hex_number(false) and not digest.begins_with("-")
