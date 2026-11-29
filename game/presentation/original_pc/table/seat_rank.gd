extends Node2D
## Only an explicit animationid=3 presentation snapshot can create this
## cosmetic cue. Never derive rank from AI/status, skin, XP, or replay.

const Assets := preload("res://appearance/local_resources.gd")
const Emblem := preload("res://presentation/original_pc/rank_emblem.gd")
const PLAYER_FONT := preload("res://presentation/original_pc/player_panel.gd")
const ART := "original_pc/seat_rank/"
const SUBNAMES := ["三等", "二等", "一等"]
const EXCLUDED := [50, 72] # Native MODEL_MATCH / MODEL_CMPT1V2.

var player: AnimationPlayer
var slot: Node2D


static func entries(view: Dictionary) -> Dictionary[int, Dictionary]:
	var out: Dictionary[int, Dictionary] = {}
	var v: Variant = view.get("pc_seat_rank_notice")
	if not v is Dictionary or not v.get("animationid") is int or v.animationid != 3:
		return out
	if (not v.get("source_mode") is int or int(v.source_mode) < 0 or int(v.source_mode) in EXCLUDED
			or not v.get("seats") is Array or v.seats.size() > 8
			or view.get("replay", false) or not String(view.get("winner", "")).is_empty()
			or int(view.get("round", 0)) > 1):
		return out
	var visible: Dictionary[int, Dictionary] = {}
	for p: Dictionary in view.get("players", []):
		if p.get("id") is int and p.get("alive", false) and not String(p.get("hero", "")).is_empty():
			visible[int(p.id)] = p
	for d: Variant in v.seats:
		if not d is Dictionary or not d.get("seatid") is int or not d.get("officiallevel") is int:
			continue
		var id := int(d.seatid)
		var level := int(d.officiallevel)
		if not visible.has(id) or id < 0 or out.has(id) or level < 3 or level > 9:
			continue
		var sub: Variant = d.get("subOfficialLevel")
		var bits: Variant = d.get("officialrank")
		var profile := Emblem.kind(level, bits)
		out[id] = {
			"level": level, "clip": 1 if level < 5 else (2 if level <= 8 else 3),
			"rank_kind": profile,
			"subname": SUBNAMES[int(sub)] if level >= 4 and sub is int and sub >= 0 and sub <= 2
				and profile != &"marshal" else "",
		}
	return out


static func mount(parent: Node, data: Dictionary, at: Vector2) -> Node2D:
	var packed := Assets.get_local(ART + "entry_%d.tscn" % int(data.clip)) as PackedScene
	if packed == null:
		return null
	var host := new() as Node2D
	var art := packed.instantiate() as Node2D
	host.name = "SourceSeatRank"
	host.position = at
	host.set_meta("rank_level", data.level)
	host.set_meta("rank_band", data.clip)
	host.set_meta("rank_kind", data.rank_kind)
	host.add_child(art)
	host.player = art.get_node("AnimationPlayer") as AnimationPlayer
	host.slot = art.get_node("RankSlot") as Node2D
	if not host._mount_rank(data):
		host.free()
		return null
	parent.add_child(host)
	host.player.animation_finished.connect(func(_clip: StringName) -> void: host.cancel(), CONNECT_ONE_SHOT)
	host.player.play(&"native")
	host.player.advance(0.0)
	return host


func _mount_rank(data: Dictionary) -> bool:
	var bottom := -20.0
	var badge: Node2D
	if data.rank_kind != &"":
		badge = Emblem.mount(slot, data.rank_kind, true)
		if badge == null:
			return false  # No ordinary rank masquerading as a missing special.
	else:
		var texture := Assets.get_local("original_pc/mvp/offical_icon_%d.png" % (int(data.level) + 1)) as Texture2D
		if texture == null:
			return false
		var sprite := Sprite2D.new()
		sprite.name = "RankBadge"
		sprite.texture = texture
		slot.add_child(sprite)
		badge = sprite
		bottom += texture.get_height() * 0.5
	if not String(data.subname).is_empty():
		var label := Label.new()
		label.name = "SubRank"
		label.text = data.subname
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.position = Vector2(-44, bottom - 28)
		label.size.x = 88.0
		var font := FontVariation.new()
		font.base_font = PLAYER_FONT.NAME_FONT
		font.spacing_glyph = -1
		label.add_theme_font_override(&"font", font)
		label.add_theme_font_size_override(&"font_size", 24)
		label.add_theme_color_override(&"font_color", Color(1.0, 250.0 / 255.0, 111.0 / 255.0))
		label.add_theme_color_override(&"font_outline_color", Color("#5a2711"))
		label.add_theme_constant_override(&"outline_size", 3)
		badge.add_child(label)
	return true


func cancel() -> void:
	hide()
	player.stop()
	# Stop frame-advance on all nested nodes before deferred tree removal.
	process_mode = Node.PROCESS_MODE_DISABLED
	queue_free()
