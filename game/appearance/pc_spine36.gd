extends Node2D
## Live PC Spine 3.6.38 pose. Unlike MotionClip, this never loads sampled frames.
## Keep the same skeleton/state across calls so slot changes, FFD, blend order and time survive.
## Read-only packet from the same evaluation as the displayed frame.
signal pose_sampled(packet: Array, paged: bool)
const CARD_STYLE_ROOT := "res://assets/local/original_pc/five_star/card_motion/"
const EXT := "res://assets/local/original_pc/spine36/pc_spine36.gdextension"
const BLEND := preload("res://appearance/pc_spine_composite.gdshader")
const YANHUI_HAND := "res://assets/local/original_pc/shi_zhouyu/yanhui/SS_jn_szykayizhanshigx"
const FUJI_WATER := "res://assets/local/original_pc/shiyuji_fuji/SS_pve_KaLiuShuigx"
const FUJI_PORTRAIT_WATER := "res://assets/local/original_pc/shiyuji_fuji/SS_pve_WJLiuShuigx"
const EFFECT_ROOT := "res://assets/local/original_pc/shi_zhouyu_fx/"
const SANJIAN_EFFECT := "res://assets/local/original_pc/equip_triggers/Ss_Gz_SanJianLiangRenDao"
const WEIYAN_EFFECT_ROOT := "res://assets/local/original_pc/shi_weiyan/"
const TAISHICI_ROOT := "res://assets/local/original_pc/shi_taishici/"
const ZERONG_ROOT := "res://assets/local/original_pc/ze_rong/"
const WUYI_HAND_ROOT := "res://assets/local/original_pc/shi_zhaoyun_longlin/"
const WUYI_PORTRAIT_ROOT := "res://assets/local/original_pc/shi_zhaoyun_portrait/"
const WUYI_PROGRESS_ROOT := "res://assets/local/original_pc/shi_zhaoyun_progress/"
const WUYI_CARD_FX_ROOT := "res://assets/local/original_pc/shi_zhaoyun_wuyi_fx/"
const TEMPEST_ROOT := "res://assets/local/original_pc/shen_machao_tempest/"
const TEMPEST_TINGWEI := TEMPEST_ROOT + "tingwei/SS_2026smc_tiesuolianhuan"
const MISSION_FAILURE := "res://assets/local/original_pc/mission_failure/shimingjishibai"
const XIAOQIAO_DIALOG := "res://assets/local/original_pc/xiaoqiao_skill_dialog/Ss_vfx_sxq_"
# The current 3.6.38 ABI returns 0 both for a missing track and a real static track.
# Only these exact authored assets/tracks were independently verified to exist at duration zero.
const PINNED_ZERO_TRACKS := {
	CARD_STYLE_ROOT + "SS_heijinka": ["c9bc9ab26562ab7eb93feae7e9ef99e98c39b50a825874c3081d31656bbdc218", ["play1"]],
	TEMPEST_TINGWEI: ["9032394f0365cd21c8608a439ef01771146b117cc009b5bd4bd7d905a26e0447", ["play2"]],
	XIAOQIAO_DIALOG + "ui_hy": ["e3cca357536ef351e2c2fcd697b51d1f184e8524039d23be83d9ffeed234593b", ["loop", "loop2"]],
	XIAOQIAO_DIALOG + "ui_xz": ["79d5bf2515ce860895ea0e632e4092fafd4e125d340d26414932a7c9470a0b26", ["loop"]],
}
var state: RefCounted
var page: Texture2D
var duration := 0.0
var _pages: Array[Texture2D] = []
var _layers: Array[Run] = []
var _add := CanvasItemMaterial.new()
var _composites: Array[ShaderMaterial] = []
var _pinned_zero_tracks: Array = []

class Run extends Node2D:
	var idx: PackedInt32Array
	var xy: PackedVector2Array
	var uv: PackedVector2Array
	var ink: PackedColorArray
	var atlas: Texture2D
	var copy: BackBufferCopy
	func _draw() -> void:
		if atlas and not idx.is_empty():
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),idx,xy,ink,uv,PackedInt32Array(),PackedFloat32Array(),atlas.get_rid())

func _runtime() -> RefCounted:
	if not ClassDB.class_exists(&"PCSpine36"):
		if not FileAccess.file_exists(EXT):return null
		var loaded := GDExtensionManager.load_extension(EXT)
		if loaded not in [GDExtensionManager.LOAD_STATUS_OK,GDExtensionManager.LOAD_STATUS_ALREADY_LOADED] or not ClassDB.class_exists(&"PCSpine36"):return null
	return ClassDB.instantiate(&"PCSpine36") as RefCounted


func open(stem: String, track: String, parts: Dictionary) -> bool:
	if state!=null:return false # One evaluator per portrait; replace the node when changing files.
	_pages.clear()
	_pinned_zero_tracks = []
	if (stem != YANHUI_HAND and not stem.begins_with("res://assets/local/original_pc/spine36/")) or ".." in stem or not ResourceLoader.exists(stem+".png"):return false
	page=load(stem+".png") as Texture2D
	if not page or not FileAccess.file_exists(stem+".skel") or not FileAccess.file_exists(stem+".atlas"):return false
	var obj := _runtime()
	if obj==null or not obj.call(&"configure", FileAccess.get_file_as_bytes(stem+".skel"),FileAccess.get_file_as_bytes(stem+".atlas"),page.get_width(),page.get_height()):return false
	return _bind_track(obj, track, true, parts)


