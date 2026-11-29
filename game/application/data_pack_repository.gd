extends RefCounted
## Installs and selects checked archives in the host's store. Archive files are
## content-addressed and never overwritten; a selection affects the next match.

const Format := preload("res://content/data_pack_format.gd")
const Zip := preload("res://content/data_pack_zip.gd")
const ROOT := "user://identity-packs-v1"
const INDEX := "enabled.json"
const INSTALLED_LIMIT := 24

var notice := ""
var _root: String
var _installed := {}
var _enabled: Array = []
var _texture_refs: Array = []
var _textures := {}


func _init(root := ROOT) -> void:
	_root = ProjectSettings.globalize_path(root).simplify_path()
	_reload()


func _reload() -> void:
	var home := DirAccess.open(_root.get_base_dir())
	var dirs := DirAccess.open(_root)
	if dirs == null:
		return # No writes at startup.
	if home == null or home.is_link(_root.get_file()):
		notice = "扩展目录是链接或不可读；未读取。"
		return
	var count := 0
	for name in dirs.get_files():
		var digest: String = name.trim_suffix(".zip")
		if not name.ends_with(".zip") or not Format.is_hash(digest):
			continue
		count += 1
		if count > INSTALLED_LIMIT:
			notice = "扩展库条目过多，请另存不使用的归档。"
			break
		var checked := _read_installed(digest)
		if checked.ok:
			_installed[digest] = checked.pack
		else:
			notice = "已忽略校验失败的扩展归档；原文件保留。"
	if FileAccess.file_exists(_root.path_join(INDEX)):
		var saved := _read_input(_root.path_join(INDEX), Zip.JSON_LIMIT) if not dirs.is_link(INDEX) else PackedByteArray()
		var selection: Variant = Format.parse_json(saved)
		var activated := _catalog_for(selection, false)
		if not activated.ok:
			notice = "未启用旧扩展清单：" + String(activated.message)
			return
		_enabled = selection


func listings() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for pack: Dictionary in _installed.values():
		var ref: Dictionary = pack.ref
		rows.append({"ref":ref.duplicate(), "label":pack.label, "license":pack.license,
			"provenance":pack.provenance, "enabled":ref in _enabled, "hero_count":pack.heroes.size()})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (String(a.ref.id) + " " + String(a.ref.version)) < (String(b.ref.id) + " " + String(b.ref.version)))
	return rows


func import_zip(path: String) -> Dictionary:
	if path.get_extension().to_lower() != "zip":
		return Zip.problem("file_type", "请选择数据包 ZIP，不加载脚本或其他内容。")
	var bytes := _read_input(path, Zip.ARCHIVE_LIMIT)
	if bytes.is_empty():
		return Zip.problem("zip_size", "ZIP 不可读、为空或超过 4 MiB。")
	var verdict := Format.load_bytes(bytes)
	if not verdict.ok:
		return verdict
	var pack: Dictionary = verdict.pack
	var digest: String = pack.ref.sha256
	if _installed.has(digest):
		return {"ok":true, "code":"existing", "message":"这份内容已导入，启用状态不变。"}
	for saved: Dictionary in _installed.values():
		if saved.ref.id == pack.ref.id and saved.ref.version == pack.ref.version:
			return Zip.problem("version_conflict", "同 ID / 版本已有不同内容。请作者提升版本号，不会覆盖旧包。")
	if _installed.size() >= INSTALLED_LIMIT:
		return Zip.problem("store_limit", "扩展库已达 24 份归档上限。")
	# Install requires the declared exact versions to be physically available.
	# They do not have to be enabled until a new match is assembled.
	for dependency: String in pack.dependencies:
		var version: String = pack.dependencies[dependency]
		if not _installed.values().any(func(p: Dictionary) -> bool:
			return p.ref.id == dependency and p.ref.version == version):
			return Zip.problem("missing_dependency", "先导入依赖 %s @ %s。" % [dependency, version])
	if not _write(digest + ".zip", bytes, false):
		return Zip.problem("storage", "无法安全写入扩展库，未覆盖任何已有包。")
	_installed[digest] = pack
	return {"ok":true, "code":"installed", "message":"已导入「%s」。点击启用后，新开的身份局才会加载。" % pack.label}


