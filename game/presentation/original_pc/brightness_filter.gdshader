shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// PC BrightnessFilter uses +0.4 in premultiplied RGB (alpha threshold 0).
// Convert the straight RGBA sample on output; let the render target clamp
// the blended result, not the RGB of partially transparent texels beforehand.
void fragment() {
	COLOR.rgb = (COLOR.rgb + vec3(0.4)) * COLOR.a;
}
