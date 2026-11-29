shader_type canvas_item;
render_mode unshaded;

// Button.lua:221–245; ShaderManager.lua binds lightSprite to Light,
// graySprite to Gray. Preserve alpha; these are not texture swaps.
uniform bool pressed_tone = false;
uniform bool disabled_tone = false;

void fragment() {
	if (disabled_tone) {
		COLOR.rgb = vec3(dot(COLOR.rgb, vec3(0.299, 0.587, 0.114)));
	} else if (pressed_tone) {
		COLOR.rgb *= 1.4;
	}
}
