extends Node2D
## PlayerView L4960–4975: one shared Spine track with a skill title inserted into
## the two authored text slots. Read original files; only derive runtime buffers.

const Spine := preload("res://appearance/pc_spine36.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const STEM := Spine.MISSION_FAILURE
const ATLAS_SHA := "3aa047247e72ca03b7166ed21eb81f0820ed70d502f61d93ff62fe12eab7a817"
const SKELETON_SHA := "f3abe947bd7699a1b406a5661239baf79f79de1604dd438ccf61b15a72fbafc9"
const PLACEHOLDER := "\ntihuan\n  rotate: false\n  xy: 185, 1196\n  size: 1, 1\n  orig: 1, 1\n  offset: 0, 0\n  index: -1\n"
const SIZE_OFFSETS := [2082, 2126] # Atlas region sizes on z_00 and z_0 in the pinned 3.6.38 rig.
const TRACK := "play"
var _rig: Spine
var _elapsed := 0.0


func _ready() -> void:
	set_process(false)


func start(spell: int) -> void:
	var title := "spell_%d.png" % spell
	var path := STEM.get_base_dir().path_join(title)
	var paths := Spine.effect_paths(STEM)
	if paths.size() != 1 or not ResourceLoader.exists(path, "Texture2D"):
		queue_free()
		return
	paths.append(path)
	Loads.live().prepare(paths, _mount.bind(path, title))


func _mount(resources: Dictionary, path: String, title: String) -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var art: Texture2D = resources.get(path)
	if (resources.size() != 2 or art == null
			or FileAccess.get_sha256(STEM + ".atlas") != ATLAS_SHA
			or FileAccess.get_sha256(STEM + ".skel") != SKELETON_SHA):
		queue_free()
		return
	var atlas := FileAccess.get_file_as_string(STEM + ".atlas").replace("\r\n", "\n")
	if atlas.count(PLACEHOLDER) != 1:
		queue_free()
		return
	var dim := Vector2i(art.get_width(), art.get_height())
	# The original atlas carries a transparent 1px placeholder. Switch that
	# named region to a second page so both slots keep their bones, alpha
	# curves and draw order. Do not stretch a 73×174 image into the dummy 60×60.
	atlas = atlas.replace(PLACEHOLDER, "\n")
	atlas += "\n%s\nsize: %d,%d\nformat: RGBA8888\nfilter: Linear,Linear\nrepeat: none\n" % [title, dim.x, dim.y]
	atlas += "tihuan\n  rotate: false\n  xy: 0, 0\n  size: %d, %d\n  orig: %d, %d\n  offset: 0, 0\n  index: -1\n" % [dim.x, dim.y, dim.x, dim.y]
	var skel := FileAccess.get_file_as_bytes(STEM + ".skel")
	for offset: int in SIZE_OFFSETS:
		if skel.slice(offset, offset + 8).hex_encode() != "4270000042700000":
			queue_free()
			return
		_write_spine_float(skel, offset, float(dim.x))
		_write_spine_float(skel, offset + 4, float(dim.y))
	_rig = Spine.new()
	_rig.name = String(name) + "Spine"
	add_child(_rig)
	if not _rig.open_effect(STEM, TRACK, false, "", atlas.to_utf8_buffer(), skel):
		queue_free()
		return
	set_process(true)


static func _write_spine_float(bytes: PackedByteArray, at: int, value: float) -> void:
	var little := PackedByteArray([0, 0, 0, 0])
	little.encode_float(0, value)
	for i in 4:
		bytes[at + i] = little[3 - i]


func _process(dt: float) -> void:
	_elapsed += dt
	if _elapsed >= _rig.duration or not _rig.advance(dt):
		hide()
		queue_free()
