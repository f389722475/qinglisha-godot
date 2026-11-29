shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// The pinned Cocos renderer insets each UV edge by 0.75 texel.
// Fade multiplies both the premultiplied RGB and alpha.
varying vec4 tone;

void vertex() {
	tone = COLOR;
}

void fragment() {
	vec2 inset = 0.75 * TEXTURE_PIXEL_SIZE;
	COLOR = texture(TEXTURE, mix(inset, vec2(1.0) - inset, UV)) * tone;
	COLOR.rgb *= tone.a;
}
