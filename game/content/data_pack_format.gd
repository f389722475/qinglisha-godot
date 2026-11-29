extends RefCounted
## API v1: strictly typed, data-only hero declarations and two bounded skill
## operations. No paths resolved through ResourceLoader, no scripts or scenes.

const Zip := preload("res://content/data_pack_zip.gd")
const API := 1
const MAX_PACKS := 6
const MAX_HEROES := 6
const MAX_SKILLS := 12
const CAMPS := {"wei":"魏", "shu":"蜀", "wu":"吴", "qun":"群"}
const MANIFEST := ["id", "version", "apiVersion", "dependencies", "entryKinds", "contentHashes", "assets", "license", "provenance"]
const EMPTY := {"packages": [], "heroes": {}, "skills": {}}


static func load_bytes(bytes: PackedByteArray) -> Dictionary:
	var archive := Zip.read_archive(bytes)
	if not archive.ok:
		return archive
	var files: Dictionary = archive.files
	var m: Variant = parse_json(files["manifest.json"])
	if not _keys(m, MANIFEST) or not is_id(m.id) or not _version(m.version) or not _whole(m.apiVersion, API, API):
		return Zip.problem("manifest", "manifest.json 缺字段、不符合命名规则或 API 版本不同。")
	if not _text(m.license, 1, 64) or not _text(m.provenance, 1, 256):
		return Zip.problem("provenance", "必须声明许可和素材来源（仅校验格式）。")
	if not m.contentHashes is Dictionary or not m.assets is Dictionary or not m.dependencies is Array or m.dependencies.size() > MAX_PACKS:
		return Zip.problem("manifest", "清单中的哈希、素材或依赖字段类型错误。")
	var deps := {}
	for dep in m.dependencies:
		if not _keys(dep, ["id", "version"]) or not is_id(dep.id) or not _version(dep.version) or deps.has(dep.id):
			return Zip.problem("dependencies", "依赖必须是不同包的精确版本，不支持通配符。")
		if dep.id == m.id:
			return Zip.problem("cycle", "数据包不能依赖自己。")
		deps[dep.id] = dep.version
	if files.size() != m.contentHashes.size() + 1 or m.contentHashes.has("manifest.json"):
		return Zip.problem("checksums", "清单必须覆盖所有非清单文件的 SHA-256。")
	for name: String in files:
		if name != "manifest.json" and (not is_hash(m.contentHashes.get(name)) or Zip.digest(files[name]) != m.contentHashes[name]):
			return Zip.problem("checksums", "SHA-256 不符：" + name)
		if Zip.asset_path(name) and m.assets.get(name) != "portrait":
			return Zip.problem("assets", "PNG 必须声明为 portrait：" + name)
	for file in m.assets:
		if not Zip.asset_path(file) or not files.has(file) or m.assets[file] != "portrait":
			return Zip.problem("assets", "素材引用不存在或不属于头像白名单。")

	var translations: Variant = parse_json(files["translations/zh-CN.json"])
	var heroes: Variant = parse_json(files["characters.json"])
	var skills: Variant = parse_json(files["skills.json"])
	if (not translations is Dictionary or not _text(translations.get("pack.name"), 1, 36)
			or not heroes is Array or heroes.size() < 1 or heroes.size() > MAX_HEROES
			or not skills is Array or skills.size() > MAX_SKILLS):
		return Zip.problem("content", "武将、技能或翻译 JSON 无效或超限。")
	var kinds := ["characters"] if skills.is_empty() else ["characters", "skills"]
	if m.entryKinds != kinds:
		return Zip.problem("entry_kinds", "入口只能是 characters，或 characters 加 skills。")
	var prefix := "pkg_" + String(m.id) + "__"
	var translated := ["pack.name"]
	var compiled := {}
	for skill in skills:
		var normalized := _skill(skill, translations)
		if normalized.is_empty() or compiled.has(prefix + skill.id):
			return Zip.problem("skill", "技能 ID、翻译或触发／效果不在 API v1 白名单。")
		translated.append_array(["skill." + skill.id, "skill." + skill.id + ".desc"])
		compiled[prefix + skill.id] = normalized
	var profiles := {}
	var portrait_paths := {}
	var used_paths := {}
	var used_skills := {}
	for hero in heroes:
		if (not _keys(hero, ["id", "faction", "hp", "female", "skills", "portrait"])
				or not is_id(hero.id) or not CAMPS.has(hero.faction) or not hero.female is bool
				or not _whole(hero.hp, 1, 4) or not hero.skills is Array or hero.skills.size() > 2 or not hero.portrait is String):
			return Zip.problem("hero", "武将 ID、势力、体力、技能或画像字段不合规。")
		var name_key := "hero." + String(hero.id)
		if profiles.has(prefix + hero.id) or not _text(translations.get(name_key), 2, 3):
			return Zip.problem("hero", "武将重复，或名称不符合当前原版牌桌的 2–3 字限制。")
		translated.append(name_key)
		var ids: Array[String] = []
		var descriptions: Array[String] = []
		var title := ""
		var secondary := ""
		for id in hero.skills:
			if not is_id(id) or not compiled.has(prefix + id) or (prefix + id) in ids:
				return Zip.problem("skill_ref", "武将引用了不存在、非本包或重复的技能。")
			ids.append(prefix + id)
			used_skills[prefix + id] = true
			var spec: Dictionary = compiled[prefix + id]
			if title.is_empty():
				title = spec.name
			else:
				secondary = spec.name
			descriptions.append("%s：%s" % [spec.name, spec.desc])
		if not hero.portrait.is_empty():
			if not m.assets.has(hero.portrait):
				return Zip.problem("assets", "武将画像必须引用本包声明的 PNG。")
			portrait_paths[prefix + hero.id] = hero.portrait
			used_paths[hero.portrait] = true
		var info := {"name":translations[name_key], "faction":CAMPS[hero.faction], "female":hero.female,
			"hp":int(hero.hp), "skill":ids[0] if not ids.is_empty() else "", "skill_name":title if not title.is_empty() else "无技能",
			"desc":"\n".join(descriptions), "pack_skills":ids}
		if ids.size() == 2:
			info.secondary = ids[1]
			info.secondary_name = secondary
		profiles[prefix + hero.id] = info
	if used_paths.size() != m.assets.size() or used_skills.size() != compiled.size() or not _keys(translations, translated):
		return Zip.problem("references", "发现未引用的技能、翻译或素材；包必须自包含。")
	for file: String in used_paths:
		if decode_portrait(files[file]) == null:
			return Zip.problem("portrait", "仅接受无附加块的 8-bit RGB(A) PNG（最大 512×512）：" + file)
	var portraits := {}
	for id: String in portrait_paths:
		portraits[id] = files[portrait_paths[id]]
	return {"ok": true, "pack": {"ref":{"id":m.id,"version":m.version,"sha256":Zip.digest(bytes)},
		"label":translations["pack.name"], "license":m.license, "provenance":m.provenance,
		"dependencies":deps, "heroes":profiles, "skills":compiled, "images":portraits}}


