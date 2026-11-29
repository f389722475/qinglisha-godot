extends Control
## The editor defines the strip's boundaries; cards overlap only when the row no longer fits.

@export var card_size := Vector2(132, 176)
@export var lift := 0.0
@export var separation := 1.0
@export var centered := false


func _ready() -> void:
	resized.connect(arrange)
	arrange()


func arrange() -> void:
	var n := get_child_count()
	if n == 0:
		return
	var h := minf(card_size.y, maxf(0.0, size.y - lift))
	var w := minf(size.x, h * card_size.x / card_size.y)
	var step := minf(w + separation, maxf(0.0, (size.x - w) / maxi(1, n - 1)))
	var x := (size.x - w - step * (n - 1)) * 0.5 if centered else 0.0
	for i in range(n):
		var card := get_child(i) as Control
		card.size = Vector2(w, h)
		card.position = Vector2(x + i * step, size.y - h - (lift if card.get("selected") == true else 0.0))
