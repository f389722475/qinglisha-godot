extends SceneTree
## Data envelope and on-engine rule acceptance. All writes land in the supplied
## fresh capture directory. Build inputs are produced by the offline author tool.

const Repo := preload("res://application/data_pack_repository.gd")
const Format := preload("res://content/data_pack_format.gd")
const Zip := preload("res://content/data_pack_zip.gd")
const C := preload("res://content/identity_catalog.gd")
const K := preload("res://rules/match_kernel.gd")
const Replay := preload("res://rules/replay_codec.gd")
const HERO := "pkg_ink_warden__runci"
const STUDY := "pkg_ink_warden__study"
const CLOAK := "pkg_ink_warden__ink_cloak"
const ARCHIVE := "ink_warden-1.0.0.zip"
var _fixtures := ""
var _out := ""
var _checks := 0
var _bad := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fixture-dir="):
			_fixtures = arg.trim_prefix("--fixture-dir=")
		if arg.begins_with("--capture-dir="):
			_out = arg.trim_prefix("--capture-dir=")
	if not _ok(_fixtures.is_absolute_path() and _out.is_absolute_path() and DirAccess.dir_exists_absolute(_fixtures)
			and DirAccess.dir_exists_absolute(_out) and DirAccess.get_files_at(_out).is_empty()
			and DirAccess.get_directories_at(_out).is_empty(), "isolated fixture and fresh output"):
		quit(1)
		return
	var store := _out.path_join("store")
	var repo := Repo.new(store)
	if _archives(repo, store):
		_rules(repo)
	print("PC_PACKS %s: %d assertions" % ["PASS" if _bad == 0 else "FAIL", _checks])
	quit(int(_bad > 0))


func _archives(repo: Repo, store: String) -> bool:
	var rejects := {
		"traversal.zip":"zip_path", "winpath.zip":"zip_path", "script.zip":"zip_path",
		"case_collision.zip":"zip_path", "duplicate.zip":"zip_duplicate", "link.zip":"zip_link",
		"bad_crc.zip":"zip_checksum", "hash_mismatch.zip":"checksums", "bad_local.zip":"zip_layout",
		"split.zip":"zip_index", "oversize.zip":"zip_bounds", "ratio.zip":"zip_bounds",
		"duplicate_key.zip":"content", "nested.zip":"content", "bad_effect.zip":"skill",
		"wrong_cost.zip":"skill", "bad_ref.zip":"skill_ref", "bad_name.zip":"hero", "big_png.zip":"portrait",
		"self_ref.zip":"cycle", "not-zip.txt":"file_type", "ink_follow.zip":"missing_dependency",
	}
	for filename: String in rejects:
		var result := repo.import_zip(_path(filename))
		_ok(not result.ok and result.code == rejects[filename], "%s must fail as %s; got %s" % [
			filename, rejects[filename], result.get("code", "")])
	_ok(not DirAccess.dir_exists_absolute(store) and repo.listings().is_empty(),
		"rejected files neither create a store nor write an entry")
	var chosen := _load(ARCHIVE)
	var alternate := _load("stored-alternate.zip")
	var streamed := _load("valid_descriptor.zip")
	if not _ok(chosen.ok and alternate.ok and streamed.ok, "Store, Deflate and streamed descriptors parse"):
		return false
	_ok(chosen.pack.heroes == alternate.pack.heroes and chosen.pack.skills == streamed.pack.skills
		and chosen.pack.ref.sha256 != alternate.pack.ref.sha256, "archive fingerprints include the exact bytes")
	var a := _load("loop_a.zip")
	var b := _load("loop_b.zip")
	if not _ok(a.ok and b.ok, "two independently valid dependent packages"):
		return false
	_ok(Format.compose([a.pack, b.pack]).get("code") == "cycle", "dependency graph detects a cycle")
	var ref: Dictionary = chosen.pack.ref
	if not _ok(repo.import_zip(_path(ARCHIVE)).ok and repo.listings().size() == 1 and not repo.listings()[0].enabled,
			"import leaves valid data disabled"):
		return false
	_ok(repo.import_zip(_path("repeat-build.zip")).code == "existing"
		and repo.import_zip(_path("stored-alternate.zip")).code == "version_conflict",
		"exact duplicates are idempotent; same id and version never overwrite")
	var verified_path: String = store.path_join(ref.sha256 + ".zip")
	_ok(Zip.digest(FileAccess.get_file_as_bytes(verified_path)) == ref.sha256
		and Zip.digest(FileAccess.get_file_as_bytes(_path(ARCHIVE))) == ref.sha256, "archive files stay byte-for-byte intact")
	if not _ok(repo.import_zip(_path("ink_follow.zip")).ok and repo.import_zip(_path("ink_warden-2.0.0.zip")).ok,
			"an exact installed dependency allows import; another version can coexist"):
		return false
	var follower: String = _load("ink_follow.zip").pack.ref.sha256
	var version_two: String = _load("ink_warden-2.0.0.zip").pack.ref.sha256
	if not _ok(repo.set_enabled(follower, true).get("code") == "missing_dependency"
			and repo.set_enabled(ref.sha256, true).ok and repo.set_enabled(follower, true).ok,
			"enabling uses an exact dependency and does not activate it implicitly"):
		return false
	var both := Repo.new(store)
	var snapshot := both.enabled_catalog()
	_ok(snapshot.packages.size() == 2 and snapshot.packages[0].id == "ink_follow"
		and snapshot.heroes.has("pkg_ink_follow__suqu") and snapshot.heroes.has("pkg_ink_warden__suqu"),
		"persisted selections reload in canonical ID order without hero collisions")
	_ok(repo.set_enabled(ref.sha256, false).get("code") == "missing_dependency"
		and repo.set_enabled(version_two, true).get("code") == "pack_conflict",
		"reject removing a live dependency or selecting two versions")
	if not _ok(repo.set_enabled(follower, false).ok, "disable dependent separately"):
		return false
	var portrait := Format.decode_portrait(chosen.pack.images[HERO])
	return _ok(portrait != null and portrait.get_size() == Vector2i(138, 253), "decoded authored portrait")