static func _skill(data: Variant, labels: Dictionary) -> Dictionary:
	if not data is Dictionary or not is_id(data.get("id")) or not data.get("effect") is Dictionary:
		return {}
	var label := "skill." + String(data.id)
	if not _text(labels.get(label), 1, 5) or not _text(labels.get(label + ".desc"), 1, 180):
		return {}
	var op: Dictionary = data.effect
	var result := {"name": labels[label], "desc": labels[label + ".desc"]}
	match data.get("trigger"):
		"turn_end":
			if not _keys(data,["id","trigger","optional","effect"]) or not data.optional is bool or not data.optional \
					or not _keys(op,["op","count"]) or op.op != "draw" or not _whole(op.count,1,2):
				return {}
			result.merge({"trigger":"turn_end", "count":int(op.count)})
		"response":
			if not _keys(data,["id","trigger","filter","effect"]) or not _keys(data.filter,["zone","color"]) \
					or data.filter.zone != "hand" or data.filter.color not in ["red","black"] \
					or not _keys(op,["op","card"]) or op.op != "view_as" or op.card not in ["sha","shan"]:
				return {}
			result.merge({"trigger":"response", "color":data.filter.color, "card":op.card})
		_:
			return {}
	return result


static func compose(packs: Array) -> Dictionary:
	if packs.size() > MAX_PACKS:
		return Zip.problem("active_limit", "同时启用的数据包数量超过上限。")
	var by_id := {}
	for pack: Dictionary in packs:
		if by_id.has(pack.ref.id):
			return Zip.problem("pack_conflict", "不能同时启用一个包的多个副本／版本：" + String(pack.ref.id))
		by_id[pack.ref.id] = pack
	for pack: Dictionary in packs:
		for dep: String in pack.dependencies:
			if not by_id.has(dep) or by_id[dep].ref.version != pack.dependencies[dep]:
				return Zip.problem("missing_dependency", "需要同时启用依赖 %s @ %s。" % [dep, pack.dependencies[dep]])
	var visited := {}
	var active := {}
	for id: String in by_id:
		if _cycles(id, by_id, visited, active):
			return Zip.problem("cycle", "检测到数据包依赖循环。")
	var all := EMPTY.duplicate(true)
	var ids := by_id.keys()
	ids.sort()
	for id: String in ids:
		var pack: Dictionary = by_id[id]
		all.packages.append(pack.ref.duplicate())
		all.heroes.merge(pack.heroes)
		all.skills.merge(pack.skills)
	return {"ok": true, "catalog": all.duplicate(true)}


static func _cycles(id: String, catalog: Dictionary, visited: Dictionary, active: Dictionary) -> bool:
	if active.has(id):
		return true
	if visited.has(id):
		return false
	active[id] = true
	for dep: String in catalog[id].dependencies:
		if _cycles(dep, catalog, visited, active):
			return true
	active.erase(id)
	visited[id] = true
	return false


