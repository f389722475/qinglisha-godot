shader_type canvas_item;

uniform bool defeated = false;

void fragment() {
	vec4 tex = COLOR;
	if (defeated) {
		float gray = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		tex.rgb = vec3(gray * 0.57);
	}
	COLOR = tex;
}
