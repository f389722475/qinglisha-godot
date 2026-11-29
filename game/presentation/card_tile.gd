extends Button
## Card nodes are composed in card_tile.tscn. Only the displayed card and its state change here.

const C := preload("res://content/identity_catalog.gd")
const U := preload("res://presentation/ui_kit.gd")

@export var hand_face: Texture2D
@export var public_face: Texture2D
@export var art_overrides: Dictionary[String, Texture2D] = {}
@export var title_overrides: Dictionary[String, Texture2D] = {}

var selected := false

@onready var _face: TextureRect = $Face
@onready var _art: TextureRect = $Art
@onready var _short_title: TextureRect = $BasicTitle
@onready var _long_title: TextureRect = $LongTitle
@onready var _kind: Label = $Type
@onready var _rank: Label = $Rank
@onready var _suit: Label = $Suit
@onready var _range: Label = $Range
@onready var _shade: ColorRect = $Unavailable
@onready var _select: TextureRect = $Selection
@onready var _equipped: TextureRect = $EquipTag


func _ready() -> void:
	mouse_entered.connect(_update_frame.bind(true))
	mouse_exited.connect(_update_frame.bind(false))
	focus_entered.connect(_update_frame.bind(true))
	focus_exited.connect(_update_frame.bind(false))


func setup(card: Dictionary, allowed: bool, picked: bool, equipment_material: bool = false, read_only: bool = false) -> void:
	name = "Hand_%s" % card.id
	selected = picked
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if allowed else Control.CURSOR_ARROW
	mouse_filter = Control.MOUSE_FILTER_IGNORE if read_only else Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL if allowed else Control.FOCUS_NONE
	disabled = not allowed
	var id := String(card.type)
	var data: Dictionary = C.CARDS[id]
	var kind := String(data.kind)
	tooltip_text = String(data.desc)
	_face.texture = public_face if read_only else hand_face
	_art.texture = art_overrides.get(id, U.asset("card/" + id + ".png")) as Texture2D
	var title := title_overrides.get(id, U.asset("shousha/card_title/" + id + ".png")) as Texture2D
	_short_title.texture = title
	_short_title.visible = kind == "basic"
	_long_title.texture = title
	_long_title.visible = kind != "basic"
	_kind.visible = kind != "basic"
	_kind.text = "锦囊" if kind == "trick" else "装备"
	_range.visible = kind == "weapon"
	_range.text = "范围 %d" % (1 if id == "zhuge" else 2)
	_rank.text = String(C.RANKS[card.rank])
	_suit.text = String(C.SUITS[card.suit])
	var ink := Color("#a33123") if C.is_red(card.suit) else Color("#221b12")
	_rank.add_theme_color_override("font_color", ink)
	_suit.add_theme_color_override("font_color", ink)
	_equipped.visible = equipment_material
	_shade.visible = not allowed and not read_only
	_update_frame(false)


func _update_frame(hovered: bool) -> void:
	_select.visible = selected or (hovered and not disabled)
