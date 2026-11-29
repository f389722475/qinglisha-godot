shader_type canvas_item;
render_mode unshaded;

// PlayerView:7320–7324 clips the old and new skins on opposite sides
// of the same bottom-up sweep, including their transparent hair.
uniform sampler2D old_skin : filter_linear, repeat_disable;
uniform float reveal : hint_range(0.0, 1.0) = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 face = UV.y < 1.0 - reveal ? texture(old_skin, UV) : texture(TEXTURE, UV);
	COLOR = face * tint;
}
