extends Sprite2D
## PlayerView.updateSpellSign L4819–4856, L4882–4917: portrait sign, not the skill button.

const ART := "res://assets/local/original_pc/portrait_spell_signs/"
const FALLBACK := ART + "state_default_0001.png"
const USED_ART := "res://assets/local/original_pc/shi_zhouyu/state_unuse.png"
const GRAY := preload("res://presentation/original_pc/player_defeat.gdshader")
var _used: Sprite2D
var _gray: ShaderMaterial
var _spent := false


func setup(spell: int) -> void:
	name = "SourceLimitedSpellSign_%d" % spell
	hide()
	centered = false
	var path := ART + "state_%d.png" % spell
	texture = _read_art(path)
	if texture == null:
		texture = _read_art(FALLBACK)
	_gray = ShaderMaterial.new()
	_gray.shader = GRAY
	_gray.set_shader_parameter("defeated", false)
	material = _gray
	_used = Sprite2D.new()
	_used.name = "Used"
	_used.centered = false
	_used.texture = _read_art(USED_ART)
	if _used.texture != null and texture != null:
		# Native cross is independently painted, BOTTOM_RIGHT aligned at (55,0).
		_used.position = Vector2(55.0 - _used.texture.get_width(),
			texture.get_height() - _used.texture.get_height())
	_used.hide()
	add_child(_used)


func present(spent: bool, right_top: Vector2) -> void:
	if texture == null or _used.texture == null:
		hide()
		return
	position = right_top - Vector2(texture.get_width(), 0)
	if _spent != spent:
		_spent = spent
		_gray.set_shader_parameter("defeated", spent)
		_used.visible = spent
	show()


static func _read_art(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null
