extends RefCounted
## Data-pack ZIP envelope. Parse the same in-memory bytes that we consume;
## nothing takes a ZIP entry name as a filesystem path. PKWARE APPNOTE §4.3/4.4.

const ARCHIVE_LIMIT := 4 * 1024 * 1024
const TOTAL_LIMIT := 6 * 1024 * 1024
const PNG_LIMIT := 1024 * 1024
const JSON_LIMIT := 48 * 1024
const FILE_LIMIT := 32
const RATIO_LIMIT := 128
const EOCD := 0x06054b50
const CENTRAL := 0x02014b50
const LOCAL := 0x04034b50
const DESCRIPTOR := 0x08074b50
const REQUIRED := ["manifest.json", "characters.json", "skills.json", "translations/zh-CN.json"]
const DIRECTORIES := ["assets/", "translations/"]
static var _crc: PackedInt64Array


static func problem(code: String, info: String) -> Dictionary:
	return {"ok": false, "code": code, "message": info}


static func _word_id(value: String) -> bool:
	if value.is_empty() or not (value.unicode_at(0) in range(97, 123)):
		return false
	var underscore := false
	for n in value.to_ascii_buffer():
		if n == 95 and not underscore:
			underscore = true
		elif (n >= 97 and n <= 122) or (n >= 48 and n <= 57):
			underscore = false
		else:
			return false
	return not underscore


static func asset_path(name: String) -> bool:
	return name.length() <= 80 and name.begins_with("assets/") and name.ends_with(".png") \
		and _word_id(name.trim_prefix("assets/").trim_suffix(".png"))


static func digest(data: PackedByteArray) -> String:
	var sha := HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	sha.update(data)
	return sha.finish().hex_encode()