func set_enabled(digest: String, enabled: bool) -> Dictionary:
	if not _installed.has(digest):
		return Zip.problem("missing_pack", "要切换的数据包不存在。")
	var selected := _enabled.duplicate(true)
	var ref: Dictionary = _installed[digest].ref
	if enabled and ref not in selected:
		selected.append(ref.duplicate())
	elif not enabled:
		selected.erase(ref)
	selected.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.id) < String(b.id))
	var compiled := _catalog_for(selected, true)
	if not compiled.ok:
		return compiled
	if not _write(INDEX, (JSON.stringify(selected, "", true) + "\n").to_utf8_buffer(), true):
		return Zip.problem("storage", "无法保存启用状态，原选择未改变。")
	_enabled = selected
	return {"ok": true, "message": "已保存下局的启用状态；当前牌局不改动。"}


func enabled_catalog() -> Dictionary:
	var result := _catalog_for(_enabled, true)
	if not result.ok:
		notice = "启用选择未载入：" + String(result.message)
		return Format.EMPTY.duplicate(true)
	return result.catalog


func resolve_record(rows: Variant) -> Dictionary:
	return _catalog_for(rows, true)


func image_textures(refs: Array) -> Dictionary[String, Texture2D]:
	var result: Dictionary[String, Texture2D] = {}
	if refs == _texture_refs:
		result.assign(_textures)
		return result
	for ref: Dictionary in refs:
		var digest: String = ref.sha256
		if not _installed.has(digest):
			continue
		for hero: String in _installed[digest].images:
			var img := Format.decode_portrait(_installed[digest].images[hero])
			if img != null:
				result[hero] = ImageTexture.create_from_image(img)
	# Only keep textures for the most recently requested package set.
	_texture_refs = refs.duplicate(true)
	_textures = result.duplicate()
	return result


func _catalog_for(refs: Variant, fresh: bool) -> Dictionary:
	if not Format.valid_refs(refs):
		return Zip.problem("pack_conflict", "包清单格式无效、条目重复或多个版本同时启用。")
	var selected := []
	for row: Dictionary in refs:
		var digest: String = row.sha256
		var pack: Dictionary = _installed.get(digest, {})
		if fresh:
			var rechecked := _read_installed(digest)
			pack = rechecked.get("pack", {})
		if pack.is_empty() or pack.ref != row:
			return Zip.problem("missing_pack", "缺少或已损坏的内容包：%s @ %s（%s）。" % [row.id,row.version,digest.left(12)])
		if fresh:
			_installed[digest] = pack
		selected.append(pack)
	return Format.compose(selected)


func _read_installed(digest: String) -> Dictionary:
	var dirs := DirAccess.open(_root)
	var home := DirAccess.open(_root.get_base_dir())
	var name := digest + ".zip"
	if dirs == null or home == null or home.is_link(_root.get_file()) or dirs.is_link(name):
		return Zip.problem("storage", "扩展库不是安全的本机目录。")
	var bytes := _read_input(_root.path_join(name), Zip.ARCHIVE_LIMIT)
	if bytes.is_empty() or Zip.digest(bytes) != digest:
		return Zip.problem("storage", "扩展归档不存在或指纹不符。")
	return Format.load_bytes(bytes)


static func _read_input(path: String, limit: int) -> PackedByteArray:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return PackedByteArray()
	var length := f.get_length()
	if length < 1 or length > limit:
		return PackedByteArray()
	var data := f.get_buffer(length)
	if data.size() != length or f.get_length() != length:
		return PackedByteArray()
	return data


func _write(name: String, bytes: PackedByteArray, replace_setting: bool) -> bool:
	var base := DirAccess.open(_root.get_base_dir())
	if base == null or base.is_link(_root.get_file()):
		return false
	if not DirAccess.dir_exists_absolute(_root) and base.make_dir(_root.get_file()) != OK:
		return false
	var dirs := DirAccess.open(_root)
	if dirs == null or dirs.is_link(name) or (not replace_setting and dirs.file_exists(name)):
		return false
	var final := _root.path_join(name)
	var suffix := "%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var pending := _root.path_join("pending-" + suffix)
	if FileAccess.file_exists(pending) or dirs.is_link(pending.get_file()):
		return false
	var handle := FileAccess.open(pending, FileAccess.WRITE)
	if handle == null or not handle.store_buffer(bytes):
		return false
	handle.flush()
	var good := handle.get_error() == OK
	handle.close()
	if not good or _read_input(pending, Zip.ARCHIVE_LIMIT) != bytes:
		return false
	if not replace_setting and dirs.file_exists(name):
		return false
	return DirAccess.rename_absolute(pending, final) == OK
