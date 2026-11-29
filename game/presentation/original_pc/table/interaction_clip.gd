extends Node2D
## A small host for the pinned native timelines. No rules, no input.

const ART := "res://assets/local/original_pc/interaction/"
const PLAY := &"native"
var player: AnimationPlayer
var _motion := false


static func mount(parent: Node, clip: String, label: String) -> Node2D:
	var path := ART + clip + ".tscn"
	if not ResourceLoader.exists(path, "PackedScene"):
		return null
	var art := (load(path) as PackedScene).instantiate() as Node2D
	if art == null:
		return null
	var host := new() as Node2D
	host.name = label
	host.hide()
	parent.add_child(host)
	host.add_child(art)
	host.player = art.get_node("AnimationPlayer") as AnimationPlayer
	return host


func present(shown: bool, animate: bool, still_tick: int = 0) -> void:
	if shown == visible and (not shown or animate == _motion):
		return
	_motion = animate
	visible = shown
	if not shown:
		player.stop()
		return
	player.play(PLAY)
	if animate:
		player.advance(0.0)
	else:
		player.seek((float(still_tick) + 0.1) / 60.0, true)
		player.pause()


static func opening_style(choice: String, official_level: int, official_rank: int) -> int:
	if choice == "axes":
		return 3
	if choice == "blades":
		return 2
	if choice == "standard":
		return 1
	if official_level >= 9 or (official_rank > 0 and official_rank <= 3):
		return 3
	return 2 if official_level >= 5 else 1
