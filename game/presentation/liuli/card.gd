extends Button
## The full illustration comes from the active Liuli hand card pack, not a recomposed face.

const C := preload("res://content/identity_catalog.gd")
const S := preload("res://presentation/liuli/skin.gd")
const Portraits := preload("res://presentation/liuli/archived_materials.gd")

@export var face_overrides: Dictionary[String, Texture2D] = {}
var selected := false
var _read_only := false
var _equipment_material := false
var _bright_preview := false
var _interaction_initialized := false
var _description := ""


func _ready() -> void:
	S.bind(self)
	mouse_entered.connect(func() -> void: $Selected.visible = selected or not disabled)
	mouse_exited.connect(func() -> void: $Selected.visible = selected)


func setup(card: Dictionary, allowed: bool, picked: bool, equipment_material := false, read_only := false, bright_preview := false) -> void:
	name = "Hand_%s" % card.id
	_read_only = read_only
	_interaction_initialized = false
	_description = String(C.CARDS[card.type].desc)
	mouse_filter = Control.MOUSE_FILTER_IGNORE if read_only else Control.MOUSE_FILTER_STOP
	$Face.texture = face_overrides[card.type] if face_overrides.has(card.type) else Portraits.card_face(String(card.type))
	$Rank.text = C.RANKS[card.rank]
	$Suit.text = C.SUITS[card.suit]
	var ink := Color("#f62017") if C.is_red(card.suit) else Color("#14120f")
	$Rank.add_theme_color_override("font_color", ink)
	$Suit.add_theme_color_override("font_color", ink)
	set_interaction(allowed, picked, equipment_material, bright_preview)


func set_interaction(allowed: bool, picked: bool, equipment_material: bool, bright_preview := false) -> void:
	if _interaction_initialized and disabled == (not allowed) and selected == picked and _equipment_material == equipment_material and _bright_preview == bright_preview:
		return
	_interaction_initialized = true
	_equipment_material = equipment_material
	_bright_preview = bright_preview
	selected = picked
	disabled = not allowed
	focus_mode = Control.FOCUS_ALL if allowed else Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if allowed else Control.CURSOR_ARROW
	$Selected.visible = picked or (allowed and is_hovered())
	$Disabled.visible = not allowed and not _read_only and not bright_preview
	tooltip_text = ("已装备 · " if equipment_material else "") + _description


func show_public_action(actor: String, action: String) -> void:
	$PublicAction/Actor.text = actor
	$PublicAction/Action.text = action
	$PublicAction.show()