const SHIELD := "res://assets/local/original_pc/shield/SS_PaijuTubiao_Hujia"
const GROUP_HIT_ROOT := "res://assets/local/original_pc/group_trick_hit/"
const BADGE_ROOT := "res://assets/local/original_pc/demo_integration/badges/"

static func _effect_stem(stem: String) -> bool:
	return (stem.begins_with(BADGE_ROOT) or stem == SANJIAN_EFFECT or stem.begins_with(EFFECT_ROOT) or stem.begins_with(WEIYAN_EFFECT_ROOT)
			or stem.begins_with(TAISHICI_ROOT) or stem.begins_with(ZERONG_ROOT)
			or stem in [FUJI_WATER, FUJI_PORTRAIT_WATER, WUYI_HAND_ROOT + "SS_szy_longlin"]
			or stem in [WUYI_PROGRESS_ROOT + "SSHW_MGH_yiji", WUYI_PROGRESS_ROOT + "SSHW_MGH_erji", WUYI_PROGRESS_ROOT + "SSHW_MGH_sanji"]
			or stem in [WUYI_CARD_FX_ROOT + "sha/SS_szy_sha", WUYI_CARD_FX_ROOT + "sha/SS_szy_huosha",
				WUYI_CARD_FX_ROOT + "sha/SS_szy_leisha", WUYI_CARD_FX_ROOT + "shan/SS_szy_shan"]
			or stem in [TEMPEST_TINGWEI, TEMPEST_ROOT + "jimie/SS_smc_dazhao",
				TEMPEST_ROOT + "yuli/SS_2026smc_leishashouji1", TEMPEST_ROOT + "yuli/SS_2026smc_leishashouji2",
				TEMPEST_ROOT + "yuli/SS_2026smc_huixue"]
			or stem in [XIAOQIAO_DIALOG + "ui_jm", XIAOQIAO_DIALOG + "ui_hy", XIAOQIAO_DIALOG + "ui_xz",
				XIAOQIAO_DIALOG + "ui_jdt", XIAOQIAO_DIALOG + "ui_hh", XIAOQIAO_DIALOG + "effect_glow"]
			or stem in [CARD_STYLE_ROOT+"xunhuanguang", CARD_STYLE_ROOT+"HJKP_xuanzhong", CARD_STYLE_ROOT+"SS_heijinka"]
			or stem in [GROUP_HIT_ROOT + "nanManRuQin/aar-nanmanruqin", GROUP_HIT_ROOT + "wanJianQiFa/aar_wanjianshouji"]
			or stem == SHIELD or stem == MISSION_FAILURE or stem == WUYI_PORTRAIT_ROOT + "SS_szy_kuanglizi") and ".." not in stem


func open_effect(stem: String, track: String, loop := false, skin := "",
		atlas_override := PackedByteArray(), skeleton_override := PackedByteArray()) -> bool:
	if state != null or not _effect_stem(stem):
		return false
	if not FileAccess.file_exists(stem + ".skel") or not FileAccess.file_exists(stem + ".atlas"):
		return false
	_pinned_zero_tracks = []
	var obj := _runtime()
	if obj == null or not obj.has_method(&"configure_pages"):
		return false
	var atlas := FileAccess.get_file_as_bytes(stem + ".atlas") if atlas_override.is_empty() else atlas_override
	var sizes := PackedInt32Array()
	var textures: Array[Texture2D] = []
	for row in _atlas_rows(atlas.get_string_from_utf8()):
		var path := stem.get_base_dir().path_join(row.get_string(1))
		var tex := load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null
		if tex == null and stem.begins_with(BADGE_ROOT) and FileAccess.file_exists(path):
			var image := Image.load_from_file(path)
			if image != null and not image.is_empty(): tex = ImageTexture.create_from_image(image)
		if tex == null or tex.get_width() != int(row.get_string(2)) or tex.get_height() != int(row.get_string(3)):
			return false
		textures.append(tex)
		sizes.append(tex.get_width())
		sizes.append(tex.get_height())
	var skeleton := FileAccess.get_file_as_bytes(stem + ".skel") if skeleton_override.is_empty() else skeleton_override
	if textures.is_empty() or not obj.call(&"configure_pages", skeleton, atlas, sizes):
		return false
	_pages = textures
	if PINNED_ZERO_TRACKS.has(stem):
		var pin: Array = PINNED_ZERO_TRACKS[stem]
		var sha := HashingContext.new()
		sha.start(HashingContext.HASH_SHA256)
		sha.update(skeleton)
		if sha.finish().hex_encode() == pin[0]:
			_pinned_zero_tracks = pin[1]
	return _bind_track(obj, track, loop, {}, skin)


