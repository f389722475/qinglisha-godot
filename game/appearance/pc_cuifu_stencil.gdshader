shader_type canvas_item;
render_mode unshaded;
uniform sampler2D stencil : repeat_disable, filter_linear;
void fragment(){
	// PC Sprite::getQuad insets both UV ends by 0.75 native texels before alpha testing.
	vec2 texels=vec2(textureSize(stencil,0));
	if(texture(stencil,(vec2(0.75)+UV*(texels-1.5))/texels).a<=0.0){discard;}
}