func _rules(repo: Repo) -> void:
	var catalog := repo.enabled_catalog()
	var replace := _load("ink_warden-2.0.0.zip")
	var replacement: Dictionary = Format.compose([replace.pack]).catalog
	var deck := _deck({0:["club",2,"qinggang"], 1:["club",3,"jiu"], 2:["heart",3,"tao"],
		3:["club",2,"bagua"], 4:["club",5,"sha"], 16:["diamond",5,"muniu"], 17:["club",6,"shan"]})
	var s := Replay.start_record(_record(deck), true, catalog)
	if not _ok(s != null and s.view_for(0).players[0].profile.name == "阮辞"
			and s.view_for(0).players[0].max_hp == 3 and not C.HEROES.has(HERO), "package profile selected without changing global built-ins"):
		return
	var old_id: String = catalog.packages[0].sha256
	if not _ok(repo.set_enabled(old_id, false).ok and repo.set_enabled(replace.pack.ref.sha256, true).ok
			and s.view_for(0).packs == catalog.packages and repo.enabled_catalog().packages != s.view_for(0).packs,
			"selection changes affect a future match; existing catalog frozen"):
		return
	if not _act(s, 0, "use", 0) or not _act(s, 0, "use", 16) or not _act(s, 0, "store", 3) \
			or not _act(s, 0, "pass") or not _act(s, 0, "end"):
		return
	var v := s.view_for(0)
	if not _ok(v.phase == "end" and v.decision.kind == "pack_end" and v.decision.count == 1
			and v.hand.size() == 3 and s.view_for(1).decision.is_empty(), "optional end hook after discard; private request"):
		return
	var prior: Dictionary = v.decision
	var request := _find(s, 0, "invoke")
	var digest := s.fingerprint()
	_ok(not s.submit(1, prior.request_id, v.revision, request.id).ok and digest == s.fingerprint(), "another seat cannot answer")
	if not _act(s, 0, "invoke"):
		return
	v = s.view_for(0)
	_ok(v.hand.size() == 4 and _skills(s, STUDY).size() == 1 and _skills(s, STUDY)[0].skill_label == "静卷",
		"one physical draw and public label after the end decision")
	digest = s.fingerprint()
	_ok(not s.submit(0, prior.request_id, prior.revision, request.id).ok and digest == s.fingerprint(),
		"stale end-skill choice does not draw twice")
	if not _act(s, 1, "use", 4, 0):
		return
	var d: Dictionary = s.view_for(0).decision
	var materials: Array = d.options.filter(func(o: Dictionary) -> bool: return o.skill == CLOAK).map(func(o: Dictionary) -> int: return o.card)
	if not _ok(d.kind == "dodge" and 1 in materials and 0 not in materials and 2 not in materials and 3 not in materials
			and 17 not in materials and s.view_for(1).decision.is_empty(), "only a real black hand card, no natural Shan duplicate, no equipment or cargo"):
		return
	var before: int = s.view_for(0).players[0].hp
	if not _act(s, 0, "respond", 1):
		return
	v = s.view_for(0)
	_ok(v.players[0].hp == before and not v.hand.any(func(c: Dictionary) -> bool: return c.id == 1)
		and _skills(s, CLOAK).size() == 1
		and v.events.any(func(e: Dictionary) -> bool: return e.kind == "respond" and e.card == "shan" and e.shown.id == 1 and e.virtual),
		"real material leaves hand, virtual Shan prevents the hit")
	var record := s.replay_record()
	var resolved := repo.resolve_record(record.packs)
	_ok(record.packs == catalog.packages and resolved.ok and Replay.validate_replay(record, true, resolved.catalog).ok
		and not Replay.validate_replay(record, true, replacement).ok and not Replay.validate_replay(record, true).ok,
		"replay requires exact original bytes even when previous version is disabled")
	var bad := record.packs.duplicate(true) as Array
	bad[0].sha256 = "0".repeat(64)
	_ok(repo.resolve_record(bad).get("code") == "missing_pack", "same ID and version with a missing hash is rejected")
	var cancelled := Replay.start_record(_record(_deck({})), true, catalog)
	if _ok(cancelled != null, "fresh optional-skill match") and _end_with_discard(cancelled):
		var held: int = cancelled.view_for(0).hand.size()
		if _act(cancelled, 0, "pass"):
			_ok(cancelled.view_for(0).hand.size() == held and _skills(cancelled, STUDY).is_empty(), "declining optional draw moves no cards")
	var short_deck := _deck({0:["club",2,"qinggang"],1:["club",2,"bagua"],2:["heart",5,"chitu"]}, 18)
	var dry := Replay.start_record(_record(short_deck), true, catalog)
	if _ok(dry != null, "short-deck setup") and _act(dry,0,"use",0) and _act(dry,0,"use",1) and _act(dry,0,"use",2) and _act(dry,0,"end"):
		_ok(dry.waiting_seat() != 0 and _skills(dry, STUDY).is_empty(), "no impossible draw request when both piles are empty")


