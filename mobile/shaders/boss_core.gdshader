shader_type canvas_item;
render_mode unshaded;
uniform bool exploding = false;
uniform float explosion_age = 0.0;
void vertex() {
	if (exploding) {
		vec2 center = (COLOR.rg-vec2(0.5))*124.0;
		vec2 direction = normalize(center+vec2(0.001));
		float age = max(0.0,explosion_age-0.14);
		float angle = age*(COLOR.b-0.5)*5.0;
		mat2 spin = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));
		VERTEX = center+spin*(VERTEX-center);
		VERTEX *= 1.0-smoothstep(0.0,0.14,explosion_age)*0.12;
		VERTEX += direction*age*(50.0+age*95.0)*(0.7+COLOR.b*0.6);
	}
}
// The quad covers the same 124-unit remnant area; the model viewport has a
// wider transparent camera frame shared with the full boss renderer.
uniform float frame_size = 320.0;
void fragment() {
	vec2 source_uv = vec2(0.5) + (UV-vec2(0.5))*124.0/frame_size;
	COLOR = texture(TEXTURE,source_uv);
	if (exploding) {
		COLOR.rgb += vec3(1.0,0.44,0.07)*(1.0-smoothstep(0.12,0.4,explosion_age));
		COLOR.a *= 1.0-smoothstep(0.7,1.5,explosion_age);
	}
}
