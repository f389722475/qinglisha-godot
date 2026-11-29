extends Node2D
## Retail GameAnimEffect:1003–1073. Per-recipient hit, not the board-wide use clip.
const Spine := preload("res://appearance/pc_spine36.gd")
const STEMS := {
	"nanman": Spine.GROUP_HIT_ROOT + "nanManRuQin/aar-nanmanruqin",
	"wanjian": Spine.GROUP_HIT_ROOT + "wanJianQiFa/aar_wanjianshouji",
}

var _rig: Spine
var _clock := 0.0
var _seq: int
var _card: String


func start(card: String, sequence: int) -> bool:
	if not STEMS.has(card):
		return false
	_rig = Spine.new()
	# Some installations lack these local resources. The caller may still
	# show the ordinary accepted hit, but never substitute a second cast.
	if not _rig.open_effect(STEMS[card], "play"):
		_rig.free()
		_rig = null
		return false
	_seq = sequence
	_card = card
	add_child(_rig)
	return true


func _process(delta: float) -> void:
	_clock += delta
	if _clock >= _rig.duration or not _rig.advance(delta):
		queue_free()