static func read_archive(data: PackedByteArray) -> Dictionary:
	var size := data.size()
	if size < 22 or size > ARCHIVE_LIMIT:
		return problem("zip_size", "ZIP 大小不在许可范围（最大 4 MiB）。")
	var end := -1
	for i in range(size - 22, maxi(-1, size - 22 - 65535 - 1), -1):
		if data.decode_u32(i) == EOCD and data.decode_u16(i + 20) == size - i - 22:
			end = i
			break
	if end < 0:
		return problem("zip_index", "未找到有效 ZIP 目录。")
	var items := data.decode_u16(end + 10)
	var first := data.decode_u32(end + 16)
	if (data.decode_u32(end + 4) != 0 or items != data.decode_u16(end + 8) or items not in range(4, FILE_LIMIT + 1)
			or first < 30 or first + data.decode_u32(end + 12) != end):
		return problem("zip_index", "目录有越界、分卷、ZIP64 或条目超限。")
	var rows: Array[Dictionary] = []
	var names := {}
	var total := 0
	var pos := first
	for i in items:
		if pos + 46 > end or data.decode_u32(pos) != CENTRAL or data.decode_u16(pos + 34) != 0:
			return problem("zip_index", "中央目录记录损坏或指向其他卷。")
		var flags := data.decode_u16(pos + 8)
		var method := data.decode_u16(pos + 10)
		var crc := data.decode_u32(pos + 16)
		var packed := data.decode_u32(pos + 20)
		var plain := data.decode_u32(pos + 24)
		var name_size := data.decode_u16(pos + 28)
		var extra := data.decode_u16(pos + 30)
		var local := data.decode_u32(pos + 42)
		var name_at := pos + 46
		var after := name_at + name_size + extra + data.decode_u16(pos + 32)
		if name_size < 1 or name_size > 80 or after > end:
			return problem("zip_path", "条目路径不合法。")
		var raw_name := data.slice(name_at, name_at + name_size)
		for byte in raw_name:
			if byte < 32 or byte >= 127:
				return problem("zip_path", "条目路径必须使用固定的 ASCII 文件名。")
		var name := raw_name.get_string_from_ascii()
		var directory := name in DIRECTORIES
		if not directory and name not in REQUIRED and not asset_path(name):
			return problem("zip_path", "ZIP 包含未许可的路径或文件类型。")
		var key := name.to_lower()
		if names.has(key):
			return problem("zip_duplicate", "ZIP 存在重复或大小写冲突的条目。")
		names[key] = true
		var attr := data.decode_u32(pos + 38)
		var type := (attr >> 16) & 0xf000
		if type not in [0, 0x4000 if directory else 0x8000] or (not directory and (attr & 0x10) != 0):
			return problem("zip_link", "不接受链接、设备或伪装目录。")
		if (method not in [0, 8] or (flags & ~(0x080e if method == 8 else 0x0808)) != 0
				or not _safe_extra(data, name_at + name_size, extra)):
			return problem("zip_method", "仅支持未加密的 Store / Deflate ZIP（无 ZIP64）。")
		if directory:
			if plain != 0 or packed != 0 or crc != 0 or method != 0:
				return problem("zip_path", "目录占位条目不能携带内容。")
		elif (plain < 1 or plain > (PNG_LIMIT if asset_path(name) else JSON_LIMIT)
				or packed < 1 or packed > ARCHIVE_LIMIT or (method == 0 and packed != plain)
				or (method == 8 and plain > packed * RATIO_LIMIT)):
			return problem("zip_bounds", "ZIP 条目大小或解压比例超限。")
		total += plain
		if total > TOTAL_LIMIT:
			return problem("zip_bounds", "ZIP 总解压大小超限。")
		rows.append({"name": name, "raw": raw_name, "local": local, "directory": directory,
			"flags": flags, "method": method, "crc": crc, "packed": packed, "plain": plain})
		pos = after
	if pos != end or not REQUIRED.all(func(name: String) -> bool: return names.has(name.to_lower())):
		return problem("zip_manifest", "缺少清单、武将、技能或简体中文翻译。")
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.local) < int(b.local))
	pos = 0
	# Validate every local extent before decoding any payload.
	for row: Dictionary in rows:
		if pos != int(row.local) or pos + 30 > first or data.decode_u32(pos) != LOCAL:
			return problem("zip_layout", "ZIP 局部记录重叠、缺失或含隐藏前缀。")
		var nl := data.decode_u16(pos + 26)
		var xl := data.decode_u16(pos + 28)
		var content := pos + 30 + nl + xl
		if (content + int(row.packed) > first or data.decode_u16(pos + 6) != row.flags
				or data.decode_u16(pos + 8) != row.method or nl != row.raw.size()
				or data.slice(pos + 30, pos + 30 + nl) != row.raw or not _safe_extra(data, pos + 30 + nl, xl)):
			return problem("zip_layout", "局部记录与中心目录不一致。")
		var local_crc := data.decode_u32(pos + 14)
		var local_packed := data.decode_u32(pos + 18)
		var local_plain := data.decode_u32(pos + 22)
		row.content = content
		pos = content + int(row.packed)
		if (int(row.flags) & 8) != 0:
			if ((local_crc not in [0, row.crc]) or (local_packed not in [0, row.packed])
					or (local_plain not in [0, row.plain])):
				return problem("zip_layout", "流式 ZIP 局部校验值与中央目录冲突。")
			# Optional signature. When a CRC equals the signature, prefer the
			# descriptor without a signature if all its fields match.
			if not _matches_record(data, pos, first, row):
				if pos + 4 > first or data.decode_u32(pos) != DESCRIPTOR or not _matches_record(data, pos + 4, first, row):
					return problem("zip_layout", "流式 ZIP 数据描述符不一致。")
				pos += 4
			pos += 12
		elif local_crc != row.crc or local_packed != row.packed or local_plain != row.plain:
			return problem("zip_layout", "文件大小或 CRC 在两个目录中不一致。")
	if pos != first:
		return problem("zip_layout", "局部记录与中央目录之间含额外数据。")
	var files := {}
	for row: Dictionary in rows:
		if row.directory:
			continue
		var content := int(row.content)
		var payload := data.slice(content, content + int(row.packed))
		if int(row.method) == 8:
			# ZIP contains raw deflate. A gzip envelope with the ZIP CRC and
			# ISIZE uses zlib's checksum verification, never unbounded inflate.
			var wrapped := PackedByteArray([31,139,8,0,0,0,0,0,0,255])
			wrapped.append_array(payload)
			var trailer := PackedByteArray()
			trailer.resize(8)
			trailer.encode_u32(0, row.crc)
			trailer.encode_u32(4, row.plain)
			wrapped.append_array(trailer)
			payload = wrapped.decompress(int(row.plain), FileAccess.COMPRESSION_GZIP)
		if payload.size() != int(row.plain) or _checksum(payload) != int(row.crc):
			return problem("zip_checksum", "条目损坏或解压校验失败：" + String(row.name))
		files[row.name] = payload
	return {"ok": true, "files": files}


static func _matches_record(data: PackedByteArray, at: int, limit: int, row: Dictionary) -> bool:
	return at + 12 <= limit and data.decode_u32(at) == row.crc \
		and data.decode_u32(at + 4) == row.packed and data.decode_u32(at + 8) == row.plain


static func _safe_extra(data: PackedByteArray, at: int, span: int) -> bool:
	var end := at + span
	while at < end:
		# Disallow alternate Unicode path metadata and ZIP64 sizes.
		if at + 4 > end or data.decode_u16(at) in [0x0001, 0x7075]:
			return false
		at += 4 + data.decode_u16(at + 2)
	return at == end


static func _checksum(data: PackedByteArray) -> int:
	if _crc.is_empty():
		_crc.resize(256)
		for n in 256:
			var x := n
			for i in 8:
				x = (x >> 1) ^ (0xedb88320 if (x & 1) else 0)
			_crc[n] = x
	var value := 0xffffffff
	for byte in data:
		value = _crc[(value ^ byte) & 255] ^ (value >> 8)
	return value ^ 0xffffffff
