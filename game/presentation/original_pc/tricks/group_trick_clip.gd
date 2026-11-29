extends Resource
## Authored 60 Hz local geometry. Tables index immutable UVs and triangles;
## vertex positions and colors are read once for the current frame only.

const HEADER := 28
const INFLATE_LIMIT := 12 * 1024 * 1024
const MAX_RUNS := 4

@export var cooked: PackedByteArray
@export var atlas: Texture2D

var _body: PackedByteArray
var _layouts: Array[Dictionary] = []
var _poses: Array[Array] = []
var _initialized := false


func ticks() -> int:
	return _poses.size()


func prepare(expected_ticks: int, max_runs := MAX_RUNS, max_layouts := 96, blank_ends := true, large_mouyi := false, page_count := 1) -> bool:
	return _prepare(expected_ticks, max_runs, max_layouts, blank_ends, large_mouyi, page_count, 100 if blank_ends else 199)


func prepare_login_loop() -> bool:
	# The native 4.0s login scene has 240 frames and a duplicate terminal pose.
	return _prepare(241, 3, 96, false, false, 1, 241)


func _prepare(expected_ticks: int, max_runs: int, max_layouts: int, blank_ends: bool, large_mouyi: bool, page_count: int, max_ticks: int) -> bool:
	if not _initialized:
		_initialized = true
		if not _load(large_mouyi) or not _index_rows(expected_ticks, max_runs, max_layouts, blank_ends, page_count, max_ticks):
			_layouts.clear()
			_poses.clear()
			_body.clear()
		cooked.clear()
	return _poses.size() == expected_ticks


func duration() -> float:
	return maxf(0.0, (ticks() - 1) / 60.0)


func frame(tick: int) -> Array[Dictionary]:
	var runs: Array[Dictionary] = []
	for part: Dictionary in _poses[tick]:
		var layout: Dictionary = _layouts[part.layout]
		var v: int = layout.uv.size()
		var at: int = part.offset
		runs.append({"blend": layout.blend, "page": layout.page, "uv": layout.uv, "index": layout.index,
			"xy": _pairs(at, v), "ink": _body.slice(at + v * 8, at + v * 24).to_color_array()})
	return runs


func _pairs(at: int, count: int) -> PackedVector2Array:
	var bytes := _body.slice(at, at + count * 8)
	# Vector2 uses the build's real_t. This project pins the standard
	# single-precision engine, but keep the disk format fixed at float32.
	if Engine.get_version_info().get("precision", "single") == "single":
		return bytes.to_vector2_array()
	var values := bytes.to_float32_array()
	var pairs := PackedVector2Array()
	pairs.resize(count)
	for i in count:
		pairs[i] = Vector2(values[i * 2], values[i * 2 + 1])
	return pairs


func _load(large_mouyi: bool) -> bool:
	if (cooked.size() < HEADER + 8 or cooked.size() > 4 * 1024 * 1024
			or cooked.slice(0, 8).get_string_from_ascii() != "PCFX3611"):
		return false
	var bytes := cooked.decode_u32(8)
	if bytes <= 0 or bytes > (24 * 1024 * 1024 if large_mouyi else INFLATE_LIMIT):
		return false
	_body = cooked.slice(HEADER).decompress(bytes, FileAccess.COMPRESSION_ZSTD)
	return _body.size() == bytes


func _index_rows(expected_ticks: int, max_runs: int, max_layouts: int, blank_ends: bool, page_count: int, max_ticks: int) -> bool:
	var bytes := _body.size()
	var count := cooked.decode_u32(12)
	var layout_count := cooked.decode_u32(16)
	var vertices := cooked.decode_u32(20)
	var indices := cooked.decode_u32(24)
	if page_count not in [1,5]:return false
	if (count != expected_ticks or count < 2 or count > max_ticks
			or layout_count < 1 or layout_count > max_layouts or vertices > (12782 if page_count == 5 else 7800) or indices > 32500):
		return false
	var at := 0
	for _i in layout_count:
		if at + 12 > bytes:
			return false
		var blend := _body.decode_u32(at)
		var n := _body.decode_u32(at + 4)
		var m := _body.decode_u32(at + 8)
		at += 12
		if blend >= 2 * page_count or n < 3 or n > vertices or m < 3 or m > indices or m % 3 != 0 or at + n * 8 + m * 4 > bytes:
			return false
		var uv := _pairs(at, n)
		at += n * 8
		var index := _body.slice(at, at + m * 4).to_int32_array()
		at += m * 4
		_layouts.append({"blend": blend & 1, "page": blend >> 1, "uv": uv, "index": index})
	for _i in count:
		if at + 4 > bytes:
			return false
		var size := _body.decode_u32(at)
		at += 4
		if size > max_runs:
			return false
		var runs: Array[Dictionary] = []
		var total_vertices := 0
		var total_indices := 0
		for _run in size:
			if at + 4 > bytes:
				return false
			var index := _body.decode_u32(at)
			at += 4
			if index >= _layouts.size():
				return false
			var n: int = _layouts[index].uv.size()
			total_vertices += n
			total_indices += _layouts[index].index.size()
			if at + n * 24 > bytes or total_vertices > vertices or total_indices > indices:
				return false
			runs.append({"layout": index, "offset": at})
			at += n * 24
		_poses.append(runs)
	return at == bytes and (not blank_ends or (_poses.front().is_empty() and _poses.back().is_empty()))