func _end_with_discard(s: K) -> bool:
	if not _act(s, 0, "end"):
		return false
	var guard := 0
	while s.view_for(0).decision.get("kind") == "discard" and guard < 7:
		guard += 1
		if not _act(s, 0, "discard"):
			return false
	return _ok(s.view_for(0).decision.get("kind") == "pack_end", "end stage request exists")


func _record(deck: Array) -> Dictionary:
	return {"schema":2,"ruleset":C.PC_PACKS_RULESET,"mode":"identity","seed":17,"hero":HERO,
		"packs":[_load(ARCHIVE).pack.ref], "setup":{"opening_redraw":"disabled",
		"deck":deck, "roles":["zhu","fan","nei","zhong"], "heroes":[HERO, "caocao", "ganning", "zhaoyun"]}}


func _deck(rows: Dictionary, length := 42) -> Array:
	var d := []
	for i in length:
		d.append(rows.get(i, ["diamond", 4, "bagua"]))
	return d


func _find(s: K, actor: int, action: String, id := -1, target := -1) -> Dictionary:
	for op: Dictionary in s.view_for(actor).decision.get("options", []):
		if op.action == action and (id < 0 or op.card == id) and (target < 0 or op.target == target):
			return op
	return {}


func _act(s: K, actor: int, action: String, id := -1, target := -1) -> bool:
	var d: Dictionary = s.view_for(actor).decision
	var op := _find(s, actor, action, id, target)
	return _ok(not op.is_empty() and s.submit(actor, d.request_id, d.revision, op.id).ok and s.audit_zones().is_empty(),
		"legal and zone-safe %s %s for seat %s" % [action,id,actor])


func _skills(s: K, key: String) -> Array:
	return s.view_for(0).events.filter(func(e: Dictionary) -> bool: return e.kind == "skill" and e.skill == key)


func _load(name: String) -> Dictionary:
	return Format.load_bytes(FileAccess.get_file_as_bytes(_path(name)))


func _path(name: String) -> String:
	return _fixtures.path_join(name)


func _ok(value: bool, info: String) -> bool:
	_checks += 1
	if not value:
		_bad += 1
		push_error("PC_PACKS: " + info)
	return value
