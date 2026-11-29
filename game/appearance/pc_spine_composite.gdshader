shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D rendered : hint_screen_texture, repeat_disable, filter_nearest;
uniform int mode = 3;
varying vec4 ink;
void vertex(){ ink=COLOR; }
void fragment(){
	vec4 tex=texture(TEXTURE,UV)*ink;
	vec4 dst=texture(rendered,SCREEN_UV);
	vec3 src=tex.rgb*tex.a;
	vec3 rgb=mode==3 ? (src+dst.rgb*(1.0-src)) : (dst.rgb*(1.0-tex.a+src));
	COLOR=vec4(rgb,tex.a+dst.a*(1.0-tex.a));
}