static func effect_paths(stem: String) -> PackedStringArray:
	var paths := PackedStringArray()
	if not _effect_stem(stem) or not FileAccess.file_exists(stem + ".atlas"):
		return paths
	for row in _atlas_rows(FileAccess.get_file_as_string(stem + ".atlas")):
		paths.append(stem.get_base_dir().path_join(row.get_string(1)))
	return paths


func open_standard_skin(archive: ZIPReader, prefix: String, layer: String, track: String) -> bool:
	if state != null or layer not in ["BeiJing", "XingXiang"]: return false
	var stem := prefix + layer
	var atlas := archive.read_file(stem + ".atlas")
	var skeleton := archive.read_file(stem + ".skel")
	if atlas.is_empty() or skeleton.is_empty() or not skeleton.slice(0,96).get_string_from_ascii().contains("3.6.38"):
		return false
	var obj := _runtime()
	if obj == null or not obj.has_method(&"configure_pages"): return false
	var rows := _atlas_rows(atlas.get_string_from_utf8())
	if rows.is_empty() or rows.size() > 48: return false
	var sizes := PackedInt32Array()
	var textures: Array[Texture2D] = []
	for row in rows:
		var path := prefix + row.get_string(1)
		if not archive.file_exists(path): return false
		var encoded := archive.read_file(path)
		var w := int(row.get_string(2))
		var h := int(row.get_string(3))
		if encoded.size() > 32 * 1024 * 1024 or w not in range(1,4097) or h not in range(1,4097): return false
		var art := Image.new()
		if art.load_png_from_buffer(encoded) != OK or art.get_size() != Vector2i(w,h): return false
		textures.append(ImageTexture.create_from_image(art))
		sizes.append(w)
		sizes.append(h)
	if not obj.call(&"configure_pages", skeleton, atlas, sizes): return false
	_pages = textures
	# Retail packs sometimes ship the background only as the authored setup
	# pose. The figure still must provide the original named idle animation.
	var setup_only := layer == "BeiJing" and float(obj.call(&"play_track", track, true)) == 0.0
	return _bind_track(obj, track, true, {}, "", setup_only)


static func _atlas_rows(atlas: String) -> Array[RegExMatch]:
	var sheet := RegEx.create_from_string("(?m)^([A-Za-z0-9_#.-]+\\.png)\\r?\\nsize:\\s*(\\d+),\\s*(\\d+)\\r?$")
	return sheet.search_all(atlas)


func _bind_track(obj: RefCounted, track: String, loop: bool, parts: Dictionary, skin := "", setup_only := false) -> bool:
	duration = 0.0 if setup_only else float(obj.call(&"play_track",track,loop))
	if not setup_only and not _valid_track(track, duration):return false
	if not skin.is_empty() and (not obj.has_method(&"set_skin") or not obj.call(&"set_skin",skin)):
		return false
	for slot: String in parts:
		if not obj.call(&"set_attachment",slot,parts[slot]):return false
	state=obj
	_add.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	for mode in [2,3]:
		var m:=ShaderMaterial.new();m.shader=BLEND;m.set_shader_parameter("mode",mode);_composites.append(m)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	return advance(0.0)


func supports_track_events() -> bool:
	return state != null and state.has_method(&"take_track_events")


func take_track_events() -> Array:
	return state.call(&"take_track_events") if supports_track_events() else []


func play_track(track: String, loop: bool) -> bool:
	if state == null:
		return false
	var length := float(state.call(&"play_track", track, loop))
	if not _valid_track(track, length):
		return false
	duration = length
	return advance(0.0)


func _valid_track(track: String, length: float) -> bool:
	return length > 0.0 or (length == 0.0 and _pinned_zero_tracks.has(track))


func switch_skin(skin: String) -> bool:
	return state != null and state.has_method(&"set_skin") and state.call(&"set_skin",skin) and advance(0.0)

func advance(seconds: float) -> bool:
	if not state:return false
	var multi := not _pages.is_empty()
	var packet: Array = state.call(&"advance_pose_pages" if multi else &"advance_pose", seconds)
	if packet.is_empty():return false
	var count:=int(packet[0]) # A valid authored empty pose has a zero count, not a failed update.
	for i in range(count):
		var n: Run
		if i==_layers.size():
			n=Run.new();n.copy=BackBufferCopy.new();n.copy.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
			add_child(n.copy);add_child(n);_layers.append(n)
		else:n=_layers[i]
		var k := 1 + i * (6 if multi else 5)
		var mode:=int(packet[k])
		n.copy.visible=mode>=2
		n.material=_composites[mode-2] if mode>=2 else (_add if mode==1 else null)
		k += 1
		if multi:
			n.atlas = _pages[int(packet[k])]
			k += 1
		else:
			n.atlas = page
		n.idx=packet[k];n.xy=packet[k+1];n.uv=packet[k+2];n.ink=packet[k+3]
		n.show();n.queue_redraw()
	for i in range(count,_layers.size()):
		_layers[i].hide();_layers[i].copy.hide()
	if pose_sampled.has_connections():
		pose_sampled.emit(packet, multi)
	return true
