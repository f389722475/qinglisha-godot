extends SceneTree
## Production military table; checks the same Paper seat renderer on both
## sides, not a spare Label or a hand-positioned portrait fixture.

const Arena := preload("res://presentation/original_pc/table/arena.tscn")
const Kernel := preload("res://rules/match_kernel.gd")
const Army := preload("res://content/pc_military_identity.gd")
const Roster := preload("res://content/pc_hero_batch01.gd")
const Catalog := preload("res://content/identity_catalog.gd")
const Seat := preload("res://presentation/original_pc/table/seat.gd")
const Paper := preload("res://presentation/original_pc/player_panel.gd")

var _failed := 0
var _entries: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _assert(ok: bool, text: String) -> void:
	if not ok:
		_failed += 1
		printerr("PC_NAME_ALIGNMENT FAIL: ", text)

func _check_baked_faction_glyphs() -> void:
	# Look inside the top-left mark (exclude the portrait and outer border).
	# High-contrast ink is above the opaque ROI's 75th brightness percentile.
	for faction: String in Paper.FRAMES:
		var image: Image = Paper.FRAMES[faction].get_image()
		var ink: Array[Vector2] = []
		var sorted: Array[float] = []
		for y in range(8, 30):
			for x in range(3, 29):
				var texel := image.get_pixel(x, y)
				if texel.a <= 245.0 / 255.0:
					continue
				var value := maxf(texel.r, maxf(texel.g, texel.b))
				ink.append(Vector2(x + 0.5, value))
				sorted.append(value)
		sorted.sort()
		var cutoff := sorted[floori((sorted.size() - 1) * 0.75)]
		var left := INF
		var right := -INF
		for pixel: Vector2 in ink:
			if pixel.y > cutoff:
				left = minf(left, pixel.x)
				right = maxf(right, pixel.x)
		_assert(absf((left + right) / 2.0 - 18.0) <= 0.5, "%s baked nation glyph axis" % faction)

func _measure(seat: Seat, player: Dictionary, number: int, baseline: bool) -> void:
	var pane := seat.paper
	var column := pane.get_node("FrameOrigin/Name") as Node2D
	var faction := pane.get_node("FrameOrigin/FactionFrame") as Sprite2D
	var name_text := String(Catalog.player_profile(player).name)
	# Optical axis of the actual baked nation glyphs (not the 37px backing).
	var axis := 18.0
	var line_x: Array[float] = []
	_assert(seat.is_visible_in_tree() and pane.is_visible_in_tree() and faction.texture != null
			and seat._portrait.texture != null, "occupied seat %d: frame and real portrait" % number)
	var name_fit := minf(1.0, float(2 * pane.NAME_STEP + pane.NAME_SIZE) /
			((name_text.length() - 1) * pane.NAME_STEP + pane.NAME_SIZE))
	for i in name_text.length():
		var glyph := column.get_node("Glyph%d" % i) as Label
		var font_size := glyph.get_theme_font_size(&"font_size")
		var text_width := glyph.get_theme_font(&"font").get_string_size(
			glyph.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		var center := column.position.x + glyph.position.x + +			(glyph.size.x if glyph.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else text_width) / 2.0
		line_x.append(center)
		_assert(glyph.visible and glyph.text == name_text.substr(i, 1)
				and is_equal_approx(glyph.position.y, i * pane.NAME_STEP * name_fit)
				and font_size == roundi(pane.NAME_SIZE * name_fit), "source name art and vertical typography")
		if not baseline:
			_assert(glyph.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER
					and is_equal_approx(center, axis), "%s glyph %d shares the faction rail axis" % [name_text, i])
	_entries.append({"seat": number, "name": name_text, "expected_axis": axis,
		"glyph_centers": line_x, "faction_texture": faction.texture.resource_path.get_file(),
		"frame_canvas_x": faction.get_global_transform_with_canvas().origin.x,
		"frame_canvas_y": faction.get_global_transform_with_canvas().origin.y,
		"canvas_scale": faction.get_global_transform_with_canvas().get_scale().x})

func _run() -> void:
	create_timer(30.0).timeout.connect(func() -> void: printerr("PC_NAME_ALIGNMENT TIMEOUT"); quit(1))
	var baseline := "--baseline" in OS.get_cmdline_user_args()
	var out := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			out = arg.trim_prefix("--capture-dir=")
	root.size = Vector2i(1334, 750)
	root.content_scale_size = root.size
	_check_baked_faction_glyphs()
	var arena := Arena.instantiate()
	arena.assemble(8)
	root.add_child(arena)
	arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var hero_ids := [15, 161, 699, 204, 402, 855, 3, 11]
	var own_lengths: Array[int] = []
	var other_lengths: Array[int] = []
	for pass_no in 3:
		var k := Kernel.new()
		var keys := hero_ids.map(func(id: int) -> String: return Roster.key(id))
		if not k.start_military_hero_batch(8826, keys[0], Army.EIGHT,
				{"roles": Army.roles(Army.EIGHT), "heroes": keys}, Roster.REVISION_B5_V1):
			_assert(false, "valid real military fixture")
			quit(1)
			return
		var view := k.view_for(0)
		view.replay = false
		view.fast = true
		view.playing = false
		arena.apply_view(view)
		await process_frame
		await process_frame
		for i in view.players.size():
			var lens := own_lengths if i == 0 else other_lengths
			var n := String(Catalog.player_profile(view.players[i]).name).length()
			if n not in lens:
				lens.append(n)
			_measure(arena._layout_seats[i], view.players[i], i, baseline)
		if not out.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			_assert(image != null and image.save_png(out.path_join("military-name-%d.png" % pass_no)) == OK,
				"real rendered military table %d" % pass_no)
		hero_ids.push_back(hero_ids.pop_front())
	_assert([2, 3, 4].all(func(n: int) -> bool: return n in own_lengths and n in other_lengths),
		"both own and remote portraits produce two-, three- and four-character names")
	if not out.is_empty():
		var file := FileAccess.open(out.path_join("name-centers.json"), FileAccess.WRITE)
		_assert(file != null, "write geometry receipt")
		if file != null:
			file.store_string(JSON.stringify(_entries, "  "))
	if _failed == 0:
		print("PC_NAME_ALIGNMENT BASELINE" if baseline else "PC_NAME_ALIGNMENT PASS")
	quit(1 if _failed else 0)
