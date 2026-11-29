shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
varying vec4 tint;
void vertex() { tint = COLOR; }
vec4 pc_texel(sampler2D atlas, ivec2 at) {
	// PC RGBA8888 upload premultiplies each source texel before the linear sampler.
	vec4 c = floor(texelFetch(atlas, at, 0) * 255.0 + 0.5);
	return vec4(floor(c.rgb * ((c.a + 1.0) / 256.0)), c.a) / 255.0;
}
void fragment() {
	// The PC SpriteFrame quad samples 0.75 texel inside every packed edge.
	vec2 xy = vec2(0.25) + UV * (vec2(textureSize(TEXTURE, 0)) - 1.5);
	ivec2 at = ivec2(floor(xy));
	vec2 f = fract(xy);
	vec4 top = mix(pc_texel(TEXTURE, at), pc_texel(TEXTURE, at + ivec2(1,0)), f.x);
	vec4 bottom = mix(pc_texel(TEXTURE, at + ivec2(0,1)), pc_texel(TEXTURE, at + ivec2(1,1)), f.x);
	COLOR = mix(top, bottom, f.y) * vec4(tint.rgb * tint.a, tint.a);
}
