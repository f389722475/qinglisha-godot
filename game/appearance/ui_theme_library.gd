extends RefCounted
## Named UI chrome slots, not player/skin state. Styles can reuse unchanged slots.

const Slots := preload("res://appearance/ui_slots.gd")
const Assets := preload("res://appearance/local_resources.gd")
const Modern := preload("res://appearance/modern_data.gd")
const DEFAULT_THEME := preload("res://presentation/liuli/theme.tres")
const DECADE_SLOTS := {
	"button.primary": "primary", "button.secondary": "secondary", "button.confirm": "primary", "button.discard": "primary",
	"button.redraw": "primary",
	"button.pick": "secondary", "button.pick_active": "primary", "button.skill": "secondary",
	"button.skill_active": "primary", "picker.dialog": "dialog",
	"hero.rank_frame": "rank_frame", "hero.hand_counter": "card_count",
}
static var _decade_theme: Theme


static func asset_path(slot: String, theme_id: String) -> String:
	if theme_id == "decade" and DECADE_SLOTS.has(slot):
		var path := Assets.path_for(Modern.CHROME[DECADE_SLOTS[slot]])
		if ResourceLoader.exists(path):
			return path
	return Assets.path_for(Slots.ASSETS.get(slot, ""))


static func asset(slot: String, theme_id: String) -> Resource:
	if theme_id == "decade" and DECADE_SLOTS.has(slot):
		var modern := Assets.get_local(Modern.CHROME[DECADE_SLOTS[slot]])
		if modern != null:
			return modern
	return Assets.get_local(Slots.ASSETS.get(slot, ""))


static func theme_resource(id: String) -> Theme:
	if id != "decade":
		return DEFAULT_THEME
	if _decade_theme == null:
		_decade_theme = DEFAULT_THEME.duplicate() as Theme
		_decade_theme.set_color("font_color", "Label", Color("#f6e7cb"))
		_decade_theme.set_color("font_color", "Flat", Color("#fff0d4"))
	return _decade_theme
