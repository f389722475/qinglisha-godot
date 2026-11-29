shader_type canvas_item;
render_mode unshaded;

// The original invokes GrayFilter on these layers. Preserve alpha;
// reuse the luminance weights recovered for the PC common button shader.
uniform bool defeated = false;

void fragment() {
	if (defeated) {
		COLOR.rgb = vec3(dot(COLOR.rgb, vec3(0.299, 0.587, 0.114)));
	}
}
