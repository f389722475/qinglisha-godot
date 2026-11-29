extends TextureRect
## A presentation hint computed only from the viewer's currently shown cards.

const S := preload("res://presentation/liuli/skin.gd")
const Assets := preload("res://appearance/local_resources.gd")
const POINTS := {
	"sha": 10, "shan": 14, "tao": 17, "wuzhong": 22, "guohe": 15,
	"juedou": 13, "wuxie": 16, "zhuge": 12, "qinggang": 12, "bagua": 15,
}
var score := -1
var _digits: Dictionary[int, Texture2D] = {}


func _ready() -> void:
	S.bind(self)


static func score_for(hand: Array) -> int:
	var total := 0
	var counts := {}
	for card: Dictionary in hand:
		var kind: String = card.type
		var repeated := int(counts.get(kind, 0))
		total += maxi(4, int(POINTS.get(kind, 8)) - repeated * 3)
		counts[kind] = repeated + 1
	if counts.has("sha") and counts.has("shan"):
		total += 6
	return clampi(total, 0, 99)


func present(hand: Array) -> void:
	var next := score_for(hand)
	if next == score:
		return
	score = next
	$Tens.texture = _digit(floori(score / 10.0))
	$Units.texture = _digit(score % 10)
	var bitmap_ok: bool = texture != null and $Tens.texture != null and $Units.texture != null
	$Tens.visible = bitmap_ok
	$Units.visible = bitmap_ok
	$Fallback.visible = not bitmap_ok
	$Fallback.text = "%02d" % score if texture != null else "手牌分 %02d" % score


func _digit(value: int) -> Texture2D:
	if not _digits.has(value):
		_digits[value] = Assets.get_local("liuli/handscore/%d.png" % value) as Texture2D
	return _digits[value]