static func valid_refs(rows: Variant) -> bool:
	if not rows is Array or rows.size() > MAX_PACKS:
		return false
	var prior := ""
	for row in rows:
		if not _keys(row, ["id","version","sha256"]) or not is_id(row.id) or not _version(row.version) \
				or not is_hash(row.sha256) or String(row.id) <= prior:
			return false
		prior = row.id
	return true


static func is_id(value: Variant) -> bool:
	return value is String and value.length() <= 36 and Zip._word_id(value)


static func is_hash(value: Variant) -> bool:
	if not value is String or value.length() != 64:
		return false
	for n in value.to_utf8_buffer():
		if n not in range(48,58) and n not in range(97,103):
			return false
	return true


static func _version(value: Variant) -> bool:
	if not value is String or value.length() > 14:
		return false
	var parts := (value as String).split(".")
	return parts.size() == 3 and Array(parts).all(func(p: String) -> bool:
		return p.length() in range(1,5) and p == str(p.to_int()) and not p.begins_with("-"))


static func _keys(value: Variant, expected: Array) -> bool:
	return value is Dictionary and value.size() == expected.size() \
		and expected.all(func(key: String) -> bool: return value.has(key))


static func _text(value: Variant, low: int, maximum: int) -> bool:
	if not value is String or value.length() < low or value.length() > maximum or value.strip_edges().is_empty():
		return false
	for i in value.length():
		var c: int = value.unicode_at(i)
		if c < 32 or c in [60,62,127,0xfeff] or c in range(0x202a,0x202f) or c in range(0x2066,0x206a):
			return false
	return true


static func _whole(v: Variant, lo: int, hi: int) -> bool:
	return (v is int or v is float) and v >= lo and v <= hi and float(int(v)) == float(v)


static func parse_json(bytes: PackedByteArray) -> Variant:
	if bytes.is_empty() or bytes.size() > Zip.JSON_LIMIT:
		return null
	var text := bytes.get_string_from_utf8()
	if text.to_utf8_buffer() != bytes:
		return null
	# A small lexical pass bounds nesting and rejects duplicate object keys
	# (including escaped aliases). The engine still validates the JSON grammar.
	var stack := []
	var i := 0
	while i < text.length():
		var c := text.unicode_at(i)
		if c in [123,91]:
			if stack.size() >= 12:
				return null
			stack.append({} if c == 123 else null)
		elif c in [125,93]:
			if stack.is_empty():
				return null
			stack.pop_back()
		elif c == 34:
			var start := i
			i += 1
			while i < text.length() and text.unicode_at(i) != 34:
				i += 2 if text.unicode_at(i) == 92 else 1
			if i >= text.length():
				return null
			var next := i + 1
			while next < text.length() and text.unicode_at(next) in [32,9,10,13]:
				next += 1
			if next < text.length() and text.unicode_at(next) == 58 and not stack.is_empty() and stack.back() is Dictionary:
				var decoder := JSON.new()
				if decoder.parse(text.substr(start, i + 1 - start)) != OK or not decoder.data is String:
					return null
				var keys: Dictionary = stack.back()
				if keys.has(decoder.data):
					return null
				keys[decoder.data] = true
		i += 1
	var parser := JSON.new()
	return parser.data if stack.is_empty() and parser.parse(text) == OK else null


static func decode_portrait(bytes: PackedByteArray) -> Image:
	if bytes.size() < 45 or bytes.slice(0,8) != PackedByteArray([137,80,78,71,13,10,26,10]):
		return null
	var pos := 8
	var width := 0
	var height := 0
	var saw_data := false
	var done := false
	while pos + 12 <= bytes.size():
		var len_at := _be32(bytes, pos)
		var end := pos + 12 + len_at
		if end > bytes.size():
			return null
		if Zip._checksum(bytes.slice(pos + 4, end - 4)) != _be32(bytes, end - 4):
			return null
		var tag := _be32(bytes,pos + 4)
		if tag == 0x49484452 and pos == 8 and len_at == 13:
			width = _be32(bytes,pos + 8)
			height = _be32(bytes,pos + 12)
			if width not in range(1,513) or height not in range(1,513) or bytes[pos + 16] != 8 \
					or bytes[pos + 17] not in [2,6] or bytes.slice(pos + 18,pos + 21) != PackedByteArray([0,0,0]):
				return null
		elif tag == 0x49444154 and width > 0:
			saw_data = true
		elif tag == 0x49454e44 and saw_data and len_at == 0 and end == bytes.size():
			done = true
			break
		else:
			return null
		pos = end
	if not done:
		return null
	var ready := Image.new()
	return ready if ready.load_png_from_buffer(bytes) == OK and ready.get_size() == Vector2i(width,height) else null


static func _be32(bytes: PackedByteArray, at: int) -> int:
	return (int(bytes[at]) << 24) | (int(bytes[at + 1]) << 16) | (int(bytes[at + 2]) << 8) | int(bytes[at + 3])
