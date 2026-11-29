extends Control
## The drawer is a public card catalogue, never the order or contents of the hidden draw pile.

const C := preload("res://content/identity_catalog.gd")
const U := preload("res://presentation/ui_kit.gd")
const CARD := preload("res://presentation/card_tile.tscn")
const PAGE_SIZE := 25

var _cards: Array[Dictionary] = []
var _page := 0
var _deck_left := 0
var _discard_count := 0

@onready var _strip: Control = $Cards
@onready var _prev: Button = $DeckPrev
@onready var _next: Button = $DeckNext
@onready var _summary: Label = $Summary


func _ready() -> void:
	$DeckDismiss.pressed.connect(hide)
	$DeckTitle.pressed.connect(hide)
	_prev.pressed.connect(_show_page.bind(-1))
	_next.pressed.connect(_show_page.bind(1))
	# Group the public rulebook list by suit. No live card IDs are consulted.
	for suit in ["club", "spade", "heart", "diamond"]:
		for spec in C.DECK.SPECS:
			if spec[0] == suit:
				_cards.append({"id": _cards.size(), "suit": spec[0], "rank": spec[1], "type": spec[2]})
	U.clear(_strip)
	if visible:
		_show_page(0)


func open(deck_left: int, discard_count: int) -> void:
	refresh_counts(deck_left, discard_count)
	get_viewport().gui_release_focus()
	show()
	_page = 0
	_show_page(0)


func refresh_counts(deck_left: int, discard_count: int) -> void:
	_deck_left = deck_left
	_discard_count = discard_count
	_update_caption()


func _show_page(delta: int) -> void:
	_page = clampi(_page + delta, 0, _pages() - 1)
	U.clear(_strip)
	var start := _page * PAGE_SIZE
	for card: Dictionary in _cards.slice(start, start + PAGE_SIZE):
		var tile := CARD.instantiate()
		_strip.add_child(tile)
		tile.setup(card, false, false, false, true)
		tile.name = "Catalogue_%d" % int(card.id)
	_strip.arrange()
	_update_caption()


func _pages() -> int:
	return maxi(1, ceili(float(_cards.size()) / PAGE_SIZE))


func _update_caption() -> void:
	_prev.disabled = _page == 0
	_next.disabled = _page >= _pages() - 1
	_summary.text = "牌组构成 %d/%d    ·    剩余 %d    ·    弃牌 %d" % [_page + 1, _pages(), _deck_left, _discard_count]


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()
